-- The calendar and the announcements in the whole window: what a player reads
-- and what the buttons do (tests/preview_world.lua).
local addon, World, equal, test = ...
local Date, Event, Words, L = addon.CalendarDate, addon.CalendarEvent, addon.CalendarWords, addon.L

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
        core.settings.calendarMode = nil
        ui:beginAt(function()
            ui:navigate("calendar")
        end)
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

-- Shows the month, the week or the agenda.
local function look(view, mode)
    for index, name in ipairs(view.modeOrder) do
        if name == mode then
            stage.press(view.modes.buttons[index])
        end
    end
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
    look(view, "month")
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
        equal(button(), L.calendarJoinAs:format(L.calendarRoles[case[4]]))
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
    look(view, "month")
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
    equal(#view.eventButtons, 1)
    look(view, "month")
    equal(lines() .. " " .. #view.agendaEntries, "1 1")
    -- An event that is gone leaves no line behind.
    core.calendar:data()[key] = nil
    look(view, "list")
    look(view, "month")
    equal(#texts(view.agendaEntries, "title") + #texts(view.cells[1].lines, "title"), 0)
end)

page("after midnight the calendar shows the new day to who was looking at today", function(core, _, view)
    local start = dayAhead(core, 1) + 10 * hour
    create(core, { title = "Domani", start = Date.fromRome(start), cutoff = Date.fromRome(start) })
    look(view, "month")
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
    look(view, "week")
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

-- The answers that can be given now, as letters.
local function open(view)
    local letters = ""
    for _, code in ipairs(Event.rsvps) do
        local control = view.answers[code]
        letters = letters .. (control:IsVisible() and control:IsEnabled() and code or "")
    end
    return letters
end

-- An answer of another member to an event.
local function respond(core, key, guid, answer, since)
    local record = core.calendar:get(key)
    record.responses[guid] = {
        actor = guid,
        revision = 1,
        status = answer:sub(1, 1),
        role = answer:sub(2),
        at = record.current.created + (since or 0),
    }
end

-- The other members, by name.
local function others(core)
    local guids = {}
    for guid, member in pairs(core.roster.members) do
        guids[#guids + 1] = guid ~= core.character and member.target and guid or nil
    end
    table.sort(guids, function(a, b)
        return core.roster.members[a].target < core.roster.members[b].target
    end)
    return guids
end

page("after the deadline who signed up changes role from the page", function(core, _, view)
    local at = core.platform:serverTime()
    local key = create(core, { cutoff = at + 600 })
    equal(core.calendar:respond(core.calendar:get(key), "C", "D"), "calendarResponseSaved")
    stage.world.now = stage.world.now + 700
    stage.tick(12)
    view:openEvent(key)
    -- Only the answer already given and the withdrawal stay open.
    equal(open(view), "CN")
    equal(view.answerNote:GetText(), L.calendarNoteClosedIn)
    stage.press(view.role.buttons[1])
    local answer = core.calendar:get(key).responses[core.character]
    equal(answer.status .. answer.role, "CT")
    stage.press(view.answers.N)
    equal(core.calendar:get(key).responses[core.character].status, "N")
    -- From here on there is no way back.
    equal(open(view), "N")
    equal(view.answerNote:GetText(), L.calendarClosed)
end)

page("a raid says who is missing and one button answers", function(core, _, view)
    local at = core.platform:serverTime()
    local key = receive(core, {
        kind = "raid",
        capacity = 10,
        tanks = 2,
        healers = 3,
        damage = 5,
        start = at + 8 * day,
        cutoff = at + 8 * day - hour,
    })
    local guids = others(core)
    for index, role in ipairs({ "T", "H", "D", "D", "D", "D", "D" }) do
        respond(core, key, guids[index], "C" .. role)
    end
    view:openEvent(key)
    view:chooseRole(1)
    equal(view.signup.title:GetText(), L.calendarQuestion)
    equal(view.needs:GetText(), "Mancano 1 Tank e 2 Healer")
    equal(view.answers.C.label:GetText(), "Ci sono")
    equal(view.answers.C.kind, "primary")
    equal(open(view), "CURN")
    equal(view.answerNote:GetText(), L.calendarNoteOpen:format(Words.moment(at + 8 * day - hour)))
    local function answered()
        local own = core.calendar:get(key).responses[core.character]
        return own.status .. own.role .. " " .. view.answers.C.label:GetText()
    end
    stage.press(view.answers.C)
    equal(answered(), "CT Ci sei, come Tank")
    equal(view.answers.C.kind, "chosen")
    equal(view.needs:GetText(), "Mancano 2 Healer")
    equal(view.answerNote:GetText(), L.calendarNoteChange:format(Words.moment(at + 8 * day - hour)))
    -- Another role takes the place of the first at once.
    stage.press(view.role.buttons[2])
    equal(answered(), "CH Ci sei, come Healer")
    equal(view.needs:GetText(), "Mancano 1 Tank e 1 Healer")
    -- No seat is left for one more of the damage dealers.
    stage.press(view.role.buttons[3])
    equal(answered(), "CD In lista d’attesa")
    equal(view.answers.C.kind, "waiting")
    assert(view.answerNote:GetText():find(L.calendarNoteWaiting, 1, true))
    stage.press(view.answers.U)
    equal(answered(), "UD Ci sono")
    equal(view.others.selected, 1)
    assert(view.answerNote:GetText():find(L.calendarNoteFullRole:format("DPS"), 1, true))
    stage.press(view.answers.N)
    equal(view.others.selected, 3)
end)

page("who cannot come reads why", function(core, _, view)
    local level = core.roster.members[core.character].level
    view:openEvent(receive(core, { kind = "raid", minimum = level + 1 }))
    equal(open(view), "N")
    equal(view.answers.C:IsEnabled(), false)
    equal(view.answerNote:GetText(), L.calendarNoteLevel:format(level, L.calendarLevelFrom:format(level + 1)))
end)

page("an event that is over or cancelled asks nothing", function(core, _, view)
    local key = create(core, { duration = 30 })
    equal(core.calendar:respond(core.calendar:get(key), "C", "D"), "calendarResponseSaved")
    view:openEvent(key)
    equal(view.detailChips[2].label:GetText(), L.calendarStateOpen)
    equal(core.calendar:cancel(core.calendar:get(key)), "calendarCancelled")
    view:refresh()
    equal(open(view) .. tostring(view.role:IsVisible()), "false")
    equal(view.signup.title:GetText(), L.calendarSignup)
    equal(view.answerNote:GetText(), L.calendarNoteWas:format("Ci sono"))
    equal(view.detailChips[2].label:GetText(), L.calendarStateCancelled)
    local soon = core.platform:serverTime() + 600
    local later = create(core, { duration = 30, start = soon, cutoff = soon })
    for _, step in ipairs({ { 700, L.calendarStateRunning }, { 1800, L.calendarStateOver } }) do
        stage.world.now = stage.world.now + step[1]
        stage.tick(12)
        view:openEvent(later)
        equal(view.detailChips[2].label:GetText(), step[2])
    end
    equal(open(view), "")
end)

-- The names and the free seats under each role, as they are on the page.
local function coming(view)
    local rows = {}
    for _, row in ipairs(view.coming.rows) do
        if row:IsVisible() then
            rows[#rows + 1] = row.name:GetText()
        end
    end
    return rows
end

page("who comes to a raid is on its page, by role with the seats still free", function(core, _, view)
    local key = receive(core, { kind = "raid", capacity = 10, tanks = 2, healers = 3, damage = 4 })
    local guids, members = others(core), core.roster.members
    for index, answer in ipairs({ "CT", "CH", "CD", "CD", "UD" }) do
        respond(core, key, guids[index], answer)
    end
    view:openEvent(key)
    local function name(index)
        return members[guids[index]].target
    end
    local free = L.calendarFree
    equal(
        table.concat(coming(view), ", "),
        table.concat({ name(1), free, name(2), free, free, name(3), name(4), free, free }, ", ")
    )
    equal(view.coming.heads[1].count:GetText(), "1 su 2")
    equal(view.coming.count:GetText(), "4 su 10 · 1 posto per qualsiasi ruolo")
    equal(view.coming.link.label:GetText(), L.calendarComingAllCount:format(5))
    -- Side by side in a wide window, one under the other in a narrow one.
    local function tops()
        local first, second = view.coming.heads[1].name:GetTop(), view.coming.heads[2].name:GetTop()
        return first == second
    end
    equal(tops(), true)
    stage.resize(724, 542)
    equal(tops(), false)
    equal(#coming(view), 9)
    -- What does not fit scrolls.
    assert(view.coming:GetHeight() > view.detailScroll:GetHeight() / 2)
    stage.press(view.coming.link)
    equal(view.screen, "lineup")
    -- Many free seats take one line.
    local crowded = receive(core, { kind = "raid", capacity = 40, tanks = 4, healers = 10, damage = 26 })
    view:openEvent(crowded)
    equal(table.concat(coming(view), ", "), "4 posti liberi, 10 posti liberi, 26 posti liberi")
end)

page(
    "the month shows a square for each place kept for a role, on more lines for a raid",
    function(core, _, view)
        look(view, "month")
        view.day = dayAhead(core, 8)
        -- The squares of a raid with two guests: all, the full ones and their lines.
        local function squares(seats)
            seats.kind, seats.start, seats.cutoff = "raid", Date.fromRome(view.day + 21 * hour), view.day
            local key = receive(core, seats)
            respond(core, key, others(core)[1], "CT")
            respond(core, key, others(core)[2], "CD")
            view:refresh()
            stage.client.settle()
            local entry, lines = view.agendaEntries[1], {}
            local drawn, full = 0, 0
            for _, group in pairs(entry.pips.groups) do
                for _, box in ipairs(group.boxes) do
                    if box:IsVisible() then
                        drawn, full = drawn + 1, full + (box.fill:IsShown() and 1 or 0)
                        lines[box:GetTop()] = true
                        assert(box:GetRight() <= view.side:GetRight(), "a square is out of the panel")
                        assert(box:GetBottom() >= entry.warn:GetTop(), "a square is on the text under it")
                    end
                end
            end
            core.calendar:data()[key] = nil
            return ("%d, %d, %d"):format(drawn, full, addon.count(lines))
        end
        equal(squares({ capacity = 10, tanks = 2, healers = 3, damage = 5 }), "10, 2, 1")
        equal(squares({ capacity = 40, tanks = 4, healers = 10, damage = 26 }), "40, 2, 4")
        equal(squares({ capacity = 10, tanks = 1, healers = 1, damage = 3 }), "5, 2, 1")
    end
)

page("a party has no roles: everybody is in one list", function(core, _, view)
    local key = receive(core, { kind = "social", capacity = 40 })
    view:openEvent(key)
    equal(view.role:IsVisible(), false)
    equal(view.coming.none:IsVisible(), true)
    equal(view.needs:GetText(), L.calendarSeatsTaken:format(0, 40))
    stage.press(view.answers.C)
    equal(view.answers.C.label:GetText(), "Ci sei")
    equal(table.concat(coming(view), ", "), core.roster.members[core.character].target)
    equal(view.coming.rows[1].role:GetText(), "")
    -- A dungeon without reserved seats says as what each one comes.
    local dungeon = create(core)
    view:openEvent(dungeon)
    stage.press(view.role.buttons[1])
    stage.press(view.answers.C)
    -- It is at the hours of the party: one of the two is kept.
    stage.press(view.confirm.buttons[2])
    equal(view.coming.rows[1].role:GetText(), "Tank")
end)

-- What a row of the agenda says, from the left.
local function said(row)
    return table.concat({
        row.when:GetText(),
        row.hour:GetText(),
        row.title:GetText(),
        row.seats:IsVisible() and row.seats:GetText() or row.meta:GetText(),
        row.answer.label:GetText(),
    }, " | ")
end

page("the agenda says who is missing and what the player answered", function(core, _, view)
    local start = Date.fromRome(dayAhead(core, 8) + 21 * hour + 120)
    local date = Words.sentence(Words.shortDay(start))
    local key = receive(core, {
        kind = "raid",
        title = "Onyxia's Lair",
        capacity = 10,
        tanks = 1,
        healers = 2,
        damage = 0,
        start = start,
        cutoff = start - hour,
    })
    local party = create(core, {
        kind = "social",
        title = "Festa",
        capacity = 40,
        start = start + day,
        cutoff = start + day,
    })
    view:refresh()
    local raid, second = view.eventButtons[1], view.eventButtons[2]
    equal(said(raid), date .. " | ore 21:02 | Onyxia's Lair | Mancano 1 Tank e 2 Healer | Rispondi")
    equal(said(second):match("Festa.*"), "Festa | 0 su 40 posti | Rispondi")
    -- The button leads to the event, where the answer is given.
    stage.press(raid.answer)
    equal(view.screen .. " " .. view.key, "detail " .. key)
    view:chooseRole(1)
    stage.press(view.answers.C)
    view:openBoard()
    equal(said(raid):match("Mancano.*"), "Mancano 2 Healer | Ci sei, Tank")
    equal(raid.answer.kind, "chosen")
    -- A narrow window has who is missing below the title.
    stage.resize(724, 542)
    equal(raid.seats:IsVisible(), false)
    equal(said(raid):match("Mancano.*"), "Mancano 2 Healer | Ci sei, Tank")
    -- Nothing is asked for an event that is off.
    equal(core.calendar:cancel(core.calendar:get(party)), "calendarCancelled")
    view:refresh()
    equal(second.hour:GetText() .. " " .. second.answer.label:GetText(), "annullato " .. L.calendarDetails)
end)

page("the calendar opens as it was last looked at", function(core, ui, view)
    equal(view.mode, "list")
    look(view, "month")
    ui:navigate("overview")
    ui.calendar = nil
    ui:navigate("calendar")
    equal(ui.calendar.mode, "month")
    equal(ui.calendar.nativeToggle:IsVisible(), true)
    look(ui.calendar, "list")
    equal(core.settings.calendarMode, "list")
    -- The events of the game are beside the month alone.
    equal(ui.calendar.nativeToggle:IsVisible(), false)
end)

page("a day of the month has whole titles, a narrow one the hour alone", function(core, _, view)
    stage.resize(1400, 900)
    create(core, { title = "Spedizione a Maraudon" })
    look(view, "month")
    local line
    for _, cell in ipairs(view.cells) do
        line = cell.lines[1] and cell.lines[1]:IsVisible() and cell.lines[1] or line
    end
    equal(line.title:GetText(), "Spedizione a Maraudon")
    assert(line.title:GetTop() < line.time:GetTop(), "the title is not under the hour")
    stage.resize(724, 542)
    equal(tostring(line.time:IsVisible()) .. tostring(line.title:IsVisible()), "truefalse")
end)

page("Panoramica asks for the answer to the next event and leads to it", function(core, ui, view)
    local start = Date.fromRome(dayAhead(core, 3) + 21 * hour)
    local key = receive(core, {
        kind = "raid",
        title = "Onyxia's Lair",
        capacity = 10,
        tanks = 2,
        healers = 3,
        damage = 5,
        start = start,
        cutoff = start - hour,
    })
    -- The page as it opens: what changes while it is there comes seconds later.
    local function waiting()
        ui:navigate("calendar")
        ui:navigate("overview")
        local row = ui.dashboard.waiting[1]
        return row:IsVisible() and row.entry.page == "calendar" and row or nil
    end
    local row = assert(waiting())
    equal(row.title:GetText(), ("Onyxia's Lair, %s 21:00"):format(Words.shortDay(start)))
    equal(row.meta:GetText(), "Mancano 2 Tank, 3 Healer e 5 DPS")
    equal(row.go.label:GetText(), L.calendarReply)
    stage.press(row.go)
    equal(ui.page, "calendar")
    equal(ui.calendar, view)
    equal(view.screen, "detail")
    equal(view.key, key)
    stage.press(view.answers.R)
    equal(waiting(), nil)
    -- Every event the player comes to is marked in the list below.
    local listed = ui.dashboard.eventsColumn.rows[1]
    equal(listed.check:IsVisible(), false)
    core.calendar:respond(core.calendar:get(key), "C", "D")
    equal(waiting(), nil)
    equal(listed.check:IsVisible(), true)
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
    look(view, "month")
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
        equal(table.concat(texts(view.eventButtons, "title"), ", "), "Arrivata adesso")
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

page("the organizer moves and invites who takes part from the page", function(core, ui, view)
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
    stage.press(view.coming.link)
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
    stage.press(ui.backButton)
    equal(view.screen, "detail")
end)

page("the organizer opens the reserves of a raid and the player books a piece", function(core, _, view)
    local text, Reserves = L.reserves, addon.RaidReserves
    view:plan("barrowDeeps")
    local form = view.form
    form.fields.minimum:SetText("")
    stage.press(form.loot.count.less)
    stage.press(form.saveButton)
    equal(view.screen, "detail")
    local key = view.key
    local record = core.calendar:get(key)
    equal(record.current.kind, "raid")
    equal(record.loot.S.raid, "barrowDeeps")
    equal(record.loot.S.count, 1)
    -- Who does not come cannot book.
    stage.press(view.raidTabs.buttons.reserves)
    equal(view.reserves.help:GetText(), L.reservesNotIn)
    equal(core.calendar:respond(record, "C", "D"), "calendarResponseSaved")
    view:refresh()
    stage.press(view.reserves.filters.buttons.all)
    local rows = view.reserves.list.rows
    equal(rows[1].entry.heading ~= nil, true)
    stage.press(rows[2].action)
    local id = rows[2].entry.id
    equal(view.status:GetText(), L.reservesSaved)
    equal(rows[2].action.label:GetText(), text.drop)
    -- The next is a shard, which nobody reserves; the one after waits its turn.
    equal(rows[3].action:IsShown(), false)
    equal(rows[4].action:IsEnabled(), false)
    equal(view.reserves.cards[1].id, id)
    -- The rules: one more each, a piece kept, closed and opened again.
    stage.press(view.raidTabs.buttons.rules)
    local rules = view.rules
    stage.press(rules.fields.count.more)
    -- The advised count is no choice: another raid brings its own.
    equal(record.loot.S.count, nil)
    stage.press(rules.hardAdd)
    equal(#rules.picker.matches > 0, true)
    local kept = rules.picker.matches[1].id
    stage.press(rules.picker.rows[1])
    equal(record.loot["H" .. kept].reason, "O")
    -- Who has it, by name; then another reason in its place.
    view:pickHeir(kept)
    local heir = rules.picker.matches[1]
    stage.press(rules.picker.rows[1])
    equal(record.loot["N" .. kept].heir, heir.id)
    equal(rules.hardRows[1].reason.selection:find(heir.name, 1, true) ~= nil, true)
    equal(core.calendar:keepPiece(record, kept, "T"), "reservesSaved")
    view:refresh()
    equal(rules.hardRows[1].reason.selection, text.reasons.T)
    stage.press(rules.hardRows[1].drop)
    equal(record.loot["H" .. kept].reason, nil)
    stage.press(rules.close)
    stage.press(view.confirm.buttons[2])
    local at = core.platform:serverTime()
    equal(Reserves.rules(record, at).closed, true)
    equal(rules.close.label:GetText(), text.reopen)
    stage.press(rules.close)
    equal(Reserves.rules(record, core.platform:serverTime()).closed, false)
    -- For another member, who then is on the list.
    stage.press(rules.other)
    local other = rules.picker.matches[1].id
    stage.press(rules.picker.rows[1])
    equal(view.reserveFor, other)
    stage.press(view.reserves.list.rows[2].action)
    equal(record.loot["V" .. other].actor, core.character)
    stage.press(view.reserves.own)
    equal(view.reserveFor, nil)
end)

page("a series of raids gives the raid and its reserves to every date", function(core, _, view)
    view:plan("onyxiasLair")
    view.form.patternIndex, view.form.repeatCount = 2, 3
    view.form:refresh()
    stage.press(view.form.saveButton)
    local dates = 0
    for _, record in pairs(core.calendar:data()) do
        equal(record.loot.S.raid, "onyxiasLair")
        dates = dates + 1
    end
    equal(dates, 3)
end)

-- What the form would save now, in one line.
local function written(form)
    local fields, counts = form.fields, form.counts
    return table.concat({
        fields.title:GetText(),
        fields.location:GetText(),
        fields.minimum:GetText(),
        fields.maximum:GetText(),
        fields.duration:GetText(),
        ("%d: %d %d %d"):format(counts.capacity, counts.tanks, counts.healers, counts.damage),
    }, " | ")
end

local function placeName(core, key)
    return addon.NameCatalog.zoneName(core.platform, addon.CalendarPlan.entry(key).zone)
end

local function choose(form, name)
    for _, control in ipairs(form.which.buttons) do
        if control:IsVisible() and control.label:GetText():find(name, 1, true) then
            return stage.press(control)
        end
    end
    error(name .. " is not offered")
end

page("an event for a dungeon takes five clicks", function(core, _, view)
    create(core, { title = "Maraudon con la gilda", duration = 150 })
    core.calendar:data()[next(core.calendar:data())].current.created = 1
    stage.press(view.create)
    local form = view.form
    equal(written(form), " |  |  |  | 120 | 5: 0 0 0")
    equal(form.fields.title:IsVisible(), false)
    -- Without a dungeon nothing is saved, and the page says what to do.
    stage.press(form.saveButton)
    equal(view.screen, "form")
    equal(view.status:GetText(), L.calendarPickDungeon)
    choose(form, "Maraudon")
    stage.press(form.day.buttons[2])
    stage.press(form.saveButton)
    equal(view.screen, "detail")
    local event = core.calendar:get(view.key).current
    local entry = addon.CalendarPlan.entry("maraudon")
    equal(event.title .. ", " .. event.location, "Maraudon, " .. placeName(core, "maraudon"))
    equal(event.minimum .. " " .. event.maximum, entry.low .. " 0")
    equal(event.capacity .. " " .. event.tanks .. event.healers .. event.damage, "5 113")
    -- The length of the last one; the hour too, for who has created one.
    equal(event.duration, 150)
    equal(Date.midnight(Date.toRome(event.start)), dayAhead(core, 1))
    equal(event.cutoff, event.start)
end)

page("another dungeon leaves what the player wrote", function(core, _, view)
    view:openForm()
    local form = view.form
    local first, second = form.places[1], form.places[2]
    stage.press(form.which.buttons[1])
    form.fields.title:SetText("Serata tranquilla")
    form.counts.damage = 2
    stage.press(form.which.buttons[2])
    local plan = addon.CalendarPlan.fill(core, second)
    equal(form.fields.title:GetText(), "Serata tranquilla")
    equal(form.fields.location:GetText(), plan.location)
    equal(form.fields.minimum:GetText(), tostring(plan.minimum))
    equal(form.counts.damage .. " " .. form.counts.tanks, "2 1")
    -- A level taken away stays away; the last one that is not at hand is.
    form.fields.minimum:SetText("")
    stage.press(form.which.buttons[#form.which.buttons])
    local picked
    for index, row in ipairs(form.zonePicker.matches) do
        if not picked and row.key ~= first and row.key ~= second and index <= #form.zonePicker.rows then
            local offered = false
            for _, key in ipairs(form.places) do
                offered = offered or key == row.key
            end
            if not offered then
                picked = row.key
                stage.press(form.zonePicker.rows[index])
            end
        end
    end
    equal(form.place, assert(picked))
    equal(form.places[#form.places], picked)
    equal(form.fields.minimum:GetText(), "")
    -- Another kind of event keeps the title only because the player wrote it.
    -- The seats start again from its own.
    form:chooseKind("raid")
    form:choosePlace("hyjalSummit")
    equal(form.fields.title:GetText(), "Serata tranquilla")
    equal(form.counts.tanks .. " " .. form.counts.healers .. " " .. form.counts.damage, "2 5 13")
    form:chooseKind("social")
    equal(form.fields.title:GetText() .. form.fields.location:GetText(), "Serata tranquilla")
    equal(form.counts.tanks, 0)
end)

page("a small window offers the dungeons of two lines, the chosen one among them", function(_, _, view)
    stage.resize(724, 542)
    view:openForm()
    local form = view.form
    local buttons = form.which.buttons
    local function shown()
        local count, lines = 0, {}
        for _, control in ipairs(buttons) do
            if control:IsVisible() then
                count = count + 1
                lines[select(5, control:GetPoint(1)) or 0] = true
            end
        end
        local rows = 0
        for _ in pairs(lines) do
            rows = rows + 1
        end
        equal(rows <= 2, true)
        equal(buttons[#buttons]:IsVisible(), true)
        return count
    end
    equal(shown() < #buttons, true)
    for _, key in ipairs({ form.places[5], "ragefireChasm" }) do
        form:choosePlace(key)
        form:refresh()
        shown()
        local entry = addon.CalendarPlan.entry(key)
        local selected
        for index, offered in ipairs(form.offered) do
            selected = offered == key and buttons[index] or selected
        end
        equal(
            assert(selected).label:GetText():find(("%d-%d"):format(entry.low, entry.high), 1, true) ~= nil,
            true
        )
    end
end)

page("a raid takes the seats of the last one like it", function(core, _, view)
    view:plan("hyjalSummit")
    local form = view.form
    local name = addon.DungeonCatalogue.name(core.platform, "hyjalSummit")
    local zone = placeName(core, "hyjalSummit")
    equal(written(form), ("%s | %s | 60 |  | 180 | 20: 2 5 13"):format(name, zone))
    create(core, {
        kind = "raid",
        title = name,
        capacity = 20,
        tanks = 3,
        healers = 6,
        damage = 11,
        duration = 210,
    })
    view:plan("hyjalSummit")
    equal(written(form), ("%s | %s | 60 |  | 210 | 20: 3 6 11"):format(name, zone))
end)

page("an event opened and saved does not change", function(core, _, view)
    local function same(changes, more)
        local key = create(core, changes)
        local record = core.calendar:get(key)
        local before = {}
        for name, value in pairs(record.current) do
            before[name] = value
        end
        view:openForm(record)
        equal(view.form.more, more)
        stage.press(view.form.saveButton)
        for name, value in pairs(core.calendar:get(key).current) do
            if name ~= "revision" and name ~= "changed" then
                equal(name .. " " .. tostring(value), name .. " " .. tostring(before[name]))
            end
        end
        equal(record.loot and record.loot.S, nil)
    end
    local at = core.platform:serverTime()
    local odd = at - at % 3600 + 2 * hour + 420
    -- The place as the versions before wrote it: the name of the dungeon.
    same({ title = "Maraudon", location = "Maraudon", start = odd, cutoff = odd, minimum = 44 }, false)
    same({ title = "Maraudon", location = "Desolace", tanks = 1, healers = 1 }, false)
    same({ title = "Serata Maraudon", location = "Da noi", maximum = 52 }, true)
    same({ title = "Serata di prova" }, true)
    same({ kind = "social", title = "Riunione", start = odd, cutoff = odd }, false)
    same({ kind = "social", title = "Riunione", start = odd, cutoff = odd - 1800 }, true)
    same({ kind = "raid", title = "Onyxia's Lair", capacity = 40 }, true)
end)

page("the form offers four days and shows the one chosen from the month", function(core, _, view)
    view:openForm()
    local form = view.form
    local buttons = form.day.buttons
    equal(buttons[1].label:GetText() .. buttons[2].label:GetText(), "OggiDomani")
    equal(buttons[5].label:GetText(), L.calendarOtherDay)
    local clock = form.start.hour
    form.start:pick(dayAhead(core, 9))
    equal(buttons[5].label:GetText() ~= L.calendarOtherDay, true)
    equal(form.start.hour, clock)
    stage.press(buttons[3])
    equal(form.start.civilDay, dayAhead(core, 2))
    equal(buttons[5].label:GetText(), L.calendarOtherDay)
    -- The day open in the calendar is the one proposed.
    view.day = dayAhead(core, 3)
    view:openForm()
    equal(form.start.civilDay, dayAhead(core, 3))
end)

page("the page of a dungeon opens its event", function(core, ui)
    ui:navigate("activities", nil, { dungeonKey = "maraudon" })
    local button = ui.activities.event
    equal(button:IsVisible(), true)
    ui.activities:chooseChapter("quests")
    stage.press(button)
    equal(ui.calendar.screen, "form")
    equal(ui.calendar.form.place, "maraudon")
    -- Who gives up is again on the page, on the same chapter.
    stage.press(ui.calendar.form.discard)
    equal(ui.page .. " " .. ui.activities.key .. " " .. ui.activities.chapter, "activities maraudon quests")
    equal(ui.calendar.screen, "board")
    -- From the page of a raid of the guild, on the raid it had.
    ui:navigate("goals", nil, "hyjalSummit")
    stage.press(ui.goals.main)
    equal(ui.calendar.form.place, "hyjalSummit")
    stage.press(ui.backButton)
    equal(ui.page .. " " .. ui.goals.shown.raid, "goals hyjalSummit")
    -- A new event of the calendar goes back to the calendar.
    ui:navigate("calendar")
    ui.calendar:openForm()
    stage.press(ui.calendar.form.discard)
    equal(ui.page .. " " .. ui.calendar.screen, "calendar board")
    local allowed = core.calendar.canCreate
    core.calendar.canCreate = function()
        return false
    end
    ui:navigate("activities", nil, { dungeonKey = "maraudon" })
    ui.activities:refresh()
    local shown = button:IsVisible()
    core.calendar.canCreate = allowed
    equal(shown, false)
end)

-- The rows before a raid as they are read: "sign name: text [button]".
local function ready(view)
    local found = {}
    for _, row in ipairs(view.ready and view.ready.rows or {}) do
        if row.name:IsVisible() then
            found[#found + 1] = row.data.icon
                .. " "
                .. row.name:GetText()
                .. ": "
                .. row.text:GetText()
                .. (row.button:IsShown() and " [" .. row.button.label:GetText() .. "]" or "")
        end
    end
    return found
end

page("before a raid the page says what the player still lacks", function(core, ui, view)
    local me, at = core.character, core.platform:serverTime()
    local member, road = core.roster.members[me], addon.BisRoad.of(core)
    local level, count = member.level, road.beforeRaids
    member.level = 60
    function road.beforeRaids()
        return { done = 12, total = 17 }
    end
    local key = create(core, { kind = "raid", capacity = 10, start = at + 3 * day, cutoff = at + 3 * day })
    view:openEvent(key)
    local record = core.calendar:get(key)
    record.responses[me] = nil
    view:refresh()
    -- Without the raid only what is true for every raid.
    equal(table.concat(ready(view), "\n"), "tournaments Pezzi pre-raid: 12 su 17 [Vedi]")
    equal(core.calendar:setReserveRules(record, { raid = "barrowDeeps" }), "reservesSaved")
    view:refresh()
    local rows = ready(view)
    equal(rows[1], "check Livello e accesso: Puoi entrare")
    equal(rows[2], "ring Soft reserve: dopo la risposta")
    equal(rows[4], "classGuide Strategie: il tuo ruolo, boss per boss [Leggi]")
    equal(view.answers.C.kind, "primary")
    -- On the bench the gold goes to the reserves.
    view:answer("U")
    equal(ready(view)[2], "ring Soft reserve: con «Ci sono» o «Riserva»")
    view:answer("R")
    assert(
        ready(view)[2]:find("^ring Soft reserve: 0 di 2 · fino a %l+ %d%d:%d%d %[Scegli%]$"),
        ready(view)[2]
    )
    equal(view.answers.C.kind .. " " .. view.ready.rows[2].button.kind, "secondary primary")
    view:answer("C")
    assert(not view.detailText:GetText():find("ne hai scelte", 1, true))
    stage.press(view.ready.rows[2].button)
    equal(view.screen, "reserves")
    local items = addon.DungeonCatalogue.equipment("barrowDeeps")
    equal(core.calendar:toggleReserve(core.calendar:get(key), items[1], me), "reservesSaved")
    view:openEvent(key)
    assert(ready(view)[2]:find("^ring Soft reserve: 1 di 2 .*%[Cambia%]$"), ready(view)[2])
    equal(core.calendar:toggleReserve(core.calendar:get(key), items[2], me), "reservesSaved")
    view:refresh()
    assert(ready(view)[2]:find("^check Soft reserve: 2 di 2"), ready(view)[2])
    equal(core.calendar:closeReserves(core.calendar:get(key)), "reservesClosedNow")
    view:refresh()
    equal(ready(view)[2], "check Soft reserve: 2 di 2 · chiuse")
    -- A level too low, and the amulet of Onyxia.
    member.level = 58
    equal(core.calendar:setReserveRules(core.calendar:get(key), { raid = "onyxiasLair" }), "reservesSaved")
    view:refresh()
    assert(ready(view)[1]:find("^ring Livello e accesso: Serve il livello 60\n.*%[Vedi%]$"), ready(view)[1])
    stage.press(view.ready.rows[1].button)
    equal(ui.page .. " " .. ui.rewardAccess.target, "rewardAccess onyxia")
    ui:navigate("calendar", nil, key)
    stage.press(view.ready.rows[#ready(view)].button)
    equal(ui.page, "dungeonGuide")
    equal(ui.dungeonGuide.chosen.position, 1)
    ui:navigate("calendar", nil, { reserves = key })
    equal(view.screen, "reserves")
    -- Who does not come, and a raid called off, have nothing to do.
    view:openEvent(key)
    view:answer("N")
    equal(#ready(view), 0)
    view:answer("C")
    assert(#ready(view) > 0)
    equal(core.calendar:cancel(core.calendar:get(key)), "calendarCancelled")
    view:refresh()
    equal(#ready(view), 0)
    local dungeon = create(core)
    view:openEvent(dungeon)
    equal(#ready(view), 0)
    member.level, road.beforeRaids = level, count ~= addon.BisRoad.beforeRaids and count or nil
end)
