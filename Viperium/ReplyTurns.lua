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
    return setmetatable({ core = core, answer = answer, waiting = {}, nextTurn = 0 }, Turns)
end

function Turns:ask(sender, now, at)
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
}

-- Who is online now and was not all along since the silence began.
local function arrivals(core, present)
    local list = {}
    for guid, member in pairs(core.roster.members) do
        local here = guid == core.character or addon.RosterReader.away(member) or present[guid]
        -- A packet from them since then: they have been heard and answered.
        if not here and not core.sync.peers[guid] then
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

local function answer(core, newcomers, now)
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
            addon.guard(queue.ask, queue, guid, now, at)
        end
    end
end

local function ask(core)
    core:discover()
    core.recipes:touch()
    core.competitions.nextProbe = 0
    core.competitions:touch(true)
    if core.gearOffers.outbox and core.roster.size > 1 then
        core.gearOffers.outbox:enqueue({ "H" })
    end
    for _, key in ipairs({ "calendar", "groups", "announcements", "crafting", "discord", "wishes" }) do
        local transport = core[key].transport
        if transport then
            transport:enqueue({ "H" })
        end
    end
end

--- Called at each tick; true while nothing may be sent.
function Silence.tick(core, now)
    local platform, state = core.platform, core.silence
    if not state or state.sync ~= core.sync then
        state = { sync = core.sync }
        core.silence = state
    end
    if platform:silenced() then
        if not state.present or state.roster ~= core.roster then
            state.present, state.roster = online(core, state.present), core.roster
        end
        state.missed, state.answerAt = true, nil
        return true
    end
    if state.present then
        -- Everybody comes out of the fight together, so not all at once.
        state.answerAt = state.answerAt or now + 1 + platform.jitter()
        if now >= state.answerAt then
            local newcomers = arrivals(core, state.present)
            state.present, state.roster, state.answerAt = nil, nil, nil
            if #newcomers > 0 then
                answer(core, newcomers, now)
            end
        end
    end
    -- Once for each visit, not after each boss: a whole raid would ask together.
    if state.missed and platform:read(platform.api.IsInInstance) ~= true then
        state.missed, state.askAt = nil, state.askAt or now + 5 + platform.jitter() * 13.75
    end
    if state.askAt and now >= state.askAt then
        state.askAt = nil
        ask(core)
    end
    return false
end
