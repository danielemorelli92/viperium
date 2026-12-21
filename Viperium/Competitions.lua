local _, addon = ...
local Model, Codec = addon.CompetitionModel, addon.CompetitionWire
local Service = {}
Service.__index = Service
addon.Competitions = Service

local function count(rows)
    local size = 0
    for _ in pairs(rows) do
        size = size + 1
    end
    return size
end

function Service.new(core)
    local self = setmetatable({ core = core, platform = core.platform, serial = 0 }, Service)
    self:reset()
    return self
end

function Service:reset()
    self.tournaments = addon.Tournaments.new(self)
    self.transport, self.guild, self.probe = nil, nil, nil
    self.nextProbe, self.nextReply, self.nextRetry = 0, 0, 0
    self.nextArchiveProbe, self.nextArchiveReply, self.archiveCursor = 0, 0, {}
    self.history = nil
    self.early, self.hints, self.recoveryCursor, self.nextContest = {}, {}, {}, {}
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

function Service:get(key)
    local record = (self:data() or {})[key]
    if record and self:ready() and self.core.roster.members[record.event.owner] then
        return record
    end
end

function Service:can(actor, capability)
    local core = self.core
    return addon.Permissions.can(core.roster, core.policy.master, core.policy.deputy, actor, capability)
end

function Service:canCreate(preview)
    if preview then
        return self:ready() and self.core.policy:displayCan("createRestrictedEvent")
    end
    return self:ready() and self:can(self.core.character, "createRestrictedEvent")
end

function Service:canRecord(record, preview)
    local me = self.core.character
    if preview then
        return me == record.event.owner or self.core.policy:displayCan("moderatePublic")
    end
    return me == record.event.owner or self:can(me, "moderatePublic")
end

function Service:canSeeScores(record)
    return not record.event.hidden or record.event.owner == self.core.character
end

function Service:start(now)
    if not self.transport and self.platform:register(Codec.prefix) then
        self.transport = addon.RecordTransport.new(self.core, self, Codec)
    end
    if self.transport and self.guild ~= self.core.guild then
        self.guild = self.core.guild
        if next(self:data() or {}) then
            self.probe = now + self.platform.jitter()
        end
    end
end

function Service:touch()
    local now = self.platform:time()
    if now and now >= self.nextProbe and self:ready() and self.transport:enqueue({ "H" }) then
        self.nextProbe = now + 45 + self.platform.jitter()
    end
end

function Service:prune(at, notifyParticipants)
    local core = self.core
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
                self.core.guild.competitions[key] = nil
            end
        elseif notifyParticipants and not record.cancelled then
            local player = record.players[core.character]
            if player and core.roster.members[event.owner] then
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

function Service:create(row)
    local at = self.platform:serverTime()
    if not at or not self:canCreate() then
        return "competitionDenied"
    end
    row.owner, row.id, row.created, row.packet = self.core.character, self:id(), at, "E"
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
    local previous = record.players[me]
    local rev = previous and previous.revision + 1 or 1
    local packet = Codec.action("J", event, ("%d|%d|%d"):format(team, at, rev))
    local lead, row = Codec.decodeAction(packet, at)
    if lead and self:acceptAction(lead, row, me, at, "GUILD") then
        self.transport:enqueue({ packet })
        return "competitionJoined"
    end
    return "competitionDenied"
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

function Service:defer(key, lead, row, sender, at, channel)
    self:prune(at)
    local entryID = row.entry or (row.packet == "M" and row.id) or ""
    local slot = table.concat({ key, lead, sender, row.target or "", row.sequence or 0, entryID }, "|")
    if count(self.early) < 96 then
        self.early[slot] = { key = key, row = row, actor = sender, untilAt = at + 90, channel = channel }
    end
end

function Service:acceptSnapshot(row, actor, at, channel)
    if row.packet == "T" or row.packet == "U" then
        local accepted = self.tournaments:accept(row, actor)
        if accepted and addon.DebugLog then
            addon.DebugLog.event("tournament_received")
        end
        return accepted
    elseif row.packet == "I" and channel == "WHISPER" then
        return self.tournaments:acceptSource(row, actor)
    end
    if not self:ready() or not self.core.roster.members[row.owner] then
        return false
    end
    if row.packet ~= "M" and row.owner ~= actor then
        return false
    end
    if row.packet == "Z" then
        if channel ~= "WHISPER" then
            return false
        end
        local guild = self.core.guild
        guild.competitionResults = guild.competitionResults or {}
        if guild.competitionResults[row.id] then
            return false
        end
        row.packet = nil
        guild.competitionResults[row.id] = row
        addon.Finalizations.competition(self.core, row)
        self.history = nil
        self.core:notify("noticeCompetitionResult", false, row.title, row.id, "competitions", row.id, row.at)
        return true
    end
    if
        row.packet == "M"
        and (
            channel ~= "WHISPER"
            or row.owner ~= self.core.character
            or row.actor ~= actor
            or not self:can(actor, "moderatePublic")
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
        if data[key] or not self:can(actor, "createRestrictedEvent") or count(data) >= 96 then
            return false
        end
        data[key] = { event = row, players = {}, ledger = {}, duels = {}, index = {}, head = 0, pending = {} }
        if actor ~= self.core.character and row.start > at then
            self.core:notify("noticeCompetition", false, row.title, key, "competitions", key, row.created)
        end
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
        self:defer(key, row.packet, row, actor, at, channel)
        return false
    end
    if row.packet == "L" then
        if record.event.hidden or record.cancelled then
            return false
        end
        return self:mergeEntry(record, row)
    elseif row.packet == "M" then
        return self:commitEntry(record, row, actor)
    elseif
        row.packet == "F"
        and not record.seal
        and row.at >= Model.finish(record.event)
        and row.sequence >= record.head
    then
        record.seal, record.sealedPlayers, record.cancelled = row, {}, nil
        self:storeOutcome(record)
        return true
    end
    return false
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

function Service:notifyGain(event, entryID, points, at)
    local key = Model.key(event)
    self.core:notify(
        "noticeCompetitionPoints",
        false,
        event.title,
        key .. ":" .. entryID,
        "competitions",
        key,
        at,
        points
    )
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
    gains[row.entry], record.personalGains[me] = true, gains
    self:notifyGain(record.event, row.entry, row.points, row.at)
    return true
end

function Service:acceptAction(lead, row, actor, at, channel, now)
    if lead == "I" then
        if now and channel == "WHISPER" and self:ready() then
            self.tournaments:recoverSource(row, actor, now)
        end
        return true
    elseif lead == "K" then
        if now and self:ready() then
            self.tournaments:recover(row, actor, now, channel)
        end
        return true
    elseif lead == "Y" then
        if channel == "GUILD" and now and self:ready() then
            self:recoverArchive(actor, now, at)
        end
        return true
    end
    if not self:ready() or not self.core.roster.members[row.owner] then
        return false
    end
    local own = self.core.character
    if
        ((lead == "N" or lead == "A" or lead == "R") and channel ~= "WHISPER")
        or ((lead == "P" or lead == "A" or lead == "R") and actor ~= row.owner)
        or (lead == "N" and own ~= row.owner)
        or (lead == "G" and (channel ~= "WHISPER" or actor ~= row.owner or row.target ~= own))
        or (lead == "X" and actor ~= row.owner and not self:can(actor, "moderatePublic"))
    then
        return false
    end
    local record = self:get(Model.key(row))
    if not record then
        row.lead = lead
        self:defer(Model.key(row), lead, row, actor, at, channel)
        return false
    end
    local event = record.event
    if lead == "J" or lead == "P" then
        local target = row.target or actor
        if record.seal and lead == "P" then
            local archived = self.core.guild.competitionResults
            if archived and archived[Model.key(event)] then
                return false
            end
            local players = record.sealedPlayers
            if
                row.at < event.created
                or row.at >= Model.finish(event)
                or (event.teams == 0 and row.team ~= 0)
                or (event.teams > 0 and (row.team < 1 or row.team > event.teams))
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
        self:storeOutcome(record)
        return true
    elseif lead == "X" then
        if
            not record.cancelled
            and not record.seal
            and row.at >= event.created
            and row.at <= Model.finish(event)
        then
            record.cancelled = { at = row.at, actor = actor }
            return true
        end
    elseif lead == "A" or lead == "R" then
        return self:recordReceipt(record, row.entry, lead, at)
    elseif lead == "G" then
        return self:receiveGain(record, row)
    elseif
        lead == "N"
        and (event.kind == 3 and not row.amount or event.kind <= 2 and row.amount)
        and (not row.creatureDrop or event.kind == 2 and event.creatureDrops)
    then
        local points = Model.rule(event, row.rule)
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
            }, actor)
        end
    end
    return false
end

local function validScore(record, entry)
    local row = record.event
    if entry.source == "C" then
        return not entry.opponent
            and entry.delta ~= 0
            and entry.rule == 0
            and entry.amount == 0
            and entry.zone == 0
            and entry.observed >= row.created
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
        and entry.observed >= row.start
        and entry.observed < Model.finish(row)
        and entry.amount > 0
        and entry.delta == points * entry.amount
        and (
            entry.source ~= "N"
            or (entry.actor == entry.target and (row.kind <= 2 or (row.kind == 3 and entry.amount == 1)))
        )
end

function Service:mergeEntry(record, entry)
    local duel = Model.duelKey(entry.target, entry.opponent)
    if
        record.ledger[entry.sequence]
        or record.index[entry.id]
        or (duel and record.duels[duel])
        or (record.seal and (entry.sequence > record.seal.sequence or entry.at > record.seal.at))
        or not validScore(record, entry)
    then
        return false
    end
    record.ledger[entry.sequence], record.index[entry.id] = entry, entry.sequence
    if duel then
        record.duels[duel] = entry.sequence
    end
    record.head = math.max(record.head, entry.sequence)
    if entry.actor == self.core.character then
        self:recordReceipt(record, entry.id, "A", entry.at)
    end
    if entry.target == self.core.character and entry.delta > 0 then
        self:notifyGain(record.event, entry.id, entry.delta, entry.at)
    end
    self:storeOutcome(record)
    return true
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
        if
            record.cancelled
            or record.seal
            or record.head >= Model.maximumLedger
            or (duel and record.duels[duel])
        then
            if submitter ~= self.core.character then
                self.transport:enqueue({ Codec.action("R", record.event, entry.id) }, submitter)
            end
            return false
        end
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
            not record.players[entry.target]
            or (entry.source ~= "C" and entry.observed < record.players[entry.target].at)
            or not validScore(record, entry)
        then
            return false
        end
        entry.sequence = record.head + 1
        if not self:mergeEntry(record, entry) then
            return false
        end
        if not record.event.hidden then
            self.transport:enqueue(Codec.entry(record.event, entry))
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

function Service:score(record, target, rule, amount, reason, observed, zone, correction, opponent)
    local at = self.platform:serverTime()
    if
        not at
        or not record
        or not self:ready()
        or record.cancelled
        or record.seal
        or not self:canRecord(record)
        or not record.players[target]
        or not addon.CalendarEvent.validText(reason, 1, 120)
    then
        return "competitionDenied"
    end
    local row, me = record.event, self.core.character
    local points = Model.rule(row, rule)
    if
        not addon.isInteger(amount, correction and -1000000 or 1, correction and 1000000 or 1000)
        or (not correction and not points)
    then
        return "competitionInvalidScore"
    end
    local entry = {
        id = self:id(),
        actor = me,
        target = target,
        at = at,
        observed = correction and at or observed,
        zone = correction and 0 or zone,
        rule = correction and 0 or rule,
        amount = correction and 0 or amount,
        delta = correction and amount or amount * points,
        reason = reason,
        source = correction and "C" or "M",
        opponent = opponent,
    }
    if not addon.isInteger(entry.observed, 1, at) or not validScore(record, entry) then
        return "competitionInvalidScore"
    end
    local duel = Model.duelKey(entry.target, entry.opponent)
    if duel and record.duels[duel] then
        return "competitionDuelRecorded"
    end
    if opponent and not record.players[opponent] then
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
            if event.zone == zone and at >= player.at and at >= event.start and at < Model.finish(event) then
                return true
            end
        end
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
        local points = row.kind == kind and Model.rule(row, item)
        if
            points
            and (not creatureDrop or row.creatureDrops)
            and record.players[me]
            and not record.cancelled
            and not record.seal
            and row.zone == zone
            and at >= row.start
            and at < Model.finish(row)
        then
            local id = addon.sha256(row.id .. ":" .. me .. ":" .. evidence):sub(1, 16)
            if
                not record.pending[id]
                and not record.index[id]
                and not (record.receipts and record.receipts[id])
            then
                if row.owner == me then
                    local applied = self:commitEntry(record, {
                        id = id,
                        actor = me,
                        target = me,
                        observed = at,
                        at = at,
                        zone = zone,
                        rule = item,
                        delta = points * amount,
                        amount = amount,
                        source = creatureDrop and "D" or "N",
                        reason = "",
                    }, me)
                    accepted = accepted or applied
                elseif count(record.pending) < 64 then
                    local suffix = ("%s|%d|%d|%d"):format(id, item, zone, at)
                    if kind <= 2 then
                        suffix = suffix .. "|" .. amount
                    end
                    if creatureDrop then
                        suffix = suffix .. "|D"
                    end
                    record.pending[id] = {
                        actor = me,
                        frames = { Codec.action("N", row, suffix) },
                    }
                    self.nextRetry = 0
                    accepted = true
                end
            end
        end
    end
    return accepted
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
    if not seal or record.cancelled or not self:canSeeScores(record)
        or seal.owner ~= event.owner or seal.id ~= event.id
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
        if type(entry) ~= "table" or entry.sequence ~= sequence
            or not addon.isHex(entry.id, 16)
            or record.index[entry.id] ~= sequence or rows[entry.id]
            or not addon.isGUID(entry.actor) or not addon.isGUID(entry.target)
            or not record.players[entry.target]
            or (entry.opponent and (not addon.isGUID(entry.opponent)
                or not record.players[entry.opponent]))
            or not int(entry.at, 1, seal.at)
            or not int(entry.observed, 1, entry.at)
            or not int(entry.zone, 0, max) or not int(entry.rule, 0, max)
            or not int(entry.amount, 0, 1000)
            or not int(entry.delta, -1000000, 1000000)
            or (entry.source ~= "N" and entry.source ~= "D"
                and entry.source ~= "M" and entry.source ~= "C")
            or not addon.CalendarEvent.validText(entry.reason,
                (entry.source == "N" or entry.source == "D") and 0 or 1, 120)
            or not validScore(record, entry)
        then
            return nil
        end
        rows[entry.id] = {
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
        }
    end

    local guild = self.core.guild
    if event.hidden then
        local private = guild.privatePointLedger
        if private == nil then
            guild.privatePointLedger = { [event.owner] = { [key] = rows } }
        elseif type(private) ~= "table" then
            return false
        elseif private[event.owner] == nil then
            private[event.owner] = { [key] = rows }
        elseif type(private[event.owner]) ~= "table" then
            return false
        else
            local ledger = private[event.owner]
            if ledger[key] ~= nil then
                return samePointRows(ledger[key], rows)
            end
            ledger[key] = rows
        end
    else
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
    end
    return true
end

function Service:pointRepriceOptions(key)
    if not self:ready() then
        return nil
    end

    local guild, me = self.core.guild, self.core.character
    local result = (guild.competitionResults or {})[key]
    local rows = (guild.pointLedger or {})[key]

    if not result or result.hidden ~= false
        or type(rows) ~= "table"
        or (result.owner ~= me and not self:can(me, "moderatePublic"))
    then
        return nil
    end

    local rules = {}

    for _, entry in pairs(rows) do
        if entry.source ~= "C" then
            if not addon.isInteger(entry.amount, 1, 1000)
                or not addon.isInteger(entry.rule, 1, 4294967295)
            then
                return nil
            end

            local points = entry.originalDelta / entry.amount

            if not addon.isInteger(points, 1, Model.maximumRulePoints)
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
        if change.revision ~= revision + 1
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
    if not self:ready()
        or not addon.isInteger(rule, 1, 4294967295)
        or not addon.isInteger(points, 1, Model.maximumRulePoints)
        or not addon.isInteger(revision, 2, 4294967295)
    then
        return false
    end

    local guild, me = self.core.guild, self.core.character
    local result = (guild.competitionResults or {})[key]
    local rows = (guild.pointLedger or {})[key]

    if not result or result.hidden ~= false
        or not rows
        or (result.owner ~= me and not self:can(me, "moderatePublic"))
    then
        return false
    end

    local revisions = guild.pointRevisions or {}
    local history = revisions[key] or {}
    local previous = history[#history]
    local current = previous and previous.revision or 1

    if revision == current and previous then
        return previous.rule == rule
            and previous.points == points
            and previous.actor == me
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

                for id, entry in pairs(rows) do
                    local delta = current and current.deltas[id]
                        or entry.originalDelta

                    totals[entry.target] =
                        (totals[entry.target] or 0) + delta
                end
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
        or not self:canSeeScores(record)
        or count(record.players) ~= seal.players
        or count(record.ledger) ~= seal.sequence
        or Model.rosterDigest(record.players) ~= seal.roster
    then
        return nil
    end
    local winners = Model.winners(record, seal.winner)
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
        result.teams, result.hidden = row.teams, row.hidden
        self.history = nil
    end
    if result.hidden == false and not result.tournamentScores then
        result.start = record.event.start
        result.tournamentScores = addon.TournamentModel.scoreTotals(record)
    end
    addon.Finalizations.competition(self.core, result)
    for _, entry in pairs(record.ledger) do
        if entry.source == "C" then
            addon.Finalizations.correction(self.core, result, entry)
        end
    end
    local ok, persisted = pcall(self.persistPointEvidence, self, record)
    if not ok then
        return result, false
    end
    return result, persisted
end

function Service:finalize(record, winner, reason)
    local at = self.platform:serverTime()
    if
        not at
        or not record
        or not self:ready()
        or record.event.owner ~= self.core.character
        or record.cancelled
        or record.seal
        or at < Model.finish(record.event)
        or not next(record.players)
    then
        return "competitionDenied"
    end
    if at < Model.finish(record.event) + Model.reconciliation then
        return "competitionReconciling"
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
    if self:acceptSnapshot(seal, row.owner, at, "GUILD") then
        self.transport:enqueue(Codec.final(row, seal))
        if addon.DebugLog then
            addon.DebugLog.event("competition_finalized")
        end
        return "competitionFinalized"
    end
    return "competitionDenied"
end

function Service:list(first, finish)
    local result = {}
    if self:ready() then
        for key, record in pairs(self:data() or {}) do
            local row = record.event
            if self.core.roster.members[row.owner] and row.start >= first and row.start < finish then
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
        return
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

function Service:recover(recipient, now, at)
    if now < self.nextReply or not self:ready() then
        return
    end
    self.nextReply = now + 6
    local me = self.core.character
    local entries = self:list(math.max(0, at - Model.retention - 86400), at + Model.horizon + 1)
    if #entries == 0 then
        return
    end
    local firstContest = math.min(self.nextContest[recipient] or 1, #entries)
    for offset = 0, #entries - 1 do
        local index = (firstContest + offset - 1) % #entries + 1
        local entry = entries[index]
        local record, row = entry.record, entry.record.event
        if #self.transport.queue >= 120 then
            self.nextContest[recipient] = index
            return
        end
        if record.cancelled and record.cancelled.actor == me then
            self.transport:enqueue({ Codec.action("X", row, record.cancelled.at) }, recipient)
        end
        if row.owner == me then
            self.transport:enqueue(Codec.event(row), recipient)
            if record.seal then
                self.transport:enqueue(Codec.final(row, record.seal), recipient)
            end
            for target, player in pairs(record.players) do
                self.transport:enqueue({
                    Codec.action(
                        "P",
                        row,
                        ("%s|%d|%d|%d"):format(target, player.team, player.at, player.revision)
                    ),
                }, recipient)
            end
            if not row.hidden then
                local cursorKey = recipient .. ":" .. entry.key
                local first = math.min(record.head + 1, self.recoveryCursor[cursorKey] or 1)
                for sequence = first, record.head do
                    if self.transport:enqueue(Codec.entry(row, record.ledger[sequence]), recipient) then
                        self.recoveryCursor[cursorKey] = sequence + 1
                    else
                        break
                    end
                end
                if self.recoveryCursor[cursorKey] == record.head + 1 then
                    self.recoveryCursor[cursorKey] = nil
                end
            end
        elseif record.players[me] and not record.seal then
            local player = record.players[me]
            self.transport:enqueue({
                Codec.action("J", row, ("%d|%d|%d"):format(player.team, player.at, player.revision)),
            }, recipient)
        end
    end
    self.nextContest[recipient] = nil
end

function Service:retryPending(at)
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
        for id, pending in pairs(record.pending) do
            if pending.actor == me and (not pending.lastTry or at - pending.lastTry >= 12) then
                work[#work + 1] = { id = id, owner = record.event.owner, pending = pending }
            end
        end
    end
    table.sort(work, function(a, b)
        local left, right = a.pending.lastTry or 0, b.pending.lastTry or 0
        return left < right or (left == right and a.id < b.id)
    end)
    for index = 1, math.min(#work, 6) do
        local row = work[index]
        if self.transport:enqueue(row.pending.frames, row.owner) then
            row.pending.lastTry = at
        end
    end
end

function Service:tick(now, canSend)
    if not self:ready() then
        return false
    end
    if self.probe and now >= self.probe then
        self.probe = nil
        self:touch()
    end
    if now >= self.nextRetry then
        self.nextRetry = now + 12
        local at = self.platform:serverTime()
        if at then
            self:prune(at, true)
            self.tournaments:maintain(at)
            self:retryPending(at)
        end
    end
    return self.transport:tick(now, canSend)
end
