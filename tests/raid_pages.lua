-- The pages of the guild raids with the window of the addon: who else is on the way to
-- each access (AccessGuild).
local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- The guild of the previews, where each one has said its accesses.
local function start()
    local game = Game.start(addon, World, { guild = true })
    Game.fixtures.entries(game.core)
    return game
end

test("accesses: the column of the guild names who is at the same step and who has the item", function()
    local game = start()
    local ui, L = game.ui, game.runtime.L
    ui:openFromOutside("rewardAccess", "onyxia")
    local view = ui.rewardAccess
    local side = view.guildSide
    assert(side.frame:IsShown() and side.box:IsShown())
    equal(side.rows[1].name:GetText(), "Giulia Estense")
    equal(side.rows[1].value:GetText(), L.accessGuild.online)
    equal(side.total:GetText(), "6")
    equal(view.cards.onyxia.data.foot, L.accessGuild.count.amulet:format(6))
    -- Two at the step under way, one at the last.
    equal(view.steps.rows[3].people:GetText(), L.accessGuild.here[2]:format(2))
    equal(view.steps.rows[4].people:GetText(), L.accessGuild.here[1]:format(1))
    assert(not view.steps.rows[1].people:IsShown())
    -- The name opens the profile.
    side.rows[1]:Click()
    equal(ui.page, "members")
    Game.fixtures.noEntries()
    -- Nobody has said anything: the page is the one of before.
    ui:navigate("rewardAccess", nil, "onyxia")
    view:refresh()
    assert(not side.frame:IsShown() and view.side:IsShown())
    equal(view.cards.onyxia.data.foot, nil)
end)

test("accesses: «Cerca insieme» opens the form with the dungeon and sends nothing", function()
    local game = start()
    local ui, core = game.ui, game.core
    ui:openFromOutside("rewardAccess", "ubrs")
    local view, sent = ui.rewardAccess, 0
    core.groups.publish = function()
        sent = sent + 1
    end
    assert(view.guildSide.find:IsShown(), "no button")
    local searched = view.guildSide.searched
    equal(searched.dungeon, "lowerBlackrockSpire")
    view.guildSide.find:Click()
    equal(ui.page, "groups")
    equal(ui.groups.screen, "form")
    local activity = game.runtime.SignalReader.activity(core.platform, ui.groups.input.activity)
    equal(activity.name, "Lower Blackrock Spire")
    equal(sent, 0)
    -- A dungeon the client does not list has no button, and no error.
    ui:openGroupSearch({ dungeon = "barrowDeeps" })
    equal(ui:canSearchGroup({ dungeon = "barrowDeeps" }), false)
    Game.fixtures.noEntries()
end)

-- A raid of strangers at the door of Onyxia, two days before the one of the guild.
local function atTheDoor()
    local game = Game.start(addon, World, { guild = true })
    local run, core, api = game.runtime, game.core, game.core.platform.api
    local at, me = core.platform:serverTime(), core.character
    core.roster.members[me].level = 60
    local group = { me }
    for index = 2, 10 do
        group[index] = ("Player-9-%08X"):format(index)
    end
    local function number(unit)
        return tonumber(tostring(unit):match("^raid(%d+)$"))
    end
    api.IsInGroup = function()
        return true
    end
    api.IsInRaid = api.IsInGroup
    api.UnitExists = function(unit)
        return number(unit) ~= nil and group[number(unit)] ~= nil
    end
    local guid = api.UnitGUID
    api.UnitGUID = function(unit)
        if number(unit) then
            return group[number(unit)]
        end
        return guid(unit)
    end
    api.GetUnitName = function(unit)
        return "Stranger" .. ("abcdefghijk"):sub(number(unit) or 1, number(unit) or 1)
    end
    -- The week ends in five days.
    api.C_DateAndTime = setmetatable({
        GetSecondsUntilWeeklyReset = function()
            return 5 * 86400
        end,
    }, { __index = api.C_DateAndTime })
    local owner
    for _, member in ipairs(core.roster.namedMembers) do
        owner = owner or member.guid ~= me and member.guid
    end
    local event = {
        id = ("e"):rep(16),
        owner = owner,
        actor = owner,
        kind = "raid",
        title = "Onyxia's Lair",
        location = "",
        description = "",
        created = at - 90,
        changed = at - 90,
        revision = 1,
        start = at + 2 * 86400,
        cutoff = at + 2 * 86400,
        duration = 120,
        capacity = 20,
        minimum = 0,
        maximum = 0,
        tanks = 2,
        healers = 5,
        damage = 13,
        cancelled = false,
    }
    local key = run.CalendarEvent.key(owner, event.id)
    local record = { origin = event, current = event, responses = {}, decisions = {} }
    for other in pairs(core.calendar:data(true)) do
        core.calendar:data(true)[other] = nil
    end
    core.calendar:data(true)[key] = record
    -- At the door, and then far from it.
    local place = { point = run.DungeonEntrance.data("onyxiasLair").doors[1][1] }
    run.Pointer.worldPoint = function(_, map, x, y)
        return { north = -y * 10, west = -x * 10, continent = map }
    end
    run.Pointer.playerPoint = function()
        local point = place.point
        return { north = -point.y * 10 + (place.away or 0), west = -point.x * 10, continent = point.map }
    end
    local elsewhere = game.ui.raidElsewhere
    local function look()
        elsewhere.lookAt = 0
        elsewhere:tick()
        return elsewhere:shown()
    end
    return game, look, { event = event, record = record, group = group, place = place, me = me, key = key }
end

test("at the door of a raid with others: said once, with the evening and the answer", function()
    local game, look, now = atTheDoor()
    local elsewhere, L = game.ui.raidElsewhere, game.runtime.L
    local play, sounds = game.runtime.Sounds.play, 0
    game.runtime.Sounds.play = function(_, name)
        sounds = sounds + (name == "calendar" and 1 or 0)
    end
    equal(look(), true)
    equal(sounds, 1)
    local card = elsewhere.card
    equal(card.raid:GetText(), "Onyxia's Lair")
    equal(card.title:GetText():find("c’è con la gilda", 1, true) ~= nil, true)
    equal(card.state:GetText(), "Mancano 2 giorni · " .. L.raidElsewhere.answers.none)
    -- It waits for the end of a fight, and for who walks some steps away.
    local combat = game.core.platform.inCombat
    game.core.platform.inCombat = function()
        return true
    end
    equal(look(), false)
    game.core.platform.inCombat = combat
    now.place.away = 150
    equal(look(), true)
    equal(sounds, 1, "heard already")
    game.runtime.Sounds.play = play
    card.done:Click()
    equal(elsewhere:shown(), false)
    equal(look(), false)
    -- «Vedi l’evento» opens it.
    elsewhere.core.private:record().raidElsewhere = nil
    now.place.away = 0
    equal(look(), true)
    -- With the joystick LT + View gives it the buttons.
    game.ui:hideNotices()
    local board = game.runtime.GamepadBoards.first(game.ui)
    equal(board.frame, elsewhere.card)
    equal(board.pad().PAD1[1], L.raidElsewhere.done)
    board.pad().PAD3[2]()
    equal(game.ui.page, "calendar")
    equal(look(), false)
end)

test("at the door of a raid with others: silent when it would be of no use", function()
    local game, look, now = atTheDoor()
    local core, run, elsewhere = game.core, game.runtime, game.ui.raidElsewhere
    local function silent(why, change, back)
        change()
        equal(look() and why, false)
        back()
        elsewhere.core.private:record().raidElsewhere = nil
    end
    local function set(target, field, value)
        local before = target[field]
        return function()
            target[field] = value
        end, function()
            target[field] = before
        end
    end
    silent("far from the door", set(now.place, "away", 400))
    silent("who cannot come", set(now.record.responses, now.me, { actor = now.me, status = "N" }))
    silent("the week after", set(now.event, "start", core.platform:serverTime() + 6 * 86400))
    silent("the raid is gathering", set(now.event, "start", core.platform:serverTime() + 1800))
    silent("cancelled", set(now.event, "cancelled", true))
    silent("another raid", set(now.event, "title", "Hyjal Summit"))
    silent("the group of who leads it", set(now.group, 2, now.event.owner))
    silent(
        "already begun",
        set(run.RaidWeek, "own", function()
            return { onyxiasLair = { til = core.platform:serverTime() + 86400 } }
        end)
    )
    silent(
        "no reminders",
        set(core.calendar, "reminderMode", function()
            return "off"
        end)
    )
    -- Half of the group of the guild.
    local others = {}
    for _, member in ipairs(core.roster.namedMembers) do
        if member.guid ~= now.me and member.guid ~= now.event.owner then
            others[#others + 1] = member.guid
        end
    end
    local before = { unpack(now.group) }
    silent("with the guild", function()
        for index = 1, 4 do
            now.group[index + 1] = others[index]
        end
    end, function()
        for index = 1, 10 do
            now.group[index] = before[index]
        end
    end)
    equal(look(), true)
    -- The group becomes the one of the guild: it goes.
    for index = 1, 4 do
        now.group[index + 1] = others[index]
    end
    equal(look(), false)
end)

test("accesses: the next quest of a chain is the first one not done before it", function()
    local world = World.new()
    local player = world:player("Member", 1)
    local core = world:connect(player)
    local done = { [98325] = true, [4903] = true, [4941] = true }
    core.platform.api.C_QuestLog = {
        IsQuestFlaggedCompleted = function(id)
            return done[id] == true
        end,
    }
    local Access = addon.RewardAccess
    equal(Access.toward(core.platform, 4903), 4903)
    local first = Access.toward(core.platform, 6569)
    assert(first ~= 6569 and not done[first], "it says " .. first)
    for _, id in ipairs(addon.DungeonCatalogue.quest(first).all or {}) do
        assert(done[id], first .. " comes after " .. id)
    end
end)
