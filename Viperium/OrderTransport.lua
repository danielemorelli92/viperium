local _, addon = ...
-- The queues of the orders: the changes that must arrive, the answers to who asks,
-- one at a time, and the snapshots put together from their packets.
local Codec = addon.OrderWire
local Transport = {}
Transport.__index = Transport
addon.OrderTransport = Transport

function Transport.new(core, service)
    return setmetatable({
        core = core,
        service = service,
        queue = {},
        fragments = addon.FragmentBuffer.new(32, 4),
        outbox = addon.Outbox.new(core, Codec.prefix),
        turns = addon.ReplyTurns.new(core, function(...)
            return service:reply(...)
        end),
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
    self.turns:tick(now)
    return allowed and self.outbox:drain(self.queue, now)
end

function Transport:snapshot(packet, channel, sender, now, serverTime)
    local kind, id, revision, index, total, checksum, part = Codec.decode(packet)
    if not kind or (kind == "P" and channel ~= "WHISPER") then
        return
    end
    local previous = self.service:get(sender, id)
    if previous and not previous.copied and revision <= previous.revision then
        return
    end
    local key = table.concat({ sender, kind, id, revision }, "|")
    local body = self.fragments:push(key, sender, checksum, index, total, part, now)
    local order = body and Codec.unpack(body, id, revision, sender, serverTime)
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
    elseif lead == "L" and channel == "WHISPER" then
        addon.OrderAudit.reply(self.service, message, sender, now)
    elseif lead == "J" and channel == "WHISPER" then
        addon.OrderAudit.receive(self.service, message, sender, now, serverTime)
    elseif lead == "R" then
        local profession, revision, flag = message:match("^R|(%d+)|(%d+)|([01])$")
        profession = Codec.number(profession, 1, 4294967295)
        revision = Codec.number(revision, 1, 4294967295)
        if profession and revision then
            self.service:acceptRegistration(sender, profession, revision, flag == "1")
        end
    elseif message == "H" and channel == "GUILD" then
        self.turns:ask(sender, now, serverTime)
    end
end
