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
    local event = {
        id = ("d"):rep(16),
        owner = me,
        actor = me,
        kind = "raid",
        title = "The Barrow Deeps",
        location = "The Barrow Deeps",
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
    local function answer(guid, status)
        return { actor = guid, status = status, role = "D", at = at - 60, revision = 1 }
    end
    core.calendar:data(true)[addon.CalendarEvent.key(me, event.id)] = {
        current = event,
        responses = { [guest.guid] = answer(guest.guid, "C"), [away.guid] = answer(away.guid, "N") },
        decisions = {},
    }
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
