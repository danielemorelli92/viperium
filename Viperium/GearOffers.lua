local _, addon = ...
-- The pieces that members offer to the guild: the packet, the offers known for a
-- day, and which of them are a gain for the character.
local Service = { prefix = "VIPERIUMG1" }
Service.__index = Service
addon.GearOffers = Service

-- Of one member, eight offers at a time; the withdrawn ones are kept until they
-- expire, so that nobody shows them again, up to `keptPerOwner` rows in all.
local duration, perOwner, keptPerOwner, globalLimit = 86400, 8, 24, 384

local function offerKey(owner, id)
    return owner .. "/" .. id
end

local function decode(message, owner, at)
    local state, variant, changed, revision, expires =
        message:match("^G|([AX])|(item:[%d:%-]+)|(%d+)|(%d+)|(%d+)$")
    local id = addon.Order.item(variant)
    changed, revision, expires = tonumber(changed), tonumber(revision), tonumber(expires)
    if
        id
        and addon.isInteger(changed, 1, at + 120)
        and addon.isInteger(revision, 1, 4294967295)
        and addon.isInteger(expires, math.max(at, changed) + 1, math.min(4294967295, changed + duration))
    then
        return {
            owner = owner,
            id = id,
            variant = variant,
            changed = changed,
            revision = revision,
            expires = expires,
            state = state,
        }
    end
end

local function encode(row)
    return ("G|%s|%s|%d|%d|%d"):format(row.state, row.variant, row.changed, row.revision, row.expires)
end

function Service.new(core)
    return setmetatable({ core = core }, Service)
end

function Service:reset()
    self.outbox, self.cache, self.nextProbe, self.nextReply = nil, nil, nil, nil
    self.bags, self.startBags, self.checkedBags, self.nextCheck = nil, nil, nil, nil
    self.waitUntil, self.available, self.unknown = nil, nil, nil
    self.probed = nil
end

function Service:snapshot()
    local record = self.core.private:record()
    return record and record.bags
end

function Service:start()
    if not self.outbox and self.core.platform:register(Service.prefix) then
        self.outbox = addon.Outbox.new(self.core, Service.prefix)
        self.turns = addon.ReplyTurns.new(self.core, function(...)
            return self:recover(...)
        end)
        self.startBags = self:snapshot()
    end
end

function Service:data(create)
    local guild = self.core.guild
    if guild and type(guild.gearOffers) ~= "table" and create then
        guild.gearOffers = {}
    end
    return guild and type(guild.gearOffers) == "table" and guild.gearOffers or nil
end

function Service:prune(at)
    for key, row in pairs(self:data() or {}) do
        if type(row) ~= "table" or not addon.isInteger(row.expires, at + 1, at + duration + 120) then
            self.core.guild.gearOffers[key] = nil
            self.cache = nil
        end
    end
end

function Service:store(row, at)
    local data = self:data(true)
    local key = offerKey(row.owner, row.id)
    local previous = data[key]
    if previous and (row.changed < previous.changed or row.revision <= previous.revision) then
        return false
    end
    if not previous then
        self:prune(at)
        local count, own, kept = 0, 0, 0
        for _, entry in pairs(data) do
            count = count + 1
            if entry.owner == row.owner then
                kept = kept + 1
                own = own + (entry.state == "A" and 1 or 0)
            end
        end
        if count >= globalLimit or own >= perOwner or kept >= keptPerOwner then
            return false
        end
    end
    data[key], self.cache = row, nil
    self.core.upgrades:dirty()
    return true
end

function Service:find(owner, id, at)
    local row = (self:data() or {})[offerKey(owner, id)]
    return row and row.state == "A" and row.expires > at and self.core.roster.members[owner] and row or nil
end

function Service:list(at)
    local cached = self.cache
    local roster = self.core.roster
    if cached and cached.roster == roster and at < cached.expires then
        return cached.rows
    end
    local rows, expires = {}, at + duration
    for _, row in pairs(self:data() or {}) do
        if row.state == "A" and row.expires > at and roster.members[row.owner] then
            rows[#rows + 1] = row
            expires = math.min(expires, row.expires)
        end
    end
    table.sort(rows, function(a, b)
        if a.changed ~= b.changed then
            return a.changed > b.changed
        end
        return offerKey(a.owner, a.id) < offerKey(b.owner, b.id)
    end)
    self.cache = { roster = roster, rows = rows, expires = expires }
    return rows
end

function Service:copies()
    local snapshot = self:snapshot()
    if snapshot == self.startBags then
        self.core.private:dirty("bags")
        return nil
    end
    if not snapshot or not snapshot.complete or self.core.private.due.bags then
        return nil
    end
    if self.bags ~= snapshot then
        local copies, unknown = {}, {}
        for _, container in pairs(snapshot.containers) do
            for _, item in pairs(container.slots) do
                local id, variant = addon.Order.item(item.link)
                if id == item.id and variant and item.bound == false then
                    copies[variant] = item.link
                elseif item.bound ~= true then
                    unknown[item.id] = true
                end
            end
        end
        self.bags, self.available, self.unknown = snapshot, copies, unknown
    end
    return self.available, self.unknown
end

-- Whether a scan is still of the offers, the members and the character of now.
local function sameOffers(service, scan, raw)
    local core = service.core
    return scan.raw == raw
        and scan.service == service
        and scan.upgrades == core.upgrades
        and scan.owner == core.character
        and scan.roster == core.roster
end

-- The offers of the others that are a gain, and the character's own, twelve at
-- a time. The second value says that an item is still to come.
local function readOffers(service, raw, roster)
    local upgrades, character = service.core.upgrades, service.core.character
    local loadout = upgrades:loadoutBoth(roster.members[character])
    local rows, pending = {}, false
    for index, row in ipairs(raw) do
        if index > 1 and index % 12 == 1 then
            coroutine.yield()
        end
        local own = row.owner == character
        local comparison, issue
        if not own then
            comparison, issue = upgrades:measureBoth(row.variant, loadout)
        end
        if own or addon.Upgrade.isRecommendation(comparison) then
            local item = comparison and comparison.item or upgrades:resolve(row.variant, true)
            local member = roster.members[row.owner]
            rows[#rows + 1] = {
                listing = row,
                item = item,
                comparison = comparison,
                member = member.target or member.name or addon.L.none,
                own = own,
            }
            pending = pending or item == nil
        elseif issue == "upgradeLoading" then
            pending = true
        end
    end
    return rows, pending
end

-- A new reading; `rows` is the list to show in the meantime.
local function newScan(service, raw, rows)
    local core = service.core
    local roster = core.roster
    return {
        raw = raw,
        service = service,
        roster = roster,
        upgrades = core.upgrades,
        revision = core.upgrades.revision,
        bagRevision = core.upgrades.bagRevision,
        owner = core.character,
        rows = #raw == 0 and raw or rows,
        worker = #raw > 0 and coroutine.create(function()
            return readOffers(service, raw, roster)
        end) or nil,
    }
end

-- One slice of the reading. What was read of other offers or of other gear is
-- not kept, and is read again at the next look.
local function advance(service, scan, at)
    local upgrades = scan.upgrades
    upgrades.budget = 8
    local ok, rows, pending = coroutine.resume(scan.worker)
    upgrades.budget = nil
    if not ok then
        scan.worker, scan.rows = nil, {}
        if addon.DebugLog then
            addon.DebugLog.capture(rows, true)
        end
    elseif coroutine.status(scan.worker) == "dead" then
        scan.worker = nil
        local same = sameOffers(service, scan, service:list(at))
        if not same or scan.revision ~= upgrades.revision or scan.bagRevision ~= upgrades.bagRevision then
            scan.rows, scan.retry = same and scan.rows or nil, at
        else
            scan.rows, scan.pending = rows, pending
            scan.retry = pending and at + 8 or nil
        end
    end
end

--- The offers of the guild worth something to the character, read over some
--- frames: `scan` is what the last call gave.
function Service:options(scan, at)
    local raw, upgrades = self:list(at), self.core.upgrades
    local reusable = scan and sameOffers(self, scan, raw)
    if
        not reusable
        or scan.revision ~= upgrades.revision
        or scan.bagRevision ~= upgrades.bagRevision
        or (not scan.worker and scan.retry and at >= scan.retry)
    then
        scan = newScan(self, raw, reusable and scan.rows or nil)
    end
    if scan.worker then
        advance(self, scan, at)
    end
    return scan
end

function Service:choices(query)
    local copies = self:copies()
    if not copies then
        return nil, "gearOffersInventoryReading"
    end
    local catalogue, rows = addon.NameCatalog, {}
    local key = catalogue.key(query)
    for variant, link in pairs(copies) do
        local name = link:match("|h%[([^|]+)%]|h")
        local title = addon.GameNames.item(name)
        if
            addon.Profile.validText(name, 180)
            and addon.GameNames.searchKey(title, name):find(key, 1, true)
        then
            local id = addon.Order.item(variant)
            local items = self.core.platform.api.C_Item
            local instant = items and items.GetItemInfoInstant
            local ok, nativeID, _, _, slot = pcall(instant, variant)
            if ok and self.core.platform:plain(nativeID) == id then
                slot = self.core.platform:plain(slot)
                if
                    addon.Upgrade.slotOptions(slot)
                    or slot == "INVTYPE_BAG"
                    or slot == "INVTYPE_REAGENTBAG"
                then
                    rows[#rows + 1] = { id = id, name = title, original = name, link = link, item = true }
                end
            end
        end
    end
    return catalogue.results(rows, query)
end

function Service:change(variant, remove)
    local core = self.core
    if not self.outbox or not core:transportReady() then
        return "unavailable"
    end
    local at = core.platform:serverTime()
    local id, identity = addon.Order.item(variant)
    if not at or not id or not identity then
        return "gearOfferInvalid"
    end
    local key = offerKey(core.character, id)
    local previous = (self:data() or {})[key]
    if remove then
        if not self:find(core.character, id, at) then
            return "gearOfferClosed"
        end
    else
        local copies = self:copies()
        if not copies then
            return "gearOffersInventoryReading"
        end
        if not copies[identity] then
            return "gearOfferMissing"
        end
        local item, issue = core.upgrades:resolve(identity, true)
        if not item then
            return issue or "gearOfferInvalid"
        end
        if not item.transferable then
            return "gearOfferMissing"
        end
        if previous and previous.state == "A" and previous.expires > at and previous.variant == identity then
            return "gearOfferAlreadyListed"
        end
    end
    local row = {
        owner = core.character,
        id = id,
        variant = remove and previous.variant or identity,
        state = remove and "X" or "A",
        changed = at,
        revision = math.max(at, (previous and previous.revision or 0) + 1),
        expires = remove and previous.expires or at + duration,
    }
    if not self.outbox:canEnqueue(1, key) then
        return "syncQueueFull"
    end
    if not self:store(row, at) then
        return "gearOfferLimit"
    end
    self.outbox:enqueue({ encode(row) }, nil, key)
    if addon.DebugLog then
        addon.DebugLog.event("gear_offer_changed")
    end
    return remove and "gearOfferRemoved" or "gearOfferPublished"
end

function Service:touch(now)
    if not self.outbox or now < (self.nextProbe or 0) or not self.core:transportReady() then
        return
    end
    if self.core.roster.size > 1 and self.outbox:enqueue({ "H" }) then
        self.nextProbe = now + 90
        -- Only the first probe of the session (the login preload sends it)
        -- holds an empty In gilda list on "reading" for the replies; later
        -- probes refresh the list in place.
        if not self.probed then
            self.waitUntil = now + 3
        end
        self.probed = true
    end
end

function Service:recover(recipient, now, at)
    if now < (self.nextReply or 0) then
        return false
    end
    self.nextReply = now + 12
    local owner = self.core.character
    for _, row in pairs(self:data() or {}) do
        if row.owner == owner and row.expires > at then
            self.outbox:enqueue({ encode(row) }, recipient, offerKey(owner, row.id))
        end
    end
end

function Service:receive(message, channel, sender, now)
    local at = self.core.platform:serverTime()
    if not at or #message > 160 then
        return
    end
    if message == "H" and channel == "GUILD" then
        self.turns:ask(sender, now, at)
        return
    end
    local row = decode(message, sender, at)
    if row and self:store(row, at) and addon.DebugLog then
        addon.DebugLog.event("gear_offer_received")
    end
end

function Service:tick(now, allowed)
    if not self.outbox then
        return false
    end
    self.turns:tick(now)
    if self:data() and now >= (self.nextCheck or 0) then
        self.nextCheck = now + 3
        local at, snapshot = self.core.platform:serverTime(), self:snapshot()
        if at and snapshot ~= self.checkedBags then
            local mine = {}
            for _, row in ipairs(self:list(at)) do
                if row.owner == self.core.character then
                    mine[#mine + 1] = row
                end
            end
            self.checkedBags = snapshot
            if #mine > 0 then
                local copies, unknown = self:copies()
                if not copies then
                    self.checkedBags = nil
                else
                    for _, row in ipairs(mine) do
                        if
                            not copies[row.variant]
                            and not unknown[row.id]
                            and self:change(row.variant, true) ~= "gearOfferRemoved"
                        then
                            self.checkedBags = nil
                        end
                    end
                end
            end
        end
    end
    return allowed and self.outbox and self.outbox:tick(now) or false
end
