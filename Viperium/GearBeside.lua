local _, addon = ...
-- What the panel beside the character window says, as data: how close the gear of
-- the build in play is to the best one before the raids, what to put on now, the
-- next pieces from the easiest and how each place is. The numbers are those of
-- Equipaggiamento and of Percorso BIS; nothing is worked out here in another way,
-- and nothing leaves this client.
local L = addon.L
local display = addon.Widgets.display
local Choices, Owned, PreRaid, Squads = addon.EquipmentChoices, addon.OwnedGear, addon.PreRaid, addon.Squads
local Beside = {}
Beside.__index = Beside
addon.GearBeside = Beside

-- The pieces still to get that are shown, and how hard each kind is.
Beside.limit = 3
local ranks = { now = 1, short = 2, guild = 2, long = 3 }

function Beside.new(core)
    return setmetatable({ core = core }, Beside)
end

--- The builds the gear is compared for (Loot.builds), nil while they are not known.
function Beside.builds(core)
    local service, member = core.upgrades, core.roster and core.roster.members[core.character]
    if not service or not member or core.profiles.equipmentComparisonPending then
        return nil
    end
    local upgrades = addon.DungeonUpgrades.of(core)
    upgrades:follow(service, member)
    return upgrades:currentBuilds(service, member)
end

-- What the reading depends on: another one as soon as this changes. Cheap, the
-- panel asks twice a second while it is open.
function Beside:stamp()
    local core = self.core
    local service, record = core.upgrades, core.private and core.private:record()
    local known = Squads.of(core).fits[core.character]
    return {
        core.character or false,
        service.personalRevision or 0,
        service.bagRevision or 0,
        service.arrivalRevision or 0,
        service.chosenProfile or false,
        known or false,
        record and record.upgradeSnapshot or false,
    }
end

function Beside.same(a, b)
    for index = 1, math.max(#a, #b) do
        if a[index] ~= b[index] then
            return false
        end
    end
    return true
end

-- The road of the build, its stops and its fit: of the one chosen by hand in
-- Equipaggiamento, else of the one in play. Nil for a build without a list.
function Beside:road(selection)
    local core = self.core
    local now = core.platform:time() or 0
    if not selection then
        Squads.of(core):advance({ core.character }, now)
        addon.breathe()
        return addon.BisRoad.of(core):read(), addon.BisRoad.of(core)
    end
    local build = tostring(selection.key):match("^model:(%w+)$")
    if not build or not addon.PreRaidData.lists[build] then
        return nil
    end
    if not self.chosen or self.chosen.build ~= build then
        self.chosen = addon.BisRoad.new(core, build)
    end
    return self.chosen:read(), self.chosen
end

-- Where a piece is got, in a few words: "Lower Blackrock Spire, 14%", "Lo fa Elena",
-- the name of a quest.
local function placeOf(core, fact)
    local way = fact.way
    if fact.dungeon and way and way.kind ~= "quest" then
        local name = addon.DungeonCatalogue.name(core.platform, fact.dungeon)
        local data = type(way.data) == "table" and way.data or {}
        local chance = addon.ItemSources.dungeonChance(fact.id, data)
        local text = name and display(name) or ""
        return chance and text ~= "" and L.beside.chance:format(text, math.floor(chance / 100 + 0.5)) or text
    end
    return addon.WishParts.source(core, fact)
end

--- The same of a piece by its number, "" when nothing is known.
function Beside.place(core, id)
    local fact = addon.WishRoad.facts(core, id)
    return fact.way and placeOf(core, fact) or ""
end

local function slotName(slot)
    return slot and L.equipmentSlots[slot] or ""
end

local function easier(a, b)
    if a.rank ~= b.rank then
        return a.rank < b.rank
    elseif (a.percent or 0) ~= (b.percent or 0) then
        return (a.percent or 0) > (b.percent or 0)
    end
    return a.id < b.id
end

local function cut(rows, limit)
    for index = #rows, limit + 1, -1 do
        rows[index] = nil
    end
    return rows
end

-- What misses of the best set before the raids, from the easiest.
local function fromList(core, road, reader, held)
    local rows = {}
    local function toGet(id)
        return id and not held[id] and PreRaid.missing(core, road.build, id) and id or nil
    end
    for _, gap in ipairs(road.fit.gaps) do
        local id, pair = toGet(gap.id), toGet(gap.second)
        if id or pair then
            local fact = reader:facts(id or pair)
            rows[#rows + 1] = {
                id = id or pair,
                slot = gap.slot,
                detail = gap.second and L.beside.hands or slotName(gap.slot),
                place = placeOf(core, fact),
                percent = gap.percent,
                rank = ranks[fact.effort] or 4,
            }
            addon.breathe()
        end
    end
    table.sort(rows, easier)
    return cut(rows, Beside.limit)
end

-- With that set done, the pieces of the raids, in the order the raids open.
local function fromRaids(core, road, reader)
    local rows, order = {}, {}
    for index, key in ipairs(Squads.order) do
        order[key] = index
    end
    for _, stop in ipairs(road.stops) do
        if stop.raid and not stop.raidOwned and PreRaid.missing(core, road.build, stop.raid) then
            local fact = reader:facts(stop.raid, true)
            rows[#rows + 1] = {
                id = stop.raid,
                slot = stop.slot,
                detail = slotName(stop.slot),
                place = placeOf(core, fact),
                rank = order[fact.raid] or 4,
            }
            addon.breathe()
        end
    end
    table.sort(rows, easier)
    return cut(rows, Beside.limit)
end

-- Below the level of the list: what improves the character now, as Panoramica says.
local function fromFinds(core)
    local advice, rows = core.activities, {}
    local snapshot = advice and advice.owner == core.character and advice.result or nil
    for _, find in ipairs(addon.HomeFinds.list(core, snapshot, 2 * Beside.limit)) do
        if find.slot ~= "bags" and L.equipmentSlots[find.slot] then
            local place = Beside.place(core, find.id)
            rows[#rows + 1] = {
                id = find.id,
                link = find.link,
                slot = find.slot,
                detail = find.detail,
                place = place ~= "" and place or find.source or "",
                percent = find.percent,
                rank = ranks[find.effort] or 4,
                page = find.page,
                target = find.target,
            }
            addon.breathe()
        end
    end
    table.sort(rows, easier)
    return cut(rows, Beside.limit)
end

-- Each place as worn: `tone` is "best" for a place that has the piece of the list,
-- "better" for one that can gain, nil when nothing is known of it.
local function places(state, equipment, stops)
    local bySlot, ready, better = {}, {}, {}
    for _, stop in ipairs(stops or {}) do
        bySlot[stop.slot] = stop
    end
    for _, row in ipairs(state.wear) do
        ready[row.slot] = row.held
    end
    for _, row in ipairs(state.next) do
        better[row.slot] = true
    end
    for _, slot in ipairs(Choices.slots) do
        local piece, stop = equipment[slot], bySlot[slot]
        local worn = type(piece) == "table" and piece or nil
        if worn or stop or not stops then
            local tone
            if stop and stop.pre then
                tone = stop.state == "missing" and "better" or "best"
            elseif better[slot] or ready[slot] then
                tone = "better"
            end
            state.slots[#state.slots + 1] = {
                slot = slot,
                id = worn and worn.id,
                link = worn and worn.link,
                tone = tone,
                ready = ready[slot],
            }
        end
    end
end

-- The pieces at hand, those of the bags first, then from the most useful.
local function atHand(core, selection)
    local rows, held = {}, {}
    for _, row in ipairs((Owned.toWear(core, selection, true))) do
        local item = row.item
        held[item.id] = true
        rows[#rows + 1] = {
            slot = row.slot,
            id = item.id,
            link = item.link,
            held = item.held,
            percent = row.result and row.result.gainPercent or nil,
            with = row.with and row.with.id or nil,
        }
    end
    table.sort(rows, function(a, b)
        if a.held ~= b.held then
            return a.held == "bags"
        elseif (a.percent or 0) ~= (b.percent or 0) then
            return (a.percent or 0) > (b.percent or 0)
        end
        return a.slot < b.slot
    end)
    return rows, held
end

--- What the panel shows: { percent, name, raids, done, total, wear, next, slots,
--- pending }; `reading` alone while the character is not known yet. `percent`, `done`
--- and `total` only with a list, at the level of the raids. To be run in slices.
function Beside:read()
    local core = self.core
    local profile = core.profiles:localProfile(core.character)
    local equipment = profile and profile.equipment
    local builds = type(equipment) == "table" and Beside.builds(core)
    if not builds then
        return { reading = true }
    end
    addon.breathe()
    local state = { slots = {}, name = builds.label }
    local wear, held = atHand(core, builds.selection)
    state.wear = wear
    addon.breathe()
    local road, reader
    if (addon.DungeonUpgrades.of(core):level() or 0) >= Squads.level then
        road, reader = self:road(builds.selection)
        addon.breathe()
    end
    local stops = road and road.fit and road.stops or nil
    if stops then
        local goal = road.goals.pre
        state.percent, state.pending = road.fit.percent, road.fit.pending
        state.name = PreRaid.buildName(road.build)
        state.done, state.total = goal.done, goal.total
        state.next = fromList(core, road, reader, held)
        if #state.next == 0 and goal.done == goal.total then
            state.next, state.raids = fromRaids(core, road, reader), true
        end
    else
        -- The list is being compared, or this build has none.
        state.pending = road ~= nil
        state.next = fromFinds(core)
    end
    places(state, equipment, stops)
    return state
end
