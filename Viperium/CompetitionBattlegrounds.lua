local _, addon = ...
-- The races of battlegrounds: the Honor, the honorable kills and the wins of
-- this character, as BattlegroundHonor.lua reads them.
local Model, Service = addon.CompetitionModel, addon.Competitions

-- Battleground competitions. Each participant's client adds the Honor,
-- honorable kills and wins it observes inside a battleground to a run kept
-- per competition and character. The run becomes ledger entries when the
-- player leaves the battleground or the competition ends, so one match costs
-- a few ledger entries rather than one per kill.
local battlegroundFields = { "honor", "wins", "kills" }
Service.battlegroundRunLimit = 25000
-- In a race that counts its battlegrounds, a player seen outside for less
-- than this before the match is over is still in the same one.
Service.battlegroundGrace = 20

-- Battleground competitions that `me` joined and that are open at `at`.
function Service:battlegroundRecords(at)
    local me, rows = self.core.character, {}
    if not at or not self:ready() then
        return rows
    end
    for _, record in pairs(self:data() or {}) do
        local row, player = record.event, record.players[me]
        if
            row.kind == Model.battleground
            and player
            and not record.cancelled
            and not record.seal
            and at >= row.start
            and at >= player.at
            and at < Model.limit(row)
        then
            rows[#rows + 1] = record
        end
    end
    return rows
end

--- The open run of this character in a race that counts its battlegrounds,
--- opened on the first look inside one. Nil when the character has played them
--- all or the match was already giving Honor before the race or the enrolment.
function Service:matchRun(record, at)
    local me = self.core.character
    local run = record.honorRuns and record.honorRuns[me]
    if run then
        return run
    end
    local early = self.visitGain
    if
        self:matchesPlayed(record) >= record.event.matches
        or (early and early < math.max(record.event.start, record.players[me].at))
    then
        return nil
    end
    record.honorRuns = record.honorRuns or {}
    run = { first = at, honor = 0, kills = 0, wins = 0, at = {} }
    record.honorRuns[me] = run
    return run
end

--- The match ended: leaving now closes its run without waiting.
function Service:battlegroundOver(at)
    for _, record in ipairs(self:battlegroundRecords(at)) do
        local run = record.honorRuns and record.honorRuns[self.core.character]
        if run and record.event.matches then
            run.over = true
        end
    end
end

--- Adds an observation made inside a battleground at server time `at`:
--- `field` is "honor", "kills" or "wins". A win counts once per run.
--- `instance` is the battleground's instance ID, or nil when the client did
--- not report it: a competition limited to one battleground then takes
--- nothing. Returns the number of competitions that took the gain, the number
--- of limited competitions skipped for an unknown instance and the number
--- skipped because the player is in another battleground.
function Service:battlegroundGain(field, amount, at, instance)
    local index = Model.battlegroundRules[field == "wins" and "win" or field == "kills" and "kill" or field]
    if not index or not addon.isInteger(amount, 1, Service.battlegroundRunLimit) then
        return 0, 0, 0
    end
    local me, taken, unknown, elsewhere = self.core.character, 0, 0, 0
    for _, record in ipairs(self:battlegroundRecords(at)) do
        local zone = record.event.zone
        if zone ~= Model.anyBattleground and instance == nil then
            unknown = unknown + 1
        elseif zone ~= Model.anyBattleground and zone ~= instance then
            elsewhere = elsewhere + 1
        elseif Model.rule(record.event, index) then
            local run
            if record.event.matches then
                run = self:matchRun(record, at)
            else
                record.honorRuns = record.honorRuns or {}
                run = record.honorRuns[me] or { first = at, honor = 0, kills = 0, wins = 0, at = {} }
            end
            if run and not (field == "wins" and run.wins > 0) then
                run[field] = math.min(run[field] + amount, Service.battlegroundRunLimit)
                run.at[field] = at
                record.honorRuns[me] = run
                taken = taken + 1
            end
        elseif record.event.matches then
            -- No points for this, but the battleground was played.
            local run = self:matchRun(record, at)
            if run then
                run.active = true
            end
        end
    end
    if not self.visitGain then
        self.visitGain = at
    end
    return taken, unknown, elsewhere
end

--- Turns the character's open run of one competition into ledger entries.
--- Each entry carries at most 1000 units, the wire limit for an amount.
function Service:flushBattleground(record)
    local me = self.core.character
    local run = record.honorRuns and record.honorRuns[me]
    if not run then
        return false
    end
    record.honorRuns[me] = nil
    if not next(record.honorRuns) then
        record.honorRuns = nil
    end
    local submitted, match = false, nil
    if record.event.matches then
        -- A battleground left without any Honor before its end does not count:
        -- it never started, or the player only looked in.
        local scored = run.active or run.honor > 0 or run.kills > 0 or run.wins > 0
        match = self:matchesPlayed(record) + 1
        if not (scored or run.over) or match > record.event.matches then
            return false
        end
        record.matchesPlayed = record.matchesPlayed or {}
        record.matchesPlayed[me] = match
    end
    for rule, field in ipairs(battlegroundFields) do
        local total, observed = run[field], run.at[field]
        local chunk = 0
        while addon.isInteger(total, 1, Service.battlegroundRunLimit) and observed do
            chunk = chunk + 1
            local amount = math.min(total, 1000)
            local evidence = ("battleground:%d:%d:%d"):format(run.first, rule, chunk)
            submitted = self:submitNative(record, rule, amount, observed, evidence, nil, match) or submitted
            total = total - amount
        end
    end
    if match and not submitted then
        local evidence = ("battleground:%d:played"):format(run.first)
        submitted = self:submitNative(record, 0, 0, run.first, evidence, nil, match)
    end
    return submitted
end

local function covers(zone, instance)
    return zone == Model.anyBattleground or zone == instance
end

-- Whether the run of a race that counts its battlegrounds is still the match
-- the player is in. `entered` is true after a loading screen that is not a
-- login or a reload: after the end of a match it leads to another place.
local function sameMatch(run, at, inside, entered)
    if run.over then
        return inside and not entered
    end
    if run.outside and at - run.outside >= Service.battlegroundGrace then
        return false
    end
    run.outside = not inside and (run.outside or at) or nil
    return true
end

--- Closes the runs that can no longer grow: every run once the player is
--- outside a battleground, and the run of a competition that has ended. A
--- race that counts its battlegrounds opens a run for the one the player is in.
function Service:maintainBattleground(at, inside, instance, entered)
    local me = self.core.character
    if not at or not self:ready() then
        return
    end
    if not inside or entered then
        self.visitGain = nil
    end
    for _, record in pairs(self:data() or {}) do
        local run = record.honorRuns and record.honorRuns[me]
        local open = inside
        if run and record.event.matches then
            open = (instance == nil or run.instance == nil or run.instance == instance)
                and sameMatch(run, at, inside, entered)
        end
        if run and (not open or at >= Model.limit(record.event) or record.cancelled or record.seal) then
            if record.cancelled or record.seal then
                record.honorRuns[me] = nil
            else
                self:flushBattleground(record)
            end
        end
    end
    if inside then
        for _, record in ipairs(self:battlegroundRecords(at)) do
            if record.event.matches and covers(record.event.zone, instance) then
                local run = self:matchRun(record, at)
                if run then
                    run.instance = run.instance or instance
                end
            end
        end
    end
end
