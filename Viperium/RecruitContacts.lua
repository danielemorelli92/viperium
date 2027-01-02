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
-- A conversation without a word from either side leaves the screen after `quiet`; who
-- writes again after `window` starts another.
Service.quiet = 300
-- A conversation without a word for this long is closed, and an invitation without an
-- answer is for another day (owner, 2027-01-01).
Service.silence = 1800
-- A conversation that never pauses is told to the others this often.
local TELLS = 900
-- Nobody took it: who received it hears so.
Service.untaken = 120
Service.keep = 7 * 86400
-- How long after they came in a newcomer can be welcomed (owner, 2027-01-01).
Service.greeting = 300
-- Two who take a contact at once: the first wins.
local TOGETHER = 10
local MAXIMUM = 200
-- Who was let go, told to who comes: the last ones, or the queue has no room for the news.
local REFUSED = 20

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
    self.hearing, self.rosterSeen = nil, nil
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

-- The screen and a contact, kept with it so that a /reload changes nothing:
--   shut    the player closed the card or the line
--   rung    its sound was heard
--   talk    since when the player talks with them: a line in place of the card
--   again   they came back, and wait for an answer
--   spoke   the last message of the player
--   final   a recruiter said no: nothing they write brings them back
--   dropped it was not about the guild: not in the page either
-- `asks` is something new to say of them; the lines of one conversation are not.
local function asks(contact)
    contact.shut = nil
end

local function comesBack(contact, at)
    contact.shut, contact.rung = nil, nil
    contact.talk, contact.again = at, at
end

local function lastWord(contact)
    local lines = contact.lines
    local said = lines and lines[#lines] and lines[#lines].at or 0
    return math.max(contact.wrote or 0, contact.spoke or 0, contact.changed or 0, said)
end

--- Whether the conversation went out by itself: nobody said no, and a word of either
--- opens it again. Every client comes to it alone, from the lines it was told.
function Service.silent(_, contact, at)
    return contact.state == "written" and not contact.again and at - lastWord(contact) >= Service.silence
end

local places = {
    new = "waiting",
    open = "waiting",
    taken = "running",
    thinking = "again",
    otherGuild = "again",
    refused = "closed",
    entered = "closed",
}

--- Where a contact is in the page: "waiting" for somebody, "running", to hear "again"
--- or "closed".
function Service:groupOf(contact, at)
    if contact.state == "written" then
        return self:silent(contact, at) and "closed" or "running"
    elseif contact.state == "invited" then
        return at - contact.changed >= Service.silence and "again" or "running"
    end
    return places[contact.state]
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
    local told = contact
    if contact.lapsed then
        -- Only what was heard is told: that the time ran out each client sees by itself.
        told = setmetatable(
            { state = "taken", by = contact.taker, changed = contact.lapsed },
            { __index = contact }
        )
    end
    self:whisper(Wire.contact(told), guid)
    if withLine and contact.text then
        self:whisper(Wire.line(contact), guid)
    end
end

--- Who can take a contact now: the recruiters of the campaign that is on, and for who
--- does not take part also the members online of the same rank and above. Whoever
--- cannot invite does not keep it.
function Service:others(contact)
    local core, list, rest = self.core, {}, {}
    local listed = { [core.character] = true }
    for _, entry in ipairs(self:people()) do
        if entry.person.recruiter and not listed[entry.guid] then
            list[#list + 1], listed[entry.guid] = entry.guid, true
        end
    end
    if self.joined then
        return list
    end
    local function role(guid)
        return addon.Permissions.roleFor(core.roster, core.policy.record, guid)
    end
    -- Who handed it over told the ones above them: they all hear what follows.
    local own = math.max(role(core.character), contact and role(contact.from) or 1)
    for guid in pairs(core.sync and core.sync.peers or {}) do
        local member = core.roster.members[guid]
        if member and not listed[guid] and not addon.RosterReader.away(member) and role(guid) <= own then
            rest[#rest + 1] = guid
        end
    end
    table.sort(rest)
    for index = 1, math.min(#rest, 12 - #list) do
        list[#list + 1] = rest[index]
    end
    return list
end

-- Without a campaign the others hear only of a contact that they know already: one
-- that was handed over, that came from them or that they heard of in the campaign.
local function told(self, contact)
    return self.joined or contact.shared or contact.heard or contact.spread
end

-- The recruiters hear of a contact, and who received it.
local function share(self, contact, withLine)
    local done = { [self.core.character] = true }
    for _, guid in ipairs(told(self, contact) and self:others(contact) or {}) do
        done[guid] = true
        contact.spread = contact.spread or self.joined and true or nil
        tellPerson(self, contact, guid, withLine)
    end
    local member = self.core.roster.members[contact.from]
    if not done[contact.from] and member and not addon.RosterReader.away(member) then
        tellPerson(self, contact, contact.from)
    end
end

-- What was said with a contact, until the recruiter says no or invites them
-- (owner, 2026-12-31): { { at, by, text }, ... }, `by` nil for the contact.
local function note(contact, by, text, at)
    if contact.sealed or not text or text == "" then
        return
    end
    contact.lines = contact.lines or {}
    table.insert(contact.lines, { at = at, by = by, text = text })
    if #contact.lines > Wire.talkLines then
        table.remove(contact.lines, 1)
    end
end

-- The conversation goes to who already hears of the contact.
local function tellTalk(self, contact)
    if not contact.lines or not self.outbox or not told(self, contact) then
        return
    end
    contact.toldLine, contact.toldAt = contact.lines[#contact.lines].at, self.core.platform:serverTime()
    local body = Wire.packTalk(contact.name, contact.lines)
    local frames = body and addon.RecordWire.frames(body, Wire.maxParts)
    for _, guid in ipairs(frames and self:others(contact) or {}) do
        self.outbox:enqueue(frames, guid, "talk" .. contact.name)
    end
end

-- The recruiters read the last words of each other: a conversation is told when it
-- pauses, not line by line.
local function tellPause(self, contact, at)
    local lines = contact.lines
    local last = lines and lines[#lines]
    if
        not last
        or contact.sealed
        or contact.by ~= self.core.character
        or contact.state == "taken"
        or contact.toldLine and last.at <= contact.toldLine
    then
        return
    elseif at - last.at >= Service.quiet or at - (contact.toldAt or contact.changed) >= TELLS then
        tellTalk(self, contact)
    end
end

local function seal(self, contact)
    if not contact.sealed then
        contact.sealed = true
        tellTalk(self, contact)
    end
end

--- What another recruiter, or who handed the contact over, said with them.
function Service:heardTalk(talk)
    local contact = talk and self:contacts()[Model.nameKey(talk.name)]
    if not contact or contact.dropped or not self:recruits() then
        return
    end
    local lines, known = contact.lines or {}, {}
    local function identity(line)
        return line.at .. ":" .. (line.by or "") .. ":" .. line.text
    end
    for _, line in ipairs(lines) do
        known[identity(line)] = true
    end
    -- In the order in which they were said, also in the same second.
    local merged, index = {}, 1
    for _, line in ipairs(talk.lines) do
        if not known[identity(line)] then
            while lines[index] and lines[index].at <= line.at do
                merged[#merged + 1], index = lines[index], index + 1
            end
            merged[#merged + 1] = line
        end
    end
    for rest = index, #lines do
        merged[#merged + 1] = lines[rest]
    end
    while #merged > Wire.talkLines do
        table.remove(merged, 1)
    end
    contact.lines = merged
    -- The row shows the last thing they wrote.
    for _, line in ipairs(merged) do
        contact.text = not line.by and line.text or contact.text
    end
end

local function set(self, contact, state, by)
    contact.state, contact.by, contact.lapsed = state, by, nil
    contact.changed = math.max(self.core.platform:serverTime() or 0, contact.changed or 0)
    share(self, contact)
end

-- A word of either side with who was left: the conversation went out, the invitation had
-- no answer, or another recruiter keeps them for later. From now on they are of this
-- player. Returns whether it was so.
local function resume(self, contact, at)
    local me = self.core.character
    if self:silent(contact, at) then
        set(self, contact, "written", me)
    elseif self:groupOf(contact, at) == "again" and (contact.by ~= me or contact.state == "invited") then
        contact.toldg = true
        set(self, contact, contact.state == "otherGuild" and "otherGuild" or "thinking", me)
    else
        return false
    end
    return true
end

--- A recruiter who has just come hears of the open contacts, from one alone, then of who
--- was let go after `since`, or they would answer them again. Who came into the guild is
--- in the list of everybody.
function Service:briefRecruiter(guid, since)
    local me = self.joined and self:own()
    if not me or not me.recruiter then
        return
    end
    for _, entry in ipairs(self:people()) do
        if entry.person.recruiter and entry.guid ~= guid and entry.guid < self.core.character then
            return
        end
    end
    local refused = {}
    for _, contact in pairs(self:contacts()) do
        local rank = Wire.ranks[contact.state]
        if rank and rank < Wire.ranks.refused then
            tellPerson(self, contact, guid, contact.shared or rank >= Wire.ranks.written)
        elseif contact.state == "refused" and contact.changed >= since and not contact.untold then
            refused[#refused + 1] = contact
        end
    end
    table.sort(refused, function(left, right)
        return left.changed > right.changed
    end)
    for index = 1, math.min(#refused, REFUSED) do
        tellPerson(self, refused[index], guid)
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
        local silence = at - lastWord(contact)
        local late = silence > Service.window
        local left = self:silent(contact, at) or self:groupOf(contact, at) == "again"
        if left and not recruiter(self) then
            -- Who cannot invite gives them back to the recruiters.
            note(contact, nil, text, at)
            contact.text, contact.wrote = text or contact.text, at
            self:pass(contact)
            return true
        elseif left then
            resume(self, contact, at)
        end
        note(contact, nil, text, at)
        local own = contact.by == self.core.character and recruiter(self)
        local refused = contact.state == "refused"
        -- Who was let go by hand, here or by another, stays so: only who declined an
        -- invitation of this player may ask for it again.
        if contact.final or refused and not own then
            return false
        end
        if own and contact.state ~= "taken" then
            -- One more line of a conversation says nothing new. After a long silence, or
            -- when the invitation went wrong, they ask for something again.
            local failed = refused or contact.state == "otherGuild" and contact.toldg
            -- The goodbye of who thinks it over brings nobody back.
            local thought = contact.state == "thinking" and silence >= Service.quiet
            if late or (failed or thought) and not contact.talk then
                comesBack(contact, at)
            end
            if refused then
                set(self, contact, "written", self.core.character)
            end
        elseif late then
            contact.shut, contact.rung = nil, nil
        end
        -- The line of a contact that others have too stays here.
        if mine(self, contact) or contact.by == self.core.character then
            contact.text, contact.wrote = text or contact.text, at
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
    self:tally("replies", last.map, at, 1)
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
        lines = { { at = at, text = text } },
    }
    return true
end

--- A whisper of the player has left: only now somebody wrote to the contact.
function Service:wroteTo(name, text)
    local key, me = Model.nameKey(name), self.core.character
    local contact = key and self:contacts()[key]
    local at = self.core.platform:serverTime()
    if contact and at and recruiter(self) and resume(self, contact, at) then
        contact.talk, contact.shut = at, nil
    end
    if contact and contact.state ~= "entered" then
        note(contact, me, type(text) == "string" and Model.plainText(text) or nil, at)
    end
    if not contact or not recruiter(self) then
        return
    end
    local state = contact.state
    if state == "new" or state == "open" or state == "taken" and contact.by == me then
        contact.talk = contact.talk or at
        set(self, contact, "written", me)
    end
    contact.spoke, contact.again = at, nil
end

-- What the player does ------------------------------------------------------

--- Opens the whisper to a contact, for the player to write. Nothing has left yet:
--- the recruiter has the contact for a while, and `wroteTo` hears the message. Their
--- card becomes a line, to invite them while they talk; that of a helper stays.
function Service:write(contact)
    local platform, me = self.core.platform, self.core.character
    local chat = platform.api.ChatFrameUtil
    if chat and type(chat.SendTell) == "function" then
        addon.GameWindows.whisper(platform, contact.name, nil, { kind = "recruit" })
    end
    local held = contact.state == "taken" and contact.by == me
    if not recruiter(self) then
        -- Handed over and nobody came: there is nothing else to do with them.
        if contact.shared then
            self:hide(contact)
        end
        return
    elseif held or contact.state == "new" or contact.state == "open" then
        set(self, contact, "taken", me)
    end
    if contact.by == me then
        contact.shut, contact.spoke = nil, platform:serverTime()
        contact.talk = contact.talk or contact.spoke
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
    return "recruitTold"
end

--- Hands a contact over, with the line they wrote.
function Service:pass(contact)
    if #self:others() == 0 then
        return "recruitNobody"
    end
    contact.state, contact.by, contact.shared = "open", nil, true
    contact.talk, contact.again, contact.lapsed = nil, nil, nil
    asks(contact)
    contact.changed = math.max(self.core.platform:serverTime(), contact.changed)
    share(self, contact, true)
    tellTalk(self, contact)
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

--- They may come: they stay among who is to hear again, for every recruiter.
function Service:think(contact)
    contact.talk, contact.again = nil, nil
    set(self, contact, "thinking", self.core.character)
    tellTalk(self, contact)
end

function Service:refuse(contact)
    contact.talk, contact.again, contact.final = nil, nil, true
    set(self, contact, "refused", self.core.character)
    seal(self, contact)
end

--- It was not about the guild: as if they had never answered. The name stays, without
--- what they wrote, or their next message would be an answer again.
function Service:discard(contact)
    local me = self:own()
    contact.lines, contact.sealed = nil, true
    if contact.state == "new" then
        contact.state, contact.by, contact.final = "refused", self.core.character, true
        contact.untold = true
    else
        -- The others have it too.
        self:refuse(contact)
    end
    if me and mine(self, contact) and me.replies[contact.version] > 0 then
        me.replies[contact.version] = me.replies[contact.version] - 1
        self:announce(self.core.platform:time() + 5)
    end
    if mine(self, contact) and not contact.dropped then
        self:tally("replies", contact.map, contact.at, -1)
    end
    contact.dropped, contact.text = true, nil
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
    else
        resume(self, contact, self.core.platform:serverTime())
    end
    seal(self, contact)
    return "/ginvite " .. contact.name
end

--- Whether the player can welcome who came in with them: once, only if they want and
--- only while it is news.
function Service:greets(contact)
    local at = self.core.platform:serverTime()
    return contact.state == "entered"
        and at ~= nil
        and at - (contact.came or contact.changed) < Service.greeting
        and contact.by == self.core.character
        and contact.member ~= nil
        and self.core.roster.members[contact.member] ~= nil
        and not contact.unkept
        and not contact.welcomed
end

--- Welcomes a newcomer, from a click (owner, 2026-12-31): a line in the chat of the
--- guild and a whisper to them.
function Service:welcome(contact)
    local api = self.core.platform.api
    local chat = api.C_ChatInfo
    local send = chat and chat.SendChatMessage or api.SendChatMessage
    if not self:greets(contact) or type(send) ~= "function" then
        return "recruitNotSent"
    elseif not pcall(send, self:phrase("b", contact.name), "GUILD") then
        return "recruitNotSent"
    end
    contact.welcomed = true
    pcall(send, self:phrase("d", contact.name), "WHISPER", nil, contact.name)
    return "recruitWelcomed"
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
            asks(contact)
            contact.absent, contact.again = delays[global], nil
            contact.final, contact.dropped = nil, nil
            -- Who cannot be invited now is still talking; the others are answered.
            contact.talk = state == "written" and (contact.talk or self.core.platform:serverTime()) or nil
            set(self, contact, state, self.core.character)
            return
        end
    end
end

-- What the others say ------------------------------------------------------

-- The sender knows less than this client: it missed the rest in a fight, or the last
-- word left nobody's client before the game closed. It hears it now, and with it the
-- others when the word was of this player.
local function correct(self, contact, sender)
    if not told(self, contact) or contact.untold or contact.unkept or contact.state == "new" then
        return
    elseif contact.by == self.core.character then
        share(self, contact)
    else
        tellPerson(self, contact, sender)
    end
end

function Service:heardContact(packet, sender)
    local core = self.core
    local at, key = core.platform:serverTime(), Model.nameKey(packet.name)
    local contacts = self:contacts(true)
    local contact = contacts[key]
    local concerns = self:recruits() or packet.from == core.character and contact
    if not key or not concerns or packet.changed > at + 300 or at - packet.changed > Service.keep then
        return
    end
    if not contact then
        if addon.count(contacts) >= MAXIMUM then
            return
        end
        contact = { name = packet.name, changed = 0, state = "open" }
        contacts[key] = contact
    end
    -- What was heard last of them counts: that the time ran out is only a guess of here.
    local changed, state, by = contact.changed, contact.state, contact.by
    if contact.lapsed then
        changed, state, by = contact.lapsed, "taken", contact.taker
    end
    if
        state == "taken"
        and packet.state == "taken"
        and by ~= packet.by
        and math.abs(packet.changed - changed) <= TOGETHER
    then
        -- Two at once: the first keeps it, by name when the second is the same.
        if packet.changed > changed or packet.changed == changed and packet.by > by then
            return
        end
    elseif
        packet.changed < changed
        or packet.changed == changed and state ~= "new" and Wire.ranks[packet.state] <= Wire.ranks[state]
    then
        local behind = packet.changed < changed or Wire.ranks[packet.state] < Wire.ranks[state]
        if behind and sender and self:recruits() then
            correct(self, contact, sender)
        end
        return
    end
    for _, field in ipairs({ "state", "by", "from", "version", "map", "at", "changed" }) do
        contact[field] = packet[field]
    end
    contact.guid, contact.lapsed = packet.guid or contact.guid, nil
    contact.talk, contact.again, contact.heard = nil, nil, true
    asks(contact)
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

-- `first`: the first look at the guild since the player came into the game.
local function entered(self, contact, at, first)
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
    -- Who came in while the player was away did it nobody knows when, perhaps right
    -- after the last word.
    contact.came = first and math.min(at, lastWord(contact)) or at
    contact.state, contact.by, contact.changed = "entered", keeper or self.core.character, at
    contact.lapsed = nil
    -- One more card, to welcome them.
    contact.shut, contact.rung, contact.final = nil, nil, nil
    contact.unkept = not keeper or nil
    if keeper == self.core.character then
        seal(self, contact)
    end
    contact.sealed = true
    if keeper ~= self.core.character or before == "refused" then
        return
    end
    -- For the zone of who sent the message, whoever took care of them.
    local newcomer = self.core.roster.members[contact.member]
    self:tally("entered", contact.map, contact.at, 1, newcomer and newcomer.level)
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
    local changed, open, first = roster ~= self.rosterSeen, false, self.rosterSeen == nil
    self.rosterSeen = roster
    for key, contact in pairs(contacts) do
        if type(contact) ~= "table" or not contact.at or at - lastWord(contact) > Service.keep then
            self:keepOutcome(contact)
            contacts[key] = nil
        else
            if contact.state == "taken" and at - contact.changed >= Service.hold then
                -- Every client comes to the same without a word. It is only a guess of who
                -- was away: what really happened after the take still counts.
                contact.lapsed, contact.taker = contact.changed, contact.by
                contact.state, contact.by, contact.changed = "open", nil, contact.changed + Service.hold
                contact.talk, contact.again = nil, nil
                asks(contact)
            end
            local unsure = contact.by == self.core.character and (contact.sealed or contact.absent)
            if unsure and self:silent(contact, at) then
                -- The player wanted to invite them: that is no end. It counts from when the
                -- silence was enough, or it would cover what others did meanwhile.
                contact.state, contact.changed = "thinking", lastWord(contact) + Service.silence
                contact.talk, contact.absent = nil, nil
                share(self, contact)
            end
            tellPause(self, contact, at)
            if changed and contact.state ~= "entered" then
                entered(self, contact, at, first)
            end
            -- Who was let go may be invited by hand at any time of the campaign.
            local final = contact.final and self:active()
            local closed = contact.state == "refused" and not final and at - contact.changed > Service.window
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

--- Closes the card or the line of a contact, for the whole conversation.
function Service.hide(_, contact)
    if contact.state == "otherGuild" and not contact.toldg then
        contact.toldg = true
    else
        contact.shut, contact.again = true, nil
    end
end

-- Whether a contact is one line on the screen: the player talks with them, or they came
-- back and nobody answered yet.
local function talking(self, contact, at)
    return contact.talk ~= nil
        and contact.by == self.core.character
        and contact.state ~= "entered"
        and (contact.again ~= nil or at - lastWord(contact) < Service.quiet)
end

local priority =
    { helper = 1, own = 1, offer = 2, mine = 3, handed = 4, untaken = 1, otherGuild = 2, welcome = 2 }

-- The card of a contact for this player, nil when it asks nothing of them.
local function cardOf(self, contact, at, invites)
    local me = self.core.character
    if contact.final then
        return nil
    elseif contact.state == "entered" then
        return self:greets(contact) and "welcome" or nil
    elseif self:unwritten(contact) then
        return invites and "own" or "helper"
    elseif contact.state == "open" then
        if mine(self, contact) then
            -- Handed over: they hear when nobody takes it.
            return at - contact.changed >= Service.untaken and "untaken" or nil
        end
        return invites and "offer" or nil
    elseif contact.by == me then
        if contact.state == "taken" and not contact.talk then
            return "mine"
        end
        -- Who writes again, or is written to, is a line.
        local waits = contact.state == "otherGuild" and not contact.toldg and not contact.talk
        return waits and "otherGuild" or nil
    elseif mine(self, contact) and contact.shared and not contact.toldh and contact.state == "taken" then
        return "handed"
    end
end

--- The contacts that ask something of the player now, { kind, contact }, the most
--- pressing first. Without a campaign only recruiters have any.
function Service:cards()
    local at, own, invites = self.core.platform:serverTime(), self:own(), recruiter(self)
    local result = {}
    if not at or not own and not invites then
        return result
    end
    for _, contact in pairs(self:contacts()) do
        local kind = cardOf(self, contact, at, invites)
        local again = (contact.wrote or 0) > contact.changed
        -- Without a campaign: who writes again, was just handed over or came back.
        local recent = contact.state == "open" and at - contact.changed < Service.window
        local asked = own or again or recent or contact.by == self.core.character
        if kind and not contact.shut and asked then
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

--- Who the player is talking with, each one a line. The first stays first: a line never
--- moves because somebody else writes.
function Service:talks()
    local at, result = self.core.platform:serverTime(), {}
    if not at or not recruiter(self) then
        return result
    end
    for _, contact in pairs(self:contacts()) do
        if not contact.shut and talking(self, contact, at) then
            result[#result + 1] = contact
        end
    end
    table.sort(result, function(left, right)
        if left.talk ~= right.talk then
            return left.talk < right.talk
        end
        return left.name < right.name
    end)
    return result
end

--- Whether one of these contacts was not heard yet: a sound for each conversation.
function Service.news(_, cards, talks)
    local fresh = false
    local function hear(contact)
        fresh = fresh or not contact.rung
        contact.rung = true
    end
    for _, entry in ipairs(cards) do
        hear(entry.contact)
    end
    for _, contact in ipairs(talks) do
        hear(contact)
    end
    return fresh
end

--- The contacts of the page: { waiting, running, again, closed }, the newest first.
function Service:lists()
    local result = { waiting = {}, running = {}, again = {}, closed = {} }
    local at = self.core.platform:serverTime() or 0
    for _, contact in pairs(self:contacts()) do
        local list = result[self:groupOf(contact, at)]
        if list and not contact.dropped then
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
