local source = assert(arg[1])
local addon = {}
for _, name in ipairs({ "Base", "Locale", "Profile", "SignalModel", "ProfessionAdvice", "RewardRecipeMaterials" }) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end
local skill = { id = 129, name = "Primo Soccorso", rank = 1, maximum = 75 }
local profile = { professions = { values = { skill } } }
local bags = { [2589] = 12 }
local reads = 0
local function stock(id) reads = reads + 1; return bags[id] end
local recipe = {
    id = 3275, name = "Linen Bandage", difficulty = "optimal", skillUpConfirmed = true, gates = "clear",
    outputMinimum = 1, outputMaximum = 1,
    materials = {
        { quantity = 1, options = { { id = 2589 } } },
    },
}
-- Exercise the real view, including card callbacks, with inert game frames and APIs.
unpack = table.unpack or unpack
local function frame()
    local methods = {
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        SetShown = function(self, shown) self.shown = shown end,
        IsShown = function(self) return self.shown end,
        SetEnabled = function(self, enabled) self.enabled = enabled end,
        SetText = function(self, value) self.text = value end,
        GetText = function(self) return self.text end,
        SetWidth = function(self, value) self.width = value end,
        GetWidth = function() return 500 end,
        GetHeight = function() return 500 end,
        GetStringHeight = function() return 20 end,
        GetVerticalScroll = function() return 0 end,
    }
    methods.CreateTexture = frame
    return setmetatable({ shown = true }, { __index = function(_, key) return methods[key] or function() end end })
end

CreateFrame = frame
local function surface(_, click)
    local widget = frame()
    widget.click, widget.fill = click, frame()
    return widget
end
addon.Theme = {
    surface = surface, plate = frame, rectangle = frame, label = frame,
    colors = { selected = {}, surface = {} },
    button = function(_, _, _, _, click) return surface(nil, click) end,
    setText = function(widget, value) widget:SetText(value) end,
}
-- The restyled Professioni page uses more theme helpers: inert frames.
local function inert()
    local widget = surface()
    for _, key in ipairs({ "title", "count", "body", "header", "label", "value", "meta", "caption", "edge", "lip" }) do
        widget[key] = frame()
    end
    widget.buttons, widget.select, widget.rename = {}, function() end, function() end
    return widget
end
addon.Theme.hex = function() return {} end
addon.Theme.font = function(region) return region end
addon.Theme.styleButton = function(control) return control end
addon.Theme.buttonStyles = setmetatable({}, { __index = function() return {} end })
addon.Theme.chipStyles = setmetatable({}, { __index = function() return { {}, {}, {} } end })
setmetatable(addon.Theme, { __index = function() return inert end })
setmetatable(addon.Theme.colors, { __index = function() return {} end })
addon.Widgets = {
    display = function(value) return value end,
    itemIcon = function(parent) parent.itemIcon = frame() end,
    setItem = function() end,
}
addon.NameCatalog = { zoneName = function() end, itemName = function() end }
assert(loadfile(source .. "/GameNames.lua"))("Viperium", addon)
assert(loadfile(source .. "/WorldMap.lua"))("Viperium", addon)
assert(loadfile(source .. "/ProfessionPairs.lua"))("Viperium", addon)
assert(loadfile(source .. "/ProfessionChoice.lua"))("Viperium", addon)
assert(loadfile(source .. "/Art.lua"))("Viperium", addon)
assert(loadfile(source .. "/PageParts.lua"))("Viperium", addon)
assert(loadfile(source .. "/RewardRecipeMaterialsView.lua"))("Viperium", addon)
local faction, verified = "Horde", true
local core = {
    private = { farmMissing = function() return "" end },
    character = "player",
    profiles = { localProfile = function() return profile end },
    platform = {
        read = function(_, fn, ...) return fn and fn(...) end,
        api = { UnitFactionGroup = function() return faction end, GetItemCount = stock },
    },
    upgrades = {}, activities = {},
    verified = function() return verified end,
}
addon.Theme.colors.gold = {}
for _, name in ipairs({"ClassSpecs", "DruidUpgrade","PaladinUpgrade","Upgrade","Upgrades","Activities","UI"}) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end
addon.Theme.setIcon = function() end
core.state = "authorized"
core.ready = function() return true end
core.platform.time = function() return 100 end
local ui = setmetatable({
    core = core, frame = frame(), page = "overview", settingsSelected = false,
    admin = {refreshAccess = function() end}, refreshNavigation = function() end,
    loading = {set = function() end}, body = frame(), summary = frame(),
    adminStatus = frame(), action = frame(), discovery = frame(), equipCheckButton = frame(),
    summaryScroll = frame(), arrangeSummary = function() end, heading = frame(),
    pageAccent = frame(), pageIcon = frame(), applyWindowBounds = function() end,
}, addon.UI)

core.upgrades = addon.Upgrades.new(core)
core.activities = { professionOwner = "player", professionRecipes = {
    [129] = { rank = 1, maximum = 75, recipes = { recipe } },
} }
ui:navigate("rewardRecipeMaterials")
local view = assert(ui.activeView)
view.tabs[1].click(view.tabs[1])
local capture = core.activities.professionRecipes[129]
local function check(total, have, missing)
    checkMaterial(view, 1, total, have)
    -- What is missing is what the bags do not cover.
    assert(missing == (have and math.max(0, total - have) or false))
end
assert(pathText(view):find("Crea 45 × ", 1, true))
check(45, 12, 33)
for _, have in ipairs({0, false}) do
    bags[2589] = have or nil
    core.upgrades:bagChanged()
    ui:refresh()
    assert(ui.activeView == view)
    check(45, have or false, have == 0 and 45 or false)
end
local function rank(value)
    skill.rank, capture.rank = value, value
    profile.professions = { values = { skill } }
    ui:refresh()
end
rank(2)
assert(not view.batch and not pathText(view):find("creazioni", 1, true))
rank(1)
assert(view.batch)
rank(75)
assert(not craftShown(view) and not view.reagentRows[1].shown)
assert(not pathText(view):find("creazioni", 1, true) and view.step.shown)
print("PASS First Aid batch: 45/12/33, 45/0/45, 45/—/—, other ranks and cap")

local function stage(value, cap, spell, name, item, perCraft, stock)
    skill.maximum, capture.maximum = cap, cap
    recipe.id, recipe.name = spell, name
    recipe.materials = { { quantity = perCraft, options = { { id = item } } } }
    bags[item] = stock
    core.upgrades:bagChanged()
    rank(value)
    assert(ui.activeView == view)
end

local bands = {
    {40, 150, 3276, "Heavy Linen Bandage", 2589, 2, 65, 130},
    {80, 150, 3277, "Wool Bandage", 2592, 1, 50, 50},
    {115, 150, 3278, "Heavy Wool Bandage", 2592, 2, 50, 100},
    {150, 225, 7928, "Silk Bandage", 4306, 1, 45, 45},
    {180, 225, 7929, "Heavy Silk Bandage", 4306, 2, 45, 90},
    {210, 225, 10840, "Mageweave Bandage", 4338, 1, 20, 20},
    {225, 300, 10840, "Mageweave Bandage", 4338, 1, 30, 30},
    {240, 300, 10841, "Heavy Mageweave Bandage", 4338, 2, 30, 60},
    {260, 300, 18629, "Runecloth Bandage", 14047, 1, 50, 50},
    {290, 300, 18630, "Heavy Runecloth Bandage", 14047, 2, 15, 30},
}
for _, band in ipairs(bands) do
    local value, cap, spell, name, item, perCraft, crafts, total = unpack(band)
    stage(value, cap, spell, name, item, perCraft, 12)
    assert(pathText(view):find(("Crea %d × "):format(crafts), 1, true))
    check(total, 12, total - 12)
    rank(value + 1)
    assert(not view.batch and not pathText(view):find("creazioni", 1, true))
end

stage(39, 150, 3275, "Linen Bandage", 2589, 1, 12)
assert(not view.batch)
stage(40, 150, 3276, "Heavy Linen Bandage", 2589, 2, 12)
check(130, 12, 118)
stage(40, 75, 3276, "Heavy Linen Bandage", 2589, 2, 12)
assert(not view.batch)
stage(210, 225, 10840, "Mageweave Bandage", 4338, 1, 12)
check(20, 12, 8)
rank(225)
assert(not craftShown(view) and not view.reagentRows[1].shown)
usePrices(core) -- What is missing comes from the plan of the batch.
stage(225, 300, 10840, "Mageweave Bandage", 4338, 1, 2)
check(30, 2, 28)
assert(view.step:IsShown())
assert(pathText(view):find("Compra 28 × #4338", 1, true) == 1, pathText(view))
assert(not view.openMap:IsShown() and not view.details:IsShown() and not view.farmingPanel)
stage(225, 300, 10840, "Mageweave Bandage", 4338, 1, nil)
check(30, false, false)
stage(225, 300, 10840, "Mageweave Bandage", 4338, 1, 30)
assert(pathText(view):find("Crea 5 × Mageweave Bandage", 1, true) == 1, pathText(view))
check(5, 30, 0)
print("PASS First Aid 225/300: one actionable step, stock distinct from missing, unknown or covered")

stage(290, 300, 18630, "Heavy Runecloth Bandage", 14047, 2, nil)
check(30, false, false)
rank(300)
assert(not craftShown(view) and not view.reagentRows[1].shown)
print("PASS 10 First Aid bands, partial intervals, cap 225 and Artisan 300")
