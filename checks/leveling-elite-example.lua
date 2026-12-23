unpack = table.unpack
local addon = {}
for _, file in ipairs({
    "Base",
    "Locale",
    "Profile",
    "SignalModel",
    "NameCatalog",
    "QuestData",
    "DungeonData",
    "DungeonCatalogue",
    "ZoneQuestData",
    "ActivityReader",
    "QuestZones",
    "RewardExperience",
}) do
    assert(loadfile("Viperium/" .. file .. ".lua"))("Viperium", addon)
end
local names = {
    [1444] = "Feralas",
    [1446] = "Tanaris",
    [1425] = "Hinterlands",
    [1427] = "Searing Gorge",
    [1448] = "Felwood",
    [1449] = "Un'Goro Crater",
    [1428] = "Burning Steppes",
    [1422] = "Western Plaguelands",
    [1452] = "Winterspring",
    [1423] = "Eastern Plaguelands",
    [1451] = "Silithus",
}
local platform = {
    api = {
        C_Map = {
            GetMapInfo = function(id)
                return { name = names[id] }
            end,
        },
        C_QuestLog = {
            IsOnQuest = function()
                return false
            end,
            IsQuestFlaggedCompleted = function()
                return false
            end,
        },
    },
    read = function(_, fn, ...)
        if fn then
            return fn(...)
        end
    end,
    plain = function(_, v)
        return v
    end,
}
local empty = function() end
local level = 50
local function title(id)
    return id == 7816 and "Gammerita, Mon!" or nil
end
platform.api.C_QuestLog.GetTitleForQuestID = title
local zones = addon.QuestZones.plan(platform, level, 0, "Horde", {}, empty, function(fact)
    return not addon.DungeonCatalogue.quest(fact.id)
        and addon.ActivityReader.canSuggest(
            platform,
            { id = fact.id, source = "zone", zoneFact = fact },
            { classID = 1, raceID = 2 },
            level,
            "Horde"
        )
end, function(id)
    return addon.NameCatalog.questName(platform, id)
end, empty)
local snapshot = { level = level, hasJournal = true, quests = {}, zones = zones }
assert(zones[1].id == 1425)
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
-- The restyled Progressione pages use more theme helpers: inert frames.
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
-- Layout uses the real shell size tokens.
local tokens = {}
assert(loadfile("Viperium/Theme.lua"))("Viperium", tokens)
addon.Theme.sizes = tokens.Theme.sizes
addon.Widgets = {
    display = function(value)
        return value
    end,
    itemIcon = function(parent)
        parent.itemIcon = frame()
    end,
    setItem = function() end,
}

assert(loadfile("Viperium/WorldMap.lua"))("Viperium", addon)
assert(loadfile("Viperium/RewardExperienceView.lua"))("Viperium", addon)
local view = addon.RewardExperienceView.new({
    platform = platform,
    activities = {
        snapshot = function()
            return snapshot, false
        end,
    },
}, frame(), frame())
view:refresh(true)
view.zones[1].click(view.zones[1])
print(view:detailText())
assert(view:detailText():find("Gammerita, Mon!", 1, true))
assert(
    view:detailText():lower():find("élite", 1, true) or view:detailText():lower():find("elite", 1, true),
    "A livello 50 la missione élite 7816 è presentata come normale esempio di zona"
)
