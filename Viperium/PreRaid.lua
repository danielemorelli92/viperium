local _, addon = ...
-- How far a member is from the best equipment available before the raids: each
-- worn piece against the one of the list of the member's build (PreRaidData),
-- by the same comparison as Equipaggiamento. Nothing is asked or sent: the worn
-- pieces and the talents are already in the shared profile.
local PreRaid = {}
addon.PreRaid = PreRaid

local Data = addon.PreRaidData
local indexOf = {}
for index, slot in ipairs(Data.slots) do
    indexOf[slot] = index
end
local HANDS = { "MainHandSlot", "SecondaryHandSlot" }
local pairSlots = {
    { "Finger0Slot", "Finger1Slot" },
    { "Trinket0Slot", "Trinket1Slot" },
}
local grouped = {
    Finger0Slot = true,
    Finger1Slot = true,
    Trinket0Slot = true,
    Trinket1Slot = true,
    MainHandSlot = true,
    SecondaryHandSlot = true,
}

--- The build whose list counts: the recognized one, else the usual one of the
--- class and role (`scale` of a comparison context). Nil for a PvP build.
function PreRaid.build(classID, variant, scale)
    if type(variant) == "string" and variant ~= "" then
        if Data.lists[variant] then
            return variant
        elseif addon.PvpWeights.get(variant, classID) then
            return nil
        end
    end
    local roles = Data.roles[classID]
    return roles and roles[scale]
end

--- The build a comparison context stands for.
function PreRaid.of(context)
    local identity = context and context.buildIdentity
    if not identity or context.pvp then
        return nil
    end
    return PreRaid.build(identity.classID, context.variant, context.scale)
end

-- A piece only its maker can wear gives way to the next one of the list for
-- who does not have the profession, unless that one is in the list already.
local function wearable(list, id, place, lacks)
    local maker = lacks and Data.makers[id]
    if not maker or not lacks(maker[1]) then
        return id
    end
    for _, other in ipairs(list) do
        if other == maker[place] then
            return nil
        end
    end
    return maker[place]
end

--- Asks whether a member has not a profession: a function, nil while the
--- professions are not known.
function PreRaid.lacks(core, guid)
    local profiles = core.profiles
    local profile = profiles
        and (guid == core.character and profiles:localProfile(guid) or profiles:memberProfile(guid))
    local professions = profile and profile.professions
    if type(professions) ~= "table" or type(professions.values) ~= "table" then
        return nil
    end
    return function(id)
        for _, row in ipairs(professions.values) do
            if row.id == id and not (professions.removed and professions.removed[id]) then
                return false
            end
        end
        return true
    end
end

--- The best piece of a slot for a build, nil when the place stays empty. With
--- `lacks` (PreRaid.lacks), one the character can wear.
function PreRaid.piece(build, slot, lacks)
    local list = Data.lists[build]
    local id = list and indexOf[slot] and list[indexOf[slot]]
    return id and id ~= 0 and wearable(list, id, 2, lacks) or nil
end

--- The best piece of a slot with the open raids, nil when it stays empty.
function PreRaid.raidPiece(build, slot, lacks)
    local list = Data.raid[build]
    local id = list and indexOf[slot] and list[indexOf[slot]]
    return id and id ~= 0 and wearable(list, id, 3, lacks) or nil
end

local sets = {}
--- The best pieces of a build: { [itemID] = "pre" | "raid" | "both" }, by the
--- list they are in: before the raids, with them or in both. Empty without a
--- build.
function PreRaid.pieces(build)
    if not Data.lists[build] then
        return {}
    end
    if not sets[build] then
        local set = {}
        for _, id in ipairs(Data.lists[build]) do
            if id ~= 0 then
                set[id] = "pre"
            end
        end
        for _, id in ipairs(Data.raid[build]) do
            if id ~= 0 then
                set[id] = (set[id] == "pre" or set[id] == "both") and "both" or "raid"
                -- What the boss leaves for a piece of the sets counts as the piece.
                local piece = addon.PieceCosts.raidPiece(id)
                if piece then
                    set[piece.token.id] = "raid"
                end
            end
        end
        sets[build] = set
    end
    return sets[build]
end

--- Whether the character still has to get a piece of a list (PreRaid.pieces): not
--- one already owned, nor what a boss leaves for a piece of the sets once that piece
--- is there or the quest is over.
function PreRaid.missing(core, build, id)
    local Costs, owned = addon.PieceCosts, addon.ItemSteps.owned
    local set = Costs.raidToken(id)
    if owned(core, id) or set and Costs.finished(core, set.quest) then
        return false
    end
    for _, piece in ipairs(set and Data.raid[build] or {}) do
        if Costs.raidPiece(piece) == set and owned(core, piece) then
            return false
        end
    end
    return true
end

--- The best pieces of the player: of the profile `chosen` by hand in Equipaggiamento,
--- else of the build in play.
function PreRaid.mine(core, chosen)
    local member = core.roster.members[core.character]
    if not member then
        return {}
    end
    if chosen then
        -- "model:warriorFury" or "generic:TANK".
        local id = tostring(chosen.key):match(":(%w+)$")
        return PreRaid.pieces(PreRaid.build(member.classID, id, id))
    end
    local profile = core.profiles:localProfile(core.character)
    local scoring = profile and core.profiles:scoringProfile(core.character, profile)
    local build = scoring and addon.Upgrade.resolveBuild(member, scoring)
    if not build then
        return {}
    end
    local scale = build.role
    if scale == "DAMAGER" then
        scale = addon.Upgrade.damageKinds[member.classID]
    end
    return PreRaid.pieces(PreRaid.build(member.classID, build.variant, scale))
end

-- The build in words, as the menu of Equipaggiamento names it.
function PreRaid.buildName(build)
    return addon.L.upgradeManualModelNames[build] or build
end

-- A copy of the loadout to put the pieces on. The share of hit already reached
-- is the one of the worn pieces, so it does not follow the changes.
local function bench(loadout)
    local copy, context, equipment = {}, {}, {}
    for key, value in pairs(loadout) do
        copy[key] = value
    end
    for key, value in pairs(loadout.context) do
        context[key] = value
    end
    for slot, piece in pairs(loadout.equipment) do
        equipment[slot] = piece
    end
    context.capState = nil
    copy.context, copy.equipment = context, equipment
    return copy
end

-- The comparison of a piece in one place, and whether the client is still
-- loading it.
local function try(upgrades, copy, slot, id)
    copy.onlySlot = slot
    local result, reason = upgrades:measure(tostring(id), copy, true)
    copy.onlySlot = nil
    return result, reason == "upgradeLoading"
end

local function wear(copy, slot, result)
    local equipment = {}
    for key, value in pairs(copy.equipment) do
        equipment[key] = value
    end
    for _, replaced in ipairs(result.replace or {}) do
        equipment[replaced] = false
    end
    equipment[slot] = result.item
    copy.equipment = equipment
end

local function wornID(loadout, slot)
    local piece = loadout.equipment[slot]
    return type(piece) == "table" and piece.id or nil
end

-- Two rings or trinkets: a piece of the list already worn keeps its place, the
-- others take the weakest place left.
local function fitPair(upgrades, copy, loadout, slots, targets, state)
    local open, missing = {}, {}
    for _, slot in ipairs(slots) do
        local held = false
        for _, id in ipairs(targets) do
            held = held or wornID(loadout, slot) == id
        end
        if not held then
            open[#open + 1] = slot
        end
    end
    for _, id in ipairs(targets) do
        if wornID(loadout, slots[1]) ~= id and wornID(loadout, slots[2]) ~= id then
            missing[#missing + 1] = id
        end
    end
    for _, id in ipairs(missing) do
        local best, place, unknown
        for index, slot in ipairs(open) do
            local result, loading = try(upgrades, copy, slot, id)
            state.pending = state.pending or loading
            unknown = unknown or not result
            if result and result.delta > 0 and (not best or result.delta > best.delta) then
                best, place = result, index
            end
        end
        if best then
            local slot = table.remove(open, place)
            wear(copy, slot, best)
            state.gaps[#state.gaps + 1] = {
                slot = slot,
                id = id,
                worn = wornID(loadout, slot),
                delta = best.delta,
            }
        elseif not unknown then
            state.beaten[id] = true
        end
    end
end

-- The weapons of the list count together: a two-hander takes both places, and
-- a pair is worth it only as a pair.
local function fitHands(upgrades, copy, loadout, main, off, state)
    local first, second = wornID(loadout, HANDS[1]), wornID(loadout, HANDS[2])
    if main == first and off == second or main == second and off == first then
        return
    end
    local trial = bench(copy)
    local total, changed = 0, {}
    for index, id in ipairs({ main or false, off or false }) do
        local slot = HANDS[index]
        if id and wornID(loadout, slot) ~= id then
            local result, loading = try(upgrades, trial, slot, id)
            state.pending = state.pending or loading
            if not result then
                return
            end
            total = total + result.delta
            wear(trial, slot, result)
            changed[#changed + 1] = { slot = slot, id = id }
        end
    end
    if total > 0 and changed[1] then
        copy.equipment = trial.equipment
        state.gaps[#state.gaps + 1] = {
            slot = changed[1].slot,
            id = changed[1].id,
            second = changed[2] and changed[2].id,
            worn = wornID(loadout, changed[1].slot),
            delta = total,
        }
    elseif changed[1] then
        for _, change in ipairs(changed) do
            state.beaten[change.id] = true
        end
    end
end

--- What a loadout is missing: { build, percent, gaps, pending }. `percent` is
--- the worn score over the one with the pieces of the list; `gaps` holds the
--- pieces that would improve it, the largest gain first: { slot, id, second,
--- worn, delta, percent }. A worn piece better than the list is no gap: the
--- piece of the list is then in `beaten`.
function PreRaid.fit(upgrades, loadout, lacks)
    local build = loadout and PreRaid.of(loadout.context)
    if not build or not loadout.equipment then
        return nil
    end
    local copy = bench(loadout)
    local score = addon.Upgrade.equippedScore(copy.equipment, copy.context)
    local state = { build = build, gaps = {}, beaten = {}, pending = loadout.pending or false }
    for _, slot in ipairs(Data.slots) do
        local id = PreRaid.piece(build, slot, lacks)
        if id and not grouped[slot] and loadout.equipment[slot] ~= nil and wornID(loadout, slot) ~= id then
            local result, loading = try(upgrades, copy, slot, id)
            state.pending = state.pending or loading
            if result and result.delta > 0 then
                wear(copy, slot, result)
                state.gaps[#state.gaps + 1] =
                    { slot = slot, id = id, worn = wornID(loadout, slot), delta = result.delta }
            elseif result then
                state.beaten[id] = true
            end
        end
    end
    for _, slots in ipairs(pairSlots) do
        local targets = {}
        for _, slot in ipairs(slots) do
            targets[#targets + 1] = PreRaid.piece(build, slot, lacks)
        end
        fitPair(upgrades, copy, loadout, slots, targets, state)
    end
    local main, off = PreRaid.piece(build, HANDS[1], lacks), PreRaid.piece(build, HANDS[2], lacks)
    fitHands(upgrades, copy, loadout, main, off, state)
    local missing = 0
    for _, gap in ipairs(state.gaps) do
        missing = missing + gap.delta
    end
    local best = score + missing
    if score < 0 or best <= 0 then
        return nil
    end
    for _, gap in ipairs(state.gaps) do
        gap.percent = gap.delta / best * 100
    end
    -- Rounded down: 100 only for who misses nothing.
    state.percent = math.floor(score / best * 100)
    table.sort(state.gaps, function(a, b)
        if a.delta ~= b.delta then
            return a.delta > b.delta
        end
        return indexOf[a.slot] < indexOf[b.slot]
    end)
    return state
end
