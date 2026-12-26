local source = assert(arg[1])
local addon = {}
for _, name in ipairs({ "Base", "Locale", "Profile", "SignalModel", "ProfessionAdvice", "RewardRecipeMaterials" }) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end
local skill = { id = 185, name = "Cucina", rank = 175, maximum = 225 }
local profile = { professions = { values = { skill } } }
local bags = { [12184] = 12, [2692] = 0 }
local function stock(id) return bags[id] end
local recipe = {
    id = 15855, name = "Roast Raptor", difficulty = "optimal", skillUpConfirmed = true, gates = "clear",
    outputMinimum = 1, outputMaximum = 1,
    materials = {
        { quantity = 1, options = { { id = 12184 } } },
        { quantity = 1, options = { { id = 2692 } } },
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
    setItem = function(row, id) row.itemID = id end,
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
for _, name in ipairs({"ClassSpecs", "DruidUpgrade", "PaladinUpgrade", "Upgrade", "Upgrades", "UI"}) do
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
    [185] = { rank = 175, maximum = 225, recipes = { recipe } },
} }
ui:navigate("rewardRecipeMaterials")
local view = assert(ui.activeView)
assert(not view.guide.shown and view.tabs[1].shown)
view.tabs[1].click(view.tabs[1])
local capture = core.activities.professionRecipes[185]
local function check(row, total, have, missing)
    checkMaterial(view, row, total, have)
    -- What is missing is what the bags do not cover.
    assert(missing == (have and math.max(0, total - have) or false))
end
assert(view.selectedSkill == 185 and not view.combined)
local function checkRoastRaptor(count, target)
    -- Minimum window 840, minus heading inset 190, pane inset 22 and scrollbar 24.
    view:layout(840 - 190 - 22 - 24)
    local text = pathText(view)
    assert(text:find(("Crea %d × Roast Raptor"):format(count), 1, true) and text:find("fino a " .. target, 1, true), text)
    -- Both panels fit side by side, or one below the other, in that width.
    for _, box in ipairs({ view.board.pathBox, view.board.materialsBox }) do
        assert(box.width <= 840 - 190 - 22 - 24)
    end
end
checkRoastRaptor(55, 225)
check(1, 55, 0, 55) -- Hot Spices
check(2, 55, 12, 43) -- Raptor Flesh
bags[2692] = nil
core.upgrades:bagChanged()
ui:refresh()
check(1, 55, false, false)

profile.professions = { values = { skill, { id = 356, name = "Pesca", rank = 150, maximum = 225 } } }
ui:refresh()
assert(ui.activeView == view and view.selectedSkill == "combined" and view.combined)
assert(not view.batch and not view.reagentRows[1].shown)

profile.professions = { values = { skill } }
ui:refresh()
assert(view.selectedSkill == 185 and craftShown(view) and view.batch)
check(1, 55, false, false)
skill.rank, capture.rank = 176, 176
profile.professions = { values = { skill } }
ui:refresh()
checkRoastRaptor(39, 215)
skill.rank, capture.rank = 215, 215
profile.professions = { values = { skill } }
ui:refresh()
assert(not view.batch and not pathText(view):find("creazioni", 1, true))
assert(not pathText(view):find("Fino a", 1, true))

local function stage(rank, cap, spell, name, item, spice)
    skill.rank, capture.rank = rank, rank
    skill.maximum, capture.maximum = cap, cap
    recipe.id, recipe.name = spell, name
    recipe.materials = { {quantity = 1, options = {{id = item}}} }
    if spice then
        recipe.materials[2] = {quantity = 1, options = {{id = spice}}}
    end
    profile.professions = { values = { skill } }
    ui:refresh()
    assert(ui.activeView == view)
end
local bands = {
    {1, 75, 8604, "Herb Baked Egg", 6889, 2678, 40},
    {40, 75, 8607, "Smoked Bear Meat", 3173, nil, 75},
    {75, 150, 2544, "Crab Cake", 2674, 2678, 115},
    {130, 150, 3376, "Curiously Tasty Omelet", 3685, 2692, 150},
    {176, 225, 15855, "Roast Raptor", 12184, 2692, 215},
    {225, 300, 22480, "Tender Wolf Steak", 12208, 3713, 265},
}
for _, band in ipairs(bands) do
    local rank, cap, spell, name, item, spice, target = unpack(band, 1, 7)
    stage(rank, cap, spell, name, item, spice)
    assert(pathText(view):find(("Crea %d × "):format(target - rank), 1, true))
end
check(1, 40, false, false)
check(2, 40, false, false)
stage(265, 300, 22480, "Tender Wolf Steak", 12208, 3713)
assert(not view.batch and not pathText(view):find("creazioni", 1, true))
stage(300, 300, 22480, "Tender Wolf Steak", 12208, 3713)
assert(not craftShown(view) and not view.reagentRows[1].shown)
print("PASS six Cooking bands, cap, zero/unknown, combined isolation and no estimate beyond yellow")

local function refreshCombined(rank, cap, learned, fishingRank, chooser)
    skill.rank, skill.maximum = rank, cap
    profile.professions = { values = { skill, { id = 356, name = "Pesca", rank = fishingRank or 25, maximum = fishingRank and 300 or 75 } } }
    profile.recipes = { [185] = { values = learned == true and { [7751] = {} } or learned or {} } }
    ui:refresh()
    assert(ui.activeView == view and (chooser or view.selectedSkill == "combined"))
end
local function fishStock(have)
    bags[6291] = have
    core.upgrades:bagChanged()
    ui:refresh()
end
fishStock(60)
refreshCombined(1, 75, true)
assert(pathText(view):find("Crea 55 × ", 1, true))
check(1, 55, 60, 0)
assert(pathText(view):find("Crea 55 × ", 1, true) == 1)
fishStock(12)
check(1, 55, 12, 43)
assert(pathText(view):find("Pesca #6291", 1, true) == 1 and pathText(view):find("#6291 12/55", 1, true))
fishStock(0)
check(1, 55, 0, 55)
fishStock(nil)
check(1, 55, false, false)
assert(pathText(view):find("#6291 0/55", 1, true))
refreshCombined(1, 75, false)
assert(pathText(view):find("Impara Brilliant Smallfish", 1, true) == 1 and not view.reagentRows[1].shown)
refreshCombined(1, 40, true)
assert(not view.batch and not view.reagentRows[1].shown)
refreshCombined(75, 75, true)
assert(not view.batch and not view.reagentRows[1].shown)
refreshCombined(1, 75, true)
profile.professions = { values = { skill } }
ui:refresh()
assert(view.selectedSkill == 185 and not view.batch and not view.reagentRows[1].shown)
print("PASS Smallfish combined batch, observed recipe, stock, cap and solo isolation")


local learnedFish = { [7751] = {}, [7753] = {}, [7755] = {}, [20916] = {}, [18238] = {} }
bags[6291], bags[6289], bags[6308], bags[8365], bags[4603] = 8, 4, 9, 5, 0
refreshCombined(49, 150, learnedFish)
assert(not view.batch and not view.reagentRows[1].shown)
refreshCombined(50, 150, learnedFish)
assert(pathText(view):find("Crea 55 × ", 1, true))
check(1, 55, 4, 51)
refreshCombined(100, 150, learnedFish)
assert(pathText(view):find("Crea 40 × ", 1, true))
check(1, 40, 9, 31)
refreshCombined(140, 150, learnedFish)
assert(not view.batch and not view.reagentRows[1].shown)
refreshCombined(175, 225, learnedFish)
check(1, 55, 5, 50)
refreshCombined(225, 225, learnedFish, 205)
assert(not view.batch and not view.reagentRows[1].shown)
refreshCombined(225, 300, learnedFish, 205)
assert(not view.batch and not view.reagentRows[1].shown) -- Existing Trout bridge.
bags[8365] = 0
core.upgrades:bagChanged()
ui:refresh()
assert(pathText(view):find("#4603 0/40", 1, true))
check(1, 40, 0, 40)
profile.professions = { values = { skill } }
ui:refresh()
assert(view.selectedSkill == 185 and not view.batch and not view.reagentRows[1].shown)
-- Reopen on the chooser and select the combined card as in the screenshot.
view.back.click()
refreshCombined(225, 300, false, 225, true)
assert(not view.guide.shown and #view.skills == 1 and view.tabs[1].shown)
assert(view.tabs[1].ranks[2].label.text:find("225/300", 1, true))
view.tabs[1].click(view.tabs[1])
assert(view.guide.shown and not view.tabs[1].shown)
assert(view.step.itemID == 13939)
assert(pathText(view):find("Spotted Yellowtail", 1, true))
assert(pathText(view):find("Gikkix", 1, true) and not pathText(view):find("#13939", 1, true))
print("PASS later combined stages, recipe switch, Cooking cap with Fishing open and solo isolation")
