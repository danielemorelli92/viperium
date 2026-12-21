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
    self.lastPresence, self.observed = nil, {}
end

function Release:bind(guild)
    if self.guild == guild then
        return
    end
    self.guild = guild
    self.latest, self.required = self.current, self.floor
    local saved = guild.releasePolicy
    if type(saved) == "table" then
        local latest, required = parse(saved.latest), parse(saved.required)
        if latest and required and latest.major == required.major and required.code <= latest.code then
            self.latest = latest.code > self.current.code and latest or self.current
            self.required = required.code > self.floor.code and required or self.floor
        end
    end
    self:savePolicy()
end

function Release:savePolicy()
    self.guild.releasePolicy = { latest = self.latest.text, required = self.required.text }
    self:applyFloor()
end

function Release:applyFloor()
    local floor = self.required
    if floor and self.current.code < floor.code and not self.blocked then
        self.blocked = floor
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

-- Only the native leader's presence carries authority, so only the leader
-- broadcasts it: once per session and again, at most every PROMPT_COOLDOWN
-- seconds, when it observes a member on an older release. Members reveal their
-- release through the envelope of their ordinary packets.
local PROMPT_COOLDOWN = 30

function Release:prompt(now)
    local nextAt = math.max(now, self.lastPresence and self.lastPresence + PROMPT_COOLDOWN or now)
    self.nextPresence = math.min(self.nextPresence or nextAt, nextAt)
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
    if not core.roster or core.roster.leader ~= core.character then
        return
    end
    self.nextPresence = self.nextPresence or (now + 1 + math.min(8, core.platform.jitter() * 4))
    if now < self.nextPresence or not core.sync:canSendBackground(now) or not core:transportReady() then
        return
    end
    local result = core.platform:send(
        table.concat({ "V1", self.mode, self.current.text, self.floor.text }, "|"),
        "GUILD",
        nil,
        Release.prefix
    )
    core.sync:paceBackground(now, result)
    if result == "sent" then
        self.lastPresence = now
        self.nextPresence = math.huge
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
    local core = self.core
    if core.roster and core.roster.leader == core.character and version.code < self.current.code then
        self:prompt(now)
    end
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
    if type(packet) ~= "string" or #packet > 35 then
        return
    end
    local mode, version, minimum = packet:match("^V1|([DP])|([%d%.]+)|([%d%.]+)$")
    local latest, floor = declaration(version, minimum)
    if not latest then
        return
    end
    local roster = self.core.roster
    if roster.leader ~= guid then
        self:observe(guid, version, mode, now)
        return
    end
    self:observeDebug(guid, latest, mode)
    -- A confirmed leader can only raise a guild's advertised version and floor.
    if self.latest and self.latest.code > latest.code then
        latest = self.latest
    end
    if self.required and self.required.code > floor.code then
        floor = self.required
    end
    if latest.code ~= self.latest.code or floor.code ~= self.required.code then
        self.latest, self.required = latest, floor
        self:savePolicy()
    end
end

function Release:canInspect()
    local core = self.core
    if not self.guild or not core:verified() or core.roster.readOnly then
        return false
    end
    return core.roster.leader == core.character
        or addon.Permissions.roleFor(core.roster, core.policy.master, core.character) == 2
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
    local lines = {}
    for _, entry in ipairs(addon.L.releaseChanges) do
        local version = parse(entry.version)
        if version and version.code > after and version.code <= self.current.code then
            for _, line in ipairs(entry.lines) do
                lines[#lines + 1] = line
            end
        end
    end
    return #lines > 0 and lines or nil
end
