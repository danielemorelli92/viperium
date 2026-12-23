local _, addon = ...
local Gains = {}
Gains.__index = Gains
addon.ReputationGains = Gains

-- Which reputation rewards improve the character, for the Home suggestions:
-- a few comparisons for each refresh of the page, never while it is closed.
-- The last complete result stays in use while a new pass runs, so rows do
-- not come and go when the equipment changes.
local perStep, budget, maximumTries = 12, 4, 20
-- Seconds Home must stay open first: passing through it costs nothing.
local settle, gap = 1, 2

function Gains.new(core)
    return setmetatable({ core = core }, Gains)
end

function Gains:restart(service, level)
    if self.owner ~= self.core.character then
        self.result = nil
    end
    self.service, self.revision = service, service.personalRevision
    self.owner, self.level = self.core.character, level
    self.items, self.found, self.tries, self.loadout = nil, {}, {}, nil
end

--- Compares the next rewards. `rows` and `context` come from
--- ReputationGuide.read. Returns { [item] = { name, delta, comparison } } of
--- the last complete pass (nil before the first), and whether it is new.
function Gains:step(rows, context)
    local core = self.core
    -- The Per me search of the login goes first.
    if core.preload and core.preload.started and not core.preload:idle() then
        return self.owner == core.character and self.result or nil, false
    end
    local now = core.platform:time()
    if type(now) == "number" then
        if not self.seenAt or now < self.seenAt or now - self.seenAt > gap then
            self.openedAt = now
        end
        self.seenAt = now
        if now - self.openedAt < settle then
            return self.owner == core.character and self.result or nil, false
        end
    end
    local service = core.upgrades
    local member = core.roster and core.roster.members[core.character]
    if not service or not member or (core.profiles and core.profiles.equipmentComparisonPending) then
        return self.owner == core.character and self.result or nil, false
    end
    if
        self.service ~= service
        or self.revision ~= service.personalRevision
        or self.owner ~= core.character
        or self.level ~= context.level
    then
        self:restart(service, context.level)
    end
    if self.done == self.found then
        return self.result, false
    end
    self.loadout = self.loadout or service:loadout(member)
    if not self.loadout then
        return self.result, false
    end
    self.items = self.items or addon.ReputationGuide.candidates(rows, context)
    local platform = core.platform
    local timer = platform.api.debugprofilestop
    local started = platform:read(timer)
    local waiting = {}
    for _ = 1, math.min(perStep, #self.items) do
        local item = table.remove(self.items, 1)
        local comparison, problem, candidate = service:measure(item, self.loadout)
        local tries = (self.tries[item] or 0) + 1
        self.tries[item] = tries
        if comparison and candidate and candidate.name and addon.Upgrade.isRecommendation(comparison) then
            self.found[item] = { name = candidate.name, delta = comparison.delta, comparison = comparison }
        elseif problem == "upgradeLoading" and tries < maximumTries then
            waiting[#waiting + 1] = item
        end
        local elapsed = started and platform:read(timer)
        if elapsed and elapsed - started >= budget then
            break
        end
    end
    for _, item in ipairs(waiting) do
        self.items[#self.items + 1] = item
    end
    if #self.items > 0 then
        return self.result, false
    end
    self.result, self.done = self.found, self.found
    return self.result, true
end
