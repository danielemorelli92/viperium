local _, addon = ...
if not addon.debugBuild then
    return
end

local L, Surface = addon.L, addon.LiveSurfaceChecks
local Checks = {}
addon.LiveChecks = Checks

local duration, timelineLimit = 45 * 60, 96
Checks.duration = duration
local events = {
    PLAYER_ENTERING_WORLD = "world_enter",
    PLAYER_LOGOUT = "logout",
    PLAYER_GUILD_UPDATE = "guild_update",
    GUILD_ROSTER_UPDATE = "roster_update",
    CLUB_MEMBER_PRESENCE_UPDATED = "guild_presence",
    PLAYER_EQUIPMENT_CHANGED = "equipment_change",
    PLAYER_TALENT_UPDATE = "talent_change",
    ACTIVE_TALENT_GROUP_CHANGED = "talent_group_change",
    BAG_UPDATE_DELAYED = "bag_change",
    TIME_PLAYED_MSG = "time_played",
    TRADE_SKILL_SHOW = "profession_open",
    SKILL_LINES_CHANGED = "skill_lines_change",
    NEW_RECIPE_LEARNED = "recipe_learned",
    TRADE_SKILL_ITEM_CRAFTED_RESULT = "crafted_result",
    AUCTION_HOUSE_SHOW = "auction_open",
    AUCTION_HOUSE_CLOSED = "auction_closed",
    AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = "auction_browse_update",
    OWNED_AUCTIONS_UPDATED = "auction_owned_update",
    BIDS_UPDATED = "auction_bids_update",
    ITEM_SEARCH_RESULTS_UPDATED = "auction_item_search_update",
    COMMODITY_SEARCH_RESULTS_UPDATED = "auction_commodity_search_update",
    TRADE_PLAYER_ITEM_CHANGED = "trade_player_offer_change",
    TRADE_TARGET_ITEM_CHANGED = "trade_target_offer_change",
    BANKFRAME_OPENED = "bank_open",
    BANKFRAME_CLOSED = "bank_close",
    PLAYERBANKSLOTS_CHANGED = "bank_change",
    TRADE_SHOW = "trade_open",
    TRADE_REQUEST_CANCEL = "trade_cancel",
    TRADE_ACCEPT_UPDATE = "trade_accept_update",
    TRADE_CLOSED = "trade_closed",
    MAIL_SEND_ATTEMPT = "mail_send_attempt",
    MAIL_SHOW = "mail_open",
    MAIL_SEND_INFO_UPDATE = "mail_draft_update",
    MAIL_LOCK_SEND_ITEMS = "mail_lock_attachment",
    MAIL_SEND_SUCCESS = "mail_sent_event",
    MAIL_SUCCESS = "mail_success_event",
    MAIL_INBOX_UPDATE = "mail_inbox_update",
    MAIL_FAILED = "mail_failed_event",
    MAIL_CLOSED = "mail_closed",
    LOOT_READY = "loot_ready",
    LOOT_OPENED = "loot_open",
    LOOT_SLOT_CLEARED = "loot_slot_cleared",
    LOOT_CLOSED = "loot_closed",
    CHAT_MSG_LOOT = "loot_chat",
    QUEST_TURNED_IN = "quest_turn_in",
    QUEST_LOG_UPDATE = "quest_update",
    GROUP_ROSTER_UPDATE = "group_roster_update",
    DUEL_FINISHED = "duel_finish",
}

local codes = {
    trade_complete = true,
    trade_cancel = true,
    mail_success_item_readable = true,
}
local focusedEvents = {
    equipment_change = true,
    profession_open = true,
    recipe_learned = true,
    bank_open = true,
    trade_open = true,
    trade_cancel = true,
    trade_complete = true,
    mail_open = true,
    mail_sent_event = true,
    mail_failed_event = true,
    quest_turn_in = true,
    duel_finish = true,
}
local pageOrder = {
    "overview",
    "members",
    "announcements",
    "discord",
    "activities",
    "crafting",
    "upgrades",
    "recipeExchange",
    "calendar",
    "groups",
    "dungeonLoot",
    "dungeonGuide",
    "dungeonQuests",
    "competitions",
    "tournaments",
    "notifications",
    "publicCopies",
    "diagnostics",
    "administration",
    "options",
}
local pageKeys = {}
for _, key in ipairs(pageOrder) do
    pageKeys[key] = true
end
for _, code in pairs(events) do
    codes[code] = true
end
local domainSignals = {
    "order_mail_send_observed",
    "order_mail_pickup_observed",
    "order_mail_return_observed",
    "order_mail_draft_prepared",
    "equipment_profile_announced",
    "mail_attachment_api_unavailable",
    "mail_attachment_cursor_busy",
    "mail_attachment_plan_unavailable",
    "mail_attachment_plan_ready",
    "mail_attachment_review",
    "mail_attachment_exact",
    "mail_pickup_target_readable",
    "order_delivery_applied",
    "order_delivery_pending",
    "order_delivery_manual",
    "loot_gather_cast",
    "loot_gather_source_unverified",
    "loot_fishing_context",
    "loot_gather_context",
    "loot_cultivated_context",
    "loot_creature_context",
    "loot_slots_snapshot",
    "loot_slot_confirmed",
    "loot_self_receipt",
    "loot_resource_receipt_confirmed",
    "loot_correlated",
    "loot_score_recorded",
    "loot_ambiguous",
    "upgrade_recipe_verified",
    "upgrade_recipe_published",
    "upgrade_recipe_received",
    "upgrade_recipe_notified",
    "order_audit_received",
    "quest_share_match",
    "public_copy_received",
    "offline_notice_recovered",
    "roster_cached",
    "profile_received",
    "calendar_saved",
    "calendar_signup",
    "calendar_lineup",
    "calendar_recovered",
    "order_reserved",
    "order_released",
    "order_mail_observed",
    "order_trade_observed",
    "order_sent",
    "order_received",
    "order_closed",
    "recipe_listing_changed",
    "group_published",
    "group_closed",
    "competition_created",
    "competition_finalized",
    "send_failed",
    "order_sync_applied",
    "order_created",
    "craft_catalogue_ready",
    "gear_offer_changed",
    "recipe_request_notified",
    "tournament_saved",
    "tournament_finalized",
    "calendar_notice_start",
    "calendar_notice_end",
    "competition_points_notified",
    "announcement_received",
    "gear_offer_received",
    "tournament_received",
    "calendar_sync_applied",
    "group_sync_applied",
    "competition_sync_applied",
    "recipe_sync_applied",
}
local domains = {}
for _, code in ipairs(domainSignals) do
    domains[code] = true
    codes[code] = true
end
local networkKeys = {
    "prefix",
    "guild",
    "cached",
    "cacheReady",
    "ready",
    "sourceOffline",
    "relaySent",
    "recovered",
    "delivered",
}
local ordered = {}
for code in pairs(codes) do
    ordered[#ordered + 1] = code
end
table.sort(ordered)

function Checks.attach(saved)
    if
        type(saved) == "table"
        and saved.version == addon.version
        and addon.isInteger(saved.started, 1, 4294967295)
        and type(saved.counts) == "table"
    then
        local counts = {}
        for _, code in ipairs(ordered) do
            local count = saved.counts[code]
            if addon.isInteger(count, 1, 9999) then
                counts[code] = count
            end
        end
        local timeline = {}
        local rows = type(saved.timeline) == "table" and saved.timeline or {}
        for index = math.max(1, #rows - timelineLimit + 1), #rows do
            local row = rows[index]
            if type(row) == "table" and codes[row.code] and addon.isInteger(row.elapsed, 0, duration) then
                timeline[#timeline + 1] = { code = row.code, elapsed = row.elapsed }
            end
        end
        local timing = type(saved.timing) == "table" and saved.timing or {}
        local cleaned = {}
        for _, name in ipairs({ "samples", "peak", "over16", "over50" }) do
            local value = timing[name]
            cleaned[name] = addon.isInteger(value, 0, 10000000) and value or 0
        end
        local network
        if type(saved.network) == "table" and addon.isHex(saved.ticket, 16) then
            network = {}
            for _, key in ipairs(networkKeys) do
                network[key] = saved.network[key] == true or nil
            end
            for _, key in ipairs({ "sent", "failed", "throttled" }) do
                local value = saved.network[key]
                network[key] = addon.isInteger(value, 0, 9999) and value or nil
            end
            network.peers = addon.isInteger(saved.network.peers, 0, 6) and saved.network.peers or nil
            network.role = addon.isInteger(saved.network.role, 1, 3) and saved.network.role or nil
        end
        local remote, scope = nil, saved.remote
        if
            type(scope) == "table"
            and type(scope.guild) == "string"
            and #scope.guild <= 80
            and scope.guild:match("^%d+:%d+:%d+$")
            and addon.isGUID(scope.owner)
        then
            remote = { guild = scope.guild, owner = scope.owner }
        end
        return {
            version = addon.version,
            started = saved.started,
            extended = saved.extended == true or nil,
            counts = counts,
            timeline = timeline,
            timing = cleaned,
            ticket = network and saved.ticket,
            network = network,
            remote = remote,
            surfaces = Surface.attach(saved.surfaces, saved.extended == true),
            pages = Checks.restorePages(saved.pages),
        }
    end
end

local function active(report, at)
    return report and at and at >= report.started and at - report.started <= duration
end

function Checks.restorePages(saved)
    local pages = {}
    if type(saved) == "table" then
        for key in pairs(pageKeys) do
            local layout = saved[key]
            if addon.isInteger(layout, 1, 3) then
                pages[key] = layout
            end
        end
    end
    return pages
end

function Checks.observePage(report, key, width, at)
    if active(report, at) and pageKeys[key] and addon.isInteger(math.floor(width or 0), 1, 8192) then
        local pages = report.pages
        local current, layout = pages[key] or 0, width >= 940 and 2 or 1
        if current == 0 then
            pages[key] = layout
        elseif current ~= layout then
            pages[key] = 3
        end
    end
end

local function increment(report, code, at)
    if not code then
        return
    end
    report.counts[code] = math.min(9999, (report.counts[code] or 0) + 1)
    local elapsed = at - report.started
    local previous = report.timeline[#report.timeline]
    if previous and previous.code == code and previous.elapsed == elapsed then
        return
    end
    if #report.timeline >= timelineLimit then
        table.remove(report.timeline, 1)
    end
    report.timeline[#report.timeline + 1] = { code = code, elapsed = elapsed }
end

function Checks.observeSignal(report, code, at)
    if
        domains[code]
        and active(report, at)
        and (report.extended or code == "loot_score_recorded" or code:sub(1, 5) ~= "loot_")
    then
        increment(report, code, at)
        Surface.signal(report, code)
    end
end

function Checks.sampleSurfaces(report, core)
    local platform = core.platform
    if active(report, platform:serverTime()) then
        local now = platform:time()
        if now then
            Surface.tick(report, core, now)
        end
    end
end

function Checks.status(report, core, at)
    if not active(report, at) then
        return L.liveChecksEnded
    end
    local result = report.network
    if not result then
        if core.liveCheckShare and core.liveCheckShare:capturing(report) then
            return L.liveShareActive
        end
        return L.liveChecksActive
    elseif not core:ready() or not core.sync or core.rosterStaleAt then
        return L.liveChecksNetworkUnavailable
    elseif result.role == 1 and result.ready then
        return L.liveChecksNetworkReady
    elseif result.role == 2 and result.delivered then
        return L.liveChecksNetworkDelivered
    elseif result.role == 3 and result.recovered then
        return L.liveChecksNetworkRecovered
    elseif result.role then
        return L.liveChecksNetworkWait[result.role]
    end
    return L.liveChecksNetworkInvite
end

function Checks.measureStart(report, platform)
    if active(report, platform:serverTime()) then
        local started = platform:read(platform.api.debugprofilestop)
        return type(started) == "number" and started or nil
    end
end

function Checks.measureEnd(report, platform, started)
    local ended = platform:read(platform.api.debugprofilestop)
    if type(ended) ~= "number" or ended < started or ended - started > 60000 then
        return
    end
    local timing = report.timing
    local microseconds = math.floor((ended - started) * 1000)
    timing.samples = timing.samples + 1
    timing.peak = math.max(timing.peak, microseconds)
    if microseconds >= 16000 then
        timing.over16 = timing.over16 + 1
    end
    if microseconds >= 50000 then
        timing.over50 = timing.over50 + 1
    end
end

function Checks.observe(report, core, event, first, second)
    local code = events[event]
    local surface = Surface.relevant(event, report.extended)
    if not (code and (report.extended or focusedEvents[code])) and not surface then
        return
    end
    local at = core.platform:serverTime()
    if not active(report, at) then
        return
    end
    local api = core.platform.api
    if surface then
        local now = core.platform:time()
        if now then
            Surface.observe(report, core, event, first, second, now)
        end
    end
    if event == "UI_INFO_MESSAGE" or event == "UI_ERROR_MESSAGE" then
        first = core.platform:plain(first)
        if
            event == "UI_INFO_MESSAGE"
            and api.LE_GAME_ERR_TRADE_COMPLETE
            and first == api.LE_GAME_ERR_TRADE_COMPLETE
        then
            code = "trade_complete"
        elseif api.LE_GAME_ERR_TRADE_CANCELLED and first == api.LE_GAME_ERR_TRADE_CANCELLED then
            code = "trade_cancel"
        end
    elseif
        report.extended
        and event == "MAIL_SUCCESS"
        and addon.isInteger(core.platform:plain(first), 1, 4294967295)
    then
        increment(report, "mail_success_item_readable", at)
    end
    if report.extended or focusedEvents[code] then
        increment(report, code, at)
    end
end

local function appendPages(report, lines)
    local compact, wide = {}, {}
    for _, key in ipairs(pageOrder) do
        local layout = report.pages and report.pages[key]
        if layout == 1 or layout == 3 then
            compact[#compact + 1] = L[key]
        end
        if layout == 2 or layout == 3 then
            wide[#wide + 1] = L[key]
        end
    end
    if #compact > 0 or #wide > 0 then
        lines[#lines + 1] = ""
        if #compact > 0 then
            lines[#lines + 1] = L.liveChecksPagesCompact:format(table.concat(compact, ", "))
        end
        if #wide > 0 then
            lines[#lines + 1] = L.liveChecksPagesWide:format(table.concat(wide, ", "))
        end
    end
end

local function appendNetwork(report, core, at, lines)
    if not report.network then
        return
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = L.liveChecksNetwork
    lines[#lines + 1] = Checks.status(report, core, at)
    if report.network.role then
        lines[#lines + 1] = L.liveChecksNetworkRoles[report.network.role]
    end
    lines[#lines + 1] = L.liveChecksNetworkPeers:format(report.network.peers or 0)
    lines[#lines + 1] = L.liveChecksNetworkTraffic:format(
        report.network.sent or 0,
        report.network.failed or 0,
        report.network.throttled or 0
    )
    local function networkProbe(key)
        local status = report.network[key] and L.liveChecksOk or L.liveChecksCheck
        lines[#lines + 1] = L.liveChecksNetworkSteps[key] .. " | " .. status
    end
    networkProbe("prefix")
    networkProbe("guild")
    if report.network.role == 1 then
        networkProbe("ready")
    elseif report.network.role == 2 then
        networkProbe("cached")
        networkProbe("relaySent")
        networkProbe("delivered")
    elseif report.network.role == 3 then
        networkProbe("cacheReady")
        networkProbe("sourceOffline")
        networkProbe("recovered")
    end
end

local function appendObserved(report, lines, heading, list, nativeOnly)
    local shown = false
    for _, code in ipairs(list) do
        local count = report.counts[code]
        if count and (not nativeOnly or not domains[code]) then
            if not shown then
                lines[#lines + 1] = ""
                lines[#lines + 1] = heading
                shown = true
            end
            lines[#lines + 1] = L.liveChecksObserved:format(code, count)
        end
    end
end

-- Local export only: no clock/API reads, session start or shared-report fields.
function Checks.appendLocalSummary(lines, report)
    local missing = "NOT_CAPTURED"
    local samples, peak, errors = missing, missing, missing
    if
        type(report) == "table"
        and report.version == addon.version
        and addon.isInteger(report.started, 1, 4294967295)
        and type(report.counts) == "table"
        and report.network == nil
        and report.remote == nil
        and report.ticket == nil
    then
        local timing = report.timing
        if
            type(timing) == "table"
            and addon.isInteger(timing.samples, 1, 10000000)
            and addon.isInteger(timing.peak, 0, 60000000)
        then
            samples, peak = tostring(timing.samples), ("%.2f"):format(timing.peak / 1000)
        end
        local count = addon.DebugLog.localErrorCount(report.started, report.started + duration)
        if addon.isInteger(count, 0, 160 * 999999) then
            errors = tostring(count)
        end
    end
    lines[#lines + 1] = ("COLLAUDO_LOCALE | samples=%s peak_ms=%s retained_errors=%s"):format(
        samples,
        peak,
        errors
    )
end

function Checks.export(report, core, at)
    local lines = {
        L.liveChecksHeader:format(addon.version),
        L.liveChecksWindow:format(
            report.started,
            at,
            active(report, at) and L.liveChecksRunning or L.liveChecksFinished
        ),
    }
    for _, line in ipairs(core:report()) do
        lines[#lines + 1] = line
    end
    if report.extended and report.counts.profession_open then
        local profile = core:ready() and core.profiles:localProfile(core.character)
        local combat = profile and profile.combat
        local specialization = combat and next(combat.professionSpecs or {})
        lines[#lines + 1] = L.liveChecksProfessionSpec
            .. " | "
            .. (specialization and L.liveChecksOk or L.liveChecksCheck)
    end
    local timing = report.timing
    if timing.samples > 0 then
        lines[#lines + 1] =
            L.liveChecksTiming:format(timing.samples, timing.peak / 1000, timing.over16, timing.over50)
    end
    appendNetwork(report, core, at, lines)
    appendPages(report, lines)

    Surface.append(report, lines)
    appendObserved(report, lines, L.liveChecksEvents, ordered, true)
    appendObserved(report, lines, L.liveChecksDomainEvents, domainSignals)
    if #report.timeline > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = L.liveChecksTimeline
        for _, row in ipairs(report.timeline) do
            lines[#lines + 1] = ("%05ds %s"):format(row.elapsed, row.code)
        end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = L.liveChecksErrors
    if not addon.DebugLog.appendErrors(lines, report.started, math.min(at, report.started + duration)) then
        lines[#lines + 1] = L.liveChecksNoErrors
    end
    return table.concat(lines, "\n")
end

function Checks.open(core, restart, network, extended, quiet)
    local at = core.platform:serverTime()
    if not at or not core.platform:time() then
        return "clockUnavailable"
    end
    local report = _G.ViperiumTestReport
    if not report or restart then
        report = {
            version = addon.version,
            started = at,
            extended = extended == true or nil,
            surfaces = {},
            counts = {},
            pages = {},
            timeline = {},
            timing = { samples = 0, peak = 0, over16 = 0, over50 = 0 },
        }
        if network then
            report.ticket = core.platform:nonce("live checks:" .. (core.character or ""))
            report.network = {}
        end
        _G.ViperiumTestReport = report
        core.liveCheckNetwork:start(report)
        Surface.begin(report, core, core.platform:time())
        addon.DebugLog.event("live_checks_started")
        if quiet then
            return "liveChecksActive"
        end
    end
    addon.DebugLog.showReport(Checks.export(report, core, at), L.liveChecksCopy)
end
