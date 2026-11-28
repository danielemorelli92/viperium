local _, addon = ...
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
    if #raw > size * 3 or raw:gsub("%%%x%x", ""):find("%%") then
        return nil
    end
    local decoded = raw:gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end)
    return #decoded <= size and not decoded:find("%c") and decoded or nil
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
        name = name and unfield(name, 96)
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

function Codec.encode(profile, owners, offset, link)
    offset = offset or 0
    local rows = {}
    local function add(...)
        rows[#rows + 1] = table.concat({ ... }, "|")
    end
    if offset == 0 then
        if profile.lastLogoutAt then
            add("L", profile.lastLogoutAt)
        end
        local combat = profile.combat
        if combat then
            add("B", combat.observedAt, combat.role or "-", combat.preferred or "-", field(combat.name))
            for _, id in ipairs(addon.Profile.weaponSkillIDs) do
                local skill = combat.skills and combat.skills[id]
                if skill then
                    add("W", id, skill.rank, skill.maximum, skill.observedAt, field(skill.name))
                end
            end
        end
        if link then
            add("M", link.observedAt, link.main or "-")
        end
        for _, guid in ipairs(owners or {}) do
            add("I", guid)
        end
        for index, slot in ipairs(addon.Profile.slots) do
            local item = profile.equipment and profile.equipment[slot]
            if item then
                add("E", index, item.observedAt, item.id or 0, item.linkObservedAt or 0, field(item.link))
            end
        end
        local skills = profile.professions
        if skills then
            add("P", skills.observedAt)
            for _, skill in ipairs(skills.values) do
                add("p", skill.slot, skill.id, skill.rank, skill.maximum, skill.observedAt, field(skill.name))
            end
        end
        local talents = profile.talents
        if talents then
            add("T", talents.observedAt, talents.group)
            for _, item in ipairs(talents.values) do
                add("t", item.nodeID, item.entryID, item.rank, item.spellID or 0, field(item.name))
            end
        end
    end
    local bytes, index, added = #table.concat(rows, "~"), 0, 0
    local recipes = profile.recipes or {}
    for _, skill in ipairs(sortedKeys(recipes)) do
        local group = recipes[skill]
        for _, id in ipairs(sortedKeys(group.values)) do
            index = index + 1
            if index > offset then
                local recipe = group.values[id]
                local output = recipe.output
                local row = table.concat({
                    "R",
                    skill,
                    id,
                    recipe.observedAt,
                    field(group.name),
                    field(recipe.name),
                    output and output.item or 0,
                    output and output.minimum or 0,
                    output and output.maximum or 0,
                    encodeMaterials(output and output.materials),
                    encodeRequirements(output and output.requirements),
                }, "|")
                if bytes + #row + 1 > Codec.maxBytes - 16 or added >= 1900 then
                    add("N", index - 1)
                    return table.concat(rows, "~")
                end
                bytes, added = bytes + #row + 1, added + 1
                rows[#rows + 1] = row
            end
        end
    end
    local body = table.concat(rows, "~")
    if #body > 0 and #body <= Codec.maxBytes then
        return body
    end
end

local arities = { B = 5, W = 6, M = 3, I = 2, N = 2, L = 2, E = 6, P = 2, p = 7, T = 3, t = 6, R = 11 }

function Codec.decode(body, now)
    if type(body) ~= "string" or #body == 0 or #body > Codec.maxBytes or body:find("[^ -~]") then
        return nil
    end
    local result, professionSlots, talentNodes = {}, {}, {}
    local rowCount = 0
    local recipeGroups = 0
    for row in (body .. "~"):gmatch("([^~]*)~") do
        rowCount = rowCount + 1
        if rowCount > 2500 then
            return nil
        end
        local f = {}
        for value in (row .. "|"):gmatch("([^|]*)|") do
            f[#f + 1] = value
            if #f > 11 then
                return nil
            end
        end
        local kind = f[1]
        if #f ~= arities[kind] then
            return nil
        end
        if kind == "B" then
            local at, role, preferred, name = number(f[2], 1, now + 300), f[3], f[4], unfield(f[5], 128)
            local roles = addon.Profile.combatRoles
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
        elseif kind == "W" then
            local combat = result.combat
            local id, rank, maximum =
                number(f[2], 1, 4294967295), number(f[3], 0, 65535), number(f[4], 0, 65535)
            local at, name = number(f[5], 1, combat and combat.observedAt or 0), unfield(f[6], 96)
            if
                not combat
                or not addon.Profile.weaponSkills[id]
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
        elseif kind == "M" then
            local at, main = number(f[2], 1, now + 300), f[3]
            if not at or result.link or (main ~= "-" and not addon.isGUID(main)) then
                return nil
            end
            result.link = { observedAt = at, main = main ~= "-" and main or nil }
        elseif kind == "N" then
            local index = number(f[2], 1, 16384)
            if not index or result.nextOffset then
                return nil
            end
            result.nextOffset = index
        elseif kind == "I" then
            result.owners = result.owners or {}
            if not addon.isGUID(f[2]) or #result.owners >= 16 then
                return nil
            end
            result.owners[#result.owners + 1] = f[2]
        elseif kind == "L" then
            local at = number(f[2], 1, now + 300)
            if not at or result.lastLogoutAt then
                return nil
            end
            result.lastLogoutAt = at
        elseif kind == "E" then
            local slot = addon.Profile.slots[number(f[2], 1, #addon.Profile.slots)]
            local at, id = number(f[3], 1, now + 300), number(f[4], 0, 4294967295)
            local linkAt, link = number(f[5], 0, at or 0), unfield(f[6], 1024)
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
        elseif kind == "P" then
            local at = number(f[2], 1, now + 300)
            if not at or result.professions then
                return nil
            end
            result.professions = { observedAt = at, values = {} }
        elseif kind == "p" then
            local profile = result.professions
            local slot, id = number(f[2], 1, 7), number(f[3], 1, 4294967295)
            local rank, maximum = number(f[4], 0, 65535), number(f[5], 1, 65535)
            local at, name = number(f[6], 1, profile and profile.observedAt or 0), unfield(f[7], 128)
            if
                not profile
                or not slot
                or not id
                or professionSlots[slot]
                or not rank
                or not maximum
                or rank > maximum
                or not at
                or not name
                or name == ""
            then
                return nil
            end
            professionSlots[slot] = true
            profile.values[#profile.values + 1] =
                { slot = slot, id = id, rank = rank, maximum = maximum, observedAt = at, name = name }
        elseif kind == "T" then
            local at, group = number(f[2], 1, now + 300), number(f[3], 1, 2)
            if not at or not group or result.talents then
                return nil
            end
            result.talents = { observedAt = at, group = group, values = {} }
        elseif kind == "t" then
            local profile = result.talents
            local node, id = number(f[2], 1, 4294967295), number(f[3], 1, 4294967295)
            local rank, spell, name = number(f[4], 1, 255), number(f[5], 0, 4294967295), unfield(f[6], 128)
            if
                not profile
                or not node
                or not id
                or talentNodes[node]
                or #profile.values >= 512
                or not rank
                or not spell
                or not name
            then
                return nil
            end
            talentNodes[node] = true
            profile.values[#profile.values + 1] = {
                nodeID = node,
                entryID = id,
                rank = rank,
                spellID = spell ~= 0 and spell or nil,
                name = name ~= "" and name or nil,
            }
        else
            local skill, id, at =
                number(f[2], 1, 4294967295), number(f[3], 1, 4294967295), number(f[4], 1, now + 300)
            local profession, name = unfield(f[5], 128), unfield(f[6], 160)
            local output, minimum = number(f[7], 0, 4294967295), number(f[8], 0, 65535)
            local maximum = minimum and number(f[9], minimum, 65535)
            local materials = f[10] ~= "" and decodeMaterials(f[10]) or nil
            local requirements = f[11] ~= "" and decodeRequirements(f[11]) or nil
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
                or (f[10] ~= "" and not materials)
                or (f[11] ~= "" and not requirements)
            then
                return nil
            end
            result.recipes = result.recipes or {}
            if not result.recipes[skill] then
                recipeGroups = recipeGroups + 1
                if recipeGroups > 16 then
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
                }
            end
            group.values[id] = { name = name, observedAt = at, output = resultOutput }
            result.recipes[skill] = group
        end
    end
    return result
end

function Codec.merge(current, incoming, direct, now)
    local function newer(old, new)
        return not old
            or new.observedAt > old.observedAt
            or (new.observedAt == old.observedAt and direct and not old.direct)
    end
    current.syncedAt = now
    if incoming.lastLogoutAt and incoming.lastLogoutAt > (current.lastLogoutAt or 0) then
        current.lastLogoutAt = incoming.lastLogoutAt
    end
    for _, key in ipairs({ "professions", "talents", "combat", "link" }) do
        local category = incoming[key]
        if category and newer(current[key], category) then
            category.direct = direct
            if key == "professions" and current[key] then
                local slots, ids = {}, {}
                for _, skill in ipairs(category.values) do
                    slots[skill.slot], ids[skill.id] = true, true
                end
                for _, old in ipairs(current[key].values) do
                    if not slots[old.slot] and not ids[old.id] then
                        category.values[#category.values + 1] = old
                    end
                end
                table.sort(category.values, function(a, b)
                    return a.slot < b.slot
                end)
            elseif key == "combat" and current[key] and current[key].skills then
                category.skills = category.skills or {}
                for id, skill in pairs(current[key].skills) do
                    local selected = category.skills[id]
                    if not selected or selected.observedAt < skill.observedAt then
                        category.skills[id] = skill
                    end
                end
            end
            current[key] = category
        end
    end
    if incoming.equipment then
        current.equipment = current.equipment or {}
        for slot, item in pairs(incoming.equipment) do
            local old = current.equipment[slot]
            if newer(old, item) then
                item.direct = direct
                if not item.link and old and old.id == item.id then
                    item.link, item.linkObservedAt = old.link, old.linkObservedAt
                end
                current.equipment[slot] = item
            end
        end
    end
    if incoming.recipes then
        current.recipes = current.recipes or {}
        local groups = 0
        for _ in pairs(current.recipes) do
            groups = groups + 1
        end
        for skill, group in pairs(incoming.recipes) do
            if not current.recipes[skill] and groups >= 16 then
                incoming.recipes[skill] = nil
            else
                groups = groups + (current.recipes[skill] and 0 or 1)
                local old = current.recipes[skill] or { name = group.name, values = {} }
                -- Replace the table so an open recipe view refreshes after a merge.
                local values = {}
                local count = 0
                for id, recipe in pairs(old.values) do
                    values[id] = recipe
                    count = count + 1
                end
                for id, recipe in pairs(group.values) do
                    if newer(values[id], recipe) and (values[id] or count < 1024) then
                        local previous = values[id] and values[id].output
                        if previous and recipe.output then
                            recipe.output.materials = recipe.output.materials or previous.materials
                            recipe.output.requirements = recipe.output.requirements or previous.requirements
                        end
                        recipe.output = recipe.output or previous
                        recipe.direct = direct
                        count = count + (values[id] and 0 or 1)
                        values[id] = recipe
                    end
                end
                incoming.recipes[skill] = { name = group.name, values = values }
            end
        end
        for skill, group in pairs(current.recipes) do
            incoming.recipes[skill] = incoming.recipes[skill] or group
        end
        current.recipes = incoming.recipes
    end
end
