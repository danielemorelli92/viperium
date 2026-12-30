local _, addon = ...
local Wire, Service, Model = addon.RecruitWire, addon.Recruiting, addon.OutsideModel
-- Who answers a message of the campaign by whisper. Only whispers count, and
-- only from people outside the guild, the friends and the group, within a
-- quarter of an hour of the player's own message.
--
-- A helper passes the contact to the recruiters with a click; only then the line
-- leaves this client, and only for them. One recruiter takes care of it, the
-- others see who. A contact kept without writing or inviting goes back to
-- everybody after five minutes: opening the chat is not writing. Contacts are kept
-- a week by who can invite, and by the others while they take part.
--
-- The client forbids addons to invite to the guild (seen on 2026-12-30): recruiters
-- paste the line of the chat (`inviteLine`), and the sentences of the game say what becomes of it.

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
    self.hidden, self.hearing, self.rosterSeen, self.writing = {}, nil, nil, nil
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

-- Whether the player takes care of who answers: as a recruiter of the campaign, or
-- without one as whoever can invite.
local function recruiter(self)
    local own = self:own()
    if own then
        return own.recruiter == true
    end
    return self:recruits()
end

--- Whether a contact waits for the first word of who received it: nobody else has
--- heard what they wrote.
function Service:unwritten(contact)
    return contact.state == "new" or contact.state == "open" and not contact.shared and mine(self, contact)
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
    local friends, battle = platform.api.C_FriendList, platform.api.C_BattleNet
    if platform:inOwnGroup(guid) or friends and platform:read(friends.IsFriend, guid) == true then
        return true
    end
    -- A friend of Battle.net, whatever the character.
    local account = battle and platform:read(battle.GetAccountInfoByGUID, guid)
    return type(account) == "table" and platform:plain(account.isFriend) == true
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

--- A whisper of the player has left: only now somebody wrote to the contact.
function Service:wroteTo(name)
    local key, me = Model.nameKey(name), self.core.character
    local contact = key and self:contacts()[key]
    if not contact or not recruiter(self) then
        return
    elseif contact.state == "open" or contact.state == "taken" and contact.by == me then
        set(self, contact, "written", me)
    end
end

-- What the player does ------------------------------------------------------

--- Opens the whisper to a contact, for the player to write. Nothing has left yet:
--- the recruiter has the contact for a while, and `wroteTo` hears the message. The card
--- stays, before the others, to invite them or to pass them on while they talk.
function Service:write(contact)
    local platform, me = self.core.platform, self.core.character
    local chat = platform.api.ChatFrameUtil
    if chat and type(chat.SendTell) == "function" then
        platform:read(chat.SendTell, contact.name)
    end
    local held = contact.state == "taken" and contact.by == me
    self.writing = Model.nameKey(contact.name)
    if not recruiter(self) then
        -- Handed over and nobody came: there is nothing else to do with them.
        if contact.shared then
            self:hide(contact)
        end
    elseif held or contact.state == "new" or contact.state == "open" then
        set(self, contact, "taken", me)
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
    if contact.state ~= "new" then
        -- The others have it too.
        self:refuse(contact)
    end
    if me and mine(self, contact) and me.replies[contact.version] > 0 then
        me.replies[contact.version] = me.replies[contact.version] - 1
        self:announce(self.core.platform:time() + 5)
    end
    self:contacts()[key] = nil
end

-- One more invited, once for each contact and only when the game says so: who is not
-- in the game or has a guild was not invited.
local function count(self, contact)
    local me = self:own()
    if me and not contact.counted then
        contact.counted = true
        me.invited = me.invited + 1
        self:announce(self.core.platform:time() + 5)
    end
end

--- The line of the chat that invites a contact: the client takes it only from the
--- hand of the player. Whoever asks for it takes care of the contact.
function Service:inviteLine(contact)
    if contact.state == "new" or contact.state == "open" then
        set(self, contact, "taken", self.core.character)
    end
    return "/ginvite " .. contact.name
end

-- What the client says of an invitation, from its own sentences.
local function matches(pattern, text)
    if type(pattern) ~= "string" then
        return nil
    end
    local plain = pattern:gsub("[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%%%[%d%$]*s", "(.-)")
    return text:match("^" .. plain .. "$")
end

-- What becomes of a contact after each sentence. The first says that the invitation
-- has left: its answer may still come.
local sentences = {
    ERR_GUILD_INVITE_S = "invited",
    ERR_ALREADY_IN_GUILD_S = "otherGuild",
    ERR_GUILD_DECLINE_S = "refused",
    ERR_GUILD_DECLINE_AUTO_S = "refused",
    ERR_GUILD_PLAYER_NOT_FOUND_S = "written",
    ERR_ALREADY_INVITED_TO_GUILD_S = "written",
}
-- Why who could not be invited has to wait.
local delays = { ERR_GUILD_PLAYER_NOT_FOUND_S = "away", ERR_ALREADY_INVITED_TO_GUILD_S = "asked" }

--- A line of the system, heard only while a contact is open: it says what became of
--- an invitation the player made by hand.
function Service:systemLine(text)
    local api = self.core.platform.api
    if type(text) ~= "string" then
        return
    end
    for global, state in pairs(sentences) do
        local name = matches(api[global], text)
        local key = name and Model.nameKey(name)
        local contact = key and self:contacts()[key]
        -- Who declined can be invited again.
        if contact and contact.state ~= "entered" and (contact.state ~= "refused" or state == "invited") then
            if state == "invited" or state == "refused" then
                count(self, contact)
            end
            self.hidden[key] = nil
            contact.absent = delays[global]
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
    -- Not every client may say that the invitation has left: who took care of them
    -- until they came has invited them, and of a new one only its recruiter knows.
    -- Of an open one nobody took care.
    local keeper = contact.by or before == "new" and recruiter(self) and self.core.character
    contact.state, contact.by, contact.changed = "entered", keeper or self.core.character, at
    if keeper ~= self.core.character or before == "refused" then
        return
    end
    local me = self:own()
    if me then
        count(self, contact)
        me.entered = me.entered + 1
        self:announce(self.core.platform:time() + 5)
    else
        self:lateEntry(contact, at)
    end
end

function Service:tickContacts(at)
    local contacts, roster = self:contacts(), self.core.roster
    local changed, open = roster ~= self.rosterSeen, false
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
            local closed = contact.state == "refused" and at - contact.changed > Service.window
            open = open or contact.state ~= "entered" and not closed
        end
    end
    local hearing = open and recruiter(self)
    if hearing ~= (self.hearing or false) then
        self.hearing = hearing
        self:watch()
    end
end

--- Who took part as `me` keeps the contacts only if they can invite. The list is one
--- for the characters of the account: only what this one received goes away.
function Service:forgetContacts(me)
    if me.recruiter then
        return
    end
    local contacts = self:contacts()
    for key, contact in pairs(contacts) do
        if type(contact) ~= "table" or mine(self, contact) then
            contacts[key] = nil
        end
    end
end

--- The line of a contact between quotes, or that they wrote and to whom.
function Service:quote(contact)
    local texts = addon.L.recruit
    if contact.text then
        return texts.quote:format(addon.Widgets.display(contact.text))
    end
    return mine(self, contact) and texts.wroteYou or texts.wroteUs
end

-- What to show --------------------------------------------------------------

function Service:hide(contact)
    self.hidden[Model.nameKey(contact.name)] = contact.wrote or contact.changed
end

local priority = { helper = 1, own = 1, offer = 2, mine = 3, handed = 4, untaken = 1, otherGuild = 2 }

-- The card of a contact for this player, nil when it asks nothing of them.
local function cardOf(self, contact, at, invites)
    local me = self.core.character
    if self:unwritten(contact) then
        return invites and "own" or "helper"
    elseif contact.state == "open" then
        if mine(self, contact) then
            -- Handed over: they hear when nobody takes it.
            return at - contact.changed >= Service.untaken and "untaken" or nil
        end
        return invites and "offer" or nil
    elseif contact.by == me then
        -- While they talk, "Invita" stays at hand.
        local talking = contact.state == "written" and at - contact.changed < Service.window
        if contact.state == "taken" or talking or contact.state == "written" and contact.absent then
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

--- The contacts that ask something of the player now, { kind, contact }, first the
--- one they are writing to, then the most pressing. Without a campaign only recruiters have any.
function Service:cards()
    local at, own, invites = self.core.platform:serverTime(), self:own(), recruiter(self)
    local result = {}
    if not at or not own and not invites then
        return result
    end
    for key, contact in pairs(self:contacts()) do
        local kind = cardOf(self, contact, at, invites)
        local again = (contact.wrote or 0) > contact.changed
        -- Without a campaign: who writes again, was just handed over or came back.
        local recent = contact.state == "open" and at - contact.changed < Service.window
        local asked = own or again or recent or key == self.writing
        if kind and self.hidden[key] ~= (contact.wrote or contact.changed) and asked then
            local first = key == self.writing and 0 or priority[kind]
            result[#result + 1] = { kind = kind, contact = contact, priority = first }
        end
    end
    table.sort(result, function(left, right)
        if left.priority ~= right.priority then
            return left.priority < right.priority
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
