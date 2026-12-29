local _, addon = ...
local Model, Signal, Codec = addon.OutsideModel, addon.SignalModel, addon.SignalWire
local Search = {}
Search.__index = Search
addon.OutsideSearch = Search

-- The outside search of the player's own dungeon group: it reads the game's
-- group finder, invites, whispers and lists the group. Everything that leaves
-- the client starts from a click of the player; outsiders are never stored
-- and the guild is only told how many places they hold.
local category = 2
local searchPause, searchTimeout, actionPause, publishTimeout = 2, 15, 2, 6
local maxResults, maxChats, maxLines = 200, 20, 40
local inviteLife = 90

function Search.new(core)
    local self = setmetatable({ core = core, platform = core.platform }, Search)
    self:reset()
    return self
end

function Search:reset()
    self.key, self.filter, self.offer = nil, nil, nil
    self.listings, self.searched, self.failed = {}, nil, nil
    self.pending, self.nextSearch, self.nextAction = nil, nil, nil
    self.asked, self.heldRoles = {}, {}
    self.chats = {}
    self.publishing, self.refused, self.finished = nil, nil, nil
    self.members, self.membersAt, self.size = nil, nil, nil
end

--- The game's group finder, when this client has it.
function Search:native()
    local api = self.platform.api.C_LFGList
    return type(api) == "table" and api or nil
end

function Search:now()
    return self.platform:time() or 0
end

--- Whether the client keeps chat and listings hidden from addons, as in some
--- fights: names could not be read, so nothing is searched or sent.
function Search:locked()
    local chat = self.platform.api.C_ChatInfo
    return chat ~= nil and self.platform:read(chat.InChatMessagingLockdown) == true
end

--- Alone or leading a party: who may open the group to outsiders.
function Search:leads()
    local api, platform = self.platform.api, self.platform
    if platform:read(api.IsInRaid) == true then
        return false
    end
    return platform:read(api.IsInGroup) ~= true or platform:read(api.UnitIsGroupLeader, "player") == true
end

--- An own dungeon search already started, the only kind outsiders can join.
function Search:own(key, at)
    local row = key and self.core.groups:get(key)
    if row and row.owner == self.core.character and row.kind == "dungeon" and row.start <= at then
        return row
    end
end

--- The search the player's party belongs to: the one opened to outsiders,
--- else the last one started.
function Search:current(at)
    at = at or self.platform:serverTime()
    if not at then
        return nil
    elseif self:own(self.key, at) then
        return self.key
    end
    local key, created
    for id, row in pairs(self.core.groups:data() or {}) do
        if self:own(id, at) and (not created or row.created > created) then
            key, created = id, row.created
        end
    end
    return key
end

-- The party ------------------------------------------------------------------

--- The other members of the player's party, as people of a group: guild
--- members with their roster entry, outsiders with what the party shows.
function Search:party()
    local now = self:now()
    if self.members and now < (self.membersAt or 0) + 1 then
        return self.members
    end
    local platform, api, roster = self.platform, self.platform.api, self.core.roster
    local people = {}
    if platform:read(api.IsInGroup) == true and platform:read(api.IsInRaid) ~= true then
        for index = 1, Model.partySize - 1 do
            local unit = "party" .. index
            if platform:read(api.UnitExists, unit) == true then
                local guid = platform:read(api.UnitGUID, unit)
                local member = guid and roster and roster.members[guid]
                local name = platform:read(api.GetUnitName, unit, true)
                local key = Model.nameKey(name)
                local _, _, classID = self:unitClass(unit)
                people[#people + 1] = {
                    guid = type(guid) == "string" and guid or unit,
                    member = member,
                    name = member and (member.target or member.name) or key and name or addon.L.outsideMember,
                    roles = Model.unitRoles(
                        platform:read(api.UnitGroupRolesAssigned, unit),
                        key and self.heldRoles[key]
                    ),
                    classID = member and member.classID or classID,
                    level = member and member.level or platform:read(api.UnitLevel, unit),
                    outsider = member == nil,
                    unit = unit,
                    -- Without an identity it is neither guild nor outsider yet.
                    hidden = guid == nil,
                    online = true,
                    key = key,
                }
            end
        end
    end
    self.members, self.membersAt = people, now
    return people
end

function Search:unitClass(unit)
    local ok, name, file, id = pcall(self.platform.api.UnitClass, unit)
    if not ok then
        return
    end
    return self.platform:plain(name), self.platform:plain(file), self.platform:plain(id)
end

--- Who holds a place beyond the members that answered the search: the rest of
--- the party, or for another member's search the outsiders its author counts.
function Search:extras(key, row, listed)
    local people = {}
    if row.owner == self.core.character then
        if key ~= self:current() then
            return people
        end
        for _, person in ipairs(self:party()) do
            if not listed[person.guid] then
                people[#people + 1] = person
            end
        end
        return people
    end
    local seats = self.core.groups:outsiders()[key]
    for _, role in ipairs(seats and Signal.roles or {}) do
        for index = 1, seats[role.name] do
            people[#people + 1] = {
                guid = "outsider" .. role.name .. index,
                name = addon.L.outsideMember,
                roles = role.bit,
                outsider = true,
                unit = "outsider",
                online = true,
            }
        end
    end
    return people
end

--- Guild members online with a level of the dungeon who did not answer yet.
function Search:candidates(key, row)
    local taken, rows = {}, {}
    for _, person in ipairs(self.core.groups:people(key)) do
        taken[person.guid] = true
    end
    for guid, member in pairs(self.core.roster and self.core.roster.members or {}) do
        if
            not taken[guid]
            and member.presence == "memberStatusOnline"
            and Signal.fitsLevel(row, member.level)
            and member.level >= row.low
            and member.level <= row.high
        then
            rows[#rows + 1] =
                { guid = guid, member = member, name = member.target or member.name, online = true }
        end
    end
    table.sort(rows, function(a, b)
        if a.member.level ~= b.member.level then
            return a.member.level > b.member.level
        end
        return a.guid < b.guid
    end)
    return rows
end

--- The free places of a search, by role, and how many they are.
function Search:free(key)
    local _, _, free = Signal.seat(self.core.groups:people(key))
    return free, Model.count(free)
end

--- Whether the window puts the outside search forward for an own search.
function Search:due(key, row, at)
    if row.kind ~= "dungeon" or row.owner ~= self.core.character then
        return false
    end
    local _, count = self:free(key)
    return Model.due(row, at, count, #self:candidates(key, row))
end

-- The game's group finder ----------------------------------------------------

function Search:select(key)
    if self.key == key then
        return
    end
    local row = self.core.groups:get(key)
    self.key, self.offer, self.wanted = key, nil, nil
    self.filter = row and Model.filter(row) or nil
    self.listings, self.searched, self.failed, self.pending = {}, nil, nil, nil
    self.refused = nil
end

local languages = { "itIT", "enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }

--- The languages the realm offers: { key, locked, chosen }. The game always
--- searches the locked ones.
function Search:languages()
    local api = self:native()
    local offered = api and self.platform:read(api.GetAvailableLanguageSearchFilter)
    local default = api and self.platform:read(api.GetDefaultLanguageSearchFilter)
    local settings, rows = self.core.settings, {}
    local chosen = settings and type(settings.outsideLanguages) == "table" and settings.outsideLanguages or {}
    for _, key in ipairs(languages) do
        if type(offered) == "table" and self.platform:plain(offered[key]) == true then
            local locked = type(default) == "table" and self.platform:plain(default[key]) == true
            rows[#rows + 1] = { key = key, locked = locked, chosen = locked or chosen[key] == true }
        end
    end
    return rows
end

function Search:toggleLanguage(key)
    local settings = self.core.settings
    if settings then
        if type(settings.outsideLanguages) ~= "table" then
            settings.outsideLanguages = {}
        end
        settings.outsideLanguages[key] = not settings.outsideLanguages[key] or nil
    end
end

local function languageFilter(self)
    local filter, beyond = {}, false
    for _, language in ipairs(self:languages()) do
        if language.chosen then
            filter[language.key] = true
            beyond = beyond or not language.locked
        end
    end
    return beyond and filter or nil
end

--- Asks the game who is looking for the same dungeon. Only from a click: the
--- client refuses the call from an event or a timer.
function Search:search(key)
    local at, now, api = self.platform:serverTime(), self:now(), self:native()
    local row = at and self:own(key, at)
    if not row or not self.core:verified() then
        return "signalUnavailable"
    elseif not self:leads() then
        return "outsideLeader"
    elseif not api or type(api.Search) ~= "function" then
        return "outsideNoFinder"
    elseif self:locked() then
        return "outsideLocked"
    elseif self.pending or now < (self.nextSearch or 0) then
        return "outsideWait"
    end
    self:select(key)
    self.filter = self.filter or Model.filter(row)
    self.nextSearch, self.failed, self.pending = now + searchPause, nil, now + searchTimeout
    if not pcall(api.Search, category, 0, 0, languageFilter(self), false, nil, { row.activity }) then
        self.failed, self.pending = true, nil
        return "outsideFailed"
    end
    return nil
end

-- "Near the dungeon": the zone of its entrance, or the dungeon itself, by
-- their lower case names.
function Search:nearNames(row)
    if self.near and self.near.activity == row.activity then
        return self.near.names
    end
    local names = {}
    local activity = addon.SignalReader.activity(self.platform, row.activity)
        or { id = row.activity, name = row.activityName }
    local key = addon.GroupNeeds.dungeonKey(self.core, activity)
    local instance = key and addon.DungeonData.instances[key]
    local zone = instance and instance.zone and addon.NameCatalog.zoneName(self.platform, instance.zone)
    for _, name in ipairs({ zone or false, activity.name or false }) do
        if name then
            names[addon.asciiLower(name)] = name
        end
    end
    self.near = { activity = row.activity, names = names }
    return names
end

local function member(self, info)
    local platform = self.platform
    info = platform:plain(info)
    if type(info) ~= "table" then
        return nil
    end
    local roles, listed = 0, platform:plain(info.lfgRoles)
    if type(listed) == "table" then
        for field, bit in pairs({ tank = 1, healer = 2, dps = 4 }) do
            roles = roles + (platform:plain(listed[field]) == true and bit or 0)
        end
    end
    local level, area = platform:plain(info.level), platform:plain(info.areaName)
    return {
        name = platform:plain(info.name),
        classID = Model.classes[platform:plain(info.classFilename) or ""],
        level = Signal.level(level) and level or nil,
        area = addon.Profile.validText(area, 110) and area or nil,
        assigned = Model.roleBits[platform:plain(info.assignedRole) or ""],
        roles = roles,
    }
end

--- One listing of the game as plain facts, or nil when it cannot be read or
--- is the player's own.
function Search:read(id, near)
    local platform, api = self.platform, self:native()
    local info = api and platform:read(api.GetSearchResultInfo, id)
    if type(info) ~= "table" or platform:plain(info.hasSelf) == true then
        return nil
    end
    local size, name = platform:plain(info.numMembers), platform:plain(info.leaderName)
    if not addon.isInteger(size, 1, 40) then
        return nil
    end
    local listing = {
        id = id,
        size = size,
        group = size > 1,
        gone = platform:plain(info.isDelisted) == true,
        style = addon.isInteger(platform:plain(info.generalPlaystyle), 1, 4) and platform:plain(
            info.generalPlaystyle
        ) or nil,
        comment = Model.plainText(platform:plain(info.comment), 160),
        members = {},
    }
    local leader
    for index = 1, math.min(size, Model.partySize) do
        local person = member(self, platform:read(api.GetSearchResultPlayerInfo, id, index))
        if person then
            listing.members[#listing.members + 1] = person
            if person.name and person.name == name then
                leader = person
            end
        end
    end
    leader = leader or size == 1 and listing.members[1]
    if not leader then
        leader = member(self, platform:read(api.GetSearchResultLeaderInfo, id)) or {}
    end
    listing.name = name or leader.name
    listing.key = Model.nameKey(listing.name)
    if not listing.key then
        return nil
    end
    listing.classID, listing.level, listing.area = leader.classID, leader.level, leader.area
    listing.roles = leader.roles or 0
    listing.near = listing.area ~= nil and near[addon.asciiLower(listing.area)] ~= nil
    if listing.group then
        local counts = platform:read(api.GetSearchResultMemberCounts, id)
        if type(counts) == "table" then
            listing.counts = {
                T = platform:plain(counts.TANK),
                H = platform:plain(counts.HEALER),
                D = platform:plain(counts.DAMAGER),
            }
            for role, count in pairs(listing.counts) do
                listing.counts[role] = addon.isInteger(count, 0, 40) and count or nil
            end
        end
    end
    return listing
end

--- Reads the listings that the game has found.
function Search:collect()
    local api, row = self:native(), self.core.groups:get(self.key)
    self.pending, self.listings = nil, {}
    if not row then
        return
    end
    local near = self:nearNames(row)
    -- The filtered list leaves out who the player ignores.
    local reader = type(api.GetFilteredSearchResults) == "function" and api.GetFilteredSearchResults
        or api.GetSearchResults
    local ok, _, results = pcall(reader)
    results = ok and self.platform:plain(results)
    for index = 1, type(results) == "table" and math.min(#results, maxResults) or 0 do
        local id = self.platform:plain(results[index])
        local listing = type(id) == "number" and self:read(id, near)
        if listing then
            self.listings[id] = listing
        end
    end
    self.searched, self.failed = self.platform:serverTime(), type(results) ~= "table" or nil
end

function Search:known()
    local own, roster = {}, self.core.roster
    for _, person in ipairs(self:party()) do
        if person.key then
            own[person.key] = true
        end
    end
    return function(key)
        return own[key] == true or roster ~= nil and roster.byName[key] ~= nil
    end
end

--- The roles looked for outside: the free places, or the player's own pick
--- among them.
function Search:roles()
    if self.wanted then
        return self.wanted
    end
    return Model.mask((self:free(self.key)))
end

--- The role the player offers to other groups.
function Search:offered()
    local row = self.core.groups:get(self.key)
    return self.offer or row and row.roles > 0 and row.roles or self.core.groups:myRoles()
end

function Search:players()
    return Model.players(self.listings, self.filter, self:roles(), self:known())
end

function Search:groupsOpen()
    return Model.groups(self.listings, self.filter, self:offered(), #self:party() + 1, self:known())
end

-- What the player does --------------------------------------------------------

--- Whether it is too soon for another contact; when it is not, the pause before
--- the next one starts.
function Search:paused()
    local now = self:now()
    if now < (self.nextAction or 0) then
        return true
    end
    self.nextAction = now + actionPause
    return false
end

--- "invited", "asked" or nil: what was already done with a character.
function Search:state(key)
    local entry = self.asked[key]
    if entry and entry.kind == "invited" and self:now() >= entry.at + inviteLife then
        self.asked[key], entry = nil, nil
    end
    -- A request is for one dungeon: it does not stop one for another.
    if entry and entry.kind == "asked" and entry.search ~= self.key then
        return nil
    end
    return entry and entry.kind
end

--- Invites an outsider, from a click. A member of the guild who wants to join
--- keeps the place even before entering the party.
function Search:invite(target)
    local key = target and target.key
    if not key or not target.name then
        return "groupsInviteUnavailable"
    elseif not self.core:verified() then
        return "signalUnavailable"
    elseif self.platform:inCombat() then
        return "groupsInviteCombat"
    elseif self:known()(key) then
        return "groupsAlreadyInGroup"
    end
    local current = self:current()
    if current then
        local _, count = self:free(current)
        if count == 0 then
            return "outsideNoPlace"
        end
    end
    if self:paused() then
        return "outsidePause"
    end
    local requested, failure = self.platform:inviteToParty(target.name)
    if not requested then
        return failure or "groupsInviteUnavailable"
    end
    self.asked[key] = { kind = "invited", at = self:now() }
    self.heldRoles[key] = target.roles
    return "groupsInvited"
end

--- The language of what outsiders read: Italian on an Italian client, else
--- English.
function Search:words()
    local locale = self.platform:read(self.platform.api.GetLocale)
    return addon.L.outsideWhispers[locale == "itIT" and "itIT" or "enUS"]
end

local function whisper(self, name, text)
    local chat, key = self.platform.api.C_ChatInfo, Model.nameKey(name)
    text = Model.plainText(text)
    if not key or not text then
        return "outsideNoText"
    elseif self:locked() then
        return "outsideLocked"
    end
    local send = chat and chat.SendChatMessage or self.platform.api.SendChatMessage
    if type(send) ~= "function" or not pcall(send, text, "WHISPER", nil, name) then
        return "outsideNotSent"
    end
    return nil, text
end

-- Conversations ----------------------------------------------------------------

function Search:chat(target)
    for index, chat in ipairs(self.chats) do
        if chat.key == target.key then
            return chat, index
        end
    end
    local chat = { key = target.key, name = target.name, lines = {}, unread = 0 }
    table.insert(self.chats, 1, chat)
    self.chats[maxChats + 1] = nil
    return self:describe(chat, target)
end

function Search.describe(_, chat, target)
    for _, field in ipairs({ "classID", "level", "area", "near", "roles" }) do
        if target[field] ~= nil then
            chat[field] = target[field]
        end
    end
    return chat
end

local function addLine(self, chat, own, text)
    chat.lines[#chat.lines + 1] = { own = own, text = text }
    if #chat.lines > maxLines then
        table.remove(chat.lines, 1)
    end
    for index, other in ipairs(self.chats) do
        if other == chat then
            table.insert(self.chats, 1, table.remove(self.chats, index))
            break
        end
    end
end

local function send(self, chat, text)
    local failure, sent = whisper(self, chat.name, text)
    if failure then
        return failure
    end
    addLine(self, chat, true, sent)
    -- The client repeats what it sent, in order: those copies are not new lines.
    chat.echo = chat.echo or {}
    chat.echo[#chat.echo + 1] = sent
    return nil
end

--- Sends one line of a conversation, from a click or the return key. The first
--- to somebody new is a contact, with the pause of the others.
function Search:say(chat, text)
    local contact = #chat.lines == 0 and not self:state(chat.key) and Model.plainText(text)
    if contact and self:paused() then
        return "outsidePause"
    end
    return send(self, chat, text)
end

function Search.seen(_, chat)
    chat.unread = 0
end

function Search:unreadCount()
    local count = 0
    for _, chat in ipairs(self.chats) do
        count = count + chat.unread
    end
    return count
end

--- The first words of a conversation with a listed player, for the player to
--- read and send.
function Search:greeting()
    local row = self.core.groups:get(self.key)
    return row and self:words().hello:format(self.core.groups:label(row)) or ""
end

--- Asks the leader of a listed group for a place, from a click.
function Search:ask(listing)
    local row, words = self.core.groups:get(self.key), self:words()
    if not row or not self.core:verified() then
        return "signalUnavailable"
    elseif self:state(listing.key) then
        return "outsideAsked"
    elseif not self:leads() then
        return "outsideLeader"
    elseif self:paused() then
        return "outsidePause"
    end
    local role
    local open = Model.open(listing)
    for _, entry in ipairs(Signal.roles) do
        if not role and Signal.hasRole(self:offered(), entry.bit) and open[entry.name] > 0 then
            role = words.roles[entry.name]
        end
    end
    local seats, dungeon = #self:party() + 1, self.core.groups:label(row)
    local text = seats > 1 and words.askMany:format(seats, dungeon)
        or role and words.ask:format(role, self.core.groups:level() or 0, dungeon)
        or words.askAny:format(self.core.groups:level() or 0, dungeon)
    local chat = self:chat(listing)
    local failure = send(self, chat, text)
    if failure then
        return failure
    end
    self.asked[listing.key] = { kind = "asked", at = self:now(), search = self.key }
    return "outsideAsked"
end

--- A whisper the client reports. Only who was found, asked or invited here
--- opens a conversation, or anyone outside the guild while the group is
--- listed, and only while the player searches. Returns true when something new
--- is to be shown.
function Search:heard(text, name, own)
    local key = Model.nameKey(name)
    text = Model.plainText(text)
    if not key or not text then
        return false
    end
    local chat, listing
    for _, entry in ipairs(self.chats) do
        chat = entry.key == key and entry or chat
    end
    if own then
        if not chat then
            return false
        end
        for index, sent in ipairs(chat.echo or {}) do
            if sent == text then
                table.remove(chat.echo, index)
                return false
            end
        end
        addLine(self, chat, true, text)
        return true
    end
    -- Once the search is over, a whisper is only one of the chat.
    if not self:current() then
        return false
    end
    for _, entry in pairs(self.listings) do
        listing = entry.key == key and entry or listing
    end
    local roster = self.core.roster
    local guild = roster ~= nil and roster.byName[key] ~= nil
    if not chat and (guild or not (listing or self.asked[key] or self:listed())) then
        return false
    end
    chat = chat or self:chat({ key = key, name = name })
    if listing then
        self:describe(chat, listing)
    end
    addLine(self, chat, false, text)
    chat.unread = chat.unread + 1
    return true, true
end

-- The listing of the group ------------------------------------------------------

function Search:listed()
    local api = self:native()
    return api ~= nil and self.platform:read(api.HasActiveEntryInfo) == true
end

--- Lists the group in the game's finder, from a click. The client answers with
--- an event; a refusal leaves the game's own window as the way.
function Search:publish(style)
    local at, api = self.platform:serverTime(), self:native()
    local key = at and self:current(at)
    local row = key and self:own(key, at)
    if not row or not self.core:verified() then
        return "signalUnavailable"
    elseif not self:leads() then
        return "outsideLeader"
    elseif self:listed() then
        return "outsideListedAlready"
    elseif self.platform:inCombat() then
        return "outsideCombat"
    elseif self.publishing then
        return "outsideWait"
    elseif not api or type(api.CreateListing) ~= "function" then
        self.refused = true
        return "outsidePublishFailed"
    end
    self.refused, self.publishing = nil, self:now() + publishTimeout
    local ok, accepted = pcall(api.CreateListing, {
        activityIDs = { row.activity },
        generalPlaystyle = style,
        newPlayerFriendly = style == 1,
        isAutoAccept = false,
        isPrivateGroup = false,
        isCrossFactionListing = false,
    })
    if not ok or self.platform:plain(accepted) == false then
        self.publishing, self.refused = nil, true
        return "outsidePublishFailed"
    end
    return "outsidePublishing"
end

function Search:unlist()
    local api = self:native()
    if not api or type(api.RemoveListing) ~= "function" or not pcall(api.RemoveListing) then
        return "outsideUnlistFailed"
    end
    return "outsideUnlisted"
end

--- Stops an own search, from a click: the game does not keep looking for its
--- companions.
function Search:stop(key)
    local at = self.platform:serverTime()
    local own = at and self:own(key, at) ~= nil and key == self:current(at)
    local status = self.core.groups:withdraw(key)
    if status == "signalWithdrawn" and own and self:listed() then
        self:unlist()
    end
    return status
end

--- Opens the game's own window on its listing page, for a client that does
--- not take the listing from an addon.
function Search:openNative()
    local api = self.platform.api
    if self.platform:inCombat() then
        return "outsideCombat"
    end
    if
        type(api.LFGVanilla_ToggleFrame) ~= "function"
        and type(api.GroupFinderVanillaStyle_LoadUI) == "function"
    then
        pcall(api.GroupFinderVanillaStyle_LoadUI)
    end
    if type(api.LFGVanilla_ToggleFrame) ~= "function" or not pcall(api.LFGVanilla_ToggleFrame, 1) then
        return "outsideNoFinder"
    end
    return nil
end

-- Events and time ---------------------------------------------------------------

--- Takes a client event; true when the page and the window must be redrawn,
--- and true again when an outsider wrote.
function Search:observe(event, ...)
    if not self.core:ready() then
        return false
    end
    local platform = self.platform
    if event == "LFG_LIST_SEARCH_RESULTS_RECEIVED" then
        if not self.pending then
            return false
        end
        self:collect()
        return true
    elseif event == "LFG_LIST_SEARCH_FAILED" then
        if not self.pending then
            return false
        end
        self.pending, self.failed = nil, true
        return true
    elseif event == "LFG_LIST_SEARCH_RESULT_UPDATED" then
        local id = platform:plain((...))
        local row = id and self.listings[id] and self.core.groups:get(self.key)
        if not row then
            return false
        end
        self.listings[id] = self:read(id, self:nearNames(row))
        -- They come in bursts: the page follows at the next half second.
        self.version = (self.version or 0) + 1
        return false
    elseif event == "LFG_LIST_ACTIVE_ENTRY_UPDATE" then
        if self:listed() then
            self.publishing, self.refused = nil, nil
        end
        return true
    elseif event == "LFG_LIST_ENTRY_CREATION_FAILED" then
        if not self.publishing then
            return false
        end
        self.publishing, self.refused = nil, true
        return true
    elseif event == "CHAT_MSG_WHISPER" or event == "CHAT_MSG_WHISPER_INFORM" then
        local text, name = ...
        return self:heard(platform:plain(text), platform:plain(name), event == "CHAT_MSG_WHISPER_INFORM")
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ROLES_ASSIGNED" then
        self.members = nil
        return self:current() ~= nil or self.finished ~= nil
    end
    return false
end

--- Tells the guild how many places outsiders hold, when that changes.
function Search:announce(key, row)
    local groups = self.core.groups
    local people = groups:people(key)
    for _, person in ipairs(people) do
        if person.hidden then
            return
        end
    end
    local counts, known = Model.outsiders(people), groups:outsiders()[key]
    local same = known and known.T == counts.T and known.H == counts.H and known.D == counts.D
    if same or not known and Model.count(counts) == 0 then
        return
    end
    local revision = known and known.revision + 1 or 1
    local packet = Codec.outsiders(row.owner, row.id, revision, counts)
    if groups.transport:enqueue({ packet }, nil, "X/" .. key) then
        groups:acceptOutsiders(key, revision, counts, row.owner)
    end
end

--- Every half second with the search window.
function Search:tick(at)
    local now, changed = self:now(), false
    if self.pending and now >= self.pending then
        self.pending, self.failed, changed = nil, true, true
    end
    if self.publishing and now >= self.publishing then
        self.publishing, self.refused, changed = nil, not self:listed() or nil, true
    end
    local party = #self:party() + 1
    local key = self:current(at)
    if key ~= self.watched then
        local before = self.watched and self:own(self.watched, at)
        if before then
            self:announce(self.watched, before)
        end
        self.watched, self.size = key, nil
    end
    if key then
        local row = self.core.groups:get(key)
        self:announce(key, row)
        -- The last place was taken now: the guild stops being asked.
        if party == Model.partySize and self.size and self.size < party then
            local people, name = self.core.groups:people(key), self.core.groups:label(row)
            if self.core.groups:withdraw(key) == "signalWithdrawn" then
                self.finished = { key = key, row = row, name = name, people = people }
                self.key, self.watched, changed = nil, nil, true
            end
        else
            self.size = party
        end
    end
    if self.finished and party < Model.partySize then
        self.finished, changed = nil, true
    end
    return changed
end

function Search:dismiss()
    self.finished = nil
end
