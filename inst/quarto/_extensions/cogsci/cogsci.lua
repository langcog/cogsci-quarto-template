-- cogsci.lua
-- Shared logic for the cogsci-pdf and cogsci-typst formats.
--
--  * resolves the `anonymize`, `two-page-summary`, `hyphenate` and `papersize`
--    options into flags the templates can test
--  * shows only the corresponding author's email
--  * drops the Acknowledgments section from anonymized submissions
--  * warns when the abstract is over the 150-word limit
--
-- Figures and tables are handled in cogsci-floats.lua.

local stringify = pandoc.utils.stringify

local ABSTRACT_WORD_LIMIT = 150

local anonymize = true
local summary = false

local function warn(msg)
  quarto.log.warning("[cogsci] " .. msg)
end

local function as_bool(value, default)
  if value == nil then
    return default
  end
  if type(value) == "boolean" then
    return value
  end
  local s = stringify(value):lower()
  if s == "true" or s == "yes" then
    return true
  end
  if s == "false" or s == "no" then
    return false
  end
  return default
end

local function count_words(value)
  local n = 0
  for _ in stringify(value):gmatch("%S+") do
    n = n + 1
  end
  return n
end

-- A typst string literal, passed through the template untouched.
local function typst_string(text)
  local escaped = text:gsub("\\", "\\\\"):gsub('"', '\\"')
  return pandoc.MetaInlines({ pandoc.RawInline("typst", '"' .. escaped .. '"') })
end

local function is_empty(value)
  return value == nil or stringify(value) == ""
end

-- Only the corresponding author's email is printed. If nobody is marked
-- `corresponding: true`, fall back to the first author who has an email.
local function mark_corresponding(meta)
  local authors = meta["by-author"]
  if authors == nil or #authors == 0 then
    if not anonymize then
      warn("no authors found; the camera-ready version needs an author line.")
    end
    return
  end

  local n_corresponding = 0
  for _, author in ipairs(authors) do
    local attributes = author.attributes
    if attributes ~= nil and as_bool(attributes.corresponding, false) then
      n_corresponding = n_corresponding + 1
      author["cogsci-email"] = author.email
      if is_empty(author.email) then
        warn("the corresponding author has no email address.")
      end
    end
  end

  if n_corresponding == 0 then
    for _, author in ipairs(authors) do
      if not is_empty(author.email) then
        author["cogsci-email"] = author.email
        n_corresponding = 1
        break
      end
    end
  end

  if n_corresponding > 1 then
    warn("more than one corresponding author; CogSci asks for one email address only.")
  end
end

local function is_acknowledgments(header)
  local text = stringify(header):lower():gsub("^%s+", ""):gsub("%s+$", "")
  return text == "acknowledgments" or text == "acknowledgements"
      or text == "acknowledgment" or text == "acknowledgement"
end

local function strip_acknowledgments(blocks)
  local kept = pandoc.List()
  local skipping = false
  local removed = false
  for _, block in ipairs(blocks) do
    if block.t == "Header" and block.level == 1 then
      skipping = is_acknowledgments(block)
      removed = removed or skipping
    end
    if not skipping then
      kept:insert(block)
    end
  end
  return kept, removed
end

local function process_document(doc)
  local meta = doc.meta

  summary = as_bool(meta["two-page-summary"], false)
  -- Two-page summaries are never anonymized.
  anonymize = (not summary) and as_bool(meta["anonymize"], true)
  meta["two-page-summary"] = summary
  meta["anonymize"] = anonymize
  meta["hyphenate"] = as_bool(meta["hyphenate"], true)

  local papersize = meta["papersize"] and stringify(meta["papersize"]):lower() or "letter"
  meta["cogsci-a4"] = (papersize == "a4" or papersize == "a4paper")

  if summary then
    if not is_empty(meta["abstract"]) then
      warn("two-page summaries have no abstract; ignoring `abstract`.")
    end
    meta["abstract"] = nil
  elseif is_empty(meta["abstract"]) then
    warn("no abstract; six-page papers need one.")
  else
    local n = count_words(meta["abstract"])
    if n > ABSTRACT_WORD_LIMIT then
      warn(string.format("the abstract is %d words; the limit is %d.", n, ABSTRACT_WORD_LIMIT))
    end
  end

  if is_empty(meta["keywords"]) then
    warn("no keywords.")
  elseif quarto.doc.is_format("typst") then
    local keywords = pandoc.MetaList({})
    for _, keyword in ipairs(meta["keywords"]) do
      keywords:insert(typst_string(stringify(keyword)))
    end
    meta["cogsci-keywords"] = keywords
  end

  mark_corresponding(meta)

  -- Typst's own bibliography does not see pandoc's `nocite`.
  if quarto.doc.is_format("typst") and meta["nocite"] ~= nil then
    local ids = pandoc.MetaList({})
    pandoc.walk_block(pandoc.Div(pandoc.utils.type(meta["nocite"]) == "Blocks"
        and meta["nocite"] or pandoc.Plain(meta["nocite"])), {
      Cite = function(cite)
        for _, citation in ipairs(cite.citations) do
          if citation.id == "*" then
            meta["cogsci-nocite-all"] = true
          else
            ids:insert(typst_string(citation.id))
          end
        end
      end,
    })
    if #ids > 0 then
      meta["cogsci-nocite"] = ids
    end
  end

  if anonymize then
    local blocks, removed = strip_acknowledgments(doc.blocks)
    if removed then
      doc.blocks = blocks
      quarto.log.output("[cogsci] anonymized submission: Acknowledgments section left out.")
    end
  end

  return doc
end

return {
  { Pandoc = process_document },
}
