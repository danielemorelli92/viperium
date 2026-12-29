local _, addon = ...
local Wire, Service, Model = addon.RecruitWire, addon.Recruiting, addon.OutsideModel
-- Who answers a message of the campaign by whisper. Only whispers count, and
-- only from people outside the guild, the friends and the group, within a
-- quarter of an hour of the player's own message.
--
-- A helper passes the contact to the recruiters with a click; only then the line
-- leaves this client, and only for them. One recruiter takes care of it, the
-- others see who. A contact kept without writing or inviting goes back to
-- everybody after five minutes. Contacts are kept a week.

-- Seconds after the own message in which a whisper is an answer.
Service.window = 900
-- A contact taken without a word goes back to everybody.
Service.hold = 300
-- Nobody took it: who received it hears so.
Service.untaken = 120
Service.keep = 7 * 86400
-- Two who take a contact at once: the first wins.
local TOGETHER = 10
local MAXIMUM = 200

local classIDs = {
    WARRIOR = 1,
    PALADIN = 2,
    HUNTER = 3,
    ROGUE = 4,
    PRIEST = 5,
    SHAMAN = 7,
    MAGE = 8,
    WARLOCK = 9,
    DRUID = 11,
}

function Service:resetContacts()
    self.hidden, self.awaiting, self.rosterSeen, self.told = {}, nil, nil, {}
end

function Service:contacts(create)
    return self:table("contacts", create) or {}
end

--- The class of a contact for its colour, when the client knows it.
function Service:classOf(contact)
    local api = self.core.platform.api
    if not contact.classID and contact.guid and type(api.GetPlayerInfoByGUID) == "function" then
        local ok, _, class = pcall(api.GetPlayerInfoByGUID, contact.guid)
        contact.classID = ok and classIDs[self.core.platform:plain(class) or ""] or nil
    end
    return contact.classID
end

local function mine(self, contact)
    return contact.from == self.core.character
end

local function tellPerson(self, contact, guid, withLine)
    self:whisper(Wire.contact(contact), guid)
    if withLine and contact.text then
        self:whisper(Wire.line(contact), guid)
    end
end

--- Who can take a contact now: the recruiters of the campaign, or without one
--- the members online of the same rank and above. Whoever cannot invite does
--- not keep it.
function Service:others(contact)
    local core, list = self.core, {}
    if self.joined then
        for _, entry in ipairs(self:people()) do
            if entry.person.recruiter and entry.guid ~= core.character then
                list[#list + 1] = entry.guid
            end
        end
        return list
    end
    local function role(guid)
        return addon.Permissions.roleFor(core.roster, core.policy.record, guid)
    end
    -- Who handed it over told the ones above them: they all hear what follows.
    local own = math.max(role(core.character), contact and role(contact.from) or 1)
    for guid in pairs(core.sync and core.sync.peers or {}) do
        local member = core.roster.members[guid]
        if member and not addon.RosterReader.away(member) and role(guid) <= own then
            list[#list + 1] = guid
        end
    end
    table.sort(list)
    list[13] = nil
    return list
end

-- The recruiters hear of a contact, and who received it. Without a campaign only
-- of one that was handed over.
local function share(self, contact, withLine)
    local told = { [self.core.character] = true }
    for _, guid in ipairs((self.joined or contact.shared) and self:others(contact) or {}) do
        told[guid] = true
        tellPerson(self, contact, guid, withLine)
    end
    local member = self.core.roster.members[contact.from]
    if not told[contact.from] and member and not addon.RosterReader.away(member) then
        tellPerson(self, contact, contact.from)
    end
end

local function set(self, contact, state, by)
    contact.state, contact.by = state, by
    contact.changed = math.max(self.core.platform:serverTime() or 0, contact.changed or 0)
    share(self, contact)
end

--- A recruiter who has just come hears of the open contacts, from one alone.
function Service:briefRecruiter(guid)
    local me = self.joined and self:own()
    if not me or not me.recruiter then
        return
    end
    for _, entry in ipairs(self:people()) do
        if entry.person.recruiter and entry.guid ~= guid and entry.guid < self.core.character then
            return
        end
    end
    for _, contact in pairs(self:contacts()) do
        if contact.state ~= "new" and Wire.ranks[contact.state] < Wire.ranks.refused then
            tellPerson(self, contact, guid, contact.shared)
        end
    end
end

-- Who writes ---------------------------------------------------------------

local function known(self, key, guid)
    local core, platform = self.core, self.core.platform
    if core.roster.byName[key] or guid and core.roster.members[guid] then
        return true
    elseif not guid then
        return false
    end
    local friends = platform.api.C_FriendList
    return platform:inOwnGroup(guid) or friends ~= nil and platform:read(friends.IsFriend, guid) == true
end

--- A whisper received. Returns true when it is an answer to the campaign.
--- `claimed`: the search outside the guild has it already.
function Service:whispered(text, name, flag, guid, claimed)
    local key, at = Model.nameKey(name), self.core.platform:serverTime()
    if not key or not at or not self.core:ready() then
        return false
    end
    text = Model.plainText(text)
    local contact = self:contacts()[key]
    if contact and contact.state ~= "entered" and (self:active() or self:recruits()) then
        if contact.state == "refused" then
            -- They thought again.
            contact.state, contact.by, contact.changed = mine(self, contact) and "new" or "open", nil, at
        end
        -- The line of a contact that others have too stays here.
        if mine(self, contact) or contact.by == self.core.character then
            contact.text, contact.wrote = text or contact.text, at
            self.hidden[key] = nil
            return true
        end
        return false
    end
    local me = self:own()
    local last = me and me.sends[1]
    if
        claimed
        or not last
        or at - last.at > Service.window
        or flag == "GM"
        or known(self, key, addon.isGUID(guid) and guid or nil)
    then
        return false
    end
    me.replies[last.version] = me.replies[last.version] + 1
    self:announce(self.core.platform:time() + 5)
    self:contacts(true)[key] = {
        name = name,
        guid = addon.isGUID(guid) and guid or nil,
        text = text,
        state = "new",
        from = self.core.character,
        version = last.version,
        map = last.map,
        at = at,
        wrote = at,
        changed = at,
    }
    return true
end

--- The first whisper that the player sends to somebody: they are no answer.
function Service:wroteTo(name)
    local key = Model.nameKey(name)
    local contact = key and self:contacts()[key]
    if contact and contact.state == "taken" and contact.by == self.core.character then
        set(self, contact, "written", self.core.character)
    end
end

-- What the player does ------------------------------------------------------

--- Opens the whisper to a contact, for the player to write.
function Service:write(contact)
    local platform = self.core.platform
    local chat = platform.api.ChatFrameUtil
    if chat and type(chat.SendTell) == "function" then
        platform:read(chat.SendTell, contact.name)
    end
    local own = self:own()
    local recruiter = own and own.recruiter or not own and self:recruits()
    if recruiter and (contact.state == "new" or contact.state == "taken") then
        set(self, contact, "written", self.core.character)
    elseif not recruiter then
        self:hide(contact)
    end
end

--- Sends one of the ready phrases, from a click.
function Service:tell(contact, key)
    local api = self.core.platform.api
    local chat = api.C_ChatInfo
    local send = chat and chat.SendChatMessage or api.SendChatMessage
    if type(send) ~= "function" or not pcall(send, self:phrase(key), "WHISPER", nil, contact.name) then
        return "recruitNotSent"
    end
    contact["told" .. key] = true
    self:hide(contact)
    return "recruitTold"
end

--- Hands a contact over, with the line they wrote.
function Service:pass(contact)
    if #self:others() == 0 then
        return "recruitNobody"
    end
    contact.state, contact.by, contact.shared = "open", nil, true
    contact.changed = math.max(self.core.platform:serverTime(), contact.changed)
    share(self, contact, true)
    return "recruitPassed"
end

--- Takes care of a contact, or of one that nobody writes to.
function Service:take(contact)
    if contact.state ~= "open" then
        return "recruitTaken"
    end
    set(self, contact, "taken", self.core.character)
end

--- Leaves a contact to the others.
function Service:release(contact)
    self:pass(contact)
    contact.state, contact.by = "open", nil
    self:hide(contact)
end

function Service:refuse(contact)
    set(self, contact, "refused", self.core.character)
end

--- It was not about the guild: as if they had never answered.
function Service:discard(contact)
    local me, key = self:own(), Model.nameKey(contact.name)
    if me and mine(self, contact) and me.replies[contact.version] > 0 then
        me.replies[contact.version] = me.replies[contact.version] - 1
        self:announce(self.core.platform:time() + 5)
    end
    self:contacts()[key] = nil
end

function Service:invite(contact)
    local platform = self.core.platform
    local api = platform.api
    local guild = api.C_GuildInfo
    local call = guild and guild.Invite or api.GuildInvite
    if not self:recruits() or type(call) ~= "function" then
        return "recruitCannotInvite"
    end
    self.awaiting = { key = Model.nameKey(contact.name), now = platform:time() }
    self:watch()
    if not pcall(call, contact.name) then
        self.awaiting = nil
        self:watch()
        return "recruitCannotInvite"
    end
    local me = self:own()
    if me and not contact.counted then
        contact.counted = true
        me.invited = me.invited + 1
        self:announce(platform:time() + 5)
    end
    set(self, contact, "invited", self.core.character)
    return "recruitInvited"
end

-- What the client says of an invitation, from its own sentences.
local function matches(pattern, text)
    if type(pattern) ~= "string" then
        return nil
    end
    local plain = pattern:gsub("[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%%%[%d%$]*s", "(.-)")
    return text:match("^" .. plain .. "$")
end

--- A line of the system, heard only while an invitation is open.
function Service:systemLine(text)
    local awaiting, api = self.awaiting, self.core.platform.api
    local contact = awaiting and self:contacts()[awaiting.key]
    if not contact or type(text) ~= "string" then
        return
    end
    for global, state in pairs({
        ERR_ALREADY_IN_GUILD_S = "otherGuild",
        ERR_GUILD_DECLINE_S = "refused",
        ERR_GUILD_DECLINE_AUTO_S = "refused",
        ERR_GUILD_PLAYER_NOT_FOUND_S = "written",
    }) do
        local name = matches(api[global], text)
        if name and Model.nameKey(name) == awaiting.key then
            self.awaiting = nil
            self:watch()
            contact.absent = state == "written" or nil
            self.hidden[awaiting.key] = nil
            set(self, contact, state, self.core.character)
            return
        end
    end
end

-- What the others say ------------------------------------------------------

function Service:heardContact(packet)
    local core = self.core
    local at, key = core.platform:serverTime(), Model.nameKey(packet.name)
    local contacts = self:contacts(true)
    local contact = contacts[key]
    local concerns = self:recruits() or packet.from == core.character and contact
    if not key or not concerns or packet.changed > at + 300 or at - packet.at > Service.keep then
        return
    end
    if not contact then
        if addon.count(contacts) >= MAXIMUM then
            return
        end
        contact = { name = packet.name, changed = 0, state = "open" }
        contacts[key] = contact
    elseif contact.state == "taken" and packet.state == "taken" and contact.by ~= packet.by then
        -- Two at once: the first keeps it, by name when the second is the same.
        local first = packet.changed < contact.changed
            or packet.changed == contact.changed and packet.by < contact.by
        if math.abs(packet.changed - contact.changed) <= TOGETHER and not first then
            return
        end
    elseif
        packet.changed < contact.changed
        or packet.changed == contact.changed
            and contact.state ~= "new"
            and Wire.ranks[packet.state] <= Wire.ranks[contact.state]
    then
        return
    end
    for _, field in ipairs({ "state", "by", "from", "version", "map", "at", "changed" }) do
        contact[field] = packet[field]
    end
    contact.guid = packet.guid or contact.guid
    self.hidden[key] = nil
    if packet.state == "invited" or packet.state == "entered" then
        contact.absent = nil
    end
end

function Service:heardLine(packet)
    local contact = self:contacts()[Model.nameKey(packet.name)]
    if contact and not mine(self, contact) and self:recruits() then
        contact.text, contact.shared = packet.text, true
    end
end

-- As time goes by ----------------------------------------------------------

local function entered(self, contact, at)
    local member = self.core.roster.byName[Model.nameKey(contact.name)]
    if not member then
        return
    end
    local before = contact.state
    contact.member = type(member) == "string" and member or contact.guid
    if before == "new" then
        contact.state, contact.by, contact.changed = "entered", self.core.character, at
        return
    end
    contact.state, contact.by, contact.changed = "entered", contact.by or self.core.character, at
    local me = self:own()
    if me and contact.by == self.core.character and before == "invited" then
        me.entered = me.entered + 1
        self:announce(self.core.platform:time() + 5)
    elseif contact.by == self.core.character and before == "invited" then
        self:lateEntry(contact, at)
    end
end

function Service:tickContacts(at)
    local contacts, roster = self:contacts(), self.core.roster
    local changed = roster ~= self.rosterSeen
    self.rosterSeen = roster
    for key, contact in pairs(contacts) do
        if type(contact) ~= "table" or not contact.at or at - contact.at > Service.keep then
            contacts[key] = nil
        else
            if contact.state == "taken" and at - contact.changed >= Service.hold then
                -- Every client comes to the same without a word.
                contact.state, contact.by, contact.changed = "open", nil, contact.changed + Service.hold
                self.hidden[key] = nil
            end
            if changed and contact.state ~= "entered" then
                entered(self, contact, at)
            end
        end
    end
    local awaiting = self.awaiting
    if awaiting and self.core.platform:time() - awaiting.now > 300 then
        self.awaiting = nil
        self:watch()
    end
end

--- A player who leaves the campaign keeps the contacts only if they can invite.
function Service:leaveContacts()
    if not self:recruits() then
        local data = self:data()
        if data then
            data.contacts = nil
        end
    end
end

--- The line of a contact between quotes, or that they wrote.
function Service.quote(contact)
    local texts = addon.L.recruit
    return contact.text and texts.quote:format(addon.Widgets.display(contact.text)) or texts.wroteYou
end

-- What to show --------------------------------------------------------------

function Service:hide(contact)
    self.hidden[Model.nameKey(contact.name)] = contact.wrote or contact.changed
end

local priority = { helper = 1, own = 1, offer = 2, mine = 3, handed = 4, untaken = 1, otherGuild = 2 }

-- The card of a contact for this player, nil when it asks nothing of them.
local function cardOf(self, contact, at, recruiter)
    local me = self.core.character
    if contact.state == "new" then
        return recruiter and "own" or "helper"
    elseif contact.state == "open" then
        if mine(self, contact) and not recruiter then
            return at - contact.changed >= Service.untaken and "untaken" or nil
        end
        return recruiter and "offer" or nil
    elseif contact.by == me then
        if contact.state == "taken" or contact.state == "written" and contact.absent then
            return "mine"
        elseif contact.state == "otherGuild" and not contact.toldg then
            return "otherGuild"
        end
        -- They wrote again after the answer of the player.
        return (contact.wrote or 0) > contact.changed
                and contact.state ~= "refused"
                and contact.state ~= "entered"
                and "mine"
            or nil
    elseif mine(self, contact) and contact.shared and not contact.toldh and contact.state == "taken" then
        return "handed"
    end
end

--- The contacts that ask something of the player now, { kind, contact }, the
--- most pressing first. Without a campaign only recruiters have any.
function Service:cards()
    local at, own = self.core.platform:serverTime(), self:own()
    local result = {}
    local recruiter = own and own.recruiter or not own and self:recruits()
    if not at or not own and not recruiter then
        return result
    end
    for key, contact in pairs(self:contacts()) do
        local kind = cardOf(self, contact, at, recruiter)
        local again = (contact.wrote or 0) > contact.changed
        -- Without a campaign: who writes again, or was just handed over.
        local asked = own or again or kind == "offer" and at - contact.changed < Service.window
        if kind and self.hidden[key] ~= (contact.wrote or contact.changed) and asked then
            result[#result + 1] = { kind = kind, contact = contact }
        end
    end
    table.sort(result, function(left, right)
        if priority[left.kind] ~= priority[right.kind] then
            return priority[left.kind] < priority[right.kind]
        end
        return left.contact.at < right.contact.at
    end)
    return result
end

local places = {
    new = "waiting",
    open = "waiting",
    taken = "running",
    written = "running",
    invited = "running",
    otherGuild = "running",
    refused = "closed",
    entered = "closed",
}

--- The contacts of the page: { waiting, running, closed }, the newest first.
function Service:lists()
    local result = { waiting = {}, running = {}, closed = {} }
    for _, contact in pairs(self:contacts()) do
        local list = result[places[contact.state]]
        if list then
            list[#list + 1] = contact
        end
    end
    for _, list in pairs(result) do
        table.sort(list, function(left, right)
            if left.at ~= right.at then
                return left.at > right.at
            end
            return left.name < right.name
        end)
    end
    return result
end
