local addon = {}
for _, name in ipairs({ "Base", "Locale", "LocaleTours" }) do
    assert(loadfile("Viperium/" .. name .. ".lua"))("Viperium", addon)
end
addon.debugBuild = false
for _, name in ipairs({ "Profile", "SignalModel", "NameCatalog" }) do
    assert(loadfile("Viperium/" .. name .. ".lua"))("Viperium", addon)
end
unpack = table.unpack or unpack
local function frame()
    local methods = {
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        SetShown = function(self, shown) self.shown = shown end,
        IsShown = function(self) return self.shown end,
        SetEnabled = function(self, enabled) self.enabled = enabled end,
        SetText = function(self, value) self.text = value end,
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
    colors = { selected = {}, surface = {}, gold = {} },
    button = function(_, _, _, _, click) return surface(nil, click) end,
    setText = function(widget, value) widget:SetText(value) end,
}
-- The restyled Progressione pages use more theme helpers: inert frames.
local function inert()
    local widget = surface()
    for _, key in ipairs({ "title", "count", "body", "header", "label", "value", "meta", "caption", "edge", "lip" }) do
        widget[key] = frame()
    end
    widget.buttons, widget.select, widget.rename = {}, function() end, function() end
    return widget
end
addon.Theme.hex = function() return {} end
addon.Theme.chipStyles = setmetatable({}, { __index = function() return { {}, {}, {} } end })
setmetatable(addon.Theme, { __index = function() return inert end })
setmetatable(addon.Theme.colors, { __index = function() return {} end })
-- Page fallbacks measure the content area with the real shell size tokens.
local tokens = {}
assert(loadfile("Viperium/Theme.lua"))("Viperium", tokens)
addon.Theme.sizes = tokens.Theme.sizes
addon.Widgets = {
    display = function(value) return value end,
    itemIcon = function(parent) parent.itemIcon = frame() end,
    setItem = function() end,
}


assert(loadfile("Viperium/GameNames.lua"))("Viperium", addon)
assert(loadfile("Viperium/WorldMap.lua"))("Viperium", addon)
addon.Theme.textWidth = function() return 40 end
addon.Widgets.fitScroll = function() end
-- The chapters of the page have their own tests (tests/quest_tours.lua).
local opened
local function chapter()
    return { frame = frame(), missions = function() return {} end, draw = function() end, badge = function() end,
        open = function(_, zone) opened = zone end }
end
addon.QuestTourPage, addon.QuestTourGroup = { new = chapter }, { new = chapter }
addon.QuestTourSpace = { new = chapter }
addon.PageParts = { chapters = frame }
assert(loadfile("Viperium/Art.lua"))("Viperium", addon)
assert(loadfile("Viperium/ComparisonPresentation.lua"))("Viperium", addon)
assert(loadfile("Viperium/RewardExperienceView.lua"))("Viperium", addon)
assert(loadfile("Viperium/RewardExperienceRows.lua"))("Viperium", addon)
assert(loadfile("Viperium/RewardExperienceQuest.lua"))("Viperium", addon)
assert(loadfile("Viperium/Art.lua"))("Viperium", addon)
assert(loadfile("Viperium/Dashboard.lua"))("Viperium", addon)
addon.RewardRecipeMaterialsView = {}
assert(loadfile("Viperium/UI.lua"))("Viperium", addon)

local level = 59
local core = {
    state = "authorized", character = "player",
    ready = function() return true end,
    platform = {
        api = { UnitLevel = function() return level end },
        read = function(_, fn, ...) return fn and fn(...) end,
        serverTime = function() return 100 end,
    },
}
-- Home no longer carries goal shortcut cards (mockup): the Progressione
-- pages open from the rail, through ui:navigate.
local leveling, professions = "rewardExperience", "rewardRecipeMaterials"
local dashboard = setmetatable({
    core = core, frame = frame(), pane = frame(), content = frame(),
    highlightsHost = frame(), goalsDirty = true,
    width = 266, height = 500, rewardDebug = false, order = {}, nextRead = 101,
    personalOwner = "player",
}, addon.Dashboard)
dashboard.frame.GetHeight = function() return 500 end
core.announcements = { touch = function() end }
dashboard.scanRecipes = function() end
dashboard.layout = function() return {} end
addon.RewardAccess = { readOnyxia = function() return {} end }
-- Keep the test focused on goal cards; the rest of the dashboard measures unrelated activity feeds.
local afterGoals = {}
core.announcements.touch = function() error(afterGoals) end
local ui = setmetatable({
    frame = frame(), core = core, page = "overview", settingsSelected = false,
    admin = { refreshAccess = function() end }, refreshNavigation = function() end,
    loading = { set = function() end }, body = frame(), summary = frame(),
    adminStatus = frame(), action = frame(), discovery = frame(), equipCheckButton = frame(),
    summaryScroll = frame(), arrangeSummary = function() end, pageText = function() end,
}, addon.UI)
ui.equipCheckButton:Hide()
ui.body.GetText = function() return "" end
local refreshDashboard = dashboard.refresh
function dashboard:refresh()
    local ok, result = pcall(refreshDashboard, self)
    assert(ok or result == afterGoals, tostring(result))
end
ui.dashboard, ui.heading, ui.pageAccent, ui.pageIcon = dashboard, frame(), frame(), frame()
ui.applyWindowBounds = function() end
addon.Theme.setIcon = function() end
-- Keep publishing the last level-59 snapshot to exercise the stale advice boundary.
core.activities = {
    snapshot = function()
        return {
            hasJournal = true, quests = {},
            zones = {{id = 1452, name = "Winterspring", kind = "zone", goal = "level", low = 53, high = 60,
                examples = {{name = "Are We There, Yeti?", catalogued = true}}}},
        }, false
    end,
}
core.tours = { version = 1, leaves = function() return {} end }
ui.rewardRecipeMaterials = {pane = frame(), refresh = function() end}

local noop = function() end
local invalidations = 0
core.activities.invalidate = function() invalidations = invalidations + 1 end
core.profiles = {markProfileDirty = noop, announceChange = noop}
core.private, core.rosterChanged, core.tick = { dirty = noop, tick = noop, leveled = noop }, noop, noop
ui.releaseNotices = noop
core.platform.plain = function(_, value) return value end
addon.DesktopData = {suspended = noop}
addon.Platform = {new = function() return core.platform end}
core.competitions = {}
addon.Core = {new = function() return core end}
addon.UI.new = function() return ui end
local dispatch, ticker, registered
local newFrame = CreateFrame
CreateFrame = function()
    local main = newFrame()
    main.RegisterEvent = function(_, event)
        if event == "PLAYER_LEVEL_UP" then registered = true end
    end
    main.SetScript = function(_, event, callback)
        if event == "OnEvent" then dispatch = callback end
    end
    return main
end
SlashCmdList = {}
C_Timer = {NewTicker = function(_, callback) ticker = callback end}
addon.PlayedTime = { new = function() return { enter = noop, answered = noop } end }
addon.AuctionPurchases = { watch = noop }
assert(loadfile("Viperium/Main.lua"))("Viperium", addon)
CreateFrame = newFrame
dispatch(nil, "ADDON_LOADED", "Viperium")
assert(registered)

local function open(page)
    ui:navigate(page)
end
ui:refresh()
assert(addon.pageAvailable(leveling) and addon.pageAvailable(professions))
open(leveling)
assert(ui.page == "rewardExperience")
local detail = assert(ui.activeView)
assert(detail.chapter == "tour" and detail.pane:IsShown())
detail:showRecommendation({ kind = "zone", id = 1452 })
assert(opened == 1452 and detail.chapter == "tour")
level = 60
dispatch(nil, "PLAYER_LEVEL_UP", 60)
assert(invalidations == 1 and dashboard.goalsDirty)
ticker()
assert(ui.activeView == dashboard and dashboard.pane:IsShown() and not detail.pane:IsShown())
assert(ui.page == "overview", "Livellamento resta aperto dopo 59→60")
open(leveling) -- Stale navigation callback cannot reopen the capped page.
assert(ui.page == "overview")
-- Owner decision B (2026-12-22): recommended quests live in Esperienza. A quest
-- link (Home tile, Equipaggiamento source) still opens it at the cap, on that quest.
addon.ActivityDetails = { new = function()
    return { requested = {}, set = function(self, row) self.row = row end, arrange = function() end }
end }
addon.Activities = { recommendedItem = function() end }
local capQuest = { kind = "quest", id = 4, name = "Fixture level 60 quest", reward = { id = 9, delta = 3 } }
local levelingSnapshot = core.activities.snapshot
core.platform.inCombat = function() return false end
core.activities.snapshot = function()
    return { quests = { capQuest }, class = {} }, false
end
ui:navigate("rewardExperience", "activities", capQuest)
assert(ui.page == "rewardExperience" and ui.activeView == detail and detail.chapter == "all")
assert(detail.selectedQuest == capQuest and detail.details.row == capQuest)
assert(detail:detailText():find("Fixture level 60 quest", 1, true))
open(leveling) -- The goal card itself stays closed at the cap.
assert(ui.page == "overview" and not detail.questLink)
core.activities.snapshot = levelingSnapshot
open(professions)
assert(ui.page == "rewardRecipeMaterials")
print("PASS 59→60 senza reload: Livellamento chiuso e Professioni personali accessibile")
