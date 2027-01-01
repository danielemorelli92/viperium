local _, addon = ...
local Codec = addon.ProfileCodec
local ProfileSync = { prefix = "VIPERIUM-P3" }
ProfileSync.__index = ProfileSync
addon.ProfileSync = ProfileSync

local CHUNK = 168
local MAX_CHUNKS = math.ceil(Codec.maxBytes / CHUNK)
local TRANSFER_LIFETIME = 840
local QUESTION_PAUSE = 14

local function checksum(body)
    local a, b = 1, 0
    for i = 1, #body do
        a = (a + body:byte(i)) % 65521
        b = (b + a) % 65521
    end
    return ("%04x%04x"):format(b, a)
end

function ProfileSync.new(callbacks)
    return setmetatable({
        callbacks = callbacks,
        requests = {},
        asked = {},
        silences = {},
        nextQuestion = {},
        replied = {},
        replies = {},
        sessions = {},
    }, ProfileSync)
end

-- The requests go side by side, each with the member it is asking. First the
-- pages of who is in the game to answer, then what the background reads, then
-- the guesses: for an absent member others are asked who may play that character
-- too, and most of them stay silent. Only the other guesses wait for these.
local ORDER = { page = 1, background = 2, guess = 3 }
local LIMITS = { page = 8, background = 3, guess = 8 }

-- The background reads one profile at a time, besides those that wait in the
-- queue of a busy member.
local function backgroundTaken(requests)
    for _, request in ipairs(requests) do
        if request.kind == "background" and not request.queued then
            return true
        end
    end
    return false
end

--- Asks for the profile of `owner` the `candidates`, one after the other.
--- `kind`: "page", "background" or "guess".
function ProfileSync:request(owner, now, candidates, kind)
    kind = kind or "page"
    local requests, silence = self.requests, self.silences[owner]
    if
        #candidates == 0
        or (kind == "background" and (backgroundTaken(requests) or silence and silence.till > now))
    then
        return
    end
    local former, count, oldest, position = nil, 0, nil, 1
    for index, request in ipairs(requests) do
        if request.owner == owner then
            former = index
        end
        if request.kind == kind then
            count = count + 1
            oldest = oldest or request.count == 0 and index or nil
        end
        if ORDER[request.kind] <= ORDER[kind] then
            position = index + 1
        end
    end
    if former and (kind == "guess" or requests[former].kind ~= "guess") then
        return
    elseif former then
        -- The absent member came in: nobody has to guess any more.
        table.remove(requests, former)
    elseif (self.asked[owner] or 0) > now then
        return
    end
    if count >= LIMITS[kind] then
        if kind == "background" or not oldest then
            return
        end
        -- The page opened last counts more than the first one still unanswered.
        self.asked[table.remove(requests, oldest).owner] = nil
        position = position - 1
    end
    self.asked[owner] = now + 30
    table.insert(requests, position, {
        owner = owner,
        kind = kind,
        candidates = candidates,
        index = 0,
        offset = 0,
        count = 0,
        expires = now,
    })
end

-- Whether a member can be asked now. They answer the same reader once every
-- twelve seconds, and keep a profile of several pages for one question only.
function ProfileSync:canAsk(peer, request, now)
    if (self.nextQuestion[peer] or 0) > now then
        return false
    end
    for _, other in ipairs(self.requests) do
        if other ~= request and other.peer == peer and (now < other.expires or other.offset > 0) then
            return false
        end
    end
    return true
end

-- The first request that waits for nobody: its next page, once more to the
-- same member, or the next candidate. True when a turn to send was used.
function ProfileSync:ask(now)
    local position = 1
    while self.requests[position] do
        local request = self.requests[position]
        local again = request.nextPage or request.ticket and not request.retried
        local peer = request.candidates[request.index + (again and 0 or 1)]
        if now >= request.expires and not peer then
            table.remove(self.requests, position)
            self:unanswered(request, now)
        elseif now >= request.expires and self:canAsk(peer, request, now) then
            if request.nextPage then
                request.nextPage = nil
            elseif again then
                request.retried = true
            else
                request.index, request.retried = request.index + 1, false
                request.offset, request.pages = 0, 0
            end
            local ticket = self.callbacks.nonce(request.owner, request.index)
            request.peer, request.ticket, request.expires = peer, ticket, now + 15
            request.requestedAt, request.queued = now, nil
            if request.offset == 0 then
                request.startedAt = now
            end
            request.chunks, request.total, request.hash, request.count = {}, nil, nil, 0
            self.nextQuestion[peer] = now + QUESTION_PAUSE
            self.callbacks.send(("V|%s|%s|%d"):format(ticket, request.owner, request.offset), peer, now)
            return true
        else
            position = position + 1
        end
    end
end

-- A member in the game who does not answer is left alone by the background,
-- each time for longer: the others are read meanwhile.
function ProfileSync:unanswered(request, now)
    if request.kind ~= "guess" then
        local silence = self.silences[request.owner]
        local pause = math.min(silence and 2 * silence.pause or 30, 600)
        self.silences[request.owner] = { pause = pause, till = now + pause }
    end
end

function ProfileSync:tick(now, canSend)
    local outgoing = self.outgoing
    if outgoing and now >= outgoing.expires then
        self.outgoing, outgoing = nil, nil
    end
    if not canSend then
        return
    end
    if self:ask(now) then
        return true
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
    local body = addon.guard(Codec.encode, profile or {}, owners, offset, link)
    if body then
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

function ProfileSync:reply(ticket, owner, offset, sender, now)
    offset = tonumber(offset)
    if not addon.isHex(ticket, 16) or not addon.isGUID(owner) or not addon.isInteger(offset, 0, 16384) then
        return
    end
    local job = { ticket = ticket, owner = owner, offset = offset, sender = sender, at = now }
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

-- The request that waits for this ticket from this member.
function ProfileSync:awaited(ticket, sender)
    for index, request in ipairs(self.requests) do
        if request.ticket == ticket and request.peer == sender then
            return request, index
        end
    end
end

function ProfileSync:finishPage(request, position, sender, now)
    local body, at = table.concat(request.chunks), self.callbacks.serverTime()
    local profile = at and checksum(body) == request.hash and Codec.decode(body, at)
    local nextOffset = profile and profile.nextOffset
    if nextOffset and nextOffset > request.offset and request.pages < 16 then
        request.offset, request.pages = nextOffset, request.pages + 1
        request.expires = math.max(now + 1, request.requestedAt + QUESTION_PAUSE)
        request.nextPage, request.retried = true, false
        request.ticket, request.chunks, request.count = nil, {}, 0
    else
        table.remove(self.requests, position)
    end
    if profile then
        profile.nextOffset = nil
        self.silences[request.owner] = nil
        self.callbacks.accept(request.owner, profile, sender, at, not nextOffset, request.startedAt)
    else
        -- What cannot be read would come again, whole, every half minute.
        self:unanswered(request, now)
    end
end

function ProfileSync:receiveChunk(message, sender, now)
    local ticket, index, total, hash, part = message:match("^D|([0-9a-f]+)|(%d+)|(%d+)|([0-9a-f]+)|(.+)$")
    local request, position = self:awaited(ticket, sender)
    if not ticket or not request or now >= request.expires then
        return
    end
    index, total = tonumber(index), tonumber(total)
    if
        not addon.isInteger(total, 1, MAX_CHUNKS)
        or not addon.isInteger(index, 1, total)
        or not addon.isHex(hash, 8)
        or #part > CHUNK
        or (index < total and #part ~= CHUNK)
    then
        return
    end
    if request.total and (total ~= request.total or hash ~= request.hash) then
        return
    end
    if not request.total then
        request.total, request.hash, request.limitAt = total, hash, now + TRANSFER_LIFETIME
    end
    if request.chunks[index] then
        return
    end
    request.chunks[index] = part
    request.count = request.count + 1
    request.expires = math.min(request.limitAt, now + 18)
    if request.count == total then
        self:finishPage(request, position, sender, now)
    end
end

function ProfileSync:receive(message, sender, now)
    if type(message) ~= "string" or #message > addon.Wire.maxBytes or message:find("[^ -~]") then
        return
    end
    -- 3.0 requests always use the `V` page format; the `Q` and `C` requests
    -- of clients older than the 3.0.0 minimum are not answered.
    local ticket, owner, offset = message:match("^V|([0-9a-f]+)|([^|]+)|(%d+)$")
    if ticket then
        self:reply(ticket, owner, offset, sender, now)
    elseif message:sub(1, 2) == "B|" then
        local request = self:awaited(message:sub(3), sender)
        if request and request.count == 0 then
            if request.kind == "guess" then
                -- Busy, and perhaps with nothing to say: on to the next one.
                request.retried, request.expires = true, now
            else
                request.expires = math.max(request.expires, request.requestedAt + TRANSFER_LIFETIME)
                request.queued = true
            end
        end
    else
        self:receiveChunk(message, sender, now)
    end
end
