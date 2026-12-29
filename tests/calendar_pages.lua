-- The calendar and the announcements in the whole window: what a player reads
-- and what the buttons do (tests/preview_world.lua).
local addon, World, equal, test = ...
local Date, L = addon.CalendarDate, addon.L

local hour, day = 3600, 86400
-- The window opens once, for the first test that needs it.
local stage

-- A test with the window open on an empty calendar. The guild gets its records
-- back at the end.
local function page(name, run)
    test(name, function()
        if not stage then
            stage = assert(loadfile("tests/preview_world.lua"))()(addon, World)
            -- The simulated client forgets this limit.
            function stage.client.Region:SetMaxBytes(limit)
                self.maxBytes = limit
            end
        end
        local core, ui, client = stage.core, stage.ui, stage.client
        local guild = core.guild
        local kept = {}
        for _, kind in ipairs({ "calendar", "announcements", "competitions" }) do
            kept[kind], guild[kind] = guild[kind], {}
        end
        stage.resize(1120, 720)
        -- A new page: nothing stays open or chosen from the test before.
        ui:navigate("overview")
        ui.calendar, ui.announcements = nil, nil
        ui:navigate("calendar")
        client.settle()
        local ok, problem = xpcall(function()
            run(core, ui, ui.calendar)
        end, debug.traceback)
        local reported = client.errors[1]
        client.errors = {}
        for kind, rows in pairs(kept) do
            guild[kind] = rows
        end
        stage.tick(1)
        if not ok then
            error(problem, 0)
        end
        equal(reported, nil)
    end)
end

local serial = 0

local function draft(core, changes)
    local at = core.platform:serverTime()
    local event = {
        kind = "dungeon",
        title = "Serata di prova",
        description = "",
        location = "",
        start = at + 2 * hour,
        cutoff = at + 2 * hour,
        duration = 60,
        capacity = 5,
        minimum = 0,
        maximum = 0,
        tanks = 0,
        healers = 0,
        damage = 0,
    }
    for key, value in pairs(changes or {}) do
        event[key] = value
    end
    return event
end

-- An event of the player.
local function create(core, changes, count)
    local status, key = core.calendar:save(draft(core, changes), nil, count or 1)
    equal(status, "calendarSaved")
    return assert(key)
end

-- An event of another member who may organize raids.
local function receive(core, changes)
    local calendar, at = core.calendar, core.platform:serverTime()
    local owner
    for guid in pairs(core.roster.members) do
        if guid ~= core.character and calendar:moderates(guid) and (not owner or guid < owner) then
            owner = guid
        end
    end
    serial = serial + 1
    local event = draft(core, changes)
    event.owner, event.id = assert(owner), ("%016x"):format(serial)
    event.revision, event.created, event.changed, event.cancelled = 1, at - 60, at - 60, false
    assert(calendar:acceptSnapshot(event, owner, at))
    return addon.CalendarEvent.key(owner, event.id)
end

-- The titles, or another text, of the controls on screen.
local function texts(controls, name)
    local rows = {}
    for _, control in ipairs(controls) do
        if control:IsVisible() then
            rows[#rows + 1] = control[name]:GetText()
        end
    end
    return rows
end

-- The day at midnight, `ahead` days from today in Rome.
local function dayAhead(core, ahead)
    return Date.midnight(Date.toRome(core.platform:serverTime())) + ahead * day
end

page("an event proposes a role that is missing and that the character can take", function(core, _, view)
    local member = core.roster.members[core.character]
    local combat = core.profiles:localProfile(core.character).combat
    local before = { member.classID, combat.preferred, combat.preferredRoles }
    local key = receive(core, { kind = "raid", capacity = 10, tanks = 1, healers = 2, damage = 5 })
    local function button()
        view:refresh()
        return view.agendaEntries[1].action.label:GetText()
    end
    for _, case in ipairs({
        { 4, "DAMAGER", nil, "D" },
        { 1, "TANK", nil, "T" },
        { 5, "HEALER", nil, "H" },
        { 11, "TANK", 5, "T" },
    }) do
        member.classID, combat.preferred, combat.preferredRoles = case[1], case[2], case[3]
        equal(button(), L.calendarJoinAs:format(L.calendarRoles[case[4]]:lower()))
    end
    -- Nothing to propose to a Rogue when only a healer is missing.
    member.classID, combat.preferred, combat.preferredRoles = 4, "DAMAGER", nil
    local event = core.calendar:get(key).current
    event.tanks, event.damage = 0, 0
    equal(button(), L.calendarDetails)
    event.damage = 5
    view:refresh()
    stage.press(view.agendaEntries[1].action)
    equal(core.calendar:get(key).responses[core.character].role, "D")
    equal(button(), L.calendarDetails)
    member.classID, combat.preferred, combat.preferredRoles = unpack(before, 1, 3)
end)

page("every event of a crowded day can be reached from the month", function(core, _, view)
    stage.resize(1400, 900)
    local crowded = dayAhead(core, 3)
    for index = 1, 8 do
        create(core, { title = "Evento " .. index, start = Date.fromRome(crowded + (14 + index) * hour) })
    end
    view.focus, view.day = crowded, crowded
    view:refresh()
    local reached, pages = {}, 1
    while true do
        for _, title in ipairs(texts(view.agendaEntries, "title")) do
            reached[#reached + 1] = title
        end
        if not (view.sideNext:IsVisible() and view.sideNext:IsEnabled()) then
            break
        end
        stage.press(view.sideNext)
        pages = pages + 1
    end
    equal(
        table.concat(reached, ", "),
        "Evento 1, Evento 2, Evento 3, Evento 4, Evento 5, Evento 6, Evento 7, Evento 8"
    )
    equal(pages, 2)
end)

page("the calendar makes its lines, cards and rows when they are needed", function(core, _, view)
    local function lines()
        local count = 0
        for _, cell in ipairs(view.cells) do
            count = count + #cell.lines
        end
        return count
    end
    equal(lines() + #view.agendaEntries + #view.eventButtons, 0)
    assert(not (view.offline or view.detail or view.lineup or view.form))
    local key = create(core)
    view:refresh()
    equal(lines() .. " " .. #view.agendaEntries, "1 1")
    stage.press(view.modes.buttons[2])
    equal(#view.eventButtons, 1)
    -- An event that is gone leaves no line behind.
    core.calendar:data()[key] = nil
    stage.press(view.modes.buttons[1])
    equal(#texts(view.agendaEntries, "title") + #texts(view.cells[1].lines, "title"), 0)
end)

page("after midnight the calendar shows the new day to who was looking at today", function(core, _, view)
    local start = dayAhead(core, 1) + 10 * hour
    create(core, { title = "Domani", start = Date.fromRome(start), cutoff = Date.fromRome(start) })
    view:refresh()
    equal(view.sideKicker:GetText(), L.calendarTodayKicker)
    equal(#texts(view.agendaEntries, "title"), 0)
    local function toNextDay()
        local rome = Date.toRome(core.platform:serverTime())
        stage.world.now = stage.world.now + Date.day - rome % Date.day + 300
        stage.tick(2)
    end
    toNextDay()
    equal(view.sideKicker:GetText(), L.calendarTodayKicker)
    equal(table.concat(texts(view.agendaEntries, "title"), ", "), "Domani")
    -- Who was looking at another day stays there.
    view.day = view.today + 5 * day
    view.focus = view.day
    view:refresh()
    local title = view.sideTitle:GetText()
    toNextDay()
    equal(view.sideTitle:GetText(), title)
    -- The week and the agenda follow the day too.
    stage.press(view.modes.buttons[2])
    stage.press(view.todayButton)
    for _ = 1, 7 do
        toNextDay()
    end
    equal(view.focus, dayAhead(core, 0))
end)

page("a text with accents never exceeds what the guild accepts", function(core, ui, view)
    view:openForm()
    for name, limit in pairs({ title = 70, location = 70, description = 240, assistant = 72 }) do
        equal(name .. " " .. tostring(view.form.fields[name].maxBytes), name .. " " .. limit + 1)
    end
    ui:navigate("announcements")
    local announcements = ui.announcements
    announcements:startCompose()
    equal(announcements.message.maxBytes, 181)
    -- An announcement is one line: a pasted text may hold more.
    announcements.message:SetText("Stasera raid alle 21. \r\n\r\nPortate le pozioni.")
    stage.press(announcements.save)
    local rows = core.announcements:list(core.platform:serverTime())
    equal(#rows, 1)
    equal(rows[1].text, "Stasera raid alle 21. Portate le pozioni.")
end)

page("after the deadline who signed up changes role from the page", function(core, _, view)
    local at = core.platform:serverTime()
    local key = create(core, { cutoff = at + 600 })
    equal(core.calendar:respond(core.calendar:get(key), "C", "D"), "calendarResponseSaved")
    stage.world.now = stage.world.now + 700
    stage.tick(12)
    view:openEvent(key)
    local function open()
        local states = {}
        for index, button in ipairs(view.rsvp.buttons) do
            states[index] = button:IsEnabled() and addon.CalendarEvent.rsvps[index] or nil
        end
        return states
    end
    equal(addon.CalendarEvent.rsvps[1], "C")
    -- Only the answer already given and the withdrawal stay open.
    equal(addon.count(open()), 2)
    stage.press(view.role.buttons[1])
    stage.press(view.rsvp.buttons[1])
    local answer = core.calendar:get(key).responses[core.character]
    equal(answer.status .. answer.role, "CT")
end)

page("a question about an event closes when the event disappears", function(core, _, view)
    local key = create(core, nil, 4)
    view:openEvent(key)
    view:askRemove(true)
    assert(view.confirm:IsVisible())
    core.calendar:data()[key] = nil
    stage.tick(2)
    equal(view.screen, "board")
    assert(not view.confirm:IsVisible(), "the question stays open")
end)

page("an author withdraws an announcement also without the rank to publish", function(core, ui)
    equal(core.announcements:save("Sabato raid", 24), "announcementSaved")
    ui:navigate("announcements")
    local view = ui.announcements
    local row = view.rows[1]
    assert(row.edit:IsVisible() and row.remove:IsVisible())
    core.policy.displayCan = function()
        return false
    end
    view:refresh()
    local edit, remove = row.edit:IsVisible(), row.remove:IsVisible()
    core.policy.displayCan = nil
    equal(edit, false)
    equal(remove, true)
    stage.press(row.remove)
    equal(#core.announcements:list(core.platform:serverTime()), 0)
end)

page("the menu does not count the events of an organizer who left", function(core, ui)
    local key = receive(core, { kind = "raid", capacity = 10 })
    local function counted()
        ui.railCountCache = nil
        return ui:menuCounts(true).calendar
    end
    equal(counted(), 1)
    local members, owner = core.roster.members, core.calendar:data()[key].current.owner
    local member = members[owner]
    members[owner] = nil
    local after = counted()
    members[owner] = member
    equal(after, 0)
end)

page("an open calendar asks the guild once in five minutes", function(core, _, view)
    stage.world.now = stage.world.now + 300
    stage.tick(1)
    local from = stage.world.now
    local function questions()
        return stage.world:count(from, function(packet)
            return packet.from == stage.player
                and packet.prefix == addon.CalendarWire.prefix
                and packet.message == "H"
        end)
    end
    assert(view.pane:IsVisible() and core:ready())
    stage.tick(200)
    equal(questions(), 0)
    stage.tick(120)
    equal(questions(), 1)
end)

page("a cancelled event says so also among the next ones of the day", function(core, _, view)
    local start = Date.fromRome(dayAhead(core, 2) + 20 * hour)
    local key = create(core, { title = "Molten Core", start = start, cutoff = start })
    equal(core.calendar:cancel(core.calendar:get(key)), "calendarCancelled")
    view:refresh()
    local line = view.upcoming[1]
    assert(line:IsVisible())
    assert(line:GetText():find("Molten Core (annullato)", 1, true), line:GetText())
end)

page("the box of the changes counts one more in words", function(core, _, view)
    local calendar, at = core.calendar, core.platform:serverTime()
    for index = 1, 7 do
        calendar:collectOffline(create(core, { title = "Evento " .. index }), { changed = at })
    end
    view:refresh()
    equal(view.offlineMore:GetText(), L.calendarOfflineMore:format(2))
    stage.press(view.offlineButtons[1])
    view:openBoard()
    equal(view.offlineMore:GetText(), L.calendarOfflineMoreOne)
    stage.press(view.offlineButtons[1])
    view:openBoard()
    equal(view.offlineMore:GetText(), "")
end)

page("the seats of the form stop at the sizes of the event", function(_, _, view)
    view:openForm()
    local form = view.form
    local function buttons()
        view:refresh()
        return ("%d %s %s"):format(
            form.counts.capacity,
            tostring(form.capacity.less:IsEnabled()),
            tostring(form.capacity.more:IsEnabled())
        )
    end
    form:chooseKind("raid")
    equal(buttons(), "10 false true")
    stage.press(form.capacity.more)
    equal(buttons(), "20 true true")
    stage.press(form.capacity.more)
    equal(buttons(), "40 true false")
    form:chooseKind("dungeon")
    form.counts.capacity = 1
    equal(buttons(), "1 false true")
end)

page(
    "a calendar that nobody touches is drawn once a second, and at once for the player",
    function(core, _, view)
        local drawn, draw = 0, view.refreshBoard
        view.refreshBoard = function(...)
            drawn = drawn + 1
            return draw(...)
        end
        stage.tick(3)
        equal(drawn, 3)
        drawn = 0
        view:refresh()
        view:refresh()
        equal(drawn, 2)
        -- An event that arrives is there within the second.
        create(core, { title = "Arrivata adesso" })
        stage.tick(1)
        assert(view.agendaEntries[1]:IsVisible())
        equal(view.agendaEntries[1].title:GetText(), "Arrivata adesso")
        -- The form follows what the player writes.
        view:openForm()
        local form = view.form
        form.patternIndex, drawn = 1, 0
        local preview = form.refreshPreview
        form.refreshPreview = function(...)
            drawn = drawn + 1
            return preview(...)
        end
        stage.tick(3)
        equal(drawn, 6)
    end
)

page("the organizer moves and invites who takes part from the page", function(core, _, view)
    local key = create(core, { capacity = 20 })
    local record, at = core.calendar:get(key), core.platform:serverTime()
    local first
    for guid, member in pairs(core.roster.members) do
        local before = first and core.roster.members[first]
        if guid ~= core.character and (not before or member.target < before.target) then
            first = guid
        end
    end
    -- Twelve signups: one page and a bit.
    local count = 0
    for guid in pairs(core.roster.members) do
        count = count + 1
        if count <= 11 or guid == first then
            record.responses[guid] = {
                owner = core.character,
                id = record.current.id,
                actor = guid,
                revision = 1,
                status = "C",
                role = "D",
                at = guid == first and at - 1 or at,
            }
        end
    end
    record.current.created = at - 60
    view:openEvent(key)
    stage.press(view.participants)
    local total = #core.calendar:lineup(record)
    equal(view.memberPager.count:GetText(), ("1 / %d"):format(math.ceil(total / 10)))
    equal(view.lineupActions[2]:IsVisible(), false)
    stage.press(view.members[1])
    equal(view.selectedMember, first)
    equal(view.lineupActions[2]:IsVisible(), true)
    equal(view.invite:IsEnabled(), true)
    -- On the waiting list nobody is invited.
    stage.press(view.lineupActions[2])
    equal(record.decisions[first].choice, "W")
    equal(view.invite:IsEnabled(), false)
    stage.press(view.lineupActions[1])
    equal(record.decisions[first].choice, "P")
    equal(view.invite:IsEnabled(), true)
    stage.press(view.memberPager.next)
    equal(#texts(view.members, "label"), total - 10)
    stage.press(view.lineupBack)
    equal(view.screen, "detail")
end)
