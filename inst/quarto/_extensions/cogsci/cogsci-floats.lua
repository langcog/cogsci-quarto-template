-- cogsci-floats.lua
-- Figures and tables for the cogsci-pdf and cogsci-typst formats.
--
--  * lets figures and tables span both columns (`column: page`, or
--    `fig-env: figure*` / `tbl-env: table*`) and float to the top or bottom
--    (`fig-pos`, `tbl-pos`) the same way in both formats
--  * latex: writes floats the way the official sample paper does, and tables
--    as `tabular` rather than `longtable`, which cannot be used in two columns
--
-- This filter runs at Quarto's `pre-render` stage: after cross-references are
-- resolved, before Quarto writes out the floats.

local function float_prefix(float)
  return float.identifier:match("^(%a+)%-")
end

local function attribute(float, name)
  local value = float.attributes[name]
  if value == nil or value == "" then
    return nil
  end
  return value
end

-- A float spans both columns if it has a starred environment
-- (`fig-env: figure*`, `tbl-env: table*`) or one of Quarto's page-width
-- classes (`column: page`), on itself or on a Div around it.
--
-- `column: page` on a code chunk puts the class on the chunk's Div, which may
-- sit around the float or inside it, and a float cannot see what is around it.
-- A first pass over the document therefore brackets the contents of such Divs
-- with a pair of markers; the float pass counts the markers it walks past, and
-- looks for them in the float's own content. The classes themselves are
-- removed: Quarto's own page-column layout (the sidenotes package, which
-- redefines figure*) does not work in two-column documents.

local MARKER = "cogsci-marker"
local wide_depth = 0

local function is_page_column(class)
  return class:match("^column%-page") ~= nil or class:match("^column%-screen") ~= nil
end

local function without_page_columns(classes)
  return classes:filter(function(class)
    return not is_page_column(class)
  end)
end

-- Images in a layout panel share the width of a column, so they keep whatever
-- size the panel gives them (see size_typst_image).
local NATURAL_SIZE = "cogsci-natural-size"

local function keep_natural_size(content)
  return content:walk({
    Image = function(image)
      image.attributes[NATURAL_SIZE] = "true"
      return image
    end,
  })
end

local function has_layout(element)
  for name, _ in pairs(element.attributes) do
    if name:match("^layout") then
      return true
    end
  end
  return false
end

local function mark_page_column_div(div)
  local changed = false
  if quarto.doc.is_format("typst") and has_layout(div) then
    div.content = keep_natural_size(div.content)
    changed = true
  end
  if not div.classes:find_if(is_page_column) then
    return changed and div or nil
  end
  div.classes = without_page_columns(div.classes)
  local content = pandoc.Blocks({ pandoc.RawBlock(MARKER, "begin") })
  content:extend(div.content)
  content:insert(pandoc.RawBlock(MARKER, "end"))
  div.content = content
  return div
end

local function count_marker(raw)
  if raw.format == MARKER then
    wide_depth = wide_depth + (raw.text == "begin" and 1 or -1)
  end
end

local function remove_marker(raw)
  if raw.format == MARKER then
    return {}
  end
end

local function contains_marker(float)
  local content = float.content
  if pandoc.utils.type(content) ~= "Blocks" then
    content = pandoc.Blocks({ content })
  end
  local found = false
  content:walk({
    RawBlock = function(raw)
      found = found or raw.format == MARKER
    end,
  })
  return found
end

local function is_wide(float, prefix)
  local wide = wide_depth > 0 or contains_marker(float)
  for _, name in ipairs({ prefix .. "-env", "fig-env" }) do
    local env = attribute(float, name)
    if env ~= nil and env:match("%*$") then
      wide = true
    end
  end
  if float.classes:find_if(is_page_column) then
    wide = true
    float.classes = without_page_columns(float.classes)
  end
  return wide
end

-- latex: tables ------------------------------------------------------------
--
-- Pandoc writes every table as a `longtable`, which LaTeX refuses to typeset
-- in two-column mode. Turn them into `tabular`s.

local function balanced_end(text, start, open, close)
  local depth = 0
  local i = start
  while i <= #text do
    local c = text:sub(i, i)
    if c == "\\" then
      i = i + 1
    elseif c == open then
      depth = depth + 1
    elseif c == close then
      depth = depth - 1
      if depth == 0 then
        return i
      end
    end
    i = i + 1
  end
  return nil
end

-- Returns the text with its first longtable rewritten as a tabular, plus the
-- longtable's caption (or nil). Returns nil if there is no longtable or it
-- cannot be parsed.
local function longtable_to_tabular(text)
  local begin_s, begin_e = text:find("\\begin{longtable}", 1, true)
  if begin_s == nil then
    return nil
  end
  local end_s, end_e = text:find("\\end{longtable}", begin_e, true)
  if end_s == nil then
    return nil
  end

  local i = begin_e + 1
  if text:sub(i, i) == "[" then
    local j = text:find("]", i, true)
    if j == nil then
      return nil
    end
    i = j + 1
  end
  if text:sub(i, i) ~= "{" then
    return nil
  end
  local spec_end = balanced_end(text, i, "{", "}")
  if spec_end == nil or spec_end > end_s then
    return nil
  end
  local colspec = text:sub(i, spec_end)
  local body = text:sub(spec_end + 1, end_s - 1)

  local caption = nil
  local cap_s, cap_e = body:find("\\caption", 1, true)
  if cap_s ~= nil then
    local k = cap_e + 1
    if body:sub(k, k) == "[" then
      local short_end = balanced_end(body, k, "[", "]")
      if short_end == nil then
        return nil
      end
      k = short_end + 1
    end
    if body:sub(k, k) ~= "{" then
      return nil
    end
    local cap_end = balanced_end(body, k, "{", "}")
    if cap_end == nil then
      return nil
    end
    caption = body:sub(k + 1, cap_end - 1)
    local rest = body:sub(cap_end + 1)
    rest = rest:gsub("^%s*\\label%b{}", "", 1)
    local n
    rest, n = rest:gsub("^%s*\\tabularnewline", "", 1)
    if n == 0 then
      rest = rest:gsub("^%s*\\\\", "", 1)
    end
    body = body:sub(1, cap_s - 1) .. rest
  end

  -- The header: keep the first copy, drop the one repeated on later pages.
  local head, rows = "", body
  local first_s, first_e = body:find("\\endfirsthead", 1, true)
  local head_s, head_e = body:find("\\endhead", 1, true)
  if first_s ~= nil then
    head = body:sub(1, first_s - 1)
    rows = body:sub((head_s ~= nil and head_s > first_s) and head_e + 1 or first_e + 1)
  elseif head_s ~= nil then
    head = body:sub(1, head_s - 1)
    rows = body:sub(head_e + 1)
  end

  -- The footer: drop the "continued" footer, move the last one below the rows.
  local foot = ""
  local cont_s, cont_e = rows:find("\\endfoot", 1, true)
  if cont_s ~= nil then
    rows = rows:sub(cont_e + 1)
  end
  local last_s, last_e = rows:find("\\endlastfoot", 1, true)
  if last_s ~= nil then
    foot = rows:sub(1, last_s - 1)
    rows = rows:sub(last_e + 1)
  end

  local trim = function(x)
    return (x:gsub("^%s+", ""):gsub("%s+$", ""))
  end
  local parts = { "\\begin{tabular}" .. colspec }
  for _, part in ipairs({ head, rows, foot }) do
    if trim(part) ~= "" then
      table.insert(parts, trim(part))
    end
  end
  table.insert(parts, "\\end{tabular}")

  return text:sub(1, begin_s - 1) .. table.concat(parts, "\n") .. text:sub(end_e + 1), caption
end

-- Write a single table as a LaTeX fragment, citing the same way as the
-- document does.
local function write_latex(tbl)
  local options = pandoc.WriterOptions({
    cite_method = PANDOC_WRITER_OPTIONS.cite_method,
    columns = PANDOC_WRITER_OPTIONS.columns,
    wrap_text = PANDOC_WRITER_OPTIONS.wrap_text,
  })
  return pandoc.write(pandoc.Pandoc({ tbl }), "latex", options)
end

local function table_to_latex(tbl)
  return longtable_to_tabular(write_latex(tbl))
end

-- Tables inside a cross-referenced float: Quarto supplies the float
-- environment and the caption, so only the tabular is needed.
local latex_tables_in_float = {
  Table = function(tbl)
    local tabular = table_to_latex(tbl)
    if tabular ~= nil then
      return pandoc.RawBlock("latex", tabular)
    end
  end,
  RawBlock = function(raw)
    if raw.format == "latex" or raw.format == "tex" then
      local tabular = longtable_to_tabular(raw.text)
      if tabular ~= nil then
        return pandoc.RawBlock("latex", tabular)
      end
    end
  end,
}

-- Tables that are not cross-referenced.
local function latex_plain_table(text)
  local tabular, caption = longtable_to_tabular(text)
  if tabular == nil then
    return nil
  end
  if caption ~= nil and caption ~= "" then
    return pandoc.RawBlock("latex",
      "\\begin{table}[H]\n\\caption{" .. caption .. "}\n\\centering\n" .. tabular .. "\n\\end{table}")
  end
  return pandoc.RawBlock("latex", "\\begin{center}\n" .. tabular .. "\n\\end{center}")
end

-- latex: floats ------------------------------------------------------------
--
-- Figures and tables are written the way the official sample paper writes
-- them, so that the spacing around them and their captions is the same:
--
--   \begin{figure}[H]            \begin{table}[H]
--   \begin{center}               \begin{center}
--   ...                          \caption{...}
--   \end{center}                 \vskip 0.12in
--   \caption{...}                ...
--   \end{figure}                 \end{center}
--                                \end{table}
--
-- (with \cogscicaption, the article class's \caption; see the template).
-- Subfigures, layout panels and other kinds of float are left to Quarto.

local function has_subfloats(float, content)
  if has_layout(float) then
    return true
  end
  local found = false
  content:walk({
    Div = function(div)
      if div.attributes["__quarto_custom_type"] == "FloatRefTarget" then
        found = true
      end
    end,
  })
  return found
end

local function latex_float(float)
  local prefix = float_prefix(float)
  if prefix ~= "fig" and prefix ~= "tbl" then
    return nil
  end

  local content = float.content
  if pandoc.utils.type(content) ~= "Blocks" then
    content = pandoc.Blocks({ content })
  end
  if prefix == "tbl" then
    content = content:walk(latex_tables_in_float)
  end

  local wide = is_wide(float, prefix)
  local env = attribute(float, prefix .. "-env") or attribute(float, "fig-env")
      or (prefix == "tbl" and "table" or "figure")
  if wide and not env:match("%*$") then
    env = env .. "*"
  end
  local pos = attribute(float, prefix .. "-pos") or "H"
  -- LaTeX sets two-column floats at the top of a page or on a page of their
  -- own, and nowhere else.
  if wide then
    pos = (pos:match("p") and not pos:match("t")) and "p" or "t"
  end

  -- Subfigures and layout panels: let Quarto arrange them.
  if float.parent_id ~= nil or has_subfloats(float, content) then
    float.content = content
    if float.parent_id == nil then
      -- Quarto reads the environment of every kind of float from `fig-env`.
      float.attributes["fig-env"] = env
      float.attributes[prefix .. "-pos"] = pos
    end
    return float
  end

  local caption = pandoc.Inlines({})
  if float.caption_long ~= nil then
    caption = quarto.utils.as_inlines(float.caption_long)
  end
  local caption_block = nil
  local label = "\\label{" .. float.identifier .. "}"
  if #caption > 0 then
    local inlines = pandoc.Inlines({ pandoc.RawInline("latex", "\\cogscicaption{" .. label) })
    inlines:extend(caption)
    inlines:insert(pandoc.RawInline("latex", "}"))
    caption_block = pandoc.Plain(inlines)
  end

  local blocks = pandoc.Blocks({})
  local raw = function(text)
    blocks:insert(pandoc.RawBlock("latex", text))
  end
  raw("\\begin{" .. env .. "}[" .. pos .. "]\n\\begin{center}")
  if prefix == "tbl" and caption_block ~= nil then
    blocks:insert(caption_block)
    raw("\\vskip 0.12in")
  end
  blocks:extend(content)
  raw("\\end{center}")
  if prefix == "fig" and caption_block ~= nil then
    blocks:insert(caption_block)
  end
  raw("\\end{" .. env .. "}")
  return blocks
end

-- typst: placement ---------------------------------------------------------
--
-- Typst places a figure through `placement` and `scope`; a show-set rule in a
-- content block applies them to the float inside it.

local function typst_placement_open(settings)
  local lines = { "#[" }
  for _, kind in ipairs({ "fig", "tbl" }) do
    table.insert(lines, string.format(
      '#show figure.where(kind: "quarto-float-%s"): set figure(%s)', kind, settings))
  end
  return pandoc.RawBlock("typst", table.concat(lines, "\n"))
end

-- R's svg device writes the figure size in points but without a unit, and
-- Typst reads a unitless size as pixels, which makes every plot come out at
-- three quarters of its `fig-width`. Give such images their intended width,
-- but never more than the space they sit in.
local COLUMN_WIDTH = 3.375
local PAGE_WIDTH = 7

local function svg_width_in_inches(path)
  if not path:lower():match("%.svg$") then
    return nil
  end
  local file = io.open(path, "r")
  if file == nil then
    return nil
  end
  local head = file:read(2048) or ""
  file:close()
  local tag = head:match("<svg[^>]*>")
  local points = tag and tag:match('%swidth="([%d%.]+)"')
  return points and tonumber(points) and tonumber(points) / 72
end

local function size_typst_image(image, available)
  if image.attributes[NATURAL_SIZE] or image.attributes["width"] or image.attributes["height"] then
    return nil
  end
  local width = svg_width_in_inches(image.src)
  if width == nil then
    return nil
  end
  image.attributes["width"] = string.format("%.4fin", math.min(width, available))
  return image
end

local function typst_float(float, node)
  local prefix = float_prefix(float)
  if prefix ~= "fig" and prefix ~= "tbl" then
    return nil
  end
  local content = quarto.utils.as_blocks(float.content)
  if float.parent_id ~= nil then
    -- A subfigure: its parent is the float that gets placed.
    float.content = keep_natural_size(content)
    return node
  end
  local wide = is_wide(float, prefix)
  if has_subfloats(float, content) then
    float.content = keep_natural_size(content)
  else
    local available = wide and PAGE_WIDTH or COLUMN_WIDTH
    float.content = content:walk({
      Image = function(image)
        return size_typst_image(image, available)
      end,
    })
  end
  local pos = attribute(float, prefix .. "-pos")

  local placement = nil
  if pos ~= nil and not pos:match("[hH]") then
    if pos:match("t") then
      placement = "top"
    elseif pos:match("b") then
      placement = "bottom"
    end
  end
  -- Typst can only span columns with a floating figure.
  if wide and placement == nil then
    placement = "top"
  end
  if placement == nil then
    -- Returned, not left alone, so that the image sizes above are kept.
    return node
  end

  local settings = "placement: " .. placement
  if wide then
    settings = settings .. ', scope: "parent"'
  end
  -- `node` is the float as it sits in the document; `float` is Quarto's view
  -- of it, which cannot be put in a list of blocks.
  return pandoc.Blocks({
    typst_placement_open(settings),
    node,
    pandoc.RawBlock("typst", "]"),
  })
end

local function process_float(float, node)
  if quarto.doc.is_format("latex") then
    return latex_float(float)
  elseif quarto.doc.is_format("typst") then
    return typst_float(float, node)
  end
end

local plain_tables = {}
if quarto.doc.is_format("latex") then
  plain_tables = {
    Table = function(tbl)
      return latex_plain_table(write_latex(tbl))
    end,
    RawBlock = function(raw)
      if raw.format == "latex" or raw.format == "tex" then
        return latex_plain_table(raw.text)
      end
    end,
  }
end

local function finish_image(image)
  local changed = false
  if image.classes:find_if(is_page_column) then
    image.classes = without_page_columns(image.classes)
    changed = true
  end
  -- Images in floats were sized there; this catches the rest.
  if quarto.doc.is_format("typst") and size_typst_image(image, COLUMN_WIDTH) then
    changed = true
  end
  if image.attributes[NATURAL_SIZE] then
    image.attributes[NATURAL_SIZE] = nil
    changed = true
  end
  if changed then
    return image
  end
end

if not (quarto.doc.is_format("latex") or quarto.doc.is_format("typst")) then
  return {}
end

return {
  { Div = mark_page_column_div },
  { RawBlock = count_marker, FloatRefTarget = process_float },
  { RawBlock = remove_marker, Image = finish_image },
  plain_tables,
}
