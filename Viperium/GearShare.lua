local _, addon = ...
-- What a member says of its own equipment to the board of who leads the guild
-- (GuildBoard): at the last level how far the best owned pieces are from the
-- pre-raid list (PreRaid), below it how many places are empty or out of date.
-- Bags and bank count (OwnedGear) but never leave the client: only the piece
-- that counts travels, for the places where much can be gained.
local PreRaid, Data, Profile = addon.PreRaid, addon.PreRaidData, addon.Profile
local Share = {}
addon.GearShare = Share

-- A piece this many item levels under the level of who wears it is about ten
-- levels old.
Share.old = 5
-- From this level the pieces of the pre-raid list already owned are counted.
Share.near = 55
-- Seconds between two looks, and between two messages for this alone.
Share.every, Share.pause = 10, 300
Share.helds = { worn = "w", bags = "b", bank = "k" }
local heldNames = { w = "worn", b = "bags", k = "bank" }
-- The level from which an empty place is a lack: before it few pieces exist.
local from = {
    HeadSlot = 25,
    NeckSlot = 25,
    ShoulderSlot = 20,
    Finger0Slot = 20,
    Finger1Slot = 25,
    Trinket0Slot = 50,
    Trinket1Slot = 50,
}
-- Paladins, shamans and druids carry a relic there, which comes late.
local relics = { [2] = true, [7] = true, [11] = true }

local slotIndex = {}
for index, slot in ipairs(Data.slots) do
    slotIndex[slot] = index
end

--- The empty places and the old pieces of a character below the last level.
--- `levels` holds the item level by slot: false for an empty place, nil for one
--- that is not known. `covered` says that the weapon takes both hands.
function Share.dated(level, classID, levels, covered)
    local empty, old = 0, 0
    for _, slot in ipairs(Data.slots) do
        local start = slot == "RangedSlot" and relics[classID] and 50 or from[slot] or 10
        local held = levels[slot]
        if level >= start and held then
            old = old + (held <= level - Share.old and 1 or 0)
        elseif level >= start and held == false and not (covered and slot == "SecondaryHandSlot") then
            empty = empty + 1
        end
    end
    return empty, old
end

--- The gaps of a comparison worth a trip, as the board shows them:
--- { slot, id, second, own, held, percent }.
function Share.gaps(fit, equipment)
    local rows = {}
    for _, gap in ipairs(fit.gaps) do
        if gap.percent >= addon.EquipmentChoices.much then
            local piece = equipment and equipment[gap.slot]
            rows[#rows + 1] = {
                slot = gap.slot,
                id = gap.id,
                second = gap.second,
                own = gap.worn,
                held = type(piece) == "table" and piece.held or "worn",
                percent = math.floor(gap.percent),
            }
        end
    end
    return rows
end

-- How many pieces of the pre-raid list the character owns, wherever they are.
local function taken(service, loadout)
    local pieces, seen, count = PreRaid.pieces(PreRaid.of(loadout.context)), {}, 0
    local function add(id)
        if id and not seen[id] and (pieces[id] == "pre" or pieces[id] == "both") then
            seen[id], count = true, count + 1
        end
    end
    for _, piece in pairs(loadout.equipment) do
        add(type(piece) == "table" and piece.id or nil)
    end
    for _, row in ipairs(addon.OwnedGear.list(service)) do
        add(row.id)
    end
    return count
end

--- What the player's character has to say now, nil while something is being
--- read: the second value is then "items" when only an item the client has to
--- load can change that, "wait" for the rest.
function Share.read(core)
    local service, member = core.upgrades, core.roster.members[core.character]
    local profiles = core.profiles
    if not member or not member.level or profiles.equipmentComparisonPending or profiles.buildTransition then
        return nil, "wait"
    end
    local loadout = service:loadoutOwned(member)
    if not loadout or not loadout.context or not loadout.equipment or not next(loadout.equipment) then
        return nil, "wait"
    elseif loadout.pending then
        return nil, "wait"
    end
    if member.level >= Data.level then
        if loadout.context.pvp then
            return { state = "pvp" }
        elseif not PreRaid.of(loadout.context) then
            return nil
        end
        local fit = PreRaid.fit(service, loadout, PreRaid.lacks(core, member.guid))
        if not fit or fit.pending then
            return nil, "items"
        end
        return {
            state = "full",
            percent = fit.percent,
            build = fit.build,
            gaps = Share.gaps(fit, loadout.equipment),
        }
    end
    local levels = {}
    for _, slot in ipairs(Data.slots) do
        local piece = loadout.equipment[slot]
        if type(piece) == "table" then
            levels[slot] = piece.itemLevel
        else
            levels[slot] = piece
        end
    end
    local covered = addon.Upgrade.coversOffhand(loadout.equipment)
    local empty, old = Share.dated(member.level, member.classID, levels, covered)
    return {
        state = "under",
        empty = empty,
        old = old,
        taken = member.level >= Share.near and PreRaid.of(loadout.context) and taken(service, loadout) or nil,
    }
end

--- The rows of the wire: { rank, maximum, text }, the first for the whole.
function Share.pack(gear)
    if type(gear) ~= "table" then
        return {}
    elseif gear.state == "pvp" then
        return { { 0, 0, "pvp" } }
    elseif gear.state == "under" then
        return { { gear.empty, gear.old, "under:" .. (gear.taken or "") } }
    elseif gear.state ~= "full" then
        return {}
    end
    local rows = { { gear.percent, 100, "full:" .. gear.build } }
    for _, gap in ipairs(gear.gaps) do
        local text = table.concat({
            gap.id,
            gap.second or 0,
            gap.own or 0,
            Share.helds[gap.held] or "w",
        }, ":")
        rows[#rows + 1] = { slotIndex[gap.slot], math.max(0, math.min(100, gap.percent)), text }
    end
    return rows
end

--- The first row received; nil when it says nothing this version understands.
function Share.head(rank, maximum, text)
    if type(text) ~= "string" then
        return nil
    elseif text == "pvp" then
        return { state = "pvp" }
    end
    local build = text:match("^full:(%w+)$")
    if build then
        return addon.isInteger(rank, 0, 100) and { state = "full", percent = rank, build = build, gaps = {} }
            or nil
    end
    local count = text:match("^under:(%d*)$")
    if count and addon.isInteger(rank, 0, #Data.slots) and addon.isInteger(maximum, 0, #Data.slots) then
        count = tonumber(count)
        return {
            state = "under",
            empty = rank,
            old = maximum,
            taken = addon.isInteger(count, 0, #Data.slots) and count or nil,
        }
    end
end

--- Adds a received row to the gaps, one for each place.
function Share.add(gear, rank, maximum, text)
    local slot = Data.slots[rank or 0]
    if not gear or gear.state ~= "full" or not slot or not addon.isInteger(maximum, 0, 100) then
        return
    end
    local id, second, own, held = (text or ""):match("^(%d+):(%d+):(%d+):([wbk])$")
    id = Profile.id(tonumber(id))
    if not id then
        return
    end
    for _, gap in ipairs(gear.gaps) do
        if gap.slot == slot then
            return
        end
    end
    gear.gaps[#gear.gaps + 1] = {
        slot = slot,
        id = id,
        second = Profile.id(tonumber(second)),
        own = Profile.id(tonumber(own)),
        held = heldNames[held],
        percent = maximum,
    }
end

local function signature(gear)
    local parts = {}
    for _, row in ipairs(Share.pack(gear)) do
        parts[#parts + 1] = table.concat(row, ",")
    end
    return table.concat(parts, ";")
end

--- Keeps the shared profile up to date. The comparison is made again only when
--- the pieces, the talents or the level changed.
function Share.tick(core, now)
    local state = core.gearShare
    if not state or state.owner ~= core.character then
        state = { owner = core.character, at = 0, sentAt = 0 }
        core.gearShare = state
    end
    if now < state.at or core.platform:inCombat() then
        return
    end
    state.at = now + Share.every
    local profile = core.profiles:localProfile(core.character)
    local combat = profile and profile.combat
    local member = core.roster.members[core.character]
    if type(combat) ~= "table" or not combat.observedAt or not member then
        return
    end
    local service = core.upgrades
    local key = table.concat({
        tostring(member.level),
        tostring(service.personalRevision or 0),
        tostring(core.profiles.buildSnapshot),
        addon.OwnedGear.list(service).key,
    }, "/")
    local arrivals = service.arrivalRevision or 0
    local again = state.pending == "wait" or state.pending and state.arrivals ~= arrivals
    if key ~= state.key or again then
        state.arrivals = arrivals
        local gear, pending = Share.read(core)
        state.key, state.pending = key, pending
        if gear then
            local known = combat.gear
            if signature(known) ~= signature(gear) then
                combat.gear = gear
                -- The first time, and below the last level, it leaves with the
                -- next change of the profile: nothing is sent for this alone.
                state.due = state.due or type(known) == "table" and gear.state ~= "under"
            end
        end
    end
    if state.due and now >= state.sentAt + Share.pause then
        state.due, state.sentAt = nil, now
        core.profiles:publishCombat(combat, core.platform:serverTime())
    end
end
