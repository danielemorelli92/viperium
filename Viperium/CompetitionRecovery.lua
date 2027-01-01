local _, addon = ...
-- What a member missed: each client says what it has of every race, and the
-- organizer, or who sealed the race, answers with the rest a little at a time.
local Model, Codec = addon.CompetitionModel, addon.CompetitionWire
local Service, count = addon.Competitions, addon.count

-- Batches that may wait in the queue of the answers: see RecordTransport.
local queueLimit = 120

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
    if login then
        self.removals:repeatOwn(self.platform:serverTime() or 0)
    end
    self.nextProbe = now + 45 + self.platform.jitter()
    return true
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

-- A race closed now of which this client has never heard: its organizer was away
-- whenever this member was here. The closing gives Scaglie, so it is asked for
-- without waiting for somebody to open the page, once for each race.
function Service:askUnknown(key)
    local now = self.platform:time()
    if now and not self.asked[key] then
        self.asked[key] = { tries = 1, at = now + 1800 }
        -- What is on its way may still tell it, and the others ask at other times.
        self.unknownAt = now + 10 + 5 * self.platform.jitter()
    end
end

function Service:askMissing(at, now)
    if now < self.nextProbe then
        return
    end
    if self.unknownAt and now >= self.unknownAt and self:touch() then
        self.unknownAt = nil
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

-- Only the organizer adds results: when it does not have one that it dated
-- before `held`, its game crashed and lost the last ones. Its ledger rules
-- for everybody. `other` when it was said to this client alone, because what
-- is here is not the same (see `recoverRace`): all of it comes again.
function Service:rewind(record, held, other)
    -- Nil when some of those results are not here.
    local prefix = ledgerSum(record, { head = held.head, holes = {} })
    other = other and prefix ~= held.sum
    if other and record.seal and record.seal.at == held.sealed then
        self:reopen(record)
    end
    if record.seal or record.event.hidden or (record.head < held.head and not other) then
        return
    end
    local first, lost = held.head + 1, false
    if prefix ~= held.sum and (prefix or other) then
        first = 1
    end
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

-- Whether this client tells the race with its results: its organizer, or the
-- manager who sealed it, since the organizer may be gone. A seal is of who tells
-- it: an organizer with another roster or other results, who cannot make its
-- outcome, leaves it to who made it.
function Service:answersFor(record)
    local me, seal = self.core.character, record.seal
    if not seal or seal.actor == me then
        return record.event.owner == me or seal ~= nil
    end
    return record.event.owner == me
        and (self.core.guild.competitionResults or {})[Model.key(record.event)] ~= nil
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

-- Whether the ledger that `actor` told of takes the place of the one here. The
-- organizer's always does. Who sealed the race for an organizer who is away
-- says it to one member alone (`other`), and never with fewer results.
function Service:rules(record, held, actor, other)
    local owner, me = record.event.owner, self.core.character
    if owner == me then
        return false
    elseif actor == owner then
        return true
    end
    local organizer = self.core.roster.members[owner]
    return other
        and (not organizer or addon.RosterReader.away(organizer))
        and held.sealed > 0
        and held.head >= record.head
        and self:managesRaces(actor)
end

-- An edit that `actor` made, and does not have any more, was lost in a crash
-- of its game. A manager who has it gives it back to the organizer (see
-- `recoverRace`); for the other members the race is again as the organizer
-- says: see `revise`.
function Service:hearVersion(record, held, actor)
    local edited = record.event.edited or 0
    if actor ~= (record.editor or record.event.owner) then
        return
    elseif record.seal and Model.unheard(record.event, record.seal.at) then
        -- Its author has not heard of the closing yet: the edit stays void.
        return
    elseif held.edited >= edited then
        record.lost = nil
    elseif held.at > edited and not self:managesRaces(self.core.character) then
        record.lost = true
    end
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
    local answers, other = self:answersFor(record), channel == "WHISPER"
    if channel == "GUILD" and (answers or record.event.owner == actor or record.editor) then
        self.holds[actor] = self.holds[actor] or {}
        self.holds[actor][key] = row
        row.missing = answers and self:missing(record, row, nil, actor)
    end
    self:hearVersion(record, row, actor)
    if self:rules(record, row, actor, other) then
        self:rewind(record, row, other)
        if not record.seal and not record.event.hidden then
            -- The last results can be missing without a gap: see `incomplete`.
            record.head = math.max(record.head, row.head)
        end
    end
    return true
end

-- An answer goes out a little at a time, so that who asks next does not wait
-- for the whole of it: this many batches, then the rest once only a few wait.
Service.replyBatch, Service.replyRoom = 24, 12
-- An older version does not say what it has and gets everything: this many for
-- each question, and the next one goes on from there.
Service.replyLimit = 120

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
    local later = held and held.edited > (row.edited or 0)
    if (record.editor or behind) and row.owner ~= me and self:managesRaces(me) and revised then
        tell(Codec.revision(row))
    end
    -- What this client has. What the guild heard after the question stays.
    local function tellHolding()
        local own = self:holding(key, record)
        own.at = since
        tell({ Codec.holding(row, own) })
    end
    if row.created <= since and self:answersFor(record) then
        if row.owner == me then
            local changed = (row.revision or 0) > 0
            if later then
                -- An edit lost in a crash of this game: see `hearVersion`.
                tellHolding()
            end
            if not held or (later and not changed) then
                tell(Codec.event(row))
            end
            if changed and revised then
                tell(Codec.revision(row))
            end
        end
        -- Other results with the same numbers, as from before a crash of the
        -- organizer: all of them again.
        local other = held and held.sum ~= ledgerSum(record, held)
        -- Nobody takes more of a race it knows cancelled, and who already has
        -- the outcome of this seal needs nothing.
        if cancelled then
            return
        elseif held and seal and held.sealed == seal.at and (row.owner ~= me or row.hidden or not other) then
            held.missing = {}
            return
        end
        if held then
            self.recoveryCursor[recipient .. ":" .. key] = nil
        end
        if other then
            self.holds[recipient][key], held = nil, nil
            if not row.hidden then
                tellHolding()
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
    self.prices:recover(recipient, now)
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
