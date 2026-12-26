-- The block of facts: names in one column, groups with a title, two columns on
-- a wide page, and no leftovers of a longer list.
local source = assert(arg[1])
local function region()
    local self = { shown = true, text = "" }
    local methods = {
        SetText = function(_, value) self.text = value end,
        GetText = function() return self.text end,
        SetShown = function(_, value) self.shown = value == true end,
        Hide = function() self.shown = false end,
        IsShown = function() return self.shown end,
        SetWidth = function(_, value) self.width = value end,
        SetSize = function(_, width, height) self.width, self.height = width, height end,
        SetPoint = function(_, _, x, y) self.x, self.y = x, y end,
        -- Ten points a character, lines of twelve.
        GetStringHeight = function()
            return 12 * math.max(1, math.ceil(#self.text * 10 / math.max(1, self.width or 1)))
        end,
    }
    return setmetatable(self, { __index = function(_, key) return methods[key] or function() end end })
end
CreateFrame = region
local addon = { Theme = {
    colors = setmetatable({}, { __index = function() return { 1, 1, 1, 1 } end }),
    text = region, rectangle = region, pixelSize = function() end,
    setText = function(target, value) target:SetText(value) end,
    textWidth = function(target) return #target.text * 10 end,
} }
unpack = table.unpack or unpack
assert(loadfile(source .. "/Facts.lua"))("Viperium", addon)

local block = addon.Facts.new(region())
assert(not block.shown and block:arrange(300) == 0)
block:setFacts({
    { "Costo", "3o" },
    { title = "Scelta", hint = "tra tutte" },
    { "A punto", "1o", detail = "vendita contata" },
    "Una frase.",
})
local height = block:arrange(300)
local first, second, sentence = block.rows[1], block.rows[2], block.rows[3]
assert(block.shown and height == block.height and height > 0)
-- The values share a column, right of the longest name.
assert(first.name.x == 0 and first.value.x == 80 and second.value.x == 80 and second.detail.x == 80)
assert(second.detail.y < second.value.y and second.value.y < block.titles[1].hint.y)
assert(sentence.value.x == 0 and not sentence.name.shown and sentence.value.width == 300)
assert(block.titles[1].title.text == "SCELTA" and block.titles[1].rule.shown)

-- A wide page puts the second group beside the first, without its line.
local wide = block:arrange(800)
assert(wide < height and second.name.x > 400 and second.value.width < 400)
assert(block.titles[1].title.y == 0 and not block.titles[1].rule.shown)

-- A name too long wraps in its column, and the next row stays below it.
block:setFacts({ { ("nome "):rep(12), "1" }, { "Altro", "2" } })
block:arrange(200)
assert(first.name.width <= 84 and first.value.x <= 84)
assert(-second.name.y >= first.name:GetStringHeight())
assert(not second.detail.shown and not sentence.value.shown and not block.titles[1].title.shown)
block:setFacts({})
assert(not block.shown and not first.value.shown)
print("PASS block of facts: columns, groups, wrapping names and reuse")
