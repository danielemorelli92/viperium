local source = assert(arg[1])
local addon = {}
for _, file in ipairs({
    "Base",
    "Locale",
    "Profile",
    "SignalModel",
    "ProfessionAdvice",
    "RewardRecipeMaterials",
}) do
    assert(loadfile(source .. "/" .. file .. ".lua"))("Viperium", addon)
end
local cooking = { id = 185, name = "Cucina" }
local profile = { professions = { values = { cooking } }, recipes = {} }
local model = addon.RewardRecipeMaterials
local bags = {}
local function stock(id)
    return bags[id]
end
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
            return methods[key] or function() end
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

addon.NameCatalog.questName = function() end
core.roster = { members = { player = { level = 35 } } }
local view = addon.RewardRecipeMaterialsView.new(core, frame(), frame())
local function refreshGuide()
    view:refresh(true)
    if not view.selectedSkill and view.tabs[1] and view.tabs[1].shown then
        view.tabs[1].click(view.tabs[1])
    end
end

local bands = {
    { 1, 39, 8604, "Herb Baked Egg", { 6889, 2678 } },
    { 40, 74, 8607, "Smoked Bear Meat", { 3173 }, 6892, "Andrew Hilbert", 1421 },
    { 75, 129, 2544, "Crab Cake", { 2674, 2678 }, nil, "Aska Mistrunner", 1456 },
    { 130, 174, 3376, "Curiously Tasty Omelet", { 3685, 2692 }, 3682, "Keena", 1417 },
    { 175, 224, 15855, "Roast Raptor", { 12184, 2692 }, 12228, "Ogg", 1445 },
    { 225, 299, 22480, "Tender Wolf Steak", { 12208, 3713 }, 18046, "Dirge", 1446 },
}
for _, band in ipairs(bands) do
    local first, last, spell, name, reagents, pattern, sourceName, map = table.unpack(band, 1, 8)
    for _, rank in ipairs({ first, last }) do
        cooking.rank, cooking.maximum =
            rank, rank < 75 and 75 or rank < 150 and 150 or rank < 225 and 225 or 300
        local step = model.progress(profile, faction, 35, 185)
        assert(
            step.recipe and step.recipe.id == spell,
            ("manca %s a %d/%d"):format(name, rank, cooking.maximum)
        )
        assert(step.recipe.pattern == pattern and #step.recipe.reagents == #reagents)
        for index, id in ipairs(reagents) do
            assert(step.recipe.reagents[index] == id)
        end
        refreshGuide()
        assert(#view.skills == 1 and view.recipeRow.shown and view.mapID == map)
        assert(view.body.text:find(name, 1, true) and view.body.text:find("fuoco da cucina", 1, true))
        assert(not view.body.text:find("Puoi provare", 1, true))
        if sourceName then
            assert(view.body.text:find(sourceName, 1, true))
        end
    end
end
for _, cap in ipairs({ 75, 150, 225, 300 }) do
    cooking.rank, cooking.maximum = cap, cap
    local expected = ({ [75] = "trainer", [150] = "book", [225] = "quest", [300] = "complete" })[cap]
    assert(model.progress(profile, faction, 35, 185).state == expected)
    refreshGuide()
    assert(not view.recipeRow.shown)
end

cooking.rank, cooking.maximum = 40, 75
profile.recipes[185] = { values = { [8607] = { name = "Smoked Bear Meat" } } }
refreshGuide()
assert(view.mapID == nil and not view.patternRow.shown and not view.body.text:find("Andrew", 1, true))
core.activities.professionOwner = core.character
local observed = {
    id = 8607,
    name = "Smoked Bear Meat",
    difficulty = "optimal",
    skillUpConfirmed = true,
    gates = "clear",
    materials = { { quantity = 1, options = { { id = 3173 } } } },
}
core.activities.professionRecipes = { [185] = { rank = 40, maximum = 75, recipes = { observed } } }
refreshGuide()
assert(view.body.text:find(addon.L.rewardProfessionStretchUnknown, 1, true))
assert(not view.body.text:find("Puoi provare", 1, true))
local alternative = {
    id = 8604,
    name = "Herb Baked Egg",
    difficulty = "easy",
    skillUpConfirmed = true,
    gates = "clear",
    materials = {
        { quantity = 1, options = { { id = 6889 } } },
        { quantity = 1, options = { { id = 2678 } } },
    },
}
core.activities.professionRecipes[185].recipes[2] = alternative
bags[6889], bags[2678] = 1, 1
refreshGuide()
assert(view.body.text == addon.L.rewardProfessionStretchCovered:format(alternative.name))
bags[3173] = 0
refreshGuide()
assert(view.body.text == addon.L.rewardProfessionStretchCovered:format(alternative.name))
local fishing = { id = 356, name = "Pesca", rank = 50, maximum = 75 }
profile.professions.values = { cooking, fishing }
refreshGuide()
refreshGuide()
assert(
    view.combined
        and view.body.text:find("Sewa", 1, true)
        and not view.body.text:find("Smoked Bear Meat", 1, true)
)
print("PASS Cucina singola: sei fasce, scorte ignote, ricetta praticabile, cap e isolamento combinato")
