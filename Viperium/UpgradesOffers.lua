local _, addon = ...
-- What the artisans of the guild can craft that improves the player, and
-- whether an order for it still makes sense.
local Service = addon.Upgrades

--- Whether a recipe always gives the same number of an item anybody can use.
function Service.eligibleRecipe(entry)
    local output = entry.output
    return output
        and output.item
        and output.minimum
        and output.minimum > 0
        and output.minimum == output.maximum
        and output.requirementsKnown
        and (not output.requirements or #output.requirements == 0)
end

local eligibleRecipe = Service.eligibleRecipe

-- `manual`, for a Per me profile chosen by hand, gives that profile's
-- loadout, the measure (the scan's memo) and the test of a positive estimate.
function Service:offerRows(step, cacheOnly, manual)
    local core = self.core
    if not core:verified() then
        return {}, 0
    end
    local loadout
    if manual then
        loadout = manual.loadout
    else
        loadout = self:loadoutBoth(core.roster.members[core.character])
    end
    local measure = manual and manual.measure
        or function(input, held)
            return self:measureBoth(input, held)
        end
    local accept = manual and manual.accept or addon.Upgrade.isRecommendation
    local rows, compared, pending = {}, {}, 0
    if loadout then
        for _, member in ipairs(core:visibleMembers() or {}) do
            if member.guid ~= core.character and core.crafting:isArtisan(member.guid) then
                local profile = core.profiles:memberProfile(member.guid)
                if
                    not cacheOnly
                    and (not profile or core.profiles.stale[member.guid])
                    and member.presence ~= "memberStatusOffline"
                then
                    core.profiles:requestMemberProfile(member.guid, true)
                    pending = pending + 1
                end
                for profession, group in pairs(profile and profile.recipes or {}) do
                    for recipe, entry in pairs(group.values) do
                        if step then
                            step()
                        end
                        if
                            eligibleRecipe(entry)
                            and core.crafting:eligible(member.guid, {
                                recipe = recipe,
                                profession = profession,
                                item = entry.output.item,
                            }, profile)
                        then
                            local key = tostring(entry.output.item)
                            if compared[key] == nil then
                                local result, reason = measure(key, loadout)
                                compared[key] = result or false
                                if reason == "upgradeLoading" then
                                    pending = pending + 1
                                end
                            end
                            local comparison = compared[key]
                            if accept(comparison) and comparison.item.transferable == true then
                                rows[#rows + 1] = {
                                    guid = member.guid,
                                    member = member.target,
                                    item = entry.output.item,
                                    profession = profession,
                                    recipe = recipe,
                                    comparison = comparison,
                                    name = entry.name,
                                    output = entry.output,
                                }
                            end
                        end
                    end
                end
            end
        end
    end
    rows = addon.sortRows(rows, function(a, b)
        if a.comparison.metric ~= b.comparison.metric then
            return not a.comparison.metric
        end
        if a.comparison.delta ~= b.comparison.delta then
            return a.comparison.delta > b.comparison.delta
        end
        if a.item ~= b.item then
            return a.item < b.item
        end
        if a.guid ~= b.guid then
            return a.guid < b.guid
        end
        return a.recipe < b.recipe
    end, step ~= nil)
    return rows, pending
end

function Service:offers()
    self.budget = 8
    local rows, pending = self:offerRows()
    self.budget = nil
    return rows, pending
end

function Service:offersChunk(scan, cacheOnly)
    if
        not scan
        or scan.revision ~= self.revision
        or scan.bagRevision ~= self.bagRevision
        or scan.cacheOnly ~= cacheOnly
        or scan.owner ~= self.core.character
    then
        local worker = coroutine.create(function()
            local count = 0
            return self:offerRows(function()
                count = count + 1
                if count > 64 then
                    count = 1
                    coroutine.yield()
                end
            end, cacheOnly)
        end)
        scan = {
            worker = worker,
            revision = self.revision,
            bagRevision = self.bagRevision,
            cacheOnly = cacheOnly,
            owner = self.core.character,
        }
    end
    self.budget = 8
    local ok, rows, pending = coroutine.resume(scan.worker)
    self.budget = nil
    if not ok then
        if addon.DebugLog then
            addon.DebugLog.capture(rows, true)
        end
        return nil, {}, 0
    elseif coroutine.status(scan.worker) == "dead" then
        if
            scan.revision ~= self.revision
            or scan.bagRevision ~= self.bagRevision
            or scan.owner ~= self.core.character
        then
            return scan
        end
        return nil, rows, pending
    end
    return scan
end

local function orderEligible(service, row)
    if not service.core:verified() then
        return false
    end
    local artisan = service.core.crafting
    local profile = service.core.profiles:memberProfile(row.guid)
    local group = profile and profile.recipes and profile.recipes[row.profession]
    local entry = group and group.values[row.recipe]
    return entry and eligibleRecipe(entry) and artisan:eligible(row.guid, row, profile)
end

-- Advisory button state only. It must not sample a new scoring snapshot.
-- Order actions still use canOrder, including its original fresh comparison.
function Service:canPresentOrder(row, result)
    return result
        and result.contractVersion == 1
        and not result.simulation
        and result.item.id == row.item
        and orderEligible(self, row)
        and addon.Upgrade.isRecommendation(result)
        and result.item.transferable == true
end

function Service:canOrder(row)
    if not orderEligible(self, row) then
        return false
    end
    local result = self:compare(tostring(row.item), nil, nil, true)
    return addon.Upgrade.isRecommendation(result) and result.item.transferable == true
end
