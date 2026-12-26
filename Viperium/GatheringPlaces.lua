local _, addon = ...
-- Where the materials of the professions come from, for the Horde: the zone,
-- and the creature to kill or skin. ProfessionAdvice.gatheringZone has the
-- zone that raises Herbalism and Mining, this file what to look for there.
--
-- Read on 24 December 2026:
-- * creatures, levels and zones: https://rankedboost.com/world-of-warcraft/forever/farming/
--   and the drop tables of https://db.icy-veins.com/wow-forever/items/<id>;
-- * herbs and veins: https://www.wow-professions.com/forever/herbalism-leveling-guide,
--   https://www.wow-professions.com/forever/mining-leveling-guide and
--   docs/research/professions/gathering/;
-- * gems, veins, spawns and creature levels: QuestieDB Forever at 3bd0486,
--   checked against every row; the zones listed all have the herb or the vein;
-- * fish: FishingData.
-- * Elemental Water, Heart of the Wild, Ichor of Undeath, Turtle Scale and Long
--   Tail Feather: the creatures of QuestieDB Forever that drop them.
-- * elements of level 50, Ironweb Spider Silk, pearls, Murloc Eye: the drops of
--   ForeverDB 2026.12.26 (REFERENCES.md) and the zones of QuestieDB 1.1.17.
-- Not listed: what comes from disenchanting.
local Places = {}
addon.GatheringPlaces = Places

local HERBALISM, MINING, SKINNING, FISHING = 182, 186, 393, 356

-- What to look for, by the first rank of each band of gatheringZone:
-- { rank, other map, { { name, rank it needs }, ... } }.
local bands = {
    [HERBALISM] = {
        { 1, 1412, { { "Peacebloom", 1 }, { "Silverleaf", 1 }, { "Earthroot", 15 } } },
        { 70, 1421, { { "Mageroyal", 50 }, { "Briarthorn", 70 }, { "Bruiseweed", 100 } } },
        { 125, 1424, { { "Kingsblood", 125 }, { "Liferoot", 150 }, { "Goldthorn", 170 } } },
        { 185, 1417, { { "Khadgar's Whisker", 185 }, { "Goldthorn", 170 }, { "Fadeleaf", 160 } } },
        { 230, 1425, { { "Sungrass", 230 }, { "Purple Lotus", 210 }, { "Golden Sansam", 260 } } },
        { 270, 1448, { { "Dreamfoil", 270 }, { "Golden Sansam", 260 }, { "Mountain Silversage", 280 } } },
    },
    [MINING] = {
        { 1, 1412, { { "Copper Vein", 1 } } },
        { 65, 1424, { { "Tin Vein", 65 }, { "Silver Vein", 75 } } },
        { 125, 1441, { { "Iron Deposit", 125 }, { "Gold Vein", 155 } } },
        { 175, 1446, { { "Mithril Deposit", 175 }, { "Truesilver Deposit", 230 } } },
        { 245, 1452, { { "Small Thorium Vein", 245 }, { "Rich Thorium Vein", 275 } } },
    },
}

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

-- { skill, rank, node or nil for the herb itself, maps }
local nodes = {}
local function node(items, skill, rank, name, ...)
    for _, item in ipairs(items) do
        nodes[item] = { skill = skill, rank = rank, name = name, maps = { ... }, from = items[1] }
    end
end
node({ 2447 }, HERBALISM, 1, nil, 1411, 1412) -- Peacebloom
node({ 765 }, HERBALISM, 1, nil, 1411, 1412) -- Silverleaf
node({ 2449 }, HERBALISM, 15, nil, 1411, 1413) -- Earthroot
node({ 785 }, HERBALISM, 50, nil, 1413, 1421) -- Mageroyal
node({ 2450 }, HERBALISM, 70, nil, 1413, 1421) -- Briarthorn
node({ 2452 }, HERBALISM, 50, "Mageroyal", 1413, 1421) -- Swiftthistle
node({ 3820 }, HERBALISM, 85, nil, 1421, 1424) -- Stranglekelp
node({ 2453 }, HERBALISM, 100, nil, 1413, 1442) -- Bruiseweed
node({ 3355 }, HERBALISM, 115, nil, 1424, 1442) -- Wild Steelbloom
node({ 3356 }, HERBALISM, 125, nil, 1417, 1424) -- Kingsblood
node({ 3357 }, HERBALISM, 150, nil, 1417, 1424) -- Liferoot
node({ 3818 }, HERBALISM, 160, nil, 1417, 1434) -- Fadeleaf
node({ 3821 }, HERBALISM, 170, nil, 1417, 1434) -- Goldthorn
node({ 3358 }, HERBALISM, 185, nil, 1417, 1434) -- Khadgar's Whisker
node({ 4625 }, HERBALISM, 205, nil, 1446, 1427) -- Firebloom
node({ 8831 }, HERBALISM, 210, nil, 1425, 1446) -- Purple Lotus
node({ 8153 }, HERBALISM, 210, "Purple Lotus", 1425, 1446) -- Wildvine
node({ 8836 }, HERBALISM, 220, nil, 1422) -- Arthas' Tears
node({ 8838 }, HERBALISM, 230, nil, 1425, 1448) -- Sungrass
node({ 8839 }, HERBALISM, 235, nil, 1435, 1449) -- Blindweed
node({ 8845 }, HERBALISM, 245, nil, 1425) -- Ghost Mushroom
node({ 8846 }, HERBALISM, 250, nil, 1448) -- Gromsblood
node({ 13464 }, HERBALISM, 260, nil, 1425, 1448) -- Golden Sansam
node({ 13463 }, HERBALISM, 270, nil, 1448, 1449) -- Dreamfoil
node({ 13465 }, HERBALISM, 280, nil, 1452, 1449) -- Mountain Silversage
node({ 13466 }, HERBALISM, 285, nil, 1423, 1448) -- Plaguebloom
-- Ore, stone, the bars smelted from it, grinding stones and blasting powders.
node({ 2770, 2840, 2835, 3470 }, MINING, 1, "Copper Vein", 1411, 1412)
node({ 2771, 3576, 2836, 2841, 3478 }, MINING, 65, "Tin Vein", 1413, 1424) -- bronze also needs copper
node({ 2775, 2842 }, MINING, 75, "Silver Vein", 1413, 1424)
node({ 2772, 3575, 2838, 3859, 3486, 4377 }, MINING, 125, "Iron Deposit", 1417, 1441)
node({ 2776, 3577 }, MINING, 155, "Gold Vein", 1417, 1441)
node({ 3858, 3860, 7912, 7966, 10505 }, MINING, 175, "Mithril Deposit", 1418, 1446)
node({ 7911, 6037 }, MINING, 230, "Truesilver Deposit", 1425, 1446)
node({ 10620, 12359, 12365, 12644 }, MINING, 245, "Small Thorium Vein", 1449, 1452)
-- Gems, from the first vein that holds them.
node({ 774, 818, 1210 }, MINING, 1, "Copper Vein", 1411, 1412) -- Malachite, Tigerseye, Shadowgem
node({ 1206, 1529, 1705 }, MINING, 65, "Tin Vein", 1413, 1424) -- Moss Agate, Jade, Lesser Moonstone
node({ 7909 }, MINING, 125, "Iron Deposit", 1417, 1441) -- Aquamarine
node({ 3864 }, MINING, 155, "Gold Vein", 1417, 1441) -- Citrine
node({ 7910, 12799 }, MINING, 245, "Small Thorium Vein", 1449, 1452) -- Star Ruby, Large Opal
node({ 12363, 12360, 249426, 249726 }, MINING, 275, "Rich Thorium Vein", 1428, 1452) -- Arcane Crystal and Pitchblende, with their bars

-- { creature, lowest level, highest level, map }, from the easiest. `skin`
-- marks the leathers.
local creatures = {
    -- Leather
    [2318] = { skin = true, { "Dire Mottled Boar", 6, 7, 1411 }, { "Fleeting Plainstrider", 12, 13, 1413 } },
    [2934] = { skin = true, { "Dire Mottled Boar", 6, 7, 1411 } },
    [2319] = {
        skin = true,
        { "Ornery Plainstrider", 16, 17, 1413 },
        { "Stormhide", 22, 23, 1413 },
        { "Elder Shadowhorn Stag", 26, 27, 1440 },
    },
    [4234] = {
        skin = true,
        { "Drywallow Snapper", 37, 38, 1445 },
        { "Drywallow Daggermaw", 40, 41, 1445 },
    },
    [4304] = {
        skin = true,
        { "Starving Blisterpaw", 41, 42, 1446 },
        { "Feral Scar Yeti", 43, 44, 1444 },
        { "Rabid Blisterpaw", 47, 48, 1446 },
    },
    [8170] = {
        skin = true,
        { "Ravasaur Runner", 49, 50, 1449 },
        { "Shardtooth Mauler", 54, 56, 1452 },
    },
    -- Cloth
    [2589] = { { "Kolkar Wrangler", 12, 13, 1413 }, { "Venture Co. Drudger", 14, 15, 1413 } },
    [2592] = { { "Bristleback Hunter", 17, 18, 1413 }, { "Razormane Stalker", 22, 23, 1413 } },
    [4306] = { { "Skullsplitter Warrior", 39, 40, 1434 } },
    [4338] = { { "Vilebranch Scalper", 46, 47, 1425 } },
    [14047] = { { "Dark Adept", 59, 59, 1423 } },
    -- Elements and spiders
    [7067] = {
        { "Furious Stone Spirit", 26, 27, 1442 },
        { "Thundering Boulderkin", 28, 29, 1441 },
        { "Rumbling Exile", 38, 39, 1417 },
    },
    [7069] = {
        { "Whirlwind Ripper", 32, 34, 1443 },
        { "Dust Stormer", 55, 57, 1451 },
    },
    [7070] = {
        { "Boiling Elemental", 27, 28, 1441 },
        { "Cresting Exile", 38, 39, 1417 },
        { "Sea Spray", 47, 48, 1444 },
    },
    [10286] = {
        { "Thistleshrub Dew Collector", 47, 48, 1446 },
        { "Bloodpetal Lasher", 48, 49, 1449 },
        { "Irontree Wanderer", 52, 53, 1448 },
    },
    [7972] = {
        { "Skeletal Flayer", 50, 51, 1422 },
        { "Scourge Soldier", 53, 54, 1423 },
        { "Suffering Highborne", 54, 55, 1452 },
    },
    [8167] = { { "Steeljaw Snapper", 42, 43, 1446 }, { "Saltwater Snapjaw", 49, 50, 1425 } },
    [5116] = { { "Dread Swoop", 32, 33, 1443 } },
    [1475] = { { "Corrupted Scorpid", 10, 11, 1411 }, { "Deepmoss Creeper", 16, 17, 1442 } },
    [3182] = {
        { "Deepmoss Venomspitter", 17, 18, 1442 },
        { "Wildthorn Venomspitter", 24, 25, 1440 },
        { "Plains Creeper", 32, 33, 1417 },
    },
    [7068] = { { "Burning Exile", 38, 39, 1417 }, { "Scorching Elemental", 53, 54, 1449 } },
    [7076] = { { "Greater Obsidian Elemental", 55, 57, 1428 }, { "Desert Rumbler", 56, 58, 1451 } },
    [7082] = { { "Dust Stormer", 55, 57, 1451 } },
    [12803] = { { "Tar Creeper", 51, 52, 1449 }, { "Warpwood Shredder", 53, 54, 1448 } },
    [14227] = { { "Searing Lava Spider", 47, 49, 1427 }, { "Carrion Lurker", 52, 53, 1422 } },
    -- Pearls and clams, inside what these creatures carry
    [5500] = { { "Torn Fin Tidehunter", 31, 32, 1424 }, { "Elder Murk Thresher", 43, 45, 1445 } },
    [7971] = { { "Elder Murk Thresher", 43, 45, 1445 }, { "Coralshell Lurker", 53, 54, 1447 } },
    [13926] = { { "Elder Murk Thresher", 43, 45, 1445 }, { "Coralshell Lurker", 53, 54, 1447 } },
    [7974] = { { "Elder Murk Thresher", 43, 45, 1445 } },
    [730] = { { "Vile Fin Tidecaller", 17, 18, 1421 }, { "Vile Fin Lakestalker", 18, 19, 1421 } },
    -- Meat and eggs
    [2674] = { { "Clattering Crawler", 19, 20, 1440 } },
    [12205] = { { "Darkmist Spider", 35, 36, 1445 }, { "Witherbark Broodguard", 44, 45, 1425 } },
    [769] = { { "Dire Mottled Boar", 6, 7, 1411 }, { "Elder Mottled Boar", 8, 9, 1411 } },
    [2672] = { { "Prairie Wolf", 5, 6, 1412 }, { "Prairie Stalker", 7, 8, 1412 } },
    [6889] = { { "Wiry Swoop", 5, 7, 1412 }, { "Swoop", 7, 9, 1412 } },
    [3173] = { { "Ferocious Grizzled Bear", 11, 12, 1421 }, { "Giant Grizzled Bear", 12, 13, 1421 } },
    [5469] = { { "Greater Plainstrider", 11, 12, 1413 }, { "Ornery Plainstrider", 16, 17, 1413 } },
    [5470] = { { "Stormsnout", 18, 19, 1413 }, { "Thunderhead", 20, 21, 1413 } },
    [1015] = { { "Ghostpaw Runner", 19, 20, 1440 }, { "Ghostpaw Alpha", 27, 28, 1440 } },
    [5471] = { { "Shadowhorn Stag", 22, 23, 1440 }, { "Elder Shadowhorn Stag", 26, 27, 1440 } },
    [3730] = { { "Gray Bear", 21, 22, 1424 }, { "Elder Gray Bear", 25, 26, 1424 } },
    [3685] = { { "Highland Strider", 30, 31, 1417 }, { "Highland Thrasher", 33, 34, 1417 } },
    [12184] = { { "Highland Strider", 30, 31, 1417 }, { "Highland Thrasher", 33, 34, 1417 } },
    [3731] = { { "Mountain Lion", 32, 33, 1416 }, { "Hulking Mountain Lion", 33, 34, 1416 } },
    [3404] = { { "Dread Swoop", 32, 33, 1443 }, { "Dread Flyer", 36, 37, 1443 } },
    [3667] = { { "Drywallow Snapper", 37, 38, 1445 }, { "Drywallow Daggermaw", 40, 41, 1445 } },
    [12037] = { { "Scorpid Hunter", 40, 41, 1446 }, { "Scorpid Dunestalker", 46, 47, 1446 } },
    [12203] = { { "Starving Blisterpaw", 41, 42, 1446 }, { "Blisterpaw Hyena", 44, 45, 1446 } },
    [12208] = { { "Starving Blisterpaw", 41, 42, 1446 }, { "Rabid Blisterpaw", 47, 48, 1446 } },
}

-- Bolts come from the cloth of the same tier, a cured hide from the beasts of
-- its leather.
local madeFrom = {
    [4236] = 4234,
    [2996] = 2589,
    [2997] = 2592,
    [4305] = 4306,
    [4339] = 4338,
    [14048] = 14047,
}

-- Fishing: the zones where the largest share of the catches is this fish, best
-- first. Zones only the Alliance reaches safely are left out.
local alliance = { [1426] = true, [1429] = true, [1432] = true, [1433] = true, [1436] = true }
alliance[1437], alliance[1438], alliance[1439], alliance[1453] = true, true, true, true
alliance[1455], alliance[1457] = true, true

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
            share = field and addon.FishingLoot.measuredShare(map, item, field:fishing(map)) or share
            if share and share >= 10 then
                best[#best + 1] = { map = map, share = share }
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
