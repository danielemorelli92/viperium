local _, addon = ...
-- Where a character gathers best: the zones in order, for a rank to raise, for
-- gold or for a material. Everything is worked out on the client from the known
-- places (GatheringSpots) and those the guild found (FieldData), when a page
-- asks for it.
local Spots = addon.GatheringSpots

-- Nobody knows how fast things come back on Forever, nor how many of the places
-- are taken at a time. The figures below are assumptions: they put the zones in
-- order, and the pages show no yield, only places and a rough duration.
local Advisor = {}
addon.GatheringAdvisor = Advisor

local HERBALISM, MINING, SKINNING, FISHING = 182, 186, 393, 356
Advisor.skills = { [HERBALISM] = true, [MINING] = true, [SKINNING] = true, [FISHING] = true }

local WALK, RIDE, RIDING_LEVEL = 7, 11.2, 40 -- yards a second
local DETOUR = 1.3 -- walked over straight yards
local RESPAWN = 600 -- a lap is worth no more than one harvest in this time
-- Seconds at one place, share of the places taken, units it gives.
-- The herbs of a place doubled on 17 December 2026.
Advisor.harvest = {
    [HERBALISM] = { 5, 0.3, 4 },
    [MINING] = { 8, 0.3, 3 },
    [SKINNING] = { 30, 0.8, 1 },
    [FISHING] = { 45, 0.4, 3 },
}
local RARE = 0.1 -- a rare vein in a place where it may appear
local ISLAND, GUARDED = 2521, 1431 -- Zephras Isle, a paid pack; Duskwood, an Alliance town
local ABOVE = 2 -- levels a creature or a zone may be above the character
local FEW = 12 -- a zone with fewer places counts less: others empty it
local leathers = { 2318, 2319, 4234, 4304, 8170 }

local function digit(byte)
    return byte >= 97 and byte - 71
        or byte >= 65 and byte - 65
        or byte >= 48 and byte + 4
        or byte == 45 and 62
        or 63
end

--- The number written by a few characters of the packed places.
function Advisor.digits(text)
    local value = 0
    for index = 1, #text do
        value = value * 64 + digit(text:byte(index))
    end
    return value
end

--- Calls visit(x, y) for every packed place, as shares of the map.
function Advisor.unpack(text, visit)
    for index = 1, #text, 3 do
        local a, b, c = text:byte(index, index + 2)
        local value = digit(a) * 4096 + digit(b) * 64 + digit(c)
        local y = value % 512
        visit(((value - y) / 512 + 0.5) / 512, (y + 0.5) / 512)
    end
end

local nodeOf = {}
for index, node in ipairs(Spots.nodes) do
    for _, item in ipairs(node[4]) do
        nodeOf[item] = nodeOf[item] or index
    end
end

--- The profession that gathers an item from a place on the map, or nil.
function Advisor.skillOf(item)
    for _, leather in ipairs(leathers) do
        if leather == item then
            return SKINNING
        end
    end
    return nodeOf[item] and Spots.nodes[nodeOf[item]][1]
end

local function gives(node, item)
    for _, id in ipairs(node[4]) do
        if id == item then
            return true
        end
    end
    return false
end

-- The chance of a skill point: sure up to 25 ranks above the place, high up to
-- 50 as in Classic, or up to 65 for the herbs of Forever, low up to 100.
local function chance(skill, rank, required)
    local above, high = rank - required, skill == HERBALISM and 65 or 50
    return above < 0 and 0 or above < 25 and 1 or above < high and 0.75 or above < 100 and 0.25 or 0
end

--- What is known of the character: { level, ranks = { [skill] = { rank, maximum } } }.
function Advisor.character(core)
    local profile = core.profiles and core.profiles:localProfile(core.character)
    local professions = profile and profile.professions
    local member = core.roster and core.roster.members[core.character]
    local ranks = {}
    for _, row in ipairs(professions and professions.values or {}) do
        ranks[row.id] = { row.rank, row.maximum }
    end
    return { level = member and member.level or 1, ranks = ranks }
end

local function currentMap(core)
    local maps = core.platform.api.C_Map
    return maps and core.platform:read(maps.GetBestMapForUnit, "player")
end

local function parentOf(platform, map)
    local maps = platform.api.C_Map
    local info = maps and map and platform:read(maps.GetMapInfo, map)
    return type(info) == "table" and platform:plain(info.parentMapID) or nil
end

--- Width and height of a zone in yards.
function Advisor.sizeOf(platform, map)
    local maps = platform.api.C_Map
    if maps and type(maps.GetMapWorldSize) == "function" then
        local ok, width, height = pcall(maps.GetMapWorldSize, map)
        width, height = platform:plain(width), platform:plain(height)
        if
            ok
            and type(width) == "number"
            and type(height) == "number"
            and width > 100
            and height > 100
            and width < 100000
            and height < 100000
        then
            return width, height
        end
    end
    return 4500, 3000
end

-- What one unit of an item is worth, in copper: the auctions, else a merchant.
local function worth(core, item)
    local prices = core.prices
    if not prices then
        return nil
    end
    local auction = prices:auction(item)
    if auction then
        return auction.price, true
    end
    local sold = prices:sellPrice(item)
    return sold and sold > 0 and sold or nil
end

--- The goals a character can choose for a profession: "rank" until it is at its
--- maximum, then "gold".
function Advisor.goal(core, skill, mode, item)
    local character = Advisor.character(core)
    local rank = character.ranks[skill]
    if not rank then
        return nil
    end
    local canRise = rank[1] < rank[2]
    return {
        skill = skill,
        rank = rank[1],
        level = character.level,
        item = item,
        canRise = canRise,
        mode = item and "item" or mode == "gold" and "gold" or canRise and "rank" or "gold",
    }
end

-- How much one harvest of a place counts for the goal, nil when it cannot be
-- gathered or adds nothing. Without a price the rank it needs stands for it.
local function valueOf(core, goal, required, items, values)
    if goal.rank < required then
        return nil
    elseif goal.mode == "rank" then
        local share = goal.skill == FISHING and 1 or chance(goal.skill, goal.rank, required)
        return share > 0 and share or nil
    end
    local best
    for _, item in ipairs(items) do
        if goal.mode == "item" then
            best = item == goal.item and 1 or best
        else
            if values[item] == nil then
                local price, auction = worth(core, item)
                values[item] = price or false
                values.auction = values.auction or auction
            end
            if values[item] then
                best = math.max(best or 0, values[item])
            end
        end
    end
    if goal.mode == "gold" and not best then
        return nil, items[1] and required
    end
    return best
end

local function leathersOf(kinds)
    local items = {}
    for index = 1, #kinds do
        items[index] = leathers[tonumber(kinds:sub(index, index))]
    end
    return items
end

-- The creatures to skin, each kind with its places.
local function addHerds(goal, zone, add)
    local rankFor = addon.GatheringPlaces.skinningRank
    for _, herd in ipairs(zone and zone.skins or {}) do
        local name, low, high, kinds, places, presumed = unpack(herd)
        -- The same margin as GatheringPlaces.material.
        if high <= goal.level + ABOVE then
            add({
                name = name,
                creature = true,
                low = low,
                high = high,
                places = places,
                count = #places / 3,
                presumed = presumed,
            }, rankFor(high), leathersOf(kinds))
        end
    end
end

-- The herbs, the veins or the pools, each kind with its places.
local function addNodes(goal, zone, add)
    for index, places in pairs(zone and zone.nodes or {}) do
        local node = Spots.nodes[index]
        if node[1] == goal.skill then
            add({
                name = node[3],
                order = index,
                rare = node.rare,
                places = places,
                count = #places / 3,
            }, node[2], node[4])
        end
    end
end

-- The share of the fish that stays on the hook: below a rank nothing bites;
-- above, more and more.
local function hooked(goal, map)
    if goal.skill ~= FISHING then
        return 1
    end
    local waters = addon.FishingData.zones[map]
    local skill = waters and waters.skill or 1
    return goal.rank >= skill and 1 or math.max(0, (goal.rank - (skill - 95)) / 95)
end

-- The places that the guild found, each item apart. `guesses` lets in what has
-- no price, for a zone where nothing has one.
local function addFinds(core, goal, map, values, rows, guesses)
    local field, found = core.fieldData, {}
    for _, spot in ipairs(field and field:spots(map) or {}) do
        local node = Spots.nodes[nodeOf[spot.item] or 0]
        local skill = spot.skin and SKINNING or node and node[1]
        local required = spot.skin and spot.high and addon.GatheringPlaces.skinningRank(spot.high)
            or node and node[2]
        if skill == goal.skill and required and (not spot.skin or spot.high <= goal.level + ABOVE) then
            local row = found[spot.item]
            -- A refusal is not kept: the same leather also comes from lower creatures.
            if not row then
                local weight, guess = valueOf(core, goal, required, { spot.item }, values)
                weight = weight or guess and guesses and guess / 1000
                row = weight
                        and {
                            name = node and node[3],
                            item = spot.item,
                            rare = node and node.rare,
                            creature = spot.skin,
                            weight = weight * (node and node.rare and RARE or 1),
                            spots = {},
                            count = 0,
                            found = true,
                        }
                    or false
                found[spot.item] = row
                rows[#rows + 1] = row or nil
            end
            if row then
                row.spots[#row.spots + 1] = spot
                row.count = row.count + 1
            end
        end
    end
end

--- The places of a zone that serve the goal, by kind: { name, weight, count,
--- places, low, high, presumed }. The guild's own places come last, each kind apart.
function Advisor.sources(core, goal, map, values)
    local zone, rows, unpriced = Spots.zones[map], {}, {}
    local function add(row, required, items)
        local weight, guess = valueOf(core, goal, required, items, values)
        if weight then
            row.weight = weight * (row.rare and RARE or 1)
            rows[#rows + 1] = row
        elseif guess then
            row.weight = guess * (row.rare and RARE or 1) / 1000
            unpriced[#unpriced + 1] = row
        end
    end
    if goal.skill == SKINNING then
        addHerds(goal, zone, add)
    else
        local share = hooked(goal, map)
        if share > 0 then
            addNodes(goal, zone, add)
        end
        for _, row in ipairs(rows) do
            row.weight = row.weight * share
        end
    end
    -- With some prices known, what has none is left out of the comparison.
    local priced = rows[1] ~= nil
    rows = priced and rows or unpriced
    addFinds(core, goal, map, values, rows, not priced)
    table.sort(rows, function(a, b)
        local left, right = a.weight * a.count, b.weight * b.count
        if left ~= right then
            return left > right
        end
        return (a.order or 0) < (b.order or 0) or (a.order or 0) == (b.order or 0) and a.count > b.count
    end)
    return rows
end

--- Whether a zone has nothing but rare veins. Elsewhere one of them takes the
--- place of a common one, already counted.
function Advisor.onlyRare(rows)
    for _, row in ipairs(rows) do
        if not row.rare then
            return false
        end
    end
    return true
end

--- Seconds to cover so many yards of a map, where no road is straight.
function Advisor.travel(goal, yards)
    return yards * DETOUR / (goal.level >= RIDING_LEVEL and RIDE or WALK)
end

--- Yards of a round trip through `count` places spread over an area.
function Advisor.roundTrip(count, area)
    return 0.71 * math.sqrt(count * area)
end

-- What a lap of the whole zone gives for each second.
local function rate(core, goal, map, rows)
    local seconds, taken, units = unpack(Advisor.harvest[goal.skill])
    local width, height = Advisor.sizeOf(core.platform, map)
    local places, stops, gain, onlyRare = 0, 0, 0, Advisor.onlyRare(rows)
    for _, row in ipairs(rows) do
        local present = row.count * taken
        if onlyRare or not row.rare then
            places, stops = places + row.count, stops + present
        end
        gain = gain + present * row.weight * (goal.mode == "rank" and 1 or units)
    end
    local lap = Advisor.travel(goal, Advisor.roundTrip(places, width * height)) + stops * seconds
    return gain / math.max(lap, RESPAWN), places
end

local cache = setmetatable({}, { __mode = "k" })

local function remembered(core, key, build)
    local prices, field = core.prices, core.fieldData
    local stamp = ("%s.%s"):format(tostring(prices and prices.revision), tostring(field and field.revision))
    local kept = cache[core]
    if not kept or kept.stamp ~= stamp then
        kept = { stamp = stamp, values = {} }
        cache[core] = kept
    end
    local value = kept.values[key]
    if value == nil then
        value = build() or false
        kept.values[key] = value
    end
    return value or nil
end

local function keyOf(goal, ...)
    return table.concat({ goal.skill, goal.mode, goal.item or 0, goal.rank, goal.level, ... }, ".")
end

--- The zones for a goal, best first: { map, places, names, low, high, above,
--- presumed, here }. `above` marks a zone beyond the character's level, listed
--- only when there is no other. `priced` tells whether auction prices counted.
function Advisor.zones(core, goal)
    if not goal then
        return {}
    end
    local here = currentMap(core)
    return remembered(core, keyOf(goal, tostring(here)), function()
        local platform, values, result, above = core.platform, {}, {}, {}
        local continent = parentOf(platform, here)
        for map, zone in pairs(Spots.zones) do
            -- Who has no pack cannot reach the isle: only for those already there.
            local rows = (map ~= ISLAND or map == here) and Advisor.sources(core, goal, map, values) or {}
            if rows[1] then
                local score, places = rate(core, goal, map, rows)
                if map == here then
                    score = score * 1.25
                elseif continent and parentOf(platform, map) ~= continent then
                    score = score * 0.9
                end
                score = map == GUARDED and score * 0.7 or score
                score = score * math.min(1, places / FEW)
                local row = {
                    map = map,
                    score = score,
                    places = places,
                    names = Advisor.names(rows, 3),
                    here = map == here,
                }
                for index, source in ipairs(rows) do
                    row.found = row.found or source.found
                    -- The levels of the creatures named, not of every stray one.
                    if source.low and index <= 3 then
                        row.low = math.min(row.low or 255, source.low)
                        row.high = math.max(row.high or 0, source.high)
                    end
                end
                row.presumed = rows[1].presumed
                row.lead = rows[1].low and { rows[1].name, rows[1].low, rows[1].high } or nil
                -- The levels of the creatures already count for Skinning.
                row.above = goal.skill ~= SKINNING and zone.low > goal.level + ABOVE
                table.insert(row.above and above or result, row)
            end
        end
        local list = result[1] and result or above
        table.sort(list, function(a, b)
            return a.score > b.score or a.score == b.score and a.map < b.map
        end)
        list.priced = values.auction == true
        return list
    end) or {}
end

--- The best zone to raise a gathering profession: its map, what to look for
--- there and the map of the next best. Without known places, the documented
--- zone of the rank (ProfessionAdvice, GatheringPlaces).
function Advisor.zone(core, skill, rank)
    local goal = Advisor.goal(core, skill)
    local zones = goal and goal.canRise and Advisor.zones(core, goal) or {}
    if zones[1] and not zones[1].above then
        return zones[1].map, addon.copy(zones[1].names), zones[2] and zones[2].map
    end
    local map = addon.ProfessionAdvice.gatheringZone(skill, rank)
    if not map then
        return nil
    end
    return map, addon.GatheringPlaces.leveling(skill, rank)
end

--- Whether "Dove farmare" has zones to show for { skill, item }.
function Advisor.available(core, request)
    return Advisor.zones(core, Advisor.goal(core, request.skill, nil, request.item))[1] ~= nil
end

--- The profession and the item to look for in order to have a material: the
--- ore of a bar, the vein of a gem. Nil when no place on the map gives it.
function Advisor.source(item)
    local from, name = addon.GatheringPlaces.source(item)
    local skill = Advisor.skillOf(from)
    if skill then
        return skill, from
    end
    for _, node in ipairs(name and Spots.nodes or {}) do
        if node[3] == name then
            return node[1], node[4][1]
        end
    end
end

--- The place of a material (GatheringPlaces.material) in the best zones for
--- this character, unchanged when their places are not known. Fish keep the
--- waters with the largest share of catches: pools are only a part of them.
function Advisor.material(core, item, place)
    local skill, from = Advisor.source(item)
    if not place or not skill or skill == FISHING then
        return place
    end
    local zones = Advisor.zones(core, Advisor.goal(core, skill, nil, from))
    local first = zones[1]
    if not first or first.above or skill == SKINNING and not first.lead then
        return place
    end
    local result = addon.copy(place)
    if skill == SKINNING then
        result.kind = "skin"
        result.name, result.low, result.high = unpack(first.lead)
        result.maps = { first.map }
    else
        result.maps = { first.map, zones[2] and zones[2].map }
    end
    return result
end

--- The names of the kinds that weigh most, without repeats.
function Advisor.names(rows, limit)
    local names, seen = {}, {}
    for _, row in ipairs(rows) do
        if row.name and not seen[row.name] and #names < limit then
            seen[row.name] = true
            names[#names + 1] = row.name
        end
    end
    return names
end

--- Whether a place is already known: the client then has nothing to tell the
--- guild. Creatures wander, so theirs reach further, and further still for
--- those of the level skinned. A rare vein appears where any other vein does.
--- Without `field` only the lists count.
function Advisor.known(map, item, skinned, x, y, field, rank)
    local zone, near = Spots.zones[map], false
    if not zone then
        -- A city, an instance or a zone the Horde has no business in.
        return true
    end
    local reach = skinned and 0.04 or 0.015
    local function visit(left, top)
        near = near or math.abs(left - x) <= reach and math.abs(top - y) <= reach
    end
    if skinned then
        for _, herd in ipairs(zone.skins) do
            reach = rank and rank >= herd[2] and rank <= herd[3] and 0.07 or 0.04
            Advisor.unpack(herd[5], visit)
        end
        reach = 0.04
    else
        local rare = false
        for _, node in ipairs(Spots.nodes) do
            rare = rare or node.rare and node[1] == MINING and gives(node, item)
        end
        for index, places in pairs(zone.nodes) do
            if gives(Spots.nodes[index], item) or rare and Spots.nodes[index][1] == MINING then
                Advisor.unpack(places, visit)
            end
        end
    end
    for _, spot in ipairs(not near and field and field:spots(map) or {}) do
        if (spot.skin or false) == skinned and (skinned or spot.item == item) then
            visit(spot.x, spot.y)
        end
    end
    return near
end
