local _, addon = ...
local Turns = {}
Turns.__index = Turns
addon.ReplyTurns = Turns

-- Who logs in asks the guild for what it missed, and a service pauses between
-- two answers. Who asks during the pause keeps its place, with the time of the
-- question: members who log in together are all served, one after the other.

--- `answer(sender, now, at, since)` returns `false` when it must be called
--- again later, because the service is in its pause or could not finish.
function Turns.new(core, answer)
    return setmetatable({ core = core, answer = answer, waiting = {}, heard = {}, nextTurn = 0 }, Turns)
end

function Turns:ask(sender, now, at)
    self.heard[sender] = now
    if self.answer(sender, now, at, at) == false then
        self.waiting[sender] = at
    end
end

function Turns:tick(now)
    if not next(self.waiting) or now < self.nextTurn then
        return
    end
    self.nextTurn = now + 1
    local roster, at = self.core.roster, self.core.platform:serverTime()
    for sender, since in pairs(at and self.waiting or {}) do
        local member = roster and roster.members[sender]
        if not member or addon.RosterReader.away(member) or self.answer(sender, now, at, since) ~= false then
            self.waiting[sender] = nil
            return
        end
    end
end

-- During a boss or a battleground the client lets no addon speak or hear
-- (Platform:silenced). Nothing is sent meanwhile, so nobody spends the attempts.
-- Two things are lost: the questions of who logged in, answered as soon as the
-- silence ends, and what the guild said, asked again once out of the instance.
-- Who was fighting too did not hear that question, so who comes out says when it
-- heard nothing ("Z|from|to|from|to", on the calendar's prefix), and who asked
-- meanwhile and had no answer whispers "Z" to have one.
local Silence = {}
addon.Silence = Silence

-- The services that ask the guild with "H" and answer who does.
local asking = {
    "calendar",
    "groups",
    "competitions",
    "announcements",
    "crafting",
    "recipes",
    "gearOffers",
    "discord",
    "wishes",
    "raidRoster",
    "raidReport",
}

-- Who is online now and was not all along since the silence began.
local function arrivals(core, present)
    local list = {}
    for guid, member in pairs(core.roster.members) do
        local here = guid == core.character or addon.RosterReader.away(member) or present[guid]
        if not here then
            list[#list + 1] = guid
        end
    end
    return list
end

-- Members seen online; `known` keeps only those who were there before too.
local function online(core, known)
    local present = {}
    for guid, member in pairs(core.roster.members) do
        present[guid] = (not known or known[guid]) and not addon.RosterReader.away(member) or nil
    end
    return present
end

-- `since` is when the silence ended: who asked after it is not answered twice.
local function answer(core, newcomers, now, since)
    local sync, at = core.sync, core.platform:serverTime()
    -- One packet tells all of them that this client is here.
    if sync.announced then
        sync:enqueue("B", sync.announced, nil, now, now + 24)
    end
    sync:announce(now)
    for _, key in ipairs(at and asking or {}) do
        local service = core[key]
        local queue = service.turns or service.transport and service.transport.turns
        for _, guid in ipairs(queue and newcomers or {}) do
            if (queue.heard[guid] or 0) < since then
                addon.guard(queue.ask, queue, guid, now, at)
            end
        end
    end
    local races = core.competitions
    for _, guid in ipairs(races.transport and races:ready() and newcomers or {}) do
        addon.guard(races.tournaments.recover, races.tournaments, nil, guid, now, "GUILD")
    end
end

local function ask(core, state)
    if core.calendar.transport and #state.spans > 0 then
        core.calendar.transport:enqueue({ "Z|" .. table.concat(state.spans, "|") }, nil, false)
    end
    state.spans = {}
    core:discover()
    core.recipes:touch()
    core.competitions.nextProbe = 0
    core.competitions:touch(true)
    -- The tournaments have a question of their own.
    core.competitions.tournaments:start(core.platform:time())
    if core.gearOffers.outbox and core.roster.size > 1 then
        core.gearOffers.outbox:enqueue({ "H" })
    end
    for _, key in ipairs({
        "calendar",
        "groups",
        "announcements",
        "crafting",
        "discord",
        "wishes",
        "raidRoster",
    }) do
        local transport = core[key].transport
        if transport then
            transport:enqueue({ "H" })
        end
    end
    -- It says what it knows: only who knows better answers.
    core.raidReport:again(core.platform:time())
end

-- As many as fit in a packet of 224 bytes, and the seconds a packet may be on its way.
local maxSpans, late = 10, 10

-- From when to when this client heard nothing, while it is in an instance.
local function remember(state, at)
    local spans = state.spans
    if at and state.from and #spans < 2 * maxSpans then
        spans[#spans + 1], spans[#spans + 2] = ("%d"):format(state.from), ("%d"):format(at)
    elseif at and state.from then
        -- A night of many attempts: the last one goes on, the pauses with it.
        spans[#spans] = ("%d"):format(at)
    end
    state.from = nil
end

local function current(core)
    local state = core.silence
    if not state or state.sync ~= core.sync then
        state = { sync = core.sync, spans = {}, told = {}, asked = {} }
        core.silence = state
    end
    return state
end

--- This client asks the guild what it missed of the service with this prefix.
function Silence.asks(core, prefix)
    local state = current(core)
    state.asked[prefix] = core.platform:serverTime()
    state.askedAt, state.told = core.platform:time(), {}
end

-- Whether one of the questions came while somebody heard nothing. Each waits its turn
-- to leave, so it may have come after the fight began. The services ask at different
-- moments: the last question alone would hide that an earlier one was lost.
local function lost(state, from, to)
    for _, at in pairs(state.asked) do
        if at + late >= from and at <= to then
            return true
        end
    end
    return false
end

--- Called with what arrives; true when it was a packet "Z".
function Silence.receive(core, prefix, message, channel, sender, now)
    local state = current(core)
    if message == "Z" and channel == "WHISPER" then
        if core.roster then
            answer(core, { sender }, now, now)
        end
        return true
    elseif
        channel == "WHISPER"
        and prefix == addon.CalendarWire.prefix
        and state.askedAt
        and now >= state.askedAt + late
    then
        -- It answers the question: what comes at once may have left before it, and only
        -- the calendar whispers nothing else.
        state.told[sender] = true
    end
    local spans = channel == "GUILD" and message:match("^Z|([%d|]+)$")
    if not spans then
        return false
    end
    local calendar = core.calendar.transport
    for from, to in spans:gmatch("(%d+)|(%d+)") do
        if calendar and lost(state, tonumber(from), tonumber(to)) then
            if not state.told[sender] then
                state.told[sender] = true
                calendar:enqueue({ "Z" }, sender)
            end
            break
        end
    end
    return true
end

--- Called at each tick; true while nothing may be sent.
function Silence.tick(core, now)
    local platform, state = core.platform, current(core)
    if platform:silenced() then
        if not state.present or state.roster ~= core.roster then
            state.present, state.roster = online(core, state.present), core.roster
        end
        state.missed, state.answerAt, state.over = true, nil, nil
        state.from = state.from or platform:serverTime()
        return true
    end
    if state.from and core.recruiting then
        core.recruiting:hearAgain(now)
    end
    remember(state, platform:serverTime())
    if state.present then
        -- Everybody comes out of the fight together, so not all at once.
        state.over = state.over or now
        state.answerAt = state.answerAt or now + 1 + platform.jitter()
        if now >= state.answerAt then
            local newcomers = arrivals(core, state.present)
            local over = state.over
            state.present, state.roster, state.answerAt, state.over = nil, nil, nil, nil
            if #newcomers > 0 then
                answer(core, newcomers, now, over)
            end
        end
    end
    -- Once for each visit, not after each boss: a whole raid would ask together.
    if state.missed and platform:read(platform.api.IsInInstance) ~= true then
        state.missed, state.askAt = nil, state.askAt or now + 5 + platform.jitter() * 13.75
    end
    if state.askAt and now >= state.askAt then
        state.askAt = nil
        ask(core, state)
    end
    return false
end
