local _, addon = ...
local Final = {}
addon.Finalizations = Final

local function record(core, kind, entity, subject, at, origin, private)
    if
        not core.guild
        or not core.character
        or not addon.isGUID(subject)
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

function Final.help(core, row)
    if row.kind == "help" and row.state == "F" then
        record(core, "helpConfirmed", addon.GroupModel.key(row), row.owner, row.changed, row.owner, false)
    end
end

function Final.competition(core, result)
    if type(result.hidden) ~= "boolean" or (result.hidden and result.owner ~= core.character) then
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
