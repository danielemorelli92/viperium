local addon, World, equal = ...
-- A guild that plays races, for the tests: its members come, go and miss what
-- is sent; at the end everybody must know the same.
local Model, Codec = addon.CompetitionModel, addon.CompetitionWire

local names = { "Organizer", "Deputy", "Anna", "Bruno", "Carla", "Dario", "Elena", "Fabio" }

local function copy(value)
    if type(value) ~= "table" then
        return value
    end
    local result = {}
    for key, child in pairs(value) do
        result[key] = copy(child)
    end
    return result
end

-- Every catch leaves at once: these tests are not about their number.
local function connect(world, player, db)
    local core = world:connect(player, db)
    core.competitions.catchInterval = 0
    core.competitions.catchAllowance = function()
        return Model.maximumLedger
    end
    return core
end

-- The first leads the guild and organizes, the second is the deputy; those
-- after `online` have not logged in yet.
local function guild(size, online)
    local world, players = World.new(), {}
    for index = 1, size do
        players[index] = world:player(names[index], index <= 2 and index or 6)
        players[index].level = 60
    end
    for index, player in ipairs(players) do
        if index <= (online or size) then
            connect(world, player)
        else
            player.presence = 3
        end
    end
    world:step(8)
    return world, players
end

-- Closes the game of a player and returns what it saves.
local function away(world, player)
    local db = copy(player.core.db)
    world:logout(player)
    return db
end

local function back(world, player, db)
    connect(world, player, db)
    world:setPresence(player, 1)
end

-- What the others send during `run` does not reach the player, as on a
-- loading screen.
local function unheard(world, player, run)
    world.deliver = function(self)
        local core = player.core
        player.core = nil
        World.deliver(self)
        player.core = core
    end
    run()
    world.deliver = nil
end

local function service(player)
    return player.core.competitions
end

local function at(player)
    return player.core.platform:serverTime()
end

local function jump(world, player, time)
    world.now = world.now + time - at(player)
    world:step(2)
end

local function create(world, player, changes)
    local row = {
        title = "Gara di pesca",
        description = "",
        prize = "",
        prizes = { 100, 50, 25 },
        start = at(player) + 60,
        duration = 10,
        kind = 1,
        zone = 41,
        hidden = false,
        teams = 0,
        minimum = 0,
        maximum = 0,
        rules = { { id = 77, points = 1 } },
    }
    for key, value in pairs(changes or {}) do
        row[key] = value
    end
    local status, key = service(player):create(row)
    equal(status, "competitionSaved")
    world:step(4)
    return key
end

-- Enrolls the players, in the given teams, and goes to the start.
local function begin(world, key, players, teams)
    for index, player in ipairs(players) do
        local team = teams and teams[index] or 0
        equal(service(player):join(service(player):get(key), team), "competitionJoined")
    end
    world:step(4)
    jump(world, players[1], service(players[1]):get(key).event.start + 5)
end

local serial = 0
local function catch(player, amount)
    serial = serial + 1
    return service(player):lootScore(1, 77, amount, 41, at(player), "catch" .. serial)
end

local function edit(player, key, changes)
    local record, row = service(player):get(key), {}
    for _, field in ipairs(Model.editable) do
        row[field] = record.event[field]
    end
    for field, value in pairs(changes) do
        row[field] = value
    end
    equal(service(player):edit(record, row), "competitionEdited")
end

local function close(world, player, key, winner)
    local record = service(player):get(key)
    local time = Model.finish(record.event) + Model.reconciliation
    if at(player) < time then
        jump(world, player, time)
        world:step(14)
    end
    local reason = winner and "Spareggio" or ""
    equal(service(player):finalize(record, winner, reason), "competitionFinalized")
    world:step(12)
end

-- Opens the page of the races.
local function ask(world, player)
    service(player).nextProbe = 0
    service(player):touch()
    world:step(12)
end

local function send(player, frames, sender, channel)
    for _, frame in ipairs(frames) do
        player.core:receive(Codec.prefix, player.core.release:encode(frame), channel or "GUILD", sender.name)
    end
end

-- What a player knows of the race: the standings, the winners, the Scaglie
-- and the points of the guild.
local function outcome(player, key)
    local core = player.core
    local record = assert(service(player):get(key), player.name .. " has no race")
    local result = (core.guild.competitionResults or {})[key]
    local lines = { ("%d of %d results"):format(addon.count(record.ledger), record.head) }
    for _, row in ipairs(service(player):standings(record)) do
        lines[#lines + 1] = ("%s: %d points, place %d"):format(row.key, row.total, row.rank)
    end
    local people, balances = {}, select(2, addon.Scaglie.ledger(core.guild))
    for guid, row in pairs(result and result.participants or {}) do
        people[#people + 1] = ("%s %s, %s Scaglie, %d points"):format(
            guid,
            row.won and "won" or "lost",
            balances[guid] or 0,
            service(player):pointTotal(guid)
        )
    end
    table.sort(people)
    lines[#lines + 1] = result and "closed" or "no outcome"
    lines[#lines + 1] = service(player):pointHistoryAvailable() and "with its history" or "without history"
    return table.concat(lines, "\n") .. "\n" .. table.concat(people, "\n")
end

local function agree(players, key)
    local expected = outcome(players[1], key)
    for index = 2, #players do
        if players[index].core then
            equal(
                players[index].name .. "\n" .. outcome(players[index], key),
                players[index].name .. "\n" .. expected
            )
        end
    end
    return expected
end

local function closedBy(players, key)
    local expected = agree(players, key)
    assert(expected:find("\nclosed\nwith its history\n", 1, true), expected)
    return (players[1].core.guild.competitionResults or {})[key]
end

return {
    copy = copy,
    guild = guild,
    away = away,
    back = back,
    unheard = unheard,
    service = service,
    at = at,
    jump = jump,
    create = create,
    begin = begin,
    catch = catch,
    edit = edit,
    close = close,
    ask = ask,
    send = send,
    agree = agree,
    closedBy = closedBy,
}
