local _, addon = ...
local Order = addon.Order
local Catalog = {}
addon.CraftCatalog = Catalog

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
    local scoredA = (a.output.materials and 1 or 0) + (a.output.requirementsKnown and 1 or 0)
    local scoredB = (b.output.materials and 1 or 0) + (b.output.requirementsKnown and 1 or 0)
    if scoredA ~= scoredB then
        return scoredA > scoredB
    end
    return (a.observedAt or 0) > (b.observedAt or 0)
end

--- options.combine gives one row for each recipe with its `makers`, without the
--- player's own unless options.own.
function Catalog.search(self, query, guid, step, options)
    local core = self.core
    local Names = addon.NameCatalog
    local filter = options and options.profession
    local combine = options and options.combine
    local others = combine and not options.own
    query = addon.trim(query)
    local item = Order.item(query)
    if not item and query ~= "" and core.platform then
        local api = core.platform.api.C_Item
        item = api and core.platform:read(api.GetItemIDForItemInfo, query)
    end
    query = Names.key(query)
    local rows, pending, professions, duplicates = {}, 0, {}, {}
    for _, member in ipairs(core:visibleMembers() or {}) do
        if
            (not guid or guid == member.guid)
            and (not others or member.guid ~= core.character)
            and self:isArtisan(member.guid)
        then
            local profile = core.profiles:memberProfile(member.guid)
            local incomplete = not profile
                or not profile.professions
                or not profile.recipes
                or core.profiles.stale[member.guid]
            local groupName = Names.key(member.target)
            for profession, group in pairs(profile and profile.recipes or {}) do
                if self:registered(member.guid, profession) and knownProfession(profile, profession) then
                    local groupMatches = query == ""
                        or Names.key(group.name):find(query, 1, true)
                        or groupName:find(query, 1, true)
                    for recipe, entry in pairs(group.values) do
                        if step then
                            step()
                        end
                        local output = entry.output and entry.output.item
                        local service = not addon.Profile.id(output)
                            and Order.serviceRecipe(entry, profession)
                        if addon.Profile.id(output) or service then
                            professions[profession] = professions[profession] or group.name
                            if
                                (not filter or filter == profession)
                                and (
                                    (output and item == output)
                                    or item == recipe
                                    or groupMatches
                                    or addon.GameNames
                                        .searchKey(addon.GameNames.recipe(entry.name), entry.name)
                                        :find(query, 1, true)
                                )
                            then
                                local row = {
                                    guid = member.guid,
                                    member = member.target,
                                    profession = profession,
                                    professionName = group.name,
                                    recipe = recipe,
                                    item = output,
                                    output = entry.output,
                                    name = entry.name,
                                    observedAt = entry.observedAt,
                                    registered = true,
                                    service = service or nil,
                                }
                                if combine then
                                    local key = profession .. "/" .. recipe .. "/" .. (output or "service")
                                    local index = duplicates[key]
                                    local previous = index and rows[index]
                                    row.count = previous and previous.count + 1 or 1
                                    row.makers = previous and previous.makers or {}
                                    row.makers[row.count] = { guid = member.guid, name = member.target }
                                    if not previous then
                                        index = #rows + 1
                                        duplicates[key] = index
                                        rows[index] = row
                                    elseif betterSource(row, previous, core.character) then
                                        rows[index] = row
                                    else
                                        previous.count = row.count
                                    end
                                else
                                    rows[#rows + 1] = row
                                end
                            end
                        end
                    end
                end
            end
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
    rows = addon.sortRows(rows, function(a, b)
        if a.name ~= b.name then
            return a.name < b.name
        end
        if a.member ~= b.member then
            return a.member < b.member
        end
        return a.recipe < b.recipe
    end, step ~= nil)
    return rows, pending, professions
end

function Catalog.start(service, query, guid, options)
    return coroutine.create(function()
        local remaining = 256
        return Catalog.search(service, query, guid, function()
            if remaining == 0 then
                remaining = 256
                coroutine.yield()
            end
            remaining = remaining - 1
        end, options)
    end)
end
