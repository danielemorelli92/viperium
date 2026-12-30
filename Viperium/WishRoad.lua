local _, addon = ...
-- The way through the pieces a character follows, their own and the best ones
-- of the build: one step for each place, in the order that wastes least time.
-- What the guild makes, reputations and what the market sells do not wait for a
-- step: they go on meanwhile. Nothing here is shared or saved.
local Road = {}
addon.WishRoad = Road

-- What the player chooses to see: only the own pieces, or the best ones too.
Road.modes = { "own", "pre", "raid" }

-- A place that opens another one, until the character has the access.
local openers = {
    lowerBlackrockSpire = { access = "ubrs", opens = "upperBlackrockSpire" },
    upperBlackrockSpire = { access = "onyxia", opens = "onyxiasLair" },
}
-- Ways that need no trip of their own, or many small ones.
local meanwhile = {
    recipe = true,
    craft = true,
    artisan = true,
    guild = true,
    reputation = true,
    pvp = true,
    event = true,
}

local function finished(core, access)
    local guide = addon.Guides.of(core):read(addon.Guides.id("access", access))
    return guide ~= nil and guide.finished == true
end

--- What the road has to know of a piece: { id, way, dungeon, raid, npc, effort,
--- zone, meanwhile }. `raids` prefers an open raid to the other ways.
function Road.facts(core, id, raids)
    local found = addon.GearRoad.where(core, id, raids)
    local way = found.way
    local fact = { id = id, way = way, dungeon = found.dungeon, raid = found.raid, npc = found.npc }
    fact.effort = way and way.effort
    local data = way and type(way.data) == "table" and way.data or nil
    if not fact.dungeon and way and way.kind == "quest" and data and data.questID then
        -- A quest of a dungeon is done there, wherever it begins.
        local quest = addon.DungeonCatalogue.quest(data.questID)
        fact.dungeon = quest and quest.dungeons and quest.dungeons[1] or nil
        fact.raid = fact.dungeon and addon.Squads.raids[fact.dungeon] and fact.dungeon or nil
    end
    if fact.dungeon then
        return fact
    end
    if not way or meanwhile[way.kind] then
        fact.meanwhile = true
    elseif way.kind == "world" and addon.EquipmentChoices.tradable(id) then
        fact.meanwhile, fact.market = true, true
    else
        local how = data and addon.ItemSources.describe(core, id, data)
        fact.zone = how and how.place and how.place.map or nil
        fact.meanwhile = not fact.zone or nil
    end
    return fact
end

--- What a dungeon asks: { level, raid, access (still to do), need }.
function Road.gate(core, key)
    local instance = addon.DungeonData.instances[key] or {}
    local gate = { level = instance.level and instance.level[1], raid = instance.raid == true }
    for access, opened in pairs(addon.Guides.accessInstances) do
        if opened == key and not finished(core, access) then
            gate.access = access
        end
    end
    local need = addon.DungeonEntrance.need(key)
    if need and need.item and not addon.DungeonEntrance.carried(core.platform, need) then
        gate.need = need
    end
    return gate
end

--- The pieces of a mode: the followed ones, then what misses of the best list.
--- `stops` are the places of GearRoad.read. A piece from before the raids that
--- takes days is skipped when an open raid gives its replacement; never one the
--- player asked for. Returns the IDs and { { id, instead } }.
function Road.pieces(mode, followed, stops, facts, open)
    local ids, own, skipped = {}, {}, {}
    for _, id in ipairs(followed) do
        ids[#ids + 1], own[id] = id, true
    end
    if mode == "own" then
        return ids, skipped, own
    end
    local seen = {}
    local function add(id)
        if id and not own[id] and not seen[id] then
            ids[#ids + 1], seen[id] = id, true
        end
    end
    for _, stop in ipairs(stops or {}) do
        local raid = mode == "raid" and stop.raid and not stop.raidOwned and stop.raid or nil
        if stop.state == "missing" and stop.pre and stop.pre ~= raid then
            local place = raid and facts(raid, true).raid
            if place and open(place) and facts(stop.pre).effort == "long" and not own[stop.pre] then
                skipped[#skipped + 1] = { id = stop.pre, instead = raid }
            else
                add(stop.pre)
            end
        end
        add(raid)
    end
    return ids, skipped, own
end

-- Who has more to give goes first; a place that opens another one counts its
-- pieces too, because the other one waits for it.
local function before(a, b)
    if a.later ~= b.later then
        return not a.later
    elseif a.raid ~= b.raid then
        return not a.raid
    elseif a.weight ~= b.weight then
        return a.weight > b.weight
    elseif #a.pieces ~= #b.pieces then
        return #a.pieces > #b.pieces
    elseif a.rank ~= b.rank then
        return a.rank < b.rank
    end
    return a.key < b.key
end

local ranks = { now = 1, short = 2, guild = 3, long = 4 }

--- Orders the pieces: { steps = { { key, dungeon, zone, raid, pieces, opens,
--- later, gate, effort } }, meanwhile = { facts } }. `level` is the character's.
function Road.order(ids, facts, gate, level)
    local steps, byKey, aside = {}, {}, {}
    for _, id in ipairs(ids) do
        local fact = facts(id)
        if fact.meanwhile then
            aside[#aside + 1] = fact
        else
            local key = fact.dungeon or "zone:" .. fact.zone
            local step = byKey[key]
            if not step then
                local asks = fact.dungeon and gate(fact.dungeon) or {}
                step = {
                    key = key,
                    dungeon = fact.dungeon,
                    zone = fact.zone,
                    raid = asks.raid == true,
                    later = asks.level ~= nil and level ~= nil and level < asks.level,
                    gate = asks,
                    pieces = {},
                    rank = 9,
                }
                byKey[key], steps[#steps + 1] = step, step
            end
            step.pieces[#step.pieces + 1] = fact
            local rank = ranks[fact.effort] or 9
            if rank < step.rank then
                step.rank, step.effort = rank, fact.effort
            end
        end
    end
    for _, step in ipairs(steps) do
        step.weight = #step.pieces
    end
    for from, opener in pairs(openers) do
        local first, second = byKey[from], byKey[opener.opens]
        if first and second and second.gate.access == opener.access then
            first.opens, first.weight = second.key, first.weight + #second.pieces
            second.after = first
        end
    end
    table.sort(steps, before)
    -- Whatever the count says, nobody enters a place before the one that opens it.
    local ordered, done = {}, {}
    local function put(step)
        if done[step] then
            return
        end
        done[step] = true
        if step.after then
            put(step.after)
        end
        ordered[#ordered + 1] = step
    end
    for _, step in ipairs(steps) do
        put(step)
    end
    table.sort(aside, function(a, b)
        local first, second = ranks[a.effort] or 9, ranks[b.effort] or 9
        if first ~= second then
            return first < second
        end
        return a.id < b.id
    end)
    return { steps = ordered, meanwhile = aside }
end

--- The road of a character in a mode. `known` is the comparison of the player
--- (Squads.fit), `cache` keeps the facts of the pieces between two readings.
function Road.read(core, mode, known, cache)
    local Gear = addon.GearRoad
    local function facts(id, raids)
        -- The best pieces with the raids are looked for in the raids first.
        local kept = cache[id]
        if not kept or raids and not kept.raids then
            kept = Road.facts(core, id, raids)
            kept.raids = raids
            cache[id] = kept
        end
        return kept
    end
    local gates = {}
    local function gate(key)
        gates[key] = gates[key] or Road.gate(core, key)
        return gates[key]
    end
    local members = core.roster and core.roster.members
    local member = members and members[core.character]
    local level = member and member.level
    local fit = known and known.state == "read" and known.fit or nil
    local build = fit and fit.build or known and known.state == "level" and known.build or nil
    local stops
    if mode ~= "own" and build then
        local profile, worn = core.profiles:localProfile(core.character), {}
        for slot, piece in pairs(profile and profile.equipment or {}) do
            worn[slot] = type(piece) == "table" and piece.id or nil
        end
        stops = Gear.read(build, worn, function(id)
            return addon.ItemSteps.owned(core, id)
        end, fit)
    end
    local ids, skipped, own = Road.pieces(mode, core.wishes:followed(), stops, facts, function(key)
        local asks = gate(key)
        return not asks.access and not (asks.level and level and level < asks.level)
    end)
    local road = Road.order(ids, facts, gate, level)
    road.skipped, road.own, road.total = skipped, own, #ids
    road.unread = mode ~= "own" and not build
    return road
end

--- The number of the step each piece belongs to.
function Road.numbers(road)
    local numbers = {}
    for index, step in ipairs(road.steps) do
        for _, fact in ipairs(step.pieces) do
            numbers[fact.id] = index
        end
    end
    return numbers
end
