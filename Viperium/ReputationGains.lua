local _, addon = ...
local Gains = {}
Gains.__index = Gains
addon.ReputationGains = Gains

-- Which reputation rewards improve the character, for the Home suggestions.
-- One object for the session (core.reputationGains): the login preload runs
-- the first pass (Preload step "reputations"), then Core:tick keeps it
-- current in the background, out of combat, after a level-up, new gear or a
-- new build. Home only reads the result. The last complete result stays in
-- use while a new pass runs, so rows do not come and go when the equipment
-- changes. A standing change (UPDATE_FACTION) compares nothing again: the
-- items to compare do not depend on standings, only the choice of one item
-- per reputation does (ReputationGuide.upgrades, made at each draw).
-- Comparisons go through the Upgrades service, whose item reads come from
-- ReadCache when saved.

-- Background slices: items and milliseconds per tick.
local perStep, budget = 12, 4
-- An item the client has not sent yet is asked again after `retryGap`
-- seconds, at most `maximumTries` times in one pass.
local maximumTries, retryGap = 20, 0.5

Gains.perStep, Gains.budget = perStep, budget

function Gains.new(core)
    return setmetatable({ core = core, revision = 0 }, Gains)
end

function Gains:restart(service, level)
    if self.owner ~= self.core.character then
        self.result = nil
        self.revision = self.revision + 1
    end
    self.service, self.passRevision = service, service.personalRevision
    self.owner, self.level = self.core.character, level
    self.items, self.found, self.tries, self.retryAt, self.loadout = nil, {}, {}, {}, nil
    self.done = nil
end

--- The last complete result for the active character, or nil before its
--- first pass: { [item] = { name, delta, comparison } }.
function Gains:current()
    if self.owner ~= self.core.character then
        return nil
    end
    return self.result
end

-- The service and member when a comparison can run now.
function Gains:inputs()
    local core = self.core
    local service = core.upgrades
    local member = core.roster and core.roster.members and core.roster.members[core.character]
    if not service or not member or (core.profiles and core.profiles.equipmentComparisonPending) then
        return nil
    end
    return service, member
end

-- Starts a new pass when the character, the gear or build, or the level
-- changed since the current one.
function Gains:follow(service, context)
    if
        self.service ~= service
        or self.passRevision ~= service.personalRevision
        or self.owner ~= self.core.character
        or self.level ~= context.level
    then
        self:restart(service, context.level)
    end
end

--- Whether a pass is due or running for `context` (nil while the inputs
--- are not ready: the gear being read, no roster row yet).
function Gains:pending(context)
    local service = self:inputs()
    if not service or not context then
        return nil
    end
    if
        self.service ~= service
        or self.passRevision ~= service.personalRevision
        or self.owner ~= self.core.character
        or self.level ~= context.level
    then
        return true
    end
    return self.done ~= self.found
end

--- Compares the next rewards: at most `limit` items (default 12) within
--- `milliseconds` of profile time (default 4). `rows` and `context` come
--- from ReputationGuide.read. Returns the current result (see current) and
--- whether a pass ended with this call.
function Gains:step(rows, context, limit, milliseconds)
    local core = self.core
    local service, member = self:inputs()
    if not service or not rows or not context then
        return self:current(), false
    end
    self:follow(service, context)
    if self.done == self.found then
        return self.result, false
    end
    if not self.loadout then
        self.loadout = service:loadoutOwned(member)
        self.second, self.activeLabel = addon.DungeonLoot.second(service, member, self.loadout)
    end
    if not self.loadout then
        return self.result, false
    end
    self.items = self.items or addon.ReputationGuide.candidates(rows, context)
    local platform = core.platform
    local timer = platform.api.debugprofilestop
    local started = platform:read(timer)
    local now = platform:time()
    now = type(now) == "number" and now or nil
    local waiting = {}
    local count, measured = #self.items, 0
    for _ = 1, count do
        if measured >= (limit or perStep) then
            break
        end
        local item = table.remove(self.items, 1)
        local due = self.retryAt[item]
        if due and now and now < due then
            waiting[#waiting + 1] = item
        else
            measured = measured + 1
            local comparison, problem, candidate = service:measure(item, self.loadout)
            local tries = (self.tries[item] or 0) + 1
            self.tries[item] = tries
            -- With two builds the reward counts for the one it improves most.
            local gain = addon.Upgrade.isRecommendation(comparison) and comparison or nil
            local build = gain and self.activeLabel
            if self.second and problem ~= "upgradeLoading" then
                local paired = service:measure(item, self.second.loadout)
                if
                    addon.Upgrade.isRecommendation(paired)
                    and (not gain or (paired.gainPercent or 0) > (gain.gainPercent or 0))
                then
                    gain, build = paired, self.second.label
                end
            end
            if gain and candidate and candidate.name then
                self.found[item] =
                    { name = candidate.name, delta = gain.delta, comparison = gain, build = build }
            elseif problem == "upgradeLoading" and tries < maximumTries then
                self.retryAt[item] = now and now + retryGap or nil
                waiting[#waiting + 1] = item
            end
            local elapsed = started and platform:read(timer)
            if elapsed and elapsed - started >= (milliseconds or budget) then
                break
            end
        end
    end
    for _, item in ipairs(waiting) do
        self.items[#self.items + 1] = item
    end
    if #self.items > 0 then
        return self.result, false
    end
    self.result, self.done = self.found, self.found
    self.revision = self.revision + 1
    return self.result, true
end

--- One background slice (Core:tick): only once the login preload is over,
--- never in combat, and only when a pass is due.
function Gains:background()
    local core = self.core
    local preload = core.preload
    if preload and (preload:running() or (preload.started and preload:inCombat())) then
        return
    end
    -- The standings are read only when there is something to compare: every
    -- kill changes one of them, and reading all of them again costs a frame.
    local level = core.platform:read(core.platform.api.UnitLevel, "player")
    if not addon.isInteger(level, 1, 65535) or not self:pending({ level = level }) then
        return
    end
    local rows, context = addon.ReputationGuide.read(core)
    if rows then
        self:step(rows, context)
    end
end
