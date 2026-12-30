local _, addon = ...
local Wire, Links, Service = addon.RecordWire, addon.GuildLinks, addon.Discord
local Codec = Service.codec

-- The invites to the guild's Discord ("D") and Telegram ("T"): the default ones
-- of GuildLinks until the administrator saves another.

local function savedLink(data, channel)
    local row = data and type(data.links) == "table" and data.links[channel]
    if type(row) == "table" and addon.isInteger(row.at, 1, 4294967295) then
        return row
    end
end

--- The address of the guild's Discord ("D") or Telegram ("T"): the one the
--- administrator saved, else the default. Nil once the administrator removed it.
function Service:link(channel)
    local row = savedLink(self:data(), channel)
    if row and row.code == "" then
        return nil
    end
    return row and Links.url(channel, row.code) or Links.url(channel, Links.defaults[channel])
end

--- The invites the administrator saved, for the app: { [channel] = { at, code } }.
--- One the administrator never touched is absent, and the app has the same default.
function Service:savedLinks()
    local result = {}
    for _, channel in ipairs(Links.order) do
        local row = savedLink(self:data(), channel)
        result[channel] = row and { at = row.at, code = row.code }
    end
    return result
end

--- Saves an invite for the whole guild; an empty text removes it.
function Service:setLink(channel, text)
    local core = self.core
    local at = core.platform:serverTime()
    if not self.transport or not at or not core:transportReady() then
        return "unavailable"
    elseif not core.policy:manage() then
        return "guildLinkDenied"
    end
    local empty = addon.trim(text or "") == ""
    local code = empty and "" or Links.parse(channel, text)
    if not code then
        return "guildLinkInvalid"
    end
    local previous = savedLink(self:data(), channel)
    local row = {
        kind = "K",
        channel = channel,
        code = code,
        at = math.max(at, previous and previous.at + 1 or 0),
    }
    if not self:acceptSnapshot(row, core.character) then
        return "unavailable"
    end
    self.transport:enqueue(self:linkPackets(channel), nil, "link" .. channel)
    return empty and "guildLinkRemoved" or "guildLinkSaved"
end

function Service:linkPackets(channel)
    local row = savedLink(self:data(), channel)
    return row and Wire.frames(("K|%d|%s|%s"):format(row.at, channel, row.code), Codec.maxParts)
end

--- Sends the invites to the guild, or to one member. Only the administrator's
--- client does: nobody would accept them from another one.
function Service:shareLinks(recipient)
    if not self.core.policy:manage() then
        return
    end
    for _, channel in ipairs(Links.order) do
        local packets = self:linkPackets(channel)
        if packets then
            self.transport:enqueue(packets, recipient, not recipient and "link" .. channel or nil)
        end
    end
end

function Service:acceptLink(data, row, actor)
    local previous = savedLink(data, row.channel)
    if not addon.Permissions.canManage(self.core.roster, actor) or (previous and previous.at >= row.at) then
        return false
    end
    data.links = type(data.links) == "table" and data.links or {}
    data.links[row.channel] = { at = row.at, code = row.code }
    return true
end
