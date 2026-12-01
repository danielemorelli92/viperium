local _, addon = ...
local Order = addon.Order
local Catalog = {}
addon.CraftCatalog = Catalog

function Catalog.search(self, query, guid, step)
    local core = self.core
    query = addon.trim(query)
    if query == "" and not guid then
        return {}
    end
    local item = Order.item(query)
    query = addon.asciiLower(query)
    local rows, pending = {}, 0
    for _, member in ipairs(core:visibleMembers() or {}) do
        if not guid or guid == member.guid then
            local profile = core.profiles:memberProfile(member.guid)
            if
                (not profile or core.profiles.stale[member.guid])
                and member.guid ~= core.character
                and member.presence ~= "memberStatusOffline"
                and core.sync
                and core.sync.peers[member.guid]
            then
                pending = pending + 1
                core.profiles:requestMemberProfile(member.guid, true)
            end
            for profession, group in pairs(profile and profile.recipes or {}) do
                local groupMatches = not item and addon.asciiLower(group.name):find(query, 1, true)
                local registered = self:registered(member.guid, profession)
                for recipe, entry in pairs(group.values) do
                    if step then
                        step()
                    end
                    local output = entry.output and entry.output.item
                    local matches = item and (item == recipe or item == output or item == profession)
                        or not item
                            and (groupMatches or addon.asciiLower(entry.name):find(query, 1, true))
                    if matches then
                        rows[#rows + 1] = {
                            guid = member.guid,
                            member = member.target,
                            profession = profession,
                            professionName = group.name,
                            recipe = recipe,
                            item = output,
                            output = entry.output,
                            name = entry.name,
                            observedAt = entry.observedAt,
                            registered = registered,
                        }
                    end
                end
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
    return rows, pending
end

function Catalog.start(service, query, guid)
    return coroutine.create(function()
        local remaining = 512
        return Catalog.search(service, query, guid, function()
            if remaining == 0 then
                remaining = 512
                coroutine.yield()
            end
            remaining = remaining - 1
        end)
    end)
end
