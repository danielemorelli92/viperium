local _, addon = ...
-- What a new piece has to beat: not only the worn equipment, but the best the
-- character can put on for a build out of what it owns (worn, bags, bank as
-- last seen). A tank who keeps a healing set in the bank is advised for each
-- role on the set of that role. Everything stays on this client: the shared
-- profile keeps the worn pieces only.
local Upgrade = addon.Upgrade
local Owned = {}
addon.OwnedGear = Owned

-- Seconds between two looks at bags and bank that changed.
Owned.interval = 2
-- The strongest pieces of a slot that are tried against the worn one.
local tries, handTries = 3, 2
local none = {}

-- Whether a piece can go on the character, without asking its tooltip.
local function equippable(platform, id)
    local read = platform.api.C_Item and platform.api.C_Item.GetItemInfoInstant
    if type(read) ~= "function" then
        return true
    end
    local ok, _, _, _, place = pcall(read, id)
    place = ok and platform:plain(place)
    return type(place) ~= "string" or Upgrade.slotOptions(place) ~= nil
end

--- The equippable pieces of bags and bank: { key, { id, link, held } }. The
--- same table is returned until a container changes.
function Owned.list(service)
    local private = service.core.private
    -- By name: the plain call would create a missing record.
    local record = private and private:record(service.core.character)
    local bags, bank = record and record.bags or nil, record and record.bank or nil
    local known = service.ownedList
    if known and known.bags == bags and known.bank == bank then
        return known
    end
    local list, keys = { bags = bags, bank = bank }, {}
    for _, source in ipairs({ { "bags", bags }, { "bank", bank } }) do
        for _, container in pairs(source[2] and source[2].containers or none) do
            for _, slot in pairs(container.slots or none) do
                if
                    type(slot) == "table"
                    and addon.Profile.id(slot.id)
                    and equippable(service.core.platform, slot.id)
                then
                    local link = addon.Order.item(slot.link) == slot.id and slot.link or nil
                    local key = source[1] .. ":" .. (link or slot.id)
                    list[#list + 1] = { id = slot.id, link = link, held = source[1], key = key }
                    keys[#keys + 1] = key
                end
            end
        end
    end
    table.sort(list, function(a, b)
        return a.key < b.key
    end)
    table.sort(keys)
    list.key = table.concat(keys, ";")
    service.ownedList = list
    return list
end

local function shallow(source)
    local copy = {}
    for key, value in pairs(source) do
        copy[key] = value
    end
    return copy
end

-- The context on other equipment. The hit and expertise the client reads are
-- those of the worn pieces: `moved` is what the change adds or takes.
local function contextFor(context, moved)
    local copy = shallow(context)
    copy.temporaryHands = nil
    if context.capState then
        copy.capState = {}
        for stat, state in pairs(context.capState) do
            local current = math.max(0, state.current + (moved[stat] or 0) * state.factor)
            copy.capState[stat] = { current = current, factor = state.factor }
        end
    end
    return copy
end

-- `steps` are the pieces put on so far, by slot: the comparison and its context.
local function bench(loadout)
    return {
        equipment = loadout.equipment,
        base = loadout.context,
        context = loadout.context,
        moved = {},
        steps = {},
    }
end

-- Puts a compared piece on. The equipment is a new table each time, because
-- its score is kept by table.
local function wear(state, result)
    local equipment, moved, steps = shallow(state.equipment), shallow(state.moved), shallow(state.steps)
    local function move(item, sign)
        for stat in pairs(item and item.stats and state.base.capState or none) do
            moved[stat] = (moved[stat] or 0) + sign * Upgrade.capAmount(item.stats, stat, state.base)
        end
    end
    for _, slot in ipairs(result.replace) do
        move(equipment[slot], -1)
        equipment[slot] = false
    end
    move(result.item, 1)
    equipment[result.slot] = result.item
    steps[result.slot] = { result = result, context = state.context }
    return {
        equipment = equipment,
        base = state.base,
        context = contextFor(state.base, moved),
        moved = moved,
        steps = steps,
    }
end

-- Only a piece known in full takes the place of a worn one: measured against
-- an uncertain one, every other piece of the slot would be uncertain too.
local function verified(item)
    local enchant = item.permanentEnchant
    return not item.partial
        and not item.partialStats
        and (item.setState or "known") == "known"
        and not (enchant and enchant.state ~= "known")
end

local function try(state, item, slot)
    local result = verified(item) and Upgrade.trial(item, slot, state.equipment, state.context)
    return result and not result.deltaPartial and result or nil
end

local function strongest(list, slot, context, limit)
    local rows = {}
    for order, item in ipairs(list or none) do
        local worth = Upgrade.itemScore(item, slot, context)
        if worth > 0 then
            rows[#rows + 1] = { item = item, worth = worth, order = order }
        end
    end
    table.sort(rows, function(a, b)
        if a.worth ~= b.worth then
            return a.worth > b.worth
        end
        return a.order < b.order
    end)
    local kept = {}
    for index = 1, math.min(limit, #rows) do
        kept[index] = rows[index].item
    end
    return kept
end

-- The piece that gains most in one of these places, if any.
local function best(state, items, slots, used)
    local found
    for _, item in ipairs(items) do
        for _, slot in ipairs(not used[item] and slots or none) do
            local result = try(state, item, slot)
            if result and result.delta > 0 and (not found or result.delta > found.delta) then
                found = result
            end
        end
    end
    if found then
        used[found.item] = true
        return wear(state, found)
    end
    return state
end

-- Weapons count together: a two-hander, or what goes in each hand.
local function hands(state, byKind)
    local context = state.base
    local mains = strongest(byKind.main, "MainHandSlot", context, handTries)
    local offs = strongest(byKind.off, "SecondaryHandSlot", context, handTries)
    local plans = {}
    for _, item in ipairs(strongest(byKind.two, "MainHandSlot", context, handTries)) do
        plans[#plans + 1] = { item }
    end
    for _, off in ipairs(offs) do
        plans[#plans + 1] = { false, off }
    end
    for _, main in ipairs(mains) do
        plans[#plans + 1] = { main }
        for _, off in ipairs(offs) do
            if off ~= main then
                plans[#plans + 1] = { main, off }
            end
        end
    end
    local found, gain = state, 0
    for _, plan in ipairs(plans) do
        local trial, total = state, 0
        for index, slot in ipairs({ "MainHandSlot", "SecondaryHandSlot" }) do
            local item = plan[index]
            local result = trial and item and try(trial, item, slot)
            if result then
                trial, total = wear(trial, result), total + result.delta
            elseif item then
                trial = nil
            end
        end
        if trial and total > gain then
            found, gain = trial, total
        end
    end
    return found
end

local pairSlots = {
    Finger0Slot = { "Finger0Slot", "Finger1Slot" },
    Trinket0Slot = { "Trinket0Slot", "Trinket1Slot" },
}

-- The usable owned pieces, read once for every build of the character.
local function pieces(service, list, loadout)
    local revision, arrivals = loadout.personalRevision, service.arrivalRevision or 0
    if list.items and list.revision == revision and (not list.pending or list.arrivals == arrivals) then
        return list.items
    end
    list.items, list.pending, list.revision, list.arrivals = {}, nil, revision, arrivals
    for _, row in ipairs(list) do
        local item, problem = service:resolve(row.link or row.id, true)
        list.pending = list.pending or problem == "upgradeLoading" or nil
        if item and not item.bagKind and Upgrade.slotOptions(item.invType) then
            local copy = shallow(item)
            copy.savedUsable = service:usable(copy)
            copy.eligible = addon.UpgradeReader.player(service.core.platform, copy, loadout.level)
            copy.held = row.held
            if copy.eligible == true then
                list.items[#list.items + 1] = copy
            end
        end
    end
    return list.items
end

-- The pieces by the place they take. An armor kind that is never suggested is
-- not what a suggestion has to beat.
local function sorted(items, context)
    local places, byKind, suggested = {}, { main = {}, off = {}, two = {} }, {}
    for _, item in ipairs(items) do
        if Upgrade.recommendsArmor(item, context) then
            suggested[#suggested + 1] = item
        end
    end
    for _, item in ipairs(suggested) do
        local options = Upgrade.slotOptions(item.invType)
        local first, last = options[1], options[#options]
        local targets
        if item.invType == "INVTYPE_2HWEAPON" then
            targets = { byKind.two }
        elseif last == "SecondaryHandSlot" or first == "MainHandSlot" then
            targets = {
                first == "MainHandSlot" and byKind.main or nil,
            }
            if last == "SecondaryHandSlot" and (not item.weapon or context.dualWield) then
                targets[#targets + 1] = byKind.off
            end
        else
            places[first] = places[first] or {}
            targets = { places[first] }
        end
        for _, target in ipairs(targets) do
            target[#target + 1] = item
        end
    end
    return places, byKind
end

local function solve(service, loadout, list, entry)
    local places, byKind = sorted(pieces(service, list, loadout), loadout.context)
    entry.pending = list.pending
    local state, used = bench(loadout), {}
    for _, slot in ipairs(addon.Profile.slots) do
        if places[slot] then
            local slots = pairSlots[slot] or { slot }
            local items = strongest(places[slot], slot, state.base, tries + #slots - 1)
            for _ = 1, #slots do
                state = best(state, items, slots, used)
            end
        end
    end
    state = hands(state, byKind)
    local swaps, names = {}, {}
    for _, slot in ipairs(addon.Profile.slots) do
        local item = state.equipment[slot]
        if item ~= loadout.equipment[slot] then
            swaps[slot] = item
            names[#names + 1] = slot .. "=" .. (item and item.identity or "-")
        end
    end
    entry.swaps, entry.moved, entry.key = swaps, state.moved, table.concat(names, ";")
    entry.steps = state.steps
end

local function current(service, entry, loadout)
    return entry.personalRevision == loadout.personalRevision
        and entry.owner == loadout.personalOwner
        and entry.level == loadout.level
        and entry.ratingRevision == loadout.ratingRevision
        and entry.build == service.core.profiles.buildSnapshot
        and (entry.id ~= "second" or entry.other == service.core.profiles.otherBuild)
end

-- The solution for a loadout, made again when bags, bank or an item it was
-- waiting for changed.
local function solution(service, id, loadout)
    local list = Owned.list(service)
    local sets = service.ownedSets or {}
    service.ownedSets = sets
    local entry = sets[id]
    local arrivals = service.arrivalRevision or 0
    if
        entry
        and current(service, entry, loadout)
        and entry.list == list.key
        and (not (entry.pending or entry.worn) or entry.arrivals == arrivals)
    then
        return entry
    end
    local before = entry and current(service, entry, loadout) and entry.announced
    entry = {
        id = id,
        loadout = loadout,
        list = list.key,
        arrivals = arrivals,
        -- A worn piece is still loading: its place is not known yet.
        worn = loadout.pending or nil,
        personalRevision = loadout.personalRevision,
        owner = loadout.personalOwner,
        level = loadout.level,
        ratingRevision = loadout.ratingRevision,
        build = service.core.profiles.buildSnapshot,
        other = service.core.profiles.otherBuild,
    }
    solve(service, loadout, list, entry)
    entry.announced = before or entry.key
    sets[id] = entry
    return entry
end

--- The name of the owned set of a build: the one in play, the second one, the
--- one of a role, or one chosen by hand.
function Owned.id(mode, selection, build)
    return selection and "profile:" .. selection.key
        or build and "second"
        or mode and "role:" .. mode
        or "active"
end

--- The loadout with the best owned pieces on, or the same one when nothing
--- owned is better, or when it is not the player's own. `id` tells apart the
--- builds of the character.
function Owned.best(service, loadout, id)
    if not loadout or not loadout.own or not loadout.equipment or not loadout.context then
        return loadout
    end
    local entry = solution(service, id, loadout)
    if not next(entry.swaps) then
        return loadout
    end
    local copy = shallow(loadout)
    copy.equipment, copy.worn = shallow(loadout.equipment), loadout.equipment
    for slot, item in pairs(entry.swaps) do
        if item then
            item = shallow(item)
            -- Owned is owned: the age of the look at the bank is no doubt on it.
            item.observedAt = loadout.referenceAt or item.observedAt
        end
        copy.equipment[slot] = item
    end
    copy.context = contextFor(loadout.context, entry.moved)
    copy.heldKey = entry.key
    return copy
end

-- Whether a set is of the character as it is now.
local function present(service, entry)
    return entry.owner == service.core.character and entry.personalRevision == (service.personalRevision or 0)
end

-- The comparison of a piece put on, as the pages read it. It was made with the
-- pieces before it already on; the percentage is of what is worn now, like that
-- of every other piece of the bags, so that the same one never has two.
local function described(step, loadout)
    local result = step.result
    result = result.comparisonMetric and result or Upgrade.describe(result, step.context, true)
    local total = Upgrade.equippedScore(loadout.equipment, loadout.context)
    result.equippedScore = total > 0 and total or nil
    result.gainPercent = total > 0 and result.delta / total * 100 or nil
    return result
end

-- Two weapons that are better only together: what the pair changes is said of
-- each of them.
local function pairUp(main, off, equipment)
    local a, b = main.result, off.result
    if not Upgrade.coversOffhand(equipment) and a.delta > 0 and b.delta > 0 then
        return
    end
    local total, changes = a.equippedScore, {}
    for _, result in ipairs({ a, b }) do
        for stat, change in pairs(result.changes) do
            local sum = changes[stat] or { delta = 0, points = 0 }
            changes[stat] = { delta = sum.delta + change.delta, points = sum.points + change.points }
        end
    end
    for index, row in ipairs({ main, off }) do
        local result = setmetatable(shallow(row.result), getmetatable(row.result))
        result.baseline, result.value = a.baseline + b.baseline, a.value + b.value
        result.delta = a.delta + b.delta
        result.deltaRaw, result.changes = result.delta, changes
        result.gainPercent = total and total > 0 and result.delta / total * 100 or nil
        row.result, row.with = result, (index == 1 and off or main).item
    end
end

--- The pieces in the bags to put on now for the build in play, or for the one
--- chosen by hand: { slot, item, result, with } in the order of the slots, with
--- the comparison of each and, for two weapons better only together, the other
--- one. Two weapons count only when both are at hand. The second value is the set
--- they come from, another one as soon as something of it changes. Nothing
--- while the worn pieces are being read. `bank` adds what waits in the bank, `held`
--- "bank", and then a weapon of the bags that is better only with one of the bank is
--- left out as before.
function Owned.toWear(core, selection, bank)
    local service, member, rows = core.upgrades, core.roster.members[core.character], {}
    if not service or not member or core.profiles.equipmentComparisonPending then
        return rows
    end
    local id = Owned.id(nil, selection)
    local entry = service.ownedSets and service.ownedSets[id]
    -- A set that waits for an item is worked out again when something arrives.
    local late = entry and (entry.pending or entry.worn) and entry.arrivals ~= (service.arrivalRevision or 0)
    if not entry or late or not present(service, entry) or entry.level ~= member.level then
        service:loadoutOwned(member, nil, nil, nil, selection)
        entry = service.ownedSets and service.ownedSets[id]
    end
    if not entry or entry.worn or not present(service, entry) then
        return rows
    end
    local bySlot, steps = {}, entry.steps or none
    local main, off = entry.swaps.MainHandSlot, entry.swaps.SecondaryHandSlot
    local apart = main and main.held == "bank" or off and off.held == "bank"
    for _, slot in ipairs(addon.Profile.slots) do
        local item = entry.swaps[slot]
        local weapon = slot == "MainHandSlot" or slot == "SecondaryHandSlot"
        local wanted = item
            and (item.held == "bags" and not (weapon and apart) or bank and item.held == "bank")
        if wanted then
            local result = steps[slot] and described(steps[slot], entry.loadout)
            local row = { slot = slot, item = item, result = result }
            rows[#rows + 1], bySlot[slot] = row, row
        end
    end
    main, off = bySlot.MainHandSlot, bySlot.SecondaryHandSlot
    if main and off and main.result and off.result then
        pairUp(main, off, entry.loadout.equipment)
    end
    return rows, entry
end

--- Looks at bags and bank that changed, one build at a time so that no frame
--- pays for all. True when the best owned set of a build is another one, so
--- that what was compared with it is out of date.
function Owned.refresh(service, now)
    if not service.ownedSets or now < (service.nextOwnedAt or 0) or service.core.platform:inCombat() then
        return false
    end
    for id, entry in pairs(service.ownedSets) do
        if not present(service, entry) then
            service.ownedSets[id] = nil
        else
            local fresh = solution(service, id, entry.loadout)
            service.ownedChanged = service.ownedChanged or fresh.key ~= fresh.announced
            fresh.announced = fresh.key
            if fresh ~= entry then
                return false
            end
        end
    end
    local changed = service.ownedChanged or false
    service.nextOwnedAt, service.ownedChanged = now + Owned.interval, nil
    return changed
end
