local _, addon = ...
local Codec = addon.ProfileCodec
local ProfileSync = { prefix = "VIPERIUM-P3" }
ProfileSync.__index = ProfileSync
addon.ProfileSync = ProfileSync

local CHUNK = 168
local MAX_CHUNKS = math.ceil(Codec.maxBytes / CHUNK)
local TRANSFER_LIFETIME = 840

local function checksum(body)
    local a, b = 1, 0
    for i = 1, #body do
        a = (a + body:byte(i)) % 65521
        b = (b + a) % 65521
    end
    return ("%04x%04x"):format(b, a)
end

function ProfileSync.new(callbacks)
    return setmetatable(
        { callbacks = callbacks, asked = {}, replied = {}, requests = {}, replies = {}, sessions = {} },
        ProfileSync
    )
end

function ProfileSync:request(owner, now, candidates)
    if
        #candidates == 0
        or (self.asked[owner] or 0) > now
        or (self.pending and self.pending.owner == owner)
        or #self.requests >= 8
    then
        return
    end
    for _, queued in ipairs(self.requests) do
        if queued.owner == owner then
            return
        end
    end
    self.asked[owner] = now + 30
    local request = { owner = owner, candidates = candidates, index = 0, expires = now }
    if not self.pending and #self.requests == 0 then
        self.pending = request
    else
        self.requests[#self.requests + 1] = request
    end
end

function ProfileSync:tick(now, canSend)
    if not self.pending then
        self.pending = table.remove(self.requests, 1)
    end
    local outgoing, pending = self.outgoing, self.pending
    if outgoing and now >= outgoing.expires then
        self.outgoing, outgoing = nil, nil
    end
    if not canSend then
        return
    end
    if pending and now >= pending.expires then
        if pending.nextPage then
            pending.nextPage = nil
        elseif pending.ticket and pending.count == 0 and pending.mode == "V" then
            pending.mode = "C"
        elseif pending.ticket and not pending.retried then
            pending.retried = true
            if pending.count == 0 then
                pending.mode = "Q"
            end
        else
            pending.index, pending.retried = pending.index + 1, false
            pending.offset, pending.pages = 0, 0
            pending.mode = "V"
        end
        local peer = pending.candidates[pending.index]
        if not peer then
            self.pending = nil
        else
            local ticket = self.callbacks.nonce(pending.owner, pending.index)
            pending.peer, pending.ticket, pending.expires = peer, ticket, now + 15
            pending.requestedAt = now
            if (pending.offset or 0) == 0 then
                pending.startedAt = now
            end
            pending.chunks, pending.total, pending.hash, pending.count = {}, nil, nil, 0
            local kind = pending.mode or "Q"
            self.callbacks.send(
                ("%s|%s|%s|%d"):format(kind, ticket, pending.owner, pending.offset),
                peer,
                now
            )
            return true
        end
    end
    if not outgoing then
        local queued = table.remove(self.replies, 1)
        if queued and now - queued.at < TRANSFER_LIFETIME then
            self:startReply(queued, now)
            outgoing = self.outgoing
        end
    end
    for _, queued in ipairs(self.replies) do
        if not queued.notified and (not outgoing or not outgoing.notified) then
            queued.notified = self.callbacks.send("B|" .. queued.ticket, queued.sender, now) == "sent"
            if outgoing then
                outgoing.notified = true
            end
            return true
        end
    end
    if outgoing then
        outgoing.notified = false
        local index = outgoing.index
        local payload = outgoing.body:sub((index - 1) * CHUNK + 1, index * CHUNK)
        local message = ("D|%s|%d|%d|%s|%s"):format(
            outgoing.ticket,
            index,
            outgoing.total,
            outgoing.hash,
            payload
        )
        local result = self.callbacks.send(message, outgoing.peer, now)
        if result == "sent" then
            outgoing.index, outgoing.retries = index + 1, 0
            if index == outgoing.total then
                self.outgoing = nil
            end
        elseif result == "throttled" and outgoing.retries < 2 then
            outgoing.retries = outgoing.retries + 1
        else
            self.outgoing = nil
        end
        return true
    end
end

local function pin(profile)
    if not profile or not profile.recipes then
        return profile
    end
    local snapshot = {}
    for key, value in pairs(profile) do
        snapshot[key] = value
    end
    snapshot.recipes = {}
    for profession, group in pairs(profile.recipes) do
        local values = {}
        for id, recipe in pairs(group.values) do
            values[id] = recipe
        end
        snapshot.recipes[profession] = { name = group.name, values = values }
    end
    return snapshot
end

function ProfileSync:startReply(job, now)
    local sender, owner, offset = job.sender, job.owner, job.offset
    local profile, owners, link
    if offset == 0 then
        profile, owners, link = self.callbacks.readLocal(owner, offset)
        profile = pin(profile)
        local count, oldest, oldestAt = 0, nil, now
        for peer, row in pairs(self.sessions) do
            if row.expires <= now then
                self.sessions[peer] = nil
            else
                count = count + 1
                if row.at <= oldestAt then
                    oldest, oldestAt = peer, row.at
                end
            end
        end
        if count >= 4 and not self.sessions[sender] then
            self.sessions[oldest] = nil
        end
        self.sessions[sender] =
            { owner = owner, profile = profile, at = now, expires = now + TRANSFER_LIFETIME }
    else
        local session = self.sessions[sender]
        if not session or session.owner ~= owner or now >= session.expires then
            return
        end
        profile = session.profile
        session.expires = now + TRANSFER_LIFETIME
    end
    local ok, body = pcall(Codec.encode, profile or {}, owners, offset, link, job.compact)
    if ok and body then
        self.outgoing = {
            peer = sender,
            ticket = job.ticket,
            body = body,
            hash = checksum(body),
            total = math.ceil(#body / CHUNK),
            index = 1,
            retries = 0,
            expires = now + TRANSFER_LIFETIME,
        }
    end
end

function ProfileSync:reply(ticket, owner, offset, sender, now, compact)
    offset = tonumber(offset)
    if not addon.isHex(ticket, 16) or not addon.isGUID(owner) or not addon.isInteger(offset, 0, 16384) then
        return
    end
    local job =
        { ticket = ticket, owner = owner, offset = offset, sender = sender, at = now, compact = compact }
    for i, queued in ipairs(self.replies) do
        if queued.sender == sender then
            if queued.owner == owner and queued.offset == offset then
                self.replies[i] = job
            end
            return
        end
    end
    if (self.replied[sender] or 0) > now or #self.replies >= 4 then
        return
    end
    self.replied[sender] = now + 12
    if self.outgoing or #self.replies > 0 then
        self.replies[#self.replies + 1] = job
    else
        self:startReply(job, now)
    end
end

function ProfileSync:finishPage(pending, hash, sender, now)
    local body, at = table.concat(pending.chunks), self.callbacks.serverTime()
    self.pending = nil
    if at and checksum(body) == hash then
        local profile = Codec.decode(body, at)
        if profile then
            local nextOffset = profile.nextOffset
            profile.nextOffset = nil
            self.callbacks.accept(pending.owner, profile, sender, at, not nextOffset, pending.startedAt)
            if nextOffset and nextOffset > pending.offset and pending.pages < 16 then
                pending.offset, pending.pages = nextOffset, pending.pages + 1
                pending.expires = math.max(now + 1, pending.requestedAt + 14)
                pending.nextPage, pending.retried = true, false
                pending.ticket, pending.chunks, pending.count = nil, {}, 0
                self.pending = pending
            end
        end
    end
end

function ProfileSync:receiveChunk(message, sender, now)
    local pending = self.pending
    if not pending or pending.peer ~= sender or now >= pending.expires then
        return
    end
    local received, index, total, hash, part = message:match("^D|([0-9a-f]+)|(%d+)|(%d+)|([0-9a-f]+)|(.+)$")
    index, total = tonumber(index), tonumber(total)
    if
        received ~= pending.ticket
        or not addon.isInteger(total, 1, MAX_CHUNKS)
        or not addon.isInteger(index, 1, total)
        or not addon.isHex(hash, 8)
        or #part > CHUNK
        or (index < total and #part ~= CHUNK)
    then
        return
    end
    if pending.total and (total ~= pending.total or hash ~= pending.hash) then
        return
    end
    if not pending.total then
        pending.total, pending.hash, pending.limitAt = total, hash, now + TRANSFER_LIFETIME
    end
    if pending.chunks[index] then
        return
    end
    pending.chunks[index] = part
    pending.count = pending.count + 1
    pending.expires = math.min(pending.limitAt, now + 18)
    if pending.count == total then
        self:finishPage(pending, hash, sender, now)
    end
end

function ProfileSync:receive(message, sender, now)
    if type(message) ~= "string" or #message > addon.Wire.maxBytes or message:find("[^ -~]") then
        return
    end
    local kind, ticket, owner, offset = message:match("^([QCV])|([0-9a-f]+)|([^|]+)|(%d+)$")
    if kind then
        self:reply(ticket, owner, offset, sender, now, kind == "V" and "V" or kind == "C")
    elseif message:sub(1, 2) == "B|" then
        local pending = self.pending
        if pending and pending.peer == sender and pending.ticket == message:sub(3) and pending.count == 0 then
            pending.expires = math.max(pending.expires, pending.requestedAt + TRANSFER_LIFETIME)
        end
    else
        self:receiveChunk(message, sender, now)
    end
end
