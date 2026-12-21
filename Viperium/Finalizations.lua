local _, addon = ...
local Final = {}
addon.Finalizations = Final

local function record(core, kind, entity, subject, at, origin, private)
    if
        not core.guild
        or not core.character
        or not addon.isGUID(subject)
        or not addon.isGUID(origin)
        or type(entity) ~= "string"
        or not addon.isInteger(at, 1, 4294967295)
    then
        return
    end
    local guild = core.guild
    local ledger
    if private then
        guild.privateFinalizations = guild.privateFinalizations or {}
        guild.privateFinalizations[core.character] = guild.privateFinalizations[core.character] or {}
        ledger = guild.privateFinalizations[core.character]
    else
        guild.finalizations = guild.finalizations or {}
        ledger = guild.finalizations
    end
    local id = kind .. "/" .. entity .. "/" .. subject
    if not ledger[id] then
        ledger[id] = { id = id, kind = kind, entity = entity, subject = subject, at = at, origin = origin }
        return ledger[id]
    end
end

function Final.order(core, row)
    if
        row.status ~= "completed"
        or not row.assignee
        or (row.target and row.owner ~= core.character and row.target ~= core.character)
    then
        return
    end
    record(
        core,
        "orderCompleted",
        addon.Order.key(row.owner, row.id),
        row.assignee,
        row.changed,
        row.owner,
        row.target ~= nil
    )
end

function Final.help(core, source)
    local row = source.current
    if type(row) ~= "table" or row.kind ~= "help" or row.state ~= "F" then
        return
    end
    local entity = row.owner .. ":" .. row.id
    record(core, "helpConfirmed", entity, row.owner, row.changed, row.owner, false)
    local moderated = source.moderated
    if moderated and moderated.at <= row.changed then
        local correction = record(core, "helpVoided", entity, row.owner, row.changed, row.owner, false)
        if correction then
            correction.supersedes = "helpConfirmed/" .. entity .. "/" .. row.owner
        end
    end
end

function Final.competition(core, result)
    if
        type(result.participants) ~= "table"
        or type(result.hidden) ~= "boolean"
        or (result.hidden and result.owner ~= core.character)
    then
        return
    end
    for guid, row in pairs(result.participants) do
        if row.attended == true then
            record(core, "competitionAttendance", result.id, guid, result.at, result.owner, result.hidden)
        end
        if row.won == true then
            record(core, "competitionWin", result.id, guid, result.at, result.owner, result.hidden)
        end
    end
end

-- A cancellation that reaches a client after the seal voids its outcome.
-- The original events stay and a linked reversal records the void.
function Final.competitionVoided(core, result, cancelled)
    if
        type(result.participants) ~= "table"
        or type(result.hidden) ~= "boolean"
        or (result.hidden and result.owner ~= core.character)
    then
        return
    end
    for guid, row in pairs(result.participants) do
        for _, kind in ipairs({ "competitionAttendance", "competitionWin" }) do
            local field = kind == "competitionWin" and "won" or "attended"
            if row[field] == true then
                local reversal = record(
                    core,
                    kind .. "Voided",
                    result.id,
                    guid,
                    cancelled.at,
                    cancelled.actor,
                    result.hidden
                )
                if reversal then
                    reversal.supersedes = kind .. "/" .. result.id .. "/" .. guid
                end
            end
        end
    end
end

function Final.correction(core, result, entry)
    if type(result.hidden) ~= "boolean" or (result.hidden and result.owner ~= core.character) then
        return
    end
    local row = record(
        core,
        "competitionCorrection",
        result.id .. ":" .. entry.id,
        entry.target,
        result.at,
        result.owner,
        result.hidden
    )
    if row then
        row.correction = { actor = entry.actor, delta = entry.delta, at = entry.at, competition = result.id }
    end
end

local function backfill(core)
    local guild, me = core.guild, core.character
    local crafting = guild.crafting or {}
    for _, row in pairs(crafting.shared or {}) do
        if not row.target then
            Final.order(core, row)
        end
        coroutine.yield()
    end
    for _, row in pairs(crafting.personal and crafting.personal[me] or {}) do
        if row.target then
            Final.order(core, row)
        end
        coroutine.yield()
    end
    for _, source in ipairs({
        { rows = crafting.closed, private = false },
        { rows = crafting.closedPersonal and crafting.closedPersonal[me], private = true },
    }) do
        for entity, row in pairs(source.rows or {}) do
            if row.state == "completed" and type(entity) == "string" and addon.isGUID(row.owner) then
                record(core, "orderCompleted", entity, row.artisan, row.at, row.owner, source.private)
            end
            coroutine.yield()
        end
    end
    for _, row in pairs(guild.groups or {}) do
        Final.help(core, row)
        coroutine.yield()
    end
    for _, result in pairs(guild.competitionResults or {}) do
        Final.competition(core, result)
        coroutine.yield()
    end
    for id, row in pairs(guild.competitions or {}) do
        if row.seal and guild.competitionResults and guild.competitionResults[id] then
            core.competitions:storeOutcome(row)
        end
        coroutine.yield()
    end
end

function Final.tick(core, now)
    local guild, me = core.guild, core.character
    if guild.finalizationBackfill and guild.finalizationBackfill[me] == 1 then
        return
    end
    if now < (core.nextBackfill or 0) then
        return
    end
    core.nextBackfill = now + 1
    if not core.finalizationBackfill then
        core.finalizationBackfill = coroutine.create(function()
            backfill(core)
        end)
    end
    local worker = core.finalizationBackfill
    for _ = 1, 12 do
        local ok, issue = coroutine.resume(worker)
        if not ok then
            -- Saved maps may change between slices. A retry is safe because event IDs are stable.
            core.finalizationBackfill = nil
            core.nextBackfill = now + 10
            if addon.DebugLog then
                addon.DebugLog.capture(issue, true)
            end
            return
        end
        if coroutine.status(worker) == "dead" then
            guild.finalizationBackfill = guild.finalizationBackfill or {}
            guild.finalizationBackfill[me] = 1
            core.finalizationBackfill = nil
            return
        end
    end
end
