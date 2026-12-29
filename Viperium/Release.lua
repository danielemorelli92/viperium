local _, addon = ...
local Release = { prefix = "VIPERIUMVER1", reportLifetime = 30 * 86400 }
Release.__index = Release
addon.Release = Release

local function parse(text)
    if type(text) ~= "string" or #text > 14 then
        return
    end
    local major, minor, patch = text:match("^(%d+)%.(%d+)%.(%d+)$")
    if not major then
        return
    end
    major, minor, patch = tonumber(major), tonumber(minor), tonumber(patch)
    if major < 1 or major > 9999 or minor > 9999 or patch > 9999 then
        return
    end
    if text == ("%d.%d.%d"):format(major, minor, patch) then
        return { major = major, code = (major * 10000 + minor) * 10000 + patch, text = text }
    end
end
Release.parse = parse

local function declaration(version, minimum)
    local current, floor = parse(version), parse(minimum)
    if current and floor and current.major == floor.major and floor.code <= current.code then
        return current, floor
    end
end

function Release.new(core)
    local current, floor = declaration(addon.version, addon.minimumVersion)
    return setmetatable({
        core = core,
        current = assert(current, "Invalid release version"),
        floor = floor,
        mode = addon.debugBuild and "D" or "P",
        observed = {},
    }, Release)
end

function Release:reset()
    self.guild, self.latest, self.required, self.nextPresence = nil, nil, nil, nil
    self.record, self.adopted = nil, nil
    self.lastPresence, self.observed = nil, {}
end

local MAX_STAMP = 4294967295

local function decimal(text)
    if type(text) == "string" and #text <= 10 and text:match("^[1-9]%d*$") then
        local value = tonumber(text)
        return value <= MAX_STAMP and value or nil
    end
end

-- The administrator's latest decision wins, whether it raises or lowers the floor.
local function newerRecord(candidate, previous)
    if not previous then
        return true
    end
    if candidate.revision ~= previous.revision then
        return candidate.revision > previous.revision
    end
    if candidate.at ~= previous.at then
        return candidate.at > previous.at
    end
    return candidate.floor.code > previous.floor.code
end

function Release:bind(guild)
    if self.guild == guild then
        return
    end
    self.guild = guild
    self.latest, self.record, self.adopted = self.current, nil, nil
    local saved = guild.releasePolicy
    if type(saved) == "table" then
        local latest = parse(saved.latest)
        if latest and latest.code > self.current.code then
            self.latest = latest
        end
        local floor = parse(saved.floor)
        if
            floor
            and addon.isInteger(saved.revision, 1, MAX_STAMP)
            and addon.isInteger(saved.at, 1, MAX_STAMP)
        then
            self.record = { floor = floor, revision = saved.revision, at = saved.at }
        end
        self.adopted = parse(saved.compiled)
    end
    self:savePolicy()
end

-- The compiled floor is the build's own compatibility limit; the administrator's
-- record applies above it.
function Release:effectiveFloor()
    local record = self.record and self.record.floor
    return record and record.code > self.floor.code and record or self.floor
end

function Release:savePolicy()
    self.required = self:effectiveFloor()
    local record = self.record
    self.guild.releasePolicy = {
        latest = self.latest.text,
        required = self.required.text,
        floor = record and record.floor.text,
        revision = record and record.revision,
        at = record and record.at,
        compiled = self.adopted and self.adopted.text,
    }
    self:applyFloor()
end

function Release:applyFloor()
    local floor = self.required
    if floor and self.current.code < floor.code and not self.blocked then
        self.blocked = floor
        -- A suspended client still hears the administrator's next decision.
        local platform = self.core.platform
        self.registered = self.registered or platform:register(Release.prefix)
        platform:requestRoster()
        if self.core.onReleaseBlocked then
            self.core.onReleaseBlocked(floor.text)
        end
    end
end

function Release:encode(message)
    return "~" .. self.mode .. self.current.text .. "|" .. message
end

function Release.unwrap(packet)
    if type(packet) == "string" and #packet <= addon.Wire.maxBytes + 17 then
        local mode, text, body = packet:match("^~([DP])([%d%.]+)|(.+)$")
        return body, text, mode
    end
end

function Release:accept(packet, channel)
    if self.blocked then
        return
    end
    local body, text = Release.unwrap(packet)
    if not body or #body > addon.Wire.maxBytes or (channel ~= "GUILD" and channel ~= "WHISPER") then
        return
    end
    if text == self.current.text then
        return body
    end
    local version = parse(text)
    local floor = self.required and math.max(self.floor.code, self.required.code) or self.floor.code
    if version and version.major == self.current.major and version.code >= floor then
        return body
    end
end

-- Only the administrator's presence carries authority, so only the
-- administrator broadcasts it: once per session and again, at most every
-- PROMPT_COOLDOWN seconds, when it observes a member on an older release.
-- Members reveal their release through the envelope of their ordinary packets.
local PROMPT_COOLDOWN = 30

function Release:prompt(now)
    local nextAt = math.max(now, self.lastPresence and self.lastPresence + PROMPT_COOLDOWN or now)
    self.nextPresence = math.min(self.nextPresence or nextAt, nextAt)
end

function Release:administrator()
    local core = self.core
    return self.guild ~= nil
        and core.roster ~= nil
        and not core.roster.readOnly
        and addon.Permissions.isAdministrator(core.roster, core.character)
end

-- The administrator's client publishes a first record from the floor in force
-- and a new revision when a later build raises the compiled floor.
function Release:author(at)
    local record = self.record
    local raised = not self.adopted or self.floor.code > self.adopted.code
    if not record then
        self.record = { floor = self.required, revision = 1, at = at }
    elseif raised and self.floor.code > record.floor.code then
        self.record = { floor = self.floor, revision = record.revision + 1, at = math.max(at, record.at) }
    elseif not raised then
        return
    end
    self.adopted = self.floor
    self:savePolicy()
end

function Release:setFloor(text)
    local core = self.core
    local at, now = core.platform:serverTime(), core.platform:time()
    local floor = parse(addon.trim(text or ""))
    if
        not at
        or not now
        or not core:verified()
        or not self:administrator()
        or not floor
        or floor.major ~= self.current.major
        or floor.code > self.current.code
    then
        return "releaseFloorInvalid"
    end
    local record = self.record
    self.record = {
        floor = floor,
        -- From the time, so a new installation of the administrator comes after the old one.
        revision = math.max(at, (record and record.revision or 0) + 1),
        at = math.max(at, record and record.at or 0),
    }
    self.adopted = self.floor
    self:savePolicy()
    self.nextPresence = nil
    self:prompt(now)
    return "releaseFloorSaved"
end

function Release:tick(now)
    local core = self.core
    if not self.registered then
        if self.registerAt and now < self.registerAt then
            return
        end
        self.registered = core.platform:register(Release.prefix)
        if not self.registered then
            self.registerAt = now + 30
            return
        end
    end
    if not self:administrator() then
        return
    end
    local at = core.platform:serverTime()
    if not at then
        return
    end
    self:author(at)
    self.nextPresence = self.nextPresence or (now + 1 + math.min(8, core.platform.jitter() * 4))
    if now < self.nextPresence or not core.sync:canSendBackground(now) or not core:transportReady() then
        return
    end
    local record = self.record
    local message = table.concat({
        "V2",
        self.mode,
        self.current.text,
        record.floor.text,
        tostring(record.revision),
        tostring(record.at),
    }, "|")
    local result = core.platform:send(message, "GUILD", nil, Release.prefix)
    core.sync:paceBackground(now, result)
    if result == "sent" then
        self.lastPresence, self.nextPresence = now, math.huge
    else
        self.nextPresence = now + 15
    end
end

-- Records a member's self-reported release once per value and session.
function Release:observe(guid, text, mode, now)
    local key = text and mode and text .. mode
    if not key or self.observed[guid] == key then
        return
    end
    local version = parse(text)
    if not version then
        return
    end
    self.observed[guid] = key
    self:observeDebug(guid, version, mode)
    if version.code < self.current.code and self:administrator() then
        self:prompt(now)
    end
end

--- Whether a member runs `text` or a later release, from the packets heard
--- in this session.
function Release:runs(guid, text)
    local version = parse((self.observed[guid] or ""):sub(1, -2))
    return version ~= nil and version.code >= parse(text).code
end

function Release:observeDebug(guid, version, mode)
    local core = self.core
    if not self:canInspect() then
        return
    end
    local at = core.platform:serverTime()
    if not at then
        return
    end
    local reports = self.guild.debugReleases
    if type(reports) ~= "table" then
        reports = {}
        self.guild.debugReleases = reports
    end
    if mode == "D" then
        reports[guid] = { version = version.text, at = at }
    else
        reports[guid] = nil
    end
end

function Release:receive(packet, guid, now)
    if type(packet) ~= "string" or #packet > 60 then
        return
    end
    local mode, version, minimum, revision, at = packet:match("^V2|([DP])|([%d%.]+)|([%d%.]+)|(%d+)|(%d+)$")
    if not mode then
        return
    end
    local latest, floor = declaration(version, minimum)
    revision, at = decimal(revision), decimal(at)
    if not latest or not revision or not at then
        return
    end
    local core = self.core
    if not addon.Permissions.isAdministrator(core.roster, guid) then
        self:observe(guid, version, mode, now)
        return
    end
    local serverTime = core.platform:serverTime()
    if not serverTime or at > serverTime + 300 then
        return
    end
    self:observeDebug(guid, latest, mode)
    local candidate = { floor = floor, revision = revision, at = at }
    local newer = newerRecord(candidate, self.record)
    -- An update of the administrator changes the release, not the record.
    local newest = latest.code > self.current.code and latest or self.current
    if newer then
        self.record = candidate
    end
    if newer or newest.code ~= self.latest.code then
        self.latest = newest
        self:savePolicy()
    end
end

-- The only thing a suspended client does: hear the administrator lower the
-- floor, save it and say once that a reload brings the addon back. It sends
-- nothing, and any other packet stays ignored.
function Release:listen(prefix, packet, channel, sender)
    local core = self.core
    if not self.blocked or self.restored or prefix ~= Release.prefix or channel ~= "GUILD" then
        return
    end
    local platform = core.platform
    if not self.guild or not core.identity or not platform:matches(core.identity) then
        return
    end
    core.roster = core.roster or addon.RosterReader.read(platform, core.identity)
    local now = platform:time()
    local member = core.roster and addon.RosterReader.resolve(core.roster, sender)
    if not now or not member or not addon.Permissions.isAdministrator(core.roster, member.guid) then
        return
    end
    self:receive(packet, member.guid, now)
    if self.required.code <= self.current.code then
        self.restored = true
        if core.onReleaseRestored then
            core.onReleaseRestored()
        end
    end
end

function Release:canInspect()
    local core = self.core
    return self.guild ~= nil and core:verified() and self:administrator()
end

function Release:debugReports()
    local core = self.core
    if not self:canInspect() then
        return
    end
    local now = core.platform:serverTime()
    local rows, reports = {}, self.guild.debugReleases
    if now and type(reports) == "table" then
        for guid, row in pairs(reports) do
            local member = core.roster.members[guid]
            if
                not member
                or type(row) ~= "table"
                or not addon.isInteger(row.at, math.max(1, now - Release.reportLifetime), now)
                or not parse(row.version)
            then
                reports[guid] = nil
            else
                rows[#rows + 1] = {
                    name = member.target or member.name or guid,
                    version = row.version,
                    at = row.at,
                }
            end
        end
    end
    if self.mode == "D" then
        local member = core.roster.members[core.character]
        if member then
            rows[#rows + 1] = {
                name = member.target or member.name or core.character,
                version = self.current.text,
                at = now,
            }
        end
    end
    table.sort(rows, function(a, b)
        return a.name < b.name
    end)
    return rows
end

function Release:notesSince(text)
    if self.mode == "D" then
        return
    end
    local previous = parse(text)
    local after = previous and previous.code or 0
    if not previous then
        -- A first install shows only the newest notes up to this build.
        for _, entry in ipairs(addon.L.releaseChanges) do
            local version = parse(entry.version)
            if version and version.code <= self.current.code then
                after = math.max(after, version.code - 1)
            end
        end
    end
    local lines = {}
    for _, entry in ipairs(addon.L.releaseChanges) do
        local version = parse(entry.version)
        -- Notes of an earlier major version describe pages and protocols the
        -- new major may have replaced; its first entry summarizes the change.
        if
            version
            and version.code > after
            and version.code <= self.current.code
            and version.major == self.current.major
        then
            for _, line in ipairs(entry.lines) do
                lines[#lines + 1] = line
            end
        end
    end
    return #lines > 0 and lines or nil
end
