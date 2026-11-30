local _, addon = ...
local Outbox = {}
Outbox.__index = Outbox
addon.Outbox = Outbox

local limit, lifetime = 128, 7 * 86400

function Outbox.new(core, prefix)
    local guild, guid = core.guild, core.character
    local existing = guild.outbound and guild.outbound[guid]
    local rows = existing and existing[prefix]
    for _, row in ipairs(rows or {}) do
        row.position = 1
    end
    return setmetatable({ core = core, prefix = prefix, rows = rows }, Outbox)
end

function Outbox:canEnqueue(count, key, recipient)
    count = count or 1
    if #(self.rows or {}) + count <= limit then
        return true
    end
    if count == 1 and key then
        for _, row in ipairs(self.rows or {}) do
            if row.key == key and row.recipient == recipient then
                return true
            end
        end
    end
    self.core.outboxFull = (self.core.outboxFull or 0) + 1
    return false
end

function Outbox:enqueue(packets, recipient, key)
    local core = self.core
    local at = core.platform:serverTime()
    if not at or not packets or #packets == 0 then
        return false
    end
    if not self.rows then
        local guild, guid = core.guild, core.character
        guild.outbound = guild.outbound or {}
        guild.outbound[guid] = guild.outbound[guid] or {}
        self.rows = {}
        guild.outbound[guid][self.prefix] = self.rows
    end
    key = key or packets[1]
    for _, row in ipairs(self.rows) do
        if row.key == key and row.recipient == recipient then
            if row.packets[1] ~= packets[1] then
                row.packets, row.position, row.at, row.failures, row.retryAt = packets, 1, at, 0, nil
            end
            return true
        end
    end
    if not self:canEnqueue() then
        return false
    end
    self.rows[#self.rows + 1] =
        { packets = packets, recipient = recipient, key = key, position = 1, at = at, failures = 0 }
    return true
end

function Outbox:tick(now)
    if not self.rows or #self.rows == 0 or (self.checkAt and now < self.checkAt) then
        return false
    end
    local at = self.core.platform:serverTime()
    if not at then
        return false
    end
    local index = 1
    while index <= #self.rows do
        local row = self.rows[index]
        if at - row.at > lifetime or (row.recipient and not self.core.roster.members[row.recipient]) then
            table.remove(self.rows, index)
        elseif not row.retryAt or at >= row.retryAt then
            local result = self.core:sendAddon(row.packets[row.position], row.recipient, self.prefix)
            if result == "sent" then
                row.position = row.position + 1
                if row.position > #row.packets then
                    table.remove(self.rows, index)
                end
            elseif result ~= "throttled" then
                row.failures = math.min(row.failures + 1, 6)
                row.position, row.retryAt = 1, at + 30 * 2 ^ (row.failures - 1)
            end
            return true
        else
            index = index + 1
        end
    end
    -- Avoid rescanning an offline recipient's pending work on every frame.
    self.checkAt = now + 1
    return false
end
