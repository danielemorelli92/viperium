local _, addon = ...

-- Client-side technical faults (prefix registration, shared data access,
-- failed addon sends) are development evidence, not player notifications
-- (owner, 2026-12-21). They live in a per-character log shown on the
-- Diagnostics page instead of the notification center.
local Log = { limit = 50, retention = 30 * 86400, merge = 300 }
addon.TechnicalLog = Log

Log.kinds = { access = true, chat = true, send = true }

local function valid(entry, at)
    return type(entry) == "table"
        and Log.kinds[entry.kind]
        and addon.isInteger(entry.at, 1, at)
        and at - entry.at <= Log.retention
        and (entry.count == nil or addon.isInteger(entry.count, 1, 999))
end

--- Records one fault. A repeat of the latest fault within five minutes
--- raises its count instead of adding a row.
function Log.record(settings, guid, kind, at)
    if
        type(settings) ~= "table"
        or type(guid) ~= "string"
        or not Log.kinds[kind]
        or not addon.isInteger(at, 1, 2 ^ 40)
    then
        return false
    end
    if type(settings.technicalLog) ~= "table" then
        settings.technicalLog = {}
    end
    local entries = Log.list(settings, guid, at)
    local last = entries[#entries]
    if last and last.kind == kind and at - last.at < Log.merge then
        last.count, last.at = math.min(999, (last.count or 1) + 1), at
    else
        entries[#entries + 1] = { kind = kind, at = at }
        while #entries > Log.limit do
            table.remove(entries, 1)
        end
    end
    settings.technicalLog[guid] = entries
    return true
end

--- Valid, unexpired entries of one character, oldest first.
function Log.list(settings, guid, at)
    local stored = type(settings) == "table"
        and type(settings.technicalLog) == "table"
        and settings.technicalLog[guid]
    local entries = {}
    if type(stored) == "table" and at then
        for i = math.max(1, #stored - Log.limit + 1), #stored do
            if valid(stored[i], at) then
                entries[#entries + 1] = stored[i]
            end
        end
    end
    return entries
end

--- Removes the log of one character.
function Log.clear(settings, guid)
    if type(settings) == "table" and type(settings.technicalLog) == "table" and type(guid) == "string" then
        settings.technicalLog[guid] = nil
        return true
    end
    return false
end

--- Report lines for the Diagnostics page, newest first.
function Log.lines(settings, guid, at, shown)
    local L = addon.L
    local entries = Log.list(settings, guid, at)
    local lines = { #entries == 1 and L.technicalLogHeadingOne or L.technicalLogHeading:format(#entries) }
    if #entries == 0 then
        lines[2] = L.technicalLogEmpty
        return lines
    end
    for i = #entries, math.max(1, #entries - (shown or 8) + 1), -1 do
        local entry = entries[i]
        local text = L.technicalLogKinds[entry.kind]
        if (entry.count or 1) > 1 then
            text = L.technicalLogRepeated:format(text, entry.count)
        end
        lines[#lines + 1] = L.technicalLogEntry:format(addon.CalendarDate.formatRome(entry.at), text)
    end
    return lines
end
