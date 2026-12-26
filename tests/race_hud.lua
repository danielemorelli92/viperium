local addon, World, equal, test = ...
local Hud, Model = addon.RaceHud, addon.CompetitionModel

local function guild(names)
    local world, cores, players = World.new(), {}, {}
    for index, name in ipairs(names) do
        players[index] = world:player(name, index == 1 and 1 or 3)
    end
    for index, player in ipairs(players) do
        cores[index] = world:connect(player)
    end
    world:step(20)
    return world, cores, players
end

local function record(owner, at, players, scores, changes)
    local event = {
        id = ("b"):rep(16),
        owner = owner,
        title = "Fixture race",
        start = at - 60,
        duration = 30,
        kind = 5,
        zone = 0,
        teams = 0,
        prizes = { 100, 50, 25 },
        rules = { { id = 1, points = 1 } },
    }
    for key, value in pairs(changes or {}) do
        event[key] = value
    end
    local row = { event = event, players = {}, ledger = {}, index = {} }
    for index, player in ipairs(players) do
        row.players[player.guid] = { at = at - 50, team = event.teams > 0 and (index - 1) % 2 + 1 or 0 }
        if scores[index] > 0 then
            local sequence = #row.ledger + 1
            row.ledger[sequence] = { target = player.guid, delta = scores[index], rule = 1 }
            row.index["e" .. sequence] = sequence
        end
    end
    return row
end

test("the race window reads the own place, gap and prize of a running competition", function()
    local _, cores, players = guild({ "Leader", "Runner", "Chaser", "Fourth" })
    local core = cores[2]
    local at = core.platform:serverTime()
    local row = record(players[1].guid, at, players, { 34, 23, 21, 0 })
    core.guild.competitions = { [Model.key(row.event)] = row }
    local current, key = Hud.current(core, at)
    equal(current, row)
    equal(Hud.current(core, at, { [key] = true }), nil)
    equal(Hud.current(core, row.event.start - 1), nil)
    equal(Hud.current(core, Model.finish(row.event)), nil)
    local state = Hud.read(core, row, at)
    equal(state.points, 23)
    equal(state.rank, 2)
    equal(state.gap, 11)
    equal(state.prize, 50)
    equal(state.below, players[3].guid)
    equal(state.left, 30 * 60 - 60)
    equal(state.gains.e2.points, 23)
    equal(state.gains.e1, nil)
    -- Without points there is no place and nothing at stake.
    cores[4].guild.competitions = core.guild.competitions
    equal(Hud.read(cores[4], row, at).rank, nil)
    -- A competition not joined, cancelled or sealed has no window.
    row.players[core.character] = nil
    equal(Hud.current(core, at), nil)
    row.players[core.character], row.cancelled = { at = at }, { at = at }
    equal(Hud.current(core, at), nil)
    row.cancelled, row.seal = nil, { at = at, sequence = 3 }
    equal(Hud.current(core, at), nil)
end)

test("a hidden race shows only the points the player was told about", function()
    local _, cores, players = guild({ "Leader", "Runner", "Chaser" })
    local core = cores[2]
    local at = core.platform:serverTime()
    local row = record(players[1].guid, at, players, { 9, 5, 1 }, { hidden = true })
    row.personalGains = { [core.character] = { x = 2, y = 3 } }
    local state = Hud.read(core, row, at)
    equal(state.hidden, true)
    equal(state.points, 5)
    equal(state.rank, nil)
    equal(state.gap, nil)
    equal(state.prize, nil)
    equal(state.gains.y.points, 3)
end)

test("a tie at stake follows the balance rule and a team race shows the team", function()
    local _, cores, players = guild({ "Leader", "Runner", "Chaser", "Fourth" })
    local core = cores[2]
    local at = core.platform:serverTime()
    local row = record(players[1].guid, at, players, { 7, 7, 3, 0 })
    -- Equal balances share the place and its prize.
    local state = Hud.read(core, row, at)
    equal(state.rank, 1)
    equal(state.prize, 100)
    -- The rival who already held Scaglie goes ahead.
    core.guild.competitionResults = {}
    local ledger = addon.Scaglie.ledger
    addon.Scaglie.ledger = function()
        return {}, { [players[1].guid] = 40 }
    end
    state = Hud.read(core, row, at)
    addon.Scaglie.ledger = ledger
    equal(state.rank, 2)
    equal(state.prize, 50)
    -- Teams: 1 and 3 against 2 and 4.
    row = record(players[1].guid, at, players, { 7, 7, 3, 1 }, { teams = 2 })
    state = Hud.read(core, row, at)
    equal(state.team, true)
    equal(state.points, 8)
    equal(state.rank, 2)
    equal(state.gap, 2)
end)

test("the race window counts the battlegrounds and stays for who still has to play", function()
    local _, cores, players = guild({ "Leader", "Runner", "Chaser" })
    local core = cores[2]
    local at = core.platform:serverTime()
    local row = record(players[1].guid, at, players, { 0, 40, 30 }, {
        kind = Model.battleground,
        zone = Model.anyBattleground,
        matches = 2,
        scoring = Model.scoring.best,
    })
    row.ledger[1].match, row.ledger[2].match = 1, 1
    core.guild.competitions = { [Model.key(row.event)] = row }
    local late = Model.finish(row.event) + 100
    equal(Hud.current(core, late), row)
    local state = Hud.read(core, row, late)
    equal(state.left, 0)
    equal(state.played, 1)
    equal(state.matches, 2)
    row.ledger[3] = { target = players[2].guid, delta = 25, rule = 1, match = 2 }
    row.index.e3 = 3
    equal(Hud.current(core, late), nil)
    equal(Hud.read(core, row, at).points, 40)
end)
