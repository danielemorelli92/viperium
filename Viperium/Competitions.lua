local _, addon = ...
local Model, Codec = addon.CompetitionModel, addon.CompetitionWire
local Service = {}
Service.__index = Service
addon.Competitions = Service

local count = addon.count

-- Whether an automatic result says how many it adds up, or is always one.
local function sendsAmount(event)
    return event.kind <= 2 or event.kind == Model.battleground or event.totals == true
end

function Service.new(core)
    local self = setmetatable({ core = core, platform = core.platform, serial = 0 }, Service)
    self:reset()
    return self
end

function Service:reset()
    self.tournaments = addon.Tournaments.new(self)
    self.removals = addon.Removals.new(self)
    self.adjustments = addon.Adjustments.new(self)
    self.transport, self.guild, self.probe = nil, nil, nil
    self.nextProbe, self.nextReply, self.nextRetry = 0, 0, 0
    self.nextArchiveProbe, self.nextArchiveReply, self.archiveCursor = 0, 0, {}
    self.history = nil
    if self.watchDeaths then
        self.watchDeaths(false)
    end
    self.blows = nil
    self.early, self.hints, self.recoveryCursor = {}, {}, {}
    self.holds, self.answers, self.heard, self.asked = {}, {}, {}, {}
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

--- Whether `actor` manages every race and its results: who may create one, or
--- the addon administrator (owner, 2026-12-24).
function Service:managesRaces(actor)
    local core = self.core
    return addon.Permissions.managesRaces(core.roster, core.policy.record, actor)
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

-- An automatic result as it travels to the organizer.
local function nativeFrames(event, entry)
    local suffix = ("%s|%d|%d|%d"):format(entry.id, entry.rule, event.zone, entry.observed)
    if sendsAmount(event) then
        suffix = suffix .. "|" .. entry.amount
    end
    if entry.source == "D" then
        suffix = suffix .. "|D"
    end
    if entry.match then
        suffix = suffix .. "|B" .. entry.match
    end
    return { Codec.action("N", event, suffix) }
end

-- Batches that may wait in the queue of the answers: see RecordTransport.
local queueLimit = 120

--- Asks the guild for what this client misses, after saying what it has of
--- each race. At login it also repeats the seals of this character: who was
--- away at the closing, and came back while it was away, then has something to
--- ask for (`askMissing`). Returns whether it asked.
function Service:touch(login)
    local now, races = self.platform:time(), self:data() or {}
    if
        not now
        or now < self.nextProbe
        or not self:ready()
        -- What it has is worth nothing without the greeting.
        or #self.transport.queue + count(races) >= queueLimit
    then
        return false
    end
    local me, seals = self.core.character, {}
    for key, record in pairs(races) do
        local event, seal = record.event, record.seal
        if not record.copied and not record.cancelled then
            -- The organizer says it of its open races: see `rewind`.
            if not seal or event.owner ~= me then
                -- On the same channel, so it arrives before the greeting.
                self.transport:enqueue({ Codec.holding(event, self:holding(key, record)) }, nil, false)
            end
            if login and seal and seal.actor == me then
                seals[#seals + 1] = Codec.final(event, seal)
            end
        end
    end
    self.transport:enqueue({ "H" })
    for _, packets in ipairs(seals) do
        self.transport:enqueue(packets, nil, false)
    end
    self.nextProbe = now + 45 + self.platform.jitter()
    return true
end

-- A sum of the results up to `head`, leaving out the missing ones: it tells
-- two different ledgers with the same numbers.
local function ledgerSum(record, held)
    local sum, hole = 0, 1
    for sequence = 1, held.head do
        while held.holes[hole] and held.holes[hole].last < sequence do
            hole = hole + 1
        end
        local missing = held.holes[hole] and held.holes[hole].first <= sequence
        local entry = record.ledger[sequence]
        if entry and not missing then
            sum = (sum + tonumber(entry.id:sub(1, 8), 16) * (sequence % 1021 + 1)) % 4294967296
        elseif not missing then
            return nil
        end
    end
    return sum
end

-- Missing pieces told at once: more do not fit in a packet, and wait for the
-- next greeting.
Service.maximumHoles = 12

-- Whether the outcome is here with all its points: those of who left count
-- for a team that must be known.
function Service:settledHere(key, record)
    local guild = self.core.guild
    if not (guild.competitionResults or {})[key] or not (guild.pointLedger or {})[key] then
        return false
    end
    local departed = record.departed or {}
    for _, entry in pairs(record.event.teams > 0 and record.ledger or {}) do
        local gone = departed[entry.target]
        if not record.players[entry.target] and not (gone and gone.team) then
            return false
        end
    end
    return true
end

--- What this client already has of a race.
function Service:holding(key, record)
    local seal = record.seal
    local stored = seal and self:settledHere(key, record)
    local held = {
        at = self.platform:serverTime() or 1,
        edited = record.event.edited or 0,
        sealed = stored and seal.at or 0,
        roster = stored and seal.roster or Model.rosterDigest(record.players),
        head = 0,
        holes = {},
    }
    local first
    for sequence = 1, record.event.hidden and not seal and 0 or record.head do
        if not record.ledger[sequence] then
            first = first or sequence
        else
            if first then
                if #held.holes == Service.maximumHoles then
                    break
                end
                held.holes[#held.holes + 1], first = { first = first, last = sequence - 1 }, nil
            end
            held.head = sequence
        end
    end
    held.sum = ledgerSum(record, held)
    return held
end

-- Takes a result out of this copy of the ledger. The head is then the last one
-- left: a seal with fewer results than the head is refused.
local function withdraw(record, sequence)
    local entry = record.ledger[sequence]
    local duel = Model.duelKey(entry.target, entry.opponent)
    record.ledger[sequence], record.index[entry.id] = nil, nil
    if duel then
        record.duels[duel] = nil
    end
    while record.head > 0 and not record.ledger[record.head] do
        record.head = record.head - 1
    end
    return entry
end

-- Withdraws a result that the organizer lost. One of this character goes to
-- the organizer again, with the same identifier.
function Service:displace(record, sequence)
    local entry, me = withdraw(record, sequence), self.core.character
    if entry.actor == me and entry.source ~= "C" then
        if record.receipts then
            record.receipts[entry.id] = nil
        end
        local event = record.event
        record.pending[entry.id] = {
            actor = me,
            frames = entry.source == "M" and Codec.entry(event, entry, true) or nativeFrames(event, entry),
        }
        self.nextRetry = 0
    end
end

-- Only the organizer adds results: when it does not have one that it dated
-- before `held`, its game crashed and lost the last ones. Its ledger rules
-- for everybody.
function Service:rewind(record, held)
    if record.seal or record.event.hidden or record.head <= held.head then
        return
    end
    local prefix = ledgerSum(record, { head = held.head, holes = {} })
    local first, lost = prefix and prefix ~= held.sum and 1 or held.head + 1, false
    for sequence = first, record.head do
        local entry = record.ledger[sequence]
        lost = lost or (entry and entry.at < held.at)
    end
    if not lost then
        return
    end
    for sequence = first, record.head do
        local entry = record.ledger[sequence]
        if entry and entry.at < held.at then
            self:displace(record, sequence)
        end
    end
end

-- What was lost while this client was away is asked again also when nobody
-- opens the page of the race, once its organizer has nothing more to tell:
-- results that wait their turn are not lost. Not for ever: an older version
-- may have nothing better to say.
Service.quiet, Service.maximumAsks = 60, 6

-- Whether the race lacks something that its organizer, or who sealed it, has.
function Service:incomplete(key, record)
    if record.seal then
        return not self:settledHere(key, record)
    end
    return not record.event.hidden and count(record.ledger) < record.head
end

function Service:askMissing(at, now)
    if now < self.nextProbe then
        return
    end
    for key, record in pairs(self:data() or {}) do
        local source = record.seal and record.seal.actor or record.event.owner
        local member, asked = self.core.roster.members[source], self.asked[key] or { tries = 0, at = 0 }
        if
            source ~= self.core.character
            and member
            and member.presence ~= "memberStatusOffline"
            and not record.cancelled
            and self:visible(record, at)
            and now - (self.heard[key] or 0) >= Service.quiet
            and now >= asked.at
            and asked.tries < Service.maximumAsks
            and self:incomplete(key, record)
        then
            if self:touch() then
                local tries = asked.tries + 1
                self.asked[key] = { tries = tries, at = now + math.min(1800, 60 * 2 ^ tries) }
            end
            return
        end
    end
end

function Service:prune(at, notifyParticipants)
    local core = self.core
    if not self.compacted then
        -- Once for each session: the races dropped by earlier versions.
        self.compacted = true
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

function Service:create(row)
    local at = self.platform:serverTime()
    if not at or not self:canCreate() then
        return "competitionDenied"
    end
    row.owner, row.id, row.created, row.packet = self.core.character, self:id(), at, "E"
    row.totals = row.kind == 3 or nil
    if not Model.valid(row, at) or row.start <= at then
        return "competitionInvalid"
    end
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    if not self:acceptSnapshot(row, row.owner, at, "GUILD") then
        return "competitionLimit"
    end
    self.transport:enqueue(Codec.event(row))
    if addon.DebugLog then
        addon.DebugLog.event("competition_created")
    end
    return "competitionSaved", Model.key(row)
end

function Service:join(record, team)
    local at, me = self.platform:serverTime(), self.core.character
    if not record or not at or not self:ready() or not addon.isInteger(team, 0, 4) then
        return "competitionDenied"
    end
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    local event = record.event
    local departed = record.departed and record.departed[me]
    if departed and departed.forced then
        return "competitionExpelled"
    end
    local previous = record.players[me] or departed
    local rev = previous and previous.revision + 1 or 1
    local packet = Codec.action("J", event, ("%d|%d|%d"):format(team, at, rev))
    local lead, row = Codec.decodeAction(packet, at)
    if lead and self:acceptAction(lead, row, me, at, "GUILD") then
        self.transport:enqueue({ packet })
        addon.CompetitionEvidence.watch(self, at)
        return "competitionJoined"
    end
    return "competitionDenied"
end

-- A participant leaves before the end. Before the start this is a plain
-- withdrawal and the member may join again. From the start the departure is
-- final: accepted entries stay in the ledger, no new ones are accepted and
-- the member has no place in the final standings.
function Service:leave(record)
    local at, me = self.platform:serverTime(), self.core.character
    local player = record and record.players[me]
    if
        not player
        or not at
        or not self:ready()
        or record.cancelled
        or record.seal
        or at >= Model.limit(record.event)
    then
        return "competitionDenied"
    end
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    self:flushCatches(record, at, true)
    local packet = Codec.action("Q", record.event, ("%s|%d|%d"):format(me, at, player.revision + 1))
    local lead, row = Codec.decodeAction(packet, at)
    if lead and self:acceptAction(lead, row, me, at, "GUILD") then
        self.transport:enqueue({ packet })
        return "competitionLeft"
    end
    return "competitionDenied"
end

function Service:canEdit(record, preview)
    return record ~= nil
        and self:ready()
        and self:canRecord(record, preview)
        and not record.cancelled
        and not record.seal
end

-- The organizer or who manages the races of the guild changes an existing
-- competition. Every edit carries the next revision number.
function Service:edit(record, changes)
    local at = self.platform:serverTime()
    if not at or not self:canEdit(record) then
        return "competitionDenied"
    end
    local event = record.event
    local row = { packet = "V", owner = event.owner, id = event.id }
    for _, key in ipairs(Model.editable) do
        row[key] = changes[key]
    end
    row.creatureDrops = (event.kind == 2 and row.creatureDrops == true) or nil
    row.revision, row.edited = (event.revision or 0) + 1, at
    local candidate = Model.revise(event, row)
    if not Model.valid(candidate, at) then
        return "competitionInvalid"
    end
    if not Model.changed(event, candidate) then
        return "competitionUnchanged"
    end
    if
        not Model.revisionAllowed(record, candidate, at, true)
        or (Model.locked(event, candidate) and candidate.start <= at)
    then
        return at >= event.start and "competitionEditLocked" or "competitionInvalid"
    end
    -- Results on their way when a race gets shorter still fall inside it.
    if candidate.duration < event.duration and Model.finish(candidate) < at + Service.endMargin then
        return "competitionInvalid"
    end
    -- Teams and levels never orphan a team choice or exclude an enrolled member.
    if not Model.enrolmentKept(record, candidate, self.core.roster and self.core.roster.members) then
        return "competitionEnrolmentKept"
    end
    if not self.transport.outbox:canEnqueue(1, "V:" .. Model.key(event)) then
        return "syncQueueFull"
    end
    if not self:acceptSnapshot(row, self.core.character, at, "GUILD") then
        return "competitionDenied"
    end
    self.transport:enqueue(Codec.revision(record.event), nil, "V:" .. Model.key(event))
    if addon.DebugLog then
        addon.DebugLog.event("competition_edited")
    end
    return "competitionEdited"
end

-- Seconds a race still lasts, at least, once somebody ends it early.
Service.endMargin = 60

function Service:canEndNow(record, at, preview)
    return self:canEdit(record, preview)
        and at >= record.event.start
        and Model.finish(record.event) - at > 2 * Service.endMargin
end

--- Ends a race in progress within two minutes: its duration gets shorter, so
--- the results made so far stay and it is closed like any other.
function Service:endNow(record)
    local at = self.platform:serverTime()
    if not at or not self:canEndNow(record, at) then
        return "competitionDenied"
    end
    local event, row = record.event, {}
    for _, key in ipairs(Model.editable) do
        row[key] = event[key]
    end
    row.duration = math.ceil((at + Service.endMargin - event.start) / 60)
    local status = self:edit(record, row)
    return status == "competitionEdited" and "competitionEnding" or status
end

--- Deletes a competition, live, finished or only in the history, for the
--- whole guild. Its stage leaves the tournaments still open, its points and
--- Scaglie are withdrawn.
function Service:remove(key)
    local at = self.platform:serverTime()
    local record, legacy = (self:data() or {})[key], nil
    if at and record and not record.cancelled and at <= Model.limit(record.event) then
        legacy = { { { Codec.action("X", record.event, tostring(at)) }, self.transport } }
    end
    local removed, reason = self.removals:remove("C", { key }, legacy)
    return removed and "competitionRemoved" or reason or "competitionDenied"
end

-- Two people may edit at the same time: the same revision number then goes to
-- the later edit, and to a fixed order when also the time is the same.
local function supersedes(row, event)
    local current = event.revision or 0
    if row.revision ~= current then
        return row.revision > current
    end
    if row.edited ~= event.edited then
        return row.edited > (event.edited or 0)
    end
    return table.concat(Codec.revision(row)) > table.concat(Codec.revision(event))
end

-- Applies a revision. The highest one wins; an edit after a cancellation or a
-- seal is refused. `live` when it is told as it is made: an answer or a copy
-- tells the race as the others have it, and the one here can be another edit
-- with the number before.
function Service:revise(record, row, actor, at, live)
    local event = record.event
    local current = event.revision or 0
    if
        not supersedes(row, event)
        or row.edited < event.created
        or (record.cancelled and row.edited >= record.cancelled.at)
        or (record.seal and row.edited >= record.seal.at)
    then
        return false
    end
    row.creatureDrops = (event.kind == 2 and row.creatureDrops) or nil
    local candidate = Model.revise(event, row)
    if
        not Model.valid(candidate, at)
        or not Model.revisionAllowed(record, candidate, row.edited, live and row.revision == current + 1)
        -- An organizer who may no longer create races cannot raise the prizes.
        or (not self:managesRaces(actor) and not addon.Scaglie.same(event.prizes, candidate.prizes))
    then
        return false
    end
    record.event = candidate
    if record.seal then
        -- Heard after the closing: the outcome has the prizes of before.
        self:restoreOutcome(record)
    end
    -- Who has the revision besides the organizer, who may be offline.
    record.editor = actor ~= event.owner and actor or nil
    if actor == self.core.character then
        -- This client now answers for the whole definition.
        record.base = nil
    end
    if Model.meaningful(event, candidate) then
        local key = Model.key(event)
        self.core:notifyCharacters(
            actor,
            function(guid)
                return record.players[guid] ~= nil
            end,
            "noticeCompetitionChanged",
            candidate.title,
            key .. ":" .. candidate.revision,
            "competitions",
            key,
            candidate.edited
        )
    end
    return true
end

function Service:cancel(record)
    local at = self.platform:serverTime()
    if not record or not at or not self:ready() then
        return "competitionDenied"
    end
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    local packet = Codec.action("X", record.event, tostring(at))
    local lead, action = Codec.decodeAction(packet, at)
    if lead and self:acceptAction(lead, action, self.core.character, at, "GUILD") then
        self.transport:enqueue({ packet })
        return "competitionCancelled"
    end
    return "competitionDenied"
end

-- Results of one organizer accepted from the archive.
Service.archiveLimit = 500
-- Records waiting for their race: in all, and from one member.
Service.earlyLimit, Service.earlyOwn = 96, 64

function Service:defer(key, lead, row, sender, at, channel)
    self:prune(at)
    local total, own = 0, 0
    for _, entry in pairs(self.early) do
        total = total + 1
        own = own + (entry.actor == sender and 1 or 0)
    end
    local entryID = row.entry or (row.packet == "M" and row.id) or ""
    local slot = table.concat({ key, lead, sender, row.target or "", row.sequence or 0, entryID }, "|")
    if total < Service.earlyLimit and own < Service.earlyOwn then
        self.early[slot] = { key = key, row = row, actor = sender, untilAt = at + 90, channel = channel }
    end
end

-- Whether the packet belongs to an event deleted from the guild.
function Service:removed(row, actor)
    local kind, key = "C", row.id
    if row.packet == "T" then
        kind, key = "T", Model.key(row)
    elseif row.packet == "U" then
        kind, key = "T", row.owner .. ":" .. row.tournament
    elseif row.packet ~= "Z" then
        key = row.owner .. ":" .. (row.competition or row.id)
    end
    return self.removals:refuses(kind, key, actor)
end

-- A definition or a cancellation from the organizer replaces what a third
-- member handed over while the organizer was offline. Players and pending
-- results of this client stay. Returns whether the race was only a copy.
function Service:settle(record, row, actor)
    local copied, base, me = record.copied, record.base, self.core.character
    if actor ~= record.event.owner or not (copied or base) then
        return false
    end
    if record.cancelled and record.cancelled.copied then
        record.cancelled = nil
    end
    if base then
        record.event, record.editor, record.base = base.event, base.editor, nil
    elseif row and row.packet == "E" then
        -- An edit made here on the copy stays, on the organizer's race.
        record.event = record.editor == me and Model.revise(row, record.event) or row
        record.editor = record.editor == me and me or nil
        record.copied = nil
        return true
    end
    return false
end

--- Forgets the provisional copies of `actor`: they were present long enough
--- to confirm them and did not.
function Service:forgetCopies(actor)
    local data = self:data() or {}
    for key, record in pairs(data) do
        if record.event.owner == actor then
            if record.copied then
                data[key] = nil
            elseif record.base then
                self:settle(record, nil, actor)
            end
        end
    end
    self.tournaments:forgetCopies(actor)
end

-- `channel` is "COPY" for a provisional copy handed over by a third member:
-- only the definition of a race or tournament, never results or seals.
function Service:acceptSnapshot(row, actor, at, channel)
    local copied = channel == "COPY"
    if copied and row.packet ~= "E" and row.packet ~= "V" and row.packet ~= "T" and row.packet ~= "U" then
        return false
    end
    if row.packet == "W" then
        return self.removals:accept(row, actor)
    elseif row.packet == "B" then
        return self.adjustments:accept(row, actor, channel)
    elseif self:removed(row, actor) then
        return false
    end
    if row.packet == "T" or row.packet == "U" then
        local accepted = self.tournaments:accept(row, actor, copied)
        if accepted and addon.DebugLog then
            addon.DebugLog.event("tournament_received")
        end
        return accepted
    elseif row.packet == "I" and channel == "WHISPER" then
        return self.tournaments:acceptSource(row, actor)
    end
    -- The seal of a manager and the ledger relayed after it do not need the
    -- organizer in the roster.
    local relay = (row.packet == "F" or row.packet == "L") and row.owner ~= actor and self:managesRaces(actor)
    if not self:ready() or (not self.core.roster.members[row.owner] and not relay) then
        return false
    end
    if
        row.packet ~= "M"
        and row.owner ~= actor
        and not relay
        and not (row.packet == "V" and self:managesRaces(actor))
    then
        return false
    end
    if row.packet == "Z" then
        -- The archive awards points and Scaglie: only who may organize a race
        -- can send one, as for the race itself.
        if channel ~= "WHISPER" or not self:managesRaces(actor) then
            return false
        end
        local guild = self.core.guild
        guild.competitionResults = guild.competitionResults or {}
        local live = (self:data() or {})[row.id]
        if guild.competitionResults[row.id] or (live and live.cancelled) then
            return false
        end
        local own = 0
        for _, result in pairs(guild.competitionResults) do
            own = own + (result.owner == actor and 1 or 0)
        end
        if own >= Service.archiveLimit then
            return false
        end
        row.packet = nil
        guild.competitionResults[row.id] = row
        addon.Finalizations.competition(self.core, row)
        self.history = nil
        self.core:notify("noticeCompetitionResult", false, row.title, row.id, "competitions", row.id, row.at)
        addon.Scaglie.notify(self.core)
        addon.AwardLog.touch(self.core)
        return true
    end
    if
        row.packet == "M"
        and (
            channel ~= "WHISPER"
            or row.owner ~= self.core.character
            or row.actor ~= actor
            or not self:managesRaces(actor)
            or row.source == "N"
            or row.source == "D"
        )
    then
        return false
    end
    local key = row.owner .. ":" .. (row.competition or row.id)
    local data = self:data(true)
    if row.packet == "E" then
        self:prune(at)
        if data[key] and not copied and self:settle(data[key], row, actor) then
            return true
        end
        if data[key] or not self:can(actor, "createRestrictedEvent") or count(data) >= 96 then
            return false
        end
        data[key] = { event = row, players = {}, ledger = {}, duels = {}, index = {}, head = 0, pending = {} }
        data[key].copied = copied or nil
        if actor ~= self.core.character and row.start > at then
            self.core:notify("noticeCompetition", false, row.title, key, "competitions", key, row.created)
        end
        -- Decided by hand while this client did not have the race yet.
        self.adjustments:apply("C", key, true)
        for token, entry in pairs(self.early) do
            if entry.key == key then
                self.early[token] = nil
                if entry.row.packet then
                    self:acceptSnapshot(entry.row, entry.actor, at, entry.channel)
                else
                    self:acceptAction(entry.row.lead, entry.row, entry.actor, at, entry.channel)
                end
            end
        end
        return true
    end
    local record = self:get(key)
    if not record then
        if not copied then
            self:defer(key, row.packet, row, actor, at, channel)
        end
        return false
    end
    self.heard[key] = self.platform:time()
    if row.packet == "V" then
        if not copied then
            self:settle(record, row, actor)
            return self:revise(record, row, actor, at, channel == "GUILD")
        end
        local base = self:copyBase(record)
        if not self:revise(record, row, actor, at) then
            return false
        end
        record.base = base
        return true
    elseif row.packet == "L" then
        -- A hidden ledger is published only with the seal.
        if
            (record.event.hidden and not record.seal)
            or record.cancelled
            or (relay and not (record.seal and record.seal.actor == actor))
        then
            return false
        end
        return self:mergeEntry(record, row)
    elseif row.packet == "M" then
        return self:commitEntry(record, row, actor)
    elseif row.packet == "F" and self:sealedBefore(record, row, actor) then
        return true
    elseif row.packet == "F" and self:closedShort(record, row, actor) then
        return false
    elseif
        row.packet == "F"
        and not record.seal
        and not record.cancelled
        and row.at >= Model.finish(record.event)
        and (row.sequence >= record.head or actor == row.owner)
        and self:canSeal(record, actor, row.at)
    then
        if row.sequence < record.head then
            -- The organizer lost some results in a crash and this client did
            -- not hear it: no number here is sure, and all is asked again.
            for sequence = record.head, 1, -1 do
                if record.ledger[sequence] then
                    self:displace(record, sequence)
                end
            end
        end
        -- Cancellation is final: a seal never revives a cancelled competition.
        row.actor = actor
        record.seal, record.sealedPlayers = row, {}
        self.adjustments:apply("C", key)
        self:storeOutcome(record)
        return true
    end
    return false
end

-- A seal for a race already sealed here. The same one comes with the roster
-- again: a row that arrived late must not keep the place of a right one. One
-- with more results takes the place of one with fewer, because only the
-- organizer adds results: who closed first had not received them all.
function Service:sealedBefore(record, row, actor)
    local seal, key, guild = record.seal, Model.key(record.event), self.core.guild
    if not seal or record.cancelled then
        return false
    end
    if seal.actor == actor and seal.at == row.at and seal.roster == row.roster then
        if not (guild.competitionResults or {})[key] then
            record.sealedPlayers = {}
        end
        return true
    end
    if
        row.sequence > seal.sequence
        and row.at >= Model.finish(record.event)
        and self:canSeal(record, actor, row.at)
    then
        for _, field in ipairs({ "competitionResults", "pointLedger", "pointRevisions" }) do
            if guild[field] then
                guild[field][key] = nil
            end
        end
        guild.pointTotals, self.history = nil, nil
        record.seal, record.sealedPlayers, record.publishing = nil, nil, nil
    end
    return false
end

-- Somebody closed the race of this organizer without its last results. Who
-- took that seal refuses them: they go again after the organizer's own.
function Service:closedShort(record, row, actor)
    if
        row.owner == self.core.character
        and actor ~= row.owner
        and not record.seal
        and not record.cancelled
        and row.sequence < record.head
        and self:canSeal(record, actor, row.at)
    then
        record.short = math.min(record.short or row.sequence, row.sequence)
        return true
    end
end

-- What this client knew directly before a copy changes it: nothing when the
-- race itself is a copy.
function Service.copyBase(_, record)
    return record.base or not record.copied and { event = record.event, editor = record.editor } or nil
end

function Service:recordReceipt(record, id, outcome, at)
    local pending = record.pending[id]
    if not pending or pending.actor ~= self.core.character then
        return false
    end
    record.pending[id] = nil
    record.receipts = record.receipts or {}
    if count(record.receipts) >= Model.maximumLedger then
        local oldestID, oldest
        for key, receipt in pairs(record.receipts) do
            if not oldest or receipt.at < oldest.at or (receipt.at == oldest.at and key < oldestID) then
                oldestID, oldest = key, receipt
            end
        end
        record.receipts[oldestID] = nil
    end
    record.receipts[id] = { actor = pending.actor, outcome = outcome, at = at }
    return true
end

function Service:submissionStatus(record)
    local pending, accepted, rejected, legacy = 0, 0, 0, 0
    local me = self.core.character
    for _, row in pairs(record.pending) do
        if row.actor == me then
            pending = pending + 1
        elseif row.actor == nil then
            legacy = legacy + 1
        end
    end
    for _, row in pairs(record.receipts or {}) do
        if row.actor == me then
            if row.outcome == "A" then
                accepted = accepted + 1
            else
                rejected = rejected + 1
            end
        end
    end
    return pending, accepted, rejected, legacy
end

function Service:notifyGain(event, target, entryID, points, at)
    local key = Model.key(event)
    self.core:notifyCharacters(nil, function(guid)
        return guid == target
    end, "noticeCompetitionPoints", event.title, key .. ":" .. entryID, "competitions", key, at, points)
end

function Service:receiveGain(record, row)
    if
        not record.event.hidden
        or row.at < record.event.created
        or (record.seal and row.at > record.seal.at)
        or (record.cancelled and row.at > record.cancelled.at)
    then
        return false
    end
    local me = self.core.character
    record.personalGains = record.personalGains or {}
    local gains = record.personalGains[me] or {}
    if gains[row.entry] or count(gains) >= Model.maximumLedger then
        return false
    end
    if (row.match ~= nil) ~= (record.event.matches ~= nil) then
        return false
    end
    gains[row.entry], record.personalGains[me] = row.points, gains
    if row.match then
        record.personalMatches = record.personalMatches or {}
        record.personalMatches[me] = record.personalMatches[me] or {}
        record.personalMatches[me][row.entry] = row.match
    end
    self:notifyGain(record.event, me, row.entry, row.points, row.at)
    return true
end

local function depart(record, row)
    local event, target = record.event, row.target
    if record.cancelled or record.seal or row.at < event.created or row.at >= Model.limit(event) then
        return false
    end
    local previous = record.players[target]
    record.departed = record.departed or {}
    local departed = record.departed[target]
    if departed and departed.forced then
        return false
    end
    if previous then
        if row.revision <= previous.revision or row.at < previous.at then
            return false
        end
    elseif departed then
        if row.revision <= departed.revision then
            return false
        end
    elseif count(record.departed) >= Model.maximumPlayers then
        return false
    end
    record.players[target] = nil
    record.departed[target] = {
        at = row.at,
        revision = row.revision,
        team = previous and previous.team or (departed and departed.team),
    }
    return true
end

-- A departure as the organizer, or who sealed the race, knows it. The seal
-- does not name who left, but their points stay with their team.
function Service:acceptDeparture(record, row, actor)
    local seal, team = record.seal, row.team > 0 and row.team or nil
    if
        record.cancelled
        or row.team > record.event.teams
        or (actor ~= record.event.owner and actor ~= (seal and seal.actor))
    then
        return false
    end
    local known = (record.departed or {})[row.target]
    if not known or known.revision < row.revision then
        if not seal and not depart(record, row) then
            return false
        elseif seal then
            if (record.sealedPlayers or {})[row.target] or record.players[row.target] then
                return false
            end
            record.departed = record.departed or {}
            record.departed[row.target] = { at = row.at, revision = row.revision }
        end
        known = record.departed[row.target]
    end
    if known.revision == row.revision and known.team ~= team then
        known.team = team
        if seal then
            self:restoreOutcome(record)
        end
    end
    return true
end

function Service:acceptAction(lead, row, actor, at, channel, now)
    if
        row
        and row.owner
        and self:ready()
        and self.removals:refuses(lead == "K" and "T" or "C", Model.key(row), actor, lead == "X")
    then
        return false
    end
    if lead == "S" or lead == "O" then
        return self.adjustments:exchange(lead, row, actor, now, channel)
    elseif lead == "I" then
        if now and channel == "WHISPER" and self:ready() then
            self.tournaments:recoverSource(row, actor, now)
        end
        return true
    elseif lead == "K" then
        if now and self:ready() then
            self.tournaments:recover(row, actor, now, channel)
        end
        return true
    elseif lead == "C" then
        return self:hearHolding(row, actor, channel)
    elseif lead == "Y" then
        if channel == "GUILD" and now and self:ready() then
            self:recoverArchive(actor, now, at)
        end
        return true
    end
    -- After sealing, a manager relays the sealed roster.
    -- A moderator's cancellation also stays final for a competition whose
    -- organizer left.
    local relay = lead == "P" and actor ~= row.owner and self:managesRaces(actor)
    local orphan = relay or (lead == "X" and self:managesRaces(actor))
    if not self:ready() or (not self.core.roster.members[row.owner] and not orphan) then
        return false
    end
    local own = self.core.character
    if
        ((lead == "N" or lead == "A" or lead == "R") and channel ~= "WHISPER")
        or (lead == "P" and actor ~= row.owner and not relay)
        or ((lead == "A" or lead == "R") and actor ~= row.owner)
        or (lead == "N" and own ~= row.owner)
        or (lead == "G" and (channel ~= "WHISPER" or actor ~= row.owner or row.target ~= own))
        or (lead == "X" and actor ~= row.owner and not self:managesRaces(actor))
        or (lead == "Q" and not row.team and actor ~= row.target and actor ~= row.owner)
    then
        return false
    end
    local record = self:get(Model.key(row))
    if channel == "COPY" then
        -- Only shown as cancelled: the results stay until the organizer says it.
        if lead ~= "X" or not record or record.cancelled or record.seal or row.at < record.event.created then
            return false
        end
        record.base = self:copyBase(record)
        record.cancelled = { at = row.at, actor = actor, copied = true }
        return true
    end
    if not record then
        row.lead = lead
        self:defer(Model.key(row), lead, row, actor, at, channel)
        return false
    end
    local event = record.event
    if lead == "J" or lead == "P" then
        local target = row.target or actor
        if relay and not (record.seal and record.seal.actor == actor) then
            return false
        end
        if record.seal and lead == "P" then
            local archived = self.core.guild.competitionResults
            if archived and archived[Model.key(event)] then
                return false
            end
            -- The digest of the seal judges the whole roster.
            local players = record.sealedPlayers
            if
                actor ~= record.seal.actor
                or (not players[target] and count(players) >= record.seal.players)
            then
                return false
            end
            players[target] = { team = row.team, at = row.at, revision = row.revision }
            if Model.rosterDigest(players) == record.seal.roster then
                record.players = players
                self:storeOutcome(record)
            end
            return true
        end
        local previous = record.players[target]
        local departed = record.departed and record.departed[target]
        if
            departed
            and (
                departed.forced
                or row.revision <= departed.revision
                or row.at < departed.at
                or departed.at >= event.start
            )
        then
            return false
        end
        if
            record.cancelled
            or (record.seal and lead == "J")
            or row.at < event.created
            or row.at >= Model.finish(event)
            or (event.teams == 0 and row.team ~= 0)
            or (event.teams > 0 and (row.team < 1 or row.team > event.teams))
            or (previous and (row.revision <= previous.revision or row.at < previous.at or (row.at >= event.start and row.team ~= previous.team)))
            or (not previous and count(record.players) >= Model.maximumPlayers)
            or (lead == "J" and not Model.eligible(event, self.core.roster.members[target]))
        then
            return false
        end
        record.players[target] = { team = row.team, at = row.at, revision = row.revision }
        if departed then
            record.departed[target] = nil
        end
        self:storeOutcome(record)
        return true
    elseif lead == "Q" then
        if row.team then
            return self:acceptDeparture(record, row, actor)
        end
        return depart(record, row)
    elseif lead == "X" then
        if record.cancelled and record.cancelled.copied then
            record.cancelled = nil
        end
        if not record.cancelled and row.at >= event.created and row.at <= Model.limit(event) then
            -- A valid cancellation predates any seal, which needs the event to
            -- have ended. Clients that sealed first void the stored outcome so
            -- every client converges on the cancellation.
            record.cancelled = { at = row.at, actor = actor }
            if record.seal then
                self:voidOutcome(record)
            end
            self.adjustments:erase("C", Model.key(event))
            record.adjusted, record.adjustedLater = nil, nil
            self.core.guild.pointTotals = nil
            addon.AwardLog.touch(self.core)
            return true
        end
    elseif lead == "A" or lead == "R" then
        return self:recordReceipt(record, row.entry, lead, at)
    elseif lead == "G" then
        return self:receiveGain(record, row)
    elseif
        lead == "N"
        and (row.amount ~= nil) == sendsAmount(event)
        and (event.kind <= 3 or event.kind == Model.battleground)
        and (not row.creatureDrop or event.kind == 2 and event.creatureDrops)
    then
        local points = row.match and row.rule == 0 and 0 or Model.rule(event, row.rule)
        if points then
            local amount = row.amount or 1
            return self:commitEntry(record, {
                id = row.entry,
                actor = actor,
                target = actor,
                observed = row.at,
                at = at,
                zone = row.zone,
                rule = row.rule,
                delta = points * amount,
                amount = amount,
                source = row.creatureDrop and "D" or "N",
                reason = "",
                match = row.match,
            }, actor)
        end
    end
    return false
end

-- `accepted`: by the organizer, who alone judges the time. Somebody else can
-- have moved or shortened the race before the organizer knew: a result it
-- accepted by then stays, or nobody could rebuild the ledger of the seal.
local function validScore(record, entry, accepted)
    local row = record.event
    local inside = accepted or (entry.observed >= row.start and entry.observed < Model.limit(row))
    if entry.source == "C" then
        return not entry.opponent
            and entry.delta ~= 0
            and entry.rule == 0
            and entry.amount == 0
            and entry.zone == 0
            and not entry.match
            and entry.observed >= row.created
    end
    if
        (entry.match ~= nil) ~= (row.matches ~= nil)
        or (entry.match and not addon.isInteger(entry.match, 1, row.matches))
    then
        return false
    end
    -- A battleground played without points leaves an entry worth 0.
    if entry.rule == 0 then
        return entry.match ~= nil
            and entry.source == "N"
            and entry.actor == entry.target
            and not entry.opponent
            and entry.amount == 0
            and entry.delta == 0
            and entry.zone == row.zone
            and inside
    end
    if row.kind == 4 then
        if not Model.duelKey(entry.target, entry.opponent) or entry.amount ~= 1 or entry.source ~= "M" then
            return false
        end
    elseif entry.opponent then
        return false
    end
    if entry.source == "D" and (row.kind ~= 2 or not row.creatureDrops or entry.actor ~= entry.target) then
        return false
    end
    local points = Model.rule(row, entry.rule)
    return points
        and entry.zone == row.zone
        and inside
        and entry.amount > 0
        and entry.delta == points * entry.amount
        and (
            entry.source ~= "N"
            or (entry.actor == entry.target and (sendsAmount(row) or (row.kind == 3 and entry.amount == 1)))
        )
end

function Service:mergeEntry(record, entry)
    local duel = Model.duelKey(entry.target, entry.opponent)
    local taken, known = record.ledger[entry.sequence], record.index[entry.id]
    local other = duel and record.duels[duel]
    if
        known == entry.sequence
        -- Until the seal the numbers of the organizer rule: after a crash it
        -- gives them again (see `rewind`).
        or ((taken or known) and (record.seal or record.event.owner == self.core.character))
        or (other and other ~= entry.sequence and other ~= known)
        or (record.seal and (entry.sequence > record.seal.sequence or entry.at > record.seal.at))
        or not validScore(record, entry, true)
    then
        return false
    end
    if known then
        withdraw(record, known)
    end
    if taken then
        self:displace(record, entry.sequence)
    end
    record.ledger[entry.sequence], record.index[entry.id] = entry, entry.sequence
    if duel then
        record.duels[duel] = entry.sequence
    end
    record.head = math.max(record.head, entry.sequence)
    if entry.actor == self.core.character then
        self:recordReceipt(record, entry.id, "A", entry.at)
    end
    local told = record.personalGains and record.personalGains[entry.target]
    -- A hidden ledger published at the seal repeats gains already whispered.
    if entry.delta > 0 and not (told and told[entry.id]) then
        self:notifyGain(record.event, entry.target, entry.id, entry.delta, entry.at)
    end
    self:storeOutcome(record)
    return true
end

-- Sends an accepted entry to the guild. A full outbox drops nothing: the
-- entry waits in `unsent` and `publishUnsent` sends it when there is room,
-- so many results at the end of a race still reach everybody.
function Service:broadcastEntry(record, entry)
    if
        #(self.transport.outbox.rows or {}) >= Service.publishRoom
        or not self.transport:enqueue(Codec.entry(record.event, entry))
    then
        record.unsent = record.unsent or {}
        record.unsent[entry.sequence] = true
    end
end

function Service:publishUnsent(record)
    local waiting = {}
    for sequence in pairs(record.unsent) do
        waiting[#waiting + 1] = sequence
    end
    table.sort(waiting)
    for index = 1, math.min(#waiting, Service.publishBatch) do
        local entry = record.ledger[waiting[index]]
        if #(self.transport.outbox.rows or {}) >= Service.publishRoom then
            return
        elseif
            entry
            and not record.cancelled
            and not self.transport:enqueue(Codec.entry(record.event, entry))
        then
            return
        end
        record.unsent[waiting[index]] = nil
    end
    if not next(record.unsent) then
        record.unsent = nil
    end
end

-- Catches made before leaving a team race still count for the team, even
-- when they reach the organizer after the departure.
local function departedCatch(record, entry)
    local departed = record.departed and record.departed[entry.target]
    return record.event.teams > 0
        and departed ~= nil
        and departed.team ~= nil
        and (entry.source == "N" or entry.source == "D")
        and entry.observed <= departed.at
end

function Service:commitEntry(record, entry, submitter)
    if record.event.owner ~= self.core.character then
        return false
    end
    local accepted = record.index[entry.id]
    if accepted then
        if record.ledger[accepted].actor ~= submitter then
            return false
        end
    else
        local duel = Model.duelKey(entry.target, entry.opponent)
        -- A departure during the race is final: the member must not send the
        -- same results again until the race is forgotten.
        local departed = record.departed and record.departed[entry.target]
        if
            record.cancelled
            or record.seal
            -- Points out of the rules: a decision by hand (Adjustments.lua),
            -- which earlier versions send as a correction.
            or (entry.source == "C" and not self.adjustments:allows(submitter))
            or record.head >= Model.maximumLedger
            or (duel and record.duels[duel])
            or (
                departed
                and departed.at >= record.event.start
                and not record.players[entry.target]
                and not departedCatch(record, entry)
            )
        then
            if submitter ~= self.core.character then
                self.transport:enqueue({ Codec.action("R", record.event, entry.id) }, submitter)
            end
            return false
        end
        -- The organizer's clock says when a result enters the race, also one
        -- that another manager wrote before (see `rewind`): the one of a member
        -- can be ahead, and nobody takes a result seen after it was recorded.
        entry.at = self.platform:serverTime() or entry.at
        entry.observed = math.min(entry.observed, entry.at)
        local player = record.players[entry.target]
        local opponent = entry.opponent and record.players[entry.opponent]
        if
            entry.opponent
            and (
                not opponent
                or entry.observed < opponent.at
                or (record.event.teams > 0 and player and opponent.team == player.team)
            )
        then
            return false
        end
        if
            (not player and not departedCatch(record, entry))
            or (player and entry.source ~= "C" and entry.observed < player.at)
            or not validScore(record, entry)
        then
            return false
        end
        entry.sequence = record.head + 1
        if not self:mergeEntry(record, entry) then
            return false
        end
        if not record.event.hidden then
            self:broadcastEntry(record, entry)
        elseif entry.target ~= self.core.character and entry.delta > 0 then
            if not self.transport.outbox:enqueue({ Codec.gain(record.event, entry) }, entry.target) then
                record.pendingGains = record.pendingGains or {}
                record.pendingGains[entry.id] = true
            end
        end
    end
    if submitter ~= self.core.character then
        self.transport:enqueue({ Codec.action("A", record.event, entry.id) }, submitter)
    end
    return true
end

--- Records a result of the race by hand. `match` is the battleground it
--- belongs to, in a race that counts them.
function Service:score(record, target, rule, amount, reason, observed, zone, opponent, match)
    local at = self.platform:serverTime()
    if
        not at
        or not record
        or not self:ready()
        or record.cancelled
        or record.seal
        or not self:canRecord(record)
        or (record.departed and record.departed[target] and not record.players[target])
    then
        return "competitionDenied"
    elseif not record.players[target] then
        return "adjustNotEnrolled"
    elseif not addon.CalendarEvent.validText(reason, 1, 120) then
        return "adjustReason"
    end
    local row, me = record.event, self.core.character
    local points = Model.rule(row, rule)
    if not addon.isInteger(amount, 1, 1000) or not points then
        return "competitionInvalidScore"
    end
    local entry = {
        id = self:id(),
        actor = me,
        target = target,
        at = at,
        observed = observed,
        zone = zone,
        rule = rule,
        amount = amount,
        delta = amount * points,
        reason = reason,
        source = "M",
        opponent = opponent,
        match = row.matches and match or nil,
    }
    if not addon.isInteger(entry.observed, 1, at) or not validScore(record, entry) then
        return "competitionInvalidScore"
    end
    -- What the organizer's client would drop without an answer (commitEntry).
    local player, other = record.players[target], opponent and record.players[opponent]
    if entry.observed < math.max(player.at, other and other.at or 0) then
        return "competitionBeforeEnrolment"
    end
    local duel = Model.duelKey(entry.target, entry.opponent)
    if duel and record.duels[duel] then
        return "competitionDuelRecorded"
    end
    if opponent and (not other or (row.teams > 0 and other.team == player.team)) then
        return "competitionInvalidScore"
    end
    if row.owner == me then
        return self:commitEntry(record, entry, me) and "competitionSaved" or "competitionLimit"
    end
    if count(record.pending) >= 64 then
        return "competitionLimit"
    end
    record.pending[entry.id] = { actor = me, frames = Codec.entry(row, entry, true) }
    self.nextRetry = 0
    return "competitionSubmitted"
end

function Service:tracksCreatureDrops()
    local me = self.core.character
    local zone, at
    for _, record in pairs(self:data() or {}) do
        local event = record.event
        local player = record.players[me]
        if event.creatureDrops and player and not record.cancelled and not record.seal then
            if not at then
                zone, at = self:zone(), self.platform:serverTime()
                if not zone or not at then
                    return false
                end
            end
            if
                self:within(event.zone, zone)
                and at >= player.at
                and at >= event.start
                and at < Model.finish(event)
            then
                return true
            end
        end
    end
    return false
end

function Service:nativeID(event, evidence)
    return addon.sha256(event.id .. ":" .. self.core.character .. ":" .. evidence):sub(1, 16)
end

-- Submits one native observation to a single competition: the organizer
-- commits it, a participant queues it for the organizer. `evidence` names the
-- observation, so a repeated callback maps to the same entry and is dropped.
-- `match` is the number of the battleground, in a race that counts them; with
-- rule 0 the entry only says that it was played.
function Service:submitNative(record, rule, amount, at, evidence, creatureDrop, match)
    local row, me = record.event, self.core.character
    local points = match and rule == 0 and 0 or Model.rule(row, rule)
    local id = self:nativeID(row, evidence)
    if not points or record.pending[id] or record.index[id] or (record.receipts and record.receipts[id]) then
        return false
    end
    if row.owner == me then
        return self:commitEntry(record, {
            id = id,
            actor = me,
            target = me,
            observed = at,
            at = at,
            zone = row.zone,
            rule = rule,
            delta = points * amount,
            amount = amount,
            source = creatureDrop and "D" or "N",
            reason = "",
            match = match,
        }, me)
    elseif count(record.pending) < 64 then
        local entry = { id = id, rule = rule, observed = at, amount = amount, match = match }
        entry.source = creatureDrop and "D" or "N"
        record.pending[id] = { actor = me, frames = nativeFrames(row, entry) }
        self.nextRetry = 0
        return true
    end
    return false
end

function Service:nativeScore(kind, item, amount, zone, at, evidence, creatureDrop)
    local me = self.core.character
    if not at or not zone or not self:ready() or not addon.isInteger(amount, 1, 1000) then
        return false
    end
    local accepted = false
    for _, record in pairs(self:data() or {}) do
        local row = record.event
        if
            row.kind == kind
            and Model.rule(row, item)
            and (not creatureDrop or row.creatureDrops)
            and record.players[me]
            and not record.cancelled
            and not record.seal
            and self:within(row.zone, zone)
            and at >= row.start
            and at < Model.finish(row)
        then
            local applied
            if kind <= 2 or row.totals then
                applied = self:addCatch(record, item, amount, at, evidence, creatureDrop)
            else
                applied = self:submitNative(record, item, amount, at, evidence, creatureDrop)
            end
            accepted = accepted or applied
        end
    end
    return accepted
end

-- Fishing, gathering and hunting. A race accepts a limited number of results, and
-- every result costs the organizer two or three messages, so catches are not
-- sent one by one: each client adds them up by item in a run kept per
-- competition and character, and sends the totals now and then. All clients
-- share the race's budget of results in the same way, from the number of
-- participants and the duration, so nobody needs to coordinate. Hunts created
-- by versions up to 3.11 have no `totals` and still take one result per kill.
Service.catchBudget, Service.catchSeconds, Service.catchInterval = 448, 4, 30
Service.recentCatches = 10
Service.retryInterval = 12
-- One spell can kill many creatures at once, and a kill may be told twice.
Service.recentKills = 40

local function catchKinds(run)
    return count(run.items)
end

--- How many results this participant may have sent by `at`. The last totals,
--- sent when the race ends, always keep their place.
function Service:catchAllowance(record, run, at)
    local row = record.event
    local length = row.duration * 60
    local budget = math.min(self.catchBudget, math.floor(length / self.catchSeconds))
    local share = math.floor(budget / math.max(1, count(record.players)))
    local kinds = count(run.kinds)
    if share < 2 * kinds then
        return 0
    end
    local elapsed = math.max(0, math.min(1, (at - row.start) / length))
    return kinds + math.floor((share - 2 * kinds) * elapsed)
end

function Service:addCatch(record, item, amount, at, evidence, creatureDrop)
    local me = self.core.character
    record.catchRuns = record.catchRuns or {}
    local run = record.catchRuns[me]
    if not run then
        run = { items = {}, kinds = {}, recent = {}, sent = {}, used = 0, serial = 0, total = 0 }
        record.catchRuns[me] = run
    end
    for _, seen in ipairs(run.recent) do
        if seen.evidence == evidence then
            return false
        end
    end
    if not self.resumed[run] then
        -- What waited at the last save goes alone, always with the same
        -- identifiers: a crash can bring it back after it was sent.
        self.resumed[run] = true
        self:flushCatches(record, at, true)
    end
    local key = (creatureDrop and "D" or "N") .. item
    local row = run.items[key] or { rule = item, amount = 0, drop = creatureDrop and true or nil }
    row.amount, row.at = row.amount + amount, at
    run.items[key], run.kinds[key] = row, true
    run.total = run.total + 1
    local points = Model.rule(record.event, item) * amount
    table.insert(run.recent, { evidence = evidence, id = "catch" .. run.total, rule = item, points = points })
    if #run.recent > (record.event.kind == 3 and self.recentKills or self.recentCatches) then
        table.remove(run.recent, 1)
    end
    self:flushCatches(record, at)
    return true
end

--- Sends the totals of the open run when the race's budget allows it, or
--- always with `final`.
function Service:flushCatches(record, at, final)
    local run = record.catchRuns and record.catchRuns[self.core.character]
    if not run or not next(run.items) then
        return false
    end
    if
        not final
        and (
            (run.flushed and at - run.flushed < self.catchInterval)
            or run.used + catchKinds(run) > self:catchAllowance(record, run, at)
        )
    then
        return false
    end
    local event, me = record.event, self.core.character
    run.serial = run.serial + 1
    for key, row in pairs(run.items) do
        local chunk = 0
        while row.amount > 0 do
            chunk = chunk + 1
            local amount = math.min(row.amount, 1000)
            -- With the time of the last catch, because a crash takes `serial`
            -- back and other catches follow.
            local evidence = ("catches:%d:%s:%d:%d"):format(run.serial, key, chunk, row.at)
            local id = self:nativeID(event, evidence)
            run.sent[id] = amount * (Model.rule(event, row.rule) or 0)
            if not self:submitNative(record, row.rule, amount, row.at, evidence, row.drop) then
                run.sent[id] = nil
                if event.owner ~= me and count(record.pending) >= 64 then
                    -- No room to wait for the organizer: keep the rest.
                    return false
                end
            end
            row.amount = row.amount - amount
            run.used = run.used + 1
        end
        run.items[key] = nil
    end
    run.flushed = at
    return true
end

--- Points of this character's catches that are not in the standings yet:
--- the open run and the results on their way to the organizer.
function Service:waitingPoints(record)
    local me = self.core.character
    local run = record.catchRuns and record.catchRuns[me]
    if not run then
        return 0
    end
    local told = record.personalGains and record.personalGains[me] or {}
    local total = 0
    for _, row in pairs(run.items) do
        total = total + row.amount * (Model.rule(record.event, row.rule) or 0)
    end
    for id, points in pairs(run.sent) do
        local receipt = record.receipts and record.receipts[id]
        if not record.index[id] and not told[id] and not (receipt and receipt.outcome == "R") then
            total = total + points
        end
    end
    return total
end

function Service:maintainCatches(at)
    local me = self.core.character
    self.catchFinish = nil
    for _, record in pairs(self:data() or {}) do
        local run = record.catchRuns and record.catchRuns[me]
        if run and next(run.items) then
            local finish = Model.finish(record.event)
            if record.cancelled or record.seal then
                run.items = {}
            elseif not self:flushCatches(record, at, at >= finish) and at < finish then
                -- After the end, what is left goes with the ordinary retries.
                self.catchFinish = math.min(self.catchFinish or finish, finish)
            end
        end
    end
end

function Service:lootScore(kind, item, amount, zone, at, evidence, creatureDrop)
    if kind == 1 and not creatureDrop or kind == 2 then
        return self:nativeScore(kind, item, amount, zone, at, evidence, creatureDrop)
    end
end

function Service:hunt(source, creature)
    if source ~= self.core.character or type(creature) ~= "string" or #creature > 64 then
        return
    end
    local npc = tonumber(creature:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-[%x]+$"))
    if npc then
        self:nativeScore(3, npc, 1, self:zone(), self.platform:serverTime(), creature)
    end
end

-- Battleground competitions. Each participant's client adds the Honor,
-- honorable kills and wins it observes inside a battleground to a run kept
-- per competition and character. The run becomes ledger entries when the
-- player leaves the battleground or the competition ends, so one match costs
-- a few ledger entries rather than one per kill.
local battlegroundFields = { "honor", "wins", "kills" }
Service.battlegroundRunLimit = 25000
-- In a race that counts its battlegrounds, a player seen outside for less
-- than this before the match is over is still in the same one.
Service.battlegroundGrace = 20

-- Battleground competitions that `me` joined and that are open at `at`.
function Service:battlegroundRecords(at)
    local me, rows = self.core.character, {}
    if not at or not self:ready() then
        return rows
    end
    for _, record in pairs(self:data() or {}) do
        local row, player = record.event, record.players[me]
        if
            row.kind == Model.battleground
            and player
            and not record.cancelled
            and not record.seal
            and at >= row.start
            and at >= player.at
            and at < Model.limit(row)
        then
            rows[#rows + 1] = record
        end
    end
    return rows
end

--- The open run of this character in a race that counts its battlegrounds,
--- opened on the first look inside one. Nil when the character has played them
--- all or the match was already giving Honor before the race or the enrolment.
function Service:matchRun(record, at)
    local me = self.core.character
    local run = record.honorRuns and record.honorRuns[me]
    if run then
        return run
    end
    local early = self.visitGain
    if
        self:matchesPlayed(record) >= record.event.matches
        or (early and early < math.max(record.event.start, record.players[me].at))
    then
        return nil
    end
    record.honorRuns = record.honorRuns or {}
    run = { first = at, honor = 0, kills = 0, wins = 0, at = {} }
    record.honorRuns[me] = run
    return run
end

local function covers(zone, instance)
    return zone == Model.anyBattleground or zone == instance
end

--- The match ended: leaving now closes its run without waiting.
function Service:battlegroundOver(at)
    for _, record in ipairs(self:battlegroundRecords(at)) do
        local run = record.honorRuns and record.honorRuns[self.core.character]
        if run and record.event.matches then
            run.over = true
        end
    end
end

--- Adds an observation made inside a battleground at server time `at`:
--- `field` is "honor", "kills" or "wins". A win counts once per run.
--- `instance` is the battleground's instance ID, or nil when the client did
--- not report it: a competition limited to one battleground then takes
--- nothing. Returns the number of competitions that took the gain, the number
--- of limited competitions skipped for an unknown instance and the number
--- skipped because the player is in another battleground.
function Service:battlegroundGain(field, amount, at, instance)
    local index = Model.battlegroundRules[field == "wins" and "win" or field == "kills" and "kill" or field]
    if not index or not addon.isInteger(amount, 1, Service.battlegroundRunLimit) then
        return 0, 0, 0
    end
    local me, taken, unknown, elsewhere = self.core.character, 0, 0, 0
    for _, record in ipairs(self:battlegroundRecords(at)) do
        local zone = record.event.zone
        if zone ~= Model.anyBattleground and instance == nil then
            unknown = unknown + 1
        elseif zone ~= Model.anyBattleground and zone ~= instance then
            elsewhere = elsewhere + 1
        elseif Model.rule(record.event, index) then
            local run
            if record.event.matches then
                run = self:matchRun(record, at)
            else
                record.honorRuns = record.honorRuns or {}
                run = record.honorRuns[me] or { first = at, honor = 0, kills = 0, wins = 0, at = {} }
            end
            if run and not (field == "wins" and run.wins > 0) then
                run[field] = math.min(run[field] + amount, Service.battlegroundRunLimit)
                run.at[field] = at
                record.honorRuns[me] = run
                taken = taken + 1
            end
        elseif record.event.matches then
            -- No points for this, but the battleground was played.
            local run = self:matchRun(record, at)
            if run then
                run.active = true
            end
        end
    end
    if not self.visitGain then
        self.visitGain = at
    end
    return taken, unknown, elsewhere
end

--- Turns the character's open run of one competition into ledger entries.
--- Each entry carries at most 1000 units, the wire limit for an amount.
function Service:flushBattleground(record)
    local me = self.core.character
    local run = record.honorRuns and record.honorRuns[me]
    if not run then
        return false
    end
    record.honorRuns[me] = nil
    if not next(record.honorRuns) then
        record.honorRuns = nil
    end
    local submitted, match = false, nil
    if record.event.matches then
        -- A battleground left without any Honor before its end does not count:
        -- it never started, or the player only looked in.
        local scored = run.active or run.honor > 0 or run.kills > 0 or run.wins > 0
        match = self:matchesPlayed(record) + 1
        if not (scored or run.over) or match > record.event.matches then
            return false
        end
        record.matchesPlayed = record.matchesPlayed or {}
        record.matchesPlayed[me] = match
    end
    for rule, field in ipairs(battlegroundFields) do
        local total, observed = run[field], run.at[field]
        local chunk = 0
        while addon.isInteger(total, 1, Service.battlegroundRunLimit) and observed do
            chunk = chunk + 1
            local amount = math.min(total, 1000)
            local evidence = ("battleground:%d:%d:%d"):format(run.first, rule, chunk)
            submitted = self:submitNative(record, rule, amount, observed, evidence, nil, match) or submitted
            total = total - amount
        end
    end
    if match and not submitted then
        local evidence = ("battleground:%d:played"):format(run.first)
        submitted = self:submitNative(record, 0, 0, run.first, evidence, nil, match)
    end
    return submitted
end

-- Whether the run of a race that counts its battlegrounds is still the match
-- the player is in. `entered` is true after a loading screen that is not a
-- login or a reload: after the end of a match it leads to another place.
local function sameMatch(run, at, inside, entered)
    if run.over then
        return inside and not entered
    end
    if run.outside and at - run.outside >= Service.battlegroundGrace then
        return false
    end
    run.outside = not inside and (run.outside or at) or nil
    return true
end

--- Closes the runs that can no longer grow: every run once the player is
--- outside a battleground, and the run of a competition that has ended. A
--- race that counts its battlegrounds opens a run for the one the player is in.
function Service:maintainBattleground(at, inside, instance, entered)
    local me = self.core.character
    if not at or not self:ready() then
        return
    end
    if not inside or entered then
        self.visitGain = nil
    end
    for _, record in pairs(self:data() or {}) do
        local run = record.honorRuns and record.honorRuns[me]
        local open = inside
        if run and record.event.matches then
            open = (instance == nil or run.instance == nil or run.instance == instance)
                and sameMatch(run, at, inside, entered)
        end
        if run and (not open or at >= Model.limit(record.event) or record.cancelled or record.seal) then
            if record.cancelled or record.seal then
                record.honorRuns[me] = nil
            else
                self:flushBattleground(record)
            end
        end
    end
    if inside then
        for _, record in ipairs(self:battlegroundRecords(at)) do
            if record.event.matches and covers(record.event.zone, instance) then
                local run = self:matchRun(record, at)
                if run then
                    run.instance = run.instance or instance
                end
            end
        end
    end
end

function Service:voidOutcome(record)
    local key = Model.key(record.event)
    local results = self.core.guild.competitionResults
    local result = results and results[key]
    record.seal, record.sealedPlayers = nil, nil
    if result then
        results[key] = nil
        self.history = nil
        addon.Finalizations.competitionVoided(self.core, result, record.cancelled)
        addon.AwardLog.touch(self.core)
    end
end

local function samePointRows(a, b)
    if type(a) ~= "table" or count(a) ~= count(b) then
        return false
    end
    for id, row in pairs(b) do
        local previous = a[id]
        if type(previous) ~= "table" or count(previous) ~= count(row) then
            return false
        end
        for field, value in pairs(row) do
            if previous[field] ~= value then
                return false
            end
        end
    end
    return true
end

function Service:persistPointEvidence(record)
    local event, seal = record.event, record.seal
    local int, max = addon.isInteger, 4294967295
    if
        not seal
        or record.cancelled
        or not self:canSeeScores(record)
        or seal.owner ~= event.owner
        or seal.id ~= event.id
        or not int(seal.at, Model.finish(event), max)
        or not int(seal.sequence, 0, Model.maximumLedger)
        or record.head ~= seal.sequence
        or count(record.ledger) ~= seal.sequence
        or count(record.players) ~= seal.players
        or Model.rosterDigest(record.players) ~= seal.roster
    then
        return nil
    end

    local key, rows = Model.key(event), {}
    for sequence = 1, seal.sequence do
        local entry = record.ledger[sequence]
        if
            type(entry) ~= "table"
            or entry.sequence ~= sequence
            or not addon.isHex(entry.id, 16)
            or record.index[entry.id] ~= sequence
            or rows[entry.id]
            or not addon.isGUID(entry.actor)
            or not addon.isGUID(entry.target)
            or (entry.opponent and not addon.isGUID(entry.opponent))
            or not int(entry.at, 1, seal.at)
            or not int(entry.observed, 1, entry.at)
            or not int(entry.zone, 0, max)
            or not int(entry.rule, 0, max)
            or not int(entry.amount, 0, 1000)
            or not int(entry.delta, -1000000, 1000000)
            or (entry.source ~= "N" and entry.source ~= "D" and entry.source ~= "M" and entry.source ~= "C")
            or not addon.CalendarEvent.validText(
                entry.reason,
                (entry.source == "N" or entry.source == "D") and 0 or 1,
                120
            )
            or not validScore(record, entry, true)
        then
            return nil
        end
        -- Who is out of the race when it closes keeps nothing of it.
        rows[entry.id] = record.players[entry.target]
                and {
                    eventKey = key,
                    id = entry.id,
                    sequence = sequence,
                    actor = entry.actor,
                    target = entry.target,
                    rule = entry.rule,
                    amount = entry.amount,
                    revision = 1,
                    delta = entry.delta,
                    originalDelta = entry.delta,
                    source = entry.source,
                    zone = entry.zone,
                    observed = entry.observed,
                    at = entry.at,
                    reason = entry.reason,
                    opponent = entry.opponent,
                    match = entry.match,
                }
            or nil
    end

    -- A sealed hidden competition is public (owner, 2026-12-22). The
    -- organizer-only `privatePointLedger` holds only hidden outcomes of earlier versions.
    local guild = self.core.guild
    local ledger = guild.pointLedger
    if ledger == nil then
        guild.pointTotals = nil
        guild.pointLedger = { [key] = rows }
    elseif type(ledger) ~= "table" then
        return false
    elseif ledger[key] ~= nil then
        return samePointRows(ledger[key], rows)
    else
        guild.pointTotals = nil
        ledger[key] = rows
    end
    return true
end

-- Joins the results of the game of a race that is no longer here: one row for
-- each member, rule and battleground, with their sums and how many there are.
-- The totals, their changes and the award log need nothing else.
function Service:compactPoints(key)
    local guild = self.core.guild
    local rows = (guild.pointLedger or {})[key]
    local history = (guild.pointRevisions or {})[key] or {}
    local current, groups = history[#history], {}
    for _, entry in pairs(rows or {}) do
        if entry.source == "N" or entry.source == "D" then
            local name = table.concat({ entry.target, entry.source, entry.rule, entry.match or 0 }, "|")
            groups[name] = groups[name] or {}
            table.insert(groups[name], entry)
        end
    end
    for _, group in pairs(groups) do
        table.sort(group, function(a, b)
            return a.sequence < b.sequence
        end)
        local first, sums = group[1], { count = 0, amount = 0, delta = 0, originalDelta = 0 }
        local worth = 0
        for _, entry in ipairs(group) do
            worth = worth + (current and current.deltas[entry.id] or entry.originalDelta)
            sums.count = sums.count + (entry.count or 1)
            for _, field in ipairs({ "amount", "delta", "originalDelta" }) do
                sums[field] = sums[field] + entry[field]
            end
            if entry ~= first then
                rows[entry.id] = nil
                if current then
                    current.deltas[entry.id] = nil
                end
            end
        end
        if #group > 1 then
            for field, sum in pairs(sums) do
                first[field] = sum
            end
            if current then
                current.deltas[first.id] = worth
            end
        end
    end
    -- Only the last change says what the results are worth.
    for index = 1, #history - 1 do
        history[index].deltas = nil
    end
end

function Service:pointRepriceOptions(key)
    if not self:ready() then
        return nil
    end

    local guild, me = self.core.guild, self.core.character
    local result = (guild.competitionResults or {})[key]
    local rows = (guild.pointLedger or {})[key]

    if not result or result.hidden ~= false or type(rows) ~= "table" or not self:managesRaces(me) then
        return nil
    end

    local rules = {}

    for _, entry in pairs(rows) do
        if entry.source ~= "C" and not (entry.match and entry.rule == 0) then
            if
                not addon.isInteger(entry.amount, 1, 1000 * (entry.count or 1))
                or not addon.isInteger(entry.rule, 1, 4294967295)
            then
                return nil
            end

            local points = entry.originalDelta / entry.amount

            if
                not addon.isInteger(points, 1, Model.maximumRulePoints)
                or (rules[entry.rule] and rules[entry.rule] ~= points)
            then
                return nil
            end

            rules[entry.rule] = points
        end
    end

    local history = (guild.pointRevisions or {})[key] or {}
    local revision = 1

    for _, change in ipairs(history) do
        if
            change.revision ~= revision + 1
            or not rules[change.rule]
            or not addon.isInteger(change.points, 1, Model.maximumRulePoints)
        then
            return nil
        end

        rules[change.rule] = change.points
        revision = change.revision
    end

    local options = {}

    for rule, points in pairs(rules) do
        options[#options + 1] = {
            rule = rule,
            points = points,
        }
    end

    table.sort(options, function(a, b)
        return a.rule < b.rule
    end)

    if #options == 0 then
        return nil
    end

    return options, revision
end

function Service:pointHistoryAvailable()
    if not self:ready() then
        return false
    end

    local guild = self.core.guild
    local ledger = guild.pointLedger

    if type(ledger) ~= "table" then
        return false
    end

    local available = false

    for key, result in pairs(guild.competitionResults or {}) do
        if result.hidden ~= true then
            if type(ledger[key]) ~= "table" then
                return false
            end
            if result.hidden == false then
                available = true
            end
        end
    end

    return available
end

function Service:repricePoints(key, rule, points, revision)
    if
        not self:ready()
        or not addon.isInteger(rule, 1, 4294967295)
        or not addon.isInteger(points, 1, Model.maximumRulePoints)
        or not addon.isInteger(revision, 2, 4294967295)
    then
        return false
    end

    local guild, me = self.core.guild, self.core.character
    local result = (guild.competitionResults or {})[key]
    local rows = (guild.pointLedger or {})[key]

    if not result or result.hidden ~= false or not rows or not self:managesRaces(me) then
        return false
    end

    local revisions = guild.pointRevisions or {}
    local history = revisions[key] or {}
    local previous = history[#history]
    local current = previous and previous.revision or 1

    if revision == current and previous then
        return previous.rule == rule and previous.points == points and previous.actor == me
    end

    if revision ~= current + 1 then
        return false
    end

    local at = self.platform:serverTime()
    if not at then
        return false
    end

    local deltas, matched = {}, false

    for id, entry in pairs(rows) do
        if entry.source ~= "C" and entry.rule == rule then
            deltas[id] = entry.amount * points
            matched = true
        elseif entry.source == "C" then
            deltas[id] = entry.originalDelta
        elseif previous then
            deltas[id] = previous.deltas[id]
        else
            deltas[id] = entry.originalDelta
        end
    end

    if not matched then
        return false
    end

    local change = {
        eventKey = key,
        revision = revision,
        actor = me,
        at = at,
        rule = rule,
        points = points,
        deltas = deltas,
    }

    guild.pointTotals = nil
    history[#history + 1] = change
    revisions[key] = history
    guild.pointRevisions = revisions
    addon.AwardLog.touch(self.core)

    return true
end

function Service:pointTotal(target)
    if not self:ready() or not addon.isGUID(target) then
        return nil
    end

    local guild = self.core.guild

    if type(guild.pointTotals) ~= "table" then
        local totals = {}

        for key, rows in pairs(guild.pointLedger or {}) do
            local result = (guild.competitionResults or {})[key]

            if result and result.hidden == false then
                local history = (guild.pointRevisions or {})[key]
                local current = history and history[#history]

                local points = Model.tally(result, rows, function(id, entry)
                    return current and current.deltas[id] or entry.originalDelta
                end)

                for guid, own in pairs(points) do
                    totals[guid] = (totals[guid] or 0) + own
                end
            end
        end
        for _, row in pairs(guild.adjustments or {}) do
            local result = row.kind == "C" and (guild.competitionResults or {})[row.key]
            if result and result.hidden == false and addon.Adjustments.counts(result, row) then
                totals[row.target] = (totals[row.target] or 0) + row.points
            end
        end

        guild.pointTotals = totals
    end

    return guild.pointTotals[target] or 0
end

function Service:storeOutcome(record)
    local seal = record.seal
    if
        not seal
        or record.cancelled
        or not self:canSeeScores(record)
        or count(record.players) ~= seal.players
        or count(record.ledger) ~= seal.sequence
        or Model.rosterDigest(record.players) ~= seal.roster
    then
        return nil
    end
    -- Points decided just before the closing can arrive after it, and leave no
    -- tie to break.
    local winners = Model.winners(record, seal.winner) or (record.adjusted and Model.winners(record))
    if not winners then
        return nil
    end
    local key = Model.key(record.event)
    local guild = self.core.guild
    guild.competitionResults = guild.competitionResults or {}
    local result = guild.competitionResults[key]
    if not result then
        local participants, attended = {}, {}
        for _, entry in pairs(record.ledger) do
            if entry.source == "N" or entry.source == "D" or entry.source == "M" then
                attended[entry.target] = true
                if entry.opponent then
                    attended[entry.opponent] = true
                end
            end
        end
        for guid, player in pairs(record.players) do
            local subject = record.event.teams > 0 and player.team or guid
            participants[guid] =
                { won = winners[subject] == true, team = player.team, attended = attended[guid] == true }
        end
        result = { id = key, kind = "competition", at = seal.at, participants = participants }
        guild.competitionResults[key] = result
        self.core:notify("noticeCompetitionResult", false, record.event.title, key, "competitions")
    end
    if result.owner == nil then
        local row = record.event
        result.owner, result.title, result.competitionKind = row.owner, row.title, row.kind
        -- Every new outcome is public: a hidden competition's standings
        -- become public at the seal (owner, 2026-12-22). `hidden == true`
        -- marks only organizer-only outcomes kept from earlier versions.
        result.teams, result.hidden = row.teams, false
        self.history = nil
    end
    -- How the battlegrounds make the score, for the points of the guild.
    result.matches, result.scoring = record.event.matches, record.event.scoring
    -- Scaglie: the prizes and the prize standings from the sealed roster and
    -- ledger. The places themselves come from the ledger, which breaks ties
    -- with the Scaglie held before the race.
    if result.prizes == nil and record.event.prizes then
        result.prizes = record.event.prizes
        result.standings = addon.Scaglie.competitionStandings(record)
        addon.Scaglie.notify(self.core)
    end
    if result.hidden == false and not result.tournamentScores then
        result.start = record.event.start
        result.tournamentScores = addon.TournamentModel.scoreTotals(record)
        result.tournamentPlaces = addon.TournamentModel.teamPlaces(record)
    end
    addon.Finalizations.competition(self.core, result)
    for _, entry in pairs(record.ledger) do
        if entry.source == "C" then
            addon.Finalizations.correction(self.core, result, entry)
        end
    end
    addon.AwardLog.touch(self.core)
    local ok, persisted = pcall(self.persistPointEvidence, self, record)
    if not ok then
        return result, false
    end
    return result, persisted
end

--- The outcome again, with points decided before the closing that arrived
--- after it.
function Service:restoreOutcome(record)
    local result = (self.core.guild.competitionResults or {})[Model.key(record.event)]
    if not result then
        self:storeOutcome(record)
        return
    end
    if result.hidden ~= false or type(result.participants) ~= "table" then
        return
    end
    local winners = Model.winners(record, record.seal.winner) or Model.winners(record) or {}
    for guid, row in pairs(result.participants) do
        row.won = winners[record.event.teams > 0 and row.team or guid] == true
    end
    result.prizes, result.standings = nil, nil
    result.tournamentScores, result.tournamentPlaces = nil, nil
    self:storeOutcome(record)
end

--- The standings as shown: the places of the race, with the points given or
--- taken after the closing in the totals.
function Service.standings(_, record, individual)
    local board, later = Model.board(record, individual), record.adjustedLater
    if later then
        local teamMode = record.event.teams > 0 and not individual
        for _, row in ipairs(board) do
            for guid, points in pairs(later) do
                local player = record.players[guid]
                if row.key == guid or (teamMode and player and player.team == row.key) then
                    row.total = row.total + points
                end
            end
        end
    end
    return board
end

function Service:finalize(record, winner, reason)
    local at = self.platform:serverTime()
    if
        not at
        or not record
        or not self:ready()
        or record.cancelled
        or record.seal
        or at < Model.finish(record.event)
        or not next(record.players)
    then
        return "competitionDenied"
    end
    if not Model.settled(record, at) then
        return "competitionReconciling"
    end
    if not self:canSeal(record, self.core.character, at) then
        return "competitionDenied"
    end
    self:flushCatches(record, at, true)
    -- Another member seals only a ledger it holds without gaps, so every
    -- client can rebuild the same outcome from it.
    if record.event.owner ~= self.core.character and count(record.ledger) ~= record.head then
        return "competitionLedgerIncomplete"
    end
    local row = record.event
    if
        not Model.winners(record, winner) or not addon.CalendarEvent.validText(reason, winner and 1 or 0, 120)
    then
        return "competitionInvalidTie"
    end
    local seal = {
        packet = "F",
        owner = row.owner,
        id = row.id,
        sequence = record.head,
        players = count(record.players),
        winner = winner,
        reason = reason,
        at = at,
        roster = Model.rosterDigest(record.players),
    }
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    if self:acceptSnapshot(seal, self.core.character, at, "GUILD") then
        self.transport:enqueue(Codec.final(row, seal))
        for sequence = (record.short or seal.sequence) + 1, seal.sequence do
            record.unsent = record.unsent or {}
            record.unsent[sequence] = true
        end
        record.short = nil
        if row.hidden and seal.sequence > 0 then
            record.publishing = 1
            self:publishLedger(record)
        end
        if addon.DebugLog then
            addon.DebugLog.event("competition_finalized")
        end
        return "competitionFinalized"
    end
    return "competitionDenied"
end

-- After sealing a hidden competition the organizer broadcasts its ledger,
-- the same entries a public competition sends during the race, a few at a
-- time so the durable outbox keeps room for other records. `publishing` is
-- the next sequence to send and survives a reload.
Service.publishBatch, Service.publishRoom = 24, 64

function Service:publishLedger(record)
    local seal, sequence = record.seal, record.publishing
    if not sequence or not seal or record.cancelled or record.event.owner ~= self.core.character then
        record.publishing = nil
        return
    end
    local outbox, sent = self.transport.outbox, 0
    -- Nobody takes these results before the seal, which goes again after a
    -- while when it does not leave.
    local final = Codec.final(record.event, seal)[1]
    for _, row in ipairs(outbox.rows or {}) do
        if row.packets[1] == final then
            self.nextRetry = (self.platform:time() or 0) + 1
            return
        end
    end
    while sequence <= seal.sequence and sent < Service.publishBatch do
        local entry = record.ledger[sequence]
        if entry then
            if
                #(outbox.rows or {}) >= Service.publishRoom
                or not self.transport:enqueue(Codec.entry(record.event, entry))
            then
                break
            end
            sent = sent + 1
        end
        sequence = sequence + 1
    end
    record.publishing = sequence <= seal.sequence and sequence or nil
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

function Service:archives()
    local results = self.core.guild and self.core.guild.competitionResults
    if not self:ready() or type(results) ~= "table" then
        return {}
    end
    if self.history then
        return self.history
    end
    local rows = {}
    for key, result in pairs(results) do
        local owner = result.owner or key:match("^(Player%-%d+%-%x+):")
        local record = (self:data() or {})[key]
        local event = record and record.event
        local hidden = result.hidden
        if hidden == nil and event then
            hidden = event.hidden
        end
        if hidden == false or owner == self.core.character then
            rows[#rows + 1] = {
                key = key,
                result = result,
                title = result.title or (event and event.title),
                competitionKind = result.competitionKind or (event and event.kind),
                teams = result.teams or (event and event.teams) or 0,
            }
        end
    end
    table.sort(rows, function(a, b)
        return a.result.at > b.result.at or (a.result.at == b.result.at and a.key < b.key)
    end)
    self.history = rows
    return rows
end

function Service:touchArchive()
    local now = self.platform:time()
    if
        now
        and now >= self.nextArchiveProbe
        and self:ready()
        and self.transport:enqueue({ "Y" }, nil, false)
    then
        self.nextArchiveProbe = now + 15
    end
end

function Service:recoverArchive(recipient, now, at)
    if now < self.nextArchiveReply or #self.transport.queue >= 12 then
        return false
    end
    self.nextArchiveReply = now + 5
    local results = {}
    for _, item in ipairs(self:archives()) do
        local result = item.result
        if
            result.owner == self.core.character
            and result.hidden == false
            and (not self:get(item.key) or result.at < at - Model.retention)
        then
            results[#results + 1] = result
        end
    end
    local cursor = self.archiveCursor[recipient] or 1
    local index = math.min(cursor, math.max(1, #results))
    for current = index, math.min(index + 3, #results) do
        if not self.transport:enqueue(Codec.archive(results[current]), recipient) then
            return
        end
    end
    self.archiveCursor[recipient] = index + 4 <= #results and index + 4 or nil
end

function Service:calendarRows(first, finish)
    local result = self:list(first, finish)
    for _, entry in ipairs(result) do
        local record = entry.record
        local row = record.event
        entry.competition = true
        entry.record =
            { current = { start = row.start, title = row.title, cancelled = record.cancelled ~= nil } }
    end
    return result
end

-- Sends who left with the team that keeps their points, then who takes part.
function Service:recoverRoster(record, recipient, held)
    local row = record.event
    for target, departed in pairs(record.departed or {}) do
        local text = ("%s|%d|%d"):format(target, departed.at, departed.revision)
        if not record.seal and not held then
            -- Versions up to 3.42 read only this form.
            self.transport:enqueue({ Codec.action("Q", row, text) }, recipient)
        end
        self.transport:enqueue({ Codec.action("Q", row, text .. "|" .. (departed.team or 0)) }, recipient)
    end
    if held and held.roster == Model.rosterDigest(record.players) then
        return
    end
    for target, player in pairs(record.players) do
        self.transport:enqueue({
            Codec.action("P", row, ("%s|%d|%d|%d"):format(target, player.team, player.at, player.revision)),
        }, recipient)
    end
end

local function lacks(held, sequence)
    if not held or sequence > held.head then
        return true
    end
    for _, hole in ipairs(held.holes) do
        if sequence >= hole.first and sequence <= hole.last then
            return true
        end
    end
    return false
end

-- The results of a race already on their way to the whole guild or to
-- `recipient`, by their number.
local function leaving(transport, row, recipient)
    local race, result = row.owner .. "|" .. row.id, {}
    local function read(rows, target)
        for _, waiting in ipairs(rows or {}) do
            if waiting.recipient == target then
                local key, sequence = waiting.packets[1]:match("^D|%x+|1|%d+|L|([^|]+|%x+)|(%d+)|")
                if key == race then
                    result[tonumber(sequence)] = true
                end
            end
        end
    end
    read(transport.outbox.rows)
    read(transport.queue, recipient)
    return result
end

-- The public results a member does not have: those of a hidden race only once
-- sealed. What is about to leave is not one of them, so this is asked when the
-- question arrives and not when it is answered.
function Service:missing(record, held, since, recipient)
    local row, sequences = record.event, {}
    if row.hidden and not record.seal then
        return sequences
    end
    local sent = leaving(self.transport, row, recipient)
    for sequence = 1, record.head do
        local entry = record.ledger[sequence]
        if
            entry
            -- The results of a hidden race are told after its seal.
            and (row.hidden and record.seal.at or entry.at) <= (since or math.huge)
            and lacks(held, sequence)
            and not (record.unsent and record.unsent[sequence])
            and not (record.publishing and sequence >= record.publishing)
            and not sent[sequence]
        then
            sequences[#sequences + 1] = sequence
        end
    end
    return sequences
end

-- Sends the results a member asked for, after the last one it was told, until
-- `full` batches wait in the queue. Returns false when some are left.
function Service:recoverLedger(record, recipient, key, sequences, full)
    local cursorKey = recipient .. ":" .. key
    local sent = self.recoveryCursor[cursorKey] or 0
    for _, sequence in ipairs(sequences or self:missing(record, nil, nil, recipient)) do
        local entry = sequence > sent and record.ledger[sequence]
        if entry then
            if
                #self.transport.queue >= (full or queueLimit)
                or not self.transport:enqueue(Codec.entry(record.event, entry), recipient)
            then
                return false
            end
            self.recoveryCursor[cursorKey] = sequence
        end
    end
    self.recoveryCursor[cursorKey] = nil
    return true
end

-- Whether this client tells the race with its results: its organizer, or the
-- manager who sealed it, since the organizer may be gone.
function Service:answersFor(record)
    local me = self.core.character
    return record.event.owner == me or (record.seal ~= nil and record.seal.actor == me)
end

-- What a member has of a race. On the guild channel it comes before its
-- greeting, and is kept in memory until that is answered. The organizer says
-- it of its own race, also to one member alone: see `recoverRace`.
function Service:hearHolding(row, actor, channel)
    local key = Model.key(row)
    local record = self:ready() and self:get(key)
    if not record then
        return false
    end
    local answers = self:answersFor(record)
    if channel == "GUILD" and (answers or record.event.owner == actor or record.editor) then
        self.holds[actor] = self.holds[actor] or {}
        self.holds[actor][key] = row
        row.missing = answers and self:missing(record, row, nil, actor)
    end
    if actor == row.owner and actor ~= self.core.character then
        self:rewind(record, row)
    end
    return true
end

-- An answer goes out a little at a time, so that who asks next does not wait
-- for the whole of it: this many batches, then the rest once only a few wait.
Service.replyBatch, Service.replyRoom = 24, 12
-- An older version does not say what it has and gets everything: this many for
-- each question, and the next one goes on from there.
Service.replyLimit = 120

-- Tells what comes before the results of a race: what it is, its seal, who
-- left and who takes part.
function Service:recoverRace(key, record, recipient, since)
    local row, seal, me = record.event, record.seal, self.core.character
    local held = (self.holds[recipient] or {})[key]
    local function tell(packets)
        self.transport:enqueue(packets, recipient)
    end
    local cancelled = record.cancelled and record.cancelled.actor == me
    if cancelled then
        tell({ Codec.action("X", row, record.cancelled.at) })
    end
    local revised = not held or held.edited ~= (row.edited or 0)
    local behind = held and row.owner == recipient and held.edited < (row.edited or 0)
    if (record.editor or behind) and row.owner ~= me and self:managesRaces(me) and revised then
        tell(Codec.revision(row))
    end
    if row.created <= since and self:answersFor(record) then
        if row.owner == me then
            if not held then
                tell(Codec.event(row))
            end
            if (row.revision or 0) > 0 and revised then
                tell(Codec.revision(row))
            end
        end
        -- Nobody takes more of a race it knows cancelled, and who already has
        -- the outcome of this seal needs nothing.
        if cancelled then
            return
        elseif held and seal and held.sealed == seal.at then
            held.missing = {}
            return
        end
        if held then
            self.recoveryCursor[recipient .. ":" .. key] = nil
            -- The results of before a crash of this client: all again.
            if held.sum ~= ledgerSum(record, held) then
                self.holds[recipient][key], held = nil, nil
                if row.owner == me and not row.hidden then
                    tell({ Codec.holding(row, self:holding(key, record)) })
                end
            end
        end
        if seal then
            tell(Codec.final(row, seal))
        end
        self:recoverRoster(record, recipient, held)
    elseif row.created <= since and record.players[me] and not seal then
        local player = record.players[me]
        tell({ Codec.action("J", row, ("%d|%d|%d"):format(player.team, player.at, player.revision)) })
    elseif record.departed and record.departed[me] and not seal then
        local departed = record.departed[me]
        tell({ Codec.action("Q", row, ("%s|%d|%d"):format(me, departed.at, departed.revision)) })
    end
end

-- Goes on with an answer, each race once: the latest first, for who has only
-- just installed the addon. Returns whether all of it was told.
function Service:reply(answer, recipient, at)
    local queue = self.transport.queue
    local full = math.min(#queue + Service.replyBatch, queueLimit)
    local entries = self:list(math.max(0, at - Model.retention - 86400), at + Model.horizon + 1)
    local first = #entries
    for index, entry in ipairs(entries) do
        first = entry.key == answer.key and index or first
    end
    for offset = 0, #entries - 1 do
        local entry = entries[(first - offset - 1) % #entries + 1]
        local key, record = entry.key, entry.record
        if not answer.told[key] then
            if answer.begun ~= key then
                answer.key, answer.begun = key, nil
                -- Who takes part goes all together.
                local people = count(record.players) + 2 * count(record.departed or {})
                if #queue >= full or (#queue > 0 and #queue + people + 6 > queueLimit) then
                    return false
                end
                self:recoverRace(key, record, recipient, answer.since)
                answer.begun = key
            end
            if record.event.created <= answer.since and not record.cancelled and self:answersFor(record) then
                local held = (self.holds[recipient] or {})[key]
                local sequences = held and held.missing or self:missing(record, held, answer.since, recipient)
                if not self:recoverLedger(record, recipient, key, sequences, full) then
                    return false
                end
            end
            answer.told[key] = true
        end
    end
    return true
end

--- Answers who has just come back, or opened the page. Returns false when it
--- must be called again later: see ReplyTurns. `since` is when the member
--- asked: what was told to the guild after that was heard.
function Service:recover(recipient, now, at, since)
    if not self:ready() then
        return
    end
    since = since or at
    -- First, so that what the member still holds is not sent back.
    self.removals:recover(recipient, now)
    self.adjustments:recover(recipient, now)
    -- An organizer whose addon has just started gets the waiting results soon.
    for _, record in pairs(self:data() or {}) do
        if record.event.owner == recipient then
            for _, pending in pairs(record.pending) do
                pending.tries = nil
            end
        end
    end
    local queue, answer = self.transport.queue, self.answers[recipient]
    local going = answer and answer.since == since
    -- An answer that did not fit goes on once the queue is nearly empty.
    if now < self.nextReply or (going and #queue > Service.replyRoom) then
        return false
    end
    if not going then
        -- A new question starts from where the last answer stopped.
        answer = { since = since, told = {}, key = answer and answer.key, left = Service.replyLimit }
        self.answers[recipient] = answer
    end
    local before = #queue
    local finished = self:reply(answer, recipient, at)
    -- Whoever asks next waits for what was just told to leave.
    self.nextReply = now + math.min(6, (#queue - before) / 2)
    if finished then
        self.answers[recipient], self.holds[recipient] = nil, nil
        return
    end
    if not self.core.release:runs(recipient, Codec.holdingSince) then
        answer.left = answer.left - (#queue - before)
        if answer.left <= 0 then
            return
        end
    end
    return false
end

-- Seconds before a result without an answer is sent again: the first tries are
-- close, then they slow down for an organizer whose addon does not answer.
local function retryDelay(tries)
    return math.min(120, 12 * 2 ^ math.max(0, (tries or 0) - 5))
end

function Service:retryPending(at)
    -- Also while many answers wait in the queue: the outbox has its own turn.
    for _, record in pairs(self:data() or {}) do
        if record.publishing then
            self:publishLedger(record)
        end
        if record.unsent then
            self:publishUnsent(record)
        end
    end
    if #self.transport.queue >= 20 then
        return
    end
    local work, me = {}, self.core.character
    local queuedGains = 0
    for _, record in pairs(self:data() or {}) do
        if record.event.owner == me and record.pendingGains then
            for id in pairs(record.pendingGains) do
                if queuedGains >= 6 then
                    break
                end
                local entry = record.ledger[record.index[id]]
                if not entry or not self.core.roster.members[entry.target] then
                    record.pendingGains[id] = nil
                elseif self.transport.outbox:enqueue({ Codec.gain(record.event, entry) }, entry.target) then
                    record.pendingGains[id] = nil
                    queuedGains = queuedGains + 1
                else
                    queuedGains = 6
                end
            end
        end
        local organizer = self.core.roster.members[record.event.owner]
        if organizer and organizer.presence ~= "memberStatusOffline" then
            for id, pending in pairs(record.pending) do
                if
                    pending.actor == me
                    and (not pending.lastTry or at - pending.lastTry >= retryDelay(pending.tries))
                then
                    work[#work + 1] = { id = id, owner = record.event.owner, pending = pending }
                end
            end
        end
    end
    table.sort(work, function(a, b)
        local left, right = a.pending.lastTry or 0, b.pending.lastTry or 0
        return left < right or (left == right and a.id < b.id)
    end)
    for index = 1, math.min(#work, 12) do
        local row = work[index]
        if self.transport:enqueue(row.pending.frames, row.owner) then
            row.pending.lastTry, row.pending.tries = at, (row.pending.tries or 0) + 1
        end
    end
end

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
