local _, addon = ...
local Wire = addon.Wire
local Sync = {}
Sync.__index = Sync
addon.Sync = Sync

-- Presence is event driven. A client announces itself once per session with a
-- tagged HELLO. Clients that have already announced answer it once, after a
-- jittered delay, with a WELCOME whisper, or with a single guild beacon when
-- several newcomers are waiting. A peer leaves the table only when the native
-- roster shows its character offline. Nothing is sent while the guild is idle.
--
-- Untagged HELLO packets come from releases before 2.15. They still receive the
-- bounded OFFER, REQUEST, DATA and ACK handshake, and offers from those clients
-- to a tagged HELLO are still requested, so policy and presence keep flowing in
-- both directions while both generations coexist.
local TAG = "7a9c"
local DISCOVERY_COOLDOWN = 30
local ANNOUNCE_RETRY = 15
local WINDOW = 24
local REPLY_WINDOW = 90
local REPLY_COOLDOWN = 10
local BATCH = 3
local BEACON_GAP = 20
local OFFLINE_GRACE = 30
local MAX_TRACKED = 64
local MAX_PEERS = 250
local OFFER_LIMIT = 2
local MAX_REQUESTS = 4
local MAX_QUEUE = 40
local silentKinds = { W = true, B = true }

Sync.tag = TAG

function Sync.isAnnounce(nonce)
    return type(nonce) == "string" and nonce:sub(1, #TAG) == TAG
end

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
        since = {},
        online = {},
        sessions = {},
        pending = {},
        pendingCount = 0,
        replied = {},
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
    if kind == "P" or kind == "B" then
        for _, entry in ipairs(self.queue) do
            if entry.kind == kind then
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

-- Any verified packet proves that its sender runs a compatible client. The
-- presence lasts until the native roster reports the character offline.
function Sync:seen(guid, now)
    if self.peers[guid] then
        return false
    end
    if self.peerCount >= MAX_PEERS then
        return false
    end
    self.peers[guid] = math.huge
    self.since[guid] = now
    self.peerCount = self.peerCount + 1
    return true
end

Sync.confirm = Sync.seen

function Sync:presentSince(guid)
    return self.since[guid]
end

function Sync:forget(guid)
    if self.peers[guid] then
        self.peerCount = self.peerCount - 1
    end
    if self.pending[guid] then
        self.pendingCount = self.pendingCount - 1
    end
    self.peers[guid], self.since[guid], self.online[guid] = nil, nil, nil
    self.sessions[guid], self.pending[guid], self.replied[guid] = nil, nil, nil
end

local departed = { memberStatusOffline = true, memberStatusMobile = true }

-- Every client reads the native roster itself, so a departure needs no packet.
-- A short grace protects a peer whose HELLO arrives before the roster shows it.
function Sync:observeRoster(members, now)
    for guid in pairs(self.peers) do
        local member = members[guid]
        local presence = member and member.presence
        if not member then
            self:forget(guid)
        elseif departed[presence] then
            if self.online[guid] or not now or now - self.since[guid] >= OFFLINE_GRACE then
                self:forget(guid)
            end
        elseif presence == "memberStatusOnline" then
            self.online[guid] = true
        end
    end
end

Sync.pruneRoster = Sync.observeRoster

function Sync:session(guid)
    return self.sessions[guid]
end

function Sync:replySpread()
    return math.max(0.5, math.min(6, self.peerCount / 16))
end

function Sync:greet(guid, nonce, now)
    self.sessions[guid] = nonce
    local replied = self.replied[guid]
    if
        not self.announced
        or self.pending[guid]
        or (replied and (replied.nonce == nonce or now < replied.at))
    then
        return
    end
    if self.pendingCount >= MAX_PEERS then
        return
    end
    local jitter = self.callbacks.jitter()
    local delay = self.callbacks.policy() and jitter / 4 or 0.5 + jitter * self:replySpread()
    self.pending[guid] = { nonce = nonce, at = now + delay }
    self.pendingCount = self.pendingCount + 1
end

function Sync:markReplied(guid, nonce, now)
    self.replied[guid] = { nonce = nonce, at = now + REPLY_COOLDOWN }
    self.pending[guid] = nil
    self.pendingCount = self.pendingCount - 1
end

function Sync:answer(now)
    if self.pendingCount == 0 then
        return
    end
    local due
    for guid, reply in pairs(self.pending) do
        if reply.at <= now then
            due = due or {}
            due[#due + 1] = guid
        end
    end
    if not due then
        return
    end
    if self.pendingCount >= BATCH then
        -- One guild beacon reaches every waiting newcomer at the cost of one send.
        -- During a login wave the gap lets later newcomers share the next beacon.
        if now < (self.nextBeacon or 0) then
            return
        end
        if self:enqueue("B", self.announced, nil, now, now + WINDOW, true) then
            self.nextBeacon = now + BEACON_GAP
            if self.callbacks.policy() then
                self:announce(now)
            end
            for guid, reply in pairs(self.pending) do
                self:markReplied(guid, reply.nonce, now)
            end
        end
        return
    end
    table.sort(due)
    for _, guid in ipairs(due) do
        local reply = self.pending[guid]
        if self:enqueue("W", reply.nonce, guid, now, now + WINDOW) then
            self:markReplied(guid, reply.nonce, now)
        else
            reply.at = now + 2
        end
    end
end

local function sentHello(self, now, result)
    if result == "sent" then
        self.announced = self.outbound and self.outbound.nonce
    else
        self.nextHello = math.min(self.nextHello, now + ANNOUNCE_RETRY)
    end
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
            if entry.kind == "H" then
                sentHello(self, now, "dropped")
            end
        end
    end
    for i, entry in ipairs(self.queue) do
        if entry.ready <= now then
            local kind = entry.kind
            local offer = kind == "O" and self.byNonce[entry.nonce]
            local carriesPolicy = kind == "D" or kind == "P" or kind == "W"
            local policy = carriesPolicy and self.callbacks.policy(kind) or nil
            if kind == "P" and not policy then
                table.remove(self.queue, i)
                return
            end
            local message = Wire.encode(kind == "B" and "O" or kind, entry.nonce, policy)
            local result = self.callbacks.send(message, entry.target)
            self.nextSend = now + 0.75
            if result == "throttled" and entry.retries < 2 then
                entry.retries = entry.retries + 1
                entry.ready = now + entry.retries * 2
                self.nextSend = entry.ready
                return
            end
            table.remove(self.queue, i)
            if kind == "H" then
                sentHello(self, now, result)
            end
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
                -- A welcome to a member who has just left is not worth a notice.
                if not silentKinds[kind] then
                    self.callbacks.failed()
                end
            end
            return
        end
    end
end

function Sync:tick(now)
    if self.outbound and self.outbound.expires <= now then
        self.outbound = nil
    end
    if now >= self.nextHello then
        self.serial = self.serial + 1
        local nonce = TAG .. self.callbacks.nonce(self.serial):sub(#TAG + 1)
        self.outbound = { nonce = nonce, expires = now + REPLY_WINDOW, requests = {}, count = 0 }
        self:enqueue("H", nonce, nil, now, now + WINDOW, true)
        self.lastHello = now
        self.nextHello = math.huge
    end
    self:answer(now)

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
                and self:enqueue(
                    "R",
                    outbound.nonce,
                    guid,
                    now,
                    math.min(outbound.expires, now + WINDOW),
                    true
                )
            then
                request.retryAt = nil
            end
        end
    end
    self:dispatch(now)
end

function Sync:hello(guid, nonce, now)
    if Sync.isAnnounce(nonce) then
        return self:greet(guid, nonce, now)
    end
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
    if self:enqueue("R", nonce, guid, now, math.min(outbound.expires, now + WINDOW), true) then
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
    elseif kind == "W" then
        local outbound = self.outbound
        if policy and outbound and outbound.nonce == nonce and outbound.expires > now then
            if self.callbacks.apply(guid, policy) == "rejected" then
                self.rejected = self.rejected + 1
            end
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
                self:seen(guid, now)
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
            self:seen(guid, now)
            attempt.confirmed = true
        end
    end
end
