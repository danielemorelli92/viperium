local _, addon = ...
-- What a recipe asks to stand near (an anvil, a forge, a fire, a feature of the
-- camp) and where the nearest one is for a Horde character.
local L, View = addon.L, addon.RewardRecipeMaterialsView
local bagCount, itemLabel = View.ui.bagCount, View.ui.itemLabel
local Stations = {}
addon.ProfessionStations = Stations

local Data = addon.CraftStationsData
local FORGE, FIRE = 3, 4
local MINING, COOKING = 186, 185
local ORGRIMMAR = 1454
-- The features a player puts beside a campfire (SpellFocusObject).
local FIRST_FEATURE, LAST_FEATURE = 2248, 2281
-- The campfires of Cooking, the plainest first: any of them cooks. The basic one
-- asks for one wood and the flint, which stays.
local KITS, BASIC_KIT, WOOD, FLINT = { 279981, 279961, 279974 }, 279981, 4470, 4471
-- The Cooking that the others ask for to be placed.
local KIT_RANKS = { [279961] = 90, [279974] = 220 }
-- Farther than this a fire is not worth the walk for who can light one, yards.
Stations.walk = 300
-- Within this the station is at hand: it needs no arrow, yards.
Stations.beside = 30

local asked, places

local function read()
    asked, places = {}, {}
    for kind, list in pairs(Data.recipes) do
        for id in list:gmatch("%d+") do
            asked[tonumber(id)] = kind
        end
    end
    for kind, continent, north, west, map, x, y in
        Data.places:gmatch("(%d+);(%d+);(%-?%d+);(%-?%d+);(%d+);([%d.]+);([%d.]+)")
    do
        kind = tonumber(kind)
        places[kind] = places[kind] or {}
        table.insert(places[kind], {
            continent = tonumber(continent),
            north = tonumber(north),
            west = tonumber(west),
            map = tonumber(map),
            x = tonumber(x),
            y = tonumber(y),
        })
    end
end

--- What a recipe (its spell) asks to stand near, nil for nothing. Who smelts
--- or cooks is near a forge or a fire also with a recipe the data lacks.
function Stations.of(recipe, skill)
    if not asked then
        read()
    end
    return recipe and asked[recipe] or skill == MINING and FORGE or skill == COOKING and FIRE or nil
end

--- The nearest station to the player on the continent, with its distance in
--- yards. Where the client hides the position, or from an isle without one: a
--- station of `city`, else of Orgrimmar.
function Stations.nearest(platform, kind, city)
    if not places then
        read()
    end
    local player, best, closest = addon.Pointer.playerPoint(platform), nil, nil
    for _, place in ipairs(places[kind] or {}) do
        local _, distance = addon.Pointer.direction(place, player)
        if distance and (not closest or distance < closest) then
            best, closest = place, distance
        end
    end
    if best then
        return best, closest
    end
    local home
    for _, place in ipairs(places[kind] or {}) do
        if place.map == city then
            return place
        end
        home = home or place.map == ORGRIMMAR and place or nil
    end
    return home
end

-- How to light a fire here, and whether the character has what it takes.
local function ownFire(view)
    local platform, rank = view.core.platform, view:ownSkill(COOKING).rank or 1
    local function owned(item)
        return (bagCount(platform, item) or 0) > 0
    end
    for _, kit in ipairs(KITS) do
        if owned(kit) and rank >= (KIT_RANKS[kit] or 1) then
            return L.craftFireKit:format(itemLabel(platform, kit)), true
        end
    end
    local text = L.craftFireWood:format(
        itemLabel(platform, BASIC_KIT),
        itemLabel(platform, WOOD),
        itemLabel(platform, FLINT)
    )
    return text, owned(WOOD) and owned(FLINT)
end

--- Adds to a step of Guidami what its recipe asks to stand near: the nearest
--- place on the map of the step, or how to have one here.
function Stations.add(view, state, recipe, skill)
    local kind = Stations.of(recipe, skill)
    if not kind then
        return
    end
    local platform, facts = view.core.platform, state.facts or {}
    state.facts = facts
    if kind >= FIRST_FEATURE and kind <= LAST_FEATURE then
        facts[#facts + 1] = { L.craftStationNeeded, Data.names[kind] }
        facts[#facts + 1] = L.craftStationCamp
        return
    end
    local own, ready
    if kind == FIRE and skill == COOKING then
        own, ready = ownFire(view)
    end
    local place, distance = Stations.nearest(platform, kind, view.capital)
    if place and not (ready and (distance or math.huge) > Stations.walk) then
        local zone = View.ui.destinationName(platform, place.map)
        zone = zone and addon.Widgets.display(zone)
        local name = L.craftStations[kind]
        facts[#facts + 1] = { name, zone and L.professionSpot:format(zone, place.x, place.y) }
        state.place = zone
        if not distance or distance > Stations.beside then
            state.map = { map = place.map, x = place.x, y = place.y, label = name }
        end
    elseif not own then
        facts[#facts + 1] =
            { L.craftStationNeeded, addon.joined(Data.names[kind], L.craftStationInside[kind]) }
    end
    facts[#facts + 1] = own
end
