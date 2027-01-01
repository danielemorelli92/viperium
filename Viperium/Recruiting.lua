local _, addon = ...
-- The recruiting campaign: who takes part, where, and whose turn it is to
-- write in General. Who can invite to the guild starts it; whoever accepts
-- takes part, and it ends when the last recruiter leaves. A message holds its
-- zone for everybody until the wait is over. With more members in a zone the
-- button goes from one to the next every few seconds: every client computes the
-- same order from the clock of the server, so nobody has to hand it over.
--
-- A recruiter may also write alone, without a campaign, while they travel (owner,
-- 2026-12-29): nobody is invited, and the waits of the zones hold all the same.
--
-- RecruitTexts.lua has the texts and who changed them, RecruitContacts.lua who
-- answered, RecruitHistory.lua the campaigns that are over, RecruitYield.lua what each
-- zone and hour gives.
local Wire = addon.RecruitWire
local Service = {
    prefix = Wire.prefix,
    -- Seconds in which the button is of one member, and before the next.
    turn = 10,
    pause = 2,
    -- A member is told to the others this often, and is gone after the silence.
    every = 60,
    silence = 150,
    -- A session found again after a reload.
    resume = 300,
    -- Turns let go before a member is skipped, and how long at least.
    misses = 2,
    rest = 120,
    still = 180,
    -- A zone just reached is told once the player stays there.
    settle = 8,
    -- A General that does not have the name of the zone is trusted after this long.
    unnamed = 30,
    -- The recruiters may come back this long after they vanished, and are asked
    -- whether they go on after this long.
    grace = 300,
    long = 3 * 3600,
    -- Seconds in which the message must appear in the channel.
    confirm = 5,
    cities = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true },
    styles = { "box", "bar", "round" },
}
Service.__index = Service
addon.Recruiting = Service

function Service.new(core)
    return setmetatable({ core = core, queue = {} }, Service)
end

function Service:reset()
    self.campaign, self.joined, self.solo, self.pending, self.queue = nil, nil, nil, nil, {}
    self.beaconAt, self.nextLook, self.resumed, self.place = nil, nil, nil, nil
    self.outbox, self.fragments, self.registered = nil, nil, nil
    self.missed, self.held, self.idleAt, self.notice = nil, nil, nil, nil
    self.askAt, self.askUntil, self.yieldAt = nil, nil, nil
    self.channel, self.arriving, self.homes = nil, nil, {}
    self:resetTexts()
    self:resetContacts()
    self:watch()
end

--- What the guild keeps: texts, contacts, past campaigns, open sessions.
function Service:data(create)
    local guild = self.core.guild
    if guild and type(guild.recruiting) ~= "table" and create then
        guild.recruiting = {}
    end
    return guild and type(guild.recruiting) == "table" and guild.recruiting or nil
end

function Service:table(name, create)
    local data = self:data(create)
    if data and type(data[name]) ~= "table" and create then
        data[name] = {}
    end
    return data and type(data[name]) == "table" and data[name] or nil
end

function Service:start(now)
    if not self.registered and self.core.platform:register(Wire.prefix) then
        self.registered = true
        self.outbox = addon.Outbox.new(self.core, Wire.prefix)
        self.fragments = addon.FragmentBuffer.new(24, 8)
        self:resumeSession(now)
        self:startTexts(now)
    end
end

--- Whether this character can invite to the guild.
function Service:recruits()
    local platform = self.core.platform
    return platform:read(platform.api.CanGuildInvite) == true
end

--- Whether a member writes the texts and reads the past campaigns: the guild
--- leader, the deputies and the addon administrator (owner, 2026-12-29).
function Service:directs(guid)
    local core = self.core
    return addon.Permissions.directs(core.roster, core.policy.record, guid or core.character)
end

-- Where the player is ------------------------------------------------------

--- The zone of a map, whose General is one: a cave belongs to its zone, and
--- there is none in a dungeon. Returns the map and its name.
function Service.zone(platform)
    local api = platform.api
    local maps, types = api.C_Map, api.Enum and api.Enum.UIMapType
    if not maps or not types or platform:read(api.IsInInstance) == true then
        return nil
    end
    local map = platform:read(maps.GetBestMapForUnit, "player")
    for _ = 1, 6 do
        local info = addon.isInteger(map, 1, 1000000) and platform:read(maps.GetMapInfo, map)
        local kind = type(info) == "table" and platform:plain(info.mapType)
        if type(kind) ~= "number" or kind < types.Zone then
            return nil
        elseif kind == types.Zone then
            return map, platform:plain(info.name)
        end
        map = platform:plain(info.parentMapID)
    end
end

--- The cities of the player's faction.
function Service.home(platform)
    local alliance = platform:read(platform.api.UnitFactionGroup, "player") == "Alliance"
    return alliance and { 1453, 1455, 1457 } or { 1454, 1456, 1458 }
end

--- In a fight or in a dungeon nothing asks the player anything: it waits.
function Service:busy()
    local platform = self.core.platform
    return platform:inCombat() or platform:read(platform.api.IsInInstance) == true
end

--- Whether the page has something for this player: who takes part, who can
--- start a campaign and who writes the texts. Nobody else sees it.
function Service:visible()
    return self:active() or self:recruits() or self.core.policy:displayDirects() == true
end

--- The name of a member, or the words for who left the guild.
function Service:memberName(guid)
    local member = self.core.roster and self.core.roster.members[guid]
    return member and addon.Widgets.memberName(member) or addon.L.recruit.gone
end

--- The name of a zone, in the language of the client.
function Service:zoneName(map)
    local maps = self.core.platform.api.C_Map
    local info = maps and self.core.platform:read(maps.GetMapInfo, map)
    local name = type(info) == "table" and self.core.platform:plain(info.name)
    return type(name) == "string" and name ~= "" and name or addon.L.recruit.elsewhere
end

--- The number of General in the chat of this client and its name, such as
--- "General - Orgrimmar"; nil outside of it.
function Service.general(platform)
    local api = platform.api
    local info = api.C_ChatInfo and api.C_ChatInfo.GetChannelInfoFromIdentifier
    for index = 1, 10 do
        local channel = platform:read(info, tostring(index))
        if type(channel) == "table" and platform:plain(channel.zoneChannelID) == 1 then
            return platform:plain(channel.localID) or index, platform:plain(channel.name)
        end
    end
end

-- Whether General is still the one of the zone just left, or already the next: the
-- client changes it some seconds after the map. Its name says whose it is. One with
-- a zone that is never the name of the map belongs to where it was first trusted; one
-- without any zone says nothing, and is waited for at each border.
local function arriving(self, place, name, now)
    local named = type(name) == "string" and name:find(" - ", 1, true) ~= nil
    local zone = type(place.name) == "string" and place.name ~= "" and " - " .. place.name
    if named and zone and name:sub(-#zone) == zone then
        self.arriving, self.homes[name] = nil, place.map
        return false
    end
    local home = named and self.homes[name]
    if home then
        self.arriving = nil
        return home ~= place.map
    end
    local key = place.map .. ":" .. (named and name or "")
    if not self.arriving or self.arriving.key ~= key then
        self.arriving = { key = key, at = now }
    end
    if now - self.arriving.at < Service.unnamed then
        return true
    end
    if named then
        self.homes[name] = place.map
    end
    return false
end

-- Everything that the others must know at once when it changes.
local function look(self, now)
    local platform, me = self.core.platform, self:own()
    local api = platform.api
    local map, name = Service.zone(platform)
    self.place = map and { map = map, name = name } or nil
    local channel, title = nil, nil
    if map then
        channel, title = Service.general(platform)
    end
    self.channel = channel
    if self.place then
        self.place.arriving = channel ~= nil and arriving(self, self.place, title, now)
    end
    if not me then
        return
    end
    local moving = platform:read(api.GetUnitSpeed, "player")
    local active = type(moving) == "number" and moving > 0
    -- Who stands still may be at the mailbox: the client says who is away.
    if me.idle and now >= (self.idleAt or 0) + (active and 0 or Service.still) then
        me.idle, self.missed = false, 0
        self:announce(now)
    end
    local recruiter, away = self:recruits(), platform:read(api.UnitIsAFK, "player") == true
    if me.map ~= (map or 0) or me.recruiter ~= recruiter or me.away ~= away then
        me.map, me.recruiter, me.away = map or 0, recruiter, away
        self:announce(now + Service.settle)
    end
end

-- The campaign -------------------------------------------------------------

--- What the player is in: the campaign, or their own recruiting alone.
function Service:session()
    return self.joined and self.campaign or self.solo
end

function Service:own()
    local session = self:session()
    return session and session.people[self.core.character] or nil
end

function Service:active()
    return self:own() ~= nil
end

--- Tells the others about this member, at the latest at `now`.
function Service:announce(now)
    self.beaconAt = math.min(self.beaconAt or now, now)
end

local function person(self, guid, session)
    local people = session.people
    people[guid] = people[guid]
        or {
            map = 0,
            joined = self.core.platform:serverTime(),
            sent = 0,
            replies = { 0, 0, 0, 0, 0 },
            invited = 0,
            entered = 0,
            sends = {},
        }
    return people[guid]
end

local function open(start, starter)
    return { start = start, starter = starter, people = {}, heard = {}, maps = {} }
end

-- A message in a zone holds it for everybody, in the campaign or alone.
local function hold(self, guid, send)
    local zones = self:table("zones", true)
    local zone = zones[send.map]
    if not zone or send.at > zone.at or send.at == zone.at and guid < zone.guid then
        zones[send.map] = { at = send.at, wait = send.wait, version = send.version, guid = guid }
    end
end

local function heldZone(self, map)
    local zones = self:table("zones")
    return zones and zones[map] or nil
end

-- Counted once for its campaign.
local function count(campaign, guid, send)
    local key = send.map .. ":" .. send.at .. ":" .. guid
    if not campaign.heard[key] then
        campaign.heard[key] = true
        campaign.maps[send.map] = (campaign.maps[send.map] or 0) + 1
    end
end

--- Members who take part now, { guid, person }, recruiters first, then by name.
function Service:people()
    local list, roster = {}, self.core.roster
    for guid, entry in pairs(self.campaign and self.campaign.people or {}) do
        local member = roster and roster.members[guid]
        if member and not entry.left then
            list[#list + 1] = { guid = guid, person = entry, member = member }
        end
    end
    table.sort(list, function(left, right)
        if left.person.recruiter ~= right.person.recruiter then
            return left.person.recruiter == true
        end
        return (left.member.nameKey or left.guid) < (right.member.nameKey or right.guid)
    end)
    return list
end

--- How many recruiters take part, and how many of them can take a contact now:
--- not away and not in a dungeon.
function Service:recruiters()
    local total, free = 0, 0
    for _, entry in ipairs(self:people()) do
        if entry.person.recruiter then
            total = total + 1
            if not entry.person.away and entry.person.map ~= 0 then
                free = free + 1
            end
        end
    end
    return total, free
end

--- Whether the campaign ends when this member leaves.
function Service:last()
    local me = self.joined and self:own()
    return me and me.recruiter == true and self:recruiters() == 1 or false
end

-- The session outlives a reload: the saved table is the one in use.
local function keep(self)
    local sessions = self:table("sessions", true)
    if sessions then
        sessions[self.core.character] =
            { at = self.core.platform:serverTime(), campaign = self:session(), solo = self.solo ~= nil }
    end
end

-- Who writes alone asks the others which zones they hold; who takes part, in the beacon.
function Service:askZones()
    self:whisper(Wire.single(nil, true))
end

--- After a silence of the client (ReplyTurns.lua) the others say again what they did.
function Service:hearAgain(now)
    if self.joined and self.campaign then
        self.asks = true
        self:announce(now)
    elseif self.solo then
        self:askZones()
    end
end

function Service:resumeSession(now)
    local sessions = self:table("sessions")
    local saved, at = sessions and sessions[self.core.character], self.core.platform:serverTime()
    if self.resumed or not saved or not at then
        return
    end
    self.resumed = true
    local campaign = type(saved.campaign) == "table" and saved.campaign
    local me = campaign and type(campaign.people) == "table" and campaign.people[self.core.character]
    if not me or type(saved.at) ~= "number" then
        sessions[self.core.character] = nil
    elseif at - saved.at <= Service.resume then
        self.askAt = now + Service.long
        if saved.solo then
            self.solo = campaign
            self:askZones()
            return
        end
        self.campaign, self.joined, self.asks = campaign, true, true
        for _, other in pairs(campaign.people) do
            other.seen = now
        end
        self:announce(now + 2)
    else
        sessions[self.core.character] = nil
        me.left = me.left or saved.at
        self:archive(campaign, saved.at, true)
        self:forgetContacts(me)
    end
end

local function own(self, session)
    local at, me = self.core.platform:serverTime(), person(self, self.core.character, session)
    me.left, me.idle, me.recruiter = nil, false, self:recruits()
    me.joined = me.sent == 0 and at or me.joined
    self.missed, self.held, self.notice = 0, nil, nil
    self.askAt, self.askUntil = self.core.platform:time() + Service.long, nil
end

local function enter(self, now)
    own(self, self.campaign)
    self.joined, self.asks = true, true
    look(self, now)
    self:announce(now)
    keep(self)
end

--- Starts a campaign, or takes part in the one that is on.
function Service:join()
    local core = self.core
    local now, at = core.platform:time(), core.platform:serverTime()
    if not self.registered or not now or not at or not core:ready() then
        return "unavailable"
    elseif self.joined then
        return "recruitJoined"
    elseif not self.campaign and not self:recruits() then
        return "recruitNoCampaign"
    end
    if self.solo then
        self:leave()
    end
    if not self.campaign then
        self.campaign = open(at, core.character)
    end
    enter(self, now)
    return "recruitJoined"
end

--- A recruiter who writes on the way, without a campaign.
function Service:goAlone()
    local core = self.core
    local now, at = core.platform:time(), core.platform:serverTime()
    if not self.registered or not now or not at or not core:ready() or not self:recruits() then
        return "unavailable"
    elseif not self:active() then
        self.solo = open(at, core.character)
        self.solo.solo = true
        own(self, self.solo)
        look(self, now)
        keep(self)
        self:askZones()
    end
    return "recruitJoined"
end

--- Leaves the campaign: everything of it disappears for this player.
function Service:leave()
    local me, at = self:own(), self.core.platform:serverTime()
    if not me or not at then
        return "unavailable"
    end
    if self.solo then
        local solo = self.solo
        me.left, self.solo, self.pending = at, nil, nil
        self:watch()
        self:table("sessions", true)[self.core.character] = nil
        if me.sent > 0 then
            self:archive(solo, at, true)
        end
        return "recruitLeft"
    end
    local last = self:last()
    local campaign = self.campaign
    me.left, self.joined, self.pending = at, nil, nil
    self.queue = { { message = Wire.leave(campaign) } }
    self.beaconAt = nil
    self:watch()
    self:dismissInvitation()
    self:table("sessions", true)[self.core.character] = nil
    if last then
        self:finish(at, true)
    end
    self:forgetContacts(me)
    return "recruitLeft"
end

--- Closes the campaign for this client. `tells`: the past campaign goes to who
--- reads them from here.
function Service:finish(at, tells)
    local campaign, me = self.campaign, self.joined and self:own()
    self.campaign, self.joined, self.pending, self.beaconAt = nil, nil, nil, nil
    if me then
        self.notice = "recruitEnded"
        self:table("sessions", true)[self.core.character] = nil
        self:watch()
    end
    self:archive(campaign, at, tells)
    if me then
        self:forgetContacts(me)
    end
end

--- The invitation to a campaign, once: { starter }, nil when there is none.
function Service:invitation()
    local campaign, data = self.campaign, self:data()
    if not campaign or self.joined or campaign.answered then
        return nil
    end
    local seen = data and type(data.seen) == "table" and data.seen[self.core.character]
    if seen and seen >= campaign.start or self:recruiters() == 0 then
        return nil
    end
    return campaign
end

function Service:dismissInvitation()
    if self.campaign then
        self.campaign.answered = true
        self:table("seen", true)[self.core.character] = self.campaign.start
    end
end

-- Whose turn it is ---------------------------------------------------------

local function lastSend(entry)
    return entry.sends[1] and entry.sends[1].at or 0
end

--- Who can write in a zone, in the order of the turns: who has not written for
--- longest first. Who is away or let the turns go is skipped, unless nobody
--- else is there. A helper counts while a recruiter can take who answers.
function Service:order(map)
    local _, free = self:recruiters()
    local ready, others = {}, {}
    for _, entry in ipairs(self:people()) do
        local who = entry.person
        if who.map == map and (who.recruiter or free > 0) then
            local list = (who.away or who.idle) and others or ready
            list[#list + 1] = entry
        end
    end
    local list = #ready > 0 and ready or others
    table.sort(list, function(left, right)
        local first, second = lastSend(left.person), lastSend(right.person)
        if first ~= second then
            return first < second
        end
        return left.guid < right.guid
    end)
    return list
end

--- When a zone can be written in again, and what held it.
function Service:free(map)
    local zone = heldZone(self, map)
    return zone and zone.at + zone.wait or 0, zone
end

--- The text to send in a zone: each one goes on from the last sent there, and
--- the zones do not all start from the same.
function Service:nextText(map)
    local texts = self:texts()
    local zone = heldZone(self, map)
    if #texts == 0 then
        return nil
    elseif not zone then
        return texts[map % #texts + 1]
    end
    for _, text in ipairs(texts) do
        if text.version > zone.version then
            return text
        end
    end
    return texts[1]
end

--- What the button shows. `kind` is one of
---   nowhere    in a dungeon, where General is not
---   channel    this client is not in General
---   arriving   General is still the one of another zone
---   recruiter  a helper, and no recruiter can take who answers
---   sending    waits for the message to appear
---   wait       the zone is held, with `left` of `total` seconds and `last`
---   campaign   alone, where the campaign has somebody who writes
---   mine       `left` seconds of the turn, nil when nobody else is there
---   other      the turn is of `member`
function Service:status()
    local me, place = self:own(), self.place
    local at = self.core.platform:serverTime()
    if not me or not at then
        return nil
    end
    if not place then
        return { kind = "nowhere", text = nil }
    end
    local state = { map = place.map, zone = place.name, text = self:nextText(place.map) }
    local free, zone = self:free(place.map)
    local _, recruiters = self:recruiters()
    if self.pending then
        state.kind = "sending"
    elseif at < free then
        state.kind, state.left, state.total = "wait", free - at, zone.wait
        state.last = zone.guid
    elseif not self.channel or not state.text then
        state.kind = "channel"
    elseif place.arriving then
        state.kind = "arriving"
    elseif self.solo then
        state.kind = self.campaign and #self:order(place.map) > 0 and "campaign" or "mine"
    elseif not me.recruiter and recruiters == 0 then
        state.kind = "recruiter"
    else
        local list = self:order(place.map)
        local round = Service.turn + Service.pause
        local since = at - math.max(free, self.campaign.start)
        local turn = list[math.floor(since / round) % math.max(1, #list) + 1]
        local alone = #list == 1 and turn.guid == self.core.character
        state.serial = math.floor(since / round)
        if not turn then
            state.kind = "recruiter"
        elseif alone then
            state.kind = "mine"
        elseif since % round >= Service.turn then
            state.kind, state.member = "other", list[(state.serial + 1) % #list + 1].member
            state.passing = true
        elseif turn.guid == self.core.character then
            state.kind, state.left, state.total = "mine", Service.turn - since % round, Service.turn
        else
            state.kind, state.member = "other", turn.member
        end
    end
    return state
end

-- Turns that this member let go, one after the other.
local function countTurns(self, now)
    local state, me = self:status(), self:own()
    local mine = state and state.kind == "mine" and state.left and state.map .. ":" .. state.serial
    if self.held and self.held ~= mine and not me.idle then
        self.missed = (self.missed or 0) + 1
        if self.missed >= Service.misses then
            me.idle, self.idleAt = true, now + Service.rest
            self:announce(now)
        end
    end
    self.held = mine or nil
end

--- A recruiter who forgot the campaign on is asked once every few hours; no
--- answer is a yes to leaving. The question waits for the end of a fight.
function Service:askToGoOn(now)
    if self.askUntil then
        if now >= self.askUntil then
            self:leave()
            self.notice = "recruitForgotten"
        end
    elseif self:own().recruiter and now >= (self.askAt or math.huge) and not self:busy() then
        self.askUntil = now + Service.grace
    end
end

function Service:goOn()
    self.askAt, self.askUntil = self.core.platform:time() + Service.long, nil
end

-- The message --------------------------------------------------------------

--- Asks the client for the lines of the channels while a message is awaited,
--- and for its own while a recruiter has an open contact: they come all the time,
--- so nobody hears them otherwise.
function Service:watch()
    local heard = self.core.recruitWatch
    if heard then
        heard(self.pending ~= nil, self.hearing == true)
    end
end

--- Writes in General, from a click.
function Service:send()
    local platform = self.core.platform
    local now, at = platform:time(), platform:serverTime()
    -- The zone or its General may have changed since the last look.
    if self:active() then
        look(self, now)
    end
    local state = self:status()
    if not state or state.kind ~= "mine" or not self.core:verified() then
        return "recruitNotYourTurn"
    end
    local chat = platform.api.C_ChatInfo
    local send = chat and chat.SendChatMessage or platform.api.SendChatMessage
    self.pending =
        { map = state.map, version = state.text.version, text = state.text.text, at = at, now = now }
    self.held = nil
    self:watch()
    if type(send) ~= "function" or not pcall(send, state.text.text, "CHANNEL", nil, self.channel) then
        self.pending = nil
        self:watch()
        return "recruitNotSent"
    end
end

local function sent(self)
    local pending, me = self.pending, self:own()
    self.pending = nil
    self:watch()
    if not me then
        return
    end
    local waits = self:waits()
    local send = {
        map = pending.map,
        version = pending.version,
        at = pending.at,
        wait = (Service.cities[pending.map] and waits.city or waits.other) * 60,
    }
    table.insert(me.sends, 1, send)
    me.sends[Wire.sends + 1] = nil
    me.sent, me.idle, self.missed = me.sent + 1, false, 0
    hold(self, self.core.character, send)
    count(self:session(), self.core.character, send)
    self:tally("sent", send.map, send.at, 1)
    keep(self)
    -- The others must know at once: it does not wait for the turn of the services.
    if self.solo then
        if self.core:sendAddon(Wire.single(send), nil, Wire.prefix) ~= "sent" then
            self:whisper(Wire.single(send))
        end
        return
    end
    self:announce(self.core.platform:time())
    self:beacon(self.core.platform:time())
end

--- A line in a channel, heard only while a message is awaited. The client may
--- hide who wrote it and what.
function Service:channelLine(text, name, guid)
    local pending, core = self.pending, self.core
    if not pending then
        return
    end
    if guid or name then
        local member = not guid and addon.RosterReader.resolve(core.roster, name)
        if (guid or member and member.guid) == core.character then
            sent(self)
        end
    elseif text == nil then
        pending.hidden = true
    elseif text == pending.text then
        sent(self)
    end
end

-- The exchange -------------------------------------------------------------

local function sameCampaign(campaign, packet)
    return campaign.start == packet.start and campaign.starter == packet.starter
end

-- Two campaigns started together become the earlier one.
local function earlier(packet, campaign)
    if packet.start ~= campaign.start then
        return packet.start < campaign.start
    end
    return packet.starter < campaign.starter
end

-- Who starts hears of the zones held by the messages of this member, also alone or when
-- the campaign is over: those of who takes part are in their beacon. For who is out of
-- the game speaks the first of the campaign.
local function tellZones(self, guid, at)
    local core, told, first = self.core, {}, nil
    for _, send in ipairs(self.joined and self:own().sends or {}) do
        told[send.map] = send.at
    end
    for _, entry in ipairs(self.joined and self:people() or {}) do
        first = first or entry.guid ~= guid and entry.guid or nil
    end
    for map, zone in pairs(self:table("zones") or {}) do
        local mine, writer = zone.guid == core.character, core.roster.members[zone.guid]
        local absent = first == core.character
            and zone.guid ~= guid
            and writer
            and addon.RosterReader.away(writer)
        if at < zone.at + zone.wait and (mine and told[map] ~= zone.at or not mine and absent) then
            local send = { map = map, version = zone.version, at = zone.at, wait = zone.wait }
            self:whisper(Wire.single(send, nil, absent and zone.guid), guid)
        end
    end
end

local function heardBeacon(self, packet, sender, now)
    local at = self.core.platform:serverTime()
    if not at or packet.start > at + 300 or packet.joined > at + 300 then
        return
    end
    -- A zone is held also when nobody here knows of the campaign, as after a long fight.
    for _, send in ipairs(packet.sends) do
        if send.at <= at + 5 then
            hold(self, sender, send)
        end
    end
    if not self.campaign then
        if not packet.recruiter then
            return
        end
        self.campaign = open(packet.start, packet.starter)
    elseif not sameCampaign(self.campaign, packet) and earlier(packet, self.campaign) then
        self.campaign.start, self.campaign.starter = packet.start, packet.starter
        self:announce(now + 1)
    end
    local campaign = self.campaign
    local known = campaign.people[sender]
    -- Who reloads is never missed by the others, but hears nothing meanwhile.
    local fresh = not known or known.left ~= nil or packet.asks
    -- Who was not here yet may have the contacts of the campaigns of the last day.
    local since = known and (known.left or at) - Service.silence or at - 86400
    local entry = person(self, sender, campaign)
    for _, field in ipairs({ "recruiter", "away", "idle", "map", "joined", "sends", "stamp" }) do
        entry[field] = packet[field]
    end
    entry.sent = math.max(entry.sent, packet.sent)
    entry.invited, entry.entered =
        math.max(entry.invited, packet.invited), math.max(entry.entered, packet.entered)
    for index, value in ipairs(packet.replies) do
        entry.replies[index] = value
    end
    entry.seen, entry.left = now, nil
    for _, send in ipairs(packet.sends) do
        if send.at <= at + 5 then
            count(campaign, sender, send)
        end
    end
    if packet.asks then
        tellZones(self, sender, at)
        if self.joined then
            self:announce(now + 1 + self.core.platform.jitter())
        end
    end
    if self.joined and fresh and packet.recruiter then
        self:briefRecruiter(sender, since)
    end
    self:heardStamp(sender, packet.stamp, now)
end

-- Somebody wrote without a campaign, or is about to: who holds a zone says so.
local function heardSingle(self, packet, sender, now)
    local at = self.core.platform:serverTime()
    if packet.send and packet.send.at <= at + 5 then
        hold(self, packet.writer or sender, packet.send)
    end
    if packet.asks then
        tellZones(self, sender, at)
        if self.joined then
            self:announce(now + 1 + self.core.platform.jitter())
        end
    end
end

local function gone(self, guid, at)
    local campaign = self.campaign
    local entry = campaign and campaign.people[guid]
    if entry and not entry.left then
        entry.left = at
        if self:recruiters() == 0 then
            -- Who left last tells the past campaign to who reads them.
            self:finish(at, false)
        end
    end
end

function Service:receive(message, channel, sender, now)
    local at = self.core.platform:serverTime()
    if not at then
        return
    end
    if message:sub(1, 2) == "D|" then
        self:record(message, channel, sender, now)
        return
    end
    local packet = Wire.unpack(message)
    if not packet then
        return
    end
    local private = packet.kind == "C" or packet.kind == "M"
    if packet.kind ~= "H" and packet.kind ~= "S" and private ~= (channel == "WHISPER") then
        return
    end
    if packet.kind == "B" then
        heardBeacon(self, packet, sender, now)
    elseif packet.kind == "X" then
        gone(self, sender, at)
    elseif packet.kind == "S" then
        heardSingle(self, packet, sender, now)
    elseif packet.kind == "H" then
        self:heardHello(sender, packet.stamp, now)
    elseif packet.kind == "C" then
        self:heardContact(packet, sender)
    else
        self:heardLine(packet)
    end
end

--- A record in fragments: a change of the texts or a past campaign.
function Service:record(message, channel, sender, now)
    local digest, index, total, part = addon.RecordWire.fragment(message, Wire.maxParts)
    if not digest or not self.fragments then
        return
    end
    local key = sender .. ":" .. channel .. ":" .. digest
    local body = self.fragments:push(key, sender, digest, index, total, part, now)
    if body and body:sub(1, 2) == "E|" then
        self:acceptEdit(Wire.unpackEdit(body), sender)
    elseif body and body:sub(1, 2) == "Y|" then
        self:acceptYield(Wire.unpackYield(body), sender)
    elseif body and channel == "WHISPER" and body:sub(1, 2) == "T|" then
        self:heardTalk(Wire.unpackTalk(body))
    elseif body and channel == "WHISPER" then
        self:acceptPast(Wire.unpackPast(body))
    end
end

--- A small packet for one member, sent as soon as the client allows.
function Service:whisper(message, guid)
    if message and #self.queue < 60 then
        self.queue[#self.queue + 1] = { message = message, guid = guid }
    end
end

-- Members gone without a word, and the end of a campaign without recruiters.
local function expire(self, now, at)
    local campaign = self.campaign
    if not campaign then
        return
    end
    local members = self.core.roster.members
    for guid, entry in pairs(campaign.people) do
        if guid ~= self.core.character and not entry.left then
            local member = members[guid]
            local silent = now - (entry.seen or 0)
            local offline = not member or addon.RosterReader.away(member) and silent > 10
            if offline or silent > Service.silence then
                entry.left = at
            end
        end
    end
    if self:recruiters() > 0 then
        campaign.orphan = nil
    elseif not campaign.orphan then
        -- A reload or a crash: they have a while to come back.
        campaign.orphan = now
    elseif now - campaign.orphan > Service.grace or now < campaign.orphan then
        -- The first of who is left tells it; with nobody, who comes back.
        local first = self:people()[1]
        self:finish(at, self.joined == true and first ~= nil and first.guid == self.core.character)
    end
end

--- Tells the guild about this member now.
function Service:beacon(now)
    local core = self.core
    local message = Wire.beacon(self.campaign, self:own(), self:stamp(), self.asks)
    if core:sendAddon(message, nil, Wire.prefix) == "sent" then
        self.beaconAt, self.asks = now + Service.every + core.platform.jitter(), nil
        keep(self)
    else
        self.beaconAt = now + 2
    end
end

local function transmit(self, now)
    local core = self.core
    local first = self.queue[1]
    if self.beaconAt and now >= self.beaconAt and self.joined and self:own() then
        self:beacon(now)
        return true
    elseif first then
        local result = core:sendAddon(first.message, first.guid, Wire.prefix)
        if result ~= "throttled" then
            table.remove(self.queue, 1)
        end
        return true
    end
    return self.outbox:drain({}, now)
end

--- Returns whether something was sent.
function Service:tick(now, allowed)
    local at = self.core.platform:serverTime()
    if not self.registered or not at then
        return false
    end
    if now >= (self.nextLook or 0) then
        self.nextLook = now + 1
        if self:active() then
            look(self, now)
            countTurns(self, now)
            self:askToGoOn(now)
        end
        if self.solo and not self:recruits() then
            self:leave()
        end
        expire(self, now, at)
        self:tickContacts(at)
        self:tickTexts(now)
        self:tickYields(now)
    end
    local pending = self.pending
    if pending and now - pending.now >= Service.confirm then
        if pending.hidden then
            sent(self)
        else
            self.pending, self.notice = nil, "recruitNotSent"
            self:watch()
        end
    end
    return allowed and transmit(self, now) or false
end
