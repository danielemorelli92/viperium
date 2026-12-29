local _, addon = ...
local Wire, Service = addon.RecordWire, addon.Discord
local Codec = Service.codec

-- The list of Discord kept current during the game, with no reload.
--
-- The game reads a file when it loads an addon, and an addon loaded on demand
-- can wait. The app keeps copies of its file in small addons of that kind,
-- written again every minute while the game runs. Each can be loaded once: a
-- /reload makes them all new. The app creates as many as the TOC asks for in
-- `X-Viperium-Live`, and the game knows those that were there when it started.
--
-- One member who loads a copy tells the guild, so the others keep theirs:
--   U  the list with the time given is still true, at a later time
--   N  a member asks for the list of now (sent as it is, not as a record)
local Live = { count = 40, folder = "ViperiumLive%02d" }
addon.DiscordLive = Live
-- A list this old is read again by itself; the button asks for a newer one
-- than `fresh`, because the app writes once a minute.
Live.age, Live.fresh = 600, 60
-- With the app closed the copies stay old: each useless one doubles the wait.
Live.longest = 3600
-- Members who ask can make this client load a copy at most this often.
Live.answerPause = 120
Live.askPause, Live.patience = 30, 15

local function content(row)
    -- The time has ten digits, as in the message: names are cut at the same place.
    return Codec.presence({
        at = 1000000000,
        online = row.online,
        server = row.server,
        voice = row.voice,
        others = row.others,
    })
end

--- Loads the next copy of what the app wrote. Returns whether it is newer than
--- the one known until now.
function Service:load(at)
    local platform = self.core.platform
    local addons = platform.api.C_AddOns
    local slot = (self.slot or 0) + 1
    if not self:own(at).app or slot > Live.count or type(addons) ~= "table" or platform:inCombat() then
        return false
    end
    if not platform:read(addons.LoadAddOn, Live.folder:format(slot)) then
        -- Missing or turned off: the next ones are too.
        self.slot = Live.count
        return false
    end
    self.slot = slot
    local before = self:own(at)
    self.read = nil
    local after = self:own(at)
    local newer = after.presence ~= nil and (before.presence == nil or after.presence.at > before.presence.at)
    if not newer then
        after.presence = before.presence
    end
    -- The app writes the copies only while the game runs: one left from another
    -- day may hold an older name than the file read at login.
    if before.me and (not after.me or after.me.at < before.me.at) then
        after.me, after.named = before.me, before.named
    end
    return newer
end

--- Whether a copy is left for this session.
function Service:canLoad(at)
    return self:own(at).app and (self.slot or 0) < Live.count
end

--- Gives the guild the list read here. When the guild has the same one, only
--- the new time leaves, unless somebody asked for all of it.
function Service:spread(at, whole)
    local own = self:own(at).presence
    if not own or self:presence(at) ~= own then
        return
    end
    local known, transport = self.received, self.transport
    if not whole and known and known.at < own.at and content(known) == content(own) then
        transport:enqueue(Wire.frames(("U|%d|%d"):format(own.at, known.at), Codec.maxParts), nil, "presence")
    else
        transport:enqueue(Wire.frames(Codec.presence(own), Codec.maxParts), nil, "presence")
    end
    self.received = own
end

--- The guild still has the list of `row.base`, now read at `row.at`.
function Service:confirm(row)
    local known = self.received
    if not known or known.at ~= row.base or row.at <= known.at then
        return false
    end
    -- A copy: the same table may be the list read on this PC.
    self.received = {
        at = row.at,
        online = known.online,
        server = known.server,
        voice = known.voice,
        others = known.others,
    }
    return true
end

--- Reads the list again by itself, and answers who asked for it.
function Service:keepCurrent(now, at)
    if self.answerAt and now >= self.answerAt then
        self.answerAt = nil
        if now >= (self.answerPause or 0) and self:canLoad(at) then
            self.answerPause = now + Live.answerPause
            self:load(at)
        end
        self:spread(at, true)
    end
    if now < (self.loadAt or 0) or not self:canLoad(at) or self.core.platform:inCombat() then
        return
    end
    -- Each client looks at its own moment: the first one tells the others.
    self.loadAt = now + 15 + self.core.platform.jitter() * 5
    local row = self:presence(at)
    if (row and at - row.at < Live.age) or now < (self.retryAt or 0) then
        return
    end
    if self:load(at) then
        self.wait = nil
        self:spread(at)
    else
        self.wait = math.min((self.wait or Live.age / 2) * 2, Live.longest)
        self.retryAt = now + self.wait
    end
end

--- The button of the page. Returns the text that tells what happened.
function Service:update()
    local core = self.core
    local now, at = core.platform:time(), core.platform:serverTime()
    if not self.transport or not now or not at or not core:transportReady() then
        return "unavailable"
    end
    local row = self:presence(at)
    if row and at - row.at < Live.fresh then
        return "discordListFresh"
    end
    if core.platform:inCombat() then
        return "discordListCombat"
    end
    -- After a useless copy the app is closed: only the guild can help.
    if now >= (self.retryAt or 0) and self:canLoad(at) then
        if self:load(at) then
            self.wait = nil
            self:spread(at)
            return "discordListUpdated"
        end
        self.retryAt = now + Live.age / 2
    end
    if now >= (self.askAt or 0) and self.transport:enqueue({ "N" }, nil, false) then
        self.askAt = now + Live.askPause
        self.asked = { at = now, known = row and row.at or 0 }
    end
    return "discordListAsked"
end

--- What became of the last request to the guild, or nil when none is open.
function Service:request()
    local asked = self.asked
    local now, at = self.core.platform:time(), self.core.platform:serverTime()
    if not asked or not now or not at then
        return nil
    end
    local row = self:presence(at)
    if row and row.at > asked.known then
        return "discordListUpdated"
    end
    return now - asked.at < Live.patience and "discordListAsked" or "discordListNobody"
end

function Codec.decodeAction(message)
    if message == "N" then
        return "N", true
    end
end

function Service:acceptAction(_, _, _, at, channel, now)
    if channel == "GUILD" and not self.answerAt and self:own(at).app then
        -- Not all together: a list that arrives meanwhile is the answer.
        self.answerAt = now + 0.5 + self.core.platform.jitter() * 2
    end
end

--- Gives this player the name read by the app after the access with Discord.
--- Returns whether nothing is left to do for this copy of the file.
function Service:applyName(at)
    local me = self:own(at).me
    if not me then
        return true
    end
    local data, own = self:data(true), self:ownName()
    if me.name == "" then
        -- Only what this PC gave: the app of another one may still have the access.
        if
            type(data.app) == "table"
            and data.app.name == own
            and own ~= ""
            and self:setName("") == "unavailable"
        then
            return false
        end
        data.app = nil
        return true
    end
    local status = own ~= me.name and self:setName(me.name) or nil
    if status == "unavailable" then
        return false
    end
    self.refused = status == "taken" and me.name or nil
    if not self.refused then
        data.app = { name = me.name }
    end
    return true
end
