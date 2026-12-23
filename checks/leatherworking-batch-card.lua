local source = assert(arg[1])
local addon = {}
for _, name in ipairs({
    "Base",
    "Locale",
    "Profile",
    "SignalModel",
    "ProfessionAdvice",
    "RewardRecipeMaterials",
}) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end
local skill = { id = 165, name = "Conciatura", rank = 179, maximum = 225 }
local profile = { professions = { values = { skill } } }
local bags = { [4234] = 21, [4236] = 0, [4291] = 0 }
local function stock(id)
    return bags[id]
end
local recipe = {
    id = 7156,
    name = "Guardian Gloves",
    difficulty = "optimal",
    skillUpConfirmed = true,
    gates = "clear",
    outputMinimum = 1,
    outputMaximum = 1,
    materials = {
        { quantity = 4, options = { { id = 4234 } } },
        { quantity = 1, options = { { id = 4236 } } },
        { quantity = 1, options = { { id = 4291 } } },
    },
}
-- Exercise the real view, including card callbacks, with inert game frames and APIs.
unpack = table.unpack or unpack
local function frame()
    local methods = {
        Show = function(self)
            self.shown = true
        end,
        Hide = function(self)
            self.shown = false
        end,
        SetShown = function(self, shown)
            self.shown = shown
        end,
        IsShown = function(self)
            return self.shown
        end,
        SetEnabled = function(self, enabled)
            self.enabled = enabled
        end,
        SetText = function(self, value)
            self.text = value
        end,
        SetWidth = function(self, value)
            self.width = value
        end,
        GetWidth = function()
            return 500
        end,
        GetHeight = function()
            return 500
        end,
        GetStringHeight = function()
            return 20
        end,
        GetVerticalScroll = function()
            return 0
        end,
    }
    methods.CreateTexture = frame
    return setmetatable({ shown = true }, {
        __index = function(_, key)
            if key ~= "batchColumns" then
                return methods[key] or function() end
            end
        end,
    })
end

CreateFrame = frame
local function surface(_, click)
    local widget = frame()
    widget.click, widget.fill = click, frame()
    return widget
end
addon.Theme = {
    surface = surface,
    plate = frame,
    rectangle = frame,
    label = frame,
    colors = { selected = {}, surface = {} },
    button = function(_, _, _, _, click)
        return surface(nil, click)
    end,
    setText = function(widget, value)
        widget:SetText(value)
    end,
}
-- The restyled Professioni page uses more theme helpers: inert frames.
local function inert()
    local widget = surface()
    for _, key in ipairs({
        "title",
        "count",
        "body",
        "header",
        "label",
        "value",
        "meta",
        "caption",
        "edge",
        "lip",
    }) do
        widget[key] = frame()
    end
    widget.buttons, widget.select, widget.rename = {}, function() end, function() end
    return widget
end
addon.Theme.hex = function()
    return {}
end
addon.Theme.font = function(region)
    return region
end
addon.Theme.styleButton = function(control)
    return control
end
addon.Theme.buttonStyles = setmetatable({}, {
    __index = function()
        return {}
    end,
})
addon.Theme.chipStyles = setmetatable({}, {
    __index = function()
        return { {}, {}, {} }
    end,
})
setmetatable(addon.Theme, {
    __index = function()
        return inert
    end,
})
setmetatable(addon.Theme.colors, {
    __index = function()
        return {}
    end,
})
addon.Widgets = {
    display = function(value)
        return value
    end,
    itemIcon = function(parent)
        parent.itemIcon = frame()
    end,
    setItem = function() end,
}
addon.NameCatalog = { zoneName = function() end, itemName = function() end }
assert(loadfile(source .. "/WorldMap.lua"))("Viperium", addon)
assert(loadfile(source .. "/RewardRecipeMaterialsView.lua"))("Viperium", addon)
local faction, verified = "Horde", true
local core = {
    private = {
        farmMissing = function()
            return ""
        end,
    },
    character = "player",
    profiles = {
        localProfile = function()
            return profile
        end,
    },
    platform = {
        read = function(_, fn, ...)
            return fn and fn(...)
        end,
        api = {
            UnitFactionGroup = function()
                return faction
            end,
            GetItemCount = stock,
        },
    },
    upgrades = {},
    activities = {},
    verified = function()
        return verified
    end,
}

core.activities = {
    professionOwner = "player",
    professionRecipes = {
        [165] = { rank = 179, maximum = 225, recipes = { recipe } },
    },
}
local view = addon.RewardRecipeMaterialsView.new(core, frame(), frame())
view:refresh(true)
view.tabs[1].click(view.tabs[1])
assert(view.recipeRow.label.text:find("6 da creare", 1, true))
assert(not view.recipeRow.label.text:find("stima", 1, true))
assert(not view.body.text:find("Guardian Gloves", 1, true))
local function check(row, total, have, missing)
    local columns = view.reagentRows[row].batchColumns
    for i, expected in ipairs({ total, have, missing }) do
        assert(columns[i].shown and columns[i].text:match("\n(.+)$") == tostring(expected), row .. "/" .. i)
    end
end
check(1, 24, 21, 3)
check(2, 6, 0, 6)
check(3, 6, 0, 6)
bags[4236] = nil
recipe.outputMinimum, recipe.outputMaximum = 2, 3
view:refresh(true)
check(2, 6, "—", "—")
assert(view.recipeRow.label.text:find("Resa per creazione: 2–3", 1, true))
check(1, 24, 21, 3)
view:layout(250)
assert(view.recipeRow.width == 250 and view.reagentRows[3].width == 250)
local capture = core.activities.professionRecipes[165]
skill.rank, capture.rank = 184, 184
view:refresh(true)
assert(view.recipeRow.label.text:find("1 da creare", 1, true))
skill.rank, capture.rank = 185, 185
recipe.difficulty = "medium"
view:refresh(true)
assert(view.recipeRow.label.text:match("\n([^\n]+)") == "Quantità ancora da calcolare")
check(1, "—", 21, "—")
skill.rank, capture.rank = 179, 179
skill.maximum, capture.maximum = 180, 180
recipe.difficulty = "optimal"
view:refresh(true)
assert(view.recipeRow.label.text:find("1 da creare", 1, true))
skill.rank, skill.maximum = 225, 225
view:refresh(true)
assert(not view.recipeRow.shown and not view.reagentRows[1].shown and view.step.shown)
print("PASS Guardian Gloves: lotto, tre colonne, scorte ignote, resa, larghezza 250 e cap")

local capture = core.activities.professionRecipes[165]
local function setStage(rank, cap, spell, name, difficulty, item, need)
    skill.rank, skill.maximum = rank, cap
    capture.rank, capture.maximum = rank, cap
    recipe.id, recipe.name, recipe.difficulty = spell, name, difficulty
    recipe.materials = { { quantity = need, options = { { id = item } } } }
    view:refresh(true)
end
bags[2318] = 100
setStage(65, 75, 3756, "Embossed Leather Gloves", "optimal", 2318, 3)
assert(view.recipeRow.label.text:find("5 da creare", 1, true))
check(1, 15, 100, 0)
bags[8170] = 21
setStage(225, 300, 19058, "Rugged Armor Kit", "medium", 8170, 5)
assert(view.recipeRow.label.text:find("20 da creare (stima)", 1, true))
check(1, 100, 21, 79)
setStage(226, 300, 19058, "Rugged Armor Kit", "medium", 8170, 5)
assert(view.recipeRow.label.text:find("Quantità ancora da calcolare", 1, true))
check(1, "—", 21, "—")
-- This legacy renderer sees a simulated orange recipe at the exact catalog
-- boundary. That observation supports one craft, without extrapolating a lot.
-- The live Farming fixture separately exercises the documented rank-30 estimate.
bags[2318] = 0
setStage(30, 75, 2152, "Light Armor Kit", "optimal", 2318, 1)
local singleCraft = addon.RewardRecipeMaterials.nextPoints(skill, capture, stock, 2152)
assert(singleCraft.craftCount == 1 and singleCraft.target == 31 and singleCraft.orangeSingleCraft)
assert(view.recipeRow.label.text:find(addon.L.rewardCraftOrangeSingle, 1, true))
check(1, 1, 0, 1)
setStage(30, 75, 2152, "Light Armor Kit", "medium", 2318, 1)
assert(view.recipeRow.label.text:find("Quantità ancora da calcolare", 1, true))
check(1, "—", 0, "—")
print("PASS legacy Light Armor Kit 30: observed orange single craft, medium quantity unknown")

local bands = {
    { 1, 75, 2881, 19 },
    { 40, 75, 3756, 30 },
    { 75, 150, 2165, 15 },
    { 90, 150, 7135, 25 },
    { 125, 150, 3780, 20 },
    { 150, 225, 7151, 15 },
    { 165, 225, 7156, 20 },
    { 185, 225, 10487, 10 },
    { 205, 225, 10548, 20 },
    { 225, 300, 19058, 20, "medium" },
    { 235, 300, 19049, 20 },
    { 255, 300, 19071, 20 },
    { 275, 300, 19082, 10 },
}
for _, band in ipairs(bands) do
    local rank, cap, spell, count, difficulty = table.unpack(band)
    setStage(rank, cap, spell, "Fixture", difficulty or "optimal", 8170, 1)
    local result = addon.RewardRecipeMaterials.nextPoints(skill, capture, stock, spell)
    assert(result.craftCount == (count or nil), tostring(rank))
end
print("PASS 13 altre fasce; lotto esatto, stima integrale, ignoto e scorta eccedente")
for _, band in ipairs({
    { 20, 75, 2881 },
    { 70, 75, 3756 },
    { 115, 150, 7135 },
    { 145, 150, 3780 },
    { 195, 225, 10487 },
    { 285, 300, 19082 },
    { 225, 234, 19058 },
}) do
    setStage(band[1], band[2], band[3], "Fixture", "medium", 8170, 1)
    assert(view.recipeRow.label.text:find("Quantità ancora da calcolare", 1, true), tostring(band[1]))
end
print("PASS fine tratto garantito e stima non applicabile a cap ridotto")

bags[8170], bags[14047], bags[14341] = 21, 0, 0
setStage(290, 300, 19082, "Runic Leather Headband", "medium", 8170, 14)
recipe.materials[2] = { quantity = 10, options = { { id = 14047 } } }
recipe.materials[3] = { quantity = 1, options = { { id = 14341 } } }
view:refresh(true)
assert(view.recipeRow.label.text:find("27 da creare (stima)", 1, true))
check(1, 378, 21, 357)
check(2, 270, 0, 270)
check(3, 27, 0, 27)
bags[8170], bags[14047], bags[14341] = 400, 300, 50
view:refresh(true)
check(1, 378, 400, 0)
local alternative = {
    id = 19092,
    name = "Wicked Leather Belt",
    difficulty = "medium",
    skillUpConfirmed = true,
    gates = "clear",
    materials = {
        { quantity = 14, options = { { id = 8170 } } },
        { quantity = 2, options = { { id = 2325 } } },
        { quantity = 2, options = { { id = 14341 } } },
    },
}
capture.recipes[2] = alternative
bags[2325] = 2
view:refresh(true)
assert(view.recipeRow.label.text:find("Runic Leather Headband", 1, true))
bags[14047] = 0
view:refresh(true)
assert(view.recipeRow.label.text:find("Wicked Leather Belt", 1, true))
assert(view.recipeRow.label.text:find("Quantità ancora da calcolare", 1, true))
capture.recipes[2] = nil
skill.rank, capture.rank = 291, 291
view:refresh(true)
assert(view.recipeRow.label.text:find("Quantità ancora da calcolare", 1, true))
print("PASS Runic 290–300: stima, totali, mancanti e scelta invariata a parità di scorte")
