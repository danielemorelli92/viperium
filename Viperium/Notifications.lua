local _, addon = ...
local Notifications = {}
addon.Notifications = Notifications

local MAX_NOTICES = 20
local RETENTION = 30 * 86400
local COOLDOWN = 60
local known = {
    noticeAnnouncement = true,
    noticeGroup = true,
    noticeCompetition = true,
    noticeCompetitionResult = true,
    noticeEvent = true,
    noticeCompatibleOrder = true,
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
    noticeRecipeUpgrade = true,
    noticeRecipeFound = true,
    noticeRecipeAvailable = true,
    noticeRecipeHint = true,
    noticeCalendarDay = true,
    noticeCalendar60 = true,
    noticeCalendar15 = true,
    noticeCalendarChanged = true,
}

local categories = {
    noticeChat = "technical",
    noticeSend = "technical",
    noticeAccess = "technical",
    noticeCraftOpportunity = "upgrades",
    noticeRecipeUpgrade = "upgrades",
    noticeRecipeFound = "recipes",
    noticeRecipeAvailable = "recipes",
    noticeRecipeHint = "recipes",
    noticeCalendarDay = "calendar",
    noticeCalendar60 = "calendar",
    noticeCalendar15 = "calendar",
    noticeCalendarChanged = "calendar",
    noticeAnnouncement = "announcements",
    noticeGroup = "groups",
    noticeCompetition = "competitions",
    noticeCompetitionResult = "results",
    noticeEvent = "events",
    noticeCompatibleOrder = "orders",
}
Notifications.categories = {
    "technical",
    "orders",
    "recipes",
    "calendar",
    "upgrades",
    "announcements",
    "groups",
    "competitions",
    "results",
    "events",
}
Notifications.nextMode = { popup = "center", center = "off", off = "popup" }

function Notifications.category(key)
    return categories[key] or "orders"
end

function Notifications.preferences(settings, create)
    if type(settings.noticePreferences) ~= "table" and create then
        settings.noticePreferences = {}
    end
    return type(settings.noticePreferences) == "table" and settings.noticePreferences or {}
end

function Notifications.categoryMode(settings, category)
    local mode = settings and Notifications.preferences(settings)[category]
    if Notifications.nextMode[mode] then
        return mode
    end
    if
        (category == "upgrades" or category == "results" or category == "events")
        and settings
        and settings.noticeMode == nil
    then
        return "center"
    end
    return Notifications.mode(settings)
end

function Notifications.visible(core, entry)
    if Notifications.category(entry.key) == "technical" then
        return true
    end
    if not core:ready() or (entry.guild and entry.guild ~= core.identity.key) then
        return false
    end
    if entry.page == "announcements" or entry.page == "calendar" then
        local at = core.platform:serverTime()
        if entry.page == "announcements" then
            return at and core.announcements:get(entry.entity, at) ~= nil
        end
        local record = core.calendar:get(entry.entity)
        return at
            and record
            and record.current.start + record.current.duration * 60 > at
            and (entry.key == "noticeCalendarChanged" or not record.current.cancelled)
    end
    if entry.page == "groups" then
        local at, record = core.platform:serverTime(), core.groups:get(entry.entity)
        return at and record and addon.GroupModel.active(record, at)
    elseif entry.key == "noticeCompetition" and entry.entity then
        local at, record = core.platform:serverTime(), core.competitions:get(entry.entity)
        return at and record and not record.cancelled and addon.CompetitionModel.finish(record.event) > at
    elseif entry.key == "noticeCompatibleOrder" and entry.entity then
        local owner, id = entry.entity:match("^([^/]+)/([^/]+)$")
        local at, row = core.platform:serverTime(), owner and core.crafting:get(owner, id)
        return at and row and addon.Order.state(row, at) == "open" and not core.crafting:publicClaim(row, at)
    end
    return true
end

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
                and (entry.entity == nil or type(entry.entity) == "string" and #entry.entity <= 128)
                and (entry.count == nil or addon.isInteger(entry.count, 1, 999))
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

function Notifications.add(settings, guid, key, at, subject, scope, page, entity, guild, offline, occurredAt)
    local mode = Notifications.categoryMode(settings, Notifications.category(key))
    if not settings or not guid or not at or not known[key] or mode == "off" then
        return false
    end
    local entries = Notifications.list(settings, guid, at)
    for _, entry in ipairs(entries) do
        if
            entry.key == key
            and entry.subject == subject
            and entry.scope == scope
            and entry.guild == guild
            and (
                (offline and occurredAt and entry.offline and entry.occurredAt == occurredAt)
                or at - entry.at < COOLDOWN
            )
        then
            entry.count = math.min(999, (entry.count or 1) + 1)
            return false
        end
    end
    if type(settings.notices) ~= "table" then
        settings.notices = {}
    end
    if #entries >= MAX_NOTICES then
        table.remove(entries, 1)
    end
    entries[#entries + 1] = {
        key = key,
        at = at,
        subject = subject,
        scope = scope,
        page = page,
        entity = entity,
        guild = guild,
        offline = offline == true or nil,
        occurredAt = addon.isInteger(occurredAt, 1, at + 120) and occurredAt or nil,
    }
    settings.notices[guid] = entries
    if offline and addon.DebugLog then
        addon.DebugLog.event("offline_notice_recovered")
    end
    return mode == "popup"
end
