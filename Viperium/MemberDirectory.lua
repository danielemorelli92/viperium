local _, addon = ...
local Profile = addon.Profile
local Directory = {}
addon.MemberDirectory = Directory

local presenceOrder = { memberStatusOnline = 1, memberStatusMobile = 2, memberStatusOffline = 3 }

function Directory.professionRows(profile)
    local professions = profile and profile.professions
    local values = type(professions) == "table" and professions.values
    return type(values) == "table" and values or {}
end

--- The roles a member plays, in the order they are shown: the declared ones,
--- else the role of the active build.
function Directory.combatRoles(profile)
    local combat = profile and profile.combat
    if type(combat) ~= "table" then
        return {}
    end
    local declared = Profile.declaredRoles(combat)
    return Profile.rolesOf(declared > 0 and declared or Profile.roleBits[combat.role] or 0)
end

function Directory.hasRole(profile, wanted)
    for _, role in ipairs(Directory.combatRoles(profile)) do
        if role == wanted then
            return true
        end
    end
    return false
end

-- Cooking, Fishing and First Aid.
local secondaryProfessions = { [185] = true, [356] = true, [129] = true }

function Directory.isSecondary(skill)
    return secondaryProfessions[skill.id] or false
end

--- Whether profession `a` is shown before `b`: a main one first, then the
--- higher rank.
function Directory.professionBefore(a, b)
    local left, right = Directory.isSecondary(a), Directory.isSecondary(b)
    if left ~= right then
        return right
    end
    return a.rank > b.rank
end

local function sortMembers(rows, field, descending)
    if field == "nameKey" and not descending then
        return -- Platform already orders the roster by name.
    end
    table.sort(rows, function(a, b)
        local left, right = a[field], b[field]
        if field == "presence" then
            left, right = presenceOrder[left], presenceOrder[right]
        end
        if left == right then
            return a.nameKey < b.nameKey
        elseif left == nil or right == nil then
            return left ~= nil
        elseif descending then
            return left > right
        end
        return left < right
    end)
end

local function matchesProfession(profile, id)
    for _, skill in ipairs(Directory.professionRows(profile)) do
        if type(skill) == "table" and skill.id == id then
            return true
        end
    end
    return false
end

-- What the recipe filter looks for: the ID in a link of the game, a number, or
-- a part of the name.
local function recipeQuery(query)
    local wanted = {
        recipe = tonumber(query:match("|hspell:(%d+)") or query:match("|henchant:(%d+)")),
        output = tonumber(query:match("|hitem:(%d+)")),
        numeric = tonumber(query:match("^%d+$")),
    }
    if not wanted.recipe and not wanted.output and not wanted.numeric then
        wanted.name, wanted.keyOf = addon.NameCatalog.key(query), addon.GameNames.recipeKeys()
    end
    return wanted
end

local function matchesRecipe(profile, wanted)
    local recipes = profile and profile.recipes
    if type(recipes) ~= "table" then
        return false
    end
    for _, group in pairs(recipes) do
        for id, recipe in
            pairs(type(group) == "table" and type(group.values) == "table" and group.values or {})
        do
            local output = type(recipe) == "table" and recipe.output
            local item = type(output) == "table" and output.item
            if
                id == wanted.recipe
                or id == wanted.numeric
                or (item and (item == wanted.output or item == wanted.numeric))
                or (
                    wanted.name
                    and type(recipe) == "table"
                    and type(recipe.name) == "string"
                    and wanted.keyOf(recipe.name):find(wanted.name, 1, true)
                )
            then
                return true
            end
        end
    end
    return false
end

function Directory.select(members, filters, profileFor)
    local minimum, maximum = filters.minimum or 1, filters.maximum or 255
    local bounded = filters.minimum ~= nil or filters.maximum ~= nil
    if not addon.isInteger(minimum, 1, 255) or not addon.isInteger(maximum, 1, 255) or minimum > maximum then
        return {}, "invalidLevels"
    end
    local presence = ({ online = "memberStatusOnline", offline = "memberStatusOffline" })[filters.presence]
    local byProfile = filters.profession or filters.role or filters.recipe ~= ""
    local active = presence
        or filters.class
        or filters.rank
        or bounded
        or byProfile
        or filters.artisans
        or filters.name ~= ""
    local rows = {}
    local wantedRecipe = filters.recipe ~= "" and recipeQuery(filters.recipe)
    for _, member in ipairs(members or {}) do
        if
            (not presence or member.presence == presence)
            and (not filters.class or member.className == filters.class)
            and (not filters.rank or member.rankOrder == filters.rank)
            and (not bounded or (member.level and member.level >= minimum and member.level <= maximum))
            and (not filters.artisans or filters.artisans(member.guid))
            and member.nameKey:find(filters.name, 1, true)
        then
            local profile = byProfile and profileFor(member.guid) or nil
            if
                (not filters.profession or matchesProfession(profile, filters.profession))
                and (not filters.role or Directory.hasRole(profile, filters.role))
                and (not wantedRecipe or matchesRecipe(profile, wantedRecipe))
            then
                rows[#rows + 1] = member
            end
        end
    end
    sortMembers(rows, filters.sort, filters.descending)
    return rows, nil, active
end
