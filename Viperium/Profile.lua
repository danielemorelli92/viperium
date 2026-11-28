local _, addon = ...
local Profile = {}
addon.Profile = Profile

Profile.slots = {
    "HeadSlot",
    "NeckSlot",
    "ShoulderSlot",
    "BackSlot",
    "ChestSlot",
    "ShirtSlot",
    "TabardSlot",
    "WristSlot",
    "HandsSlot",
    "WaistSlot",
    "LegsSlot",
    "FeetSlot",
    "Finger0Slot",
    "Finger1Slot",
    "Trinket0Slot",
    "Trinket1Slot",
    "MainHandSlot",
    "SecondaryHandSlot",
    "RangedSlot",
}

local function readable(platform, value)
    return not platform.api.issecretvalue or not platform.api.issecretvalue(value)
end

local function textField(value, limit)
    return type(value) == "string" and #value > 0 and #value <= limit and not value:find("%c")
end

function Profile.equipment(platform, observedAt)
    local api = platform.api
    local paperDoll = api.C_PaperDollInfo
    if not paperDoll or type(api.GetInventoryItemID) ~= "function" then
        return nil
    end
    local items = {}
    for _, slot in ipairs(Profile.slots) do
        local index = platform:read(paperDoll.GetInventorySlotInfo, slot)
        if addon.isInteger(index, 1, 64) then
            local ok, id = pcall(api.GetInventoryItemID, "player", index)
            if ok and readable(platform, id) then
                if id == nil then
                    items[slot] = { id = false, observedAt = observedAt }
                elseif addon.isInteger(id, 1, 4294967295) then
                    local link = platform:read(api.GetInventoryItemLink, "player", index)
                    items[slot] = {
                        id = id,
                        link = textField(link, 1024) and link or nil,
                        observedAt = observedAt,
                    }
                end
            end
        end
    end
    return next(items) and items or nil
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

function Profile.professions(platform, observedAt, previous)
    local api = platform.api
    if type(api.GetProfessions) ~= "function" or type(api.GetProfessionInfo) ~= "function" then
        return nil
    end
    local result = { pcall(api.GetProfessions) }
    if not result[1] then
        return nil
    end
    local slots, seen = {}, {}
    for slot = 1, 7 do
        local row = readProfession(platform, platform:plain(result[slot + 1]), slot, observedAt)
        if row and not seen[row.id] then
            slots[slot], seen[row.id] = row, true
        end
    end
    -- Empty or incomplete results can occur while the skill UI is loading.
    if not next(slots) then
        return nil
    end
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
                slots[row.slot], seen[row.id] = row, true
            end
        end
    end
    local rows = {}
    for slot = 1, 7 do
        if slots[slot] then
            rows[#rows + 1] = slots[slot]
        end
    end
    return { values = rows, observedAt = observedAt }
end

local function traitID(value)
    return addon.isInteger(value, 1, 4294967295) and value or nil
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

function Profile.talents(platform, observedAt)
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

function Profile.talentName(platform, talent)
    if textField(talent.name, 128) then
        return talent.name
    end
    local spells, spellID = platform.api.C_Spell, traitID(talent.spellID)
    local name = spells and spellID and platform:read(spells.GetSpellName, spellID)
    return textField(name, 128) and name or nil
end

local function professionIdentity(platform, record)
    if type(record) == "table" then
        local parent = traitID(platform:plain(record.parentProfessionID))
        local skill = parent or traitID(platform:plain(record.professionID))
        local name = parent and platform:plain(record.parentProfessionName)
        if not textField(name, 128) then
            name = platform:plain(record.professionName)
        end
        return skill, textField(name, 128) and name or nil
    end
end

local function recipeOutput(platform, id)
    local schematic = platform:read(platform.api.C_TradeSkillUI.GetRecipeSchematic, id, false)
    if type(schematic) ~= "table" or platform:plain(schematic.recipeID) ~= id then
        return nil
    end
    local minimum = platform:plain(schematic.quantityMin)
    local maximum = platform:plain(schematic.quantityMax)
    if not addon.isInteger(minimum, 0, 65535) or not addon.isInteger(maximum, minimum, 65535) then
        return nil
    end
    local materials, requirements = {}, {}
    local slots = platform:plain(schematic.reagentSlotSchematics)
    if type(slots) == "table" and #slots <= 20 then
        for _, raw in ipairs(slots) do
            local slot = platform:plain(raw)
            if type(slot) == "table" and platform:plain(slot.required) == true then
                local quantity, reagents =
                    platform:plain(slot.quantityRequired), platform:plain(slot.reagents)
                if addon.isInteger(quantity, 1, 65535) and type(reagents) == "table" and #reagents <= 16 then
                    local options = {}
                    for _, rawReagent in ipairs(reagents) do
                        local reagent = platform:plain(rawReagent)
                        if type(reagent) == "table" then
                            local item = traitID(platform:plain(reagent.itemID))
                            local currency = traitID(platform:plain(reagent.currencyID))
                            if item or currency then
                                options[#options + 1] = { id = item or currency, currency = item == nil }
                            end
                        end
                    end
                    if #options > 0 then
                        materials[#materials + 1] = { quantity = quantity, options = options }
                    end
                end
            end
        end
    end
    local native = platform:read(platform.api.C_TradeSkillUI.GetRecipeRequirements, id)
    if type(native) == "table" and #native <= 16 then
        for _, raw in ipairs(native) do
            local requirement = platform:plain(raw)
            if type(requirement) == "table" then
                local category, text = platform:plain(requirement.type), platform:plain(requirement.name)
                if addon.isInteger(category, 0, 255) and textField(text, 96) then
                    requirements[#requirements + 1] = { category = category, name = text }
                end
            end
        end
    end
    return {
        item = traitID(platform:plain(schematic.outputItemID)),
        minimum = minimum,
        maximum = maximum,
        materials = next(materials) and materials or nil,
        requirements = next(requirements) and requirements or nil,
    }
end

function Profile.recipes(platform, observedAt, previous)
    local trades = platform.api.C_TradeSkillUI
    if
        not trades
        or platform:read(trades.IsTradeSkillReady) ~= true
        or platform:read(trades.IsTradeSkillLinked) ~= false
        or platform:read(trades.IsTradeSkillGuild) ~= false
        or platform:read(trades.IsTradeSkillGuildMember) ~= false
        or platform:read(trades.IsNPCCrafting) ~= false
    then
        return nil
    end
    local skill, profession = professionIdentity(platform, platform:read(trades.GetChildProfessionInfo))
    if not skill or not profession then
        skill, profession = professionIdentity(platform, platform:read(trades.GetBaseProfessionInfo))
    end
    local ids = skill and profession and platform:read(trades.GetAllRecipeIDs)
    if type(ids) ~= "table" or #ids < 1 or #ids > 1024 then
        return nil
    end
    local new = {}
    local older = type(previous) == "table" and previous[skill]
    for index = 1, #ids do
        local id = traitID(platform:plain(ids[index]))
        local info = id and platform:read(trades.GetRecipeInfo, id)
        if type(info) == "table" and platform:plain(info.learned) == true then
            local owner = professionIdentity(platform, platform:read(trades.GetProfessionInfoByRecipeID, id))
            local name = platform:plain(info.name)
            if owner == skill and textField(name, 160) then
                local known = type(older) == "table" and type(older.values) == "table" and older.values[id]
                local output = recipeOutput(platform, id) or (type(known) == "table" and known.output) or nil
                if output and type(known) == "table" and known.output and output ~= known.output then
                    output.materials = output.materials or known.output.materials
                    output.requirements = output.requirements or known.output.requirements
                end
                new[id] = { name = name, observedAt = observedAt, output = output }
            end
        end
    end
    -- A filtered, empty, or partially loaded list cannot invalidate a previously learned recipe.
    if not next(new) then
        return nil
    end
    local groups = {}
    if type(previous) == "table" then
        for id, group in pairs(previous) do
            groups[id] = group
        end
    end
    if type(older) == "table" and type(older.values) == "table" then
        for id, item in pairs(older.values) do
            new[id] = new[id] or item
        end
    end
    local count = 0
    for _ in pairs(new) do
        count = count + 1
    end
    if count > 1024 then
        return nil
    end
    groups[skill] = { name = profession, values = new }
    return groups
end

Profile.combatRoles = { TANK = true, HEALER = true, DAMAGER = true }
Profile.weaponSkillIDs = { 43, 44, 45, 46, 54, 55, 136, 160, 162, 172, 173, 176, 226, 228, 229, 3014 }
Profile.weaponSkills = {}
for _, id in ipairs(Profile.weaponSkillIDs) do
    Profile.weaponSkills[id] = true
end

function Profile.combat(platform, observedAt, previous)
    local api = platform.api
    local spec = api.C_SpecializationInfo
    local index = spec and platform:read(spec.GetSpecialization)
    local role, name
    if addon.isInteger(index, 1, 32) then
        local ok, _, specName, _, _, specRole = pcall(spec.GetSpecializationInfo, index)
        if ok then
            specName, specRole = platform:plain(specName), platform:plain(specRole)
            name = textField(specName, 128) and specName or nil
            role = Profile.combatRoles[specRole] and specRole or nil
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
    if not role and not name and not next(skills) then
        return nil
    end
    previous = type(previous) == "table" and previous or {}
    for id, row in pairs(type(previous.skills) == "table" and previous.skills or {}) do
        skills[id] = skills[id] or row
    end
    return {
        name = name or previous.name,
        role = role or previous.role,
        preferred = previous.preferred,
        skills = next(skills) and skills or nil,
        observedAt = observedAt,
    }
end
