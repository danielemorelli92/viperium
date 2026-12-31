local _, addon = ...
-- One roll for a piece of loot: who may take part, the clock, who has a slow
-- connection, what counts and who wins. It knows nothing of the client: every
-- value comes from outside, also the moment. The client of the master looter
-- decides; the others keep a copy to show how it goes.
--
-- Only `/roll` gives a number. The addon of who takes part says beside it what
-- the number is for (Need or Greed) and, while one has still to choose, sends a
-- signal every two seconds: signals that stop are a slow connection.
local Roll = {
    lead = 5, -- seconds in which the piece is shown before the start
    seconds = 10, -- to roll, unless who gives the loot chooses another
    choices = { 10, 15, 20, 30 },
    slowSeconds = 15, -- when somebody who may roll has no addon
    beat = 2, -- between two signals
    silence = 5, -- without signals: the connection is slow
    patience = 15, -- more, for a slow connection
    absence = 60, -- more, for who has lost the connection
    word = 2, -- between a number and what the addon says it is for
    pause = 60, -- at most, while the signals of most stop together
}
Roll.__index = Roll
addon.LootRoll = Roll

--- A roll for `copies` equal pieces. `mode` is "S" when only who has the soft
--- reserve takes part and "F" for a free piece. `people` = { [guid] = name }
--- who may take part.
function Roll.new(options)
    local self = setmetatable({
        id = options.id,
        mode = options.mode,
        copies = options.copies or 1,
        phase = "shown",
        shownAt = options.at,
        startsAt = options.at + Roll.lead,
        people = {},
        count = 0,
        ignored = {},
        paused = 0,
    }, Roll)
    for guid in pairs(options.people) do
        self.people[guid] = { guid = guid }
        self.count = self.count + 1
    end
    return self
end

--- Whether everybody who may take part has been heard: they have the addon.
function Roll:allHeard()
    for _, person in pairs(self.people) do
        if not person.heard and not person.away then
            return false
        end
    end
    return true
end

--- How long a roll lasts when who gives the loot wants `chosen` seconds.
function Roll:lasting(chosen)
    chosen = chosen or Roll.seconds
    return self:allHeard() and chosen or math.max(chosen, Roll.slowSeconds)
end

--- `seconds` from who gives the loot.
function Roll:start(at, seconds)
    if self.phase ~= "shown" then
        return
    end
    self.phase, self.startedAt = "open", at
    self.seconds = seconds or self:lasting()
    self.endsAt = at + self.seconds
    for _, person in pairs(self.people) do
        person.heard = person.heard and at or nil
    end
    self.checkedAt = at
end

-- What arrives -------------------------------------------------------------------

local function running(self)
    return self.phase == "open" or self.phase == "waiting"
end

--- The addon of somebody who may take part: still there, or what was chosen:
--- "N" Need, "G" Greed, "P" Pass, `after` seconds from the start.
function Roll:signal(guid, at, choice, after)
    local person = self.people[guid]
    if not person or self.phase == "done" then
        return
    end
    person.heard = at
    if not choice or not running(self) or person.choice == "P" and not person.value then
        return
    elseif person.value and (person.said or choice == "P") then
        return
    elseif choice == "G" and self.mode == "S" then
        choice = "N"
    end
    person.choice, person.said, person.unsaid = choice, true, nil
    if choice ~= "P" and not person.pressed then
        person.pressed = addon.isInteger(after, 0, 600) and after <= self.seconds and after or nil
    end
end

--- A line of `/roll`. Returns "taken", or why it does not count: "early",
--- "range", "outside" (who may not take part), "again" or "late".
function Roll:rolled(guid, value, low, high, at)
    local person = self.people[guid]
    if self.phase == "shown" then
        return "early"
    elseif self.phase == "done" then
        -- Too late to count, not to be seen: who gives the loot may accept it.
        if
            low == 1
            and high == 100
            and person
            and not (person.value or person.choice == "P" or person.left)
            and at <= self.endsAt + Roll.patience
        then
            person.choice, person.value, person.at = person.choice or "N", value, at
            person.late = math.max(1, math.floor(at - self.endsAt + 0.5))
            return "late"
        end
        return "over"
    end
    local reason
    if low ~= 1 or high ~= 100 or not addon.isInteger(value, 1, 100) then
        reason = "range"
    elseif not person then
        reason = "outside"
    elseif person.value then
        reason = "again"
    end
    if reason then
        self.ignored[#self.ignored + 1] = { guid = guid, value = value, reason = reason }
        return reason
    end
    if not person.choice or person.choice == "P" then
        person.choice = "N"
    end
    person.value, person.at = value, at
    -- The chat may come before the word of the addon on what the roll is for.
    person.unsaid = person.heard ~= nil and not person.said or nil
    if at > self.endsAt and not (person.pressed or person.slow or person.gone or person.back) then
        person.late = math.max(1, math.floor(at - self.endsAt + 0.5))
        return "late"
    end
    return "taken"
end

--- A line that the client shows and keeps from the addon.
function Roll:unread()
    if running(self) then
        self.hidden = true
    end
end

-- What who gives the loot decides ---------------------------------------------------

--- Counts a roll that came late.
function Roll:accept(guid)
    local person = self.people[guid]
    if person and person.late then
        person.late, person.accepted = nil, true
        return true
    end
    return false
end

--- Moves who rolled in the chat between Need and Greed.
function Roll:turn(guid)
    local person = self.people[guid]
    if self.mode == "F" and person and person.value then
        person.choice = person.choice == "N" and "G" or "N"
        return true
    end
    return false
end

--- No longer waits for somebody.
function Roll:leave(guid)
    local person = self.people[guid]
    if person and not person.value then
        person.left = true
    end
end

--- Whether the numbers cannot be read here: who gives the loot reads the chat.
function Roll:blind()
    if not self.hidden then
        return false
    end
    for _, person in pairs(self.people) do
        if person.value then
            return false
        end
    end
    return true
end

-- The clock --------------------------------------------------------------------------

-- `blind` when the numbers cannot be read: the press is all that arrives. Who
-- was `away` before the start of a roll for everybody is not waited for.
local function answered(person, blind)
    return person.value ~= nil and not person.unsaid
        or person.choice == "P"
        or person.left == true
        or person.away == true
        or blind and person.pressed ~= nil
end

-- The signals of more than half of those who have still to choose stopped
-- together: it is the server, or who gives the loot. The clock stands still.
local function stalled(self, at)
    local silent, waited = 0, 0
    for _, person in pairs(self.people) do
        if person.heard and not answered(person) and not person.pressed then
            waited = waited + 1
            silent = silent + (at - person.heard >= Roll.silence and not person.gone and 1 or 0)
        end
    end
    return waited >= 3 and silent * 2 > waited
end

--- Until when somebody is waited for after the end, nil when they are not.
function Roll:waits(person)
    if answered(person, self:blind()) then
        return nil
    elseif person.value then
        return person.at + Roll.word, "slow"
    elseif person.gone then
        return self.endsAt + Roll.absence, "gone"
    elseif person.back then
        return person.back, "slow"
    elseif person.pressed or person.slow then
        return self.endsAt + Roll.patience, "slow"
    end
end

--- Lets the time pass. `online(guid)` is false for who the game says is not
--- connected. True when the phase changed.
function Roll:check(at, online)
    if not running(self) then
        return false
    end
    local before = self.phase
    for guid, person in pairs(self.people) do
        if person.away and online(guid) ~= false then
            person.away = nil
        end
        if not answered(person) then
            local gone = online(guid) == false or nil
            if person.gone and not gone then
                -- Who comes back has the time to press again.
                person.back = math.max(self.endsAt, at) + Roll.patience
            end
            person.gone = gone
            person.unsaid = person.unsaid and at - person.at < Roll.word or nil
        end
    end
    if self.phase == "open" then
        local passed = at - self.checkedAt
        self.still = stalled(self, at) and self.paused < Roll.pause or nil
        if self.still then
            self.paused, self.endsAt = self.paused + passed, self.endsAt + passed
        end
        for _, person in pairs(self.people) do
            person.slow = person.heard and at - person.heard >= Roll.silence
                or person.slow and at >= self.endsAt
        end
    end
    self.checkedAt = at
    local open, longest, blind = 0, nil, self:blind()
    for _, person in pairs(self.people) do
        if not answered(person, blind) then
            open = open + 1
            local limit = self:waits(person)
            if limit and at < limit then
                longest = math.max(longest or limit, limit)
            end
        end
    end
    self.waitsUntil = nil
    if open == 0 then
        self.phase = "done"
    elseif at >= self.endsAt then
        self.phase = longest and "waiting" or "done"
        self.waitsUntil = longest
    end
    return self.phase ~= before
end

--- Who is waited for after the end: { person, reason }, the longest first.
function Roll:awaited(at)
    local list = {}
    for _, person in pairs(self.people) do
        local limit, reason = self:waits(person)
        if limit and at < limit then
            list[#list + 1] = { person = person, reason = reason, limit = limit }
        end
    end
    table.sort(list, function(a, b)
        return a.limit > b.limit or a.limit == b.limit and a.person.guid < b.person.guid
    end)
    return list
end

-- The end ------------------------------------------------------------------------------

local function ahead(a, b)
    if a.choice ~= b.choice then
        return a.choice == "N"
    end
    return a.value > b.value
end

--- Who rolled, the best first; the rolls that came late stay at the bottom.
function Roll:ranking()
    local list = {}
    for _, person in pairs(self.people) do
        if person.value then
            list[#list + 1] = person
        end
    end
    table.sort(list, function(a, b)
        if (a.late ~= nil) ~= (b.late ~= nil) then
            return b.late ~= nil
        elseif a.choice ~= b.choice or a.value ~= b.value then
            return ahead(a, b)
        end
        return a.guid < b.guid
    end)
    return list
end

--- Who wins, and who is equal for what is left: { guid, ... }, { guid, ... }, the
--- pieces that these still play for.
function Roll:result()
    local list = {}
    for _, person in ipairs(self:ranking()) do
        if not person.late then
            list[#list + 1] = person
        end
    end
    local winners, tied = {}, {}
    local last = list[self.copies]
    if not last then
        for _, person in ipairs(list) do
            winners[#winners + 1] = person.guid
        end
        return winners, tied, 0
    end
    local equal = 0
    for _, person in ipairs(list) do
        if not ahead(person, last) and not ahead(last, person) then
            equal = equal + 1
            tied[equal] = person.guid
        elseif ahead(person, last) then
            winners[#winners + 1] = person.guid
        end
    end
    local left = self.copies - #winners
    if equal <= left then
        for _, guid in ipairs(tied) do
            winners[#winners + 1] = guid
        end
        return winners, {}, 0
    end
    return winners, tied, left
end
