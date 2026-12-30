local _, addon = ...
-- The game's group finder for a search of the player: asks who is looking for
-- the same dungeon and reads the listings that answer.
local Model, Signal = addon.OutsideModel, addon.SignalModel
local Search = addon.OutsideSearch

local category, maxResults = 2, 200
local searchPause, searchTimeout = 2, 15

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
