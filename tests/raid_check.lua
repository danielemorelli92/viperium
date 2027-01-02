-- What one has along before a raid (RaidCheck): what counts for each role, what is told
-- to the guild, when, and who is warned.
local addon, World, equal, test = ...
-- Leaving the game and coming back with what was saved.
local Away = assert(loadfile("tests/random_world.lua"))(addon, World)
local calendar = assert(loadfile("tests/calendar_world.lua"))(addon, World, equal)
local bags = assert(loadfile("tests/raid_bags.lua"))()
local Check = addon.RaidCheck
local Codec = Check.codec
local mongoose, dumplings, mana = 13452, 20452, 13444

local function packets(packet)
    return packet.prefix == Check.prefix
end

-- Members in the game and a raid of the first one in `start` seconds. Each one comes, in
-- the role given, with what it carries.
local function guild(rows, start)
    local names = {}
    for index, row in ipairs(rows) do
        names[index] = { row[1], index == 1 and 1 or index + 2 }
    end
    local world, players = calendar.guild(names)
    for index, player in ipairs(players) do
        world:connect(player)
        player.dress = bags(player, rows[index][3] or {})
        player.dress()
    end
    world:step(20)
    local at = players[1].core.platform:serverTime()
    local key = calendar.create(players[1].core, {
        kind = "raid",
        title = "The Barrow Deeps",
        location = "The Barrow Deeps",
        capacity = 10,
        duration = 180,
        start = at + start,
        cutoff = at + start,
    })
    world:step(70)
    for index, player in ipairs(players) do
        if rows[index][2] then
            local service = player.core.calendar
            equal(
                service:respond(service:get(key), rows[index][2]:sub(1, 1), rows[index][2]:sub(2)),
                "calendarResponseSaved"
            )
        end
    end
    world:step(60)
    return world, players, key, at + start
end

local function full(repair)
    return { repair = repair or 100, items = { [mongoose] = 5, [dumplings] = 10 } }
end

local function text(row)
    return row and table.concat(Check.lacks(row), ", ") or "?"
end

test("raid check: what counts for a class in a role", function()
    local data = addon.RaidSupplyData
    local function serves(list, id, classID, role)
        local wants = Check.wants(classID, role)
        for kind in list[id]:gmatch(".") do
            if wants[kind] then
                return true
            end
        end
        return false
    end
    equal(serves(data.drinks, mongoose, 1, "D"), true)
    equal(serves(data.drinks, mongoose, 8, "D"), false)
    equal(serves(data.drinks, mana, 1, "T"), false)
    equal(serves(data.drinks, mana, 3, "D"), true)
    equal(serves(data.drinks, 13455, 1, "T"), true)
    equal(serves(data.drinks, 13455, 1, "D"), false)
    equal(serves(data.foods, 249870, 5, "H"), true)
    equal(serves(data.foods, 249870, 5, "D"), false)
    -- A Druid who does damage may be of the two kinds.
    equal(serves(data.foods, 13931, 11, "D") and serves(data.foods, dumplings, 11, "D"), true)
    for classID = 1, 11 do
        for _, role in ipairs({ "T", "H", "D" }) do
            equal(serves(data.drinks, 13446, classID, role), true)
        end
    end
    for _, list in pairs(data) do
        for id, kinds in pairs(list) do
            assert(kinds:match("^[apshmt]+$"), id)
        end
    end
end)

test("raid check: what the client says, and nothing of what it does not say", function()
    local world, players = guild({ { "Muzio", nil, full() } }, 90000)
    local player = players[1]
    local core, api = player.core, player.core.platform.api
    local found = Check.read(core, "D")
    equal(found.repair, 100)
    equal(found.drinks, 5)
    equal(found.food, 10)
    player.carries = { repair = 0, items = { [mana] = 4 } }
    found = Check.read(core, "D")
    equal(found.repair, 0)
    equal(found.broken, 1)
    -- Mana for a Warrior.
    equal(found.drinks, 0)
    equal(
        text({ repair = found.repair, drinks = false, food = false }),
        "un pezzo rotto, nessuna pozione, nessun cibo"
    )
    equal(text({ repair = 50, drinks = true, food = true }), "")
    equal(text({ repair = 49 }), "riparazioni 49%")
    -- No function, an error or an answer that is no number.
    api.GetInventoryItemDurability = nil
    equal(Check.read(core, "D").repair, nil)
    api.GetInventoryItemDurability = function()
        error("blocked")
    end
    equal(Check.read(core, "D").repair, nil)
    api.C_Item = setmetatable({
        GetItemCount = function()
            return "hidden"
        end,
    }, { __index = api.C_Item })
    found = Check.read(core, "D")
    equal(found.drinks, nil)
    equal(found.food, nil)
    equal(text(found), "")
    assert(world)
end)

test("raid check: the wire says only what the rules allow", function()
    local key = "Player-1-00000001:" .. ("a"):rep(16)
    local function back(row)
        local lead, read = Codec.decodeAction(Codec.encode(key, row))
        equal(lead, "S")
        equal(read.key, key)
        return read
    end
    local row = back({ repair = 34, drinks = false, food = true })
    equal(row.repair, 34)
    equal(row.drinks, false)
    equal(row.food, true)
    row = back({})
    equal(row.repair, nil)
    equal(row.drinks, nil)
    equal(row.food, nil)
    local lead, question = Codec.decodeAction("Q|" .. key .. "|1800000000")
    equal(lead, "Q")
    equal(question.since, 1800000000)
    for _, wrong in ipairs({
        "S|" .. key .. "|101|1|1",
        "S|" .. key .. "|-1|1|1",
        "S|" .. key .. "|5-|1|1",
        "S|" .. key .. "|34|2|1",
        "S|" .. key .. "|34|1",
        "S|" .. key .. "|34|1|1|x",
        "S|Player-1-00000001:zz|34|1|1",
        "Q|somewhere|0",
        "Q|" .. key,
        "Q|" .. key .. "|-1",
        "Q|" .. key .. "|99999999999",
    }) do
        equal(Codec.decodeAction(wrong), nil)
    end
end)

test("raid check: told in the hour before, again only when it changes, gone with the raid", function()
    local world, players, key, start = guild({
        { "Muzio", "CT", full() },
        { "Beta", "CD", { repair = 34, items = { [dumplings] = 3 } } },
        { "Gamma", "RD", full(80) },
        { "Delta", "ND", full() },
        { "Epsilon", nil, full() },
    }, 2 * 3600)
    local lead, beta, delta = players[1].core, players[2], players[4].core
    local function left()
        return start - lead.platform:serverTime()
    end
    -- Too early: nobody has said a word.
    equal(world:count(0, packets), 0)
    equal(lead.raidCheck:data(), nil)
    world.now = world.now + left() - 3600
    local from = world.now
    world:step(90)
    -- Once each, only who comes or is kept for it.
    equal(world:count(from, packets), 3)
    local check = lead.raidCheck
    equal(text(check:of(key, players[2].guid)), "riparazioni 34%, nessuna pozione")
    equal(text(check:of(key, players[3].guid)), "")
    equal(check:of(key, players[4].guid), nil)
    -- The one kept for it is not in the count.
    equal(check:line(key, (lead.calendar:lineup(lead.calendar:get(key)))), "1 su 2 ha tutto")
    equal(delta.raidCheck:line(key, (delta.calendar:lineup(delta.calendar:get(key)))), "1 su 2 ha tutto")
    -- Nothing changes, nothing is said.
    from = world.now
    world:step(600)
    equal(world:count(from, packets), 0)
    -- Some points less are no news; a visit to the smith is, and so is the alchemist.
    players[3].carries.repair = 76
    beta.carries = { repair = 100, items = { [dumplings] = 3, [mongoose] = 1 } }
    world:step(70)
    equal(world:count(from, packets), 1)
    equal(text(check:of(key, beta.guid)), "")
    -- At most every five minutes.
    from, beta.carries = world.now, { repair = 100, items = {} }
    world:step(200)
    equal(world:count(from, packets), 0)
    world:step(200)
    equal(world:count(from, packets), 1)
    equal(text(check:of(key, beta.guid)), "nessuna pozione, nessun cibo")
    -- A quarter of an hour after the beginning nothing is left of it.
    world.now = world.now + left() + Check.late + 30
    world:step(30)
    for _, player in ipairs(players) do
        local data = player.core.raidCheck:data()
        equal(data and next(data), nil)
    end
end)

test("raid check: half an hour before, once, only to who lacks something", function()
    local world, players, key, start = guild({
        { "Muzio", "CT", full() },
        { "Beta", "CD", { repair = 34, items = { [dumplings] = 3, [mongoose] = 1 } } },
        { "Gamma", "UD", {} },
    }, 4000)
    local lead, beta = players[1].core, players[2].core
    local function notices(core)
        return calendar.noticeCount(core, "noticeRaidCheck")
    end
    world.now = world.now + start - lead.platform:serverTime() - 2000
    world:step(60)
    equal(notices(beta), 0)
    world:step(200)
    equal(notices(beta), 1)
    equal(notices(lead), 0)
    equal(notices(players[3].core), 0)
    Away.reload(world, players[2])
    players[2].dress()
    world:step(300)
    equal(notices(players[2].core), 1)
    assert(key)
end)

test("raid check: who organizes and comes late asks once, and keeps it over a reload", function()
    local world, players, key, start = guild({
        { "Muzio", "CT", full() },
        { "Beta", "CD", full(20) },
        { "Gamma", "CD", full() },
    }, 2 * 3600)
    local lead = players[1]
    Away.close(world, lead)
    world:setPresence(lead, 3)
    world.now = world.now + start - players[2].core.platform:serverTime() - 3000
    world:step(120)
    Away.reload(world, lead)
    lead.dress()
    world:setPresence(lead, 1)
    local from = world.now
    world:step(200)
    equal(text(lead.core.raidCheck:of(key, players[2].guid)), "riparazioni 20%")
    equal(text(lead.core.raidCheck:of(key, players[3].guid)), "")
    local function questions(packet)
        return packets(packet) and packet.message:find("Q|", 1, true) ~= nil
    end
    equal(world:count(from, questions), 1)
    -- After another reload it is asked again, and only who spoke meanwhile answers.
    local function answers(packet)
        return packets(packet) and packet.message:find("S|", 1, true) ~= nil
    end
    world:step(200)
    Away.close(world, lead)
    players[2].carries.repair = 100
    world:step(60)
    Away.reload(world, lead)
    lead.dress()
    from = world.now
    world:step(5)
    equal(text(lead.core.raidCheck:of(key, players[2].guid)), "riparazioni 20%")
    world:step(200)
    equal(world:count(from, questions), 1)
    -- Its own, the one of who changed and nobody else's.
    equal(world:count(from, answers), 2)
    equal(text(lead.core.raidCheck:of(key, players[2].guid)), "")
end)

test("raid check: nobody speaks for another, nor for another raid or hour", function()
    local world, players, key, start =
        guild({ { "Muzio", "CT", full() }, { "Beta", "CD", full() }, { "Gamma" } }, 7200)
    local lead = players[1].core
    local check, at = lead.raidCheck, lead.platform:serverTime()
    local row = { key = key, repair = 1, drinks = false, food = false }
    local beta, gamma = players[2].guid, players[3].guid
    local function said(actor, when, channel)
        check:acceptAction("S", row, actor, when, channel or "GUILD", 0)
        return check:of(key, actor) ~= nil
    end
    equal(said(beta, at), false)
    equal(said(beta, start - 1800, "WHISPER"), false)
    equal(said("Player-9-00000009", start - 1800), false)
    equal(said(beta, start + Check.late), false)
    equal(said(beta, start - 1800), true)
    -- Who does not come may have said it a moment before: it is in no count.
    equal(said(gamma, start - 1800), true)
    equal(
        check:line(key, (lead.calendar:lineup(lead.calendar:get(key)))),
        "0 su 1 hanno tutto, di uno non si sa"
    )
    assert(world)
end)
