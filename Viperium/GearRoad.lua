local _, addon = ...
-- The road of a character to the best equipment with the raids: for each place
-- what is worn now, the best piece before the raids and the best one with them
-- (PreRaid), and where each piece comes from. It only reads: nothing is shared.
local Road = {}
addon.GearRoad = Road

local PreRaid, Data = addon.PreRaid, addon.PreRaidData
local pairSlots = {
    { "Finger0Slot", "Finger1Slot" },
    { "Trinket0Slot", "Trinket1Slot" },
    { "MainHandSlot", "SecondaryHandSlot" },
}

-- Two pieces that can go in either place take the one where they already are.
local function align(stops, field, other)
    for _, slots in ipairs(pairSlots) do
        local first, second = stops[slots[1]], stops[slots[2]]
        local a, b = first and first[field], second and second[field]
        if
            a
            and b
            and (first[other] == b or second[other] == a)
            and first[other] ~= a
            and second[other] ~= b
        then
            first[field], second[field] = b, a
        end
    end
end

-- The instance whose area a source of the world catalogue names. The catalogue
-- of the dungeons does not have the areas of the raids.
local raidAreas = { [2159] = "onyxiasLair", [16597] = "hyjalSummit", [16871] = "barrowDeeps" }
local instances
local function byArea(area)
    if not instances then
        instances = {}
        for id, key in pairs(raidAreas) do
            instances[id] = key
        end
        for key, instance in pairs(addon.DungeonData.instances) do
            if instance.area then
                instances[instance.area] = key
            end
        end
    end
    return instances[area]
end

--- The dungeon or raid of a source, nil outside.
function Road.instance(data)
    local key = type(data) == "table" and type(data.key) == "string" and data.key or ""
    return type(data) == "table" and data.dungeon or byArea(tonumber(key:match("@(%d+)")))
end

--- The raid of a source, nil for any other place.
function Road.raid(data)
    local key = Road.instance(data)
    return key and addon.Squads.raids[key] and key or nil
end

--- Where a piece comes from: { way, dungeon, raid, npc }; an open raid comes
--- before the other ways only for a piece of the list with the raids.
function Road.where(core, id, raids)
    local found
    for _, way in ipairs(addon.ItemSteps.ways(core, id)) do
        local data = type(way.data) == "table" and way.data or {}
        local key = type(data.key) == "string" and data.key or ""
        local dungeon = Road.instance(data)
        local place = {
            way = way,
            dungeon = dungeon,
            raid = Road.raid(data),
            npc = tonumber(key:match("^dungeon:[^:]+:boss:(%d+)$") or key:match("^world:d(%d+)")),
        }
        if raids and place.raid then
            return place
        end
        found = found or place
    end
    return found or {}
end

--- The places of a build, in the order of the character sheet:
--- { slot, worn, pre, raid, state, preOwned, raidOwned }. `worn` holds the ID
--- worn in each slot, `owned(id)` says where a piece is ("worn", "bags",
--- "bank"), `fit` is the comparison of PreRaid.fit when there is one. The state
--- is "raid" or "pre" for the list reached, "missing" for neither; a piece
--- better than the pre-raid one counts as "pre". `lacks(profession)` leaves out
--- what only who has a profession can wear (PreRaid.lacks).
function Road.read(build, worn, owned, fit, lacks)
    local stops, list = {}, {}
    for _, slot in ipairs(Data.slots) do
        local pre, raid = PreRaid.piece(build, slot, lacks), PreRaid.raidPiece(build, slot, lacks)
        if pre or raid then
            local stop = { slot = slot, worn = worn[slot], pre = pre, raid = raid }
            stops[slot], list[#list + 1] = stop, stop
        end
    end
    align(stops, "pre", "worn")
    align(stops, "raid", "pre")
    align(stops, "raid", "worn")
    -- With the two-handed weapon of the raids the off hand has no goal left.
    local main, off = stops.MainHandSlot, stops.SecondaryHandSlot
    if off and not off.raid and main and main.raid and owned(main.raid) then
        for index = #list, 1, -1 do
            if list[index] == off then
                table.remove(list, index)
            end
        end
    end
    local counts = { raid = 0, pre = 0, missing = 0 }
    for _, stop in ipairs(list) do
        stop.preOwned = stop.pre and owned(stop.pre)
        stop.raidOwned = stop.raid and owned(stop.raid)
        stop.beaten = stop.worn ~= nil and fit ~= nil and fit.beaten ~= nil and fit.beaten[stop.pre] == true
        stop.state = stop.raidOwned and "raid" or (stop.preOwned or stop.beaten) and "pre" or "missing"
        counts[stop.state] = counts[stop.state] + 1
    end
    return list, counts
end

--- How many places of the list have their piece: { pre = { done, total },
--- raid = { done, total } }.
function Road.goals(list)
    local goals = { pre = { done = 0, total = 0 }, raid = { done = 0, total = 0 } }
    local function add(goal, done)
        goal.total, goal.done = goal.total + 1, goal.done + (done and 1 or 0)
    end
    for _, stop in ipairs(list) do
        if stop.pre then
            add(goals.pre, stop.state ~= "missing")
        end
        if stop.raid then
            add(goals.raid, stop.raidOwned)
        end
    end
    return goals
end

--- The place to open on: the piece that gains most, else the first one left.
function Road.first(list, fit)
    for _, gap in ipairs(fit and fit.gaps or {}) do
        for _, stop in ipairs(list) do
            if stop.state == "missing" and (stop.pre == gap.id or stop.pre == gap.second) then
                return stop.slot
            end
        end
    end
    for _, state in ipairs({ "missing", "pre", "raid" }) do
        for _, stop in ipairs(list) do
            if stop.state == state then
                return stop.slot
            end
        end
    end
end

--- The cards of one place after the worn piece: { id, kind, owned, next }.
--- `kind` is "pre", "raid" or "both"; the first one not owned is the next step.
function Road.steps(stop)
    local steps = {}
    if stop.pre and stop.pre ~= stop.raid and not (stop.beaten and not stop.preOwned) then
        steps[1] = { id = stop.pre, kind = "pre", owned = stop.preOwned }
    end
    if stop.raid then
        steps[#steps + 1] =
            { id = stop.raid, kind = stop.pre == stop.raid and "both" or "raid", owned = stop.raidOwned }
    end
    for _, step in ipairs(steps) do
        -- Who has the piece of the raids does not go back for the other one.
        if not step.owned and not stop.raidOwned then
            step.next = true
            break
        end
    end
    return steps
end
