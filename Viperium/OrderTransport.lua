local _, addon = ...
local Codec = addon.OrderWire
local Transport = {}
Transport.__index = Transport
addon.OrderTransport = Transport

function Transport.new(core, service)
    return setmetatable({
        core = core,
        service = service,
        queue = {},
        incoming = {},
        incomingCount = 0,
        outbox = addon.Outbox.new(core, Codec.prefix),
    }, Transport)
end

function Transport:enqueue(packets, recipient, key)
    if key then
        return self.outbox:enqueue(packets, recipient, key)
    end
    if not packets or #self.queue >= 40 then
        return false
    end
    self.queue[#self.queue + 1] = { packets = packets, recipient = recipient, position = 1 }
    return true
end

function Transport:tick(now, allowed)
    local batch = self.queue[1]
    if not allowed or now < (self.nextSend or 0) then
        return false
    end
    if (not batch or batch.position == 1) and self.outbox:tick(now) then
        return true
    end
    if not batch then
        return false
    end
    local result = self.core:sendAddon(batch.packets[batch.position], batch.recipient, Codec.prefix)
    self.nextSend = now + (result == "throttled" and 2 or 0.5)
    if result ~= "throttled" then
        batch.position = batch.position + 1
        if result ~= "sent" or batch.position > #batch.packets then
            table.remove(self.queue, 1)
        end
    end
    return true
end

function Transport:snapshot(packet, channel, sender, now, serverTime)
    local kind, id, revision, index, total, checksum, part = Codec.decode(packet)
    if not kind or (kind == "P" and channel ~= "WHISPER") then
        return
    end
    local previous = self.service:get(sender, id)
    if previous and revision <= previous.revision then
        return
    end
    local key = table.concat({ sender, kind, id, revision }, "|")
    local buffer = self.incoming[key]
    if not buffer or now >= buffer.expires then
        local fromSender = 0
        for oldKey, old in pairs(self.incoming) do
            if now >= old.expires then
                self.incoming[oldKey] = nil
                self.incomingCount = self.incomingCount - 1
            elseif old.sender == sender then
                fromSender = fromSender + 1
            end
        end
        if fromSender >= 4 or self.incomingCount >= 32 then
            return
        end
        buffer = {
            sender = sender,
            total = total,
            checksum = checksum,
            count = 0,
            parts = {},
            expires = now + 45,
            deadline = now + 240,
        }
        self.incoming[key] = buffer
        self.incomingCount = self.incomingCount + 1
    end
    if
        buffer.total ~= total
        or buffer.checksum ~= checksum
        or buffer.parts[index]
        or now >= buffer.expires
    then
        return
    end
    buffer.expires = math.min(buffer.deadline, now + 45)
    buffer.parts[index] = part
    buffer.count = buffer.count + 1
    if buffer.count ~= buffer.total then
        return
    end
    self.incoming[key] = nil
    self.incomingCount = self.incomingCount - 1
    local body = table.concat(buffer.parts)
    if addon.sha256(body):sub(1, 16) ~= checksum then
        return
    end
    local order = Codec.unpack(body, id, revision, sender, serverTime)
    if
        order
        and ((kind == "S" and not order.target) or (kind == "P" and order.target == self.core.character))
    then
        self.service:acceptSnapshot(order)
    end
end

function Transport:receive(message, channel, sender, now)
    if type(message) ~= "string" or #message > addon.Wire.maxBytes or message:find("[^ -~]") then
        return
    end
    local serverTime = self.core.platform:serverTime()
    if not serverTime then
        return
    end
    local lead = message:sub(1, 1)
    if lead == "P" or lead == "S" then
        self:snapshot(message, channel, sender, now, serverTime)
    elseif (lead == "A" or lead == "E") and channel == "WHISPER" then
        local id, revision, action, argument, at = Codec.readAction(message)
        if id and argument.token then
            self.service:acceptEvidence(sender, id, revision, action, argument, at, serverTime)
        elseif id then
            self.service:acceptAction(sender, id, revision, action, argument, at, serverTime)
        end
    elseif lead == "T" and channel == "GUILD" then
        local owner, packet = message:match("^T|([^|]+)|(.+)$")
        if addon.isGUID(owner) then
            local id, revision, action, argument, at = Codec.readAction(packet)
            if
                id
                and action == "claim"
                and argument.quantity == 0
                and argument.row == 0
                and not argument.token
            then
                self.service:observeClaim(owner, id, revision, sender, at, serverTime)
            end
        end
    elseif lead == "K" and channel == "WHISPER" then
        local id, token, status = Codec.readEvidenceResult(message)
        if id then
            self.service:evidenceResult(sender, id, token, status, now)
        end
    elseif lead == "Q" and channel == "WHISPER" then
        local id = message:match("^Q|([a-f0-9]+)$")
        if addon.isHex(id, 16) then
            self.service:replyToOrder(sender, id, now)
        end
    elseif lead == "R" then
        local profession, revision, flag = message:match("^R|(%d+)|(%d+)|([01])$")
        profession = Codec.number(profession, 1, 4294967295)
        revision = Codec.number(revision, 1, 4294967295)
        if profession and revision then
            self.service:acceptRegistration(sender, profession, revision, flag == "1")
        end
    elseif message == "H" and channel == "GUILD" then
        self.service:reply(sender, now)
    end
end
