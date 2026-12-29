local _, addon = ...
local Wire, Desktop, Links, Service = addon.RecordWire, addon.DesktopData, addon.GuildLinks, addon.Discord
local Codec = Service.codec

-- The records of Discord.lua. Members with the desktop companion share what it
-- read with the online guild:
--   P  who is on Discord, kept for the session
--   I  the Discord name of the sender, from the access with Discord in the app
--   M  the other characters of the sender's player, who have the same name
--   A  the Discord answers to an event, from an officer
--   U  the last list is still true (DiscordLive.lua, with the live reading)
-- L was a name chosen by hand in the versions before 3.32: nobody reads it.
-- The addon administrator alone sends, and the others accept only from there:
--   K  the invite to the guild's Discord (D) or Telegram (T), empty when removed
local bodyLimit = Codec.maxParts * Wire.partSize

local function escape(text)
    return (
        Wire.escape(text):gsub("[,;:]", function(mark)
            return ("%%%02X"):format(mark:byte())
        end)
    )
end

Codec.escape = escape

local function unescape(text)
    return text and Desktop.name(Wire.unescape(text) or nil)
end

local function split(text, mark)
    local result = {}
    for part in text:gmatch("[^" .. mark .. "]+") do
        result[#result + 1] = part
    end
    return result
end

-- Names join while they fit, so a crowded server still sends its first ones.
local function pack(room, rows)
    local parts = {}
    for _, row in ipairs(rows) do
        local part = escape(row)
        room = room - #part - 1
        if room < 0 then
            break
        end
        parts[#parts + 1] = part
    end
    return table.concat(parts, ","), room
end

local function unpackNames(text)
    local rows = {}
    for _, part in ipairs(split(text, ",")) do
        rows[#rows + 1] = unescape(part)
    end
    return rows
end

function Codec.presence(row)
    local head = ("P|%d|%d|%s|"):format(row.at, row.online, escape(row.server))
    local room, channels = bodyLimit - #head - 1, {}
    for _, channel in ipairs(row.voice) do
        local caption = escape(channel.name)
        if room < #caption + 2 then
            break
        end
        local members
        members, room = pack(room - #caption - 2, channel.members)
        channels[#channels + 1] = caption .. ":" .. members
        room = math.max(room, 0)
    end
    return head .. table.concat(channels, ";") .. "|" .. (pack(room, row.others))
end

function Codec.answers(key, row)
    local body = ("A|%d|%s|"):format(row.at, key)
    local parts, room = {}, bodyLimit - #body
    for _, answer in ipairs(row.rows) do
        local part = escape(answer.name) .. ":" .. answer.state .. ":" .. escape(answer.account or "")
        room = room - #part - 1
        if room < 0 then
            break
        end
        parts[#parts + 1] = part
    end
    return body .. table.concat(parts, ",")
end

function Codec.unpack(body, at)
    local kind, moment, rest = body:match("^([PIMAKU])|(%d+)|(.*)$")
    moment = Wire.number(moment)
    if not moment or moment < 1 or moment > at + 120 then
        return nil
    end
    if kind == "I" then
        local name = rest == "" and "" or unescape(rest)
        return name and { kind = kind, at = moment, name = name }
    elseif kind == "M" then
        local alts = split(rest, ",")
        for _, guid in ipairs(alts) do
            if not addon.isGUID(guid) then
                return nil
            end
        end
        return #alts <= Service.altLimit and { kind = kind, at = moment, alts = alts } or nil
    elseif kind == "U" then
        local base = Wire.number(rest)
        return base and { kind = kind, at = moment, base = base } or nil
    elseif kind == "K" then
        local channel, code = rest:match("^([DT])|(.*)$")
        if channel and (code == "" or Links.valid(channel, code)) then
            return { kind = kind, at = moment, channel = channel, code = code }
        end
        return nil
    elseif kind == "A" then
        local key, list = rest:match("^([^|]+)|([^|]*)$")
        if not key or not Desktop.eventKey(key) then
            return nil
        end
        local rows = {}
        for _, part in ipairs(split(list, ",")) do
            local name, state, account = part:match("^([^:]+):([CUN]):([^:]*)$")
            name = unescape(name)
            if name then
                rows[#rows + 1] = { name = name, state = state, account = unescape(account) }
            end
        end
        return { kind = kind, at = moment, key = key, rows = rows }
    end
    local online, server, channels, others = rest:match("^(%d+)|([^|]+)|([^|]*)|([^|]*)$")
    server, online = unescape(server), Wire.number(online)
    if not server or not online then
        return nil
    end
    local voice = {}
    for _, channel in ipairs(split(channels, ";")) do
        local caption, members = channel:match("^([^:]+):([^:]*)$")
        caption = unescape(caption)
        if caption then
            voice[#voice + 1] = { name = caption, members = unpackNames(members) }
        end
    end
    return {
        kind = kind,
        at = moment,
        server = server,
        online = online,
        voice = voice,
        others = unpackNames(others),
    }
end
