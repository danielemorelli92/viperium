local _, addon = ...
local Notifications = {}
addon.Notifications = Notifications

local MAX_NOTICES = 20
local RETENTION = 30 * 86400
local COOLDOWN = 60
Notifications.boundaryGrace = 60
local known = {
    noticeAnnouncement = true,
    noticeGroup = true,
    noticeSignalQuesting = true,
    noticeSignalHelp = true,
    noticeSignalDungeon = true,
    noticeSignalPvp = true,
    noticeSignalBattleground = true,
    noticeSignalWorldPvp = true,
    noticeCompetition = true,
    noticeCompetitionResult = true,
    noticeCompetitionStart = true,
    noticeCompetitionEnd = true,
    noticeCompetitionPoints = true,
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
    noticeRecipeWanted = true,
    noticeRecipeAvailable = true,
    noticeRecipeHint = true,
    noticeCalendarDay = true,
    noticeCalendar60 = true,
    noticeCalendar15 = true,
    noticeCalendarChanged = true,
    noticeCalendarStart = true,
    noticeCalendarEnd = true,
}

local categories = {
    noticeChat = "technical",
    noticeSend = "technical",
    noticeAccess = "technical",
    noticeCraftOpportunity = "upgrades",
    noticeRecipeUpgrade = "upgrades",
    noticeRecipeFound = "recipes",
    noticeRecipeWanted = "recipes",
    noticeRecipeAvailable = "recipes",
    noticeRecipeHint = "recipes",
    noticeCalendarDay = "calendar",
    noticeCalendar60 = "calendar",
    noticeCalendar15 = "calendar",
    noticeCalendarChanged = "calendar",
    noticeCalendarStart = "calendar",
    noticeCalendarEnd = "calendar",
    noticeAnnouncement = "announcements",
    noticeGroup = "groups",
    noticeSignalQuesting = "groups",
    noticeSignalHelp = "groups",
    noticeSignalDungeon = "groups",
    noticeSignalPvp = "groups",
    noticeSignalBattleground = "groups",
    noticeSignalWorldPvp = "groups",
    noticeCompetition = "competitions",
    noticeCompetitionStart = "competitions",
    noticeCompetitionEnd = "competitions",
    noticeCompetitionPoints = "competitionPoints",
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
    "competitionPoints",
    "results",
    "events",
}
Notifications.nextMode = { popup = "center", center = "off", off = "popup" }
Notifications.persistent = {
    noticeCalendarStart = true,
    noticeCalendarEnd = true,
    noticeCompetitionStart = true,
    noticeCompetitionEnd = true,
}

function Notifications.category(key)
    return categories[key] or "orders"
end

local noticePages = {
    technical = "diagnostics",
    orders = "crafting",
    recipes = "recipeExchange",
    calendar = "calendar",
    upgrades = "upgrades",
    announcements = "announcements",
}

function Notifications.page(key, page)
    return page or noticePages[Notifications.category(key)]
end

function Notifications.preferences(settings, create)
    if type(settings.noticePreferences) ~= "table" and create then
        settings.noticePreferences = {}
    end
    return type(settings.noticePreferences) == "table" and settings.noticePreferences or {}
end

function Notifications.categoryMode(settings, category)
    local mode = settings and Notifications.preferences(settings)[category]
    if category == "calendar" and mode == false then
        return "off"
    end
    if Notifications.nextMode[mode] then
        return mode
    end
    if category == "technical" then
        return settings and settings.noticeMode == "off" and "off" or "center"
    end
    if category == "competitionPoints" then
        return Notifications.categoryMode(settings, "competitions")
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

local boundaryKeys = {
    calendar = { start = "noticeCalendarStart", finish = "noticeCalendarEnd" },
    competitions = { start = "noticeCompetitionStart", finish = "noticeCompetitionEnd" },
}

function Notifications.eventBoundary(core, page, entity, event, joined, at, centerOnly)
    if not joined or at < event.start then
        return
    end
    local finish = event.start + event.duration * 60
    local phase = at >= finish and "finish" or "start"
    local boundary = phase == "finish" and finish or event.start
    local key = boundaryKeys[page][phase]
    if at - boundary > Notifications.boundaryGrace or joined > boundary then
        return
    end
    local settings, guid, guild = core.settings, core.character, core.identity.key
    if type(settings.eventBoundaries) ~= "table" then
        settings.eventBoundaries = {}
    end
    local own = settings.eventBoundaries[guid]
    if type(own) ~= "table" then
        own = {}
        settings.eventBoundaries[guid] = own
    end
    if type(own[guild]) ~= "table" then
        own[guild] = {}
    end
    local markers = own[guild]
    local scope = ("%s:%s:%s:%d"):format(page, entity, phase, boundary)
    if markers[scope] == boundary then
        return
    end
    for previous, stamp in pairs(markers) do
        if not addon.isInteger(stamp, math.max(1, at - Notifications.boundaryGrace), at) then
            markers[previous] = nil
        end
    end
    markers[scope] = boundary
    local importance = page == "calendar" and phase == "start" and "important" or nil
    core:notify(key, centerOnly, event.title, scope, page, entity, boundary, nil, importance)
end

function Notifications.visible(core, entry)
    if Notifications.category(entry.key) == "technical" then
        return true
    end
    if not core:ready() or (entry.guild and entry.guild ~= core.identity.key) then
        return false
    end
    if entry.key == "noticeRecipeWanted" then
        local at = core.platform:serverTime()
        return entry.entity ~= nil and addon.RecipeDemand.wish(core.recipes, entry.entity, at) ~= nil
    end
    if entry.page == "announcements" or entry.page == "calendar" then
        local at = core.platform:serverTime()
        if entry.page == "announcements" then
            return at and core.announcements:get(entry.entity, at) ~= nil
        end
        local record = core.calendar:get(entry.entity)
        if entry.key == "noticeCalendarEnd" or entry.key == "noticeCalendarStart" then
            local row = record and record.current
            return at
                and row
                and not row.cancelled
                and (entry.key == "noticeCalendarStart" and row.start or row.start + row.duration * 60)
                    == entry.occurredAt
        end
        return at
            and record
            and record.current.start + record.current.duration * 60 > at
            and (entry.key == "noticeCalendarChanged" or not record.current.cancelled)
            and (entry.key ~= "noticeCalendarStart" or record.current.start == entry.occurredAt)
    end
    if entry.page == "groups" then
        local signal = core.groups:get(entry.entity)
        return signal ~= nil and signal.copy == nil
    elseif (entry.key == "noticeCompetition" or entry.key == "noticeCompetitionStart") and entry.entity then
        local at, record = core.platform:serverTime(), core.competitions:get(entry.entity)
        return at
            and record
            and not record.cancelled
            and addon.CompetitionModel.finish(record.event) > at
            and (entry.key ~= "noticeCompetitionStart" or record.event.start == entry.occurredAt)
    elseif entry.key == "noticeCompetitionEnd" and entry.entity then
        local record = core.competitions:get(entry.entity)
        return record
            and not record.cancelled
            and addon.CompetitionModel.finish(record.event) == entry.occurredAt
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
                and (entry.key ~= "noticeCompetitionPoints" or addon.isInteger(entry.points, 1, 1000000))
                and addon.isInteger(entry.at, 1, at)
                and at - entry.at <= RETENTION
                and (entry.entity == nil or type(entry.entity) == "string" and #entry.entity <= 128)
                and (entry.count == nil or addon.isInteger(entry.count, 1, 999))
            then
                if entry.key == "noticeAccess" then
                    for index, previous in ipairs(valid) do
                        if previous.key == entry.key then
                            table.remove(valid, index)
                            break
                        end
                    end
                end
                valid[#valid + 1] = entry
            end
        end
    end
    return valid
end

function Notifications.isCalendar(key)
    return type(key) == "string" and key:match("^noticeCalendar") ~= nil
end

function Notifications.text(key, subject, points)
    local text = addon.L[key]
    if key == "noticeCompetitionPoints" and addon.isInteger(points, 1, 1000000) then
        text = points == 1 and addon.L.noticeCompetitionOnePoint or text:format(points)
    end
    if key == "noticeRecipeWanted" and addon.Profile.validText(subject, 260) then
        return addon.Widgets.display(subject)
    end
    local limit = categories[key] == "groups" and 260 or 70
    if addon.Profile.validText(subject, limit) then
        text = text .. " · " .. addon.Widgets.display(subject)
    end
    return text
end

function Notifications.add(
    settings,
    guid,
    key,
    at,
    subject,
    scope,
    page,
    entity,
    guild,
    offline,
    occurredAt,
    points
)
    local mode = Notifications.categoryMode(settings, Notifications.category(key))
    if
        not settings
        or not guid
        or not at
        or not known[key]
        or mode == "off"
        or (key == "noticeCompetitionPoints" and not addon.isInteger(points, 1, 1000000))
    then
        return false
    end
    local entries = Notifications.list(settings, guid, at)
    for index, entry in ipairs(entries) do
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
        if key == "noticeAccess" and entry.key == key then
            entry.count, entry.at, entry.guild, entry.read =
                math.min(999, (entry.count or 1) + 1), at, guild, nil
            table.remove(entries, index)
            entries[#entries + 1] = entry
            settings.notices[guid] = entries
            return mode == "popup", true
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
        points = points,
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
    return mode == "popup", true
end
