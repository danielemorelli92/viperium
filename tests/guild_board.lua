-- Finished dungeons (GuildRuns) and the board of who leads the guild
-- (GuildBoard): what is recorded, what leaves the client, how it adds up.
local addon, World, equal, test = ...
local Runs, Board, Codec = addon.GuildRuns, addon.GuildBoard, addon.ProfileCodec
local DAY = 86400

local function guild(count)
    local world, cores = World.new(), {}
    for index, name in ipairs({ "Leader", "Healer", "Fighter", "Scout" }) do
        if index <= (count or 3) then
            local player = world:player(name, index)
            player.classID, player.level = 11, 60
            cores[index] = world:connect(player)
        end
    end
    world:step(4)
    return cores[1], cores, world
end

local function own(core)
    local profile = addon.Store.profile(core.db, core.identity.key, core.character, true)
    profile.combat = profile.combat or { observedAt = core.platform:serverTime() }
    return profile
end

local function encounterOf(creature)
    for encounter, creatures in pairs(addon.EncounterData) do
        for _, id in ipairs(creatures) do
            if id == creature then
                return encounter
            end
        end
    end
end

test("runs: every dungeon has a last boss the client can name", function()
    for key, instance in pairs(addon.DungeonData.instances) do
        assert(Runs.finals[key], "no last boss for " .. key)
        local met = {}
        for _, creature in ipairs(instance.encounters) do
            met[creature] = true
        end
        for _, creature in ipairs(Runs.finals[key]) do
            assert(met[creature], key .. ": unknown boss " .. creature)
            equal(Runs.ends(assert(encounterOf(creature), key .. ": no encounter")), key)
        end
    end
    equal(Runs.ends(encounterOf(5710)), nil)
end)

test("runs: only the last boss counts, once, with the guildmates of the group", function()
    local core, cores = guild()
    local runs, combat = Runs.of(core), own(core).combat
    local group = { party1 = cores[2].character, party2 = "Player-9-0000ABCD" }
    local unitGUID = core.platform.api.UnitGUID
    core.platform.api.UnitGUID = function(unit)
        if unit == "player" then
            return unitGUID(unit)
        end
        return group[unit]
    end
    runs.pending = nil
    runs:won(encounterOf(5710))
    equal(runs.pending, nil)
    runs:won(encounterOf(5709))
    runs.nextLook = 0
    local before = combat.observedAt
    runs:tick(1000)
    equal(#combat.runs, 1)
    equal(combat.runs[1].key, "sunkenTemple")
    equal(combat.runs[1].mates, 2)
    assert(combat.observedAt > before)
    -- The client can name the same kill twice (ENCOUNTER_END, BOSS_KILL).
    runs:won(encounterOf(5709))
    runs:tick(2000)
    equal(#combat.runs, 1)
end)

test("runs: a list keeps the newest ones of the last days", function()
    local core = guild()
    local runs, combat = Runs.of(core), own(core).combat
    local at = core.platform:serverTime()
    combat.runs = { since = at - 50 * DAY, { key = "deadmines", at = at - 31 * DAY, mates = 1 } }
    runs:record({ key = "maraudon", at = at, mates = 1 })
    equal(#combat.runs, 1)
    equal(combat.runs.since, at - 50 * DAY)
    for index = 1, Runs.limit + 3 do
        runs:record({ key = "maraudon", at = at + index * 700, mates = 1 })
    end
    equal(#combat.runs, Runs.limit)
    equal(combat.runs[1].at, at + (Runs.limit + 3) * 700)
end)

test("runs: the wire carries dungeon, time and number, and an empty list too", function()
    local core = guild()
    local at = core.platform:serverTime()
    local combat = {
        observedAt = at,
        role = "TANK",
        runs = { since = at - 100, { key = "sunkenTemple", at = at - 50, mates = 3 } },
    }
    local body = Codec.encode({ combat = combat })
    local decoded = assert(Codec.decode(body, at)).combat
    equal(#decoded.runs, 1)
    equal(decoded.runs.since, at - 100)
    equal(decoded.runs[1].key, "sunkenTemple")
    equal(decoded.runs[1].mates, 3)
    equal(decoded.runs[1].at, at - 50)
    combat.runs = { since = at }
    equal(#assert(Codec.decode(Codec.encode({ combat = combat }), at)).combat.runs, 0)
    combat.runs = nil
    equal(assert(Codec.decode(Codec.encode({ combat = combat }), at)).combat.runs, nil)
end)

test("board: members of the same group count one run", function()
    local merged = Board.merge({
        { guid = "a", key = "maraudon", at = 1000, mates = 2 },
        { guid = "b", key = "maraudon", at = 1003, mates = 2 },
        { guid = "c", key = "maraudon", at = 1004, mates = 1 },
        { guid = "d", key = "uldaman", at = 1004, mates = 2 },
        { guid = "a", key = "maraudon", at = 9000, mates = 2 },
    })
    equal(#merged, 4)
end)

test("board: gear is compared with others of a close level only", function()
    local function row(name, level, gear)
        return { member = { guid = name }, level = level, gear = gear }
    end
    local rows = Board.compare({
        row("a", 50, 40),
        row("b", 51, 50),
        row("c", 52, 50),
        row("d", 60, 70),
        row("e", 59, 60),
    })
    equal(#rows, 3)
    equal(rows[1].member.guid, "a")
    equal(rows[1].share, -20)
end)

test("board: activity, orders, raids and what to watch", function()
    local core, cores = guild(4)
    local at = core.platform:serverTime()
    local since = at - 40 * DAY
    local function remote(index, changes)
        local profile = addon.Store.remoteProfile(core.guild, cores[index].character, true)
        profile.combat = { observedAt = at, role = "HEALER", runs = { since = since } }
        for key, value in pairs(changes or {}) do
            profile.combat[key] = value
        end
        return profile
    end
    own(core).combat.runs = { since = since, { key = "onyxiasLair", at = at - 60, mates = 2 } }
    remote(2, { runs = { since = since, { key = "onyxiasLair", at = at - 58, mates = 2 } } })
    remote(3)
    remote(4, { runs = { since = at - DAY } })
    for _, member in ipairs(core.roster.namedMembers) do
        member.presence = "memberStatusOnline"
    end
    local away = core.roster.members[cores[2].character]
    away.presence, away.lastOnline = "memberStatusOffline", { unit = "days", value = 9 }
    local data = core.crafting:data(true)
    local function order(id, changes)
        local result = {
            id = id,
            owner = core.character,
            status = "open",
            quantity = 1,
            sent = 0,
            received = 0,
            method = 1,
            created = at - 4 * DAY,
            changed = at - 4 * DAY,
            expires = at + 9 * DAY,
        }
        for key, value in pairs(changes or {}) do
            result[key] = value
        end
        return result
    end
    data.shared = {
        a = order("a"),
        b = order("b", { created = at - DAY }),
        c = order("c", { status = "completed", changed = at - DAY }),
        d = order("d", { status = "completed", changed = at - 20 * DAY }),
    }
    data.closed = { x = { owner = core.character, at = at - 2 * DAY, state = "completed" } }
    local board = Board.new(core):read(at, 7)
    equal(board.active, 3)
    equal(board.total, 4)
    equal(board.known, 4)
    equal(board.runs.count, 1)
    equal(board.runs.together, 1)
    equal(board.raids.done, 1)
    equal(board.raids.planned, 1)
    equal(board.orders.delivered, 2)
    equal(board.orders.unassigned, 2)
    equal(board.orders.waiting, 1)
    equal(Board.new(core):read(at, 30).orders.delivered, 3)
    local keys = {}
    for _, row in ipairs(board.watch) do
        keys[#keys + 1] = row.key .. ":" .. (row.member and row.member.guid or row.count)
    end
    -- The fourth member's runs are counted since yesterday: too early to say.
    equal(table.concat(keys, " "), "orders:1 alone:" .. cores[3].character .. " away:" .. cores[2].character)
end)
