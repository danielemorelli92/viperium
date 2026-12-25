local addon, World, equal, test = ...
local Model, Scaglie, AwardLog = addon.CompetitionModel, addon.Scaglie, addon.AwardLog

-- The administrator, a deputy who organizes and two players, all connected.
local function guild()
    local world = World.new()
    local admin = world:administrator(world:player("Admin", 2))
    local deputy = world:player("Deputy", 1)
    local first, second = world:player("First", 6), world:player("Second", 6)
    local clients = {
        admin = world:connect(admin),
        deputy = world:connect(deputy),
        first = world:connect(first),
        second = world:connect(second),
    }
    world:step(8)
    return world, clients, { admin = admin, deputy = deputy, first = first, second = second }
end

local function setTime(world, core, at)
    world.now = world.now + at - core.platform:serverTime()
    world:step(2)
end

-- A race of the deputy, closed after the results given by hand.
local function race(world, clients, title, prizes, scores, close)
    local a = clients.deputy
    local status, key = a.competitions:create({
        title = title,
        description = "",
        prize = "",
        start = a.platform:serverTime() + 90,
        duration = 5,
        kind = 5,
        zone = 41,
        hidden = false,
        teams = 0,
        minimum = 0,
        maximum = 0,
        rules = { { id = 77, points = 10 } },
        prizes = prizes,
    })
    equal(status, "competitionSaved")
    world:step(8)
    for _, name in ipairs({ "first", "second" }) do
        local core = clients[name]
        equal(core.competitions:join(core.competitions:get(key), 0), "competitionJoined")
    end
    world:step(10)
    local record = a.competitions:get(key)
    setTime(world, a, record.event.start + 5)
    for _, row in ipairs(scores) do
        local target, amount, correction = clients[row[1]].character, row[2], row[3]
        equal(
            a.competitions:score(
                record,
                target,
                77,
                amount,
                correction or "Conferma",
                a.platform:serverTime(),
                41,
                correction ~= nil
            ),
            "competitionSaved"
        )
    end
    world:step(10)
    setTime(world, a, Model.finish(record.event) + Model.reconciliation)
    if close ~= false then
        equal(a.competitions:finalize(record, nil, ""), "competitionFinalized")
    end
    world:step(14)
    return key, record
end

-- The lines of every character add up to what the guild data gives.
local function balanced(core)
    core.awardLog:sync()
    local _, balances = Scaglie.ledger(core.guild)
    for _, person in ipairs(core.awardLog:characters()) do
        equal(person.scaglie, balances[person.guid] or 0)
        equal(person.points, core.competitions:pointTotal(person.guid) or 0)
        local rows = core.awardLog:movements(person.guid)
        equal(rows[1].totalScaglie, person.scaglie)
        equal(rows[1].totalPoints, person.points)
    end
end

test("the award log says when, how much, for which race and by whom", function()
    local world, clients, players = guild()
    local key = race(world, clients, "Prima", { 100, 50, 0 }, {
        { "first", 3 },
        { "second", 2 },
        { "second", -5, "Risultato doppio" },
    })
    local log = clients.admin.awardLog
    balanced(clients.admin)
    local rows = log:movements(players.first.guid)
    equal(#rows, 1)
    equal(rows[1].points, 30)
    equal(rows[1].scaglie, 100)
    equal(rows[1].place, 1)
    local entry = rows[1].race
    equal(entry.title, "Prima")
    equal(entry.owner, players.deputy.guid)
    equal(entry.by, players.deputy.guid)
    equal(entry.late, nil)
    equal(rows[1].at, clients.admin.guild.competitionResults[key].at)
    local second = log:movements(players.second.guid)[1]
    equal(second.points, 15)
    equal(second.place, 2)
    local found = log:evidence(second.race, players.second.guid)
    equal(#found.entries, 2)
    equal(found.entries[2].source, "C")
    equal(found.entries[2].reason, "Risultato doppio")
    equal(found.entries[2].actor, players.deputy.guid)
    -- Nothing changed: no new line.
    equal(log:sync(), false)
    equal(#log:movements(players.first.guid), 1)
end)

test("only the administrator reads the award log and only there it is written", function()
    local world, clients = guild()
    race(world, clients, "Prima", { 100, 0, 0 }, { { "first", 3 } })
    for name, core in pairs(clients) do
        equal(core.awardLog:canView(), name == "admin")
        equal(core.guild.awardLog ~= nil, name == "admin")
    end
end)

test("a deleted race leaves its credit, its withdrawal and its evidence", function()
    local world, clients, players = guild()
    local key = race(world, clients, "Prima", { 100, 0, 0 }, { { "first", 3 }, { "second", 1 } })
    race(world, clients, "Seconda", { 40, 0, 0 }, { { "second", 1 } })
    local admin = clients.admin
    balanced(admin)
    equal(clients.deputy.competitions:remove(key), "competitionRemoved")
    world:step(20)
    equal(admin.guild.competitionResults[key], nil)
    equal(admin.guild.pointLedger[key], nil)
    balanced(admin)
    local rows = admin.awardLog:movements(players.first.guid)
    equal(#rows, 2)
    equal(rows[1].step.what, "removed")
    equal(rows[1].step.by, players.deputy.guid)
    equal(rows[1].scaglie, -100)
    equal(rows[1].points, -30)
    equal(rows[1].totalScaglie, 0)
    equal(rows[1].race.title, "Prima")
    local found = admin.awardLog:evidence(rows[1].race, players.first.guid)
    equal(#found.entries, 1)
    equal(found.entries[1].reason, "Conferma")
    -- Names stay after a character leaves the guild.
    local name = admin.awardLog:name(players.first.guid)
    admin.roster.members[players.first.guid] = nil
    equal(admin.awardLog:name(players.first.guid), name)
end)

test("a race deleted before the log saw it is still written", function()
    local world, clients, players = guild()
    local key = race(world, clients, "Prima", { 100, 0, 0 }, { { "first", 3 } })
    local admin = clients.admin
    admin.guild.awardLog = nil
    admin.competitions.removals:store("C", key, players.deputy.guid, admin.platform:serverTime())
    balanced(admin)
    equal(#admin.awardLog:movements(players.first.guid), 2)
end)

test("a new price of the points and a late earlier race are written as corrections", function()
    local world, clients, players = guild()
    local key = race(world, clients, "Prima", nil, { { "first", 3 } })
    local admin = clients.admin
    balanced(admin)
    world:step(3)
    equal(admin.competitions:repricePoints(key, 77, 20, 2), true)
    balanced(admin)
    local rows = admin.awardLog:movements(players.first.guid)
    equal(rows[1].step.what, "repriced")
    equal(rows[1].step.by, players.admin.guid)
    equal(rows[1].points, 30)
    equal(rows[1].totalPoints, 60)

    -- Tied on points: with equal Scaglie both take the first prize. An
    -- earlier race that arrives later breaks the tie.
    race(world, clients, "Pari", { 100, 50, 0 }, { { "first", 1 }, { "second", 1 } })
    balanced(admin)
    local old = players.deputy.guid .. ":" .. ("a"):rep(16)
    admin.guild.competitionResults[old] = {
        id = old,
        kind = "competition",
        owner = players.deputy.guid,
        title = "Vecchia",
        at = admin.platform:serverTime() - 86400,
        hidden = false,
        participants = { [players.first.guid] = { team = 0, won = true } },
        prizes = { 10, 0, 0 },
        standings = { { rank = 1, members = { players.first.guid } } },
    }
    admin.awardLog:sync()
    local second = admin.awardLog:movements(players.second.guid)
    equal(second[1].step.what, "recount")
    equal(second[1].step.cause, "Vecchia")
    equal(second[1].scaglie, -50)
    equal(second[1].totalScaglie, 50)
    local _, balances = Scaglie.ledger(admin.guild)
    for _, person in ipairs(admin.awardLog:characters()) do
        equal(person.scaglie, balances[person.guid] or 0)
    end
    local first = admin.awardLog:movements(players.first.guid)
    for _, row in ipairs(first) do
        if row.race.title == "Vecchia" then
            equal(row.race.by, nil)
            equal(row.race.pointless, true)
        end
    end
end)

test("the award log follows a tournament and its deletion", function()
    local world, clients, players = guild()
    local deputy, admin = clients.deputy, clients.admin
    local service = deputy.competitions.tournaments
    local at = deputy.platform:serverTime()
    local status, key = service:create("Coppa", at - 60, at + 86400, { 300, 0, 0 })
    equal(status, "tournamentSaved")
    local record = service:get(key)
    local _, id = service:addStage(record, "Tappa a mano", at - 30)
    equal(service:setScores(record, id, { [players.first.guid] = 7 }), "tournamentSaved")
    equal(service:confirm(record, id), "tournamentSaved")
    equal(service:close(record), "tournamentClosed")
    world:step(40)
    local rows = admin.awardLog:movements(players.first.guid)
    equal(#rows, 1)
    equal(rows[1].scaglie, 300)
    equal(rows[1].race.by, players.deputy.guid)
    local found = admin.awardLog:evidence(rows[1].race, players.first.guid)
    equal(found.stages[1].manual, true)
    -- A stage still on its way is not a withdrawal.
    local mine = admin.guild.tournaments[key]
    local stage = mine.stages[id]
    mine.stages[id] = nil
    equal(admin.awardLog:sync(), false)
    mine.stages[id] = stage
    equal(admin.awardLog:sync(), false)
    equal(service:remove(key), "tournamentRemoved")
    world:step(20)
    rows = admin.awardLog:movements(players.first.guid)
    equal(#rows, 2)
    equal(rows[1].totalScaglie, 0)
    equal(admin.awardLog:evidence(rows[1].race, players.first.guid).stages[1].title, "Tappa a mano")
end)

test("a result received long after its end does not name its sender as the author", function()
    local world, clients, players = guild()
    race(world, clients, "Prima", { 100, 0, 0 }, { { "first", 3 } })
    local admin = clients.admin
    admin.guild.awardLog = nil
    world.now = world.now + AwardLog.lateAfter + 60
    admin.awardLog:sync()
    local entry = admin.awardLog:movements(players.first.guid)[1].race
    equal(entry.by, players.deputy.guid)
    equal(entry.late, true)
end)
