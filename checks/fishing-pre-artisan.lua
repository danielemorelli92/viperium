local source = assert(arg[1], "Pass the Viperium runtime directory")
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
local fishing = { id = 356, name = "Pesca" }
local cooking = { id = 185, name = "Cucina", rank = 1, maximum = 75 }
local profile = { professions = { values = { fishing } } }
local model = addon.RewardRecipeMaterials
local combinedSelected = false
local function stock()
    assert(combinedSelected, "Fishing should not inspect the bags")
    return nil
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

local function check(rank, cap, hint, state, text)
    fishing.rank, fishing.maximum = rank, cap
    local step = model.progress(profile, faction, 35, 356)
    assert(step.fishingHint == hint and step.state == state, ("Pesca %d/%d"):format(rank, cap))
    refreshGuide()
    assert(view.selectedSkill == 356 and #view.skills == 1 and not view.recipeRow.shown)
    if hint then
        assert(view.body.text:find(addon.L[hint], 1, true))
    else
        for _, key in ipairs({
            "rewardFishingStarterPractice",
            "rewardFishingCityPractice",
            "rewardFishingExpertPractice",
        }) do
            assert(not view.body.text:find(addon.L[key], 1, true))
        end
    end
    assert(view.body.text:find(text, 1, true))
end

local starter, city, expert =
    "rewardFishingStarterPractice", "rewardFishingCityPractice", "rewardFishingExpertPractice"
check(1, 75, starter, "skill", "50")
check(49, 75, starter, "skill", "50")
check(50, 75, starter, "trainer", "Lumak")
check(74, 75, starter, "trainer", "Lumak")
check(75, 75, nil, "trainer", "Lumak")
check(75, 150, city, "skill", "125")
check(124, 150, city, "skill", "125")
check(125, 150, city, "book", "Old Man Heming")
check(149, 150, city, "book", "Old Man Heming")
check(150, 150, nil, "book", "Old Man Heming")
check(150, 225, expert, "skill", "225")
check(224, 225, expert, "skill", "225")
check(225, 225, nil, "quest", "Nat Pagle")
check(225, 300, nil, "fishingPractice", "alternativa a Tanaris")

profile.professions.values = { fishing, cooking }
combinedSelected = true
refreshGuide()
assert(view.combined and view.selectedSkill == "combined")
assert(view.body.text:find("Sewa", 1, true) and not view.body.text:find(addon.L[expert], 1, true))
combinedSelected = false
profile.professions.values = { fishing }
refreshGuide()
assert(not view.combined and view.selectedSkill == 356)
print("PASS Pesca singola: fasce, cap distinti, sblocchi disponibili e selettore combinato")
