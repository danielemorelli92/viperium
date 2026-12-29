local addon, World, equal, test = ...
local Model = addon.CompetitionModel

-- The points that a closed race leaves to its members: how they are kept, and
-- what "Cambia i punti" does to them.

-- An organizer, two members and the administrator; `rounds` catches of each
-- member for each of the two rules, a result written by hand, all closed.
local function closedRace(rounds, changes)
    local world = World.new()
    local organizer = world:player("Organizer", 1)
    local first, second = world:player("First", 6), world:player("Second", 6)
    local admin = world:administrator(world:player("Admin", 6))
    local core = world:connect(organizer)
    local clients = { core, world:connect(admin) }
    world:step(8)
    local service = core.competitions
    local row = {
        title = "Gara di pesca",
        description = "",
        prize = "",
        start = core.platform:serverTime() + 90,
        duration = 10,
        kind = 1,
        zone = 41,
        hidden = false,
        teams = 0,
        minimum = 0,
        maximum = 0,
        rules = { { id = 77, points = 1 }, { id = 78, points = 2 } },
    }
    for key, value in pairs(changes or {}) do
        row[key] = value
    end
    local status, key = service:create(row)
    equal(status, "competitionSaved")
    local record = service:get(key)
    world:step(4)
    for _, player in ipairs({ first, second }) do
        local at = core.platform:serverTime()
        for _, client in ipairs(clients) do
            client.competitions:get(key).players[player.guid] = { team = 0, at = at, revision = 1 }
        end
    end
    world.now = world.now + 100
    world:step(1)
    local serial = 0
    for _ = 1, rounds do
        for index, player in ipairs({ first, second }) do
            for rule = 77, 78 do
                serial = serial + 1
                local at, amount = core.platform:serverTime(), index * 2
                equal(
                    service:commitEntry(record, {
                        id = addon.sha256("entry" .. serial):sub(1, 16),
                        actor = player.guid,
                        target = player.guid,
                        observed = at,
                        at = at,
                        zone = 41,
                        rule = rule,
                        amount = amount,
                        delta = amount * (rule - 76),
                        source = "N",
                        reason = "",
                    }, player.guid),
                    true
                )
            end
        end
        world:step(1)
    end
    equal(
        service:score(record, first.guid, 77, 7, "Visto da tutti", core.platform:serverTime(), 41),
        "competitionSaved"
    )
    world:step(60)
    world.now = world.now + 600
    world:step(1)
    equal(service:finalize(record, nil, ""), "competitionFinalized")
    world:step(20)
    return world, key, clients, { first.guid, second.guid }
end

test("the results of a race are joined once it is no longer kept, with the same points", function()
    local world, key, clients, members = closedRace(10)
    local core, admin = clients[1], clients[2]
    local service = core.competitions
    local function totals(client)
        return client.competitions:pointTotal(members[1]) .. " " .. client.competitions:pointTotal(members[2])
    end
    -- First: 10 x 2 of the first rule, 10 x 2 of the second at 2, 7 by hand.
    equal(totals(core), "67 120")
    equal(service:repricePoints(key, 77, 3, 2), true)
    equal(totals(core), "121 200")
    equal(totals(admin), "67 120")
    admin.awardLog:sync()
    local lines = #admin.awardLog:movements(members[1])
    equal(addon.count(core.guild.pointLedger[key]), 41)
    world.now = world.now + 15 * 86400
    world:step(20)
    for _, client in ipairs(clients) do
        equal(client.guild.competitions[key], nil)
        -- Two rules for two members, and the result by hand.
        equal(addon.count(client.guild.pointLedger[key]), 5)
    end
    equal(addon.count(core.guild.pointRevisions[key][1].deltas), 5)
    core.guild.pointTotals, admin.guild.pointTotals = nil, nil
    equal(totals(core), "121 200")
    equal(totals(admin), "67 120")
    equal(admin.awardLog:sync(), false)
    equal(#admin.awardLog:movements(members[1]), lines)
    local race = admin.awardLog:movements(members[1])[1].race
    local found = admin.awardLog:evidence(race, members[1])
    equal(found.auto[1], 20)
    equal(found.auto[2], 60)
    equal(#found.entries, 1)
    -- The points can still change, on top of the change of before.
    local options, revision = service:pointRepriceOptions(key)
    equal(revision, 2)
    equal(options[1].points, 3)
    equal(options[2].points, 2)
    equal(service:repricePoints(key, 78, 5, 3), true)
    equal(totals(core), "181 320")
end)

test("the results kept by an earlier version are joined at the first login", function()
    local world, key, clients, members = closedRace(3)
    local core = clients[1]
    core.guild.competitions[key] = nil
    local before = core.competitions:pointTotal(members[2])
    equal(addon.count(core.guild.pointLedger[key]), 13)
    local db = core.db
    local player = world.players[1]
    world:logout(player)
    core = world:connect(player, db)
    world:setPresence(player, 1)
    world:step(20)
    equal(addon.count(core.guild.pointLedger[key]), 5)
    equal(core.competitions:pointTotal(members[2]), before)
end)

test("each battleground of a race that counts them keeps its own row", function()
    local core = { guild = { pointLedger = {}, competitionResults = {} } }
    local rows = {}
    for match = 1, 3 do
        for part = 1, 4 do
            local id = ("%016x"):format(match * 16 + part)
            rows[id] = {
                id = id,
                sequence = match * 4 + part,
                target = "Player-1-00000001",
                source = "N",
                rule = 1,
                match = match,
                amount = part,
                delta = part * match,
                originalDelta = part * match,
            }
        end
    end
    core.guild.pointLedger.race = rows
    local result = { matches = 3, scoring = Model.scoring.best }
    local before = Model.tally(result, rows)
    addon.Competitions.compactPoints({ core = core }, "race")
    equal(addon.count(rows), 3)
    equal(Model.tally(result, rows)["Player-1-00000001"], before["Player-1-00000001"])
    equal(before["Player-1-00000001"], 30)
end)
