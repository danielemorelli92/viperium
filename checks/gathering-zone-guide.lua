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
local herbalism = { id = 182, name = "Erbalismo", rank = 80, maximum = 150 }
local mining = { id = 186, name = "Estrazione", rank = 130, maximum = 150 }
local profile = { professions = { values = { herbalism, mining } }, recipes = {} }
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
local zones =
    { [1411] = "Durotar", [1413] = "The Barrens", [1417] = "Arathi Highlands", [1434] = "Stranglethorn Vale" }
addon.NameCatalog = {
    zoneName = function(_, id)
        return zones[id]
    end,
    itemName = function() end,
}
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

-- Owner decision B (2026-12-22): the gathering advice of Avventure moved to
-- Professioni. Herbalism and Mining below the cap name their gathering zone.
local function gather(zone)
    return addon.L.activityGather:format(zone)
end
view:showSkill(182)
assert(view.selectedSkill == 182, "Home tiles open the chosen profession")
assert(view.body.text:find(gather("The Barrens"), 1, true), view.body.text)
herbalism.rank, herbalism.maximum = 190, 225
view:showSkill(182)
assert(view.body.text:find(gather("Stranglethorn Vale"), 1, true), view.body.text)
view:showSkill(186)
assert(view.selectedSkill == 186)
assert(view.body.text:find(gather("Arathi Highlands"), 1, true), view.body.text)
-- Copper and Tin keep their own hint, without a second zone line.
mining.rank, mining.maximum = 30, 75
view:showSkill(186)
assert(
    view.body.text:find(addon.L.rewardMiningCopper, 1, true)
        and not view.body.text:find(gather("Durotar"), 1, true)
)
-- At the cap only the rank unlock shows; other factions get no Horde zones.
herbalism.rank, herbalism.maximum = 150, 150
view:showSkill(182)
assert(not view.body.text:find(gather("Stranglethorn Vale"), 1, true))
herbalism.rank, herbalism.maximum = 80, 150
faction = "Alliance"
view:showSkill(182)
assert(not view.body.text:find(gather("The Barrens"), 1, true))
assert(
    addon.ProfessionAdvice.gatheringZone(182, 0) == nil
        and addon.ProfessionAdvice.gatheringZone(171, 100) == nil
)
print(
    "PASS Raccolta in Professioni: zona per Erbalismo ed Estrazione sotto il limite, Rame/Stagno e cap invariati"
)
