local _, addon = ...
-- Who takes part in a race: enrolments, departures and the roster of the seal.
local Model, Codec = addon.CompetitionModel, addon.CompetitionWire
local Service, count = addon.Competitions, addon.count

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

--- Takes an enrolment: a member's own (J), or one that the organizer or who
--- sealed the race tells (P).
function Service:acceptPlayer(record, row, actor, _, lead)
    local event, target, told = record.event, row.target or actor, lead == "P"
    if record.seal then
        return told and self:acceptSealedPlayer(record, row, actor)
    elseif told and actor ~= row.owner then
        return false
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
        or row.at < event.created
        or row.at >= Model.finish(event)
        or (event.teams == 0 and row.team ~= 0)
        or (event.teams > 0 and (row.team < 1 or row.team > event.teams))
        or (previous and (row.revision <= previous.revision or row.at < previous.at or (row.at >= event.start and row.team ~= previous.team)))
        or (not previous and count(record.players) >= Model.maximumPlayers)
        or (not told and not Model.eligible(event, self.core.roster.members[target]))
    then
        return false
    end
    record.players[target] = { team = row.team, at = row.at, revision = row.revision }
    if departed then
        record.departed[target] = nil
    end
    self:storeOutcome(record)
    return true
end

-- The roster of the seal, one member at a time: its digest judges the whole.
function Service:acceptSealedPlayer(record, row, actor)
    local seal, players = record.seal, record.sealedPlayers
    local archived = self.core.guild.competitionResults
    if
        (archived and archived[Model.key(record.event)])
        or actor ~= seal.actor
        or (not players[row.target] and count(players) >= seal.players)
    then
        return false
    end
    players[row.target] = { team = row.team, at = row.at, revision = row.revision }
    if Model.rosterDigest(players) == seal.roster then
        record.players = players
        self:storeOutcome(record)
    end
    return true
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

--- Takes a departure: from who leaves, or with the team from who tells the
--- race.
function Service:acceptDeparture(record, row, actor)
    if row.team then
        return self:acceptToldDeparture(record, row, actor)
    end
    return depart(record, row)
end

-- A departure as the organizer, or who sealed the race, knows it. The seal
-- does not name who left, but their points stay with their team.
function Service:acceptToldDeparture(record, row, actor)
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
            -- With the outcome here, `players` is the roster of the seal; before
            -- it can still name who left while this client was away.
            local archived = (self.core.guild.competitionResults or {})[Model.key(record.event)]
            if ((archived and record.players or record.sealedPlayers) or {})[row.target] then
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
