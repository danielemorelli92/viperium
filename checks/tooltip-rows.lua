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

-- The border of the client keeps its round corners: only its colors change,
-- again at every showing.
local center, border, shown = 0, 0, nil
CreateFrame = function()
    return {
        SetOwner = function() end,
        CreateTexture = function() error("a square fill over the round corners") end,
        HookScript = function(_, script, handler) assert(script == "OnShow"); shown = handler end,
        NineSlice = {
            SetCenterColor = function() center = center + 1 end,
            SetBorderColor = function() border = border + 1 end,
            SetAlpha = function() error("the round border is hidden") end,
        },
    }
end
addon.Theme.ownTooltip = nil
assert(addon.Theme.tooltip() == addon.Theme.ownTooltip and center == 1 and border == 1)
shown()
assert(center == 2 and border == 2)
print("PASS tooltip rows: two columns, or one sentence where the client has none; round corners")
