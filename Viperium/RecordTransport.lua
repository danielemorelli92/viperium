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
        buffers = {},
        nextSend = 0,
        outbox = addon.Outbox.new(core, codec.prefix),
    }, Transport)
end

function Transport:enqueue(packets, recipient, key)
    if packets and not recipient and packets[1] ~= "H" and key ~= false then
        return self.outbox:enqueue(packets, nil, key)
    end
    if not packets or #self.queue >= 120 then
        return false
    end
    self.queue[#self.queue + 1] = { packets = packets, recipient = recipient, position = 1 }
    return true
end

function Transport:tick(now, allowed)
    local batch = self.queue[1]
    if not allowed or now < self.nextSend then
        return false
    end
    if (not batch or batch.position == 1) and self.outbox:tick(now) then
        return true
    end
    if not batch then
        return false
    end
    local result = self.core:sendAddon(batch.packets[batch.position], batch.recipient, self.codec.prefix)
    self.nextSend = now + (result == "throttled" and 2 or 0.5)
    if result ~= "throttled" then
        batch.position = batch.position + 1
        if result ~= "sent" or batch.position > #batch.packets then
            table.remove(self.queue, 1)
        end
    end
    return true
end

function Transport:snapshot(message, sender, now, at, channel)
    local digest, index, total, part = Records.fragment(message, self.codec.maxParts)
    if not digest then
        return
    end
    local key = sender .. ":" .. channel .. ":" .. digest
    local buffer = self.buffers[key]
    if not buffer or now >= buffer.expires then
        local localCount, count = 0, 0
        for oldKey, old in pairs(self.buffers) do
            if now >= old.expires then
                self.buffers[oldKey] = nil
            else
                count = count + 1
                if old.sender == sender then
                    localCount = localCount + 1
                end
            end
        end
        if localCount >= 6 or count >= 36 then
            return
        end
        buffer = {
            sender = sender,
            total = total,
            count = 0,
            parts = {},
            expires = now + 45,
            deadline = now + 240,
        }
        self.buffers[key] = buffer
    end
    if buffer.total ~= total or buffer.parts[index] then
        return
    end
    buffer.expires = math.min(buffer.deadline, now + 45)
    buffer.parts[index] = part
    buffer.count = buffer.count + 1
    if buffer.count == total then
        self.buffers[key] = nil
        local body = table.concat(buffer.parts)
        if addon.sha256(body):sub(1, 16) == digest then
            local event = self.codec.unpack(body, at)
            if event then
                local accepted = self.service:acceptSnapshot(event, sender, at, channel)
                if accepted and addon.DebugLog then
                    if self.codec == addon.CalendarWire then
                        addon.DebugLog.event("calendar_sync_applied")
                    elseif self.codec == addon.GroupWire then
                        addon.DebugLog.event("group_sync_applied")
                    elseif self.codec == addon.CompetitionWire then
                        addon.DebugLog.event("competition_sync_applied")
                    end
                end
            end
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
        self.service:recover(sender, now, at)
    elseif message:sub(1, 2) == "D|" then
        self:snapshot(message, sender, now, at, channel)
    elseif self.codec.decodeAction then
        local lead, action = self.codec.decodeAction(message, at)
        if lead then
            self.service:acceptAction(lead, action, sender, at, channel, now)
        end
    end
end
