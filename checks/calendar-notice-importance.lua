local source = assert(arg[1])
local addon = {
    GuildTransport = {},
    NoticeSession = {
        wasOffline = function()
            return false
        end,
    },
    AdminView = {
        new = function()
            return {}
        end,
    },
}
local function noop() end
local function frame()
    return setmetatable({
        Show = function(self)
            self.shown = true
        end,
        Hide = function(self)
            self.shown = false
        end,
        IsShown = function(self)
            return self.shown == true
        end,
        SetText = function(self, text)
            self.text = text
        end,
    }, {
        __index = function(_, key)
            if key:match("^[A-Z]") then
                return noop
            end
        end,
    })
end
unpack = table.unpack or unpack
UIParent = frame()
local timers = {}
C_Timer = {
    After = function(_, callback)
        timers[#timers + 1] = callback
    end,
}
addon.Theme = { colors = { window = {}, edge = {} }, iconButton = frame }
addon.Widgets = {
    display = function(text)
        return text
    end,
}
local function popupFrame()
    local widget = frame()
    widget.CreateFontString = frame
    return widget
end
CreateFrame = popupFrame
for _, name in ipairs({
    "Base",
    "Locale",
    "Profile",
    "CalendarDate",
    "CalendarEvent",
    "Notifications",
    "Calendar",
    "Core",
    "UI",
}) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end

local at, member, guild = 1780000000, "Player-1-AAAA", "guild"
local function run(preferences, start)
    local inCombat = true
    local core = setmetatable({
        platform = {
            serverTime = function()
                return at
            end,
            inCombat = function()
                return inCombat
            end,
            api = {},
        },
        character = member,
        identity = { key = guild },
        ready = function()
            return true
        end,
        verified = function()
            return true
        end,
        roster = { members = { [member] = { level = 60 } } },
        settings = { noticePreferences = preferences },
        guild = {
            calendar = {
                [member .. ":1"] = {
                    current = {
                        owner = member,
                        id = 1,
                        title = "Serata di gilda",
                        start = start,
                        duration = 60,
                        cutoff = start - 10,
                        minimum = 0,
                        maximum = 0,
                    },
                    responses = { [member] = { status = "C", at = start - 60 } },
                },
            },
        },
    }, addon.Core)
    core.calendar = addon.Calendar.new(core)
    core.calendar.transport = {}
    local ui = addon.UI.new(core)
    core.calendar:remind(at)
    assert(not ui.toast, "popup appeared in combat")
    if not preferences or preferences.calendar == "popup" then
        assert(ui.pendingNotices and #ui.pendingNotices == 1)
    end
    inCombat = false
    ui:combatEnded()
    return ui
end

local timed = { calendar = "popup", eventPersistent = false }
local ui = run(timed, at)
assert(ui.toast and ui.toast:IsShown())
assert(ui.toastBody.text:find("^Importante · "))
assert(not ui.toastBody.text:find("Urgente", 1, true))
assert(not ui.toastPinned and #timers == 1 and #ui.pendingNotices == 0)
assert(timed.eventPersistent == false and timed.calendar == "popup")
timers[1]()
assert(not ui.toast:IsShown())
local reminder = run(timed, at + 900)
assert(reminder.toastBody.text:find("^Informativo · ") and not reminder.toastPinned)
local disabled = { calendar = false, eventPersistent = false }
ui = run(disabled, at)
assert(not ui.toast and not ui.pendingNotices and disabled.calendar == false)
assert(not run({ calendar = "off" }, at).toast)
assert(not run({ calendar = "center" }, at).toast)
ui = run(nil, at)
assert(ui.toast:IsShown() and ui.toastPinned and ui.toastBody.text:find("^Importante · "))
print(
    "PASS Calendar producer, combat queue, important/informational labels, independent pin and saved preferences"
)
