-- The hour before a raid on the pages: the rows of «Prima del raid», who has everything
-- for who organizes, with the mouse and with the joystick.
local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- A raid in `left` seconds to which the player comes with three others.
local function raid(left, organizes)
    local game = Game.start(addon, World, { guild = true })
    local run, core = game.runtime, game.core
    local at, me, people = core.platform:serverTime(), core.character, {}
    for _, member in ipairs(core.roster.namedMembers) do
        if member.guid ~= me and #people < 3 then
            people[#people + 1] = member.guid
        end
    end
    local name = run.DungeonData.instances.barrowDeeps.names[1]
    local event = {
        id = ("e"):rep(16),
        owner = people[1],
        actor = people[1],
        kind = "raid",
        title = name,
        location = name,
        description = "",
        created = at - 86400,
        changed = at - 86400,
        revision = 1,
        start = at + left,
        cutoff = at + left,
        duration = 180,
        capacity = 10,
        minimum = 0,
        maximum = 0,
        tanks = 2,
        healers = 3,
        damage = 5,
        cancelled = false,
    }
    local record = { origin = event, current = event, responses = {}, decisions = {} }
    for index, guid in ipairs({ people[1], people[2], people[3], me }) do
        record.responses[guid] = {
            actor = guid,
            status = "C",
            role = ({ "T", "H", "D", "D" })[index],
            at = at - 7200 + index,
            revision = 1,
        }
    end
    local key = run.CalendarEvent.key(event.owner, event.id)
    core.calendar:data(true)[key] = record
    core.policy.displayModerates = function()
        return organizes == true
    end
    core.raidCheck.sample = { repair = 34, broken = 0, drinks = 0, food = 12 }
    return game, key, people, me
end

local function rowsOf(view)
    local found = {}
    for _, row in ipairs(view.ready.rows) do
        if row.name:IsVisible() then
            found[row.name:GetText()] = row
        end
    end
    return found
end

test("before a raid: bags and repairs from the day before, with the way to the list", function()
    local game, key = raid(86400 + 600)
    local ui, core = game.ui, game.core
    local texts = game.runtime.L.raidCheck
    ui:openFromOutside("calendar", key)
    local view = ui.calendar
    local found = rowsOf(view)
    equal(found[texts.bags], nil)
    equal(found[texts.repairs], nil)
    local event = core.calendar:get(key).current
    event.start, event.cutoff = event.start - 1200, event.cutoff - 1200
    view:refresh()
    found = rowsOf(view)
    equal(found[texts.bags].text:GetText(), "Nessuna pozione, 12 cibi con bonus")
    equal(found[texts.bags].data.icon, "ring")
    equal(found[texts.repairs].text:GetText(), "Pezzo più consumato: 34%")
    equal(found[texts.repairs].data.alarm, false)
    -- A piece that is broken, and a client that does not say what is in the bags.
    core.raidCheck.sample, core.raidCheck.reading = { repair = 0, broken = 2 }, nil
    view:refresh()
    found = rowsOf(view)
    equal(found[texts.bags], nil)
    equal(found[texts.repairs].text:GetText(), "2 pezzi sono rotti")
    equal(found[texts.repairs].data.alarm, true)
    core.raidCheck.sample, core.raidCheck.reading = {}, nil
    view:refresh()
    equal(rowsOf(view)[texts.repairs], nil)
    core.raidCheck.sample, core.raidCheck.reading = { repair = 100, broken = 0, drinks = 1, food = 1 }, nil
    view:refresh()
    found = rowsOf(view)
    equal(found[texts.bags].text:GetText(), "1 pozione o elisir, 1 cibo con bonus")
    equal(found[texts.bags].data.icon .. " " .. found[texts.repairs].data.icon, "check check")
    -- «Vedi» opens what to carry, also from the quests of the class.
    ui:navigate("classGuide")
    ui.classGuide:chooseMode("quests")
    ui:navigate("calendar", nil, key)
    rowsOf(view)[texts.bags].button:Click()
    equal(ui.page, "classGuide")
    equal(ui.classGuide.section, "gear")
    assert(not ui.classGuide.questMode, "the quests of the class")
end)

test("before a raid: who organizes sees what each one lacks, the others the count", function()
    local game, key, people, me = raid(1700, true)
    local ui, core = game.ui, game.core
    core.raidCheck:data(true)[key] = {
        [people[1]] = { repair = 100, drinks = true, food = true },
        [people[2]] = { repair = 18, drinks = true, food = false },
        [me] = { repair = 34, drinks = false, food = true },
    }
    ui:openFromOutside("calendar", key)
    local view = ui.calendar
    view:openLineup()
    local function lacks()
        local found = {}
        for index, control in ipairs(view.members) do
            local row = view.visibleMembers[index]
            if row and control:IsShown() then
                found[row.guid] = control.lacks:GetText() or ""
            end
        end
        return found
    end
    local found, text = lacks(), view.lineupText:GetText()
    assert(text:find("1 su 3 ha tutto, di uno non si sa", 1, true), text)
    equal(found[people[1]], "")
    equal(found[people[2]], "riparazioni 18%, nessun cibo")
    equal(found[people[3]], "")
    equal(found[me], "riparazioni 34%, nessuna pozione")
    core.policy.displayModerates = function()
        return false
    end
    view:refresh()
    found = lacks()
    assert(view.lineupText:GetText():find("1 su 3 ha tutto", 1, true))
    equal(found[people[2]], "")
    equal(found[me], "riparazioni 34%, nessuna pozione")
    -- Too early, and once the raid has begun, it is the list of always.
    local event = core.calendar:get(key).current
    event.start = event.start + 7200
    event.cutoff = event.start
    view:refresh()
    assert(not view.lineupText:GetText():find("ha tutto", 1, true))
    equal(lacks()[me], "")
end)

test("before a raid: with the joystick the same rows, the list and the way to the guide", function()
    local game, key, people, me = raid(1700, true)
    local ui, core, wheel, api = game.ui, game.core, game.runtime.GamepadWheel, game.core.platform.api
    core.raidCheck:data(true)[key] = {
        [people[1]] = { repair = 100, drinks = true, food = true },
        [me] = { repair = 34, drinks = false, food = true },
    }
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
    local view = ui.calendarPad
    view:openEvent(key)
    game.client.settle()
    local record = core.calendar:get(key)
    local at = core.platform:serverTime()
    local supplies
    for _, action in
        ipairs(
            view:answerActions(
                record,
                core.calendar:seating(record, at),
                at,
                view:readyRows(record, game.runtime.RaidReserves.read(core, record, at), at)
            )
        )
    do
        if action[1] and action[1]:find(game.runtime.L.raidCheck.bags, 1, true) then
            supplies = action[2]
        end
    end
    view:openChapter("lineup")
    game.client.settle()
    equal(view.checked:GetText(), "1 su 2 ha tutto, di 2 non si sa")
    local lineup = core.calendar:lineup(record)
    local _, lacks = view:checkOf(record, lineup, at)
    local entry
    for _, row in ipairs(lineup) do
        entry = row.guid == me and view:lineupEntry(record, row, true, lacks(me)) or entry
    end
    equal(lacks(people[1]), nil)
    assert(entry.text:find("riparazioni 34%, nessuna pozione", 1, true), entry.text)
    assert(supplies, "no way to the list")()
    game.client.settle()
    equal(ui.page, "classGuide")
    equal(ui.classGuide.section, "gear")
end)
