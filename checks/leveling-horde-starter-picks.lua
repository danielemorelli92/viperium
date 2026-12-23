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
    [1411] = "Durotar",
    [1412] = "Mulgore",
    [1413] = "The Barrens",
    [1420] = "Tirisfal Glades",
    [1421] = "Silverpine Forest",
    [2521] = "Zephras Isle",
}
-- Simulated title cache: includes the old first-four picks and both level-10 anchors.
local titles = {
    [837] = "Encroachment",
    [833] = "A Sacred Burial",
    [5441] = "Lazy Peons",
    [790] = "Sarkoth",
    [2161] = "A Peon's Burden",
    [96821] = "Legging It",
    [748] = "Poison Water",
    [1656] = "A Task Unfinished",
    [3376] = "Break Sharptusk!",
    [761] = "Swoop Hunting",
}
local level = 10
local platform = {
    api = {
        UnitLevel = function()
            return level
        end,
        C_Map = {
            GetMapInfo = function(id)
                return names[id] and { name = names[id] }
            end,
        },
        C_QuestLog = {
            IsOnQuest = function()
                return false
            end,
            IsQuestFlaggedCompleted = function()
                return false
            end,
            GetTitleForQuestID = function(id)
                return titles[id]
            end,
        },
    },
    read = function(_, fn, ...)
        if fn then
            return fn(...)
        end
    end,
    plain = function(_, value)
        return value
    end,
    serverTime = function()
        return 100
    end,
}
local function noop() end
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
    widget.click, widget.fill, widget.label = click, frame(), frame()
    widget.lip, widget.edge = frame(), frame()
    return widget
end
addon.Theme = {
    surface = surface,
    plate = frame,
    rectangle = frame,
    label = frame,
    colors = setmetatable({ selected = {}, surface = {}, gold = {} }, {
        __index = function()
            return {}
        end,
    }),
    gradient = noop,
    outline = noop,
    icon = frame,
    setIcon = noop,
    text = frame,
    font = noop,
    buttonFont = noop,
    actionButton = function(_, _, _, _, click)
        return surface(nil, click)
    end,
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

addon.DashboardHighlights = {
    new = function()
        return {}
    end,
}
for _, name in ipairs({ "Art", "Dashboard", "UI" }) do
    assert(loadfile("Viperium/" .. name .. ".lua"))("Viperium", addon)
end
local function run(race, current, who, id)
    local zones = addon.QuestZones.plan(platform, level, current, "Horde", {}, noop, function(fact)
        return not addon.DungeonCatalogue.quest(fact.id)
            and addon.ActivityReader.canSuggest(
                platform,
                { id = fact.id, source = "zone", zoneFact = fact },
                { classID = 1, raceID = race },
                level,
                "Horde"
            )
    end, function(quest)
        return addon.NameCatalog.questName(platform, quest)
    end, noop)
    local snapshot = { level = level, hasJournal = true, quests = {}, zones = zones }
    local core = {
        platform = platform,
        state = "authorized",
        character = who,
        ready = function()
            return true
        end,
        activities = {
            snapshot = function()
                return snapshot, false
            end,
        },
    }
    local ui = setmetatable({
        core = core,
        frame = frame(),
        page = "overview",
        settingsSelected = false,
        admin = { refreshAccess = noop },
        refreshNavigation = noop,
        loading = { set = noop },
        body = frame(),
        summary = frame(),
        adminStatus = frame(),
        action = frame(),
        discovery = frame(),
        equipCheckButton = frame(),
        summaryScroll = frame(),
        arrangeSummary = noop,
        heading = frame(),
        pageAccent = frame(),
        pageIcon = frame(),
        applyWindowBounds = noop,
    }, addon.UI)
    -- Home builds; Livellamento opens from the Progressione rail group.
    assert(addon.Dashboard.new(core, ui.frame, ui.heading, function(...)
        ui:navigate(...)
    end))
    ui:navigate("rewardExperience")
    assert(ui.page == "rewardExperience")
    local view = assert(ui.activeView)
    assert(view:detailText() == addon.L.rewardZoneChoose)
    local localZone
    for _, control in ipairs(view.zones) do
        if control.text and control.text:find(names[current], 1, true) then
            localZone = control
            break
        end
    end
    assert(localZone, "Local zone is not offered: " .. who)
    print(who, localZone.text)
    localZone.click(localZone)
    print(view:detailText())
    assert(view:detailText():find(titles[id] .. " · Da catalogo", 1, true))
end
run(8, 1411, "Troll", 837)
run(6, 1412, "Tauren", 833)

-- A missing client name must not erase the player's known starter zone.
level = 1
local clientMapName
platform.api.C_Map.GetMapInfo = function(id)
    if id == 1411 and clientMapName then
        return { name = clientMapName }
    end
end
local function orcStarter(current)
    return addon.QuestZones.plan(platform, level, current, "Horde", {}, noop, function(fact)
        return not addon.DungeonCatalogue.quest(fact.id)
            and addon.ActivityReader.canSuggest(
                platform,
                { id = fact.id, source = "zone", zoneFact = fact },
                { classID = 1, raceID = 2 },
                level,
                "Horde"
            )
    end, function(id)
        if id == 4641 then
            return "Your Place In The World"
        end
    end, noop)
end
local fallback = orcStarter(1411)
assert(fallback[1] and fallback[1].id == 1411 and fallback[1].name == "Durotar", "Durotar disappeared")
assert(fallback[1].available == 0 and fallback[1].active == 0 and fallback[1].readyCount == 0)
local rows = addon.RewardExperience.details({ quests = {}, zones = fallback }, 1411)
assert(rows[1] and rows[1].evidence == "catalogued")
assert(#orcStarter(999999) == 0)
clientMapName = "Nome valido dal client"
assert(orcStarter(1411)[1].name == clientMapName)
print("PASS Horde Orc 1: localized Durotar fallback, client precedence and no fabricated availability")
