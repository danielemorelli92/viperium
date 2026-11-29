local _, addon = ...
local Record, Model = addon.RecordWire, addon.GroupModel
local Codec = { prefix = "VIPERIUMG1" }
addon.GroupWire = Codec
local number, escape, unescape = Record.number, Record.escape, Record.unescape

function Codec.fragments(row)
    return Record.frames(table.concat({
        row.owner,
        row.id,
        row.revision,
        row.kind,
        row.created,
        row.changed,
        row.expires,
        row.start,
        row.minimum,
        row.maximum,
        row.capacity,
        row.size,
        row.zone,
        row.roles,
        row.state,
        row.auto and "1" or "0",
        table.concat(row.quests, ","),
        escape(row.title),
        escape(row.description),
        row.reserved,
    }, "|"))
end

function Codec.unpack(body, at)
    if #body > Record.partSize * Record.maxParts then
        return nil
    end
    local f = {}
    for value in (body .. "|"):gmatch("([^|]*)|") do
        f[#f + 1] = value
    end
    if #f ~= 20 or (f[16] ~= "1" and f[16] ~= "0") or (#f[17] > 0 and not f[17]:match("^%d[%d,]*$")) then
        return nil
    end
    local quests = {}
    if f[17] ~= "" then
        for value in (f[17] .. ","):gmatch("([^,]*),") do
            local id = number(value)
            if not id or #quests == 3 then
                return nil
            end
            quests[#quests + 1] = id
        end
    end
    local row = {
        owner = f[1],
        id = f[2],
        revision = number(f[3]),
        kind = f[4],
        created = number(f[5]),
        changed = number(f[6]),
        expires = number(f[7]),
        start = number(f[8]),
        minimum = number(f[9]),
        maximum = number(f[10]),
        capacity = number(f[11]),
        size = number(f[12]),
        zone = number(f[13]),
        roles = f[14],
        state = f[15],
        auto = f[16] == "1",
        quests = quests,
        title = unescape(f[18]),
        description = unescape(f[19]),
        reserved = number(f[20]),
    }
    return Model.valid(row, at) and row or nil
end

function Codec.action(lead, row, action)
    local head = ("%s|%s|%s|%d|%d|"):format(lead, row.owner, row.id, action.revision, action.at)
    if lead == "R" then
        return head .. action.status .. "|" .. action.role
    elseif lead == "P" then
        return head .. action.target .. "|" .. action.status .. "|" .. action.application
    end
    return head .. "-"
end

function Codec.decodeAction(text, at)
    local lead, owner, id, revision, when, data = text:match("^([RPM])|([^|]+)|([^|]+)|(%d+)|(%d+)|(.+)$")
    revision, when = number(revision), number(when)
    if
        not addon.isGUID(owner)
        or not addon.isHex(id, 16)
        or not addon.isInteger(revision, 1, 4294967295)
        or not addon.isInteger(when, 1, at + 120)
    then
        return nil
    end
    local action = { owner = owner, id = id, at = when, revision = revision }
    if lead == "M" and data == "-" then
        return lead, action
    elseif lead == "R" then
        action.status, action.role = data:match("^([AW])|([THD])$")
        if action.status then
            return lead, action
        end
    elseif lead == "P" then
        local target, status, application = data:match("^([^|]+)|([AD])|(%d+)$")
        application = number(application)
        if addon.isGUID(target) and addon.isInteger(application, 1, 4294967295) then
            action.target, action.status, action.application = target, status, application
            return lead, action
        end
    end
end
