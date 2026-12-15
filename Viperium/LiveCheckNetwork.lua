local _, addon = ...
local Network = { prefix = "VIPERIUM-TEST1" }
Network.__index = Network
addon.LiveCheckNetwork = Network

local Records = addon.RecordWire
local protocol = "1"
local helloInterval = 30
local retryInterval = 8
local peerLifetime = 100
local maxPeers = 6

function Network.new(core)
    return setmetatable({ core = core }, Network)
end

function Network:start(report)
    report = report and report.network and report
    self.report, self.peers, self.group = report, {}, nil
    self.nextHello, self.registerAt = 0, 0
    self.owner = self.core.character
    self.scope = self.core.identity and self.core.identity.key
    self.registered = nil
    self.result = report and report.network
    local result = self.result
    self.finished = result
        and (
            (result.role == 1 and result.ready)
            or (result.role == 2 and result.delivered)
            or (result.role == 3 and result.recovered)
        )
end

function Network:active()
    local at = self.report and self.core.platform:serverTime()
    return at and at >= self.report.started and at <= self.report.started + addon.LiveChecks.duration
end

function Network:send(body, recipient)
    local result = self.core:sendAddon(body, recipient, Network.prefix)
    if result == "sent" or result == "failed" or result == "throttled" then
        self.result[result] = math.min(9999, (self.result[result] or 0) + 1)
    end
    return result == "sent"
end

function Network:selectGroup(now)
    local roles = { { guid = self.owner, token = self.report.ticket } }
    for guid, row in pairs(self.peers) do
        if row.hello + peerLifetime > now then
            if row.token == self.report.ticket or not row.ack then
                return
            end
            roles[#roles + 1] = { guid = guid, token = row.token }
        end
    end
    if #roles ~= 3 then
        return
    end
    table.sort(roles, function(a, b)
        return a.token < b.token
    end)
    if roles[1].token == roles[2].token or roles[2].token == roles[3].token then
        return
    end
    local id = addon.sha256(roles[1].token .. roles[2].token .. roles[3].token):sub(1, 16)
    local body = ("Viperium synthetic record %s %s"):format(id, ("offline-recovery|"):rep(23))
    local role
    for index, row in ipairs(roles) do
        if row.guid == self.owner then
            role = index
        end
    end
    local frames = Records.frames(body, 3)
    self.group = {
        id = id,
        roles = roles,
        role = role,
        body = body,
        frames = frames,
        digest = addon.sha256(body):sub(1, 16),
        parts = {},
        nextStep = 0,
    }
    self.result.role = role
end

local function offline(core, guid)
    local member = core.roster.members[guid]
    return member and member.presence == "memberStatusOffline"
end

function Network:groupTick(now)
    local group = self.group
    local source, cache, verifier = group.roles[1].guid, group.roles[2].guid, group.roles[3].guid
    if now < group.nextStep then
        return false
    end
    local lead, target
    if group.role == 1 and not group.ready then
        lead, target = "F", cache
    elseif group.role == 2 and group.cached and not group.delivered then
        if group.request and offline(self.core, source) then
            lead, target = "L", verifier
        else
            lead, target = "V", verifier
        end
    elseif group.role == 3 and group.cacheReady then
        if group.received then
            lead, target = "X", cache
        elseif not offline(self.core, source) then
            group.offlineSince = nil
            lead, target = "K", source
        else
            group.offlineSince = group.offlineSince or now
            if now - group.offlineSince >= 2 then
                self.result.sourceOffline = true
                lead, target = "Q", cache
            end
        end
    end
    if not lead then
        return false
    end
    local packet = lead .. "|" .. group.id
    if lead == "F" or lead == "L" then
        local index = group.position or 1
        group.position = index
        if self:send(packet .. "|" .. group.frames[index], target) then
            if index < #group.frames then
                group.position = index + 1
                group.nextStep = now + 0.5
            else
                group.position, group.nextStep = nil, now + retryInterval
                if lead == "L" then
                    group.relaySent, self.result.relaySent = true, true
                end
            end
        else
            group.nextStep = now + 2
        end
    else
        local ok = self:send(packet, target)
        if ok and lead == "X" then
            group.confirmations = (group.confirmations or 0) + 1
            self.finished = group.confirmations == 3
        elseif ok and lead == "Q" then
            group.requested = true
        end
        group.nextStep = now + (lead == "V" and 16 or retryInterval)
    end
    return true
end

function Network:tick(now, allowed)
    if self.finished or not self.report or not self:active() then
        return false
    end
    if self.owner ~= self.core.character or self.scope ~= self.core.identity.key then
        local changed = (self.owner and self.owner ~= self.core.character)
            or (self.scope and self.scope ~= self.core.identity.key)
        if changed then
            self.report.network = {}
        end
        self:start(self.report)
    end
    if not self.registered and now >= self.registerAt then
        self.registerAt = now + 30
        self.registered = self.core.platform:register(Network.prefix)
        self.result.prefix = self.registered or nil
    end
    if not self.registered or not allowed then
        return false
    end
    if now >= self.nextHello then
        local sent = self:send("H|" .. protocol .. "|" .. self.report.ticket)
        self.nextHello = now + (sent and helloInterval or retryInterval)
        return true
    end
    local count = 0
    for guid, row in pairs(self.peers) do
        if row.hello + peerLifetime <= now then
            self.peers[guid] = nil
        else
            if row.ack then
                count = count + 1
            end
            if row.reply and now >= (row.nextReply or 0) then
                row.reply = not self:send("R|" .. self.report.ticket .. "|" .. row.token, guid)
                row.nextReply = now + 2
                return true
            end
            if not row.ack and now >= (row.nextProbe or 0) then
                if self:send("P|" .. self.report.ticket .. "|" .. row.token, guid) then
                    row.asked = true
                end
                row.nextProbe = now + retryInterval
                return true
            end
        end
    end
    self.result.peers = math.max(self.result.peers or 0, count)
    if not self.group then
        self:selectGroup(now)
    end
    return self.group and self:groupTick(now) or false
end

function Network:hello(token, guid, now)
    if not addon.isHex(token, 16) or token == self.report.ticket then
        return
    end
    local row = self.peers[guid]
    if not row then
        local count = 0
        for other, existing in pairs(self.peers) do
            if existing.hello + peerLifetime <= now then
                self.peers[other] = nil
            else
                count = count + 1
            end
        end
        if count >= maxPeers then
            return
        end
    end
    if row and row.token == token then
        row.hello = now
    else
        self.peers[guid] = { token = token, hello = now }
    end
    self.result.guild = true
end

local function acceptFragment(group, packet)
    local digest, index, total, part = Records.fragment(packet, 3)
    if digest ~= group.digest or total ~= #group.frames or group.parts[index] then
        return false
    end
    -- The synthetic payload is known beforehand. A conflicting fragment must not
    -- prevent subsequent valid frames from completing the same run.
    if packet ~= group.frames[index] then
        return false
    end
    group.parts[index] = part
    for step = 1, total do
        if not group.parts[step] then
            return false
        end
    end
    return table.concat(group.parts) == group.body
end

function Network:receive(message, channel, guid, now)
    if
        self.finished
        or not self.registered
        or not self:active()
        or not Records.packet(message)
        or guid == self.owner
    then
        return
    end
    if channel == "GUILD" then
        local version, token = message:match("^H|(%d+)|([a-f0-9]+)$")
        if version == protocol then
            self:hello(token, guid, now)
        end
        return
    end
    if channel ~= "WHISPER" then
        return
    end
    local pair, from, to = message:match("^([PR])|([a-f0-9]+)|([a-f0-9]+)$")
    if pair then
        local row = self.peers[guid]
        if row and row.token == from and to == self.report.ticket then
            if pair == "P" then
                row.reply = true
            elseif row.asked then
                row.ack = true
            end
        end
        return
    end
    local lead, id, body = message:match("^([FLVKQX])|([0-9a-f]+)(.*)$")
    local group = self.group
    if not group or group.id ~= id then
        return
    end
    local source, cache, verifier = group.roles[1].guid, group.roles[2].guid, group.roles[3].guid
    if lead == "F" and guid == source and group.role == 2 and body:sub(1, 1) == "|" then
        if not group.cached and acceptFragment(group, body:sub(2)) then
            group.cached, self.result.cached = true, true
        end
    elseif lead == "L" and guid == cache and group.role == 3 and body:sub(1, 1) == "|" then
        if
            not group.received
            and group.requested
            and offline(self.core, source)
            and acceptFragment(group, body:sub(2))
        then
            group.received, self.result.recovered = true, true
        end
    elseif body == "" then
        if lead == "V" and guid == cache and group.role == 3 then
            group.cacheReady, self.result.cacheReady = true, true
        elseif lead == "K" and guid == verifier and group.role == 1 then
            group.ready, self.result.ready = true, true
        elseif
            lead == "Q"
            and guid == verifier
            and group.role == 2
            and group.cached
            and not group.delivered
        then
            group.request = true
        elseif lead == "X" and guid == verifier and group.role == 2 and group.relaySent then
            group.delivered, self.result.delivered, self.finished = true, true, true
        end
    end
end
