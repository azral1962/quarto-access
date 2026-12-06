-- Quarto has already lifted numbered captions into its float AST when
-- this filter runs. Render just the table grid inside that float.
function Table(tbl)
  if not quarto.doc.is_format("pdf") then return nil end
  local caption = tbl.caption.long
  tbl.caption.long = pandoc.Blocks({})
  local latex = pandoc.write(pandoc.Pandoc({tbl}), "latex",
    pandoc.WriterOptions({cite_method = "natbib"}))
  latex = latex:gsub("\\begin{longtable}%b[]", "\\begin{tabular}")
  latex = latex:gsub("\\begin{longtable}", "\\begin{tabular}")
  latex = latex:gsub("\\end{longtable}", "\\end{tabular}")
  -- Keep the first header, discard the repeated page header and foot.
  latex = latex:gsub("\\endfirsthead.-\\endhead", "")
  latex = latex:gsub("\\endhead", "")
  local foot
  latex, foot = latex:gsub("(\\bottomrule.-)\\endlastfoot", "")
  if foot > 0 then
    latex = latex:gsub("\\end{tabular}", "\\bottomrule\n\\end{tabular}")
  end
  -- Captions without an identifier are not lifted into a Quarto float.
  if #caption > 0 then
    local caption_tex = pandoc.write(pandoc.Pandoc({
      pandoc.Plain(pandoc.utils.blocks_to_inlines(caption))
    }), "latex"):gsub("%s+$", "")
    latex = "\\begin{table}[tbp]\n\\centering\n\\caption{" .. caption_tex .. "}\n" ..
      latex .. "\n\\end{table}"
  end
  return pandoc.RawBlock("latex", latex)
end

-- IEEEtran.bst supplies numeric labels rather than author-year labels.
-- Render both @key and [@key] as IEEE numeric citations.
function Cite(cite)
  for _, citation in ipairs(cite.citations) do
    if citation.mode == "AuthorInText" then
      citation.mode = "NormalCitation"
    end
  end
  return cite
end
