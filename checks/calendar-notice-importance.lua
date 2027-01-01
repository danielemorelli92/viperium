local source = assert(arg[1])
local addon = {
    GuildTransport = {},
    NoticeSession = {wasOffline = function() return false end},
    AdminView = {new = function() return {} end},
}
local function noop() end
local function frame()
    return setmetatable({
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        IsShown = function(self) return self.shown == true end,
        SetText = function(self, text) self.text = text end,
    }, {__index = function(_, key) if key:match("^[A-Z]") then return noop end end})
end
unpack = table.unpack or unpack
UIParent = frame()
addon.Theme = {colors = {window = {}, edge = {}}, iconButton = frame, solid = function() end}
addon.Widgets = {display = function(text) return text end}
local function popupFrame()
    local widget = frame()
    widget.CreateFontString = frame
    return widget
end
CreateFrame = popupFrame
for _, name in ipairs({"Base", "Locale", "Profile", "CalendarDate", "CalendarEvent", "Notifications",
    "Calendar", "Core", "UI"}) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end
-- The card itself is covered by tests/ui_smoke.lua; here it only records.
addon.NoticeCard = {
    new = function()
        local card = frame()
        card.shown = false
        card.present = function(self, content) self.shown, self.content = true, content end
        return card
    end,
    facts = function() return {} end,
}
addon.Sounds = {play = noop}

local at, member, guild = 1780000000, "Player-1-AAAA", "guild"
local function run(preferences, start)
    local inCombat = true
    local core = setmetatable({
        platform = {serverTime = function() return at end, inCombat = function() return inCombat end, api = {}},
        character = member, identity = {key = guild},
        ready = function() return true end, verified = function() return true end,
        roster = {members = {[member] = {level = 60}}},
        settings = {noticePreferences = preferences},
        guild = {calendar = {[member .. ":1"] = {
            current = {owner = member, id = 1, title = "Serata di gilda", start = start, duration = 60,
                cutoff = start - 10, minimum = 0, maximum = 0},
            responses = {[member] = {status = "C", at = start - 60}},
        }}},
    }, addon.Core)
    core.calendar = addon.Calendar.new(core)
    core.calendar.transport = {}
    local ui = addon.UI.new(core)
    core.calendar:remind(at)
    assert(not ui.toasts[1], "popup appeared in combat")
    if not preferences or preferences.calendar == "popup" then
        assert(ui.pendingNotices and #ui.pendingNotices == 1)
    end
    inCombat = false
    ui:combatEnded()
    return ui
end

local timed = {calendar = "popup", eventPersistent = false}
local ui = run(timed, at)
local card = ui.toasts[1]
assert(card and card:IsShown())
assert(card.content.kicker:find(" · Importante$"))
assert(not card.content.kicker:find("Urgente", 1, true))
assert(not card.pinned and card.content.seconds == 5 and #ui.pendingNotices == 0)
assert(timed.eventPersistent == false and timed.calendar == "popup")
ui:closeNotice(card)
assert(not card:IsShown())
local reminder = run(timed, at + 900)
assert(reminder.toasts[1].content.kicker:find(" · Informativo$") and not reminder.toasts[1].pinned)
local disabled = {calendar = false, eventPersistent = false}
ui = run(disabled, at)
assert(not ui.toasts[1] and not ui.pendingNotices and disabled.calendar == false)
assert(not run({calendar = "off"}, at).toasts[1])
assert(not run({calendar = "center"}, at).toasts[1])
ui = run(nil, at)
card = ui.toasts[1]
assert(card:IsShown() and card.pinned and not card.content.seconds and card.content.kicker:find(" · Importante$"))
print("PASS Calendar producer, combat queue, important/informational labels, independent pin and saved preferences")
