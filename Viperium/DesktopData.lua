local _, addon = ...
local Event = addon.CalendarEvent
local Desktop = {}
addon.DesktopData = Desktop

-- The desktop companion writes the global ViperiumDesktop (a data-only addon,
-- read at login and at /reload) and reads ViperiumExport, which the game saves
-- at logout and at /reload. The format is shared with desktop/core/src/feed.rs
-- and events.rs; tests/fixtures/desktop_dati.txt is the common sample.
local nameLimit, channelLimit, memberLimit, answerLimit = 64, 40, 100, 60
local horizon = 60 * 86400
Desktop.states = { C = true, U = true, N = true }

local function name(text)
    return Event.validText(text, 1, nameLimit) and text or nil
end
Desktop.name = name

local function names(rows)
    local result = {}
    for _, row in ipairs(type(rows) == "table" and rows or {}) do
        if #result < memberLimit then
            result[#result + 1] = name(row)
        end
    end
    return result
end

-- The clock of the PC may run a little ahead of the server.
local function moment(value, at)
    return addon.isInteger(value, 1, at + 300) and math.min(value, at) or nil
end

local function root(source)
    return type(source) == "table" and source.format == 1 and source or {}
end

--- Who is on Discord, as the app read it: { at, server, online, voice, others }.
function Desktop.presence(source, at)
    local row = root(source).discord
    if type(row) ~= "table" or not moment(row.at, at) then
        return nil
    end
    local voice = {}
    for _, channel in ipairs(type(row.voice) == "table" and row.voice or {}) do
        local caption = type(channel) == "table" and name(channel.name)
        if caption and #voice < channelLimit then
            voice[#voice + 1] = { name = caption, members = names(channel.members) }
        end
    end
    return {
        at = moment(row.at, at),
        server = name(row.server) or "Discord",
        online = addon.isInteger(row.online, 0, 1000000) and row.online or 0,
        voice = voice,
        others = names(row.others),
    }
end

--- The player's own name after the access with Discord: { at, name }, with an
--- empty name once the access is taken away.
function Desktop.me(source, at)
    local row = root(source).me
    local text = type(row) == "table" and (row.name == "" and "" or name(row.name))
    return text and moment(row.at, at) and { at = moment(row.at, at), name = text } or nil
end

--- The answers given on Discord by event key: { at, rows = { { name, account, state } } }.
function Desktop.answers(source, at)
    local result, data = {}, root(source).answers
    if type(data) ~= "table" or type(data.events) ~= "table" or not moment(data.at, at) then
        return result
    end
    for key, list in pairs(data.events) do
        if Desktop.eventKey(key) and type(list) == "table" then
            local rows = {}
            for _, row in ipairs(list) do
                if
                    type(row) == "table"
                    and name(row.name)
                    and Desktop.states[row.state]
                    and #rows < answerLimit
                then
                    rows[#rows + 1] = { name = row.name, account = name(row.account), state = row.state }
                end
            end
            result[key] = { at = moment(data.at, at), rows = rows }
        end
    end
    return result
end

function Desktop.eventKey(key)
    local owner, id = tostring(key):match("^([^:]+):(%x+)$")
    return owner ~= nil and addon.isGUID(owner) and addon.isHex(id, 16)
end

--- The reason when the app says that this version is suspended, or nil.
function Desktop.suspended(source, version)
    local reason = root(source).suspended
    reason = type(reason) == "table" and reason[version]
    if type(reason) == "string" then
        return Event.validText(reason, 0, 800) and reason or ""
    end
end

--- The upcoming guild events for the app, or nil before the guild is known.
function Desktop.export(core)
    local at = core.platform:serverTime()
    if not at or not core.roster or not core.calendar:ready() then
        return nil
    end
    local events = {}
    for _, row in ipairs(core.calendar:list(at, at + horizon)) do
        local event, record = row.record.current, row.record
        local _, seated = core.calendar:lineup(record, at)
        local own = record.responses[core.character]
        events[#events + 1] = {
            key = row.key,
            title = event.title,
            kind = event.kind,
            start = event.start,
            duration = event.duration,
            cutoff = event.cutoff,
            location = event.location,
            description = event.description,
            organizer = core.roster.members[event.owner].target,
            seated = addon.isInteger(seated, 0, 40) and seated or 0,
            capacity = event.capacity,
            cancelled = event.cancelled,
            mine = own and own.status or nil,
        }
    end
    return {
        format = 1,
        at = at,
        events = events,
        removed = core.competitions.removals:recent("E", at - horizon),
        links = core.discord:savedLinks(),
    }
end
