-- The loot of a raid that is spoken for: soft reserve and hard reserve
-- (RaidReserves, RaidReservesEdits), from the choice to the line on the item.
local addon, World, equal, test, copy = ...
local Reserves, Codec, Event = addon.RaidReserves, addon.CalendarWire, addon.CalendarEvent
local calendar = assert(loadfile("tests/calendar_world.lua"))(addon, World, equal)
local create, noticeCount, guild = calendar.create, calendar.noticeCount, calendar.guild

local raid = "barrowDeeps"
local loot = addon.DungeonCatalogue.lootGroups(raid).items

local function read(core, key)
    return Reserves.read(core, core.calendar:get(key), core.platform:serverTime())
end

local function choose(core, key, id, target)
    return core.calendar:toggleReserve(core.calendar:get(key), id, target)
end

local function rule(core, key, changes)
    return core.calendar:setReserveRules(core.calendar:get(key), changes)
end

-- A raid in two hours with who organizes, two members who come and one who does
-- not answer; `rules` are those of the loot.
local function setup(rules, left)
    local world, players = guild({ { "Leader", 1 }, { "First", 6 }, { "Second", 6 }, { "Silent", 6 } })
    local cores = {}
    for index, player in ipairs(players) do
        cores[index] = world:connect(player)
    end
    world:step(8)
    local start = cores[1].platform:serverTime() + (left or 7200)
    local key = create(cores[1], { kind = "raid", capacity = 10, start = start, cutoff = start })
    world:step(8)
    for index = 2, 3 do
        equal(
            cores[index].calendar:respond(cores[index].calendar:get(key), "C", "D"),
            "calendarResponseSaved"
        )
    end
    if rules then
        rules.raid = rules.raid or raid
        equal(rule(cores[1], key, rules), "reservesSaved")
    end
    world:step(8)
    return world, players, cores, key, start
end

local function advance(world, core, start, left)
    world.now = world.now + start - core.platform:serverTime() - left
    world:step(12)
end

test("the raids start from one or two soft reserves for each member", function()
    equal(Reserves.advised("onyxiasLair"), 1)
    equal(Reserves.advised("barrowDeeps"), 2)
    equal(Reserves.advised("hyjalSummit"), 2)
end)

test("the rows of the loot travel whole and a malformed one is refused", function()
    local guid = "Player-1-0000ABCD"
    for _, row in ipairs({
        { slot = "S", raid = raid, count = 0, hidden = true, manual = true, closed = 90 },
        { slot = "S", hidden = false, manual = false },
        { slot = "H77", item = 77, reason = "T" },
        { slot = "H77", item = 77 },
        { slot = "N77", piece = 77, heir = guid },
        { slot = "N77", piece = 77 },
        { slot = "N77", piece = 77, heir = Reserves.outside("Ospite Lontano"), outsider = "Ospite Lontano" },
        { slot = "V" .. guid, target = guid, items = { 5, 7 }, final = true },
        { slot = "V" .. guid, target = guid, items = {} },
    }) do
        local back = { at = 100 }
        assert(Reserves.unpack(back, Reserves.pack(row)))
        for name, value in pairs(row) do
            if name == "items" then
                equal(table.concat(back.items, ","), table.concat(value, ","))
            else
                equal(back[name], value, name)
            end
        end
    end
    for _, text in ipairs({
        "S|barrowDeeps|6|0|0|0",
        "S|barrowDeeps|1|0|0|101",
        "S|barrowDeeps|1|2|0|0",
        "H|0|T",
        "H|77|",
        "N|77|nobody",
        "N|77|O",
        "N|77|O|x",
        "N|77|-|Ospite",
        "N|0|-",
        "V|nobody|5|0",
        "V|" .. guid .. "|5,5|0",
        "V|" .. guid .. "|1,2,3,4,5,6|0",
        "X|1",
        "",
    }) do
        equal(Reserves.unpack({ at = 100 }, text), false, text)
    end
end)

test("members choose for themselves and everybody sees the same list", function()
    local world, players, cores, key = setup({})
    local first, second = players[2].guid, players[3].guid
    equal(choose(cores[2], key, loot[1]), "reservesSaved")
    equal(choose(cores[2], key, loot[2]), "reservesSaved")
    equal(choose(cores[2], key, loot[3]), "reservesFull")
    equal(choose(cores[3], key, loot[1]), "reservesSaved")
    equal(choose(cores[4], key, loot[1]), "reservesNotIn")
    equal(choose(cores[2], key, 1), "calendarDenied")
    world:step(10)
    for _, core in ipairs(cores) do
        local board = read(core, key)
        equal(board.rules.count, 2)
        equal(#board.byItem[loot[1]], 2)
        equal(board.byItem[loot[2]][1].guid, first)
        equal(board.byGuid[second].valid, 1)
        equal(board.chosen, 2)
        equal(board.missing, 0)
    end
    -- The same press gives it up.
    equal(choose(cores[2], key, loot[1]), "reservesSaved")
    world:step(10)
    equal(#read(cores[4], key).byItem[loot[1]], 1)
    -- Who does not come any more does not count, and is back with the pieces.
    equal(cores[3].calendar:respond(cores[3].calendar:get(key), "N", "D"), "calendarResponseSaved")
    world:step(10)
    equal(read(cores[1], key).byItem[loot[1]], nil)
    equal(cores[3].calendar:respond(cores[3].calendar:get(key), "R", "D"), "calendarResponseSaved")
    world:step(10)
    equal(#read(cores[1], key).byItem[loot[1]], 1)
end)

-- Somebody who comes back and hears nobody yet: what arrives is up to the test.
local function comeBack(world, player, saved)
    player.silenced = true
    local core = world:connect(player, saved)
    world:step(4)
    return core
end

test("who was away when the choices opened again has them all, whoever answers first", function()
    local world, players, cores, key = setup({})
    equal(cores[1].calendar:closeReserves(cores[1].calendar:get(key)), "reservesClosedNow")
    world:step(8)
    -- Away while who organizes opens the choices again and a member uses it.
    local saved = players[4].core.db
    players[4].core = nil
    equal(cores[1].calendar:reopenReserves(cores[1].calendar:get(key)), "reservesSaved")
    world:step(8)
    equal(choose(cores[2], key, loot[1]), "reservesSaved")
    world:step(8)
    local back = comeBack(world, players[4], saved)
    local said = copy(cores[1].calendar:get(key).loot)
    local at = back.platform:serverTime()
    local choice, rules = said["V" .. players[2].guid], said.S
    for _, row in ipairs({ choice, rules }) do
        row.owner, row.id = cores[1].character, cores[1].calendar:get(key).current.id
    end
    -- The member answers first: for this client the choices are still closed.
    equal(back.calendar:acceptAction("L", choice, players[2].guid, at), false)
    equal(#read(back, key).members, 2)
    equal(read(back, key).chosen, 0)
    equal(back.calendar:acceptAction("L", rules, players[1].guid, at), true)
    equal(read(back, key).byItem[loot[1]][1].guid, players[2].guid)
end)

test("an answer that comes before the new date of its event waits for it", function()
    local world, players, cores, key, start = setup({}, 1500)
    local saved = players[3].core.db
    players[3].core = nil
    local later = calendar.draft(cores[1], { kind = "raid", capacity = 10, start = start + 3600 })
    later.cutoff = later.start
    equal(cores[1].calendar:save(later, cores[1].calendar:get(key), 1), "calendarSaved")
    advance(world, cores[1], start, -60)
    equal(cores[4].calendar:respond(cores[4].calendar:get(key), "C", "T"), "calendarResponseSaved")
    world:step(8)
    local back = comeBack(world, players[3], saved)
    local at, moved = back.platform:serverTime(), copy(cores[1].calendar:get(key).current)
    local answer = copy(cores[4].calendar:get(key).responses[players[4].guid])
    answer.owner, answer.id = moved.owner, moved.id
    -- For this client the event has already begun.
    equal(back.calendar:acceptAction("R", answer, players[4].guid, at), false)
    equal(back.calendar:acceptSnapshot(moved, players[1].guid, at), true)
    equal(back.calendar:get(key).responses[players[4].guid].status, "C")
end)

test("only who organizes sets the rules, chooses for others and keeps pieces", function()
    local world, players, cores, key = setup()
    local record = cores[2].calendar:get(key)
    equal(choose(cores[2], key, loot[1]), "reservesNoRaid")
    equal(rule(cores[2], key, { raid = raid }), "calendarDenied")
    equal(rule(cores[1], key, { raid = raid, count = 1 }), "reservesSaved")
    world:step(8)
    equal(cores[2].calendar:keepPiece(record, loot[1], "O"), "calendarDenied")
    equal(choose(cores[2], key, loot[1], players[3].guid), "calendarDenied")
    -- A forged row about somebody else, and rules by a member.
    local at = cores[1].platform:serverTime()
    for _, row in ipairs({
        { slot = "V", target = players[3].guid, items = { loot[1] } },
        { slot = "S", raid = "onyxiasLair" },
        { slot = "H" .. loot[1], item = loot[1], reason = "O" },
    }) do
        row.revision, row.at = 9, at
        local message = Codec.action("L", record.current, row)
        cores[1]:receive(Codec.prefix, cores[1].release:encode(message), "GUILD", players[2].name)
    end
    world:step(4)
    equal(read(cores[1], key).rules.raid, raid)
    equal(next(read(cores[1], key).byItem), nil)
    equal(next(read(cores[1], key).hard), nil)
    -- A member without the addon, chosen for by who organizes.
    equal(choose(cores[1], key, loot[4], players[4].guid), "reservesSaved")
    world:step(8)
    local entry = read(cores[3], key).byItem[loot[4]][1]
    equal(entry.guid, players[4].guid)
    equal(entry.row.actor, players[1].guid)
end)

test("who organizes chooses also for somebody of another guild, by name", function()
    local world, _, cores, key = setup()
    equal(rule(cores[1], key, { raid = raid, count = 1 }), "reservesSaved")
    world:step(8)
    equal(Reserves.outside("x|y"), nil)
    equal(Reserves.outside("12"), nil)
    local target = Reserves.outside("Zunji-Stormblade")
    equal(target, "Ozunji stormblade")
    local record = cores[1].calendar:get(key)
    equal(cores[2].calendar:toggleReserve(record, loot[4], target, "Zunji"), "calendarDenied")
    equal(cores[1].calendar:toggleReserve(record, loot[4], target, "Zunji Stormblade"), "reservesSaved")
    world:step(8)
    local entry = read(cores[3], key).byItem[loot[4]][1]
    equal(entry.outside, true)
    equal(entry.key, "zunji stormblade")
    equal(entry.member.target, "Zunji Stormblade")
    equal(cores[1].calendar:toggleReserve(record, loot[5], target, "Zunji Stormblade"), "reservesFull")
    equal(cores[1].calendar:toggleReserve(record, loot[4], target, "Zunji Stormblade"), "reservesSaved")
    world:step(8)
    equal(read(cores[3], key).byItem[loot[4]], nil)
end)

test("a lower count and a piece the guild keeps later leave the choice, but it does not count", function()
    local world, players, cores, key = setup({ count = 3 })
    for index = 1, 3 do
        equal(choose(cores[2], key, loot[index]), "reservesSaved")
    end
    world:step(8)
    equal(rule(cores[1], key, { count = 1 }), "reservesSaved")
    world:step(8)
    local items = read(cores[3], key).byGuid[players[2].guid].items
    equal(items[1].state .. items[2].state .. items[3].state, "okextraextra")
    equal(cores[1].calendar:keepPiece(cores[1].calendar:get(key), loot[1], "T"), "reservesSaved")
    world:step(8)
    local board = read(cores[2], key)
    items = board.byGuid[players[2].guid].items
    equal(items[1].state .. items[2].state .. items[3].state, "hardokextra")
    equal(board.hard[loot[1]], "T")
    equal(choose(cores[3], key, loot[1]), "reservesHard")
    equal(cores[1].calendar:keepPiece(cores[1].calendar:get(key), loot[1]), "reservesSaved")
    world:step(8)
    equal(next(read(cores[2], key).hard), nil)
    -- A reason of a later version reads as the generic one.
    equal(Reserves.reason("Z"), "O")
    -- No soft reserve at all.
    equal(rule(cores[1], key, { count = 0 }), "reservesSaved")
    world:step(8)
    equal(choose(cores[3], key, loot[5]), "reservesNone")
end)

test("the choices close by themselves a quarter of an hour before the raid", function()
    local world, players, cores, key, start = setup({})
    equal(choose(cores[2], key, loot[1]), "reservesSaved")
    advance(world, cores[1], start, 800)
    equal(read(cores[2], key).rules.closed, true)
    equal(choose(cores[3], key, loot[1]), "reservesClosed")
    -- A row written after the closing is refused, whoever forwards it.
    local record = cores[1].calendar:get(key)
    local row = { slot = "V", target = players[3].guid, items = { loot[2] }, revision = 1 }
    row.at = cores[1].platform:serverTime()
    local message = Codec.action("L", record.current, row)
    cores[1]:receive(Codec.prefix, cores[1].release:encode(message), "GUILD", players[3].name)
    equal(read(cores[1], key).byItem[loot[2]], nil)
    -- Who organizes still can, for the others and not for himself.
    equal(choose(cores[1], key, loot[2], players[3].guid), "reservesSaved")
    equal(choose(cores[1], key, loot[2]), "reservesClosed")
    equal(cores[1].calendar:keepPiece(record, loot[1], "O"), "reservesTaken")
    world:step(8)
    equal(read(cores[2], key).byItem[loot[2]][1].guid, players[3].guid)
end)

test("closing by hand fixes the list for everybody and it can be opened again", function()
    local world, players, cores, key = setup({ manual = true })
    equal(choose(cores[2], key, loot[1]), "reservesSaved")
    world:step(8)
    equal(cores[1].calendar:closeReserves(cores[1].calendar:get(key)), "reservesClosedNow")
    -- A choice that crossed the closing on its way: here it came first.
    local record = cores[4].calendar:get(key)
    local row = { slot = "V", target = players[2].guid, items = { loot[2] }, revision = 2 }
    row.at = cores[1].platform:serverTime() + 1
    world.now = world.now + 1
    local message = Codec.action("L", record.current, row)
    cores[4]:receive(Codec.prefix, cores[4].release:encode(message), "GUILD", players[2].name)
    equal(read(cores[4], key).byItem[loot[2]] ~= nil, true)
    world:step(10)
    for _, core in ipairs(cores) do
        local board = read(core, key)
        equal(board.rules.closed, true)
        equal(board.byItem[loot[2]], nil)
        equal(board.byItem[loot[1]][1].guid, players[2].guid)
    end
    equal(cores[1].calendar:reopenReserves(cores[1].calendar:get(key)), "reservesSaved")
    world:step(8)
    equal(choose(cores[2], key, loot[2]), "reservesSaved")
    world:step(8)
    equal(read(cores[4], key).byItem[loot[2]][1].guid, players[2].guid)
end)

test("a choice that comes before its event waits for it", function()
    local world, players, cores, key = setup({})
    equal(choose(cores[2], key, loot[1]), "reservesSaved")
    world:step(8)
    local record = cores[1].calendar:get(key)
    local rows = Reserves.written(record, players[1].guid)
    local choice = record.loot["V" .. players[2].guid]
    local late = cores[4]
    late.calendar:data(true)[key] = nil
    local function send(row, from)
        local message = Codec.action("L", record.current, row)
        late:receive(Codec.prefix, late.release:encode(message), "GUILD", from.name)
    end
    send(choice, players[2])
    send(rows[1], players[1])
    equal(late.calendar:get(key), nil)
    calendar.inject(late, record.current, players[1])
    -- The answer of who chose comes with its own message.
    late.calendar:get(key).responses[players[2].guid] = record.responses[players[2].guid]
    equal(read(late, key).byItem[loot[1]][1].guid, players[2].guid)
end)

test("who logs in later receives the loot also from a member who did not write it", function()
    local world, players = guild({ { "Leader", 1 }, { "Witness", 6 }, { "Reader", 6 } })
    world:setPresence(players[3], 3)
    local leader, witness = world:connect(players[1]), world:connect(players[2])
    world:step(60)
    local start = leader.platform:serverTime() + 86400
    local key = create(leader, { kind = "raid", capacity = 10, start = start, cutoff = start })
    equal(leader.calendar:respond(leader.calendar:get(key), "C", "D"), "calendarResponseSaved")
    equal(rule(leader, key, { raid = raid, count = 1 }), "reservesSaved")
    equal(choose(leader, key, loot[3]), "reservesSaved")
    equal(leader.calendar:keepPiece(leader.calendar:get(key), loot[9], "B"), "reservesSaved")
    world:step(20)
    equal(read(witness, key).byItem[loot[3]][1].guid, players[1].guid)
    world:logout(players[1])
    world:step(20)
    local reader = world:connect(players[3])
    world:setPresence(players[3], 1)
    world:step(120)
    local board = read(reader, key)
    equal(board.rules.count, 1)
    equal(board.hard[loot[9]], "B")
    equal(board.byItem[loot[3]][1].guid, players[1].guid)
end)

test("a piece the guild keeps may have a name, from who organizes alone", function()
    local world, players, cores, key = setup({})
    local lead, second = cores[1].calendar, players[3].guid
    local function keepFor(core, heir, outsider)
        return core.calendar:keepPieceFor(core.calendar:get(key), loot[1], heir, outsider)
    end
    equal(keepFor(cores[1], second), "calendarDenied", "not kept yet")
    equal(lead:keepPiece(lead:get(key), loot[1], "T"), "reservesSaved")
    equal(keepFor(cores[2], players[2].guid), "calendarDenied")
    equal(keepFor(cores[1], second), "reservesSaved")
    world:step(10)
    for _, core in ipairs(cores) do
        local board = read(core, key)
        equal(board.heirs[loot[1]].guid, second)
        equal(board.hard[loot[1]], "T")
        equal(#board.members, 2, "a name is no choice")
    end
    -- Somebody of another guild.
    equal(keepFor(cores[1], Reserves.outside("Ospite"), "Ospite"), "reservesSaved")
    world:step(10)
    equal(read(cores[2], key).heirs[loot[1]].member.target, "Ospite")
    -- A reason takes the place of the name, and a piece given back forgets it.
    equal(lead:keepPiece(lead:get(key), loot[1], "B"), "reservesSaved")
    world:step(10)
    equal(read(cores[2], key).heirs[loot[1]], nil)
    equal(read(cores[2], key).hard[loot[1]], "B")
    equal(keepFor(cores[1], second), "reservesSaved")
    equal(lead:keepPiece(lead:get(key), loot[1]), "reservesSaved")
    equal(lead:keepPiece(lead:get(key), loot[1], "O"), "reservesSaved")
    world:step(10)
    equal(read(cores[2], key).heirs[loot[1]], nil)
    -- A member cannot write one, not even with a message of their own.
    local event = lead:get(key).current
    local at = cores[2].platform:serverTime()
    local row = { slot = "N" .. loot[1], piece = loot[1], heir = players[2].guid, revision = 9, at = at }
    local kind, action = Codec.decodeAction(Codec.action("L", event, row), at)
    equal(cores[1].calendar:acceptAction(kind, action, players[2].guid, at), false)
end)

test("a version without reserves reads the new message as nothing", function()
    -- The pattern of 3.91.0: an unknown lead ends there, without an error.
    local message = Codec.action(
        "L",
        { owner = "Player-1-0000ABCD", id = ("a"):rep(16) },
        { slot = "S", raid = raid, revision = 1, at = 100 }
    )
    equal(message:sub(1, 2), "L|")
    equal(message:match("^([RP])|"), nil)
    equal(#message < 224, true)
end)

test("an hour before the closing who has not chosen is told once", function()
    local world, _, cores, key, start = setup({}, 14400)
    equal(choose(cores[2], key, loot[1]), "reservesSaved")
    advance(world, cores[1], start, 4800)
    equal(noticeCount(cores[3], "noticeReserves"), 0)
    advance(world, cores[1], start, 4400)
    world:step(60)
    equal(noticeCount(cores[2], "noticeReserves"), 0)
    equal(noticeCount(cores[3], "noticeReserves"), 1)
    equal(noticeCount(cores[4], "noticeReserves"), 0)
end)

test("the item says who has reserved it, or only how many while it is secret", function()
    local world, _, cores, key, start = setup({ count = 1 })
    equal(choose(cores[2], key, loot[1]), "reservesSaved")
    equal(choose(cores[3], key, loot[1]), "reservesSaved")
    equal(cores[1].calendar:keepPiece(cores[1].calendar:get(key), loot[2], "L"), "reservesSaved")
    world:step(8)
    local function rows(core, id)
        return addon.RaidReservesTooltip.new(core):rows(id, core.platform:serverTime())
    end
    local text = addon.L.reserves
    equal(rows(cores[2], loot[1])[1][1], text.bookedBy)
    assert(rows(cores[2], loot[1])[1][2]:find("Second", 1, true))
    equal(rows(cores[2], loot[2])[1][1], text.hard)
    equal(#rows(cores[2], loot[5]), 0)
    -- Who does not come has no line.
    equal(#rows(cores[4], loot[1]), 0)
    equal(rule(cores[1], key, { hidden = true }), "reservesSaved")
    world:step(8)
    equal(rows(cores[2], loot[1])[1][1], text.booked)
    equal(rows(cores[2], loot[1])[1][2], "2")
    -- Closed, and while the raid goes on, the names are there.
    advance(world, cores[1], start, -600)
    equal(rows(cores[2], loot[1])[1][1], text.bookedBy)
end)

test("a raid moved closer keeps what was chosen before", function()
    local world, players, cores, key = setup({}, 14400)
    equal(choose(cores[2], key, loot[1]), "reservesSaved")
    world:step(300)
    local record = cores[1].calendar:get(key)
    local start = cores[1].platform:serverTime() + 300
    local input = calendar.draft(cores[1], { kind = "raid", capacity = 10, start = start, cutoff = start })
    equal(cores[1].calendar:save(input, record, 1), "calendarSaved")
    world:step(8)
    local board = read(cores[3], key)
    equal(board.rules.closed, true)
    equal(board.byItem[loot[1]][1].guid, players[2].guid)
    equal(Event.key(record.current.owner, record.current.id), key)
end)

test("another raid leaves out the pieces kept in the one before, until it is chosen again", function()
    local world, _, cores, key = setup({})
    local kept
    for _, id in ipairs(loot) do
        if #addon.DungeonCatalogue.sources("onyxiasLair", id) == 0 then
            kept = id
            break
        end
    end
    equal(cores[1].calendar:keepPiece(cores[1].calendar:get(key), kept, "T"), "reservesSaved")
    equal(rule(cores[1], key, { raid = "onyxiasLair" }), "reservesSaved")
    world:step(8)
    equal(next(read(cores[1], key).hard), nil)
    equal(next(read(cores[2], key).hard), nil)
    equal(rule(cores[1], key, { raid = raid }), "reservesSaved")
    world:step(8)
    equal(read(cores[2], key).hard[kept], "T")
end)

-- A mount and the shards of The Barrow Deeps: nobody reserves them.
local collected = {
    [280603] = true,
    [277172] = true,
    [277174] = true,
    [277175] = true,
    [277178] = true,
    [277179] = true,
}

test("equipment, recipes and what is for one member can be reserved, the rest cannot", function()
    local core = {
        discord = {
            allLoot = function()
                return false
            end,
        },
    }
    for key in pairs(addon.Squads.raids) do
        for _, id in ipairs(addon.DungeonCatalogue.lootGroups(key).items) do
            equal(Reserves.bookable(core, key, id) == true, collected[id] == nil, key .. " " .. id)
        end
    end
    for key, id in pairs({ barrowDeeps = 279319, hyjalSummit = 16665, onyxiasLair = 22891 }) do
        assert(#addon.DungeonCatalogue.sources(key, id) > 0, id)
    end
end)

test("the administrator lets the whole guild reserve everything, and back", function()
    local world, players, cores, key = setup({ raid = "hyjalSummit" })
    local leader, first, second = cores[1], cores[2], cores[3]
    world:administrator(players[1])
    local mount, piece = 280603, addon.DungeonCatalogue.equipment("hyjalSummit")[1]
    equal(choose(first, key, mount), "reservesKind")
    equal(first.discord:setAllLoot(true), "guildLinkDenied")
    equal(leader.discord:setAllLoot(true), "adminAllLootSaved")
    world:step(8)
    equal(second.discord:allLoot(), true)
    equal(choose(first, key, mount), "reservesSaved")
    equal(choose(first, key, piece), "reservesSaved")
    world:step(8)
    equal(#read(second, key).byItem[mount], 1)
    equal(leader.discord:setAllLoot(false), "adminAllLootSaved")
    world:step(8)
    local guid = players[2].guid
    for _, core in ipairs({ leader, first, second }) do
        local board = read(core, key)
        equal(board.byItem[mount], nil)
        equal(board.byGuid[guid].items[1].state, "kind")
        equal(board.byGuid[guid].valid, 1)
    end
    -- The next choice leaves it behind.
    equal(choose(first, key, addon.DungeonCatalogue.equipment("hyjalSummit")[2]), "reservesSaved")
    equal(#read(first, key).byGuid[guid].items, 2)
end)

-- Two rows for one member: what they chose after a closing they had not heard of, and what
-- who organizes had written for them. They come with the rules in any order.
test("what who organizes chose for a member stays, whatever came first with the closing", function()
    local world, players, cores, key = setup({ manual = true })
    local record, at = cores[1].calendar:get(key), cores[1].platform:serverTime()
    world.now = world.now + 30
    local target = players[2].guid
    local rows = {
        {
            players[1],
            {
                slot = "S",
                raid = raid,
                hidden = false,
                manual = true,
                closed = at + 10,
                revision = 2,
                at = at + 10,
            },
        },
        { players[1], { slot = "V", target = target, items = { loot[1] }, revision = 1, at = at + 20 } },
        { players[2], { slot = "V", target = target, items = { loot[2] }, revision = 2, at = at + 20 } },
    }
    for index, order in ipairs({ { 1, 2, 3 }, { 2, 3, 1 }, { 3, 2, 1 }, { 3, 1, 2 } }) do
        local core = cores[4]
        local own = core.calendar:get(key)
        own.loot, own.spare = { S = record.loot.S }, nil
        for _, which in ipairs(order) do
            local message = Codec.action("L", record.current, rows[which][2])
            core:receive(Codec.prefix, core.release:encode(message), "GUILD", rows[which][1].name)
        end
        local board = read(core, key)
        equal(board.rules.closed, true)
        equal(
            index .. ":" .. tostring(board.byItem[loot[1]] and board.byItem[loot[1]][1].guid),
            index .. ":" .. target
        )
        equal(board.byItem[loot[2]], nil)
    end
end)

test("a choice whose copy is forgotten leaves the other one alone in its place", function()
    local _, players, cores, key = setup({ manual = true })
    local record, at = cores[4].calendar:get(key), cores[4].platform:serverTime()
    local target = players[2].guid
    local mine = { slot = "V" .. target, target = target, items = { loot[1] }, revision = 1, at = at }
    local theirs = { slot = mine.slot, target = target, items = { loot[2] }, revision = 2, at = at }
    mine.actor, theirs.actor = target, players[1].guid
    cores[4].calendar:acceptLoot(record, mine)
    equal(cores[4].calendar:acceptLoot(record, theirs, true), true)
    equal(#Reserves.written(record, target), 1)
    cores[4].calendar:forgetCopies(players[1].guid)
    equal(record.loot[mine.slot], mine)
    equal(next(record.spare), nil)
    equal(#Reserves.written(record, target), 1)
end)
