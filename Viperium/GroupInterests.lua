local _, addon = ...
-- Who is in for a search: the answers "Mi interessa" with their roles, the
-- places that people outside the guild hold, and the roles the player offers.
local Model, Codec, Profile = addon.SignalModel, addon.SignalWire, addon.Profile
local Groups = addon.Groups

function Groups:interests()
    local guild = self.core.guild
    guild.dungeonInterest = guild.dungeonInterest or {}
    return guild.dungeonInterest
end

-- At login the answers of the interested members can arrive before the search
-- they are for, or when only its copy is known: the last ones wait for it.
local maxEarly = 64

function Groups:holdInterest(key, revision, active, sender)
    if not (self:data() or {})[key] and self.core.roster.members[sender] then
        self.early[#self.early + 1] = { key = key, revision = revision, active = active, sender = sender }
        if #self.early > maxEarly then
            table.remove(self.early, 1)
        end
    end
    return false
end

function Groups:releaseInterest(key)
    local early = self.early
    self.early = {}
    for _, entry in ipairs(early) do
        if entry.key ~= key then
            self.early[#self.early + 1] = entry
        elseif self:acceptInterest(key, entry.revision, entry.active, entry.sender) and entry.roles then
            self:acceptInterestRoles(key, entry.revision, entry.roles, entry.sender)
        end
    end
end

function Groups:acceptInterest(key, revision, active, sender)
    local row = self:get(key)
    if not row or row.copy then
        return self:holdInterest(key, revision, active, sender)
    end
    local member = self.core.roster.members[sender]
    if
        not Model.joinable(row)
        or row.owner == sender
        or not member
        or (active and not Model.fitsLevel(row, member.level))
    then
        return false
    end
    local data = self:interests()
    local entries = data[key]
    if not entries then
        entries = {}
        data[key] = entries
    end
    local previous = entries[sender]
    if previous and revision <= previous.revision then
        return false
    end
    if not previous then
        local count = 0
        for _ in pairs(entries) do
            count = count + 1
        end
        if count >= 64 then
            return false
        end
    end
    entries[sender] = {
        revision = revision,
        active = active,
        roles = active and previous and previous.roles or nil,
        told = previous and previous.told or nil,
    }
    local now = self.platform:time()
    if active and row.owner == self.core.character and now then
        -- The roles follow in their own packet: tell the author with them.
        self.nextScan = math.min(self.nextScan or now + 2, now + 2)
    end
    return true
end

function Groups:acceptInterestRoles(key, revision, roles, sender)
    for _, held in ipairs(self.early) do
        if held.key == key and held.sender == sender and held.revision == revision then
            held.roles = roles
        end
    end
    local entry = (self:interests()[key] or {})[sender]
    if not entry or not entry.active or entry.revision ~= revision then
        return false
    end
    entry.roles = roles
    return true
end

--- Places of each search held by people outside the guild, by role, as the
--- author tells them. No name or character ever travels.
function Groups:outsiders()
    local guild = self.core.guild
    if type(guild.signalOutsiders) ~= "table" then
        guild.signalOutsiders = {}
    end
    return guild.signalOutsiders
end

function Groups:acceptOutsiders(key, revision, seats, sender)
    local row = self:get(key)
    if not row or row.copy or row.kind ~= "dungeon" or row.owner ~= sender then
        return false
    end
    local data = self:outsiders()
    if data[key] and revision <= data[key].revision then
        return false
    end
    data[key] = { revision = revision, T = seats.T, H = seats.H, D = seats.D }
    return true
end

--- The guild members in the party of each search, as its author tells them:
--- they hold a place even when they never answered or have no addon.
function Groups:parties()
    local guild = self.core.guild
    if type(guild.signalParties) ~= "table" then
        guild.signalParties = {}
    end
    return guild.signalParties
end

function Groups:acceptParty(key, revision, members, sender)
    local row = self:get(key)
    if not row or row.copy or row.kind ~= "dungeon" or row.owner ~= sender then
        return false
    end
    local data = self:parties()
    if data[key] and revision <= data[key].revision then
        return false
    end
    data[key] = { revision = revision, members = members }
    return true
end

--- The roles the player said they play: the last ones chosen on this character,
--- else those declared in the profile; nil when they never said.
function Groups:chosenRoles()
    local me, settings = self.core.character, self.core.settings
    local saved = settings and type(settings.groupRoles) == "table" and settings.groupRoles[me]
    if addon.isInteger(saved, 1, 7) then
        return saved
    end
    local profile = self.core.profiles and self.core.profiles:localProfile(me)
    local declared = profile and type(profile.combat) == "table" and Profile.declaredRoles(profile.combat)
    return declared and declared > 0 and declared or nil
end

--- The roles the player offers: those they said, else the role of the active
--- build. Zero when none is known.
function Groups:myRoles()
    local chosen = self:chosenRoles()
    if chosen then
        return chosen
    end
    local now = self.platform:time() or 0
    if not self.guessedAt or now >= self.guessedAt then
        self.guessedAt = now + 10
        self.guessedRoles = addon.GroupNeeds.buildRoles(self.core)
    end
    return self.guessedRoles or 0
end

function Groups:chooseRoles(roles)
    local settings = self.core.settings
    if settings and self.core.character and addon.isInteger(roles, 0, 7) then
        if type(settings.groupRoles) ~= "table" then
            settings.groupRoles = {}
        end
        settings.groupRoles[self.core.character] = roles > 0 and roles or nil
        if self.core.outside then
            self.core.outside:roleChosen()
        end
    end
end

--- The roles declared in the profile replace the last ones offered.
function Groups:forgetRoles()
    self:chooseRoles(0)
    self.guessedAt = nil
end

function Groups:setInterest(key, active, roles)
    local row = self:get(key)
    local me = self.core.character
    if
        not self:ready()
        or not self.core:verified()
        or not row
        or row.copy
        or not Model.joinable(row)
        or row.owner == me
        or (active and not Model.fitsLevel(row, self:level()))
    then
        return "signalUnavailable"
    end
    local previous = (self:interests()[key] or {})[me]
    local revision = previous and previous.revision + 1 or 1
    local packets = { Codec.interest(row.owner, row.id, revision, active) }
    roles = row.kind == "dungeon" and active and (roles or self:myRoles()) or 0
    if roles > 0 then
        packets[2] = Codec.interestRoles(row.owner, row.id, revision, roles)
    end
    local outboundKey = "J/" .. key
    if
        self.transport.outbox:canEnqueue(#packets, outboundKey)
        and self:acceptInterest(key, revision, active, me)
    then
        self:interests()[key][me].roles = roles > 0 and roles or nil
        self.transport:enqueue(packets, nil, outboundKey)
        self:answerOffer(key, active and "joined" or "later")
        return active and "signalInterestAdded" or "signalInterestRemoved"
    end
    return "signalRetry"
end

--- Whether a member still wants to join a search.
function Groups:wants(key, guid)
    local interest = (self:interests()[key] or {})[guid]
    return interest ~= nil and interest.active
end

function Groups:interestRoster(key)
    local me, names, interested = self.core.character, {}, false
    for guid, row in pairs(self:interests()[key] or {}) do
        local member = self.core.roster.members[guid]
        if member and row.active then
            names[#names + 1] = member.target or addon.L.none
            interested = interested or guid == me
        end
    end
    table.sort(names)
    return names, interested
end

--- Who is in for a signal: the author first, then the interested members in
--- name order, as { guid, member, name, roles, author, own, online }.
function Groups:people(key)
    local row, me, members = self:get(key), self.core.character, self.core.roster.members
    if not row then
        return {}
    end
    local function person(guid, roles)
        local member = members[guid]
        return {
            guid = guid,
            member = member,
            name = member.target or addon.L.none,
            roles = roles or 0,
            author = guid == row.owner,
            own = guid == me,
            online = guid == me or member.presence == "memberStatusOnline",
        }
    end
    local people = {}
    for guid, interest in pairs(self:interests()[key] or {}) do
        if interest.active and members[guid] then
            people[#people + 1] = person(guid, interest.roles)
        end
    end
    table.sort(people, function(a, b)
        return a.name < b.name or (a.name == b.name and a.guid < b.guid)
    end)
    table.insert(people, 1, person(row.owner, row.roles))
    -- Then who holds a place without having answered: the party and outsiders.
    if row.kind == "dungeon" and not row.copy and self.core.outside then
        local listed = {}
        for _, entry in ipairs(people) do
            listed[entry.guid] = entry
        end
        for _, extra in ipairs(self.core.outside:extras(key, row, listed)) do
            people[#people + 1] = extra
        end
    end
    return people
end

-- Tells the author, once per member, who wants to join.
function Groups:announceInterest(key, row, entries, at)
    for guid, interest in pairs(entries) do
        local member = self.core.roster.members[guid]
        if interest.active and not interest.told and member then
            interest.told = true
            local subject = member.target or addon.L.none
            local roles = addon.GroupNeeds.roleNames(interest.roles or 0)
            if roles ~= "" then
                subject = subject .. " (" .. roles .. ")"
            end
            subject = subject .. " · " .. self:label(row)
            self.core:notify("noticeGroupInterest", false, subject, key .. "/" .. guid, "groups", key, at)
        end
    end
end
