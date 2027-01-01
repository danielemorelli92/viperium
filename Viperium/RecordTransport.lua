local _, addon = ...
local Records = addon.RecordWire
local Transport = {}
Transport.__index = Transport
addon.RecordTransport = Transport

function Transport.new(core, service, codec)
    return setmetatable({
        core = core,
        service = service,
        codec = codec,
        queue = {},
        fragments = addon.FragmentBuffer.new(36, 6),
        outbox = addon.Outbox.new(core, codec.prefix),
        turns = addon.ReplyTurns.new(core, function(...)
            return service:recover(...)
        end),
    }, Transport)
end

function Transport:enqueue(packets, recipient, key)
    if packets and not recipient and packets[1] ~= "H" and key ~= false then
        return self.outbox:enqueue(packets, nil, key)
    end
    if not packets or #self.queue >= 120 then
        return false
    end
    if packets[1] == "H" then
        addon.Silence.asks(self.core, self.codec.prefix)
        -- One question is enough, however long it waits to leave.
        for _, batch in ipairs(self.queue) do
            if batch.packets[1] == "H" then
                return true
            end
        end
    end
    self.queue[#self.queue + 1] = { packets = packets, recipient = recipient, position = 1 }
    return true
end

function Transport:tick(now, allowed)
    self.turns:tick(now)
    return allowed and self.outbox:drain(self.queue, now)
end

function Transport:snapshot(message, sender, now, at, channel)
    local digest, index, total, part = Records.fragment(message, self.codec.maxParts)
    if not digest then
        return
    end
    local key = sender .. ":" .. channel .. ":" .. digest
    local body = self.fragments:push(key, sender, digest, index, total, part, now)
    local record = body and self.codec.unpack(body, at)
    if record then
        local accepted = self.service:acceptSnapshot(record, sender, at, channel)
        if accepted and addon.DebugLog and self.codec.appliedEvent then
            addon.DebugLog.event(self.codec.appliedEvent)
        end
    end
end

function Transport:receive(message, channel, sender, now)
    if not Records.packet(message) then
        return
    end
    local at = self.core.platform:serverTime()
    if not at then
        return
    end
    if message == "H" and channel == "GUILD" then
        self.turns:ask(sender, now, at)
    elseif addon.Silence.receive(self.core, self.codec.prefix, message, channel, sender, now) then
        return
    elseif message:sub(1, 2) == "D|" then
        self:snapshot(message, sender, now, at, channel)
    elseif self.codec.decodeAction then
        local lead, action = self.codec.decodeAction(message, at)
        if lead then
            self.service:acceptAction(lead, action, sender, at, channel, now)
        end
    end
end
