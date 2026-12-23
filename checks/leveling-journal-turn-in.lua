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
local questID, questName = 837, "Encroachment"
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
                if id == questID then
                    return questName
                end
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
for _, name in ipairs({ "SignalReader", "Activities" }) do
    assert(loadfile("Viperium/" .. name .. ".lua"))("Viperium", addon)
end
addon.ProfessionAdvice = {
    plan = function()
        return {}, true
    end,
    guidedQuests = function()
        return {}
    end,
}
local ready, active = true, true
local log = platform.api.C_QuestLog
platform.api.UnitFactionGroup = function()
    return "Horde"
end
platform.api.GetQuestUiMapID = function(id)
    if id == questID then
        return 1411
    end
end
platform.api.C_Map.GetBestMapForUnit = function()
    return 1411
end
platform.api.GetQuestLogRewardXP = function(id)
    if id == questID then
        return 300
    end
end
log.GetNumQuestLogEntries = function()
    return 2
end
log.GetInfo = function(index)
    if index == 1 then
        return { isHeader = true, title = "Non assegnata" }
    end
    return { questID = questID, title = questName, level = level }
end
log.IsOnQuest = function(id)
    return active and id == questID
end
log.ReadyForTurnIn = function(id)
    if id == questID then
        return ready
    end
end
local core = {
    platform = platform,
    state = "authorized",
    character = "Troll",
    ready = function()
        return true
    end,
    upgrades = { loadout = noop, measure = noop },
}
local service = addon.Activities.new(core)
service:reset()
core.activities = {
    snapshot = function()
        return service.result, false
    end,
}
local function scan()
    service.result = nil
    local job = coroutine.create(function()
        service:scan({ classID = 1, raceID = 8 }, level, 100)
    end)
    repeat
        local ok, why = coroutine.resume(job)
        assert(ok, why)
    until coroutine.status(job) == "dead"
end
scan()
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

local function openZone()
    for _, control in ipairs(view.zones) do
        if control.zoneID == 1411 then
            control.click(control)
            return view:detailText()
        end
    end
    error("Missing Durotar")
end
local expected = questName .. " · Da consegnare"
assert(openZone():find(expected, 1, true), view:detailText())
for _, confirmed in ipairs({ false, "unknown" }) do
    ready = confirmed
    if confirmed == "unknown" then
        ready = nil
    end
    scan()
    view:refresh(true)
    assert(not openZone():find("Da consegnare", 1, true), view:detailText())
end
active, ready = false, true
scan()
view:refresh(true)
assert(not openZone():find("Da consegnare", 1, true), view:detailText())
print(
    "PASS Horde zone detail: ready journal entry under an unmatched header; false, unknown and absent entries stay non-ready"
)

-- Keep Durotar in the planner after the turn-in with another journal entry.
local nextID = 5441
log.GetNumQuestLogEntries = function()
    return active and 3 or 2
end
log.GetInfo = function(index)
    if index == 1 then
        return { isHeader = true, title = "Durotar" }
    end
    if index == 2 then
        return { questID = nextID, title = "Lazy Peons", level = level }
    end
    return { questID = questID, title = questName, level = level }
end
log.IsOnQuest = function(id)
    return id == nextID or active and id == questID
end
log.IsQuestFlaggedCompleted = function(id)
    return id == questID and not active
end

local now = 200
platform.time = function()
    return now
end
core.roster = { members = { [core.character] = { classID = 1, raceID = 8 } } }
core.groups = {
    level = function()
        return level
    end,
}
core.tick, core.private, ui.releaseNotices = noop, { tick = noop }, noop
core.activities = service
addon.Platform = {
    new = function()
        return platform
    end,
}
addon.Core = {
    new = function()
        return core
    end,
}
addon.UI.new = function()
    return ui
end
local events, dispatch, ticker = {}
local create = CreateFrame
CreateFrame = function()
    local main = create()
    main.RegisterEvent = function(_, event)
        events[event] = true
    end
    main.SetScript = function(_, event, callback)
        if event == "OnEvent" then
            dispatch = callback
        end
    end
    return main
end
SlashCmdList = {}
C_Timer = {
    NewTicker = function(_, callback)
        ticker = callback
    end,
}
assert(loadfile("Viperium/Main.lua"))("Viperium", addon)
CreateFrame = create
dispatch(nil, "ADDON_LOADED", "Viperium")
active, ready = true, true
service:reset()
local function waitForSnapshot()
    for _ = 1, 10 do
        ticker()
        if
            service.result
            and not service.job
            and service.publishedRecommendationRevision == (service.recommendationRevision or 0)
        then
            return
        end
        now = now + 0.5
    end
    error("No fresh journal snapshot")
end
waitForSnapshot()
assert(openZone():find(expected, 1, true), view:detailText())

assert(events.QUEST_LOG_UPDATE)
active, ready = false, false
local beforeTurnIn = service.result
dispatch(nil, "QUEST_LOG_UPDATE")
now = now + 1 -- first scan eligible under the existing event debounce
ticker()
assert(service.result ~= beforeTurnIn and not service.job)
assert(service.publishedRecommendationRevision == service.recommendationRevision)
assert(ui.activeView == view and view.selected == 1411 and view.pane:IsShown())
assert(not view:detailText():find("Da consegnare", 1, true), view:detailText())
assert(view:detailText():find("Lazy Peons", 1, true), view:detailText())
print("PASS Horde journal turn-in: real event dispatch refreshes the same open zone")
