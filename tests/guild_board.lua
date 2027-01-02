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

local Share = addon.GearShare

test("gear share: empty places and old pieces count from the level that has them", function()
    local levels = {}
    for _, slot in ipairs(addon.PreRaidData.slots) do
        levels[slot] = 45
    end
    local function count(level, classID, covered)
        return table.concat({ Share.dated(level, classID, levels, covered) }, " ")
    end
    equal(count(45, 1), "0 0")
    equal(count(49, 1), "0 0")
    -- Trinkets count from 50: all the seventeen places are old then.
    equal(count(50, 1), "0 17")
    levels.HeadSlot, levels.Trinket0Slot, levels.SecondaryHandSlot = false, false, false
    levels.RangedSlot, levels.NeckSlot = false, nil
    equal(count(45, 1), "3 0")
    equal(count(45, 1, true), "2 0")
    equal(count(45, 7, true), "1 0")
    equal(count(50, 7, true), "3 12")
end)

test("gear share: the wire carries the piece of each place and nothing else", function()
    local core = guild()
    local at = core.platform:serverTime()
    local function through(gear)
        local body = Codec.encode({ combat = { observedAt = at, role = "TANK", gear = gear } })
        return assert(Codec.decode(body, at)).combat.gear
    end
    local gear = through({
        state = "full",
        percent = 61,
        build = "priestHoly",
        gaps = {
            { slot = "HeadSlot", id = 14140, own = 12640, held = "bank", percent = 9 },
            { slot = "NeckSlot", id = 1443, held = "worn", percent = 5 },
            { slot = "MainHandSlot", id = 13360, second = 15805, own = 647, held = "bags", percent = 12 },
        },
    })
    equal(gear.state .. gear.percent .. gear.build .. #gear.gaps, "full61priestHoly3")
    equal(gear.gaps[1].own, 12640)
    equal(gear.gaps[1].held, "bank")
    equal(gear.gaps[2].own, nil)
    equal(gear.gaps[3].second, 15805)
    equal(gear.gaps[3].slot, "MainHandSlot")
    gear = through({ state = "under", empty = 2, old = 5, taken = 3 })
    equal(gear.empty .. gear.old .. gear.taken, "253")
    equal(through({ state = "under", empty = 0, old = 0 }).taken, nil)
    equal(through({ state = "pvp" }).state, "pvp")
    equal(through(nil), nil)
    -- A forged or a newer row is left out, the profile is kept.
    equal(Share.head(500, 0, "full:priestHoly"), nil)
    equal(Share.head(1, 1, "other"), nil)
    local kept = { state = "full", gaps = {} }
    Share.add(kept, 99, 5, "1:0:0:w")
    Share.add(kept, 1, 5, "0:0:0:w")
    Share.add(kept, 1, 5, "junk")
    Share.add(kept, 1, 5, "7:0:0:w")
    Share.add(kept, 1, 5, "8:0:0:w")
    equal(#kept.gaps, 1)
    equal(kept.gaps[1].id, 7)
end)

test("gear share: the best owned pieces speak, not only the worn ones", function()
    local core = guild()
    local member, service = core.roster.members[core.character], core.upgrades
    local list, fit, of = addon.OwnedGear.list, addon.PreRaid.fit, addon.PreRaid.of
    local loadout = {
        context = {},
        equipment = { HeadSlot = { id = 5, itemLevel = 40, held = "bank" }, NeckSlot = false },
    }
    service.loadoutOwned = function()
        return loadout
    end
    addon.OwnedGear.list = function()
        return { { id = addon.PreRaid.piece("feralBear", "ChestSlot") }, { id = 5 }, key = "" }
    end
    addon.PreRaid.of = function()
        return "feralBear"
    end
    local pending
    addon.PreRaid.fit = function(_, given)
        assert(given == loadout)
        return {
            build = "feralBear",
            percent = 72,
            pending = pending,
            gaps = {
                { slot = "HeadSlot", id = 7, worn = 5, percent = 8.7 },
                { slot = "NeckSlot", id = 8, percent = 2 },
                { slot = "WaistSlot", id = 9, percent = 1.9 },
            },
        }
    end
    local profiles = core.profiles
    profiles.equipmentComparisonPending, profiles.buildTransition = nil, nil
    local ok, problem = pcall(function()
        local gear = Share.read(core)
        equal(gear.percent, 72)
        equal(#gear.gaps, 2)
        equal(gear.gaps[1].held, "bank")
        equal(gear.gaps[1].own, 5)
        equal(gear.gaps[2].own, nil)
        pending = true
        local none, why = Share.read(core)
        equal(none, nil)
        equal(why, "items")
        loadout.context.pvp = true
        equal(Share.read(core).state, "pvp")
        loadout.context.pvp, member.level = nil, 56
        gear = Share.read(core)
        equal(gear.state, "under")
        equal(gear.empty, 1)
        equal(gear.old, 1)
        -- The chest is in the bags: it is counted among those already taken.
        equal(gear.taken, 1)
    end)
    addon.OwnedGear.list, addon.PreRaid.fit, addon.PreRaid.of, service.loadoutOwned = list, fit, of, nil
    assert(ok, problem)
end)

test("gear share: read again only after a change, sent at most now and then", function()
    local core = guild()
    local combat, sent, reads = own(core).combat, 0, 0
    local read, list = Share.read, addon.OwnedGear.list
    local percent, bag = 60, "a"
    addon.OwnedGear.list = function()
        return { key = bag }
    end
    Share.read = function()
        reads = reads + 1
        return { state = "full", percent = percent, build = "feralBear", gaps = {} }
    end
    core.profiles.publishCombat = function()
        sent = sent + 1
    end
    core.gearShare = nil
    local ok, problem = pcall(function()
        Share.tick(core, 1000)
        equal(combat.gear.percent, 60)
        -- The first time waits for the next change of the profile.
        equal(sent, 0)
        Share.tick(core, 1020)
        equal(reads, 1)
        -- A piece sold, or bought, changes the bags.
        percent, bag = 55, "b"
        Share.tick(core, 1040)
        equal(reads, 2)
        equal(combat.gear.percent, 55)
        equal(sent, 1)
        percent, bag = 58, "c"
        Share.tick(core, 1060)
        equal(combat.gear.percent, 58)
        equal(sent, 1)
        Share.tick(core, 1040 + Share.pause)
        equal(sent, 2)
    end)
    Share.read, addon.OwnedGear.list, core.profiles.publishCombat = read, list, nil
    assert(ok, problem)
end)

test("board: the last level by what is missing, the others by age, and who is unknown", function()
    local core, cores = guild(4)
    local at = core.platform:serverTime()
    local function remote(index, gear, level, seen)
        local profile = addon.Store.remoteProfile(core.guild, cores[index].character, true)
        profile.combat = { observedAt = seen or at, role = "HEALER", gear = gear }
        core.roster.members[cores[index].character].level = level or 60
        return profile
    end
    local neck = { slot = "NeckSlot", id = 18723, held = "worn", percent = 5 }
    local hand = { slot = "MainHandSlot", id = 13360, held = "bank", own = 5, percent = 5 }
    local function full(percent, ...)
        return { state = "full", percent = percent, build = "shamanRestoration", gaps = { ... } }
    end
    own(core).combat.gear = full(90, neck)
    remote(2, full(70, neck, hand))
    remote(3, { state = "pvp" })
    remote(4, { state = "under", empty = 1, old = 2, taken = 3 }, 56)
    local reader = Board.new(core)
    local board = reader:read(at, 7)
    equal(board.gear.total, 3)
    equal(#board.gear.rows, 2)
    equal(board.gear.rows[1].member.guid, cores[2].character)
    equal(board.gear.unknown[1].reason, "pvp")
    equal(#board.under, 1)
    equal(board.under[1].taken, 3)
    equal(board.under[1].need, 3)
    equal(#board.help, 1)
    equal(board.help[1].key, "stratholme")
    equal(#board.help[1].pieces, 3)
    equal(board.help[1].members, 2)
    -- Nobody has to be compared here: each one did it for itself.
    equal(reader.squad, nil)
    -- An equipment of three weeks ago says nothing, an earlier version is
    -- compared on the worn pieces.
    remote(2, full(70, neck), 60, at - 21 * DAY)
    remote(3, nil)
    board = reader:read(at, 7)
    equal(#board.gear.rows, 1)
    equal(#board.gear.unknown, 2)
    equal(reader.squad[1], cores[3].character)
    addon.Squads.of(core).fits[cores[3].character] = {
        state = "read",
        fit = {
            percent = 40,
            build = "feralBear",
            gaps = { neck, { slot = "HeadSlot", id = 1, percent = 1 } },
        },
    }
    board = reader:read(at, 7)
    equal(board.gear.rows[1].percent, 40)
    equal(board.gear.rows[1].need, 1)
end)

test("board: the profiles nobody has asked for yet come while the page is open", function()
    local core, cores, world = guild(4)
    -- The first time each one says its accesses (EntryShare).
    world:step(addon.EntryShare.first + 20)
    own(core)
    for index = 2, 4 do
        own(cores[index]).combat.runs = { since = 1, { key = "deadmines", at = 2, mates = index } }
    end
    local board = Board.new(core)
    local function watch(seconds)
        for _ = 1, seconds / 10 do
            board:request()
            world:step(10)
        end
    end
    local function runs(index)
        local profile = core.profiles:memberProfile(cores[index].character)
        return profile and profile.combat and profile.combat.runs or {}
    end
    equal(#runs(2), 0)
    watch(120)
    equal(board:read(core.platform:serverTime(), 7).known, 4)
    for index = 2, 4 do
        equal(runs(index)[1].mates, index)
    end
    -- Nothing more is asked until half a day later: a change may not have been heard.
    local from = world.now
    watch(60)
    local function questions()
        return world:count(from, function(packet)
            return packet.prefix == addon.ProfileSync.prefix and packet.message:find("^V|") ~= nil
        end)
    end
    equal(questions(), 0)
    table.insert(own(cores[2]).combat.runs, 1, { key = "maraudon", at = 3, mates = 1 })
    own(cores[2]).combat.observedAt = own(cores[2]).combat.observedAt + 1
    world.now = world.now + 13 * 3600
    from = world.now
    watch(120)
    equal(#runs(2), 2)
    equal(questions(), 3)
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
