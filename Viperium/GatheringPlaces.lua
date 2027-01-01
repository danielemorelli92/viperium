local _, addon = ...
-- Where the materials of the professions come from, for the Horde: the zone,
-- and the creature to kill or skin. ProfessionAdvice.gatheringZone has the
-- zone that raises Herbalism and Mining, this file what to look for there.
local Places = {}
addon.GatheringPlaces = Places

-- The facts are in ViperiumDB/GatheringPlacesData.lua.
local Data = addon.GatheringPlacesData
local bands = Data.bands
local nodes = Data.nodes
local creatures = Data.creatures
local madeFrom = Data.madeFrom
local alliance = Data.alliance

local MINING, SKINNING, FISHING = 186, 393, 356

--- What raises Herbalism or Mining at this rank: the names to look for and
--- the map of another zone that has them. Nil for the other professions.
function Places.leveling(id, rank)
    local band
    for _, row in ipairs(bands[id] or {}) do
        band = addon.isInteger(rank, row[1], 300) and row or band
    end
    if not band then
        return nil
    end
    local names = {}
    for _, row in ipairs(band[3]) do
        if rank >= row[2] then
            names[#names + 1] = row[1]
        end
    end
    return names, band[2]
end

-- Points that a share read from few catches may be wrong by: a water known
-- better comes before it when they are this close.
local DOUBT = 3

local function waters(item, rank, field)
    local best = {}
    for map, zone in pairs(addon.FishingData and addon.FishingData.zones or {}) do
        if not alliance[map] and (zone.skill or 1000) <= rank + 100 then
            local share
            for _, row in ipairs(zone.forever or {}) do
                share = row[1] == item and row[2] or share
            end
            -- No catches recorded on Forever: the Classic share of the water.
            for _, water in ipairs(not zone.forever and zone.waters or {}) do
                for index = 2, #water do
                    if water[index][1] == item then
                        share = math.max(share or 0, water[index][2])
                    end
                end
            end
            -- What the guild catches there, once it is enough to tell.
            local measured = field and addon.FishingLoot.measuredShare(map, item, field:fishing(map))
            share = measured or share
            if share and share >= 10 then
                local sure = measured or (zone.catches or 0) >= addon.FishingLoot.fewCatches
                best[#best + 1] = { map = map, share = sure and share or share - DOUBT }
            end
        end
    end
    table.sort(best, function(a, b)
        return a.share > b.share or a.share == b.share and a.map < b.map
    end)
    return best
end

-- Skinning a creature needs this rank.
local function skinningRank(level)
    return level <= 10 and 1 or level <= 20 and (level - 10) * 10 or level * 5
end
Places.skinningRank = skinningRank

-- A documented creature with the levels the guild met it at, and its zone when
-- it was never found in the documented one but often in another.
local function corrected(row, seen)
    local low, high, best, there
    for _, place in ipairs(seen) do
        if place.name == row[1] then
            best = best or place
            there = there or place.map == row[4]
            if place.high and place.hits >= addon.FieldData.minimumHits then
                low = math.min(low or place.low, place.low)
                high = math.max(high or place.high, place.high)
            end
        end
    end
    if not best then
        return row
    end
    local moved = not there and best.hits >= addon.FieldData.movedHits
    return { row[1], low or row[2], high or row[3], moved and best.map or row[4] }
end

-- The documented zones of a herb or a vein, then the one where the guild
-- gathered it most, if it is another.
local function nodeMaps(maps, seen)
    for _, place in ipairs(seen) do
        if not place.npc and place.hits >= addon.FieldData.movedHits then
            for _, map in ipairs(maps) do
                if map == place.map then
                    return maps
                end
            end
            local result = addon.copy(maps)
            result[#result + 1] = place.map
            return result
        end
    end
    return maps
end

-- No document for this character: the strongest creature within reach that
-- gave the material to somebody of the guild.
local function looted(seen, level, skills)
    local best
    for _, place in ipairs(seen) do
        if
            place.name
            and place.high
            and place.hits >= addon.FieldData.minimumHits
            and place.high <= (level or 0) + 2
            and (not place.skin or (skills[SKINNING] or 0) >= skinningRank(place.high))
            and (not best or place.high > best.high)
        then
            best = place
        end
    end
    return best
        and {
            kind = best.skin and "skin" or "kill",
            name = best.name,
            low = best.low,
            high = best.high,
            maps = { best.map },
        }
end

--- What the loots of the guild say against the documents about a material:
--- { what = "levels" | "zone", name, npc, hits, published, seen }, with the
--- levels as { low, high } and the zone as a map.
function Places.differences(item, seen)
    local result = {}
    for _, documented in ipairs(creatures[item] or {}) do
        local row = corrected(documented, seen)
        local hits, npc = 0, nil
        for _, place in ipairs(seen) do
            if place.name == documented[1] then
                hits, npc = hits + place.hits, npc or place.npc
            end
        end
        local function add(what, published, found)
            result[#result + 1] = {
                what = what,
                name = documented[1],
                npc = npc,
                hits = hits,
                published = published,
                seen = found,
            }
        end
        if row[2] < documented[2] or row[3] > documented[3] then
            add("levels", { documented[2], documented[3] }, {
                math.min(row[2], documented[2]),
                math.max(row[3], documented[3]),
            })
        end
        if row[4] ~= documented[4] then
            add("zone", documented[4], row[4])
        end
    end
    local found = nodes[item]
    local maps = found and nodeMaps(found.maps, seen)
    if maps and maps ~= found.maps then
        local hits = 0
        for _, place in ipairs(seen) do
            hits = hits + (not place.npc and place.map == maps[#maps] and place.hits or 0)
        end
        result[#result + 1] = {
            what = "zone",
            name = found.name,
            hits = hits,
            published = found.maps[1],
            seen = maps[#maps],
        }
    end
    return result
end

--- Adds every documented material to `ids`.
function Places.items(ids)
    for _, rows in ipairs({ nodes, creatures }) do
        for item in pairs(rows) do
            ids[item] = true
        end
    end
    for _, row in ipairs(addon.GatheringSpots.nodes) do
        for _, item in ipairs(row[4]) do
            ids[item] = true
        end
    end
    return ids
end

--- What gives a material: the item gathered in its place (the ore of a bar),
--- and the English name of the herb or vein that also carries it.
function Places.source(item)
    item = madeFrom[item] or item
    local found = nodes[item]
    return found and found.from or item, found and found.name
end

--- The profession and the rank that gather a herb, an ore or what comes from it.
function Places.requirement(item)
    local found = nodes[madeFrom[item] or item]
    if found then
        return found.skill, found.rank
    end
end

--- Where a material is gathered by this character: { kind = "herb" | "ore" |
--- "skin" | "kill" | "fish", name, low, high, rank, skill, maps }. `skills` is
--- { [profession] = rank }. Nil when nothing is known, or when the character
--- lacks the profession, its rank or the level. `field` (FieldData) corrects
--- and completes the documents with what the guild looted.
function Places.material(item, level, skills, field)
    item = madeFrom[item] or item
    local seen = field and field:places(item) or {}
    local found = nodes[item]
    if found then
        if (skills[found.skill] or 0) < found.rank then
            return nil
        end
        return {
            kind = found.skill == MINING and "ore" or "herb",
            skill = found.skill,
            rank = found.rank,
            name = found.name,
            -- A bar comes from where its ore is dug.
            maps = nodeMaps(found.maps, seen[1] and seen or field and field:places(found.from) or seen),
        }
    end
    local rows = creatures[item]
    if rows then
        local best
        for _, documented in ipairs(rows) do
            local row = corrected(documented, seen)
            -- The strongest creature this character can handle.
            if
                row[3] <= (level or 0) + 2
                and (not rows.skin or (skills[SKINNING] or 0) >= skinningRank(row[3]))
            then
                best = row
            end
        end
        if best then
            return {
                kind = rows.skin and "skin" or "kill",
                name = best[1],
                low = best[2],
                high = best[3],
                maps = { best[4] },
            }
        end
    end
    if skills[FISHING] then
        local best = waters(item, skills[FISHING], field)
        if best[1] then
            return { kind = "fish", maps = { best[1].map, best[2] and best[2].map } }
        end
    end
    return looted(seen, level, skills)
end
