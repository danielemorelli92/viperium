local _, addon = ...
-- A profile on its way to another member: one row for each thing known, in pages
-- when the recipes are many. What is received is checked field by field.
local Profile = addon.Profile
local Codec = { maxBytes = 65536 }
addon.ProfileCodec = Codec

local function field(value)
    return (
        (value or ""):gsub("[%c\127-\255%%|~]", function(c)
            return ("%%%02X"):format(c:byte())
        end)
    )
end

local function unfield(raw, size)
    if not raw:find("%", 1, true) then
        return #raw <= size and not raw:find("%c") and raw or nil
    end
    if #raw > size * 3 or raw:gsub("%%%x%x", ""):find("%%") then
        return nil
    end
    local decoded = raw:gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end)
    return #decoded <= size and not decoded:find("%c") and decoded or nil
end

-- A name written by another client: see RecordWire.clean.
local function label(raw, size)
    return addon.RecordWire.clean(unfield(raw, size))
end

local function number(value, low, high)
    local n = #value <= 10 and value:match("^%d+$") and tonumber(value)
    return addon.isInteger(n, low, high) and n or nil
end

local function encodeMaterials(materials)
    local fields = {}
    for _, row in ipairs(materials or {}) do
        local options = {}
        for _, option in ipairs(row.options) do
            options[#options + 1] = (option.currency and "c" or "i") .. option.id
        end
        fields[#fields + 1] = row.quantity .. ":" .. table.concat(options, ".")
    end
    return table.concat(fields, ",")
end

local function decodeMaterials(value)
    local rows = {}
    for fieldValue in (value .. ","):gmatch("([^,]*),") do
        local quantity, packed = fieldValue:match("^(%d+):(.+)$")
        quantity = quantity and number(quantity, 1, 65535)
        if not quantity or #rows >= 20 then
            return nil
        end
        local options = {}
        for raw in (packed .. "."):gmatch("([^%.]*)%.") do
            local kind, id = raw:match("^([ic])(%d+)$")
            id = id and number(id, 1, 4294967295)
            if not id or #options >= 16 then
                return nil
            end
            options[#options + 1] = { id = id, currency = kind == "c" }
        end
        rows[#rows + 1] = { quantity = quantity, options = options }
    end
    return rows
end

local function encodeRequirements(requirements)
    local fields = {}
    for _, row in ipairs(requirements or {}) do
        local name = field(row.name):gsub(",", function()
            return "%2C"
        end)
        fields[#fields + 1] = row.category .. ":" .. name
    end
    return table.concat(fields, ",")
end

local function decodeRequirements(value)
    local rows = {}
    for raw in (value .. ","):gmatch("([^,]*),") do
        local category, name = raw:match("^(%d+):(.+)$")
        category = category and number(category, 0, 255)
        name = name and label(name, 96)
        if not category or not name or name == "" or #rows >= 16 then
            return nil
        end
        rows[#rows + 1] = { category = category, name = name }
    end
    return rows
end

local function sortedKeys(map)
    local keys = {}
    for key in pairs(map) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

-- Several declared roles travel as a skill line of their own (rank = mask).
-- Earlier versions refuse a profile with an unknown record, but skip an
-- unknown skill line: they read the one role of the B record.
local rolesLine = 4294967295
-- The same for the finished dungeons: `since`, then one line for each run with the
-- guildmates in the group, the time and the key of the dungeon.
local runsLine = rolesLine - 100
-- And for the bags (BagUpgrade.share): the smallest one worn, and the largest one
-- a quest gives now.
local bagsLine = rolesLine - 200
-- And for the equipment (GearShare): the whole, then one line for each place.
local gearLine = rolesLine - 300
-- And for the accesses and the raids already begun (EntryShare): one line that says
-- this version tells them, then one for each, down to `rolesLine - 499`.
local entryLine = rolesLine - 400
local entryLast = entryLine - 99
-- And for the crafts with a wait (CraftWaits), one line for each, down to
-- `rolesLine - 599`.
local waitsLine = rolesLine - 500

-- `write` puts one row together from its fields.
local function writeCombat(write, combat)
    write("B", combat.observedAt, combat.role or "-", Profile.playedRole(combat) or "-", field(combat.name))
    local declared = Profile.declaredRoles(combat)
    if #Profile.rolesOf(declared) > 1 then
        write("W", rolesLine, declared, 7, combat.observedAt, "roles")
    end
    local runs = combat.runs
    if type(runs) == "table" and addon.isInteger(runs.since, 1, combat.observedAt) then
        write("W", runsLine, 0, 0, runs.since, "runs")
        for index = 1, math.min(#runs, Profile.runLimit) do
            local run = runs[index]
            write("W", runsLine - index, run.mates, 40, run.at, field(run.key))
        end
    end
    local bags = combat.bags
    if
        type(bags) == "table"
        and addon.isInteger(bags.size, 0, 128)
        and addon.isInteger(bags.quest, 0, 128)
    then
        write("W", bagsLine, bags.size, bags.quest, combat.observedAt, "bags")
    end
    for index, row in ipairs(addon.GearShare.pack(combat.gear)) do
        write("W", gearLine - index + 1, row[1], row[2], combat.observedAt, field(row[3]))
    end
    for _, row in ipairs(addon.EntryShare.pack(combat.entry)) do
        write("W", entryLine - row[1], row[2], row[3], combat.observedAt, field(row[4]))
    end
    for index, row in ipairs(addon.CraftWaits.pack(combat.waits)) do
        write("W", waitsLine - index + 1, 0, 0, combat.observedAt, field(row[1] .. ":" .. row[2]))
    end
    if combat.primary then
        write("S", combat.primary)
    end
    for _, id in ipairs(sortedKeys(combat.armor or {})) do
        write("A", id)
    end
    if combat.specialization then
        write("s", combat.specialization)
    end
    for _, id in ipairs(sortedKeys(combat.professionSpecs or {})) do
        write("x", id)
    end
    for _, id in ipairs(Profile.weaponSkillIDs) do
        local skill = combat.skills and combat.skills[id]
        if skill then
            write("W", id, skill.rank, skill.maximum, skill.observedAt, field(skill.name))
        end
    end
end

local function writeProfessions(write, professions)
    write("P", professions.observedAt)
    for index, id in ipairs(sortedKeys(professions.removed or {})) do
        if index > 8 then
            break
        end
        write("X", id)
    end
    for _, skill in ipairs(professions.values) do
        write("p", skill.slot, skill.id, skill.rank, skill.maximum, skill.observedAt, field(skill.name))
    end
end

local function writeTalents(write, talents)
    write("T", talents.observedAt, talents.group)
    for _, item in ipairs(talents.values) do
        write("t", item.nodeID, item.entryID, item.rank, item.spellID or 0, field(item.name))
    end
end

-- All but the recipes, on the first page.
local function writeHead(write, profile, owners, link)
    if profile.lastLogoutAt then
        write("L", profile.lastLogoutAt)
    end
    if profile.combat then
        writeCombat(write, profile.combat)
    end
    if link then
        write("M", link.observedAt, link.main or "-")
    end
    for _, guid in ipairs(owners or {}) do
        write("I", guid)
    end
    for index, slot in ipairs(Profile.slots) do
        local item = profile.equipment and profile.equipment[slot]
        if item then
            write("E", index, item.observedAt, item.id or 0, item.linkObservedAt or 0, field(item.link))
        end
    end
    if profile.professions then
        writeProfessions(write, profile.professions)
    end
    if profile.talents then
        writeTalents(write, profile.talents)
    end
end

-- A recipe read when its group was says no date of its own.
local function recipeRow(id, recipe, groupAt)
    local output = recipe.output
    local stamp = recipe.observedAt == groupAt and "" or recipe.observedAt
    local row = table.concat({ "r", id, stamp, field(recipe.name) }, "|")
    if not output then
        return row
    end
    return row
        .. "|"
        .. table.concat({
            output.item or 0,
            output.minimum or 0,
            output.maximum or 0,
            encodeMaterials(output.materials),
            encodeRequirements(output.requirements),
            output.requirementsKnown and "1" or "0",
        }, "|")
end

-- The recipes after the first `offset`, as many as fit. Returns how many were
-- passed when some are left for the next page.
local function writeRecipes(rows, recipes, offset)
    local bytes, index, added = #table.concat(rows, "~"), 0, 0
    for _, skill in ipairs(sortedKeys(recipes)) do
        local group = recipes[skill]
        local groupName, groupAt = field(group.name), nil
        for _, id in ipairs(sortedKeys(group.values)) do
            index = index + 1
            if index > offset then
                local recipe, header = group.values[id], nil
                if not groupAt then
                    groupAt = recipe.observedAt
                    header = table.concat({ "g", skill, groupAt, groupName }, "|")
                end
                local row = recipeRow(id, recipe, groupAt)
                local size = #row + 1 + (header and #header + 1 or 0)
                if bytes + size > Codec.maxBytes - 16 or added >= 1900 then
                    return index - 1
                end
                if header then
                    rows[#rows + 1] = header
                end
                bytes, added = bytes + size, added + 1
                rows[#rows + 1] = row
            end
        end
    end
end

--- One page of a profile. The first (`offset` 0 or nil) begins with all that is
--- not a recipe; a page that leaves recipes out names the offset of the next.
function Codec.encode(profile, owners, offset, link)
    offset = offset or 0
    local rows = {}
    local function write(...)
        rows[#rows + 1] = table.concat({ ... }, "|")
    end
    if offset == 0 then
        writeHead(write, profile, owners, link)
    end
    local left = writeRecipes(rows, profile.recipes or {}, offset)
    if left then
        write("N", left)
        return table.concat(rows, "~")
    end
    local body = table.concat(rows, "~")
    if #body > 0 and #body <= Codec.maxBytes then
        return body
    end
end

local function readCombat(result, fields, state)
    local at, role, preferred, name =
        number(fields[2], 1, state.now + 300), fields[3], fields[4], label(fields[5], 128)
    local roles = Profile.combatRoles
    if
        not at
        or not name
        or result.combat
        or (role ~= "-" and not roles[role])
        or (preferred ~= "-" and not roles[preferred])
    then
        return nil
    end
    result.combat = {
        observedAt = at,
        role = roles[role] and role or nil,
        preferred = roles[preferred] and preferred or nil,
        name = name ~= "" and name or nil,
    }
    return true
end

local function readWeapon(result, fields, state)
    local combat = result.combat
    local id, rank, maximum =
        number(fields[2], 1, 4294967295), number(fields[3], 0, 65535), number(fields[4], 0, 65535)
    local at, name = number(fields[5], 1, combat and combat.observedAt or 0), label(fields[6], 96)
    if combat and id == rolesLine then
        combat.preferredRoles = combat.preferred and addon.isInteger(rank, 1, 7) and rank or nil
        return true
    end
    if combat and id == runsLine then
        combat.runs = at and { since = at } or nil
        return true
    end
    if combat and id and id < runsLine and id >= runsLine - Profile.runLimit then
        if combat.runs and at and name and addon.isInteger(rank, 1, 40) then
            table.insert(combat.runs, { key = name, at = at, mates = rank })
        end
        return true
    end
    if combat and id == bagsLine then
        if addon.isInteger(rank, 0, 128) and addon.isInteger(maximum, 0, 128) then
            combat.bags = { size = rank, quest = maximum }
        end
        return true
    end
    if combat and id == gearLine then
        combat.gear = combat.gear or addon.GearShare.head(rank, maximum, name)
        return true
    end
    if combat and id and id < gearLine and id >= gearLine - #Profile.slots then
        addon.GearShare.add(combat.gear, rank, maximum, name)
        return true
    end
    if combat and id == entryLine then
        combat.entry = combat.entry or addon.EntryShare.head(rank)
        return true
    end
    if combat and id and id < entryLine and id >= entryLast then
        addon.EntryShare.add(combat.entry, rank, maximum, name, combat.observedAt)
        return true
    end
    if combat and id and id <= waitsLine and id > waitsLine - addon.CraftWaits.limit then
        addon.CraftWaits.add(combat, name, state.now)
        return true
    end
    if combat and id and not Profile.weaponSkills[id] then
        -- A newer client may report skill lines this version does not know.
        return true
    end
    if
        not combat
        or not rank
        or not maximum
        or rank > maximum
        or not at
        or not name
        or name == ""
        or (combat.skills and combat.skills[id])
    then
        return nil
    end
    combat.skills = combat.skills or {}
    combat.skills[id] = { rank = rank, maximum = maximum, observedAt = at, name = name }
    return true
end

local function readMain(result, fields, state)
    local at, main = number(fields[2], 1, state.now + 300), fields[3]
    if not at or result.link or (main ~= "-" and not addon.isGUID(main)) then
        return nil
    end
    result.link = { observedAt = at, main = main ~= "-" and main or nil }
    return true
end

local function readOffset(result, fields)
    local index = number(fields[2], 1, 16384)
    if not index or result.nextOffset then
        return nil
    end
    result.nextOffset = index
    return true
end

local function readOwner(result, fields)
    result.owners = result.owners or {}
    if not addon.isGUID(fields[2]) or #result.owners >= 16 then
        return nil
    end
    result.owners[#result.owners + 1] = fields[2]
    return true
end

local function readLogout(result, fields, state)
    local at = number(fields[2], 1, state.now + 300)
    if not at or result.lastLogoutAt then
        return nil
    end
    result.lastLogoutAt = at
    return true
end

local function readEquipment(result, fields, state)
    local slot = Profile.slots[number(fields[2], 1, #Profile.slots)]
    local at, id = number(fields[3], 1, state.now + 300), number(fields[4], 0, 4294967295)
    local linkAt, link = number(fields[5], 0, at or 0), unfield(fields[6], 1024)
    if
        not slot
        or not at
        or not id
        or not linkAt
        or not link
        or (
            link ~= ""
            and (
                id == 0
                or linkAt == 0
                or not link:find("|Hitem:" .. id .. ":", 1, true)
                    and not link:find("|Hitem:" .. id .. "|", 1, true)
            )
        )
    then
        return nil
    end
    -- One link and no texture: anything else is not a link of the game.
    if link:find("|T", 1, true) or select(2, link:gsub("|H", "")) > 1 then
        link = ""
    end
    result.equipment = result.equipment or {}
    if result.equipment[slot] then
        return nil
    end
    result.equipment[slot] = {
        id = id ~= 0 and id or false,
        observedAt = at,
        link = link ~= "" and link or nil,
        linkObservedAt = linkAt ~= 0 and linkAt or nil,
    }
    return true
end

local function readProfessions(result, fields, state)
    local at = number(fields[2], 1, state.now + 300)
    if not at or result.professions then
        return nil
    end
    result.professions = { observedAt = at, values = {} }
    return true
end

local function readProfession(result, fields, state)
    local profile = result.professions
    local slot, id = number(fields[2], 1, 7), number(fields[3], 1, 4294967295)
    local rank, maximum = number(fields[4], 0, 65535), number(fields[5], 1, 65535)
    local at, name = number(fields[6], 1, profile and profile.observedAt or 0), label(fields[7], 128)
    if
        not profile
        or not slot
        or not id
        or state.professionSlots[slot]
        or not rank
        or not maximum
        or rank > maximum
        or not at
        or not name
        or name == ""
    then
        return nil
    end
    state.professionSlots[slot] = true
    profile.values[#profile.values + 1] =
        { slot = slot, id = id, rank = rank, maximum = maximum, observedAt = at, name = name }
    return true
end

local function readTalents(result, fields, state)
    local at, group = number(fields[2], 1, state.now + 300), number(fields[3], 1, 2)
    if not at or not group or result.talents then
        return nil
    end
    result.talents = { observedAt = at, group = group, values = {} }
    return true
end

local function readTalent(result, fields, state)
    local profile = result.talents
    local node, id = number(fields[2], 1, 4294967295), number(fields[3], 1, 4294967295)
    local rank, spell, name =
        number(fields[4], 1, 255), number(fields[5], 0, 4294967295), label(fields[6], 128)
    if
        not profile
        or not node
        or not id
        or state.talentNodes[node]
        or #profile.values >= 512
        or not rank
        or not spell
        or not name
    then
        return nil
    end
    state.talentNodes[node] = true
    profile.values[#profile.values + 1] = {
        nodeID = node,
        entryID = id,
        rank = rank,
        spellID = spell ~= 0 and spell or nil,
        name = name ~= "" and name or nil,
    }
    return true
end

local function readRecipe(result, fields, state)
    local skill, id, at =
        number(fields[2], 1, 4294967295),
        number(fields[3], 1, 4294967295),
        number(fields[4], 1, state.now + 300)
    local profession, name = label(fields[5], 128), label(fields[6], 160)
    local output, minimum = number(fields[7], 0, 4294967295), number(fields[8], 0, 65535)
    local maximum = minimum and number(fields[9], minimum, 65535)
    local materials = fields[10] ~= "" and decodeMaterials(fields[10]) or nil
    local requirements = fields[11] ~= "" and decodeRequirements(fields[11]) or nil
    if
        not skill
        or not id
        or not at
        or not profession
        or profession == ""
        or not name
        or name == ""
        or not output
        or not minimum
        or not maximum
        or (fields[10] ~= "" and not materials)
        or (fields[11] ~= "" and not requirements)
        or (fields[12] and fields[12] ~= "0" and fields[12] ~= "1")
    then
        return nil
    end
    result.recipes = result.recipes or {}
    if not result.recipes[skill] then
        state.recipeGroups = state.recipeGroups + 1
        if state.recipeGroups > 16 then
            return nil
        end
    end
    local group = result.recipes[skill] or { name = profession, values = {} }
    if group.name ~= profession or group.values[id] then
        return nil
    end
    local resultOutput
    if output > 0 or maximum > 0 or materials or requirements then
        resultOutput = {
            item = output > 0 and output or nil,
            minimum = minimum,
            maximum = maximum,
            materials = materials,
            requirements = requirements,
            requirementsKnown = fields[12] == "1" or nil,
        }
    end
    group.values[id] = { name = name, observedAt = at, output = resultOutput }
    result.recipes[skill] = group
    return true
end

local function readCompactGroup(_, fields, state)
    local skill = number(fields[2], 1, 4294967295)
    local at = number(fields[3], 1, state.now + 300)
    local name = label(fields[4], 128)
    if not skill or not at or not name or name == "" then
        return false
    end
    state.compactSkill, state.compactAt, state.compactName = fields[2], fields[3], fields[4]
    return true
end

local function readCompactRecipe(result, fields, state)
    if not state.compactSkill then
        return false
    end
    return readRecipe(result, {
        "R",
        state.compactSkill,
        fields[2],
        fields[3] == "" and state.compactAt or fields[3],
        state.compactName,
        fields[4],
        fields[5] or "0",
        fields[6] or "0",
        fields[7] or "0",
        fields[8] or "",
        fields[9] or "",
        fields[10] or "0",
    }, state)
end

local function readPrimary(result, fields)
    local combat = result.combat
    local primary = number(fields[2], 1, 4)
    if combat and not combat.primary and (primary == 1 or primary == 2 or primary == 4) then
        combat.primary = primary
        return true
    end
end

local function readArmor(result, fields)
    local combat = result.combat
    local id = number(fields[2], 1, 4294967295)
    if not combat then
        return
    end
    for _, known in pairs(Profile.armorProficiencies) do
        if known == id then
            combat.armor = combat.armor or {}
            combat.armor[id] = true
            return true
        end
    end
end

local function readSpecialization(result, fields)
    local combat = result.combat
    local id = number(fields[2], 1, 4294967295)
    if combat and id and not combat.specialization then
        combat.specialization = id
        return true
    end
end

local function readProfessionSpec(result, fields)
    local combat = result.combat
    local id = number(fields[2], 1, 4294967295)
    if combat and id and Profile.professionSpecializations[id] then
        combat.professionSpecs = combat.professionSpecs or {}
        if not combat.professionSpecs[id] then
            combat.professionSpecs[id] = true
            return true
        end
    end
end

local function readRemovedProfession(result, fields, state)
    local professions = result.professions
    local id = number(fields[2], 1, 4294967295)
    if not professions or not id or (#professions.values + (state.removed or 0)) >= 15 then
        return
    end
    professions.removed = professions.removed or {}
    if professions.removed[id] then
        return
    end
    professions.removed[id] = true
    state.removed = (state.removed or 0) + 1
    return true
end

local records = {
    B = { 5, readCombat },
    S = { 2, readPrimary },
    A = { 2, readArmor },
    s = { 2, readSpecialization },
    x = { 2, readProfessionSpec },
    X = { 2, readRemovedProfession },
    W = { 6, readWeapon },
    M = { 3, readMain },
    N = { 2, readOffset },
    I = { 2, readOwner },
    L = { 2, readLogout },
    E = { 6, readEquipment },
    P = { 2, readProfessions },
    p = { 7, readProfession },
    T = { 3, readTalents },
    t = { 6, readTalent },
    g = { 4, readCompactGroup },
    r = { 4, readCompactRecipe },
}

function Codec.decode(body, now)
    if type(body) ~= "string" or #body == 0 or #body > Codec.maxBytes or body:find("[^ -~]") then
        return nil
    end
    local result = {}
    local state = { now = now, professionSlots = {}, talentNodes = {}, recipeGroups = 0 }
    local rowCount = 0
    for row in (body .. "~"):gmatch("([^~]*)~") do
        rowCount = rowCount + 1
        if rowCount > 2500 then
            return nil
        end
        local f = {}
        for value in (row .. "|"):gmatch("([^|]*)|") do
            f[#f + 1] = value
            if #f > 12 then
                return nil
            end
        end
        local record = records[f[1]]
        local validLength = record and (#f == record[1] or (f[1] == "r" and #f == 10))
        if not validLength or not record[2](result, f, state) then
            return nil
        end
    end
    if result.professions and result.professions.removed then
        for _, row in ipairs(result.professions.values) do
            if result.professions.removed[row.id] then
                return nil
            end
        end
    end
    return result
end
