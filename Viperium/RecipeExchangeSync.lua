local _, addon = ...
-- The listings on their way: the own ones to the guild, the answers to who asks,
-- and those that arrive.
local Model = addon.RecipeExchangeModel
local Exchange = addon.RecipeExchange

-- With this many members waiting one answer goes to the whole guild, and with
-- this many packets still to leave no answer is made.
local waveSize, busyQueue = 3, 3

--- A change for the whole guild: the outbox keeps it until it has left.
function Exchange:enqueue(row)
    if self.outbox then
        return self.outbox:enqueue({ Model.encode(row) }, nil, Model.key(row.kind, row.spell))
    end
    self:reply(row)
end

-- A row of an answer, for `recipient` or for the whole guild.
function Exchange:reply(row, recipient)
    local key = (recipient or "") .. Model.key(row.kind, row.spell)
    if self.queued[key] then
        self.queued[key].row = row
    else
        local packet = { key = key, row = row, recipient = recipient }
        self.queue[#self.queue + 1], self.queued[key] = packet, packet
    end
end

function Exchange:touch()
    if self.registered and self.core:ready() then
        self.hello = true
    end
end

function Exchange:start()
    if not self.registered then
        self.registered = self.platform:register(Exchange.prefix)
    end
    if self.registered and self.core.guild ~= self.startedGuild then
        self.startedGuild = self.core.guild
        self.outbox = addon.Outbox.new(self.core, Exchange.prefix)
        local rows = self:rows(self.core.character)
        local at = self.platform:serverTime()
        local active = false
        if rows and at then
            for _, row in pairs(rows) do
                if Model.active(row, at) then
                    self:enqueue(row)
                    active = true
                end
            end
        end
        self.hello = true
        if not active then
            local now = self.platform:time() or 0
            self.nextHello = math.max(self.nextHello, now + self.platform:probeDelay())
        end
    end
end

--- Stores a listing of `owner` when it names a real recipe.
function Exchange:acceptListing(owner, row, copied)
    local recipe, reason, profession = self:metadataFor(row.item)
    if
        reason == "other"
        or (recipe and not self:validated(row))
        or (profession and profession ~= row.profession)
    then
        return false
    end
    return self:store(owner, row, copied)
end

--- The own listings for who asks, first the ones still active. Returns `false`
--- when the answer has to wait, and is asked again later: one answer leaves
--- before the next is made. When several members wait, one goes to the whole
--- guild.
function Exchange:answer(recipient, now, at, since)
    if self.sharedAt and since <= self.sharedAt then
        return
    end
    if now < self.nextReply or #self.queue >= busyQueue then
        return false
    end
    self.nextReply = now + 10
    if addon.count(self.turns.waiting) >= waveSize then
        self.sharedAt, recipient = at, nil
    end
    local rows = self:rows(self.core.character) or {}
    for _, active in ipairs({ true, false }) do
        for _, row in pairs(rows) do
            if Model.active(row, at) == active then
                self:reply(row, recipient)
            end
        end
    end
    self:recoverArchive(recipient)
end

function Exchange:receive(message, channel, sender, now)
    if message == "H" and channel == "GUILD" then
        local at = self.platform:serverTime()
        if at then
            self.turns:ask(sender, now, at)
        end
        return
    end
    local at = self.platform:serverTime()
    local row = at and Model.decode(message, at)
    if row then
        local accepted = self:acceptListing(sender, row)
        if accepted and addon.DebugLog then
            addon.DebugLog.event("recipe_sync_applied")
        end
    end
end

-- Sixteen of the old closed listings at each answer, from where the one before
-- to the same recipient ended.
function Exchange:recoverArchive(recipient)
    local rows = self:rows(self.core.character, false, true)
    if not rows then
        return
    end
    local reader, keys = recipient or "", {}
    for key in pairs(rows) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    local first = math.min(self.archiveCursor[reader] or 1, math.max(1, #keys))
    for index = first, math.min(first + 15, #keys) do
        self:reply(rows[keys[index]], recipient)
    end
    self.archiveCursor[reader] = first + 16 <= #keys and first + 16 or nil
end

function Exchange:tick(now, canSend)
    if not self.registered then
        return false
    end
    if now >= self.scanAt then
        self.scanAt = now + 2
        local at = self.platform:serverTime()
        if at and self.core:verified() then
            local bags, bank = self:checkLocal(at)
            if
                not self.reconciled
                or now >= self.reconciled
                or bags ~= self.demandBags
                or bank ~= self.demandBank
            then
                self:checkMatches(at)
                addon.RecipeDemand.check(self, bags, bank, at)
                self.demandBags, self.demandBank = bags, bank
                self.reconciled = now + 30
            end
        end
    end
    self.turns:tick(now)
    if not canSend or now < self.nextSend then
        return false
    end
    if self.outbox and self.outbox:tick(now) then
        return true
    end
    local packet = self.queue[1]
    if not packet and (not self.hello or now < self.nextHello) then
        return false
    end
    local text = packet and Model.encode(packet.row) or "H"
    local result = self.core:sendAddon(text, packet and packet.recipient, Exchange.prefix)
    local retry = result == "throttled"
    if packet and not packet.recipient and result == "failed" then
        packet.failures = (packet.failures or 0) + 1
        retry = packet.failures <= 3
    end
    self.nextSend = now + (retry and 2 or 0.5)
    if not retry then
        if packet then
            table.remove(self.queue, 1)
            self.queued[packet.key] = nil
        else
            self.hello, self.nextHello = false, now + 45
        end
    end
    return true
end
