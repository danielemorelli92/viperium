-- The report of a raid evening as a tab of its event, with the mouse and with the
-- joystick, and the tabs of an event before, during and after it.
local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- A raid of yesterday evening organized by somebody else, with what it was. The player and
-- seven others were there; the one who had said «Ci sono» last was not.
local function yesterday(raid)
    local game = Game.start(addon, World, { guild = true })
    local run, core = game.runtime, game.core
    local at, me, people = core.platform:serverTime(), core.character, { core.character }
    for _, member in ipairs(core.roster.namedMembers) do
        if member.guid ~= me and #people < 9 then
            people[#people + 1] = member.guid
        end
    end
    local name = run.DungeonData.instances[raid].names[1]
    local event = {
        id = ("e"):rep(16),
        owner = people[2],
        actor = people[2],
        kind = "raid",
        title = name,
        location = name,
        description = "",
        created = at - 3 * 86400,
        changed = at - 3 * 86400,
        revision = 1,
        start = at - 86400,
        cutoff = at - 86400,
        duration = 180,
        capacity = 10,
        minimum = 0,
        maximum = 0,
        tanks = 2,
        healers = 2,
        damage = 6,
        cancelled = false,
    }
    local record = { origin = event, current = event, responses = {}, decisions = {} }
    for index, guid in ipairs(people) do
        record.responses[guid] = {
            actor = guid,
            status = "C",
            role = ({ "T", "T", "H", "H" })[index] or "D",
            at = at - 2 * 86400 + index,
            revision = 1,
        }
    end
    local key = run.CalendarEvent.key(event.owner, event.id)
    for other in pairs(core.calendar:data(true)) do
        core.calendar:data(true)[other] = nil
    end
    core.calendar:data(true)[key] = record
    local absent = table.remove(people)
    local report = run.RehearsalCases.raidEvening(core, key, raid, event.start + 240, people)
    return game,
        { key = key, event = event, record = record, report = report, people = people, absent = absent }
end

-- Whether the player is one of who organizes the raids.
local function leads(core, allowed)
    core.policy.displayModerates = function()
        return allowed
    end
end

local function captions(tabs)
    local list = {}
    for index, tab in ipairs(tabs) do
        list[index] = tab[1]
    end
    return table.concat(list, " ")
end

test("report page: its tab comes with the first boss and takes the place of the choices", function()
    local game, raid = yesterday("barrowDeeps")
    local ui, core, event = game.ui, game.core, raid.event
    ui:openFromOutside("calendar", raid.key)
    local view, at = ui.calendar, core.platform:serverTime()
    equal(captions(view:raidTabsOf(raid.record)), "detail report")
    -- Who organizes has no rules to change any more either.
    leads(core, true)
    equal(captions(view:raidTabsOf(raid.record)), "detail report")
    -- While they are in there, also when it takes longer than the event.
    event.start, raid.report.from, raid.report.to = at - 7200, at - 6000, at - 600
    equal(captions(view:raidTabsOf(raid.record)), "detail reserves rules report")
    event.duration = 90
    equal(captions(view:raidTabsOf(raid.record)), "detail reserves rules report")
    leads(core, false)
    equal(captions(view:raidTabsOf(raid.record)), "detail reserves report")
    -- Nobody has told anything: the page that was open goes back to the event.
    view:openRaidTab("report")
    equal(view.screen, "report")
    assert(view.raidTabs.buttons.report:IsShown())
    core.raidReport:data()[raid.key] = nil
    view:refresh()
    equal(view.screen, "detail")
    equal(captions(view:raidTabsOf(raid.record)), "detail reserves")
    assert(not view.raidTabs.buttons.report:IsShown(), "the tab is gone")
end)

test("report page: bosses, who was there, the loot seen and the boss to look at again", function()
    local game, raid = yesterday("barrowDeeps")
    local ui, core, L = game.ui, game.core, game.runtime.L
    local texts = L.raidReport
    leads(core, false)
    ui:openFromOutside("calendar", raid.key)
    local view = ui.calendar
    view:openRaidTab("report")
    local page = view.report
    equal(page.text:GetText(), "6 boss su 9 · 10 presenti, 8 della gilda")
    equal(page.heads.present.count:GetText(), "8 gildani, 2 esterni")
    -- Fallen at the third try, standing after two, never tried.
    local third, seventh, last = page.bosses[3], page.bosses[7], page.bosses[9]
    local function squares(row)
        local shown, full = 0, 0
        for _, square in ipairs(row.squares) do
            shown = shown + (square:IsShown() and 1 or 0)
            full = full + (square:IsShown() and square.fill:IsShown() and 1 or 0)
        end
        return shown .. "/" .. full
    end
    equal(squares(third), "3/1")
    equal(third.dot.hole:IsShown(), false)
    equal(squares(seventh), "2/0")
    equal(seventh.time:GetText(), texts.standing)
    equal(seventh.dot.hole:IsShown(), true)
    equal(squares(last), "0/0")
    equal(last.time:GetText(), texts.untried)
    -- Roles in their order, as each one had answered.
    equal(page.present[1].role:GetText(), L.calendarRoles.T)
    equal(page.present[3].role:GetText(), L.calendarRoles.H)
    equal(page.present[8].role:GetText(), L.calendarRoles.D)
    -- Who did not come is for who organizes.
    equal(page.absent:IsShown(), false)
    leads(core, true)
    view:refresh()
    equal(page.absent:IsShown(), true)
    local name = game.runtime.Widgets.memberName(core.roster.members[raid.absent])
    assert(page.absent:GetText():find(name, 1, true), "no name")
    leads(core, false)
    -- The loot: the bank has no reason.
    equal(page.heads.loot.count:GetText(), "5 pezzi")
    equal(page.loot[2].why:GetText(), "Need 87")
    equal(page.loot[5].who:GetText(), L.lootNight.bankLine)
    equal(page.loot[5].why:GetText(), "")
    -- A piece of another evening in the same raid stays out of it, one of another raid too.
    core.guild.lootLog[1].pieces[1].at = raid.report.from - 5 * 86400
    view:refresh()
    equal(page.heads.loot.count:GetText(), "4 pezzi")
    core.guild.lootLog[1].raid = "onyxiasLair"
    view:refresh()
    equal(page.heads.loot:IsShown(), false)
    equal(page.loot[1]:IsShown(), false)
    -- Who has left the guild counts with the others, without a name.
    core.roster.members[raid.people[8]] = nil
    view:refresh()
    equal(page.heads.present.count:GetText(), "7 gildani, 3 esterni")
    equal(page.present[8]:IsShown(), false)
    -- «Strategia» opens the guide on that boss.
    assert(page.again.text:GetText():find("Ravus", 1, true), "another boss")
    page.again.guide:Click()
    equal(ui.page, "dungeonGuide")
    equal(ui.dungeonGuide.key, "barrowDeeps")
    equal(ui.dungeonGuide.chosen.group.id, page.again.boss)
end)

test("report page: with everybody down the hardest one is seen again, and none after one try", function()
    local game, raid = yesterday("barrowDeeps")
    local view = game.ui.calendar
    game.ui:openFromOutside("calendar", raid.key)
    local bosses = game.runtime.RaidReport.bosses("barrowDeeps")
    for index, boss in ipairs(bosses) do
        raid.report.bosses[boss.id] =
            { tries = index == 4 and 3 or 1, killedAt = raid.report.from + index * 60 }
    end
    view = game.ui.calendar or view
    equal(view:readReport(raid.record, raid.report).next.id, bosses[4].id)
    raid.report.bosses[bosses[4].id].tries = 1
    equal(view:readReport(raid.record, raid.report).next, nil)
    view:openRaidTab("report")
    equal(view.report.again:IsShown(), false)
    -- A boss that took a whole evening has its number, not a row of squares.
    raid.report.bosses[bosses[1].id].tries = 24
    view:refresh()
    equal(view.report.bosses[1].many:GetText(), "24 tentativi")
    equal(view.report.bosses[1].squares[1]:IsShown(), false)
end)

test("report page: every boss of every raid has its page in the guide", function()
    local game = Game.start(addon, World, { guild = true })
    local run = game.runtime
    for raid in pairs(run.Squads.raids) do
        local bosses = run.RaidReport.bosses(raid)
        assert(bosses[1], raid .. " has no boss")
        for _, boss in ipairs(bosses) do
            local group = run.DungeonCatalogue.group(raid, boss.id)
            assert(group, raid .. ": no guide for " .. boss.name)
            local found = false
            for _, stop in ipairs(run.DungeonRoute.stops(raid)) do
                found = found or stop.group == group
            end
            assert(found, raid .. ": no stop for " .. boss.name)
        end
    end
end)

test("report page: with the joystick it is the last chapter and X opens the guide", function()
    local game, raid = yesterday("barrowDeeps")
    local ui, wheel, api = game.ui, game.runtime.GamepadWheel, game.core.platform.api
    api.Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
    api.C_InputInterfaceStyle = {
        GetCurrentStyle = function()
            return 1
        end,
    }
    api.IsKeyDown = function()
        return false
    end
    wheel.ui = ui
    ui:show()
    ui:openTab("calendar")
    wheel.take()
    ui.calendarPad:openEvent(raid.key)
    game.client.settle()
    local function press(button)
        assert(wheel.ear:IsShown(), "nobody hears " .. button)
        wheel.ear:GetScript("OnGamePadButtonDown")(wheel.ear, button)
        wheel.ear:GetScript("OnGamePadButtonUp")(wheel.ear, button)
        game.client.settle()
    end
    local view = ui.calendarPad
    equal(captions(view:chaptersOf(raid.record)), "detail lineup report")
    press("PADRSHOULDER")
    press("PADRSHOULDER")
    equal(view.screen, "report")
    assert(view.report:IsShown() and not view.detail:IsShown())
    press("PAD3")
    equal(ui.page, "dungeonGuide")
    -- B comes back to the evening.
    press("PAD2")
    equal(ui.page, "calendar")
    equal(view.screen, "report")
    press("PADLSHOULDER")
    equal(view.screen, "lineup")
end)
