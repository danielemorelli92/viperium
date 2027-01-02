local _, addon = ...
-- The rolls of an evening: who gives the loot starts one, everybody follows it,
-- and it ends with somebody who has the piece. LootRoll has the rules. The
-- player presses Need, Greed or Pass; the number is always the one of `/roll`.
local Night, Roll, Group, Wire = addon.LootNight, addon.LootRoll, addon.LootGroup, addon.LootWire
local hear = Night.hear

local again = 8 -- seconds without a number after which one may press again
local ending = 5 -- seconds left that the chat is told

--- The pieces that a roll for `piece` gives: the same one, from the same boss.
function Night:copies(piece)
    local list = {}
    for _, other in ipairs(self:pieces(piece.boss)) do
        if other.item == piece.item and other.state == "N" then
            list[#list + 1] = other
        end
    end
    return list
end

--- What is next for a piece: "roll", or "give" when it is spoken for: { guid, ... }
--- who it goes to, empty when who gives the loot chooses.
function Night:next(piece)
    local copies = self:copies(piece)
    if piece.kind == "H" then
        return "give", piece.holders or {}
    elseif piece.kind == "S" and #piece.holders <= #copies then
        return "give", piece.holders
    end
    return "roll"
end

-- Follows the lines of `/roll` only while they matter.
local function listen(self)
    local on = self.roll ~= nil
    if self.listening ~= on then
        self.listening = on
        if self.core.lootWatch then
            self.core.lootWatch(on)
        end
    end
end

--- Another evening has begun: the last roll was for pieces that it does not have.
function Night:forgetRolls()
    self.roll, self.outcome, self.tie, self.interrupted = nil, nil, nil, nil
    listen(self)
end

local function begin(self, row, people)
    local now = self.platform:time()
    local roll = Roll.new({
        id = row.roll,
        mode = row.mode == "F" and "F" or "S",
        copies = row.copies,
        people = people,
        at = now,
    })
    roll.piece, roll.tie, roll.kind = row.piece, row.mode == "T" or nil, row.mode
    roll.giver = self.masterGuid
    self.roll, self.outcome, self.serial = roll, nil, row.roll
    self.mine, self.lines = nil, nil
    listen(self)
    self:changed()
    return roll
end

-- What who gives the loot does -------------------------------------------------------------

-- Says which roll is going on: who follows it already takes no notice.
local function announce(self, roll, list)
    local night = self:data()
    local row = {
        night = night.id,
        piece = roll.piece,
        roll = roll.id,
        mode = roll.kind,
        copies = roll.copies,
        people = list,
    }
    self:send("P", row, true)
    for _, message in ipairs(Wire.others(row)) do
        self:send("U", message, true)
    end
end

local function tellStarted(self, roll, now)
    local passed = math.floor(math.max(0, now - (roll.endsAt - roll.seconds)))
    self:send("G", { roll = roll.id, seconds = roll.seconds, passed = math.min(600, passed) }, true)
end

-- The roll going on, for who comes back in the middle: its boss and its piece
-- before it, because they may have come meanwhile.
local function tellRoll(self, now)
    self.tellsRoll = nil
    local roll, night = self.roll, self:data()
    if not roll or roll.phase == "done" or not night then
        return
    end
    local piece = night.pieces[roll.piece]
    local boss, list = night.bosses[piece.boss], {}
    if boss then
        -- Unknown to who took over the loot while the evening was arriving.
        boss.night = night.id
        self:send("B", boss, true)
    end
    piece.night = night.id
    self:send("I", piece, true)
    if roll.mode ~= "F" then
        for guid, person in pairs(roll.people) do
            -- Who has rolled already must not see the buttons again.
            list[#list + 1] = not person.value and person.choice ~= "P" and guid or nil
        end
        table.sort(list)
    end
    announce(self, roll, list)
    if roll.phase ~= "shown" then
        tellStarted(self, roll, now)
    end
end

--- Why a roll cannot start now, nil when it can.
function Night:rollProblem()
    if not self:gives() then
        return "lootNotYou"
    elseif self.roll and self.roll.phase ~= "done" then
        return "lootBusy"
    elseif self.platform:silenced() then
        return "lootSilenced"
    end
end

--- Starts the roll for a piece among who may take part, or among `tied`, who
--- were equal in a roll that gives it as `how`.
function Night:startRoll(id, tied, how)
    local night = self:data()
    local piece, problem = night and night.pieces[id], self:rollProblem()
    if problem or not piece or piece.state ~= "N" then
        return problem or "lootGone"
    end
    self:review(piece.boss)
    local people, list, mode = {}, tied, tied and "T" or piece.kind
    if not tied then
        if piece.kind == "S" then
            list = piece.holders
        else
            mode, list = "F", {}
            people = self:everybody(piece)
        end
    end
    for _, guid in ipairs(list) do
        people[guid] = true
    end
    if not next(people) then
        return "lootNobody"
    end
    local roll = begin(self, {
        piece = id,
        roll = (self.serial or self.platform:serverTime() % 1000000) + 1,
        mode = mode,
        copies = #self:copies(piece),
    }, people)
    announce(self, roll, list)
    roll.how = how
    local members = self:group().byGuid
    for guid in pairs(people) do
        if self.heard[guid] or guid == self.core.character then
            roll.people[guid].heard = roll.shownAt
        end
        -- For a free piece the group does not wait for who was already offline.
        roll.people[guid].away = mode == "F" and members[guid] and not members[guid].online or nil
    end
    if tied then
        self:startNow()
    else
        self:tellComing(piece, roll)
    end
end

--- The seconds to roll, chosen by the player for when it gives the loot.
function Night:seconds()
    local chosen = self.core.settings and self.core.settings.lootSeconds
    for _, seconds in ipairs(Roll.choices) do
        if seconds == chosen then
            return seconds
        end
    end
    return Roll.seconds
end

--- Goes to the next choice.
function Night:changeSeconds()
    local now, choices = self:seconds(), Roll.choices
    for index, seconds in ipairs(choices) do
        if seconds == now then
            self.core.settings.lootSeconds = choices[index % #choices + 1]
            return
        end
    end
end

--- The time to roll begins.
function Night:startNow()
    local roll, now = self.roll, self.platform:time()
    roll:start(now, roll:lasting(self:seconds()))
    tellStarted(self, roll, now)
    self:tellStart(self:data().pieces[roll.piece], roll)
    self:changed()
end

--- Calls the roll off: the piece is still to give.
function Night:cancelRoll()
    local roll = self.roll
    if roll and self:gives() then
        self:send("E", { roll = roll.id, code = "X", rows = {} }, true)
    end
    self.roll, self.outcome = nil, nil
    listen(self)
    self:changed()
end

-- Whether a piece of the last roll has been handed over: its result stays.
local function handed(self)
    for _, id in ipairs(self.outcome and self.outcome.given or {}) do
        if self:data().pieces[id].state == "D" then
            return true
        end
    end
    return false
end

-- The pieces of the last roll are to give again.
local function takeBack(self)
    for _, id in ipairs(self.outcome and self.outcome.given or {}) do
        local piece = self:data().pieces[id]
        piece.state, piece.target, piece.how, piece.value = "N", nil, nil, nil
        self:write(piece)
    end
end

--- Rolls again for the pieces of the last roll, as if it had not been.
function Night:repeatRoll()
    local outcome = self.outcome
    if not outcome or not self:gives() then
        return "lootGone"
    elseif handed(self) then
        return "lootHanded"
    end
    takeBack(self)
    self:send("E", { roll = outcome.roll.id, code = "X", rows = {} }, true)
    self.roll, self.outcome = nil, nil
    return self:startRoll(outcome.given and outcome.given[1] or outcome.roll.piece)
end

--- Counts a roll that came late, moves one between Need and Greed, or no longer
--- waits for somebody.
function Night:judge(what, guid)
    local roll = self.roll
    if not roll or not self:gives() or roll.tieFollows then
        return
    elseif what ~= "leave" and handed(self) then
        return "lootHanded"
    end
    if what == "accept" and roll:accept(guid) or what == "turn" and roll:turn(guid) then
        if roll.phase == "done" then
            self:finish(true)
        end
    elseif what == "leave" then
        roll:leave(guid)
        self:tickRoll(self.platform:time())
    end
    self:changed()
end

--- Gives a piece to somebody: it is to hand over.
function Night:award(piece, guid, how, value)
    piece.state, piece.target, piece.how, piece.value = "W", guid, how, value
    piece.at = piece.at or self.platform:serverTime()
    local member = self:group().byGuid[guid]
    if member and not self.core.roster.members[guid] then
        local night = self:data()
        night.names = night.names or {}
        night.names[guid] = { name = member.name, classID = member.classID }
    end
    self:write(piece)
end

-- The last roll after a choice by hand: who has each of the pieces it gave. Of
-- two equal pieces only one may have changed.
local function outcomeByHand(self, id)
    local pieces, before = self:data().pieces, self.outcome or {}
    local given, rows = before.given or {}, before.rows or {}
    local winners, won = {}, {}
    if not addon.contains(given, id) then
        given[#given + 1] = id
    end
    for _, other in ipairs(given) do
        local target = pieces[other].target
        if target and not won[target] then
            winners[#winners + 1], won[target] = target, true
        end
    end
    for _, row in ipairs(rows) do
        row.mark = won[row.guid] and "W" or row.mark == "L" and "L" or "-"
    end
    self.outcome = {
        code = "W",
        roll = self.roll,
        rows = rows,
        winners = winners,
        given = given,
        ignored = #self.roll.ignored,
        byHand = true,
        at = self.platform:time(),
    }
    self:sendOutcome()
end

--- Chooses by hand who has the piece of the last roll, or any piece.
function Night:choose(id, guid, how)
    local piece = self:data() and self:data().pieces[id]
    if not self:gives() or not piece or piece.state == "D" then
        return "lootGone"
    end
    local roll = self.roll
    if roll and roll.piece == id and roll.phase ~= "done" then
        roll.phase = "done"
    end
    self:award(piece, guid, how or piece.kind == "H" and "H" or "M")
    if roll and roll.piece == id then
        outcomeByHand(self, id)
    end
    self:review(piece.boss)
    self:changed()
end

--- Nobody wants it: it goes to the guild.
function Night:toBank(id)
    local piece = self:data() and self:data().pieces[id]
    if self:gives() and piece and piece.state ~= "D" then
        piece.state, piece.target, piece.how, piece.value = "B", nil, "B", nil
        self:write(piece)
        -- The roll for another piece goes on.
        local roll = self.roll
        if roll and roll.piece == id and roll.phase ~= "done" then
            self:cancelRoll()
        elseif roll and roll.piece == id then
            self.roll, self.outcome = nil, nil
            listen(self)
        end
    end
end

function Night:sendOutcome()
    local outcome = self.outcome
    self:send(
        "E",
        { roll = outcome.roll.id, code = outcome.code, rows = outcome.rows, ignored = outcome.ignored },
        true
    )
end

-- The roll is over: the pieces have somebody, or who is equal rolls again. With
-- `anew` after a decision by hand, which may change who won.
function Night:finish(anew)
    local roll, night = self.roll, self:data()
    local piece = night.pieces[roll.piece]
    if anew then
        takeBack(self)
    end
    local winners, tied, left = roll:result()
    local marks, rows, given = {}, {}, {}
    local copies = self:copies(piece)
    for _, guid in ipairs(winners) do
        marks[guid] = "W"
    end
    for _, guid in ipairs(tied) do
        marks[guid] = "T"
    end
    for index, person in ipairs(roll:ranking()) do
        rows[index] = {
            guid = person.guid,
            choice = person.choice,
            value = person.value,
            mark = person.late and "L" or marks[person.guid] or "-",
            late = person.late,
        }
        if marks[person.guid] == "W" and copies[#given + 1] then
            local own = copies[#given + 1]
            given[#given + 1] = own.id
            self:award(own, person.guid, roll.how or roll.mode == "S" and "S" or person.choice, person.value)
        end
    end
    local blind = #rows == 0 and roll:blind()
    self.outcome = {
        code = blind and "H" or left > 0 and "T" or #winners > 0 and "W" or "N",
        roll = roll,
        rows = rows,
        winners = winners,
        tied = tied,
        given = given,
        ignored = #roll.ignored,
        at = self.platform:time(),
    }
    self:sendOutcome()
    if left > 0 then
        roll.tieFollows = true
        local how = roll.how or roll.mode == "S" and "S" or roll.people[tied[1]].choice
        self.tie = { among = tied, at = self.platform:time() + 3, how = how }
        for _, other in ipairs(copies) do
            if other.state == "N" then
                self.tie.piece = other.id
                break
            end
        end
    elseif #winners == 0 and not blind then
        if piece.kind == "S" then
            -- Who had reserved it does not want it: now it is for everybody.
            for _, other in ipairs(copies) do
                other.opened = true
            end
        else
            for _, other in ipairs(copies) do
                other.how = "X"
                self:write(other)
            end
        end
    end
    self:tellOutcome(piece)
    self:review(piece.boss)
    self:changed()
end

-- What the player does ---------------------------------------------------------------------------

--- Whether the player takes part in the roll.
function Night:playing()
    local person = self.roll and self.roll.people[self.core.character]
    return person ~= nil, person
end

--- Whether the player may press now.
function Night:canPress()
    local plays, person = self:playing()
    local roll = self.roll
    if not plays or person.value or roll.phase ~= "open" and roll.phase ~= "waiting" then
        return false
    end
    local mine = self.mine
    return not mine or mine.choice ~= "P" and self.platform:time() - mine.at >= again
end

--- Need ("N"), Greed ("G") or Pass ("P"): the moment is kept, the group is told
--- and `/roll` leaves; the number comes back from the server.
function Night:press(choice)
    if not self:canPress() then
        return false
    end
    local roll, now = self.roll, self.platform:time()
    local after = math.floor(now - roll.startedAt)
    -- Who pressed before keeps the first moment.
    self.mine = { choice = choice, at = now, after = self.mine and self.mine.after or after }
    if roll.mode == "S" and choice == "G" then
        self.mine.choice = "N"
    end
    self:send(
        "K",
        { roll = roll.id, choice = self.mine.choice, after = math.min(600, self.mine.after) },
        true
    )
    roll:signal(self.core.character, now, self.mine.choice, self.mine.after)
    if choice ~= "P" then
        self.mine.failed = not Group.roll(self.platform) or nil
    end
    self:changed()
    return true
end

--- A line of the system: a number of `/roll`, or one the client hides.
function Night:systemLine(text)
    local roll, platform = self.roll, self.platform
    if not roll then
        return
    end
    local secret = platform.api.issecretvalue
    if secret and secret(text) then
        if roll.phase == "shown" then
            return
        end
        roll:unread()
        -- Not to be read, nor compared: whose line it is nobody can tell. The
        -- client may still write it in a window.
        self.lines = self.lines or {}
        self.lines[#self.lines + 1] = text
        if self.mine and self.mine.choice ~= "P" and not self.mine.shown then
            self.mine.hidden, self.mine.shown = true, platform:time()
        end
        self:changed()
        return
    end
    local read = Group.readRoll(platform, text)
    local member = read and Group.byName(self:group(), read.name)
    if not member then
        return
    end
    local verdict = roll:rolled(member.guid, read.value, read.low, read.high, platform:time())
    if verdict == "late" and roll.phase == "done" and self:gives() and self.outcome then
        local person = roll.people[member.guid]
        local rows = self.outcome.rows
        rows[#rows + 1] = {
            guid = member.guid,
            choice = person.choice,
            value = person.value,
            mark = "L",
            late = person.late,
        }
        self:sendOutcome()
    end
    if member.guid == self.core.character and (verdict == "taken" or verdict == "late") then
        self.mine = self.mine or { choice = "N", at = platform:time(), after = 0 }
        self.mine.shown = platform:time()
    end
    self:changed()
end

-- What arrives -----------------------------------------------------------------------------------------

function hear.P(self, _, row)
    local night = self:data()
    local known = self.roll or self.outcome and self.outcome.roll
    if known and known.id == row.roll then
        return
    elseif not night or night.id ~= row.night or not night.pieces[row.piece] then
        self:ask()
        return
    end
    local people = {}
    if row.mode == "F" then
        people = self:everybody(night.pieces[row.piece])
    end
    for _, guid in ipairs(row.people) do
        people[guid] = true
    end
    local roll = begin(self, row, people)
    if roll.people[self.core.character] then
        self:send("K", { roll = roll.id }, true)
        self.beatAt = self.platform:time() + Roll.beat
    end
end

function hear.U(self, _, row)
    local roll = self.roll
    if roll and roll.id == row.roll then
        for _, guid in ipairs(row.people) do
            if not roll.people[guid] then
                roll.people[guid] = { guid = guid }
                roll.count = roll.count + 1
            end
        end
        self:changed()
    end
end

function hear.G(self, _, row, now)
    if self.roll and self.roll.id == row.roll then
        self.roll:start(now - row.passed, row.seconds)
        self:changed()
    end
end

function hear.K(self, sender, row, now)
    local roll = self.roll
    if not roll or roll.id ~= row.roll then
        return
    elseif self:gives() and not roll.people[sender] then
        -- For a free piece each client works out who may roll: who was not there
        -- when the boss fell learns it from here.
        self:send("W", { roll = roll.id, reason = "out", seconds = 0, guid = sender }, true)
        return
    end
    roll:signal(sender, now, row.choice, row.after)
    if row.choice then
        self:changed()
    end
end

function hear.W(self, _, row, now)
    local roll = self.roll
    if roll and roll.id == row.roll and row.reason == "out" then
        roll.count = roll.count - (roll.people[row.guid] and 1 or 0)
        roll.people[row.guid] = nil
        self:changed()
    elseif roll and roll.id == row.roll then
        self.wait = { reason = row.reason, guid = row.guid, till = now + row.seconds }
        if row.reason == "still" and self.roll.phase == "open" then
            self.roll.endsAt = now + row.seconds
        end
        self:changed()
    end
end

function hear.E(self, _, row, now)
    local roll = self.roll or self.outcome and self.outcome.roll
    if not roll or roll.id ~= row.roll then
        return
    end
    if row.code == "X" then
        self.roll, self.outcome = nil, nil
        listen(self)
        self:changed()
        return
    end
    roll.phase = "done"
    local winners, tied = {}, {}
    for _, entry in ipairs(row.rows) do
        if entry.mark == "W" then
            winners[#winners + 1] = entry.guid
        elseif entry.mark == "T" then
            tied[#tied + 1] = entry.guid
        end
    end
    -- What this client saw completes the best ones it was told.
    local told = {}
    for _, entry in ipairs(row.rows) do
        told[entry.guid] = true
    end
    local own = roll.people[self.core.character]
    if own and own.value and not told[self.core.character] then
        row.rows[#row.rows + 1] =
            { guid = own.guid, choice = own.choice, value = own.value, mark = own.late and "L" or "-" }
    end
    self.outcome = {
        code = row.code,
        roll = roll,
        rows = row.rows,
        winners = winners,
        tied = tied,
        ignored = row.ignored,
        at = now,
    }
    self:changed()
end

-- Time --------------------------------------------------------------------------------------------------------

--- A boss begins: nobody rolls in a fight. The piece waits.
function Night:fight()
    if self.roll and self.roll.phase ~= "done" then
        self.interrupted = self:gives() and self.roll.piece or nil
        if self:gives() then
            -- For who is out of the fight and still sees it; it leaves when it can.
            self:send("E", { roll = self.roll.id, code = "X", rows = {} }, true)
        end
        self.roll, self.outcome, self.tie = nil, nil, nil
        listen(self)
        self:changed()
    end
end

local function online(self)
    local members = self:group()
    return function(guid)
        local member = members.byGuid[guid]
        return member ~= nil and member.online
    end
end

-- The signal of who has still to choose.
local function beat(self, now)
    local plays, person = self:playing()
    local roll = self.roll
    if not plays or roll.phase == "done" or person.value or person.choice == "P" then
        return
    end
    if self:gives() then
        roll:signal(self.core.character, now)
    end
    if now >= (self.beatAt or 0) then
        self.beatAt = now + Roll.beat
        local mine = self.mine
        self:send("K", { roll = roll.id, choice = mine and mine.choice, after = mine and mine.after }, true)
    end
end

-- Tells the others who is waited for, when it changes.
local function tellWaiting(self, now)
    local roll = self.roll
    local awaited = roll.phase == "waiting" and roll:awaited(now)[1]
    local row
    if awaited then
        row = {
            roll = roll.id,
            reason = awaited.reason,
            seconds = math.max(0, math.ceil(awaited.limit - now)),
            guid = awaited.person.guid,
        }
    elseif roll.still then
        row = { roll = roll.id, reason = "still", seconds = math.min(90, math.ceil(roll.endsAt - now)) }
    end
    local key = row and row.reason .. (row.guid or "")
    if row and (roll.toldWait ~= key or row.reason == "still" and now >= (self.stillAt or 0)) then
        self.stillAt = now + 2
        self:send("W", row, true)
    end
    roll.toldWait = key
    self.wait = row and { reason = row.reason, guid = row.guid, till = now + row.seconds } or nil
end

function Night:tickRoll(now)
    if self.tie and now >= self.tie.at then
        local tie = self.tie
        self.tie, self.roll = nil, nil
        self:startRoll(tie.piece, tie.among, tie.how)
        return
    end
    local roll = self.roll
    if not roll then
        self.tellsRoll = nil
        return
    elseif self.tellsRoll then
        tellRoll(self, now)
    end
    if roll.giver ~= self.masterGuid then
        -- Who gave the loot is gone or has changed: the piece waits.
        self.roll, self.outcome, self.tie = nil, nil, nil
        listen(self)
        self:changed()
        return
    end
    beat(self, now)
    if not self:gives() then
        -- A roll nobody closed: its last word was lost.
        if roll.phase ~= "done" and now > (roll.endsAt or roll.startsAt + 30) + Roll.absence + 30 then
            self.roll = nil
            listen(self)
            self:changed()
        end
        return
    end
    if roll.phase == "shown" then
        if now >= roll.startsAt then
            self:startNow()
        end
    elseif roll.phase ~= "done" then
        roll:check(now, online(self))
        if roll.phase == "open" and not roll.toldEnd and roll.endsAt - now <= ending then
            roll.toldEnd = true
            self:tellEnding(ending)
        end
        tellWaiting(self, now)
        if roll.phase == "done" then
            self:finish()
        end
        self:changed()
    end
end
