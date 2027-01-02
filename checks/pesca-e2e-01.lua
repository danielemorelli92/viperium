local source = assert(arg[1])
local addon = {}
unpack = table.unpack or unpack
bit = bit or bit32
local function noop() end
local function frame()
    local methods = {
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        SetShown = function(self, value) self.shown = not not value end,
        IsShown = function(self) return self.shown == true end,
        SetEnabled = function(self, value) self.enabled = value end,
        SetText = function(self, value) self.text = value end,
        GetText = function(self) return rawget(self, "text") end,
        GetWidth = function() return 850 end,
        GetHeight = function() return 600 end,
        SetScript = function(self, event, callback) self.scripts[event] = callback end,
    }
    methods.CreateFontString, methods.CreateTexture = frame, frame
    return setmetatable({scripts = {}, shown = true}, {__index = function(_, key)
        return methods[key] or (key:match("^[A-Z]") and noop) or nil
    end})
end

CreateFrame = frame
local buttons = {}
local function button(parent, title, _, callback)
    local control = frame()
    control.text, control.parent, control.click = title, parent, callback
    control.label, control.fill = frame(), frame()
    buttons[#buttons + 1] = control
    return control
end
local function click(control)
    assert(control and control:IsShown() and control.enabled ~= false)
    control.click(control)
end
local function findButton(parent, title)
    for _, control in ipairs(buttons) do
        if control.parent == parent and control.text == title then return control end
    end
    error("Missing button: " .. title)
end
-- The real theme over the frame stub; its clickable surfaces register as
-- buttons so the fixture can find and click them.
assert(loadfile(source .. "/Theme.lua"))("Viperium", addon)
assert(loadfile(source .. "/ThemeCorners.lua"))("Viperium", addon)
local surface = addon.Theme.surface
addon.Theme.surface = function(parent, onClick)
    local control = surface(parent, onClick)
    control.parent, control.click = parent, onClick
    buttons[#buttons + 1] = control
    return control
end
addon.Widgets = {button = button, itemIcon = noop, setItem = noop, display = function(value) return value end, span = noop,
    memberName = function(member) return member and member.target or addon.L.none end}
addon.LoadingView = {new = function() return {pane = frame(), set = noop} end}
addon.ChoiceList = {dropdown = frame}
addon.NamePicker = {new = function() return {close = noop} end, caption = noop, dropdown = frame, upcoming = function() return {} end}
addon.DatePicker = {new = function() return {set = noop, close = noop, field = function() return {frame = frame(), set = noop} end, frame = frame()} end}
addon.CalendarForm = {new = function() return {frame = frame()} end}

for _, file in ipairs({
    "Base", "Locale", "Digest", "Store", "Wire", "RecordWire", "Permissions", "Platform", "RosterReader", "Profile",
    "Order", "CalendarDate", "CalendarEvent", "CalendarWords", "CalendarWire", "Calendar", "GameNames", "NameCatalog",
    "Scaglie", "CompetitionModel", "TournamentModel", "TournamentWire", "CompetitionWire", "Removals", "Adjustments", "CompetitionPrices", "AwardLog", "Tournaments", "Competitions",
    "CompetitionEvidence", "CompetitionLoot", "FishingData", "FishingLoot", "GatheringSource", "LootEvidence",
    "CompetitionRuleDraft", "ScaglieUI", "Art", "PageParts", "PictureCard", "NamePicker", "FishingLootView", "AdjustmentView", "CompetitionView", "CalendarView",
}) do
    assert(loadfile(source .. "/" .. file .. ".lua"))("Viperium", addon)
end

local owner, guildKey = "Player-1-AAAA", "synthetic-guild"
local now, serial = 1780000000, 0
local link = "|Hitem:6291|h[Raw Brilliant Smallfish]|h"
local platform = addon.Platform.new({
    GetServerTime = function() return now end, GetTime = function() return now end,
    IsFishingLoot = function() return true end, GetNumLootItems = function() return 1 end,
    GetLootSlotInfo = function() return 1, "Raw Brilliant Smallfish", 2, nil end,
    GetLootSlotLink = function() return link end,
    LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d.", LOOT_ITEM_SELF = "You receive loot: %s.",
    C_Map = {GetBestMapForUnit = function() return 1456 end, GetMapInfo = function() return {name = "Thunder Bluff"} end},
})
function platform:nonce()
    serial = serial + 1
    return ("%016x"):format(serial)
end
platform.jitter = function() return 0 end
local packets, notifications = {}, 0
local transport = {
    queue = {},
    outbox = {canEnqueue = function() return true end},
    enqueue = function(_, frames)
        for _, packet in ipairs(frames) do packets[#packets + 1] = packet end
        return true
    end,
}
local core, view, calendar, dispatch
local function boot(saved)
    local db = assert(addon.Store.open(saved))
    local identity = {key = guildKey, guid = owner}
    core = {
        db = db, settings = db["local"], character = owner, identity = identity,
        guild = addon.Store.associate(db, guildKey, owner), platform = platform,
        roster = {members = {[owner] = {guid = owner, level = 44, name = "Organizzatore", target = "Organizzatore", nameKey = "organizzatore"}},
            leader = owner, byName = {["organizzatore forever"] = owner}},
        policy = {displayCan = function() return true end, displayAdjusts = function() return true end, displayModerates = function() return true end},
        ready = function() return true end, verified = function() return true end,
        notify = function() notifications = notifications + 1 end,
        notifyCharacters = function() notifications = notifications + 1 end,
    }
    -- Shared observations are covered by tests/field_data.lua and inert here.
    core.fieldData = {loot = noop, cast = noop, catch = noop, moved = noop, fishing = noop}
    core.lootNight = {opened = noop, closed = noop, slotCleared = noop}
    core.raidReport = {looted = noop}
    addon.DataWatch = {window = noop}
    core.competitions = addon.Competitions.new(core)
    core.competitions.transport = transport
    core.calendar = addon.Calendar.new(core)
    core.calendar.transport = transport
    local parent = frame()
    view = addon.CompetitionView.new(core, parent, frame())
    view:refresh()
    calendar = addon.CalendarView.new(core, parent, frame(), function(key) view:open(key) end)
    calendar.mode = "list"
    local originalCreate = CreateFrame
    local eventFrame = frame()
    CreateFrame = function() return eventFrame end
    assert(loadfile(source .. "/Main.lua"))("Viperium", addon)
    CreateFrame = originalCreate
    local onEvent = assert(eventFrame.scripts.OnEvent)
    for i = 1, math.huge do
        local name = debug.getupvalue(onEvent, i)
        assert(name, "Missing core upvalue")
        if name == "core" then debug.setupvalue(onEvent, i, core); break end
    end
    addon.MainEvents.bind({platform = core.platform, core = core})
    dispatch = function(event, ...) return onEvent(eventFrame, event, ...) end
end

boot()
if arg[2] == "calendar-cancel" then
    local status, key = core.calendar:save({
        kind = "social", title = "Serata di gilda", description = "Storico della serata",
        start = now + 1800, cutoff = now + 900, duration = 60, capacity = 5,
        minimum = 0, maximum = 0, tanks = 0, healers = 0, damage = 0, location = "",
    }, nil, 1)
    assert(status == "calendarSaved", tostring(status))
    calendar:refresh()
    for index, item in pairs(calendar.visible) do
        if item.key == key then click(calendar.eventButtons[index]); break end
    end
    assert(calendar.screen == "detail" and calendar.key == key)
    local function answer(code)
        for index, value in ipairs(addon.CalendarEvent.rsvps) do
            if value == code then return calendar.rsvp.buttons[index] end
        end
    end
    click(answer("C"))
    local record = assert(core.calendar:get(key))
    local response = assert(record.responses[owner])
    assert(response.status == "C" and calendar.detailText:GetText():find("Storico della serata", 1, true))

    click(calendar.cancel)
    assert(calendar.awaitingCancel and not record.current.cancelled)
    click(calendar.cancel)
    assert(calendar.screen == "detail" and calendar.detail:IsShown() and calendar.key == key)
    assert(record.current.cancelled and calendar.detailChips[2].label:GetText() == addon.L.calendarStateCancelled)
    assert(record.responses[owner] == response and response.status == "C")
    assert(calendar.detailText:GetText():find("Storico della serata", 1, true))
    assert(not calendar.cancel:IsShown() and not calendar.edit:IsShown() and not calendar.role:IsShown())
    assert(not calendar.rsvp:IsShown(), "RSVP remains available after cancellation")
    for _, button in ipairs(calendar.rsvp.buttons) do
        assert(button.enabled == false, "RSVP remains enabled after cancellation")
    end
    for _, button in ipairs(calendar.role.buttons) do
        assert(button.enabled == false, "Role remains enabled after cancellation")
    end
    click(calendar.participants)
    assert(calendar.screen == "lineup" and calendar.visibleMembers[1].guid == owner)
    print("PASS Calendar: organizer cancels from open detail, RSVP history retained and participation disabled")
    return
end

local status, key = core.competitions:create({
    kind = 1, start = now + 60, duration = 30, zone = 1456, teams = 0,
    minimum = 0, maximum = 0, hidden = false, title = "Gara Pesca", description = "", prize = "",
    rules = {{id = 6291, points = 3}},
})
assert(status == "competitionSaved", tostring(status))
local function fromCalendar()
    calendar:refresh()
    for index, item in pairs(calendar.visible) do
        if item.key == key then
            assert(item.competition)
            click(calendar.eventButtons[index])
            assert(view.key == key and view.screen == "detail")
            return
        end
    end
    error("Missing competition in Calendar")
end
local function competition()
    return assert(core.competitions:get(key))
end
now = now + 61

local function receipt(line)
    dispatch("CHAT_MSG_LOOT", ("You receive loot: %sx2."):format(link),
        nil, nil, nil, nil, nil, nil, nil, nil, nil, line, owner)
end

local function catch(line)
    dispatch("LOOT_READY")
    dispatch("LOOT_OPENED", true, false)
    receipt(line)
    assert(competition().head == 0)
    dispatch("LOOT_SLOT_CLEARED", 1)
    dispatch("LOOT_CLOSED")
end

local function assertEmptyResults()
    fromCalendar()
    click(view.resultsButton)
    assert(view.resultsEmpty.title:GetText():find(addon.L.competitionNoScores, 1, true))
    for _, row in ipairs(view.resultRows) do assert(not row:IsShown()) end
    click(view.toggleAudit)
    for _, row in ipairs(view.auditRows) do assert(not row:IsShown()) end
    click(view.toggleAudit)
end

fromCalendar()
assert(now >= competition().event.start and now < addon.CompetitionModel.finish(competition().event))
assert(not competition().players[owner] and competition().head == 0)
assertEmptyResults()
fromCalendar()
catch(30)
assert(not competition().players[owner] and competition().head == 0 and next(competition().ledger) == nil)
assert(notifications == 0)
assertEmptyResults()

-- Same fish, quantity, zone and active event after joining; only the
-- receipt ID changes to represent a second capture rather than a replay.
fromCalendar()
click(view.join)
assert(competition().players[owner] and competition().head == 0)
catch(31)
assert(competition().head == 1 and competition().ledger[1].delta == 6)
print("PASS PESCA-E2E-01 nonparticipant: no audit or Board credit; equivalent catch after joining earns +6")
receipt(31)
dispatch("LOOT_SLOT_CLEARED", 1)
assert(competition().head == 1 and notifications == 1)

local function totals(points, rows)
    if view.screen ~= "detail" then fromCalendar() end
    click(view.resultsButton)
    local first = view.resultRows[1]
    assert(first:IsShown() and first.rank:GetText() == "1")
    assert(first.name:GetText() == "Organizzatore")
    assert(first.points:GetText() == addon.L.competitionPointsValue:format(points))
    assert(not view.resultRows[2]:IsShown())
    click(view.toggleAudit)
    assert(view.auditRows[rows]:IsShown() and view.auditRows[rows].delta:GetText() == "+6")
    assert(not view.auditRows[rows + 1]:IsShown())
    click(view.toggleAudit)
end

totals(6, 1)
local issuedEntry, fragments = nil, {}
for _, packet in ipairs(packets) do
    local digest, index, total, part = addon.RecordWire.fragment(packet, addon.CompetitionWire.maxParts)
    if digest then
        local parts = fragments[digest] or {}
        fragments[digest] = parts
        parts[index] = part
        if #parts == total then
            local row = addon.CompetitionWire.unpack(table.concat(parts), now)
            if row and row.packet == "L" then issuedEntry = row end
        end
    end
end
assert(issuedEntry, "Missing organizer's confirmed ledger packet")
local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = copy(v) end
    return result
end
boot(copy(core.db))
fromCalendar()
totals(6, 1)
receipt(31)
assert(not core.competitions:acceptSnapshot(issuedEntry, owner, now, "GUILD"))
assert(competition().head == 1 and notifications == 1)
totals(6, 1)
print("PASS PESCA-E2E-01: Calendar, join, loot event, single confirmed score, Board, reload and replay")

-- The guild leader takes points by hand. The native receipt stays in the
-- audit trail and the resulting board reflects the decision.
fromCalendar()
-- In the menu of the organizer.
for _, entry in ipairs(view:managed(competition(), now)) do
    if entry[1] == addon.L.adjust then entry[3](view, competition()) end
end
assert(view.screen == "adjustment")
local adjustment = view.adjustment
adjustment.action, adjustment.target = "take", owner
adjustment.points:SetText("2")
adjustment.reason:SetText("Rettifica di collaudo")
click(adjustment.save)
assert(view.screen == "detail" and view.message == "adjustSaved")
assert(competition().head == 1 and competition().ledger[1].delta == 6)
totals(4, 2)
print("PASS PESCA-E2E-01 adjustment: native +6 preserved, taken 2, Board 4")
