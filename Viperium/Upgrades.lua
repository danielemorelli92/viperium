local _, addon = ...
local Upgrade, Reader, Bag = addon.Upgrade, addon.UpgradeReader, addon.BagUpgrade
local Service = {}
Service.__index = Service
addon.Upgrades = Service

-- Item metadata cache: two generations, so a full young generation retires
-- only the entries that were not used since the previous turnover.
local cacheGeneration = 256
-- Item data requests allowed per second when a caller sets no pass budget.
local requestRate = 8
-- Item arrivals are folded into one revision change per interval.
local arrivalInterval = 1

function Service.new(core)
    return setmetatable({
        core = core,
        items = {},
        requests = {},
        revision = 0,
        weightsVersion = Upgrade.version,
        olderItems = {},
        crafted = {},
        craftGUIDs = {},
        craftOrder = {},
        waitingCrafts = {},
        recipientResults = {},
        recipeUpgradeQueue = {},
        recipeUpgradeSeen = {},
        recipeUpgradeOrder = {},
    }, Service)
end

function Service:dirty(loadout)
    self.revision = self.revision + 1
    if loadout then
        self.loadoutRevision = (self.loadoutRevision or 0) + 1
    end
end

function Service:bagChanged()
    self.bagRevision = (self.bagRevision or 0) + 1
end

function Service:invalidateEligibility()
    self.items, self.olderItems, self.cachedCount = {}, {}, 0
    self:dirty(true)
end

-- Comparisons are cached only through revisions. A different weights version
-- invalidates every scan and dependent activity recommendation.
function Service:checkVersion()
    if self.weightsVersion ~= Upgrade.version then
        self.weightsVersion = Upgrade.version
        self:dirty(true)
        if self.core.activities then
            self.core.activities:invalidate()
        end
    end
end

function Service:remember(query, item)
    if (self.cachedCount or 0) >= cacheGeneration then
        self.olderItems, self.items, self.cachedCount = self.items, {}, 0
    end
    self.items[query] = item
    self.cachedCount = (self.cachedCount or 0) + 1
end

function Service:requestAllowed(now)
    if self.budget then
        return self.budget > 0
    end
    local window = self.requestWindow
    if not window or now >= window.at + 1 or now < window.at then
        window = { at = now, count = 0 }
        self.requestWindow = window
    end
    return window.count < requestRate
end

function Service:spendRequest()
    if self.budget then
        self.budget = self.budget - 1
    elseif self.requestWindow then
        self.requestWindow.count = self.requestWindow.count + 1
    end
end

function Service:resolve(query, request)
    if addon.Profile.id(query) then
        query = tostring(query)
    end
    local cached = self.items[query]
    if cached then
        return cached
    end
    cached = self.olderItems and self.olderItems[query]
    if cached then
        self.olderItems[query] = nil
        self:remember(query, cached)
        return cached
    end
    local item, errorKey, id = Reader.item(self.core.platform, query)
    if item then
        self:remember(query, item)
    elseif request and id then
        local platform = self.core.platform
        local now = platform:time()
        if now and now >= (self.requests[id] or 0) and self:requestAllowed(now) then
            local items = platform.api.C_Item
            if items then
                self.requests[id] = now + 20
                self:spendRequest()
                platform:read(items.RequestLoadItemDataByID, id)
            end
        end
    end
    return item, errorKey
end

function Service:itemChanged(id)
    if self.requests[id] then
        self.requests[id] = nil
        self.arrived = true
    end
    if self.core:verified() then
        local now = self.core.platform:serverTime()
        local ready = {}
        for guid, job in pairs(self.waitingCrafts) do
            if not now or now > job.at + 30 then
                self.waitingCrafts[guid] = nil
            elseif job.id == id then
                self.waitingCrafts[guid] = nil
                ready[guid] = job
            end
        end
        for guid, job in pairs(ready) do
            self:keepCraft(guid, job)
        end
    end
end

function Service:loadout(member, mode)
    self:checkVersion()
    local core = self.core
    local profile = core.profiles:memberProfile(member.guid)
    local own = member.guid == core.character
    if not profile or not profile.equipment then
        return own and { own = true, level = member.level } or nil
    end
    local equipment, slotTimes, pending = {}, {}, false
    for _, slot in ipairs(addon.Profile.slots) do
        local row = profile.equipment[slot]
        if row then
            slotTimes[slot] = row.observedAt
        end
        if row and row.id == false then
            equipment[slot] = false
        elseif row and row.link then
            local item, issue = self:resolve(row.link, true)
            if item then
                local copy = {}
                for key, value in pairs(item) do
                    copy[key] = value
                end
                copy.observedAt = row.observedAt
                equipment[slot] = copy
            elseif issue == "upgradeLoading" then
                pending = true
            end
        end
    end
    local primary = own and Reader.primary(core.platform)
    local off = equipment.SecondaryHandSlot
    local dual = off and off.weapon
    if own then
        dual = core.platform:read(core.platform.api.CanDualWield) == true
    end
    local context = Upgrade.context(member, profile, primary, dual, mode)
    if context then
        if own then
            if self.ratingLevel ~= member.level or not self.ratingFactors then
                self.ratingLevel = member.level
                self.ratingFactors = Reader.ratingFactors(core.platform)
            end
            -- Only the player's own hit and expertise are readable; other
            -- members keep uncapped values and a partial mark.
            Upgrade.applyCombatState(context, Reader.combatState(core.platform), self.ratingFactors)
        end
        if own and context.percentWeights then
            context.ratingFactors = {}
            for stat, weight in pairs(context.percentWeights) do
                local factor = self.ratingFactors[stat]
                if factor then
                    context.ratingFactors[stat] = factor
                    context.weights[stat] = factor * weight
                end
            end
        end
        context.slotTimes = slotTimes
        local referenceAt = self.core.platform:serverTime()
        if member.presence == "memberStatusOffline" then
            referenceAt = profile.lastLogoutAt
        end
        return {
            equipment = equipment,
            context = context,
            own = own,
            referenceAt = referenceAt,
            level = member.level,
            pending = pending,
        }
    end
    return own and { own = true, level = member.level } or nil
end

function Service:measure(input, loadout, manual)
    if not loadout then
        return nil, "upgradeNoEquipment"
    end
    local item, problem = self:resolve(input, true)
    if not item then
        return nil, problem
    end
    local platform = self.core.platform
    if item.bagKind then
        if not loadout.own then
            return nil, "upgradeBagLocal"
        end
        if not Reader.player(platform, item) then
            return nil, "upgradeIneligible", item
        end
        local comparison, reason = Bag.compare(platform, item, loadout.level)
        if comparison then
            local bag = comparison.bag
            comparison.previous = bag.name and { bag.name } or not bag.id and {} or nil
        end
        return comparison, reason, item
    end
    if not loadout.context then
        return nil, "upgradeNoEquipment", item
    end
    local preferred, lighter = Upgrade.recommendsArmor(item, loadout.context)
    if not manual and not preferred then
        return nil, "upgradeArmorMismatch", item
    end
    local candidate = {}
    for key, value in pairs(item) do
        candidate[key] = value
    end
    if loadout.own then
        candidate.eligible = Reader.player(platform, candidate)
    else
        candidate.eligible = Reader.member(platform, candidate, loadout.equipment, loadout.context)
    end
    if not candidate.eligible then
        return nil, "upgradeIneligible", candidate
    end
    local result = Upgrade.compare(candidate, loadout.equipment, loadout.context)
    if not result then
        return nil, "upgradeNotComparable", candidate
    end
    result.outsideArmorPreference = not preferred
    result.lighterArmor = lighter
    result.version = Upgrade.version
    result.previous = {}
    for _, slot in ipairs(result.replace) do
        local equipped = result.equipped[slot]
        if equipped and equipped.name then
            result.previous[#result.previous + 1] = equipped.name
        end
    end
    result.sets = Upgrade.setChanges(result, loadout.equipment)
    result.temporary = {}
    if loadout.own then
        for _, slot in ipairs(result.replace) do
            if result.equipped[slot] and Reader.temporary(platform, slot) then
                result.temporary[slot] = true
                result.partial = true
            end
        end
    end
    if result.observedAt and loadout.referenceAt and result.observedAt <= loadout.referenceAt then
        result.observationAge = loadout.referenceAt - result.observedAt
    end
    if result.observationAge == nil or result.observationAge > 86400 then
        result.partial = true
    end
    return result, "upgradeNotComparable", candidate
end

function Service:compare(input, guid, mode, recommended)
    local core = self.core
    if not core:verified() then
        return nil, "unavailable"
    end
    local member = core.roster.members[guid or core.character]
    if not member then
        return nil, "upgradeNoEquipment"
    end
    return self:measure(input, self:loadout(member, mode), not recommended)
end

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

function Service:offerRows(step, cacheOnly)
    local core = self.core
    if not core:verified() then
        return {}, 0
    end
    local loadout = self:loadout(core.roster.members[core.character])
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
                                local result, reason = self:measure(key, loadout)
                                compared[key] = result or false
                                if reason == "upgradeLoading" then
                                    pending = pending + 1
                                end
                            end
                            local comparison = compared[key]
                            if comparison and comparison.delta > 0 and comparison.item.transferable then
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
        return nil, rows, pending
    end
    return scan
end

function Service:canOrder(row)
    if not self.core:verified() then
        return false
    end
    local artisan = self.core.crafting
    local profile = self.core.profiles:memberProfile(row.guid)
    local group = profile and profile.recipes and profile.recipes[row.profession]
    local entry = group and group.values[row.recipe]
    if not entry or not eligibleRecipe(entry) or not artisan:eligible(row.guid, row, profile) then
        return false
    end
    local result = self:compare(tostring(row.item), nil, nil, true)
    return result and result.delta > 0 and result.item.transferable
end

function Service:recordCraft(data)
    local core = self.core
    if type(data) ~= "table" or not core:verified() or not core.profiles.recipePaneOpen then
        return
    end
    local platform, trades = core.platform, core.platform.api.C_TradeSkillUI
    if
        not trades
        or platform:read(trades.IsTradeSkillLinked) ~= false
        or platform:read(trades.IsTradeSkillGuild) ~= false
        or platform:read(trades.IsTradeSkillGuildMember) ~= false
        or platform:read(trades.IsNPCCrafting) ~= false
    then
        return
    end
    local id, link, guid =
        platform:plain(data.itemID), platform:plain(data.hyperlink), platform:plain(data.itemGUID)
    local item, variant = addon.Order.item(link)
    local now = platform:serverTime()
    if
        not now
        or not variant
        or item ~= id
        or platform:plain(data.isEnchant) ~= false
        or not addon.Profile.validText(guid, 64)
        or self.craftGUIDs[guid]
    then
        return
    end
    local quantity = platform:plain(data.quantity)
    if addon.isInteger(quantity, 1, addon.Order.maxQuantity) then
        addon.OrderReadiness.record(core.crafting, guid, id, variant, quantity, now)
    end
    local info = platform:read(trades.GetBaseProfessionInfo)
    local profession = type(info) == "table" and addon.Profile.id(platform:plain(info.professionID))
    local profile = core.profiles:localProfile(core.character)
    if
        not profession
        or not core.crafting:registered(core.character, profession)
        or not addon.Order.offerMatches(profile and profile.recipes and profile.recipes[profession], 0, id)
    then
        return
    end
    self:keepCraft(guid, { id = id, link = link, at = now })
end

function Service:keepCraft(guid, craft)
    local core = self.core
    local now = core.platform:serverTime()
    if not now or self.craftGUIDs[guid] then
        return
    end
    for _, order in ipairs(core.crafting:list()) do
        if order.assignee == core.character and order.item == craft.id and addon.Order.open(order, now) then
            return
        end
    end
    local craftedItem, reason = self:resolve(craft.link, true)
    if not craftedItem and reason == "upgradeLoading" then
        local size = 0
        for known, pending in pairs(self.waitingCrafts) do
            if now > pending.at + 30 then
                self.waitingCrafts[known] = nil
            else
                size = size + 1
            end
        end
        if size < 12 and now <= craft.at + 30 then
            self.waitingCrafts[guid] = craft
        end
        return
    end
    if not craftedItem or not craftedItem.transferable or craftedItem.bagKind then
        return
    end
    if #self.craftOrder >= 64 then
        self.craftGUIDs[table.remove(self.craftOrder, 1)] = nil
    end
    self.craftGUIDs[guid] = true
    self.craftOrder[#self.craftOrder + 1] = guid
    for _, record in ipairs(self.crafted) do
        if record.link == craft.link then
            record.at = now
            return
        end
    end
    if #self.crafted >= 12 then
        local removed = table.remove(self.crafted, 1)
        self.recipientResults[removed.link] = nil
    end
    self.crafted[#self.crafted + 1] = craft
    self:dirty()
end

function Service:recipientRows(input, step)
    local core = self.core
    if not core:verified() then
        return {}
    end
    local rows = {}
    local item = self:resolve(input, true)
    if item and item.transferable and not item.bagKind then
        for _, member in ipairs(core:visibleMembers() or {}) do
            if member.guid ~= core.character then
                if step then
                    step()
                end
                local result = self:measure(input, self:loadout(member))
                if result and result.delta > 0 and result.observedAt then
                    rows[#rows + 1] = { guid = member.guid, member = member.target, comparison = result }
                end
            end
        end
    end
    return Upgrade.rankRecipients(rows)
end

function Service:recipients(input)
    self.budget = 8
    local rows = self:recipientRows(input)
    self.budget = nil
    return rows
end

function Service:recipientStatus(input)
    local result = self.recipientResults[input]
    return result and result.rows or {}, not result or result.revision ~= self.revision
end

-- Applies item arrivals as one revision change, at most once per interval.
function Service:flushArrivals(now)
    if self.arrived and now >= (self.nextArrivalAt or 0) then
        self.arrived, self.nextArrivalAt = nil, now + arrivalInterval
        self:dirty()
    end
end

function Service:tick(now)
    self:checkVersion()
    self:flushArrivals(now)
    addon.UpgradeRecipeNotice.tick(self, now)
    if now < (self.nextRecipientsAt or 0) or #self.crafted == 0 then
        return
    end
    self.nextRecipientsAt = now + 0.5
    local scan = self.recipientScan
    if scan and self.recipientResults[scan.craft.link] ~= scan.result then
        self.recipientScan, scan = nil, nil
    end
    if not scan then
        local count = #self.crafted
        for offset = 0, count - 1 do
            local index = ((self.recipientCursor or 0) + offset) % count + 1
            local craft = self.crafted[index]
            local result = self.recipientResults[craft.link]
            if not result or result.revision ~= self.revision then
                local worker = coroutine.create(function()
                    local remaining = 4
                    return self:recipientRows(craft.link, function()
                        if remaining == 0 then
                            remaining = 4
                            coroutine.yield()
                        end
                        remaining = remaining - 1
                    end)
                end)
                result = result or { rows = {} }
                scan = { craft = craft, worker = worker, result = result, revision = self.revision }
                self.recipientResults[craft.link], self.recipientScan = result, scan
                self.recipientCursor = index
                break
            end
        end
    end
    if not scan then
        return
    end
    self.budget = 8
    local ok, rows = coroutine.resume(scan.worker)
    self.budget = nil
    if not ok or coroutine.status(scan.worker) == "dead" then
        self.recipientScan = nil
        scan.result.revision = scan.revision
        if not ok then
            if addon.DebugLog then
                addon.DebugLog.capture(rows, true)
            end
            return
        end
        if scan.revision ~= self.revision then
            return
        end
        scan.result.rows = rows
        if #rows > 0 and not scan.craft.notified then
            scan.craft.notified = true
            self.core:notify("noticeCraftOpportunity", true, nil, scan.craft.link)
        end
    end
end
