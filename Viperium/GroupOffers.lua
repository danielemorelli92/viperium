local _, addon = ...
-- The searches of the guild that wait for an answer of the player: which suit
-- them, what was answered, when nothing may appear, and what the quick panel
-- offers to look for. Everything stays on this client, for each character, so
-- that what waits is still there after a /reload.
local Model, Groups, Date, Notice = addon.SignalModel, addon.Groups, addon.CalendarDate, addon.Notifications
local Reader = addon.SignalReader

-- The same person who starts the same search again within this time is no news.
local AGAIN = 30 * 60
-- After a fight, a dungeon or a group the player gets a moment before a card.
local CALM = 4
-- "For today" ends at this hour of the next morning.
local MORNING = 6 * 3600
-- How many searches of others the quick panel shows apart from the dungeons.
local OFFERED = 2

-- The roles that each class can play, with the bits of Model.roles.
local classRoles = { [1] = 5, [2] = 7, [3] = 4, [4] = 4, [5] = 6, [7] = 6, [8] = 4, [9] = 4, [11] = 7 }

-- What this character keeps under a name of the settings.
local function mine(self, name)
    local settings, me = self.core.settings, self.core.character
    if not settings or not me then
        return {}
    end
    if type(settings[name]) ~= "table" then
        settings[name] = {}
    end
    if type(settings[name][me]) ~= "table" then
        settings[name][me] = {}
    end
    return settings[name][me]
end

-- One value of this character under a name of the settings.
local function value(self, name)
    local stored = self.core.settings and self.core.settings[name]
    return type(stored) == "table" and stored[self.core.character] or nil
end

local function keep(self, name, kept)
    local settings = self.core.settings
    if settings and self.core.character then
        if type(settings[name]) ~= "table" then
            settings[name] = {}
        end
        settings[name][self.core.character] = kept
    end
end

-- The searches this character was told about, by key, as { notice, who, at,
-- ends, state, heard, seen, busy }. `state` is "open" until the player answers,
-- then "joined" or "later"; `heard` after its sound, `seen` once the player
-- looked at it, `busy` when it came during something else.
local function records(self, at)
    local kept = mine(self, "groupOffers")
    for key, record in pairs(kept) do
        if type(record) ~= "table" or type(record.ends) ~= "number" or record.ends <= at then
            kept[key] = nil
        end
    end
    return kept
end

-- What makes two searches the same one started again.
local function identity(row)
    return ("%s/%s/%d"):format(row.owner, row.kind, row.kind == "help" and row.quests[1] or row.activity)
end

--- The roles with which the player finds a place in a dungeon search, as a mask:
--- among those they chose, or among all those of the class when they never did.
function Groups:fittingRoles(key)
    local people = self:people(key)
    local member = self.core.roster.members[self.core.character]
    local offered = self:chosenRoles() or classRoles[member and member.classID] or 7
    local _, without = Model.seat(people)
    local mask, place = 0, #people + 1
    for _, role in ipairs(Model.roles) do
        if Model.hasRole(offered, role.bit) then
            people[place] = { roles = role.bit }
            local _, left = Model.seat(people)
            mask = mask + (#left == #without and role.bit or 0)
        end
    end
    return mask
end

--- Says that the player wants to join a search: with the roles they offer, or
--- with the one that is missing when that is another of their class.
function Groups:join(key)
    local row = self:get(key)
    if not row or row.kind ~= "dungeon" then
        return self:setInterest(key, true)
    end
    local offered, fitting, single = self:myRoles(), self:fittingRoles(key), false
    for _, role in ipairs(Model.roles) do
        if Model.hasRole(offered, role.bit) and Model.hasRole(fitting, role.bit) then
            return self:setInterest(key, true, offered)
        end
        single = single or fitting == role.bit
    end
    -- Of several roles nobody knows which one they play.
    return self:setInterest(key, true, (offered > 0 or single) and fitting > 0 and fitting or offered)
end

--- Whether a search still has a place for the player. Only dungeons count them.
function Groups:hasPlace(key, row)
    return row.kind ~= "dungeon" or self:fittingRoles(key) > 0
end

-- Who left the game without closing a search cannot start it now. One planned for
-- later still waits for its author.
local function attended(self, row, at)
    return row.start > at or not addon.RelayRecords.offline(self.core, row.owner)
end

--- Keeps a search that the player is told about now. Returns false when it is the
--- same one started again: what was answered to the first holds for it too.
function Groups:remember(key, row, notice, at)
    local kept, who = records(self, at), identity(row)
    local before
    for other, record in pairs(kept) do
        if
            other ~= key
            and record.who == who
            and record.state ~= "joined"
            and type(record.at) == "number"
            and at - record.at < AGAIN
            and (not before or record.at > before.at or record.at == before.at and record.state == "later")
        then
            before = record
        end
    end
    kept[key] = {
        notice = notice,
        who = who,
        at = before and before.at or at,
        ends = Model.expires(row),
        state = before and before.state or "open",
        heard = before and before.heard or nil,
        seen = before and before.seen or nil,
        busy = self:occupied() or nil,
    }
    self.offerCache = nil
    return before == nil
end

--- What the player answered: "joined" or "later". The notice in the center is
--- read with it.
function Groups:answerOffer(key, state)
    local at = self.platform:serverTime()
    local record = at and records(self, at)[key]
    if record then
        record.state, self.offerCache = state, nil
        for _, entry in ipairs(Notice.list(self.core.settings, self.core.character, at)) do
            if entry.entity == key and entry.key == record.notice then
                entry.read = true
            end
        end
    end
end

--- The searches that wait for an answer, as { key, row, record }: still open, with
--- their author in the game, for the level of the player and with a place for them.
--- Who needs something there comes first, then who has been waiting longer.
function Groups:offers(at)
    local cache = self.offerCache
    if cache and cache.at == at and cache.character == self.core.character then
        return cache.list
    end
    local list, level = {}, self:level()
    for key, record in pairs(self:ready() and records(self, at) or {}) do
        local row = record.state == "open" and self:get(key)
        if
            row
            and not row.copy
            and attended(self, row, at)
            and Notice.presentation(self.core.settings, record.notice) ~= "off"
            and Model.fitsLevel(row, level)
            and not self:wants(key, self.core.character)
            and self:hasPlace(key, row)
        then
            list[#list + 1] = { key = key, row = row, record = record }
        end
    end
    table.sort(list, function(a, b)
        local first, second = Notice.tier(a.record.notice) == "high", Notice.tier(b.record.notice) == "high"
        if first ~= second then
            return first
        elseif a.row.created ~= b.row.created then
            return a.row.created < b.row.created
        end
        return a.key < b.key
    end)
    self.offerCache = { at = at, character = self.core.character, list = list }
    return list
end

--- Those that may ask with a card: none while the player wants silence, nor of
--- the notices they keep for the center.
function Groups:calls(at)
    local list = {}
    for _, offer in ipairs(self:muted(at) and {} or self:offers(at)) do
        if Notice.presentation(self.core.settings, offer.record.notice) ~= "center" then
            list[#list + 1] = offer
        end
    end
    return list
end

--- Whether one of those was not looked at yet.
function Groups:unseen(at)
    for _, offer in ipairs(self:calls(at)) do
        if not offer.record.seen then
            return true
        end
    end
    return false
end

--- The player has looked at a search, or at all of them.
function Groups:seeOffers(at, key)
    for _, offer in ipairs(self:offers(at)) do
        if not key or offer.key == key then
            offer.record.seen = true
        end
    end
end

-- When nothing may appear ---------------------------------------------------------

--- Whether the player is doing something else: a fight, a dungeon, a raid, a
--- battleground or already a group. The second result leaves out the fight,
--- which soon ends.
function Groups:occupied()
    local platform = self.platform
    local away = platform:inGroup() or platform:inInstance()
    return away or platform:inCombat(), away
end

--- Whether a card may appear now: a moment after the player has finished.
function Groups:calm(now)
    if self:occupied() then
        self.busyUntil = now + CALM
    end
    return now >= (self.busyUntil or 0)
end

--- No card, sound or pulse until tomorrow morning. The number stays.
function Groups:mute(at)
    local civil = Date.toRome(at)
    local morning = Date.midnight(civil) + MORNING
    keep(self, "groupMute", Date.fromRome(morning > civil and morning or morning + Date.day, at))
end

function Groups:unmute()
    keep(self, "groupMute", nil)
end

function Groups:muted(at)
    local finish = value(self, "groupMute")
    return type(finish) == "number" and at < finish and finish < at + 2 * Date.day
end

-- What to look for -----------------------------------------------------------------

--- The draft of a search for a dungeon as this character would make it: with the
--- quests of the journal and the goals that make sense already chosen.
function Groups:dungeonInput(activity, at)
    local level = self:level()
    local quests, names = Reader.dungeonQuests(self.platform, activity)
    local needs = at and self.needs:dungeon(activity, at)
    local xp = Model.level(level) and level < 60 and level >= activity.low and level <= activity.high
    local loot = needs ~= nil and needs ~= false and #needs.items > 0
    return {
        kind = "dungeon",
        activity = activity.id,
        quests = quests,
        questNames = names,
        roles = self:myRoles(),
        xp = xp,
        loot = loot or not xp and #quests == 0,
    }
end

--- The last dungeon this character searched for.
function Groups:lastDungeon()
    local id = value(self, "groupLast")
    return addon.Profile.id(id) and Reader.activity(self.platform, id) or nil
end

function Groups:keepDungeon(activity)
    keep(self, "groupLast", activity)
end

--- The search already open for a dungeon: the player's own, else the one with
--- more people where they find a place or have already answered.
function Groups:openFor(activity, at)
    local best, most
    local level = self:level()
    for _, entry in ipairs(self:ready() and self:board(at) or {}) do
        local row = entry.row
        if row.kind == "dungeon" and row.activity == activity and row.start <= at then
            if entry.own then
                return entry
            elseif
                not row.copy
                and attended(self, row, at)
                and Model.fitsLevel(row, level)
                and (self:wants(entry.key, self.core.character) or self:hasPlace(entry.key, row))
            then
                local count = #self:people(entry.key)
                if not best or count > most then
                    best, most = entry, count
                end
            end
        end
    end
    return best
end

-- The dungeons of the level of the player, the closest first. The client gives
-- the same list until the level changes.
local function nearby(self, everything)
    local level = self:level()
    everything = everything or false
    if not self.near or self.near.level ~= level or self.near.everything ~= everything then
        local rows = Reader.dungeons(self.platform, level, everything)
        if not rows then
            return {}
        end
        local function distance(activity)
            return math.abs((activity.low + math.min(activity.high, 60)) / 2 - (level or 0))
        end
        table.sort(rows, function(a, b)
            local first, second = distance(a), distance(b)
            return first < second or first == second and a.id < b.id
        end)
        self.near = { level = level, everything = everything, rows = rows }
    end
    return self.near.rows
end

--- What the quick panel shows: the searches that wait for an answer, then the
--- dungeons: the last one searched, those with something for the player and the
--- others of their level, or every one (`everything`). A row is { id, key, row,
--- own, activity }: with `key` somebody is already looking, else `activity` can
--- be searched. `apart` keeps the searches over the dungeons to those keys; the
--- others stay where their dungeon is.
function Groups:quickRows(at, everything, apart)
    local calling, dungeons, listed = {}, {}, {}
    local function add(list, activity, entry)
        local id = activity and "dungeon/" .. activity.id or entry.key
        if not listed[id] then
            listed[id] = true
            list[#list + 1] = {
                id = id,
                key = entry and entry.key,
                row = entry and entry.row,
                own = entry and entry.own or nil,
                activity = activity,
            }
        end
    end
    for index, offer in ipairs(self:offers(at)) do
        if apart and apart[offer.key] or not apart and index <= OFFERED then
            local row = offer.row
            add(calling, row.kind == "dungeon" and Reader.activity(self.platform, row.activity) or nil, offer)
        end
    end
    local last = self:lastDungeon()
    if last then
        add(dungeons, last, self:openFor(last.id, at))
    end
    local result = self.core.activities and self.core.activities:snapshot()
    for _, row in ipairs(result and result.dungeons or {}) do
        if row.activity and self.needs:dungeon(row.activity, at).strong then
            add(dungeons, row.activity, self:openFor(row.activity.id, at))
        end
    end
    for _, activity in ipairs(nearby(self, everything)) do
        add(dungeons, activity, self:openFor(activity.id, at))
    end
    return calling, dungeons
end
