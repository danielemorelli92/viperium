local _, addon = ...
local Notifications = {}
addon.Notifications = Notifications

-- Time-based retention with a hard bound protects SavedVariables from a
-- noisy producer while keeping the private 30-day history (S11).
local MAX_NOTICES = 500
local RETENTION = 30 * 86400
local COOLDOWN = 60
local VERSION = 2
Notifications.boundaryGrace = 60
Notifications.limit, Notifications.retention, Notifications.version = MAX_NOTICES, RETENTION, VERSION

-- Every notice key registered once: preference category and S11 priority
-- tier. High tiers pop up, medium ones use a small toast and low ones stay in
-- the center unless the player chooses otherwise for the category.
local registry = {
    -- Personal orders, updates to an own order and deadlines.
    noticeOrder = { "orders", "high" },
    noticeOrderClaim = { "orders", "high" },
    noticeOrderRequesterOnline = { "orders", "high" },
    noticeOrderUnassigned = { "orders", "high" },
    noticeOrderExpiring = { "orders", "high" },
    noticeOrderExpired = { "orders", "high" },
    noticeOrderReservationEnded = { "orders", "high" },
    noticeOrderShipped = { "orders", "high" },
    noticeArtisanIncompatible = { "orders", "high" },
    noticeOrderPrepared = { "orders", "medium" },
    noticeCompatibleOrder = { "orders", "medium" },
    -- A wanted recipe became available.
    noticeRecipeAvailable = { "recipes", "high" },
    noticeRecipeWanted = { "recipes", "medium" },
    noticeRecipeFound = { "recipes", "low" },
    -- A craft with a wait of days can be made again.
    noticeCraftReady = { "recipes", "medium" },
    -- A profession has reached its specializations.
    noticeSpecialization = { "recipes", "medium" },
    -- Event reminders and changes for enrolled players.
    noticeCalendarDay = { "calendar", "high" },
    noticeCalendar60 = { "calendar", "high" },
    noticeCalendar15 = { "calendar", "high" },
    noticeCalendarChanged = { "calendar", "high" },
    noticeCalendarRemoved = { "calendar", "high" },
    noticeCalendarStart = { "calendar", "high" },
    noticeCalendarEnd = { "calendar", "high" },
    noticeCalendarSeated = { "calendar", "high" },
    noticeCalendarUnseated = { "calendar", "high" },
    noticeReserves = { "calendar", "high" },
    -- The player was let into a roster.
    noticeRosterIn = { "calendar", "high" },
    -- What the player lacks, half an hour before a raid.
    noticeRaidCheck = { "raidCheck", "high" },
    noticeAnnouncement = { "announcements", "high" },
    noticeRecipeUpgrade = { "upgrades", "medium" },
    noticeCraftOpportunity = { "upgrades", "low" },
    noticeGroup = { "groups", "medium" },
    noticeSignalHelp = { "groups", "medium" },
    noticeSignalDungeon = { "groups", "medium" },
    noticeSignalPvp = { "groups", "medium" },
    noticeSignalBattleground = { "groups", "medium" },
    -- The player has something to do there: quests, loot, recipes.
    noticeSignalDungeonNeeded = { "groups", "high" },
    noticeSignalHelpNeeded = { "groups", "high" },
    noticeGroupInterest = { "groups", "high" },
    noticeSignalQuesting = { "quests", "low" },
    noticeCompetition = { "competitions", "medium" },
    noticeCompetitionStart = { "competitions", "high" },
    noticeCompetitionEnd = { "competitions", "high" },
    noticeCompetitionChanged = { "competitions", "high" },
    noticeCompetitionRemoved = { "competitions", "high" },
    noticeCompetitionEnrolled = { "competitions", "high" },
    noticeCompetitionExpelled = { "competitions", "high" },
    noticeTournamentChanged = { "competitions", "high" },
    noticeTournamentStageMoved = { "competitions", "high" },
    noticeCompetitionPoints = { "competitionPoints", "medium" },
    noticeCompetitionResult = { "results", "low" },
    noticeScaglieWon = { "scaglie", "medium" },
    noticeScaglieGiven = { "scaglie", "medium" },
    noticeEvent = { "events", "low" },
    noticeRosterNew = { "events", "medium" },
}

-- Opportunities are offers the player may ignore. Once recorded, the same
-- unchanged opportunity (key, scope and guild) is not announced again.
local opportunities = {
    noticeCompatibleOrder = true,
    noticeRecipeAvailable = true,
    noticeRecipeWanted = true,
    noticeRecipeUpgrade = true,
    noticeCraftOpportunity = true,
    noticeGroup = true,
    noticeSignalHelp = true,
    noticeSignalDungeon = true,
    noticeSignalPvp = true,
    noticeSignalBattleground = true,
    noticeSignalDungeonNeeded = true,
    noticeSignalHelpNeeded = true,
    noticeGroupInterest = true,
    noticeSignalQuesting = true,
    noticeCompetition = true,
    noticeEvent = true,
    noticeRosterNew = true,
    noticeRaidCheck = true,
}

-- Technical faults moved to TechnicalLog (owner, 2026-12-21): the center
-- holds player notifications only.
Notifications.categories = {
    "orders",
    "recipes",
    "calendar",
    "raidCheck",
    "upgrades",
    "announcements",
    "groups",
    "quests",
    "competitions",
    "competitionPoints",
    "results",
    "scaglie",
    "events",
}
Notifications.modes = { "popup", "center", "off" }
Notifications.nextMode = { popup = "center", center = "off", off = "popup" }
Notifications.durations = { 3, 5, 8, 12 }
local categoryDefaults = { quests = "off" }
local tierPresentation = { high = "popup", medium = "toast", low = "center" }
Notifications.persistent = {
    noticeCalendarStart = true,
    noticeCalendarEnd = true,
    noticeCompetitionStart = true,
    noticeCompetitionEnd = true,
}

function Notifications.known(key)
    return registry[key] ~= nil
end

function Notifications.category(key)
    local entry = registry[key]
    return entry and entry[1] or "orders"
end

--- Unknown keys stay quiet in the center rather than interrupting play.
function Notifications.tier(key)
    local entry = registry[key]
    return entry and entry[2] or "low"
end

local noticePages = {
    orders = "crafting",
    recipes = "recipeExchange",
    calendar = "calendar",
    raidCheck = "calendar",
    upgrades = "upgrades",
    announcements = "announcements",
    scaglie = "treasury",
}

local categoryIcons = {
    orders = "crafting",
    recipes = "recipeExchange",
    calendar = "calendar",
    raidCheck = "calendar",
    upgrades = "upgrades",
    announcements = "announcements",
    groups = "groups",
    quests = "quest",
    competitions = "competitions",
    competitionPoints = "competitions",
    results = "competitions",
    scaglie = "treasury",
    events = "calendar",
}

--- The name of the icon (Theme.icon) for a notice.
function Notifications.icon(key, page)
    return page == "tournaments" and page or categoryIcons[Notifications.category(key)]
end

-- Notices whose text carries an amount (points or Scaglie).
local counted = { noticeCompetitionPoints = true, noticeScaglieWon = true, noticeScaglieGiven = true }

function Notifications.page(key, page)
    return page or noticePages[Notifications.category(key)]
end

function Notifications.preferences(settings, create)
    if type(settings.noticePreferences) ~= "table" and create then
        settings.noticePreferences = {}
    end
    return type(settings.noticePreferences) == "table" and settings.noticePreferences or {}
end

--- The player's explicit choice for a category, or nil for the default.
function Notifications.explicitMode(settings, category)
    local mode = settings and Notifications.preferences(settings)[category]
    -- An earlier handoff build stored a disabled calendar as false.
    if category == "calendar" and mode == false then
        return "off"
    end
    return Notifications.nextMode[mode] and mode or nil
end

local function migrated(settings)
    local prefs = settings and Notifications.preferences(settings)
    return prefs and type(prefs.version) == "number"
end

--- Effective category mode: an explicit choice, the legacy global mode on
--- unmigrated settings, or "auto" (presentation follows each key's tier).
function Notifications.categoryMode(settings, category)
    local mode = Notifications.explicitMode(settings, category)
    if mode then
        return mode
    end
    if category == "competitionPoints" then
        return Notifications.categoryMode(settings, "competitions")
    end
    local legacy = settings and not migrated(settings) and settings.noticeMode
    if legacy == "center" or legacy == "off" then
        return legacy
    end
    return categoryDefaults[category] or "auto"
end

--- How a key is presented: "popup", "toast", "center" or "off".
function Notifications.presentation(settings, key)
    local tier = Notifications.tier(key)
    local mode = Notifications.categoryMode(settings, Notifications.category(key))
    if mode == "popup" then
        return tier == "high" and "popup" or "toast"
    elseif mode == "auto" then
        return tierPresentation[tier]
    end
    return mode
end

local function prune(entries, at)
    local valid = {}
    for i = math.max(1, #entries - MAX_NOTICES + 1), #entries do
        local entry = entries[i]
        if
            type(entry) == "table"
            and registry[entry.key]
            and addon.isInteger(entry.at, 1, at)
            and at - entry.at <= RETENTION
        then
            valid[#valid + 1] = entry
        end
    end
    return valid
end

--- One-time, non-destructive migration of saved notice preferences. Explicit
--- category choices are kept; the legacy global "center"/"off" mode becomes
--- explicit per category; shared quests inherit an explicit group choice.
--- Future versions are left untouched. With a time, expired history of every
--- character is pruned.
function Notifications.migrate(settings, at)
    if type(settings) ~= "table" then
        return
    end
    local prefs = settings.noticePreferences
    if type(prefs) ~= "table" or type(prefs.version) ~= "number" then
        prefs = Notifications.preferences(settings, true)
        if prefs.quests == nil and Notifications.nextMode[prefs.groups] then
            prefs.quests = prefs.groups
        end
        local legacy = settings.noticeMode
        if legacy == "center" or legacy == "off" then
            for _, category in ipairs(Notifications.categories) do
                if category ~= "competitionPoints" and prefs[category] == nil then
                    prefs[category] = legacy
                end
            end
        end
        prefs.version = VERSION
    end
    prefs.technical = nil
    addon.Sounds.migrate(prefs)
    if at and type(settings.notices) == "table" then
        for guid, entries in pairs(settings.notices) do
            if type(entries) == "table" then
                local valid = prune(entries, at)
                settings.notices[guid] = #valid > 0 and valid or nil
            end
        end
    end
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
    if not core:ready() or (entry.guild and entry.guild ~= core.identity.key) then
        return false
    end
    if entry.key == "noticeCalendarRemoved" then
        -- The event is gone: the notice is all that is left of it.
        return true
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
    if entry.page == "goals" then
        local roster = core.raidRoster:get(entry.entity)
        return roster ~= nil
            and (entry.key ~= "noticeRosterIn" or core.raidRoster:standing(roster, core.character) == "in")
    elseif entry.page == "groups" then
        local signal = core.groups:get(entry.entity)
        -- "Vuole unirsi" is over also when the member withdraws.
        local guid = entry.key == "noticeGroupInterest" and tostring(entry.scope):match("/([^/]+)$")
        return signal ~= nil and signal.copy == nil and (not guid or core.groups:wants(entry.entity, guid))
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

--- The saved notices that are valid at `at`, oldest first. The deleted ones
--- still kept against a repeat come only with `deleted`.
function Notifications.list(settings, guid, at, deleted)
    local entries = settings and type(settings.notices) == "table" and settings.notices[guid]
    local valid = {}
    if type(entries) == "table" and at then
        for i = math.max(1, #entries - MAX_NOTICES + 1), #entries do
            local entry = entries[i]
            if
                type(entry) == "table"
                and registry[entry.key]
                and (deleted or not entry.deleted)
                and (not counted[entry.key] or addon.isInteger(entry.points, 1, 1000000))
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

local function readHere(entry, guild)
    return entry.read and (entry.guild == nil or entry.guild == guild)
end

--- Deletes the read notices of the character in this guild. The ones whose
--- record stops a repeat (an unchanged opportunity, a change recovered at
--- login) stay saved as deleted until they expire, or they would come back.
function Notifications.deleteRead(settings, guid, guild, at)
    local kept, removed = {}, 0
    if not settings or not guid or not at then
        return removed
    end
    for _, entry in ipairs(Notifications.list(settings, guid, at, true)) do
        if entry.deleted or not readHere(entry, guild) then
            kept[#kept + 1] = entry
        else
            removed = removed + 1
            if (opportunities[entry.key] and entry.scope ~= nil) or (entry.offline and entry.occurredAt) then
                entry.deleted = true
                kept[#kept + 1] = entry
            end
        end
    end
    if removed > 0 then
        settings.notices[guid] = kept
    end
    return removed
end

function Notifications.isCalendar(key)
    return type(key) == "string" and key:match("^noticeCalendar") ~= nil
end

local function message(key, points)
    local text = addon.L[key]
    if counted[key] and addon.isInteger(points, 1, 1000000) then
        if key == "noticeCompetitionPoints" and points == 1 then
            return addon.L.noticeCompetitionOnePoint
        end
        return text:format(addon.grouped(points))
    end
    return text
end

local function subjectLimit(key)
    local category = Notifications.category(key)
    return (key == "noticeRecipeWanted" or category == "groups" or category == "quests") and 260 or 70
end

--- The three texts of a card: the category, what happened and the names with
--- what to do about it (nil when there is nothing more to say).
function Notifications.parts(key, subject, points, importance)
    local L, category = addon.L, Notifications.category(key)
    local kicker = L.noticeCategories[category]
    if category == "calendar" then
        kicker = kicker
            .. " · "
            .. (importance == "important" and L.noticeImportant or L.noticeInformational)
    end
    -- "Gara modificata: controlla orario": the first words are the title.
    local title = L.noticeCardTitles[key] or message(key, points)
    local head, rest = title:match("^(.-)[%.:]%s+(.+)$")
    local details = {}
    if addon.Profile.validText(subject, subjectLimit(key)) then
        details[1] = addon.Widgets.display(subject)
    end
    if head then
        title = head
        details[#details + 1] = rest:gsub("^%l", string.upper)
    end
    return kicker, (title:gsub("%.$", "")), details[1] and table.concat(details, "\n") or nil
end

function Notifications.text(key, subject, points)
    local text = message(key, points)
    if key == "noticeRecipeWanted" and addon.Profile.validText(subject, 260) then
        return addon.Widgets.display(subject)
    end
    if key == "noticeRecipeFound" and addon.Profile.validText(subject, 70) then
        return addon.L.noticeRecipeFoundNamed:format(addon.Widgets.display(subject))
    end
    if addon.Profile.validText(subject, subjectLimit(key)) then
        text = text .. " · " .. addon.Widgets.display(subject)
    end
    return text
end

--- Records a notice in the private per-character history.
--- Returns the presentation ("popup" or "toast") when the notice should be
--- shown immediately, false otherwise, and whether it was recorded.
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
    local presentation = Notifications.presentation(settings, key)
    local shown = (presentation == "popup" or presentation == "toast") and presentation or false
    if
        not settings
        or not guid
        or not at
        or not registry[key]
        or presentation == "off"
        or (counted[key] and not addon.isInteger(points, 1, 1000000))
    then
        return false
    end
    local entries = Notifications.list(settings, guid, at, true)
    for _, entry in ipairs(entries) do
        if
            opportunities[key]
            and scope ~= nil
            and entry.key == key
            and entry.scope == scope
            and entry.guild == guild
        then
            -- The same unchanged opportunity was already offered.
            return false
        end
        if
            entry.key == key
            and entry.subject == subject
            and entry.scope == scope
            and entry.guild == guild
            and (
                (offline and occurredAt and entry.offline and entry.occurredAt == occurredAt)
                or (not entry.deleted and at - entry.at < COOLDOWN)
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
    local entry = {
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
    entries[#entries + 1] = entry
    settings.notices[guid] = entries
    if offline and addon.DebugLog then
        addon.DebugLog.event("offline_notice_recovered")
    end
    return shown, true, entry
end

--- Toast duration in seconds from the persisted preference (default 5).
function Notifications.duration(settings)
    local value = settings and Notifications.preferences(settings).duration
    for _, allowed in ipairs(Notifications.durations) do
        if value == allowed then
            return value
        end
    end
    return 5
end
