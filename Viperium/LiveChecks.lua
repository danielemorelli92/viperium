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
    LOOT_OPENED = "loot_open",
    LOOT_SLOT_CLEARED = "loot_slot_cleared",
    QUEST_TURNED_IN = "quest_turn_in",
    QUEST_LOG_UPDATE = "quest_update",
    GROUP_ROSTER_UPDATE = "group_roster_update",
    DUEL_FINISHED = "duel_finish",
}

local codes = {
    trade_complete = true,
    trade_cancel = true,
    fishing_loot_open = true,
    fishing_item_readable = true,
    loot_item_readable = true,
    fishing_slot_cleared = true,
    mail_success_item_readable = true,
}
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
    "loot_fishing_context",
    "loot_gather_context",
    "loot_slots_snapshot",
    "loot_slot_confirmed",
    "loot_self_receipt",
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
        and addon.isHex(saved.ticket, 16)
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
        local network, models = {}, {}
        if type(saved.network) == "table" then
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
        if type(saved.models) == "table" then
            for _, case in ipairs(addon.LiveCheckModels.cases) do
                if type(saved.models[case.key]) == "boolean" then
                    models[case.key] = saved.models[case.key]
                end
            end
        end
        return {
            version = addon.version,
            started = saved.started,
            counts = counts,
            timeline = timeline,
            timing = cleaned,
            ticket = saved.ticket,
            network = network,
            models = models,
            surfaces = Surface.attach(saved.surfaces),
        }
    end
end

local function active(report, at)
    return report and at and at >= report.started and at - report.started <= duration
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
    if domains[code] and active(report, at) then
        increment(report, code, at)
        Surface.signal(report, code)
    end
end

function Checks.runLocal(report, platform)
    if not report.modelsDone and active(report, platform:serverTime()) then
        report.modelsDone = not addon.LiveCheckModels.step(report.models)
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

function Checks.networkStatus(report, core, at)
    local result = report.network
    if not active(report, at) then
        return L.liveChecksNetworkEnded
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
    local surface = Surface.relevant(event)
    if not code and not surface and event ~= "LOOT_CLOSED" then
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
    elseif event == "LOOT_OPENED" then
        report.fishingSlots = nil
        local fishing = core.platform:read(api.IsFishingLoot) == true
        if fishing then
            increment(report, "fishing_loot_open", at)
        end
        local number = core.platform:read(api.GetNumLootItems)
        if addon.isInteger(number, 1, 24) then
            local slots = {}
            for index = 1, number do
                local link = core.platform:read(api.GetLootSlotLink, index)
                if addon.Order.item(link) then
                    slots[index] = true
                end
            end
            if next(slots) then
                increment(report, "loot_item_readable", at)
                if fishing then
                    report.fishingSlots = slots
                    increment(report, "fishing_item_readable", at)
                end
            end
        end
    elseif event == "LOOT_SLOT_CLEARED" then
        local slot = core.platform:plain(first)
        if addon.isInteger(slot, 1, 24) and report.fishingSlots and report.fishingSlots[slot] then
            report.fishingSlots[slot] = nil
            increment(report, "fishing_slot_cleared", at)
        end
    elseif event == "LOOT_CLOSED" then
        report.fishingSlots = nil
    elseif event == "MAIL_SUCCESS" and addon.isInteger(core.platform:plain(first), 1, 4294967295) then
        increment(report, "mail_success_item_readable", at)
    end
    increment(report, code, at)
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
    local function probe(label, result)
        lines[#lines + 1] = label .. " | " .. (result and L.liveChecksOk or L.liveChecksCheck)
    end
    local verified = core:verified() and not core.rosterStaleAt
    probe(L.liveChecksClient, core.build.project == addon.project and core.build.interface == 16001)
    probe(L.liveChecksClock, at > 0)
    probe(L.liveChecksGuild, core.state == "authorized")
    probe(L.liveChecksRoster, verified)
    probe(L.liveChecksPrefix, verified and core.registered)
    local profile = verified and core.profiles:localProfile(core.character)
    local private = core.private.sessionRecord
    probe(L.liveChecksEquipment, profile and next(profile.equipment or {}))
    probe(L.liveChecksProfessions, profile and profile.professions)
    probe(L.liveChecksTalents, profile and profile.talents)
    probe(L.liveChecksCombat, profile and profile.combat)
    local combat = profile and profile.combat
    probe(L.liveChecksSpecialization, combat and combat.specialization)
    probe(L.liveChecksPrimary, combat and combat.primary)
    probe(L.liveChecksProfessionSpec, combat and next(combat.professionSpecs or {}))
    local api = core.platform.api
    probe(
        L.liveChecksLootAPI,
        type(api.GetLootSlotInfo) == "function"
            and type(api.GetLootSlotLink) == "function"
            and type(api.LOOT_ITEM_SELF) == "string"
    )
    probe(L.liveChecksGatherAPI, type(api.GetLootSourceInfo) == "function")
    probe(
        L.liveChecksMailAttachmentsAPI,
        type(api.ClickSendMailItemButton) == "function"
            and type(api.GetCursorInfo) == "function"
            and api.C_Container
            and type(api.C_Container.SplitContainerItem) == "function"
    )
    probe(L.liveChecksBags, private and type(private.bags) == "table" and private.bags.complete)
    probe(L.liveChecksBank, private and type(private.bank) == "table" and private.bank.complete)
    for _, line in ipairs(core:report()) do
        lines[#lines + 1] = line
    end
    local timing = report.timing
    if timing.samples > 0 then
        lines[#lines + 1] =
            L.liveChecksTiming:format(timing.samples, timing.peak / 1000, timing.over16, timing.over50)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = L.liveChecksModels
    for _, case in ipairs(addon.LiveCheckModels.cases) do
        local result = report.models[case.key]
        local status = result == nil and L.liveChecksCheck or result and L.liveChecksOk or L.liveChecksFailed
        lines[#lines + 1] = L.liveChecksModelNames[case.key] .. " | " .. status
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = L.liveChecksNetwork
    lines[#lines + 1] = Checks.networkStatus(report, core, at)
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
        probe(L.liveChecksNetworkSteps[key], report.network[key])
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
    lines[#lines + 1] = ""
    Surface.append(report, lines)
    local function observation(code)
        local count = report.counts[code]
        lines[#lines + 1] = count and L.liveChecksObserved:format(code, count)
            or L.liveChecksPending:format(code)
    end
    lines[#lines + 1] = L.liveChecksEvents
    for _, code in ipairs(ordered) do
        if not domains[code] then
            observation(code)
        end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = L.liveChecksDomainEvents
    for _, code in ipairs(domainSignals) do
        observation(code)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = L.liveChecksTimeline
    for _, row in ipairs(report.timeline) do
        lines[#lines + 1] = ("%05ds %s"):format(row.elapsed, row.code)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = addon.DebugLog.export()
    return table.concat(lines, "\n")
end

function Checks.open(core, restart)
    local at = core.platform:serverTime()
    if not at or not core.platform:time() then
        return "clockUnavailable"
    end
    local report = _G.ViperiumTestReport
    if not report or restart then
        report = {
            version = addon.version,
            started = at,
            ticket = core.platform:nonce("live checks:" .. (core.character or "")),
            models = {},
            surfaces = {},
            network = {},
            counts = {},
            timeline = {},
            timing = { samples = 0, peak = 0, over16 = 0, over50 = 0 },
        }
        _G.ViperiumTestReport = report
        core.liveCheckNetwork:start(report)
        Surface.begin(report, core, core.platform:time())
        Checks.runLocal(report, core.platform)
        addon.DebugLog.event("live_checks_started")
    end
    addon.DebugLog.showReport(Checks.export(report, core, at), L.liveChecksCopy)
end
