local _, addon = ...
-- The races of the guild: what this client holds of them, who may do what, and
-- the work of every second. The rest of the service is in the files whose name
-- starts with Competition: what a race is (Edits), who takes part (Players),
-- what arrives (Packets), the results (Results, Catches, Battlegrounds), the
-- closing (Outcome, Points, Archive) and what was missed (Recovery).
local Model, Codec = addon.CompetitionModel, addon.CompetitionWire
local count = addon.count

local Service = {}
Service.__index = Service
addon.Competitions = Service

function Service.new(core)
    local self = setmetatable({ core = core, platform = core.platform, serial = 0 }, Service)
    self:reset()
    return self
end

function Service:reset()
    self.tournaments = addon.Tournaments.new(self)
    self.removals = addon.Removals.new(self)
    self.adjustments = addon.Adjustments.new(self)
    self.prices = addon.CompetitionPrices.new(self)
    self.transport, self.guild, self.probe = nil, nil, nil
    self.nextProbe, self.nextReply, self.nextRetry = 0, 0, 0
    self.nextArchiveProbe, self.nextArchiveReply, self.archiveCursor = 0, 0, {}
    self.history = nil
    if self.watchDeaths then
        self.watchDeaths(false)
    end
    self.blows = nil
    self.early, self.hints, self.recoveryCursor = {}, {}, {}
    self.holds, self.answers, self.heard, self.asked, self.unknownAt = {}, {}, {}, {}, nil
    self.resumed, self.compacted = {}, nil
    self.lootWindow, self.gatherCast = nil, nil
    self.lootChatOrder, self.lootChatLines = {}, {}
end

function Service:data(create)
    local guild = self.core.guild
    if not guild then
        return nil
    end
    if type(guild.competitions) ~= "table" and create then
        guild.competitions = {}
    end
    return type(guild.competitions) == "table" and guild.competitions or nil
end

function Service:ready()
    return self.transport and self.core:verified()
end

-- A competition whose organizer left the roster stays visible once it has
-- ended, so the addon administrator can seal it and members see the outcome.
function Service:visible(record, at)
    return self.core.roster.members[record.event.owner] ~= nil
        or (at ~= nil and at >= Model.finish(record.event))
end

function Service:get(key)
    local record = (self:data() or {})[key]
    if record and self:ready() and self:visible(record, self.platform:serverTime()) then
        return record
    end
end

function Service:list(first, finish)
    local result, at = {}, self.platform:serverTime()
    if self:ready() then
        for key, record in pairs(self:data() or {}) do
            local row = record.event
            if self:visible(record, at) and row.start >= first and row.start < finish then
                result[#result + 1] = { key = key, record = record }
            end
        end
        table.sort(result, function(a, b)
            local firstStart, secondStart = a.record.event.start, b.record.event.start
            return firstStart < secondStart or (firstStart == secondStart and a.key < b.key)
        end)
    end
    return result
end

function Service:calendarRows(first, finish)
    local result = self:list(first, finish)
    for _, entry in ipairs(result) do
        local record = entry.record
        local row = record.event
        entry.competition = true
        entry.record = {
            current = {
                start = row.start,
                finish = record.seal and row.start or addon.CompetitionModel.limit(row),
                title = row.title,
                cancelled = record.cancelled ~= nil,
            },
        }
    end
    return result
end

--- Whether `actor` manages every race and its results: who may create one, or
--- the addon administrator (owner, 2026-12-24).
function Service:managesRaces(actor)
    local core = self.core
    return addon.Permissions.managesRaces(core.roster, core.policy.record, actor)
end

function Service:can(actor, capability)
    local core = self.core
    return addon.Permissions.can(core.roster, core.policy.record, actor, capability)
end

function Service:canCreate(preview)
    if preview then
        return self:ready() and self.core.policy:displayCan("createRestrictedEvent")
    end
    return self:ready() and self:can(self.core.character, "createRestrictedEvent")
end

--- Whether this character may record a result by hand or change the race. The
--- organizer of an older race who may no longer create one cannot: the race
--- still takes the results of the game and its seal, so nobody loses Scaglie.
function Service:canRecord(record, preview)
    local me = self.core.character
    if not self:managesRaces(me) then
        return false
    end
    return not preview or me == record.event.owner or self.core.policy:displayManagesRaces()
end

--- Whether `actor` may seal the competition: its organizer, or who manages
--- the races of the guild once the event and the reconciliation window have
--- passed (owner, 2026-12-21 and 2026-12-24), for a competition whose scores
--- are public. A hidden competition's ledger is held only by its organizer
--- until the seal, so nobody else can seal it (owner, 2026-12-22).
function Service:canSeal(record, actor, at)
    local event = record.event
    if actor == event.owner then
        return true
    end
    return self:managesRaces(actor)
        and not event.hidden
        and at ~= nil
        and at >= Model.finish(event) + Model.reconciliation
end

--- Whether this client may show the competition's scores. Hidden scores stay
--- with the organizer during the race; once sealed, the organizer publishes
--- the whole ledger and the standings are public like any other
--- competition's (owner, 2026-12-22), shown when the ledger is complete.
function Service:canSeeScores(record)
    local seal = record.seal
    return not record.event.hidden
        or record.event.owner == self.core.character
        or (seal ~= nil and record.head == seal.sequence and count(record.ledger) == seal.sequence)
end

--- Points this participant was told about during a hidden race.
function Service:personalPoints(record)
    local me, entries = self.core.character, {}
    local matches = (record.personalMatches or {})[me] or {}
    for id, points in pairs((record.personalGains or {})[me] or {}) do
        entries[id] = { target = me, delta = type(points) == "number" and points or 0, match = matches[id] }
    end
    return (Model.tally(record.event, entries)[me] or 0) + ((record.adjusted or {})[me] or 0)
end

--- Battlegrounds this character has played in a race that counts them: from
--- the ledger or, before the organizer has them, from its own count.
function Service:matchesPlayed(record)
    local me = self.core.character
    local points, highest = Model.matchPoints(record, me), 0
    for match in pairs(points) do
        highest = math.max(highest, match)
    end
    return math.max(highest, (record.matchesPlayed or {})[me] or 0)
end

function Service:id()
    self.serial = self.serial + 1
    return self.platform:nonce(self.core.character .. ":competition:" .. self.serial)
end

function Service:zone()
    local maps = self.platform.api.C_Map
    local result = maps and self.platform:read(maps.GetBestMapForUnit, "player")
    return addon.isInteger(result, 1, 4294967295) and result or nil
end

-- A competition zone also covers its subzones, caves and other child maps, so
-- a player standing in a child map of the chosen zone still matches it.
function Service:within(eventZone, zone)
    if eventZone == zone then
        return true
    end
    local maps = self.platform.api.C_Map
    local current = zone
    for _ = 1, 6 do
        local info = maps
            and addon.isInteger(current, 1, 4294967295)
            and self.platform:read(maps.GetMapInfo, current)
        local parent = type(info) == "table" and self.platform:plain(info.parentMapID)
        if not addon.isInteger(parent, 1, 4294967295) or parent == current then
            return false
        end
        if parent == eventZone then
            return true
        end
        current = parent
    end
    return false
end

function Service:start(now)
    if not self.transport and self.platform:register(Codec.prefix) then
        self.transport = addon.RecordTransport.new(self.core, self, Codec)
    end
    if self.transport and self.guild ~= self.core.guild then
        self.guild = self.core.guild
        -- Also without stored races: a new member has the most to receive.
        local guild = self.guild
        self.probe = now
            + self.platform:probeDelay(
                next(self:data() or {})
                    or next(guild.tournaments or {})
                    or next(guild.competitionResults or {})
                    or next(guild.calendar or {})
            )
        self.tournaments:start(now)
    end
end

function Service:prune(at, notifyParticipants)
    local core = self.core
    if not self.compacted then
        -- Once for each session: what earlier versions left.
        self.compacted = true
        self.prices:migrate()
        for key in pairs(core.guild.pointLedger or {}) do
            if not (self:data() or {})[key] then
                self:compactPoints(key)
            end
        end
    end
    for key, record in pairs(self:data() or {}) do
        local event = record.event
        local finish = Model.finish(event)
        if finish < at - Model.retention then
            local persisted
            if record.seal then
                local _, status = self:storeOutcome(record)
                persisted = status
            end
            if persisted ~= false then
                core.guild.competitions[key] = nil
                self:compactPoints(key)
            end
        elseif notifyParticipants and not record.cancelled then
            local player = record.players[core.character]
            -- A race that waits for everybody does not end with its time.
            local waits = event.matches and at >= finish
            if player and not waits and core.roster.members[event.owner] then
                addon.Notifications.eventBoundary(core, "competitions", key, event, player.at, at, false)
            end
        end
    end
    for key, row in pairs(self.early) do
        if row.untilAt <= at then
            self.early[key] = nil
        end
    end
end

-- Seconds between two rounds of what is not urgent.
Service.retryInterval = 12

function Service:tick(now, canSend)
    if not self:ready() then
        return false
    end
    if self.probe and now >= self.probe then
        self.probe = nil
        self:touch(true)
    end
    -- The last catches leave as soon as the race ends, inside the
    -- reconciliation time.
    local ended = self.catchFinish and (self.platform:serverTime() or 0) >= self.catchFinish
    if now >= self.nextRetry or ended then
        self.nextRetry = now + self.retryInterval
        local at = self.platform:serverTime()
        if at then
            self:prune(at, true)
            self.tournaments:maintain(at, now)
            addon.BattlegroundHonor.maintain(self, at)
            self:maintainCatches(at)
            self:askMissing(at, now)
            addon.CompetitionEvidence.watch(self, at)
            self:retryPending(at)
        end
    end
    return self.transport:tick(now, canSend)
end
