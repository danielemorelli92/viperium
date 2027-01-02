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
-- Those that ask somebody to make the piece.
local crafted = { recipe = true, craft = true, artisan = true, guild = true }

local function finished(core, access)
    local guide = addon.Guides.of(core):read(addon.Guides.id("access", access))
    return guide ~= nil and guide.finished == true
end

--- What the road has to know of a piece: { id, way, dungeon, raid, npc, effort,
--- zone, meanwhile }. A merchant who wants more than money gives { group, cost }
--- too (PieceCosts), and `first`, the piece to bring him; a reputation still to
--- raise gives `standing`, with its `name`. `group` is the row of what goes on
--- meanwhile: "chain", "reals", "standing", "craft" or "market". `raids` prefers
--- an open raid to the other ways.
function Road.facts(core, id, raids)
    local found = addon.GearRoad.where(core, id, raids)
    local way = found.way
    local fact = { id = id, way = way, dungeon = found.dungeon, raid = found.raid, npc = found.npc }
    fact.effort = way and way.effort
    local data = way and type(way.data) == "table" and way.data or nil
    if not fact.dungeon and way and way.kind == "quest" and data and data.questID then
        -- A quest of a dungeon is done there, wherever it begins.
        local quest = addon.DungeonCatalogue.quest(data.questID)
        local cost = addon.PieceCosts.quest(core, data.questID)
        fact.dungeon = cost and cost.row.dungeon or quest and quest.dungeons and quest.dungeons[1] or nil
        fact.fair = cost ~= nil and cost.row.event ~= nil or nil
        fact.raid = fact.dungeon and addon.Squads.raids[fact.dungeon] and fact.dungeon or nil
    end
    if fact.dungeon then
        return fact
    end
    local cost = way and way.kind == "vendor" and addon.PieceCosts.read(core, id, data)
    if cost and not cost.ready then
        fact.meanwhile, fact.group, fact.cost = true, cost.kind, cost
        fact.first = cost.kind == "chain" and not cost.passed and not cost.firstHeld and cost.first or nil
        fact.standing = cost.kind == "chain" and addon.PieceCosts.chainStanding(core, cost) or nil
    elseif not way or meanwhile[way.kind] or fact.fair then
        fact.meanwhile = true
        fact.standing = way
                and way.kind == "reputation"
                and data
                and data.rank
                and addon.PieceCosts.standing(core, data.number, data.rank)
            or nil
        fact.group = way and crafted[way.kind] and "craft"
            or fact.standing and not fact.standing.ready and "standing"
            or nil
        if fact.standing then
            fact.standing.name = data.name
        end
    elseif way.kind == "world" and addon.EquipmentChoices.tradable(id) then
        fact.meanwhile, fact.group = true, "market"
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

-- What can be finished now goes first, then what asks for the next level. At
-- the same level the simplest place wins: no raid, less effort, nothing to
-- unlock or to carry, the lowest level; then who has more to give, where a
-- place that opens another one counts its pieces too.
local function before(a, b)
    if a.ready ~= b.ready then
        return a.ready < b.ready
    elseif a.raid ~= b.raid then
        return not a.raid
    elseif a.rank ~= b.rank then
        return a.rank < b.rank
    elseif a.asks ~= b.asks then
        return a.asks < b.asks
    elseif a.level ~= b.level then
        return a.level < b.level
    elseif a.weight ~= b.weight then
        return a.weight > b.weight
    elseif #a.pieces ~= #b.pieces then
        return #a.pieces > #b.pieces
    end
    return a.key < b.key
end

-- The level of a step, that of its place and of its quests, and the one it can
-- be finished at, 0 when the character has it already: the chain asks for more
-- to take what is handed in. A piece can be taken before it can be worn, so
-- that level does not count.
local function levels(step, level)
    local low, handIn = step.gate.level or 0, 0
    for _, fact in ipairs(step.pieces) do
        local data = fact.way
            and fact.way.kind == "quest"
            and type(fact.way.data) == "table"
            and fact.way.data
        local quest = data and data.questID and addon.ItemSources.quest(data.questID)
        low = math.max(low, quest and quest.level or 0)
        handIn = fact.target and addon.PieceCostData.chain.level or handIn
    end
    local asks = math.max(low, handIn)
    return low, level and level < asks and asks or 0
end

-- A step "reach level X" before the first place that asks for it.
local function climbs(steps, level)
    local list, reached, climb = {}, 0, nil
    for _, step in ipairs(steps) do
        if step.ready > reached then
            reached = step.ready
            climb = {
                key = "level:" .. reached,
                climb = reached,
                from = level,
                pieces = {},
                gate = {},
                unlocks = {},
            }
            list[#list + 1] = climb
        end
        if climb then
            climb.unlocks[#climb.unlocks + 1] = step
        end
        list[#list + 1] = step
    end
    return list
end

local ranks = { now = 1, short = 2, guild = 3, long = 4 }
-- The errands in the order of the page; the other pieces come last.
local errands = { chain = 1, reals = 2, standing = 3, craft = 4, market = 5 }

-- One errand is one row, with all the `pieces` it is for: the chain, the Real,
-- each reputation, what somebody has to make. What a run of a dungeon adds to
-- them goes on its step.
local function gather(aside, groups, fact)
    if not fact.group then
        aside[#aside + 1] = fact
        return
    end
    local key = fact.group == "standing" and "standing:" .. fact.standing.faction or fact.group
    local row = groups[key]
    if not row then
        row = {}
        for name, value in pairs(fact) do
            row[name] = value
        end
        row.pieces, groups[key] = {}, row
        aside[#aside + 1] = row
    elseif fact.group == "standing" and fact.standing.rank > row.standing.rank then
        -- The highest rank asked is the one to reach.
        row.standing = fact.standing
    end
    row.pieces[#row.pieces + 1] = fact
end

-- The last part of the chain asks for a reputation, a row of its own.
local function chainStanding(aside, groups)
    for _, fact in ipairs(groups.chain and groups.chain.pieces or {}) do
        if fact.standing and not fact.standing.ready then
            gather(aside, groups, {
                id = fact.id,
                way = fact.way,
                effort = fact.effort,
                meanwhile = true,
                group = "standing",
                standing = fact.standing,
                chain = true,
            })
        end
    end
end

local function count(groups, steps)
    local raising = addon.PieceCostData.raising
    for key, row in pairs(groups) do
        local dungeons = key:find("^standing:") and raising[row.standing.faction]
        for _, step in ipairs(dungeons and steps or {}) do
            if step.dungeon and dungeons[step.dungeon] then
                step.raises = step.raises or {}
                step.raises[#step.raises + 1] = row.standing.name
            end
        end
    end
    local reals, chain = groups.reals, groups.chain
    if reals then
        local need, have = 0, reals.cost.have or 0
        for _, fact in ipairs(reals.pieces) do
            need = need + fact.cost.price
        end
        reals.need, reals.have, reals.missing = need, have, math.max(0, need - have)
    end
    local quest = chain and chain.cost.state.quest
    for _, step in ipairs(steps) do
        step.reals = reals and step.dungeon and addon.PieceCosts.realsIn(step.dungeon) or nil
        step.quest = quest and step.dungeon and quest.dungeon == step.dungeon and quest or nil
    end
end

--- Orders the pieces: { steps = { { key, dungeon, zone, raid, pieces, opens,
--- ready, gate, effort, reals, quest, raises } }, meanwhile = { facts } }. `level`
--- is the character's, `ready` the one a step can be finished at (0: now). A step
--- { key, climb, from, unlocks } is a level to reach before the steps it unlocks. The piece
--- of the first set the chain still wants is a piece of its dungeon, `target`
--- being the one it is for.
function Road.order(ids, facts, gate, level)
    local steps, byKey, aside, groups, seen = {}, {}, {}, {}, {}
    local all = {}
    for _, id in ipairs(ids) do
        all[#all + 1], seen[id] = facts(id), true
    end
    for index = 1, #all do
        local first = all[index].first
        local fact = first and not seen[first] and facts(first)
        if fact and not fact.meanwhile then
            seen[first] = true
            all[#all + 1] = setmetatable({ target = all[index].id }, { __index = fact })
        end
    end
    for _, fact in ipairs(all) do
        if fact.meanwhile then
            gather(aside, groups, fact)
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
        step.level, step.ready = levels(step, level)
        local need = step.gate.need
        step.asks = step.gate.access and 2 or need and (need.own and 2 or 1) or 0
    end
    for from, opener in pairs(openers) do
        local first, second = byKey[from], byKey[opener.opens]
        if first and second and second.gate.access == opener.access then
            first.opens, first.weight = second.key, first.weight + #second.pieces
            second.after = first
        end
    end
    -- Nobody finishes a place before the one that opens it.
    for _ = 1, 2 do
        for _, step in ipairs(steps) do
            step.ready = math.max(step.ready, step.after and step.after.ready or 0)
        end
    end
    chainStanding(aside, groups)
    count(groups, steps)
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
        local one, other = errands[a.group] or 9, errands[b.group] or 9
        if one ~= other then
            return one < other
        end
        local first, second = ranks[a.effort] or 9, ranks[b.effort] or 9
        if first ~= second then
            return first < second
        end
        return a.id < b.id
    end)
    return { steps = climbs(ordered, level), meanwhile = aside }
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
            addon.breathe()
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
    if build then
        -- Of a build that is not in play, the best pieces owned for it.
        local worn = known.worn
        if not worn then
            local profile = core.profiles:localProfile(core.character)
            worn = {}
            for slot, piece in pairs(profile and profile.equipment or {}) do
                worn[slot] = type(piece) == "table" and piece.id or nil
            end
        end
        stops = Gear.read(build, worn, function(id)
            return addon.ItemSteps.owned(core, id)
        end, fit, addon.PreRaid.lacks(core, core.character))
    end
    local ids, skipped, own = Road.pieces(mode, core.wishes:followed(), stops, facts, function(key)
        local asks = gate(key)
        return not asks.access and not (asks.level and level and level < asks.level)
    end)
    local road = Road.order(ids, facts, gate, level)
    road.skipped, road.own, road.total = skipped, own, #ids
    road.unread = mode ~= "own" and not build
    road.stops, road.build, road.fit, road.level = stops, build, fit, level
    return road
end
