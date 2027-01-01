local _, addon = ...
-- What the artisans of the guild can make: one row for each recipe, with its
-- `makers`. The profiles are read once, a slice at a time; a search only picks
-- among the rows.
local Order = addon.Order
local Catalog = {}
addon.CraftCatalog = Catalog

-- NameCatalog is loaded later.
local function searchable(text)
    return addon.NameCatalog.key(text)
end

local function knownProfession(profile, profession)
    for _, skill in ipairs(profile and profile.professions and profile.professions.values or {}) do
        if skill.id == profession then
            return true
        end
    end
    return false
end

-- The recipe of another artisan first: nobody orders from themselves.
local function betterSource(a, b, own)
    if (a.guid == own) ~= (b.guid == own) then
        return b.guid == own
    end
    local left, right = a.entry.output, b.entry.output
    local scoredA = (left.materials and 1 or 0) + (left.requirementsKnown and 1 or 0)
    local scoredB = (right.materials and 1 or 0) + (right.requirementsKnown and 1 or 0)
    if scoredA ~= scoredB then
        return scoredA > scoredB
    end
    return (a.entry.observedAt or 0) > (b.entry.observedAt or 0)
end

-- What a row says of its recipe comes from the maker who knows most of it.
local function describe(row, own)
    local best = row.makers[1]
    for index = 2, #row.makers do
        if betterSource(row.makers[index], best, own) then
            best = row.makers[index]
        end
    end
    row.guid, row.member = best.guid, best.name
    row.name, row.output, row.observedAt = best.entry.name, best.entry.output, best.entry.observedAt
    return row
end

local function byName(a, b)
    if a.name ~= b.name then
        return a.name < b.name
    end
    if a.member ~= b.member then
        return a.member < b.member
    end
    return a.recipe < b.recipe
end

-- Adds the recipes of one artisan to `rows`, found again by `known`.
local function addRecipes(service, member, profile, rows, known, step)
    for profession, group in pairs(profile and profile.recipes or {}) do
        if service:registered(member.guid, profession) and knownProfession(profile, profession) then
            for recipe, entry in pairs(group.values) do
                step()
                local item = entry.output and addon.Profile.id(entry.output.item)
                local isService = not item and Order.serviceRecipe(entry, profession)
                if item or isService then
                    local key = profession .. "/" .. recipe .. "/" .. (item or "service")
                    local row = known[key]
                    if not row then
                        row = {
                            profession = profession,
                            professionName = group.name,
                            recipe = recipe,
                            item = item,
                            service = isService or nil,
                            makers = {},
                        }
                        known[key], rows[#rows + 1] = row, row
                    end
                    row.makers[#row.makers + 1] = { guid = member.guid, name = member.target, entry = entry }
                end
            end
        end
    end
end

local function nothing() end

--- The recipes of every artisan of the guild, or of `guid` alone, by name, and
--- how many profiles are still on their way: they are asked for here. `step` is
--- called at each recipe, for who reads a slice at a time.
function Catalog.read(service, guid, step)
    local core = service.core
    local rows, known, pending = {}, {}, 0
    for _, member in ipairs(core:visibleMembers() or {}) do
        if (not guid or guid == member.guid) and service:isArtisan(member.guid) then
            local profile = core.profiles:memberProfile(member.guid)
            addRecipes(service, member, profile, rows, known, step or nothing)
            local incomplete = not profile
                or not profile.professions
                or not profile.recipes
                or core.profiles.stale[member.guid]
            if
                incomplete
                and member.guid ~= core.character
                and member.presence ~= "memberStatusOffline"
                and core.sync
                and core.sync.peers[member.guid]
            then
                pending = pending + 1
                core.profiles:requestMemberProfile(member.guid, true)
            end
        end
    end
    for _, row in ipairs(rows) do
        (step or nothing)()
        describe(row, core.character)
        -- What a search finds the row by, next to its makers.
        row.words = addon.GameNames.searchKey(addon.GameNames.recipe(row.name), row.name)
            .. "\n"
            .. addon.GameNames.searchKey(addon.GameNames.profession(row.professionName), row.professionName)
    end
    return addon.sortRows(rows, byName, step ~= nil), pending
end

--- The same as a coroutine, which stops every 256 recipes.
function Catalog.start(service, guid)
    return coroutine.create(function()
        local remaining = 256
        return Catalog.read(service, guid, function()
            if remaining == 0 then
                remaining = 256
                coroutine.yield()
            end
            remaining = remaining - 1
        end)
    end)
end

-- The same recipe with only these makers.
local function withMakers(row, makers, own)
    return describe({
        profession = row.profession,
        professionName = row.professionName,
        recipe = row.recipe,
        item = row.item,
        service = row.service,
        words = row.words,
        makers = makers,
    }, own)
end

-- The item that a search names: its number, its link or its whole name.
local function itemOf(core, query)
    local item = Order.item(query)
    if not item and core.platform then
        local api = core.platform.api.C_Item
        item = api and core.platform:read(api.GetItemIDForItemInfo, query)
    end
    return item
end

--- The rows that answer a search: by recipe, profession, item or number. By the
--- name of an artisan they are the recipes of that one.
function Catalog.filter(service, rows, query)
    query = addon.trim(query)
    if query == "" then
        return rows
    end
    local core = service.core
    local item, key = itemOf(core, query), searchable(query)
    local found, named = {}, {}
    local function answers(maker)
        if named[maker.guid] == nil then
            named[maker.guid] = searchable(maker.name):find(key, 1, true) ~= nil
        end
        return named[maker.guid]
    end
    for _, row in ipairs(rows) do
        if item and (row.item == item or row.recipe == item) or row.words:find(key, 1, true) then
            found[#found + 1] = row
        else
            local makers
            for _, maker in ipairs(row.makers) do
                if answers(maker) then
                    makers = makers or {}
                    makers[#makers + 1] = maker
                end
            end
            if makers and #makers == #row.makers then
                found[#found + 1] = row
            elseif makers then
                found[#found + 1] = withMakers(row, makers, core.character)
            end
        end
    end
    return found
end
