local _, addon = ...
local Buffer = {}
Buffer.__index = Buffer
addon.FragmentBuffer = Buffer

local idleLimit, lifetime = 45, 240

function Buffer.new(capacity, senderCapacity)
    return setmetatable({ entries = {}, capacity = capacity, senderCapacity = senderCapacity }, Buffer)
end

-- The codec validates fragment indices and sizes before calling this method.
function Buffer:push(key, sender, checksum, index, total, part, now)
    local entries = self.entries
    local entry = entries[key]
    if not entry or now >= entry.expires then
        local count, fromSender = 0, 0
        for otherKey, other in pairs(entries) do
            if now >= other.expires then
                entries[otherKey] = nil
            else
                count = count + 1
                if other.sender == sender then
                    fromSender = fromSender + 1
                end
            end
        end
        if count >= self.capacity or fromSender >= self.senderCapacity then
            return
        end
        entry = {
            sender = sender,
            checksum = checksum,
            total = total,
            count = 0,
            parts = {},
            deadline = now + lifetime,
        }
        entries[key] = entry
    end
    if entry.total ~= total or entry.checksum ~= checksum or entry.parts[index] then
        return
    end
    entry.expires = math.min(entry.deadline, now + idleLimit)
    entry.parts[index], entry.count = part, entry.count + 1
    if entry.count == total then
        entries[key] = nil
        local body = table.concat(entry.parts)
        if addon.sha256(body):sub(1, 16) == checksum then
            return body
        end
    end
end
