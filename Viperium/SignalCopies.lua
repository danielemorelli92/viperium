local _, addon = ...
-- The planned searches of authors who are offline: asked to a member who has
-- them, kept in memory and shown as a copy until the author is back.
local Model, Codec = addon.SignalModel, addon.SignalWire
local Copies = {}
Copies.__index = Copies
addon.SignalCopies = Copies

local maxCopies, maxPackets, maxQueries = 12, 12, 2

function Copies.new(service)
    return setmetatable({ service = service, rows = {}, queries = 0, attempts = 0 }, Copies)
end

function Copies:query(now)
    local core = self.service.core
    local candidates = {}
    for guid, expiry in pairs(core.sync and core.sync.peers or {}) do
        local member = core.roster.members[guid]
        if expiry > now and member and member.target and member.presence == "memberStatusOnline" then
            candidates[#candidates + 1] = guid
        end
    end
    -- A different one for each member who asks: each answers once in ten seconds.
    local order = {}
    for _, guid in ipairs(candidates) do
        order[guid] =
            addon.GuildCopyRecords.digest({ kind = "", actor = guid, id = core.character, stamp = "" })
    end
    table.sort(candidates, function(a, b)
        return order[a] < order[b]
    end)
    local peer = candidates[math.min(self.queries + 1, #candidates)]
    if peer and peer ~= self.peer and self.service.transport:enqueue({ "K" }, peer) then
        self.peer, self.deadline = peer, now + 90
        self.queries = self.queries + 1
        return true
    end
end

function Copies:tick(now)
    if not self.nextQuery or now < self.nextQuery then
        return
    end
    local sent = self:query(now)
    self.attempts = self.attempts + 1
    self.nextQuery = self.attempts < 4 and self.queries < maxQueries and now + (sent and 95 or 35) or nil
end

function Copies:respond(peer, now, at)
    local service = self.service
    local core = service.core
    if now < (self.nextReply or 0) or (core.sync.peers[peer] or 0) <= now then
        return
    end
    self.nextReply = now + 10
    local ready = {}
    for _, row in pairs(service:data() or {}) do
        if row.start > 0 and Model.active(row, at) and addon.RelayRecords.offline(core, row.owner) then
            ready[#ready + 1] = row
        end
    end
    table.sort(ready, function(left, right)
        if left.start ~= right.start then
            return left.start < right.start
        end
        return Model.key(left) < Model.key(right)
    end)
    local packets = 0
    for _, row in ipairs(ready) do
        local frames = Codec.fragments(row)
        if packets + #frames <= maxPackets then
            for index, frame in ipairs(frames) do
                frames[index] = "Y" .. frame:sub(2)
            end
            if service.transport:enqueue(frames, peer) then
                packets = packets + #frames
            end
        end
    end
end

function Copies:requested(peer, now)
    return peer == self.peer and now and now < (self.deadline or 0)
end

function Copies:accept(row, peer, at)
    local service = self.service
    local core, key = service.core, Model.key(row)
    if
        not self:requested(peer, core.platform:time())
        or not Model.active(row, at)
        or row.start == 0
        or not addon.RelayRecords.offline(core, row.owner)
        or (service:data() or {})[key]
    then
        return false
    end
    local previous, count = self.rows[key], 0
    if previous and previous.revision >= row.revision then
        return false
    end
    for id, candidate in pairs(self.rows) do
        if not Model.active(candidate, at) then
            self.rows[id] = nil
        else
            count = count + 1
        end
    end
    if not previous and count >= maxCopies then
        return false
    end
    row.copy = peer
    self.rows[key], service.listCache = row, nil
    return true
end
