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

page("the roster page: in with an evening, out with Esci", function(core, view)
    local own = view.roster.own
    equal(view.name:GetText(), L.goalsNone)
    equal(view.guide:IsShown(), false)
    equal(view.roster.note:GetText(), L.roster.nobody)
    equal(own.action.label:GetText(), L.roster.enter)
    equal(own.action:IsEnabled(), false)
    stage.press(own.chips[2])
    equal(core.raidRoster:of(core.character), false)
    stage.press(own.action)
    local inside, evenings = core.raidRoster:of(core.character)
    equal(inside, true)
    equal(evenings, 2)
    equal(own.action.label:GetText(), L.roster.leave)
    -- The only evening stays; with another one it can go.
    equal(own.chips[2]:IsEnabled(), false)
    stage.press(own.chips[3])
    equal(own.chips[2]:IsEnabled(), true)
    stage.press(own.chips[2])
    equal(select(2, core.raidRoster:of(core.character)), 4)
    stage.press(own.action)
    equal(core.raidRoster:of(core.character), false)
    equal(own.action.label:GetText(), L.roster.enter)
    equal(own.action:IsEnabled(), false)
end)

page("the roster page: the best evening is the day of the new raid", function(core, view, ui)
    local Date = addon.CalendarDate
    local data, at = core.raidRoster:data(true), core.platform:serverTime()
    local member = core.roster.members[core.character]
    local level = member.level
    member.level = 60
    data.members[core.character] = { at = at, changed = at, evenings = 2, roles = "T" }
    view:refresh()
    member.level = level
    equal(view.when:GetText():find("sabato", 1, true) ~= nil, true)
    equal(view.roster.cards[2].total:GetText(), L.roster.ready:format(1))
    stage.press(view.main)
    equal(ui.calendar.form.place, "barrowDeeps")
    equal(select(6, Date.parts(ui.calendar.form.start.civilDay)), 6)
end)

page("the roster page: an officer adds a member and takes it away", function(core, view)
    local target = others(core)[1]
    equal(view.roster.edit:IsShown(), true)
    for _, expected in ipairs({ true, false }) do
        stage.press(view.roster.edit)
        view.picker.choose({ id = target.guid })
        equal(core.raidRoster:of(target.guid), expected)
    end
    view.picker:close()
end)

page("the roster page: who may not create raids has no such button", function(core, view)
    local policy = core.policy
    policy.displayModerates = function()
        return false
    end
    view:refresh()
    local edit, main = view.roster.edit:IsShown(), view.main:IsShown()
    policy.displayModerates = nil
    equal(edit, false)
    equal(main, false)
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

page("the roster page: a raid shows each answer, also from outside the roster", function(core, view)
    local data, at = core.raidRoster:data(true), core.platform:serverTime()
    local members, me = others(core), core.character
    local silent, guest, away
    for _, member in ipairs(members) do
        if member.level == 60 then
            silent, guest, away = silent or member, guest or silent and member, guest and member
        end
    end
    data.members[me] = { at = at, changed = at, evenings = 7, roles = "T" }
    data.members[silent.guid] = { at = at, changed = at, evenings = 7, roles = "H" }
    plan(core, {
        [guest.guid] = answer(guest.guid, "C"),
        [away.guid] = answer(away.guid, "N"),
    })
    view:refresh()
    equal(view.guide:IsShown(), true)
    equal(view.roster.planTitle:IsShown(), false)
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
    local data, at, me = core.raidRoster:data(true), core.platform:serverTime(), core.character
    local people = {}
    for _, member in ipairs(others(core)) do
        if member.level == 60 and #people < 5 then
            people[#people + 1] = member.guid
            data.members[member.guid] = { at = at, changed = at, evenings = 7, roles = "D" }
        end
    end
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
