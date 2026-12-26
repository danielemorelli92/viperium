-- Theme.showTooltip: a title, sentences and { name, value } rows.
local source = assert(arg[1])
unpack = table.unpack or unpack
local addon = {}
assert(loadfile(source .. "/Theme.lua"))("Viperium", addon)
local said = {}
local tip = {
    SetOwner = function() end, Show = function() end, Hide = function() end,
    SetText = function(_, text) said = { text } end,
    AddLine = function(_, text) said[#said + 1] = text end,
    AddDoubleLine = function(_, left, right) said[#said + 1] = left .. "|" .. right end,
}
addon.Theme.ownTooltip = tip
local lines = { { "Clic", "apri" }, "Una frase." }
addon.Theme.showTooltip({}, "Titolo", lines)
assert(table.concat(said, "/") == "Titolo/Clic|apri/Una frase.")
-- A client without rows of two columns reads them as sentences.
tip.AddDoubleLine = nil
addon.Theme.showTooltip({}, "Titolo", lines)
assert(table.concat(said, "/") == "Titolo/Clic: apri/Una frase.")
print("PASS tooltip rows: two columns, or one sentence where the client has none")
