local _, addon = ...
local Codec = addon.ProfileCodec
local ProfileSync = { prefix = "VIPERIUM-P2" }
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

function ProfileSync.new(core)
    return setmetatable({ core = core, asked = {}, replied = {}, sources = {} }, ProfileSync)
end

function ProfileSync:request(owner, now)
    local core = self.core
    local member = core.roster.members[owner]
    if
        not member
        or not member.target
        or owner == core.identity.guid
        or (self.asked[owner] or 0) > now
        or (self.pending and self.pending.owner == owner)
    then
        return
    end
    local candidates = {}
    if member.presence ~= "memberStatusOffline" then
        candidates[#candidates + 1] = owner
    end
    local source = self.sources[owner]
    if source and core.roster.members[source] and source ~= owner then
        candidates[#candidates + 1] = source
    end
    for _, candidate in ipairs(core.roster.namedMembers) do
        local guid = candidate.guid
        if
            guid ~= owner
            and guid ~= source
            and core.sync.peers[guid]
            and candidate.presence ~= "memberStatusOffline"
        then
            candidates[#candidates + 1] = guid
            if #candidates >= 4 then
                break
            end
        end
    end
    if #candidates > 0 then
        self.asked[owner] = now + 30
        self.pending = { owner = owner, candidates = candidates, index = 0, expires = now }
    end
end

function ProfileSync:send(message, peer, now)
    local core = self.core
    local member = core.roster.members[peer]
    if not member or not member.target or not core:transportReady() then
        return "dropped"
    end
    local result = core.platform:send(message, "WHISPER", member.target, ProfileSync.prefix)
    core.sync.nextSend = now + (result == "throttled" and 2 or 0.75)
    return result
end

function ProfileSync:tick(now)
    local policy = self.core.sync
    local outgoing, pending = self.outgoing, self.pending
    if outgoing and now >= outgoing.expires then
        self.outgoing, outgoing = nil, nil
    end
    if now < policy.nextSend or #policy.queue > 0 then
        return
    end
    if pending and now >= pending.expires then
        if pending.nextPage then
            pending.nextPage = nil
        elseif (pending.count or 0) > 0 and not pending.retried then
            pending.retried = true
        else
            pending.index, pending.retried = pending.index + 1, false
            pending.offset, pending.pages = 0, 0
        end
        local peer = pending.candidates[pending.index]
        if not peer then
            self.pending = nil
        else
            local ticket = self.core.platform:nonce(pending.owner .. ":" .. tostring(pending.index))
            pending.peer, pending.ticket, pending.expires = peer, ticket, now + 8
            pending.requestedAt = now
            pending.chunks, pending.total, pending.hash, pending.count = {}, nil, nil, 0
            self:send(("Q|%s|%s|%d"):format(ticket, pending.owner, pending.offset), peer, now)
            return
        end
    end
    if outgoing then
        local index = outgoing.index
        local payload = outgoing.body:sub((index - 1) * CHUNK + 1, index * CHUNK)
        local message = ("D|%s|%d|%d|%s|%s"):format(
            outgoing.ticket,
            index,
            outgoing.total,
            outgoing.hash,
            payload
        )
        local result = self:send(message, outgoing.peer, now)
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
    end
end

function ProfileSync:receive(message, sender, now)
    if type(message) ~= "string" or #message > addon.Wire.maxBytes or message:find("[^ -~]") then
        return
    end
    local ticket, owner, offset = message:match("^Q|([0-9a-f]+)|([^|]+)|(%d+)$")
    if ticket then
        offset = tonumber(offset)
        if
            not addon.isHex(ticket, 16)
            or not addon.isGUID(owner)
            or not addon.isInteger(offset, 0, 16384)
            or self.outgoing
            or (self.replied[sender] or 0) > now
        then
            return
        end
        self.replied[sender] = now + 12
        -- Return only observations collected on this installation.
        local core = self.core
        local profile = core:localProfile(owner)
        local owners = {}
        if offset == 0 and owner == core.identity.guid then
            for _, member in ipairs(core.roster.namedMembers) do
                if member.guid ~= owner and core:localProfile(member.guid) then
                    owners[#owners + 1] = member.guid
                    if #owners == 16 then
                        break
                    end
                end
            end
        end
        local link
        if profile and offset == 0 and core.guild.characterLinksAt then
            local role, main = core:characterLink(owner)
            link = { observedAt = core.guild.characterLinksAt, main = role and main.guid or nil }
        end
        local ok, body = pcall(Codec.encode, profile or {}, owners, offset, link)
        if ok and body then
            self.outgoing = {
                peer = sender,
                ticket = ticket,
                body = body,
                hash = checksum(body),
                total = math.ceil(#body / CHUNK),
                index = 1,
                retries = 0,
                expires = now + TRANSFER_LIFETIME,
            }
        end
        return
    end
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
        local body, at = table.concat(pending.chunks), self.core.platform:serverTime()
        self.pending = nil
        if at and checksum(body) == hash then
            local profile = Codec.decode(body, at)
            if profile then
                local nextOffset = profile.nextOffset
                if pending.owner == sender then
                    for _, guid in ipairs(profile.owners or {}) do
                        if guid ~= self.core.identity.guid and self.core.roster.members[guid] then
                            self.sources[guid] = sender
                        end
                    end
                end
                profile.owners = nil
                profile.nextOffset = nil
                self.core:applyMemberProfile(pending.owner, profile, sender, at)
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
end
