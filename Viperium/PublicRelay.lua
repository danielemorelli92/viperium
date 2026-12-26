local _, addon = ...
local Relay = {}
Relay.__index = Relay
Relay.prefix = "VIPERIUM-L1"
addon.PublicRelay = Relay

local Wire, Records = addon.RecordWire, addon.RelayRecords
local batchSize, maxParts, lifetime = 4, 5, 120
local kinds = {}
for _, kind in ipairs(Records.kinds) do
    kinds[kind] = true
end

function Relay.new(core)
    local self = setmetatable({ core = core }, Relay)
    self:reset()
    return self
end

function Relay:reset()
    self.rows, self.peerCursor, self.replyCursor, self.recipeCursor = {}, {}, {}, {}
    self.lastReply, self.status = nil, nil
    self.request, self.response, self.registered, self.nextResponse = nil, nil, nil, 0
end

function Relay:start()
    if not self.registered then
        self.registered = self.core.platform:register(Relay.prefix)
    end
end

local function newer(a, b)
    if a.observedAt ~= b.observedAt then
        return a.observedAt > b.observedAt
    end
    if a.revision ~= b.revision then
        return a.revision > b.revision
    end
    if a.active ~= b.active then
        return not a.active
    end
    return Records.key(a) < Records.key(b)
end

function Relay:visible(row, at)
    return row.active
        and row.expires > at
        and self.core.roster.members[row.relay]
        and Records.allowed(self.core, row.kind, row.owner)
        and not Records.direct(self.core, row)
        and not Records.removed(self.core, row)
end

function Relay:list(kind, at)
    local rows = {}
    if self.core:ready() then
        for _, row in pairs(self.rows[kind] or {}) do
            if self:visible(row, at) then
                rows[#rows + 1] = row
            end
        end
    end
    table.sort(rows, newer)
    return rows
end

function Relay:query(kind)
    local core = self.core
    local now = core.platform:time()
    if not kinds[kind] or not self.registered or not now or not core:transportReady() then
        return "unavailable"
    end
    if self.request and now < self.request.expires then
        return "relayWaiting"
    end
    local peers = {}
    for guid, expires in pairs(core.sync.peers) do
        local member = core.roster.members[guid]
        if
            expires > now
            and member
            and member.target
            and member.presence ~= "memberStatusOffline"
            and member.presence ~= "memberStatusMobile"
        then
            peers[#peers + 1] = guid
        end
    end
    if #peers == 0 then
        core:discover()
        return "relayNoPeer"
    end
    table.sort(peers)
    local index = (self.peerCursor[kind] or 0) % #peers + 1
    self.peerCursor[kind] = index
    self.request = {
        peer = peers[index],
        kind = kind,
        token = core.platform:nonce("relay:" .. kind),
        expires = now + lifetime,
        buffers = {},
        completed = 0,
        received = 0,
        nextSend = now,
    }
    self.status = "relayWaiting"
    return self.status
end

function Relay:beginReply(kind, token, sender, now)
    local at = self.core.platform:serverTime()
    if not at or now < self.nextResponse or self.response or (self.core.sync.peers[sender] or 0) <= now then
        return
    end
    self.nextResponse = now + 8
    local previous = self.lastReply
    if
        previous
        and previous.peer == sender
        and previous.kind == kind
        and previous.token == token
        and now < previous.expires
    then
        self.response = {
            id = previous.id,
            kind = kind,
            peer = sender,
            token = token,
            packets = previous.packets,
            index = 1,
            expires = previous.expires,
            replay = true,
        }
        return
    end
    local id = sender .. kind
    local pivot = self.replyCursor[id]
    local recipeStart = self.recipeCursor[id] or 1
    local selected, recentWithdrawal = {}, nil
    local function offer(row)
        if not addon.isHex(row.id, 16) and kind ~= "R" then
            return
        end
        if pivot and not newer(pivot, row) then
            if not row.active and (not recentWithdrawal or newer(row, recentWithdrawal)) then
                recentWithdrawal = row
            end
            return
        end
        selected[#selected + 1] = row
        table.sort(selected, newer)
        if #selected > batchSize then
            selected[#selected] = nil
        end
    end
    local worker = coroutine.create(function()
        local cursor = Records.visit(self.core, kind, at, offer, recipeStart)
        return cursor, recentWithdrawal
    end)
    self.response = {
        id = id,
        kind = kind,
        worker = worker,
        selected = selected,
        token = token,
        peer = sender,
        expires = now + lifetime,
    }
end

local function assemble(request, fragment)
    local digest, index, total, part = Wire.fragment(fragment, maxParts)
    if not digest then
        return
    end
    local buffer = request.buffers[digest]
    if not buffer then
        local count = 0
        for _ in pairs(request.buffers) do
            count = count + 1
        end
        if count >= batchSize then
            return
        end
        buffer = { total = total, parts = {}, count = 0 }
        request.buffers[digest] = buffer
    end
    if buffer.total ~= total or buffer.parts[index] then
        return
    end
    buffer.parts[index], buffer.count = part, buffer.count + 1
    if buffer.count == total then
        local body = table.concat(buffer.parts)
        if addon.sha256(body):sub(1, 16) == digest then
            request.completed = request.completed + 1
            return body
        end
    end
end

function Relay:store(request, body)
    local core = self.core
    local at = core.platform:serverTime()
    local row = at and Records.unpack(request.kind, body, at)
    if
        not row
        or row.owner == request.peer
        or not Records.allowed(core, row.kind, row.owner)
        or Records.removed(core, row)
    then
        return
    end
    local rows = self.rows[row.kind] or {}
    self.rows[row.kind] = rows
    local key = Records.key(row)
    local old = rows[key]
    if old then
        local terminalChange = row.kind ~= "R" and old.active ~= row.active
        if (terminalChange and row.active) or (not terminalChange and not newer(row, old)) then
            return
        end
    end
    local count, oldestKey, oldest = 0, nil, nil
    for id, item in pairs(rows) do
        if item.expires <= at then
            rows[id] = nil
        else
            count = count + 1
            if not oldest or newer(oldest, item) then
                oldestKey, oldest = id, item
            end
        end
    end
    if not old and count >= 64 then
        if not newer(row, oldest) then
            return
        end
        rows[oldestKey] = nil
    end
    row.relay = request.peer
    rows[key] = row
    if row.active and not Records.direct(core, row) then
        request.received = request.received + 1
        if addon.DebugLog then
            addon.DebugLog.event("public_copy_received")
        end
    end
end

function Relay:receive(message, sender, now)
    if not self.registered or not Wire.packet(message) then
        return
    end
    local kind, token = message:match("^Q|([A-Z])|([a-f0-9]+)$")
    if kinds[kind] and addon.isHex(token, 16) then
        self:beginReply(kind, token, sender, now)
        return
    end
    local request = self.request
    if not request or not request.sent or sender ~= request.peer or now >= request.expires then
        return
    end
    local finished, total = message:match("^Z|([a-f0-9]+)|(%d)$")
    total = tonumber(total)
    if finished == request.token and addon.isInteger(total, 0, batchSize) then
        if total > request.completed and not request.retried and request.expires - now > 20 then
            request.sent, request.retried, request.nextSend = false, true, now + 8
        else
            self.status = total > request.completed and "relayPartial"
                or request.received > 0 and "relayReceived"
                or "relayNoCopy"
            self.request = nil
        end
        return
    end
    local prefix = "S|" .. request.token .. "|"
    if message:sub(1, #prefix) == prefix then
        request.idleUntil = now + 35
        local body = assemble(request, message:sub(#prefix + 1))
        if body then
            self:store(request, body)
        end
    end
end

function Relay:prepare(response)
    for _ = 1, 64 do
        local ok, cursor, withdrawal = coroutine.resume(response.worker)
        if not ok then
            self.response = nil
            return
        end
        if coroutine.status(response.worker) == "dead" then
            local packets, count = {}, 0
            local selected = response.selected
            if withdrawal then
                response.withdrawal = withdrawal
                -- The withdrawal takes one slot. Keep the cursor on the last row
                -- actually sent so the next reply resumes from the row left out.
                while #selected >= batchSize do
                    selected[#selected] = nil
                end
            end
            for index = 1, math.min(batchSize, #selected + (withdrawal and 1 or 0)) do
                local row = withdrawal and (index == 1 and withdrawal or selected[index - 1])
                    or selected[index]
                local frames = Wire.frames(Records.pack(row), maxParts)
                if frames then
                    count = count + 1
                    for _, frame in ipairs(frames) do
                        packets[#packets + 1] = "S|" .. response.token .. "|" .. frame
                    end
                end
            end
            packets[#packets + 1] = "Z|" .. response.token .. "|" .. count
            response.packets, response.index, response.recipeCursor = packets, 1, cursor
            return
        end
    end
end

function Relay:tick(now, allowed)
    if not self.registered then
        return false
    end
    local request, response = self.request, self.response
    if request and now >= request.expires then
        self.status = request.received > 0 and "relayReceived" or "relayNoCopy"
        self.request, request = nil, nil
    end
    if response and now >= response.expires then
        self.response, response = nil, nil
    end
    if response and not response.packets then
        self:prepare(response)
    end
    if not allowed then
        return false
    end
    if
        request
        and request.sent
        and not request.retried
        and request.idleUntil
        and now >= request.idleUntil
        and request.expires - now > 20
    then
        request.sent, request.retried, request.nextSend = false, true, now
    end
    if request and not request.sent and now >= request.nextSend then
        request.sent = self.core:sendAddon(
            "Q|" .. request.kind .. "|" .. request.token,
            request.peer,
            Relay.prefix
        ) == "sent"
        request.nextSend, request.idleUntil = now + 4, now + 35
        return true
    end
    if response and response.packets and now >= (response.nextSend or 0) then
        local result = self.core:sendAddon(response.packets[response.index], response.peer, Relay.prefix)
        if result == "sent" then
            response.index = response.index + 1
            if response.index > #response.packets then
                if not response.replay then
                    self.replyCursor[response.id] = response.kind ~= "R"
                            and response.selected[#response.selected]
                        or nil
                    self.recipeCursor[response.id] = response.recipeCursor
                    self.lastReply = response
                end
                self.response = nil
            end
        elseif result == "throttled" then
            response.nextSend = now + 4
        else
            self.response = nil
        end
        return true
    end
    return false
end
