local _, addon = ...
local Profile = addon.Profile
local ProfileReader = {}
addon.ProfileReader = ProfileReader

local textField, traitID = Profile.validText, Profile.id

local function readable(platform, value)
    return not platform.api.issecretvalue or not platform.api.issecretvalue(value)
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

local function readTalent(platform, configID, nodeID)
    local traits = platform.api.C_Traits
    local node = platform:read(traits.GetNodeInfo, configID, nodeID)
    if type(node) ~= "table" or platform:plain(node.ID) ~= nodeID then
        return nil
    end
    local rank = platform:plain(node.activeRank)
    if not addon.isInteger(rank, 0, 255) then
        return nil
    end
    if rank == 0 or platform:plain(node.subTreeActive) == false then
        return false
    end
    local activeEntry = platform:plain(node.activeEntry)
    local entryID = type(activeEntry) == "table" and traitID(platform:plain(activeEntry.entryID))
    local committed = platform:plain(node.entryIDsWithCommittedRanks)
    if not entryID or (type(committed) == "table" and #committed > 1) then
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
    return {
        nodeID = nodeID,
        entryID = entryID,
        rank = rank,
        name = textField(name, 128) and name or nil,
        spellID = spellID,
    }
end

function ProfileReader.talents(platform, observedAt)
    local specs, traits = platform.api.C_SpecializationInfo, platform.api.C_Traits
    if not specs or not traits then
        return nil
    end
    local group = platform:read(specs.GetActiveSpecGroup)
    if not addon.isInteger(group, 1, 2) then
        return nil
    end
    local configID = traitID(platform:read(specs.GetCombatConfigIDForSpecGroup, group))
    if not configID or platform:read(traits.ConfigHasStagedChanges, configID) ~= false then
        return nil
    end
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
                local talent = readTalent(platform, configID, nodeID)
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
    return { group = group, values = rows, observedAt = observedAt }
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
    local sameBuild = not specialization or previous.specialization == specialization
    for id, row in pairs(type(previous.skills) == "table" and previous.skills or {}) do
        skills[id] = skills[id] or row
    end
    return {
        name = name or (sameBuild and previous.name) or nil,
        role = role or (sameBuild and previous.role) or nil,
        preferred = previous.preferred,
        primary = primary,
        specialization = specialization,
        professionSpecs = next(professionSpecs) and professionSpecs or nil,
        armor = next(armor) and armor or nil,
        skills = next(skills) and skills or nil,
        observedAt = observedAt,
    }
end
