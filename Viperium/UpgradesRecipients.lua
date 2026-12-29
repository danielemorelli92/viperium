local _, addon = ...
-- Who gains from what the player crafts: the last pieces made in this session,
-- and the members each one helps, read a few at a time.
local Upgrade = addon.Upgrade
local Service = addon.Upgrades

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
    local rows, contexts = {}, {}
    local item = self:resolve(input, true)
    if not item then
        return {}, true
    end
    local _, variant = addon.Order.item(input)
    if item.transferable and not item.bagKind then
        for _, member in ipairs(core:visibleMembers() or {}) do
            if member.guid ~= core.character then
                if step then
                    step()
                end
                local loadout = self:loadout(member)
                local result = self:measure(input, loadout)
                local _, observed = addon.Order.item(result and result.item and result.item.link)
                if
                    addon.Upgrade.isRecommendation(result)
                    and result.observedAt
                    and (not variant or observed == variant)
                then
                    rows[#rows + 1] = { guid = member.guid, member = member.target, comparison = result }
                    contexts[member.guid] = loadout and loadout.context
                end
            end
        end
    end
    return Upgrade.rankRecipients(rows, contexts, core.platform:serverTime())
end

function Service:recipients(input)
    self.budget = 8
    local rows = self:recipientRows(input)
    self.budget = nil
    return rows
end

-- Snapshot validity is independent of the ranking policy. A bounded lifetime
-- also retires observations that age without a profile or roster event.
function Service:recipientIdentity(snapshot, input)
    local core = self.core
    return snapshot
        and core:verified()
        and snapshot.owner == core.character
        and snapshot.roster == core.roster
        and snapshot.revision == self.revision
        and snapshot.input == input
end

function Service:recipientCurrent(snapshot, input)
    return self:recipientIdentity(snapshot, input)
        and snapshot.untilAt ~= nil
        and (self.core.platform:time() or 0) < snapshot.untilAt
end

-- Only the visible view renews this single, short-lived request.
function Service:requestRecipients(input)
    if not input then
        self.recipientRequest = nil
        return
    end
    local request = self.recipientRequest or {}
    request.input, request.untilAt = input, (self.core.platform:time() or 0) + 1
    self.recipientRequest = request
end

function Service:recipientDue(craft, now, visible)
    local result = self.recipientResults[craft.link]
    local retry = result and result.retry
    if self:recipientIdentity(retry, craft.link) and (retry.count >= 3 or now < retry.after) then
        return false
    end
    -- A reading on screen is made again just before it expires, by the time the
    -- last one took: the new rows replace the old ones and the page is never empty.
    return not self:recipientIdentity(result, craft.link)
        or (visible and now + (result.took or 0) + 1 >= (result.untilAt or 0))
end

function Service:recipientStatus(input)
    local result = self.recipientResults[input]
    if self:recipientCurrent(result, input) then
        return result.rows, false
    end
    return {}, true
end

function Service:recipientComparison(input, entry)
    local _, variant = addon.Order.item(input)
    if not variant or not entry then
        return nil
    end
    local rows, pending = self:recipientStatus(input)
    if not pending then
        local visible = false
        for _, member in ipairs(self.core:visibleMembers() or {}) do
            if member.guid == entry.guid then
                visible = true
                break
            end
        end
        if not visible or not self:recipientCurrent(self.recipientResults[input], input) then
            return nil
        end
        for _, row in ipairs(rows) do
            if row.guid == entry.guid then
                local result = row.comparison
                local _, observed = addon.Order.item(result.item and result.item.link)
                if observed == variant and row.rankAge and row.rankAge <= 86400 and row.rankAge >= 0 then
                    return result
                end
                return nil
            end
        end
    end
end

-- Whether a reading still is for this character, this roster and the rows that
-- the pages show.
local function usable(service, scan)
    return scan
        and scan.owner == service.core.character
        and scan.roster == service.core.roster
        and service.recipientResults[scan.input] == scan.result
end

-- Reads the members for one crafted piece, four at a time. `foreground`: for
-- the piece on screen.
local function startScan(service, craft, now, foreground)
    local input = craft.link
    local result = service.recipientResults[input] or { rows = {} }
    service.recipientResults[input] = result
    return {
        craft = craft,
        startedAt = now,
        worker = coroutine.create(function()
            local remaining = 4
            return service:recipientRows(input, function()
                if remaining == 0 then
                    remaining = 4
                    coroutine.yield()
                end
                remaining = remaining - 1
            end)
        end),
        result = result,
        revision = service.revision,
        owner = service.core.character,
        roster = service.core.roster,
        input = input,
        foreground = foreground,
    }
end

-- Starts the reading of the next crafted piece that needs one, in turn.
local function startNext(service, now)
    local count = #service.crafted
    for offset = 0, count - 1 do
        local index = ((service.recipientCursor or 0) + offset) % count + 1
        local craft = service.crafted[index]
        if service:recipientDue(craft, now, false) then
            service.recipientCursor = index
            return startScan(service, craft, now, false)
        end
    end
end

-- The reading to go on with: the piece on screen first (`visible`, its link),
-- then the reading it interrupted (parked), then the pieces left.
local function chooseScan(service, now, visible)
    local scan, parked = service.recipientScan, service.recipientParked
    if not usable(service, scan) then
        scan = nil
    end
    if not usable(service, parked) or parked.revision ~= service.revision then
        parked = nil
    end
    -- Stop TTL-only work as soon as its request disappears. Background work
    -- may still be necessary for a new craft or a changed revision.
    if scan and scan.foreground and scan.input ~= visible then
        if service:recipientIdentity(scan.result, scan.input) then
            scan = nil
        else
            scan.foreground = false
        end
    end
    if visible and (not scan or scan.input ~= visible) then
        for _, craft in ipairs(service.crafted) do
            if craft.link == visible and service:recipientDue(craft, now, true) then
                if parked and parked.input == visible then
                    scan, parked = parked, scan
                    scan.foreground = true
                else
                    if scan and not scan.foreground then
                        parked = scan
                    end
                    scan = startScan(service, craft, now, true)
                end
                break
            end
        end
    end
    if not scan then
        scan, parked = parked, nil
    end
    return scan or startNext(service, now), parked
end

-- A reading that failed, or found the item still loading, is made again in two
-- seconds, three times at most.
local function retryScan(service, scan, now)
    local retry = scan.result.retry
    scan.result.retry = {
        owner = scan.owner,
        roster = scan.roster,
        revision = scan.revision,
        input = scan.input,
        count = (service:recipientIdentity(retry, scan.input) and retry.count or 0) + 1,
        after = now + 2,
    }
end

-- Keeps the rows of a reading, for as long as none of them gets too old, and
-- tells once that a crafted piece helps somebody.
local function keepRows(service, scan, rows, now)
    local result = scan.result
    result.retry, result.rows = nil, rows
    result.revision, result.owner, result.roster = scan.revision, scan.owner, scan.roster
    result.input, result.untilAt = scan.input, now + 15
    result.took = now - scan.startedAt
    local classified = false
    for _, row in ipairs(rows) do
        if row.rankLevel ~= nil then
            classified = true
        end
        if row.rankAge and row.rankAge >= 0 and row.rankAge <= 86400 then
            result.untilAt = math.min(result.untilAt, now + 86401 - row.rankAge)
        end
    end
    if classified and not scan.craft.notified then
        scan.craft.notified = true
        service.core:notify("noticeCraftOpportunity", true, nil, scan.craft.link)
    end
end

function Service:tickRecipients(now)
    if now < (self.nextRecipientsAt or 0) or #self.crafted == 0 then
        return
    end
    self.nextRecipientsAt = now + 0.5
    if not self.core:verified() then
        self.recipientScan, self.recipientParked, self.recipientRequest = nil, nil, nil
        return
    end
    local request = self.recipientRequest
    local scan, parked = chooseScan(self, now, request and now < request.untilAt and request.input)
    self.recipientScan, self.recipientParked = scan, parked
    if not scan then
        return
    end
    self.budget = 8
    local ok, rows, retryNeeded = coroutine.resume(scan.worker)
    self.budget = nil
    if ok and coroutine.status(scan.worker) ~= "dead" then
        return
    end
    self.recipientScan = nil
    if not ok or retryNeeded then
        retryScan(self, scan, now)
        if not ok and addon.DebugLog then
            addon.DebugLog.capture(rows, true)
        end
    elseif self.core:verified() and scan.revision == self.revision and usable(self, scan) then
        keepRows(self, scan, rows, now)
    end
end
