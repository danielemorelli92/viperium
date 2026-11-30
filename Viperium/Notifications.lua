local _, addon = ...
local Notifications = {}
addon.Notifications = Notifications

local MAX_NOTICES = 20
local RETENTION = 30 * 86400
local COOLDOWN = 60
local known = {
    noticeChat = true,
    noticeSend = true,
    noticeAccess = true,
    noticeOrder = true,
    noticeOrderClaim = true,
    noticeOrderPrepared = true,
    noticeOrderRequesterOnline = true,
    noticeOrderUnassigned = true,
    noticeOrderExpiring = true,
    noticeOrderExpired = true,
    noticeOrderReservationEnded = true,
    noticeCraftOpportunity = true,
    noticeRecipeFound = true,
    noticeRecipeAvailable = true,
    noticeRecipeHint = true,
    noticeCalendarDay = true,
    noticeCalendar60 = true,
    noticeCalendar15 = true,
    noticeCalendarChanged = true,
}

function Notifications.mode(settings)
    local mode = settings and settings.noticeMode
    if mode == "center" or mode == "off" then
        return mode
    end
    return "popup"
end

function Notifications.list(settings, guid, at)
    local entries = settings and type(settings.notices) == "table" and settings.notices[guid]
    local valid = {}
    if type(entries) == "table" and at then
        for i = math.max(1, #entries - MAX_NOTICES + 1), #entries do
            local entry = entries[i]
            if
                type(entry) == "table"
                and known[entry.key]
                and addon.isInteger(entry.at, 1, at)
                and at - entry.at <= RETENTION
            then
                valid[#valid + 1] = entry
            end
        end
    end
    return valid
end

function Notifications.isCalendar(key)
    return type(key) == "string" and key:match("^noticeCalendar") ~= nil
end

function Notifications.text(key, subject)
    local text = addon.L[key]
    if addon.Profile.validText(subject, 70) then
        text = text .. " · " .. addon.Widgets.display(subject)
    end
    return text
end

function Notifications.add(settings, guid, key, at, subject, scope)
    local mode = Notifications.mode(settings)
    if not settings or not guid or not at or not known[key] or mode == "off" then
        return false
    end
    local entries = Notifications.list(settings, guid, at)
    for _, entry in ipairs(entries) do
        if
            entry.key == key
            and entry.subject == subject
            and entry.scope == scope
            and at - entry.at < COOLDOWN
        then
            return false
        end
    end
    if type(settings.notices) ~= "table" then
        settings.notices = {}
    end
    if #entries >= MAX_NOTICES then
        table.remove(entries, 1)
    end
    entries[#entries + 1] = { key = key, at = at, subject = subject, scope = scope }
    settings.notices[guid] = entries
    return mode == "popup"
end
