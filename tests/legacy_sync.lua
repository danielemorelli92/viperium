-- Verbatim 2.14.1 Sync (presence via periodic HELLO), kept to test mixed-version
-- interoperation. Only the module export and the adapter at the end differ.
local addon = ...
local Wire = addon.Wire
local Sync = {}
Sync.__index = Sync

local DISCOVERY_INTERVAL = 120
local DISCOVERY_COOLDOWN = 30
local WINDOW = 24
local PEER_TTL = 300
local MAX_TRACKED = 64
local OFFER_LIMIT = 2
local MAX_REQUESTS = 4
local MAX_QUEUE = 40

function Sync.new(callbacks, now, rosterSize)
    return setmetatable({
        callbacks = callbacks,
        nextHello = now + callbacks.jitter() * math.max(1, math.min(10, rosterSize / 10)),
        offerSpread = math.max(1, math.min(3.5, rosterSize / 20)),
        nextSend = now,
        inbound = {},
        byNonce = {},
        queue = {},
        peers = {},
        peerCount = 0,
        heard = 0,
        sent = 0,
        failed = 0,
        incompatible = 0,
        rejected = 0,
        serial = 0,
    }, Sync)
end

function Sync:discover(now)
    local allowed = self.lastHello and self.lastHello + DISCOVERY_COOLDOWN or now
    self.nextHello = math.min(self.nextHello, math.max(now, allowed))
end

function Sync:canSendBackground(now)
    return now >= self.nextSend and #self.queue == 0
end

function Sync:paceBackground(now, result)
    if now and result ~= "dropped" then
        self.nextSend = now + (result == "throttled" and 2 or 0.5)
    end
end

function Sync:enqueue(kind, nonce, target, now, expires, urgent)
    if kind == "P" then
        for _, entry in ipairs(self.queue) do
            if entry.kind == "P" then
                entry.expires = expires
                return true
            end
        end
    end
    if #self.queue >= MAX_QUEUE then
        if not urgent then
            return false
        end
        table.remove(self.queue)
    end
    local entry = { kind = kind, nonce = nonce, target = target, ready = now, expires = expires, retries = 0 }
    if urgent then
        table.insert(self.queue, 1, entry)
    else
        self.queue[#self.queue + 1] = entry
    end
    return true
end

function Sync:announce(now)
    self:enqueue("P", nil, nil, now, now + WINDOW, true)
end

function Sync:dispatch(now)
    if now < self.nextSend then
        return
    end
    for i = #self.queue, 1, -1 do
        local entry = self.queue[i]
        local offer = entry.kind == "O" and self.byNonce[entry.nonce]
        if
            entry.expires <= now
            or (
                entry.kind == "O"
                and (not offer or offer.offerCount >= OFFER_LIMIT and not self.callbacks.policy())
            )
        then
            table.remove(self.queue, i)
        end
    end
    for i, entry in ipairs(self.queue) do
        if entry.ready <= now then
            local kind = entry.kind
            local offer = kind == "O" and self.byNonce[entry.nonce]
            local carriesPolicy = kind == "D" or kind == "P"
            local policy = carriesPolicy and self.callbacks.policy() or nil
            if kind == "P" and not policy then
                table.remove(self.queue, i)
                return
            end
            local message = Wire.encode(kind, entry.nonce, policy)
            local result = self.callbacks.send(message, entry.target)
            self.nextSend = now + 0.75
            if result == "throttled" and entry.retries < 2 then
                entry.retries = entry.retries + 1
                entry.ready = now + entry.retries * 2
                self.nextSend = entry.ready
                return
            end
            table.remove(self.queue, i)
            if result == "sent" then
                self.sent = self.sent + 1
                if offer then
                    offer.offered = true
                elseif kind == "D" then
                    local attempt = self.inbound[entry.target]
                    if attempt and attempt.nonce == entry.nonce then
                        attempt.responded = true
                    end
                end
            elseif result ~= "dropped" then
                self.failed = self.failed + 1
                self.callbacks.failed()
            end
            return
        end
    end
end

function Sync:confirm(guid, now)
    if self.peers[guid] or self.peerCount < MAX_TRACKED then
        if not self.peers[guid] then
            self.peerCount = self.peerCount + 1
        end
        self.peers[guid] = now + PEER_TTL
    end
end

function Sync:pruneRoster(members)
    for guid in pairs(self.peers) do
        if not members[guid] then
            self.peers[guid] = nil
            self.peerCount = self.peerCount - 1
        end
    end
end

function Sync:tick(now)
    for guid, expires in pairs(self.peers) do
        if expires <= now then
            self.peers[guid] = nil
            self.peerCount = self.peerCount - 1
        end
    end
    if self.outbound and self.outbound.expires <= now then
        self.outbound = nil
    end
    if now >= self.nextHello then
        self.serial = self.serial + 1
        local nonce = self.callbacks.nonce(self.serial)
        local expires = now + WINDOW
        self.outbound = { nonce = nonce, expires = expires, requests = {}, count = 0 }
        self:enqueue("H", nonce, nil, now, expires, true)
        self.lastHello = now
        self.nextHello = now + DISCOVERY_INTERVAL + self.callbacks.jitter()
    end

    for guid, attempt in pairs(self.inbound) do
        if now >= attempt.expires then
            self.byNonce[attempt.nonce] = nil
            self.inbound[guid] = nil
        elseif now >= attempt.offerAt then
            if attempt.offerCount < OFFER_LIMIT or self.callbacks.policy() then
                self:enqueue("O", attempt.nonce, nil, now, attempt.expires)
            end
            attempt.offerAt = attempt.expires
        end
    end
    local outbound = self.outbound
    if outbound then
        for guid, request in pairs(outbound.requests) do
            if
                not request.done
                and request.retryAt
                and now >= request.retryAt
                and self:enqueue("R", outbound.nonce, guid, now, outbound.expires, true)
            then
                request.retryAt = nil
            end
        end
    end
    self:dispatch(now)
end

function Sync:hello(guid, nonce, now)
    if self.byNonce[nonce] or self.inbound[guid] then
        return
    end
    local count = 0
    for _ in pairs(self.inbound) do
        count = count + 1
    end
    if count >= MAX_TRACKED then
        return
    end
    local jitter = self.callbacks.jitter()
    local offerAt = now + (self.callbacks.policy() and jitter / 4 or 0.5 + jitter * self.offerSpread)
    local attempt = {
        requester = guid,
        nonce = nonce,
        expires = now + WINDOW,
        offerAt = offerAt,
        offers = {},
        offerCount = 0,
        replies = 0,
    }
    self.inbound[guid] = attempt
    self.byNonce[nonce] = attempt
end

function Sync:offer(guid, nonce, now)
    local attempt = self.byNonce[nonce]
    if
        attempt
        and attempt.requester ~= guid
        and attempt.offerCount < OFFER_LIMIT
        and not attempt.offers[guid]
    then
        attempt.offers[guid] = true
        attempt.offerCount = attempt.offerCount + 1
    end
    local outbound = self.outbound
    if
        not outbound
        or outbound.nonce ~= nonce
        or now >= outbound.expires
        or outbound.count >= MAX_REQUESTS
        or outbound.requests[guid]
    then
        return
    end
    if self:enqueue("R", nonce, guid, now, outbound.expires, true) then
        outbound.requests[guid] = { retryAt = now + 10 }
        outbound.count = outbound.count + 1
    end
end

function Sync:receive(message, channel, guid, now)
    local kind, nonce, policy = Wire.decode(message, channel)
    if not kind then
        if nonce == "incompatible" then
            self.incompatible = self.incompatible + 1
        else
            self.rejected = self.rejected + 1
        end
        return
    end
    self.heard = self.heard + 1
    if kind == "H" then
        self:hello(guid, nonce, now)
    elseif kind == "O" then
        self:offer(guid, nonce, now)
    elseif kind == "P" then
        if self.callbacks.apply(guid, policy) == "rejected" then
            self.rejected = self.rejected + 1
        end
    elseif kind == "D" then
        local outbound = self.outbound
        local request = outbound
            and outbound.nonce == nonce
            and outbound.expires > now
            and outbound.requests[guid]
        if request then
            if not request.done then
                if policy and self.callbacks.apply(guid, policy) == "rejected" then
                    self.rejected = self.rejected + 1
                end
                self:confirm(guid, now)
            end
            if not request.acked then
                request.acked = self:enqueue("A", nonce, guid, now, outbound.expires, true)
            end
            request.done = true
        end
    else
        local attempt = self.inbound[guid]
        if not attempt or attempt.nonce ~= nonce or not attempt.offered or attempt.expires <= now then
            return
        end
        if
            kind == "R"
            and attempt.replies < 2
            and self:enqueue("D", nonce, guid, now, attempt.expires, true)
        then
            attempt.replies = attempt.replies + 1
        elseif kind == "A" and attempt.responded and not attempt.confirmed then
            self:confirm(guid, now)
            attempt.confirmed = true
        end
    end
end

-- Adapter for the current Core, which reports roster presence and senders.
function Sync:observeRoster(members)
    self:pruneRoster(members)
end
function Sync.seen() end
function Sync.session() end
function Sync.presentSince() end

-- Swap a connected client's session onto the legacy implementation.
function Sync.adopt(core)
    local current = core.sync
    core.sync = Sync.new(current.callbacks, core.platform:time(), core.roster.size)
    return core.sync
end

return Sync
