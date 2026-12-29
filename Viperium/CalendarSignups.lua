local _, addon = ...
-- Who takes part in an event: the answer of the player, the choices of the
-- organizer and the invites to the group.
local Event, Codec = addon.CalendarEvent, addon.CalendarWire
local Calendar = addon.Calendar

local max = 4294967295

function Calendar:respond(record, status, role)
    if not self:ready() or not record then
        return "unavailable"
    end
    local at, event, me = self.platform:serverTime(), record.current, self.core.character
    local previous = record.responses[me]
    -- A member who stays signed up keeps the original signup time, so a role
    -- change or a switch between confirmed and reserve does not move them
    -- behind later signups. After the
    -- signup deadline only a role change or a withdrawal remains possible.
    -- Confirming (or taking a reserve place) after an uncertain answer starts
    -- the queue at the confirmation, so members who confirm at once come first
    -- (owner, 2026-12-21).
    local since = at
    if
        at
        and status ~= "N"
        and previous
        and previous.status ~= "N"
        and not (previous.status == "U" and (status == "C" or status == "R"))
    then
        since = previous.at
    end
    if
        not at
        or event.cancelled
        or at >= Event.finish(event)
        or (status ~= "N" and (since > event.cutoff or (at > event.cutoff and previous.status ~= status)))
    then
        return "calendarClosed"
    end
    if status ~= "N" and not Event.eligible(event, self.core.roster.members[me].level) then
        return "calendarLevelDenied"
    end
    if previous and previous.status == status and previous.role == role then
        return "calendarResponseSaved"
    end
    local nextRevision = previous and previous.revision + 1 or 1
    if nextRevision > max then
        return "calendarLimit"
    end
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    local draft = { revision = nextRevision, status = status, role = role, at = since }
    local message = Codec.action("R", event, draft)
    local lead, action = Codec.decodeAction(message, at)
    if lead and self:acceptAction(lead, action, me, at) then
        self.transport:enqueue({ message })
        if addon.DebugLog then
            addon.DebugLog.event("calendar_signup")
        end
        return "calendarResponseSaved"
    end
    return "calendarDenied"
end

function Calendar:decide(record, target, choice)
    local at = self.platform:serverTime()
    local event = record and record.current
    local response = record and record.responses[target]
    if
        not at
        or not event
        or not self:canAct(event)
        or not response
        or (response.status ~= "C" and response.status ~= "R")
    then
        return "calendarDenied"
    end
    local previous = record.decisions[target]
    local nextRevision = previous and previous.revision + 1 or 1
    if nextRevision > max then
        return "calendarLimit"
    end
    if not self.transport.outbox:canEnqueue() then
        return "syncQueueFull"
    end
    local message = Codec.action("P", event, {
        revision = nextRevision,
        at = at,
        target = target,
        choice = choice,
        response = response.revision,
    })
    local lead, action = Codec.decodeAction(message, at)
    if lead and self:acceptAction(lead, action, self.core.character, at) then
        self.transport:enqueue({ message })
        if addon.DebugLog then
            addon.DebugLog.event("calendar_lineup")
        end
        return "calendarLineupSaved"
    end
    return "calendarDenied"
end

function Calendar:lineup(record, at)
    return Event.lineup(
        record.current,
        record.responses,
        record.decisions,
        self.core.roster.members,
        at or self.platform:serverTime()
    )
end

--- How full an event is: { counts, seated, mine, lineup }, the seats taken by
--- each role and all together, how the answer of the player stands in the
--- lineup (nil without one) and the lineup itself.
function Calendar:seating(record, at)
    local lineup, seated = self:lineup(record, at)
    local seats = { counts = { T = 0, H = 0, D = 0 }, seated = seated, lineup = lineup }
    for _, row in ipairs(lineup) do
        if row.status == "C" and seats.counts[row.role] then
            seats.counts[row.role] = seats.counts[row.role] + 1
        end
        if row.guid == self.core.character then
            seats.mine = row.status
        end
    end
    return seats
end

function Calendar:invite(record, guid)
    local at = self.platform:serverTime()
    local event = record and record.current
    if
        not at
        or not event
        or event.cancelled
        or at >= Event.finish(event)
        or not self:canAct(event)
        or self.platform:inCombat()
        or guid == self.core.character
    then
        return "calendarInviteUnavailable"
    end
    local member = self.core.roster.members[guid]
    if not member or not member.target or member.presence ~= "memberStatusOnline" then
        return "calendarInviteMember"
    end
    local seated
    for _, row in ipairs(self:lineup(record)) do
        if row.guid == guid and row.status == "C" then
            seated = true
            break
        end
    end
    if not seated then
        return "calendarInviteUnavailable"
    end
    if self.platform:inOwnGroup(guid) then
        return "groupsAlreadyInGroup"
    end
    local requested, failure = self.platform:inviteToParty(member.target, event.capacity)
    if requested then
        return "calendarInviteRequested"
    end
    return failure or "calendarInviteUnavailable"
end
