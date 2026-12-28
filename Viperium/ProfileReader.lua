local _, addon = ...
local Profile = addon.Profile
local ProfileReader = {}
addon.ProfileReader = ProfileReader

local textField, traitID = Profile.validText, Profile.id

local function readable(platform, value)
    return not platform.api.issecretvalue or not platform.api.issecretvalue(value)
end

-- Read on demand, outside the stored or shared profile. The action-bar index
-- is not a form identity; only a stable, explicitly active row supplies an ID.
-- 0 is an observed absence, nil is an unavailable or inconsistent reading.
function ProfileReader.activeFormSpellID(platform)
    local api = platform.api
    local index = platform:read(api.GetShapeshiftForm)
    if not addon.isInteger(index, 0, 64) then
        return nil
    end
    if index == 0 then
        return platform:read(api.GetShapeshiftForm) == 0 and 0 or nil
    end
    local count = platform:read(api.GetNumShapeshiftForms)
    if not addon.isInteger(count, index, 64) or type(api.GetShapeshiftFormInfo) ~= "function" then
        return nil
    end
    local ok, _, active, _, spellID = pcall(api.GetShapeshiftFormInfo, index)
    if not ok or platform:plain(active) ~= true then
        return nil
    end
    spellID = platform:plain(spellID)
    if Profile.id(spellID) and platform:read(api.GetShapeshiftForm) == index then
        return spellID
    end
end

local function equipmentIndices(platform, paperDoll)
    if platform.equipmentIndices then
        return platform.equipmentIndices, true
    end
    local indices, complete = {}, true
    for _, slot in ipairs(Profile.slots) do
        local index = platform:read(paperDoll.GetInventorySlotInfo, slot)
        if addon.isInteger(index, 1, 64) then
            indices[index] = slot
        else
            complete = false
        end
    end
    if complete then
        platform.equipmentIndices = indices
    end
    return indices, complete
end

function ProfileReader.equipment(platform, observedAt, slots)
    local api = platform.api
    local paperDoll = api.C_PaperDollInfo
    if not paperDoll or type(api.GetInventoryItemID) ~= "function" then
        return nil
    end
    local items = {}
    local indices, complete = equipmentIndices(platform, paperDoll)
    for index, slot in pairs(indices) do
        if not slots or slots[index] then
            local ok, id = pcall(api.GetInventoryItemID, "player", index)
            if ok and readable(platform, id) then
                if id == nil then
                    items[slot] = { id = false, observedAt = observedAt }
                elseif addon.isInteger(id, 1, 4294967295) then
                    local link = platform:read(api.GetInventoryItemLink, "player", index)
                    link = textField(link, 1024) and link or nil
                    items[slot] = {
                        id = id,
                        link = link,
                        observedAt = observedAt,
                    }
                    complete = complete and link ~= nil
                else
                    complete = false
                end
            else
                complete = false
            end
        end
    end
    return next(items) and items or nil, complete
end

local function readProfession(platform, index, slot, observedAt)
    if not addon.isInteger(index, 1, 65535) then
        return nil
    end
    local result = { pcall(platform.api.GetProfessionInfo, index) }
    if not result[1] then
        return nil
    end
    -- GetProfessionInfo returns name, texture, rank, maxRank, spells, offset, skillLine.
    local name, rank, maximum, id =
        platform:plain(result[2]),
        platform:plain(result[4]),
        platform:plain(result[5]),
        platform:plain(result[8])
    if
        textField(name, 128)
        and addon.isInteger(rank, 0, 65535)
        and addon.isInteger(maximum, 1, 65535)
        and rank <= maximum
        and addon.isInteger(id, 1, 4294967295)
    then
        return { slot = slot, id = id, name = name, rank = rank, maximum = maximum, observedAt = observedAt }
    end
end

function ProfileReader.professions(platform, observedAt, previous, allowEmpty)
    local api = platform.api
    if type(api.GetProfessions) ~= "function" or type(api.GetProfessionInfo) ~= "function" then
        return nil
    end
    local result = { pcall(api.GetProfessions) }
    if not result[1] then
        return nil
    end
    local slots, seen, empty = {}, {}, true
    for slot = 1, 7 do
        local index = result[slot + 1]
        empty = empty and readable(platform, index) and index == nil
        local row = readProfession(platform, platform:plain(index), slot, observedAt)
        if row and not seen[row.id] then
            slots[slot], seen[row.id] = row, true
        end
    end
    local fresh, removed = next(slots) ~= nil, {}
    local oldRows = type(previous) == "table" and previous.values
    if type(oldRows) == "table" then
        for _, row in ipairs(oldRows) do
            if
                type(row) == "table"
                and addon.isInteger(row.slot, 1, 7)
                and addon.isInteger(row.id, 1, 4294967295)
                and not slots[row.slot]
                and not seen[row.id]
            then
                local index = result[row.slot + 1]
                local native = api.C_SkillInfo and platform:read(api.C_SkillInfo.GetSkillLineInfoByID, row.id)
                if
                    readable(platform, index)
                    and index == nil
                    and type(native) == "table"
                    and platform:plain(native.skillID) == row.id
                    and platform:plain(native.isHeader) == false
                    and platform:plain(native.rank) == 0
                    and platform:plain(native.maxRank) == 0
                then
                    removed[row.id] = true
                else
                    slots[row.slot], seen[row.id] = row, true
                end
            end
        end
    end
    if not next(removed) and not fresh and not (allowEmpty and empty) then
        return nil
    end
    -- Keep confirmed removals available for peers that missed an earlier scan.
    for id in pairs(type(previous) == "table" and previous.removed or {}) do
        if not seen[id] then
            removed[id] = true
        end
    end
    local rows = {}
    for slot = 1, 7 do
        if slots[slot] then
            rows[#rows + 1] = slots[slot]
        end
    end
    return { values = rows, observedAt = observedAt, removed = next(removed) and removed or nil }
end

-- `branches` (group ID -> ranks) collects the ranks spent in each talent
-- tree. `inactive`: the configuration is not the one in play, whose purchased
-- ranks the client may not report as active.
local function readTalent(platform, configID, nodeID, branches, inactive)
    local traits = platform.api.C_Traits
    local node = platform:read(traits.GetNodeInfo, configID, nodeID)
    if type(node) ~= "table" or platform:plain(node.ID) ~= nodeID then
        return nil
    end
    local rank = platform:plain(node.activeRank)
    if inactive then
        local purchased = platform:plain(node.ranksPurchased)
        rank = addon.isInteger(purchased, 0, 255) and purchased or rank
    end
    if not addon.isInteger(rank, 0, 255) then
        return nil
    end
    if rank == 0 or platform:plain(node.subTreeActive) == false then
        return false
    end
    local activeEntry = platform:plain(node.activeEntry)
    local entryID = type(activeEntry) == "table" and traitID(platform:plain(activeEntry.entryID))
    local committed = platform:plain(node.entryIDsWithCommittedRanks)
    if inactive and not entryID and type(committed) == "table" then
        entryID = traitID(platform:plain(committed[1]))
    end
    if
        not entryID
        or (
            type(committed) == "table"
            and (#committed > 1 or (#committed == 1 and platform:plain(committed[1]) ~= entryID))
        )
    then
        return nil
    end
    local entry = platform:read(traits.GetEntryInfo, configID, entryID)
    if type(entry) ~= "table" then
        return nil
    end
    local definitionID, subTreeID =
        traitID(platform:plain(entry.definitionID)), traitID(platform:plain(entry.subTreeID))
    local name, spellID
    if definitionID then
        local definition = platform:read(traits.GetDefinitionInfo, definitionID)
        if type(definition) ~= "table" then
            return nil
        end
        name = platform:plain(definition.overrideName)
        spellID = traitID(platform:plain(definition.spellID))
    elseif subTreeID then
        local subtree = platform:read(traits.GetSubTreeInfo, configID, subTreeID)
        if type(subtree) ~= "table" then
            return nil
        end
        name = platform:plain(subtree.name)
    else
        return nil
    end
    local groups = branches and platform:plain(node.groupIDs)
    for _, group in ipairs(type(groups) == "table" and groups or {}) do
        group = platform:plain(group)
        if traitID(group) then
            branches[group] = (branches[group] or 0) + rank
        end
    end
    return {
        nodeID = nodeID,
        entryID = entryID,
        rank = rank,
        name = textField(name, 128) and name or nil,
        spellID = spellID,
    }
end

local function talentIdentity(platform)
    local specs, traits = platform.api.C_SpecializationInfo, platform.api.C_Traits
    if not specs or not traits then
        return nil, "unavailable"
    end
    local group = platform:read(specs.GetActiveSpecGroup)
    if not addon.isInteger(group, 1, 2) then
        return nil, "unknown-group"
    end
    local configID = traitID(platform:read(specs.GetCombatConfigIDForSpecGroup, group))
    if not configID then
        return nil, "unknown-config"
    end
    local staged = platform:read(traits.ConfigHasStagedChanges, configID)
    if staged ~= false then
        return nil, staged == true and "staged" or "unknown-staged"
    end
    local ok, index = pcall(specs.GetSpecialization)
    if not ok or not readable(platform, index) then
        return nil, "unknown-specialization"
    end
    local specialization
    if index ~= nil then
        if not addon.isInteger(index, 1, 32) then
            return nil, "unknown-specialization"
        end
        specialization = traitID(platform:read(specs.GetSpecializationInfo, index))
        if not specialization then
            return nil, "unknown-specialization"
        end
    end
    return { group = group, configID = configID, index = index, specialization = specialization }
end

local function sameIdentity(a, b)
    return b
        and a.group == b.group
        and a.configID == b.configID
        and a.index == b.index
        and a.specialization == b.specialization
end

local function captureTalents(platform, configID, branches, inactive)
    local traits = platform.api.C_Traits
    local config = platform:read(traits.GetConfigInfo, configID)
    local treeIDs = type(config) == "table" and platform:plain(config.treeIDs)
    if type(treeIDs) ~= "table" or #treeIDs < 1 or #treeIDs > 8 then
        return nil
    end
    local rows, seen, count = {}, {}, 0
    for index = 1, #treeIDs do
        local treeID = traitID(platform:plain(treeIDs[index]))
        local nodes = treeID and platform:read(traits.GetTreeNodes, treeID)
        if type(nodes) ~= "table" or #nodes == 0 or count + #nodes > 512 then
            return nil
        end
        count = count + #nodes
        for i = 1, #nodes do
            local nodeID = traitID(platform:plain(nodes[i]))
            if not nodeID then
                return nil
            end
            if not seen[nodeID] then
                local talent = readTalent(platform, configID, nodeID, branches, inactive)
                if talent == nil then
                    return nil
                end
                if talent then
                    rows[#rows + 1] = talent
                end
                seen[nodeID] = true
            end
        end
    end
    table.sort(rows, function(a, b)
        return a.nodeID < b.nodeID
    end)
    return rows
end

-- Same nodes, entries and ranks in two captures of one configuration.
local function sameTalents(rows, confirmed)
    if not confirmed or #rows ~= #confirmed then
        return false
    end
    for i, row in ipairs(rows) do
        local other = confirmed[i]
        if
            row.nodeID ~= other.nodeID
            or row.entryID ~= other.entryID
            or row.rank ~= other.rank
            or row.spellID ~= other.spellID
        then
            return false
        end
    end
    return true
end

function ProfileReader.talents(platform, observedAt)
    local identity, reason = talentIdentity(platform)
    if not identity then
        return nil, reason
    end
    local rows = captureTalents(platform, identity.configID)
    if not rows then
        return nil, "incomplete"
    end
    if not sameIdentity(identity, talentIdentity(platform)) then
        return nil, "changed"
    end
    -- The API has no verified generation counter. A second bounded read detects
    -- committed rank/entry changes even when the configuration ID stays the same.
    local confirmed = captureTalents(platform, identity.configID)
    if not confirmed or #rows ~= #confirmed then
        return nil, "incomplete"
    end
    if not sameIdentity(identity, talentIdentity(platform)) or not sameTalents(rows, confirmed) then
        return nil, "changed"
    end
    local status = identity.specialization and "committed" or "unknown-specialization"
    return {
        group = identity.group,
        configID = identity.configID,
        specialization = identity.specialization,
        values = rows,
        observedAt = observedAt,
    },
        status
end

-- Local debug export only. Never feed these observations into Profile or scoring.
-- At most 46 native reads: 2 x 6 identity, 2 configs, 8 trees, 24 nodes.
function ProfileReader.dualSpecDiagnostic(platform)
    local api = platform.api
    local specs, traits = api.C_SpecializationInfo or {}, api.C_Traits or {}
    local groupCount = specs.GetNumSpecGroups or api.GetNumSpecGroups
    local function read(fn, ...)
        if type(fn) == "function" then
            return platform:read(fn, ...)
        end
    end
    local function staged(value)
        return value == true and "staged" or value == false and "clear" or "unknown"
    end
    local function identity()
        local count = read(groupCount)
        local group = read(specs.GetActiveSpecGroup)
        local state = {
            count = addon.isInteger(count, 0, 32) and count or nil,
            group = addon.isInteger(group, 1, 2) and group or nil,
        }
        if (state.count ~= 1 and state.count ~= 2) or not state.group or state.group > state.count then
            return state
        end
        state.active = traitID(read(specs.GetCombatConfigIDForSpecGroup, state.group))
        if state.count == 2 then
            state.inactive = traitID(read(specs.GetCombatConfigIDForSpecGroup, 3 - state.group))
        end
        if state.active then
            state.activeStaged = read(traits.ConfigHasStagedChanges, state.active)
        end
        if state.inactive and state.inactive ~= state.active then
            state.inactiveStaged = read(traits.ConfigHasStagedChanges, state.inactive)
        end
        return state
    end
    local before = identity()
    local activeRead, inactiveRead = "not_read", "not_read"
    local activeEmpty, inactiveEmpty, comparison = "unknown", "unknown", "indeterminate"
    local distinct = "unknown"
    if before.count == 1 then
        distinct, inactiveRead, inactiveEmpty = "na", "na", "na"
    elseif before.active and before.inactive then
        distinct = before.active ~= before.inactive and "yes" or "no"
    end

    -- Native arrays are sampled by index, never sorted or exhaustively walked.
    -- For completeness, also reject holes/extra keys in small arrays (bounded next).
    local function dense(array, limit)
        if type(array) ~= "table" or #array < 1 or #array > limit then
            return false
        end
        local key, count = nil, 0
        repeat
            key = next(array, key)
            if key ~= nil then
                count = count + 1
                if count > limit or not addon.isInteger(key, 1, #array) then
                    return false
                end
            end
        until key == nil
        return count == #array
    end
    local function trees(configID)
        local config = read(traits.GetConfigInfo, configID)
        local ids = type(config) == "table" and platform:plain(config.treeIDs)
        if not dense(ids, 4) then
            return nil
        end
        local result, seen = {}, {}
        for i = 1, #ids do
            local id = traitID(platform:plain(ids[i]))
            if not id or seen[id] then
                return nil
            end
            result[i], seen[id] = id, true
        end
        return result, seen
    end
    local function sample(configID, ownTrees, otherTrees)
        local ranks, budget, complete, positive, valid = {}, 12, true, false, 0
        local order = {}
        -- Shared trees first, so even a truncated sample can compare nodes.
        for _, shared in ipairs({ true, false }) do
            for _, treeID in ipairs(ownTrees) do
                if (otherTrees[treeID] == true) == shared then
                    order[#order + 1] = treeID
                end
            end
        end
        for _, treeID in ipairs(order) do
            if budget == 0 then
                complete = false
                break
            end
            local nodes = read(traits.GetTreeNodes, treeID)
            if type(nodes) ~= "table" or #nodes == 0 then
                complete = false
            else
                complete = dense(nodes, budget) and complete
                local count = math.min(#nodes, budget)
                for i = 1, count do
                    budget = budget - 1
                    local id = traitID(platform:plain(nodes[i]))
                    if not id then
                        complete = false
                    elseif ranks[id] == nil then
                        local node = read(traits.GetNodeInfo, configID, id)
                        local rank = type(node) == "table" and platform:plain(node.ranksPurchased)
                        if
                            type(node) == "table"
                            and platform:plain(node.ID) == id
                            and addon.isInteger(rank, 0, 255)
                        then
                            ranks[id], valid = rank, valid + 1
                            positive = positive or rank > 0
                        else
                            complete = false
                        end
                    end
                end
            end
        end
        local readState = valid == 0 and "not_read" or complete and "readable" or "partial"
        local empty = positive and "no" or complete and valid > 0 and "yes" or "unknown"
        return ranks, readState, empty
    end
    if
        distinct == "yes"
        and before.activeStaged == false
        and before.inactiveStaged == false
        and type(traits.GetConfigInfo) == "function"
        and type(traits.GetTreeNodes) == "function"
        and type(traits.GetNodeInfo) == "function"
    then
        local aTrees, aSet = trees(before.active)
        local bTrees, bSet = trees(before.inactive)
        if aTrees and bTrees then
            local a, b
            a, activeRead, activeEmpty = sample(before.active, aTrees, bSet)
            b, inactiveRead, inactiveEmpty = sample(before.inactive, bTrees, aSet)
            for id, rank in pairs(a) do
                if b[id] ~= nil then
                    if rank ~= b[id] then
                        comparison = "different"
                        break
                    end
                    comparison = "equal_sample"
                end
            end
        end
    end
    local after = identity()
    local unchanged = "unknown"
    if before.group and after.group then
        unchanged = before.group == after.group and "yes" or "no"
    end
    local stableIdentity = unchanged == "yes"
        and before.count == after.count
        and before.active == after.active
        and before.inactive == after.inactive
    local stable = stableIdentity
        and before.activeStaged == after.activeStaged
        and before.inactiveStaged == after.inactiveStaged
    if not stable then
        activeRead, inactiveRead = "not_read", "not_read"
        activeEmpty, inactiveEmpty, comparison = "unknown", "unknown", "indeterminate"
        if not stableIdentity then
            distinct = "unknown"
        end
    end
    local count = before.count == after.count and before.count or nil
    local function stagedResult(first, last)
        if first == true or last == true then
            return "staged"
        end
        return stable and staged(first) or "unknown"
    end
    return (
        "DUAL_SPEC | groups=%s distinct=%s active_read=%s inactive_read=%s "
        .. "active_empty=%s inactive_empty=%s ranks=%s active_unchanged=%s active_staged=%s inactive_staged=%s"
    ):format(
        tostring(count or "unknown"),
        distinct,
        activeRead,
        inactiveRead,
        activeEmpty,
        inactiveEmpty,
        comparison,
        unchanged,
        stagedResult(before.activeStaged, after.activeStaged),
        stagedResult(before.inactiveStaged, after.inactiveStaged)
    )
end

function ProfileReader.talentName(platform, talent)
    if textField(talent.name, 128) then
        return talent.name
    end
    local spells, spellID = platform.api.C_Spell, traitID(talent.spellID)
    local name = spells and spellID and platform:read(spells.GetSpellName, spellID)
    return textField(name, 128) and name or nil
end

function ProfileReader.combat(platform, observedAt, previous)
    local api = platform.api
    local spec = api.C_SpecializationInfo
    local index = spec and platform:read(spec.GetSpecialization)
    local role, name, primary, specialization
    if addon.isInteger(index, 1, 32) then
        local ok, specID, specName, _, _, specRole, specPrimary = pcall(spec.GetSpecializationInfo, index)
        if ok then
            specName, specRole = platform:plain(specName), platform:plain(specRole)
            name = textField(specName, 128) and specName or nil
            role = Profile.combatRoles[specRole] and specRole or nil
            specPrimary = platform:plain(specPrimary)
            primary = (specPrimary == 1 or specPrimary == 2 or specPrimary == 4) and specPrimary or nil
            specialization = traitID(platform:plain(specID))
        end
    end
    local skills, native = {}, api.C_SkillInfo
    if native then
        for _, id in ipairs(Profile.weaponSkillIDs) do
            local row = platform:read(native.GetSkillLineInfoByID, id)
            if
                type(row) == "table"
                and platform:plain(row.skillID) == id
                and platform:plain(row.isHeader) == false
            then
                local label, rank, maximum =
                    platform:plain(row.name), platform:plain(row.rank), platform:plain(row.maxRank)
                if
                    textField(label, 96)
                    and addon.isInteger(rank, 0, 65535)
                    and addon.isInteger(maximum, rank, 65535)
                then
                    skills[id] = { name = label, rank = rank, maximum = maximum, observedAt = observedAt }
                end
            end
        end
    end
    local armor, professionSpecs, book = {}, {}, api.C_SpellBook
    local player = api.Enum and api.Enum.SpellBookSpellBank and api.Enum.SpellBookSpellBank.Player
    if book and player then
        for _, id in pairs(Profile.armorProficiencies) do
            if platform:read(book.IsSpellKnown, id, player) == true then
                armor[id] = true
            end
        end
        for id in pairs(Profile.professionSpecializations) do
            if platform:read(book.IsSpellKnown, id, player) == true then
                professionSpecs[id] = true
            end
        end
    end
    if
        not role
        and not name
        and not specialization
        and not next(skills)
        and not next(armor)
        and not next(professionSpecs)
    then
        return nil
    end
    previous = type(previous) == "table" and previous or {}
    local sameBuild = specialization and previous.specialization == specialization
    for id, row in pairs(type(previous.skills) == "table" and previous.skills or {}) do
        skills[id] = skills[id] or row
    end
    return {
        name = name or (sameBuild and previous.name) or nil,
        role = role,
        preferred = previous.preferred,
        preferredRoles = previous.preferredRoles,
        readiness = previous.readiness,
        runs = previous.runs,
        primary = primary,
        specialization = specialization,
        professionSpecs = next(professionSpecs) and professionSpecs or nil,
        armor = next(armor) and armor or nil,
        skills = next(skills) and skills or nil,
        observedAt = observedAt,
    }
end

-- Bracket combat data with the same identity used by the committed talent reader.
function ProfileReader.build(platform, observedAt, previous)
    local before = talentIdentity(platform)
    local combat = ProfileReader.combat(platform, observedAt, previous)
    local talents, status = ProfileReader.talents(platform, observedAt)
    if not talents then
        return nil, combat, status
    end
    if
        not before
        or before.group ~= talents.group
        or before.configID ~= talents.configID
        or before.specialization ~= talents.specialization
        or not sameIdentity(before, talentIdentity(platform))
        or (combat and combat.specialization ~= talents.specialization)
    then
        return nil, nil, "changed"
    end
    if status ~= "committed" or not combat or not combat.role then
        return talents, combat, status == "committed" and "incomplete-combat" or status
    end
    return talents, combat, "committed"
end

-- The talent tree with most ranks: its place among the trees of the class
-- (the order of the talent window). Nil on a tie or without tree data.
local function mainBranch(platform, configID, branches)
    local traits = platform.api.C_Traits
    if type(traits.GetGroupDisplayInfoByTreeID) ~= "function" then
        return nil
    end
    local config = platform:read(traits.GetConfigInfo, configID)
    local treeIDs = type(config) == "table" and platform:plain(config.treeIDs)
    local trees = {}
    for _, tree in ipairs(type(treeIDs) == "table" and treeIDs or {}) do
        local infos = platform:read(traits.GetGroupDisplayInfoByTreeID, platform:plain(tree))
        for _, info in ipairs(type(infos) == "table" and infos or {}) do
            local group, order = platform:plain(info.groupID), platform:plain(info.orderIndex)
            if traitID(group) and type(order) == "number" then
                trees[#trees + 1] = { order = order, ranks = branches[group] or 0 }
            end
        end
    end
    table.sort(trees, function(a, b)
        return a.order < b.order
    end)
    local best, tie
    for index, tree in ipairs(trees) do
        if not best or tree.ranks > trees[best].ranks then
            best, tie = index, false
        elseif tree.ranks == trees[best].ranks then
            tie = true
        end
    end
    return best and not tie and trees[best].ranks > 0 and best or nil
end

-- The specialization of the build not in play. The client takes the talent
-- group as an argument, but no Forever client has confirmed that it answers
-- for that group: where the talent trees can be read, they decide.
local function otherSpecialization(platform, identity, group, configID, branches)
    local index = platform:read(platform.api.C_SpecializationInfo.GetSpecialization, false, false, group)
    index = addon.isInteger(index, 1, 32) and index or nil
    local own = {}
    local place = captureTalents(platform, identity.configID, own)
        and mainBranch(platform, identity.configID, own)
    local other = mainBranch(platform, configID, branches)
    if place and other then
        if other == place then
            return identity.index
        elseif place == identity.index then
            return other
        end
    end
    -- The same specialization as the active build is also what a client that
    -- ignores the group would answer.
    return index ~= identity.index and index or nil
end

--- The build of the second talent group (dual specialization): its committed
--- talents and the role of its specialization, shaped as a scoring profile.
--- `combat` is the reading of the active build, whose trained skills belong
--- to the character. Returns nil and a reason when there is none or a part
--- of it cannot be read. Local comparisons only: never shared.
function ProfileReader.otherBuild(platform, observedAt, combat)
    local api = platform.api
    local identity, reason = talentIdentity(platform)
    if not identity then
        return nil, reason
    end
    local specs, traits = api.C_SpecializationInfo, api.C_Traits
    if platform:read(specs.GetNumSpecGroups or api.GetNumSpecGroups) ~= 2 then
        return nil, "single"
    end
    local group = 3 - identity.group
    local configID = traitID(platform:read(specs.GetCombatConfigIDForSpecGroup, group))
    if not configID or configID == identity.configID then
        return nil, "unknown-config"
    end
    if platform:read(traits.ConfigHasStagedChanges, configID) ~= false then
        return nil, "staged"
    end
    local branches = {}
    local rows = captureTalents(platform, configID, branches, true)
    if not rows or not sameTalents(rows, captureTalents(platform, configID, nil, true)) then
        return nil, "incomplete"
    elseif #rows == 0 then
        return nil, "empty"
    end
    local index = otherSpecialization(platform, identity, group, configID, branches)
    if not index then
        return nil, "unknown-specialization"
    end
    local ok, specID, name, _, _, role, primary = pcall(specs.GetSpecializationInfo, index)
    specID, name = ok and traitID(platform:plain(specID)), platform:plain(name)
    role, primary = platform:plain(role), platform:plain(primary)
    if not specID or not Profile.combatRoles[role] then
        return nil, "unknown-role"
    end
    if not sameIdentity(identity, talentIdentity(platform)) then
        return nil, "changed"
    end
    return {
        buildStatus = "committed",
        talents = {
            group = group,
            configID = configID,
            specialization = specID,
            values = rows,
            observedAt = observedAt,
        },
        combat = {
            name = textField(name, 128) and name or nil,
            role = role,
            primary = (primary == 1 or primary == 2 or primary == 4) and primary or nil,
            specialization = specID,
            skills = combat and combat.skills,
            armor = combat and combat.armor,
            observedAt = observedAt,
        },
    }
end
