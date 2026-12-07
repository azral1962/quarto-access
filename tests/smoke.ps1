$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
$testRoot = Join-Path $repoRoot ('tmp/smoke-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $testRoot -Force | Out-Null
Push-Location $testRoot
try {
    & quarto add $repoRoot --no-prompt
    if ($LASTEXITCODE -ne 0) { throw 'Local extension installation failed.' }
    Copy-Item (Join-Path $repoRoot 'example/template.qmd') article.qmd
    Copy-Item (Join-Path $repoRoot 'example/bibliography.bib') bibliography.bib
    Copy-Item (Join-Path $repoRoot '_extensions/access/logo.png') test-image.png
    $article = Get-Content article.qmd -Raw
    $article = $article.Replace('    - name: First F. Author' + "`n" + '      text:',
        '    - name: First F. Author' + "`n" + '      photo: test-image.png' + "`n" + '      text:')
    # Normalize line endings before the replacement on Windows as well.
    if ($article -notmatch 'photo:') {
        $article = $article -replace '(    - name: First F\. Author\r?\n)', ('$1' + "      photo: test-image.png`n")
    }
    $article += @'

![Test figure.](test-image.png){#fig-smoke width=60%}

See @fig-smoke and @tbl-example. A citation with a locator [see @shannon1948, p. 380].

| Item | Value |
|------|-------|
| Plain uncaptioned table | 2 |

| Citation | Value |
|----------|-------|
| [@shannon1948] | 3 |

: A table caption without an explicit identifier.

```python
score = 0.89
print(score)
```
'@
    Set-Content article.qmd -Value $article -Encoding utf8
    & quarto render article.qmd --to access-pdf --quiet -M latex-auto-install=false -M latex-clean=false
    if ($LASTEXITCODE -ne 0) { throw 'Installed-format render failed.' }
    $tex = Get-Content article.tex -Raw
    foreach ($required in @('\documentclass[nolineno]{ieeeaccess}', '\bibliographystyle{IEEEtran}',
        '\begin{tabular}', '\label{tbl-example}', '\label{fig-smoke}', '\begin{IEEEbiography}',
        '\citep{shannon1948}', '\authorrefmark{1,2}')) {
        if (-not $tex.Contains($required)) { throw "Missing generated content: $required" }
    }
    if ($tex.Contains('\begin{longtable}')) { throw 'A two-column-incompatible longtable was generated.' }
    $log = Get-Content article.log -Raw
    # The unchanged publisher class uses zero-width header boxes and title
    # decorations which report these same sizes in IEEE's own access.log.
    $unexpectedOverfull = [regex]::Matches($log, 'Overfull \\hbox \(([^p]+)pt too wide\)') |
        Where-Object { $_.Groups[1].Value -notin '9.2679', '505.12177' }
    if ($log -match 'undefined references|Citation .* undefined|(?m)^!' -or $unexpectedOverfull) {
        throw 'The rendered article has unresolved references or layout errors.'
    }
    if ((Get-Item article.pdf).Length -lt 10000) { throw 'Missing or empty output PDF.' }

    # A minimal article must render without publication fields or bibliography.
    Set-Content minimal.qmd -Encoding utf8 -Value @'
---
title: Minimal Article
author: Taylor Author
format: access-pdf
---

# Introduction

A minimal article without optional metadata.
'@
    & quarto render minimal.qmd --quiet -M latex-auto-install=false -M latex-clean=false
    if ($LASTEXITCODE -ne 0) { throw 'Minimal article render failed.' }
    $minimal = Get-Content minimal.tex -Raw
    if (-not $minimal.Contains('\uppercase{Taylor Author}')) { throw 'Plain-string author was lost.' }
    Write-Host "PASS: installed format, numeric references, tables, figure, photo biography, and minimal metadata."
    Write-Host "Artifacts: $testRoot"
} finally {
    Pop-Location
}
