local _, addon = ...
local Model, Signal, Codec = addon.OutsideModel, addon.SignalModel, addon.SignalWire
local Search = {}
Search.__index = Search
addon.OutsideSearch = Search

-- The outside search of the player's own dungeon group: the party, the invites
-- and the listing of the group. The game's group finder is in OutsideFinder.lua
-- and the whispers in OutsideChats.lua. Everything that leaves the client starts
-- from a click of the player; outsiders are never stored and the guild is only
-- told how many places they hold.
local actionPause, publishTimeout = 2, 6
local inviteLife = 90
-- How long a search outlives its last place: who took it still reads the own role
-- there, and who leads waits for that (PartyRoles).
local settling = 12

function Search.new(core)
    local self = setmetatable({ core = core, platform = core.platform }, Search)
    self:forgetPartyRoles()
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
    self.members, self.membersAt, self.size, self.fullAt = nil, nil, nil, nil
    -- The roles already given stay known: this happens at a loading screen too, and
    -- a role changed by hand must outlive it. They end with the party.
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
    return self.platform:silenced()
end

--- Alone or leading a party: who may open the group to outsiders.
function Search:leads()
    local api, platform = self.platform.api, self.platform
    if platform:read(api.IsInRaid) == true then
        return false
    end
    return platform:read(api.IsInGroup) ~= true or platform:read(api.UnitIsGroupLeader, "player") == true
end

--- A dungeon search of the player, or of `owner`, already started: the only kind
--- outsiders can join.
function Search:own(key, at, owner)
    local row = key and self.core.groups:get(key)
    if row and row.owner == (owner or self.core.character) and row.kind == "dungeon" and row.start <= at then
        return row
    end
end

--- The search the player's party belongs to: the one opened to outsiders,
--- else the last one started. With `owner`, the same for a companion's party.
function Search:current(at, owner)
    at = at or self.platform:serverTime()
    if not at then
        return nil
    elseif not owner and self:own(self.key, at) then
        return self.key
    end
    local key, created
    for id, row in pairs(self.core.groups:data() or {}) do
        if self:own(id, at, owner) and (not created or row.created > created) then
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
                    name = member and member.target or key and name or addon.L.outsideMember,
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

--- The party as the client shows it, when it is the one of this search: the
--- player's own, or one with its author in it.
function Search:partyOf(key, row)
    local own = row.owner == self.core.character
    local party, with = self:party(), own
    for _, person in ipairs(party) do
        with = with or person.guid == row.owner
    end
    if with and #party > 0 and key == self:current(nil, not own and row.owner or nil) then
        return party
    end
end

--- Who holds a place beyond the members that answered the search: the rest of
--- the party when the player is in it, else who its author tells, outsiders as
--- numbers. Marks as `present` who of `listed`, by GUID, is in the party.
function Search:extras(key, row, listed)
    local people, groups, me = {}, self.core.groups, self.core.character
    local party = self:partyOf(key, row)
    if party then
        for _, person in ipairs(party) do
            person.present = true
            if listed[person.guid] then
                listed[person.guid].present = true
            else
                people[#people + 1] = person
            end
        end
        if listed[me] then
            listed[me].present = true
        else
            local member, roles = self.core.roster.members[me], groups:myRoles()
            people[#people + 1] = {
                guid = me,
                member = member,
                name = member and member.target or addon.L.none,
                roles = roles > 0 and roles or Model.anyRole,
                unit = "player",
                present = true,
                own = true,
                online = true,
            }
        end
        return people
    elseif row.owner == me then
        return people
    end
    local told, members = groups:parties()[key], self.core.roster.members
    for guid, roles in pairs(told and told.members or {}) do
        local member = members[guid]
        listed[row.owner].present = true
        if listed[guid] then
            listed[guid].present = true
        elseif member then
            people[#people + 1] = {
                guid = guid,
                member = member,
                name = member.target or addon.L.none,
                roles = roles,
                unit = "party",
                present = true,
                own = guid == me,
                online = guid == me or member.presence == "memberStatusOnline",
            }
        end
    end
    table.sort(people, function(a, b)
        return a.guid < b.guid
    end)
    local seats = groups:outsiders()[key]
    for _, role in ipairs(seats and Signal.roles or {}) do
        for index = 1, seats[role.name] do
            listed[row.owner].present = true
            people[#people + 1] = {
                guid = "outsider" .. role.name .. index,
                name = addon.L.outsideMember,
                roles = role.bit,
                outsider = true,
                unit = "outsider",
                present = true,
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
            rows[#rows + 1] = { guid = guid, member = member, name = member.target, online = true }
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
--- companions. When its listing could not be taken away, the second value is
--- the text that says it.
function Search:stop(key)
    local at = self.platform:serverTime()
    local own = at and self:own(key, at) ~= nil and key == self:current(at)
    local status = self.core.groups:withdraw(key)
    if status == "signalWithdrawn" and own and self:listed() then
        local removed = self:unlist()
        return status, removed ~= "outsideUnlisted" and removed or nil
    end
    return status
end

--- Opens the game's own window on its listing page, for a client that does
--- not take the listing from an addon.
function Search:openNative()
    local api = self.platform.api
    if self.platform:inCombat() then
        return "outsideCombat"
    elseif addon.GameWindows.gamepad(self.platform) then
        return "outsideOpenFinder"
    end
    addon.GameWindows.did(self.platform, "finder")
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

--- Tells the guild who holds a place of the search by being in the party, when
--- that changes: its members by GUID, the outsiders only as numbers.
function Search:announce(key, row)
    local groups = self.core.groups
    local people, members = groups:people(key), {}
    for _, person in ipairs(people) do
        if person.hidden then
            return
        end
        if person.present and person.member and not person.own then
            members[person.guid] = person.roles > 0 and person.roles or Model.anyRole
        end
    end
    self:announceMembers(key, row, members)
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

function Search:announceMembers(key, row, members)
    local groups = self.core.groups
    local list, known = Codec.partyList(members), groups:parties()[key]
    if list == (known and Codec.partyList(known.members) or "") then
        return
    end
    local revision = known and known.revision + 1 or 1
    if groups.transport:enqueue({ Codec.party(row.owner, row.id, revision, list) }, nil, "P/" .. key) then
        groups:acceptParty(key, revision, members, row.owner)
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
    self:alignRoles(at)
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
        -- The last place was taken: the guild stops being asked.
        if party == Model.partySize and self.size and self.size < party then
            self.fullAt = self.fullAt or now
            local people, name = self.core.groups:people(key), self.core.groups:label(row)
            if now >= self.fullAt + settling and self.core.groups:withdraw(key) == "signalWithdrawn" then
                self.finished = { key = key, row = row, name = name, people = people }
                self.key, self.watched, changed = nil, nil, true
            end
        else
            self.size, self.fullAt = party, nil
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
