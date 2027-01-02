-- Raid di gilda with the roster, in the whole window: entering, the evenings,
-- leaving, the officer's hand and the answers to a raid (tests/preview_world.lua).
local addon, World, equal, test = ...
local L = addon.L
local stage

local function page(name, run)
    test(name, function()
        stage = stage or assert(loadfile("tests/preview_world.lua"))()(addon, World)
        local core, ui, client = stage.core, stage.ui, stage.client
        local calendar, roster = core.guild.calendar, core.guild.raidRoster
        core.guild.calendar, core.guild.raidRoster = {}, nil
        stage.resize(1120, 720)
        ui:navigate("overview")
        ui:navigate("goals")
        client.settle()
        local ok, problem = xpcall(function()
            run(core, ui.goals, ui)
        end, debug.traceback)
        local reported = client.errors[1]
        client.errors = {}
        core.guild.calendar, core.guild.raidRoster = calendar, roster
        stage.tick(1)
        if not ok then
            error(problem, 0)
        end
        equal(reported, nil)
    end)
end

local function others(core)
    local rows = {}
    for _, member in ipairs(core.roster.namedMembers) do
        if member.guid ~= core.character then
            rows[#rows + 1] = member
        end
    end
    return rows
end

-- A roster with who is in it, `{ guid = role }`, and who asks to come in.
local function roster(core, content, inside, asking)
    local data, at = core.raidRoster:data(true), core.platform:serverTime()
    local index = 0
    for _ in pairs(data.rosters) do
        index = index + 1
    end
    local id = addon.RosterWire.id(at - 86400 + index, core.character)
    data.rosters[id] = {
        id = id,
        changed = at - 3600,
        content = content,
        name = content == "onyxiasLair" and "Onyxia" or "The Barrow Deeps",
        seats = { T = 2, H = 2, D = 6 },
        leads = { core.character },
        state = "o",
        decisions = {},
        asks = {},
        gone = {},
    }
    for guid, role in pairs(inside or {}) do
        data.rosters[id].decisions[guid] = { at = at - 3600, inside = true, role = role }
    end
    for _, guid in ipairs(asking or {}) do
        local word = addon.RosterWeek.new()
        word.changed, word.week, word.roles = at - 1800, 0, "D"
        word.rosters = { [id] = { left = 0, asked = at - 1800 } }
        data.words[guid] = word
    end
    return id
end

local function standing(core, id, guid)
    return (core.raidRoster:standing(core.raidRoster:get(id), guid or core.character))
end

-- As one of the guild who decides nothing.
local function asMember(core, run)
    core.calendar.canCreate = function()
        return false
    end
    local ok, problem = pcall(run)
    core.calendar.canCreate = nil
    if not ok then
        error(problem, 0)
    end
end

page("the roster page: who decides makes the first one in its form", function(core, view)
    equal(view.name:GetText(), L.roster.none)
    equal(view.when:GetText(), L.roster.noneOfficer)
    equal(view.week.frame:IsShown(), true)
    equal(view.week.action:IsShown(), false)
    stage.press(view.main)
    local form = view.form
    equal(form.frame:IsShown(), true)
    equal(view.scroll:IsShown(), false)
    equal(form.name:GetText(), "The Barrow Deeps")
    -- Another content writes another name and its seats; an own name stays.
    stage.press(form.content.buttons[3])
    equal(form.name:GetText(), "Onyxia's Lair")
    equal(form.draft.seats.T, addon.CalendarPlan.seats.onyxiasLair[2])
    form.name:SetText("Giovani draghi")
    stage.press(form.content.buttons[1])
    equal(form.name:GetText(), "Giovani draghi")
    form.name:SetText("")
    stage.press(form.save)
    equal(form.frame:IsShown(), true, "a roster without a name")
    form.name:SetText("Giovani draghi")
    stage.press(form.save)
    equal(form.frame:IsShown(), false)
    equal(view.name:GetText(), "Giovani draghi")
    equal(view.second.label:GetText(), L.roster.change)
    -- Changed, then closed for good.
    stage.press(view.second)
    equal(form.name:GetText(), "Giovani draghi")
    stage.press(form.open.buttons[2])
    stage.press(form.save)
    equal(view.shown.roster.state, "s")
    equal(view.week.action:IsShown(), false)
    view:openForm(view.shown.roster)
    form:askClose()
    equal(#core.raidRoster:list(), 1)
    stage.press(form.confirm.buttons[2])
    equal(view.name:GetText(), L.roster.none)
end)

page("the roster page: the evenings, the proposal and the way back", function(core, view)
    local id = roster(core, "barrowDeeps")
    asMember(core, function()
        view:refresh()
        local week = view.week
        equal(view.main:IsShown() or view.second:IsShown() or view.new:IsShown(), false)
        equal(view.roster.edit:IsShown(), false)
        equal(week.action.kind, "primary")
        equal(week.chips[2].state, "unsaid")
        stage.press(week.chips[2])
        equal(week.chips[2].state, "can")
        equal(standing(core, id), "out", "an evening asks for nothing")
        stage.press(week.action)
        equal(standing(core, id), "asked")
        equal(week.words:GetText(), L.roster.sent)
        equal(week.action.label:GetText(), L.roster.takeBack)
        stage.press(week.chips[2])
        equal(week.chips[2].state, "no")
        stage.press(week.chips[3])
        -- The hours open under the line, for every evening or for one.
        equal(week.panel:IsShown(), false)
        stage.press(week.hours)
        equal(week.panel:IsShown(), true)
        stage.press(week.from.more)
        equal(core.raidRoster:week(core.character).from, 43)
        stage.press(week.scopes[3])
        stage.press(week.till.less)
        local _, _, till = addon.RosterWeek.read(core.raidRoster:week(core.character), week.today + 2)
        equal(till, 47)
        equal(core.raidRoster:week(core.character).till, 48)
        stage.press(week.action)
        equal(standing(core, id), "out")
    end)
end)

page("the roster page: an officer lets in, sets aside and takes away", function(core, view)
    local people = others(core)
    local id = roster(core, "dungeon", nil, { people[1].guid, people[2].guid })
    view:refresh()
    local block = view.proposals
    equal(block.frame:IsShown(), true)
    equal(block.title:GetText(), L.roster.proposals[2]:format(2))
    stage.press(block.toggle)
    local first = block.rows[1].entry.guid
    stage.press(block.rows[1].accept)
    equal(standing(core, id, first), "in")
    equal(block.title:GetText(), L.roster.proposals[1])
    local second = block.rows[1].entry.guid
    if block.rows[1].wait:IsShown() then
        stage.press(block.rows[1].wait)
        equal(standing(core, id, second), "later")
    end
    equal(block.rows[1].wait:IsShown(), false)
    equal(view.roster.rows[1].entry.guid, first)
    for _, expected in ipairs({ "in", "out" }) do
        stage.press(view.roster.edit)
        view.picker.choose({ id = people[3].guid })
        equal(standing(core, id, people[3].guid) == "in", expected == "in")
    end
    view.picker:close()
end)

page("the roster page: an evening becomes the event of that roster", function(core, view, ui)
    local Date, Week, me = addon.CalendarDate, addon.RosterWeek, core.character
    local id, member = roster(core, "barrowDeeps", { [me] = "T" }), core.roster.members[me]
    local other = roster(core, "barrowDeeps")
    local level = member.level
    member.level = 60
    view:choose(id)
    local day = view.shown.today + 2
    core.raidRoster:toggle(day)
    view:refresh()
    equal(view.evenings.cards[1].evening.day, day)
    equal(view.evenings.cards[1].total:GetText(), L.roster.can[1])
    stage.press(view.evenings.plan)
    member.level = level
    local form = ui.calendar.form
    equal(form.place, "barrowDeeps")
    equal(form.fields.title:GetText(), "The Barrow Deeps")
    equal(form.counts.tanks .. " " .. form.counts.healers .. " " .. form.counts.damage, "2 2 6")
    equal(form.start.civilDay, day * Date.day)
    equal(form.start:value(), Week.moment(day, 42, core.platform:serverTime()))
    stage.press(form.saveButton)
    equal(ui.calendar.message, "calendarSaved")
    local dates = core.raidRoster:dates(core.platform:serverTime())
    equal(#dates, 1)
    equal(dates[1].roster.id, id)
    -- It is the date of its roster alone.
    ui:navigate("goals", nil, id)
    equal(view.shown.date.key, dates[1].key)
    equal(view.evenings.frame:IsShown(), false)
    ui:navigate("goals", nil, other)
    equal(view.shown.date, nil)
end)

page("the roster page: with many rosters the cards turn them", function(core, view)
    local first, second = roster(core, "barrowDeeps"), roster(core, "onyxiasLair")
    local data, at, me = core.raidRoster:data(true), core.platform:serverTime(), core.character
    data.rosters[second].decisions[me] = { at = at, inside = true, role = "D" }
    view:choose(nil)
    equal(view.band:IsShown(), false)
    equal(view.shown.roster.id, second, "the own one comes first")
    stage.press(view.tabs.cards[2])
    equal(view.shown.roster.id, first)
    data.rosters[first].state = "x"
    view:refresh()
    equal(view.shown.roster.id, second, "the page stays on a closed one")
    equal(view.band:IsShown(), true)
end)

local function answer(guid, status, role)
    return { actor = guid, status = status, role = role or "D", revision = 1 }
end

-- A raid four days from now, led by the player, with its answers.
local function plan(core, responses, name)
    local at, me = core.platform:serverTime(), core.character
    local event = {
        id = ("d"):rep(16),
        owner = me,
        actor = me,
        kind = "raid",
        title = name or "The Barrow Deeps",
        location = name or "The Barrow Deeps",
        description = "",
        created = at - 90000,
        changed = at - 90000,
        revision = 1,
        start = at + 4 * 86400,
        cutoff = at + 4 * 86400,
        duration = 180,
        capacity = 10,
        minimum = 0,
        maximum = 0,
        tanks = 2,
        healers = 2,
        damage = 6,
        cancelled = false,
    }
    for _, response in pairs(responses) do
        response.at = at - 60
    end
    core.calendar:data(true)[addon.CalendarEvent.key(me, event.id)] =
        { current = event, responses = responses, decisions = {} }
    return event
end

page("the roster page: a date without a roster is there, and opens its event", function(core, view, ui)
    local first, second = roster(core, "barrowDeeps"), roster(core, "barrowDeeps")
    local key = addon.CalendarEvent.key(core.character, plan(core, {}).id)
    local function row()
        for index = 1, view.goalCount do
            if view.goals[index].entry.name == "The Barrow Deeps" then
                return view.goals[index]
            end
        end
    end
    view:refresh()
    equal(view.shown.date, nil)
    equal(row().entry.count ~= L.goalsNoDate, true)
    stage.press(row())
    equal(ui.page .. " " .. ui.calendar.screen, "calendar detail")
    equal(ui.calendar.key, key)
    ui:navigate("goals")
    -- Once it has its roster, it is on that one alone.
    core.raidRoster:link(key, second)
    view:refresh()
    equal(row(), nil)
    -- The roster on the page is closed by another officer: the first one takes its place,
    -- not the raid of the calendar that has none.
    view:choose(second)
    equal(view.shown.date.key, key)
    core.raidRoster:data().rosters[second].state = "x"
    view:refresh()
    equal(view.shown.roster.id, first)
    equal(row().entry.count ~= L.goalsNoDate, true)
end)

page("the roster page: a raid shows each answer, also from outside the roster", function(core, view)
    local members, me = others(core), core.character
    local silent, guest, away
    for _, member in ipairs(members) do
        if member.level == 60 then
            silent, guest, away = silent or member, guest or silent and member, guest and member
        end
    end
    roster(core, "barrowDeeps", { [me] = "T", [silent.guid] = "H" })
    plan(core, {
        [guest.guid] = answer(guest.guid, "C"),
        [away.guid] = answer(away.guid, "N"),
    })
    view:refresh()
    equal(view.guide:IsShown(), true)
    equal(view.evenings.frame:IsShown(), false)
    local states = {}
    for index = 1, view.roster.used do
        local row = view.roster.rows[index]
        states[row.entry.guid] = row.state:GetText()
    end
    equal(states[silent.guid], L.roster.silent)
    equal(states[guest.guid], L.calendarStates.C)
    -- Who says no from outside the roster is not listed.
    equal(states[away.guid], nil)
    equal(view.roster.captions[#view.roster.captions]:GetText(), L.roster.guests)
end)

page("the roster page: who can enter, who lacks the amulet and who is already in", function(core, view)
    local at, me = core.platform:serverTime(), core.character
    local people, inside = {}, {}
    for _, member in ipairs(others(core)) do
        if member.level == 60 and #people < 5 then
            people[#people + 1] = member.guid
            inside[member.guid] = "D"
        end
    end
    roster(core, "onyxiasLair", inside)
    local function says(has, done, week)
        return { access = { onyxia = { done = done, total = 4, has = has } }, weeks = week or {} }
    end
    local said = {
        [people[1]] = says(true, 4),
        [people[2]] = says(true, 4, { onyxiasLair = { til = at + 5 * 86400 } }),
        [people[3]] = says(false, 1),
        -- The one of the guild goes on that evening.
        [people[4]] = says(true, 4, { onyxiasLair = { til = at + 5 * 86400, guild = true } }),
    }
    core.profiles.memberProfile = function(_, guid)
        return said[guid] and { combat = { entry = said[guid] } } or nil
    end
    local event = plan(core, {
        [people[1]] = answer(people[1], "C", "T"),
        [people[2]] = answer(people[2], "C", "T"),
        [people[3]] = answer(people[3], "N"),
        [people[4]] = answer(people[4], "C", "H"),
    }, "Onyxia's Lair")
    view:refresh()
    local texts, states = L.raidEntry, {}
    for index = 1, view.roster.used do
        states[view.roster.rows[index].entry.guid] = view.roster.rows[index].state:GetText()
    end
    equal(states[people[1]], L.calendarStates.C)
    equal(states[people[2]], texts.untilDay:format("già uccisa", addon.GoalsEntry.day(at + 5 * 86400)))
    -- «Non posso» comes before all the rest.
    equal(states[people[3]], L.calendarStates.N)
    equal(states[people[4]], L.calendarStates.C)
    equal(states[people[5]], texts.unknown)
    local boxes = view.entering.boxes
    equal(boxes[1].number:GetText() .. boxes[2].number:GetText() .. boxes[3].number:GetText(), "201")
    -- Whatever the window every word is there: smaller names, all in the same size, and a
    -- second line.
    for _, size in ipairs({ { 1120, 720 }, { 960, 600 }, { 724, 542 } }) do
        stage.resize(size[1], size[2])
        for index = 1, 3 do
            local box = boxes[index]
            equal(box.name:IsTruncated() or box.info:IsTruncated(), false, "a box is cut")
            equal(box.name.fit.used, boxes[1].name.fit.used)
            equal(26 + box.info:GetStringHeight() < box:GetHeight(), true, "no room for the second line")
        end
    end
    stage.resize(1120, 720)
    -- Who is already in with others does not fill a place.
    equal(view.roster.heads[1].count:GetText(), "1 su 2")
    equal(view.roster.heads[1].lack:GetText(), L.goalsSeatsOne)
    said[people[3]].access.onyxia.has = false
    core.calendar:data(true)[addon.CalendarEvent.key(me, event.id)].responses[people[3]] = nil
    view:refresh()
    equal(boxes[2].number:GetText(), "1")
    -- Nobody has said anything: no box, and no name is called unknown.
    said = {}
    view:refresh()
    equal(view.entering.frame:IsShown(), false)
    for index = 1, view.roster.used do
        equal(view.roster.rows[index].state:GetText() ~= texts.unknown, true)
    end
    core.profiles.memberProfile = nil
end)

page("before the raid: the week of the player, only when it is taken", function(core, _, ui)
    local at, me = core.platform:serverTime(), core.character
    local event = plan(core, {}, "Onyxia's Lair")
    local record = core.calendar:data(true)[addon.CalendarEvent.key(me, event.id)]
    record.loot = { S = { slot = "S", raid = "onyxiasLair", actor = me, at = at - 50, revision = 1 } }
    local named, week = L.raidReady.week, { til = at + 5 * 86400, down = 1 }
    core.profiles.memberProfile = function()
        return { combat = { entry = { access = {}, weeks = { onyxiasLair = week } } } }
    end
    local function row()
        for _, found in ipairs(ui.calendar:readyRows(record, addon.RaidReserves.read(core, record, at), at)) do
            if found.name == named then
                return found.text
            end
        end
    end
    local member = core.roster.members[me]
    local level = member.level
    member.level = 60
    equal(row(), "Già uccisa con un altro gruppo, fino a " .. addon.GoalsEntry.day(week.til))
    week.til = event.start - 1
    equal(row(), nil)
    member.level = level
    core.profiles.memberProfile = nil
end)

page("two events at the same hours: the player keeps one", function(core, _, ui)
    local at, me = core.platform:serverTime(), core.character
    local first = plan(core, { [me] = answer(me, "C", "D") })
    local data, Event = core.calendar:data(true), addon.CalendarEvent
    local second = {}
    for key, value in pairs(first) do
        second[key] = value
    end
    second.id, second.title, second.start = ("e"):rep(16), "Onyxia's Lair", first.start + 3600
    second.cutoff = second.start
    local old, new = Event.key(me, first.id), Event.key(me, second.id)
    data[new] = { current = second, origin = second, responses = {}, decisions = {} }
    data[old].origin = first
    ui:navigate("calendar", nil, new)
    local view = ui.calendar
    local function status(key)
        local own = data[key].responses[me]
        return own and own.status
    end
    view:respond(data[new], "C", "D")
    equal(view.confirm:IsShown(), true)
    equal(status(new), nil, "nothing is answered before the choice")
    equal(addon.PadParts.coming(core, data[new], function() end), nil)
    stage.press(view.confirm.buttons[2])
    equal(status(new), "C")
    equal(status(old), "N")
    equal(core.raidRoster:clash(data[new], at), nil)
end)

page("Panoramica: who asks, and the evenings of a new week", function(core)
    local function lines()
        local found = {}
        for _, row in ipairs(addon.HomeWaiting.list(core, core.platform:serverTime())) do
            found[row.icon] = row
        end
        return found
    end
    local people, me = others(core), core.character
    equal(lines().members, nil)
    local id = roster(core, "dungeon", nil, { people[1].guid })
    for _, member in ipairs(people) do
        if member.level == 60 then
            people.ready = people.ready or member.guid
        end
    end
    core.raidRoster:data(true).words[people.ready] = core.raidRoster:data().words[people[1].guid]
    equal(lines().members.target, id)
    asMember(core, function()
        equal(lines().members, nil)
    end)
    -- The usual evenings ask once a week, only of who is in a roster.
    local at = core.platform:serverTime()
    local today = addon.RosterWeek.today(at)
    core.raidRoster:toggle(today + 1)
    core.raidRoster:propose(id)
    equal(lines().check, nil)
    local word = core.raidRoster:data().words[me]
    word.sure = today - 8
    equal(lines().check.button, L.roster.home.confirm)
    lines().check.run()
    equal(lines().check, nil)
end)
