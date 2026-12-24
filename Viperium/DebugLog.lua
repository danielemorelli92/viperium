local name, addon = ...
if not addon.debugBuild then
    return
end

local Log = {}
addon.DebugLog = Log

local api = _G
local limit = 160
local entries = {}
local signals = {
    order_mail_send_observed = true,
    order_mail_pickup_observed = true,
    order_mail_return_observed = true,
    order_mail_draft_prepared = true,
    equipment_profile_announced = true,
    mail_attachment_api_unavailable = true,
    mail_attachment_cursor_busy = true,
    mail_attachment_plan_unavailable = true,
    mail_attachment_plan_ready = true,
    mail_attachment_review = true,
    mail_attachment_exact = true,
    mail_pickup_target_readable = true,
    order_delivery_applied = true,
    order_delivery_pending = true,
    order_delivery_manual = true,
    loot_gather_cast = true,
    loot_gather_source_unverified = true,
    loot_fishing_context = true,
    loot_gather_context = true,
    loot_cultivated_context = true,
    loot_creature_context = true,
    loot_slots_snapshot = true,
    loot_slot_confirmed = true,
    loot_self_receipt = true,
    loot_resource_receipt_confirmed = true,
    loot_correlated = true,
    loot_score_recorded = true,
    loot_ambiguous = true,
    upgrade_recipe_verified = true,
    upgrade_recipe_published = true,
    upgrade_recipe_received = true,
    upgrade_recipe_notified = true,
    order_audit_received = true,
    quest_share_match = true,
    public_copy_received = true,
    offline_notice_recovered = true,
    loaded = true,
    live_checks_started = true,
    order_sync_applied = true,
    calendar_sync_applied = true,
    group_sync_applied = true,
    competition_sync_applied = true,
    recipe_sync_applied = true,
    debug_probe = true,
    roster_cached = true,
    event_unavailable = true,
    profile_received = true,
    order_reserved = true,
    order_released = true,
    order_mail_observed = true,
    order_trade_observed = true,
    order_enchant_observed = true,
    order_sent = true,
    order_received = true,
    order_closed = true,
    recipe_listing_changed = true,
    entering_world = true,
    logout = true,
    access_authorized = true,
    access_denied = true,
    access_unknown = true,
    prefix_failed = true,
    send_failed = true,
    calendar_saved = true,
    calendar_cancelled = true,
    calendar_signup = true,
    calendar_lineup = true,
    calendar_recovered = true,
    calendar_edit_conflict = true,
    group_published = true,
    group_closed = true,
    group_moderated = true,
    competition_created = true,
    competition_finalized = true,
    competition_edited = true,
    event_removed = true,
    order_created = true,
    craft_catalogue_ready = true,
    gear_offer_changed = true,
    gear_offer_received = true,
    recipe_request_notified = true,
    tournament_saved = true,
    tournament_finalized = true,
    tournament_received = true,
    calendar_notice_start = true,
    calendar_notice_end = true,
    competition_points_notified = true,
    announcement_received = true,
}
local categories = {
    lua = true,
    nil_value = true,
    arguments = true,
    restricted = true,
    arithmetic = true,
}
local sources = {
    livesurfacechecks = true,
    noticesession = true,
    finalizations = true,
    relayrecords = true,
    publicrelay = true,
    publicrelayview = true,
    craftingboardview = true,
    dungeoncatalogue = true,
    livecheckshare = true,
    base = true,
    locale = true,
    digest = true,
    store = true,
    auth = true,
    wire = true,
    permissions = true,
    sync = true,
    platform = true,
    rosterreader = true,
    profile = true,
    profilereader = true,
    recipereader = true,
    profilecodec = true,
    profilesync = true,
    containerreader = true,
    private = true,
    notifications = true,
    memberprofiles = true,
    guildpolicy = true,
    order = true,
    orderwire = true,
    ordertransport = true,
    orderlifecycle = true,
    orderreadiness = true,
    orderaudit = true,
    craftcatalog = true,
    slicedsort = true,
    questshare = true,
    deliveryreader = true,
    mailattachments = true,
    lootevidence = true,
    upgraderecipenotice = true,
    deliveryobservations = true,
    crafting = true,
    upgrade = true,
    bagupgrade = true,
    upgradereader = true,
    upgrades = true,
    recipeitemreader = true,
    recipeexchangemodel = true,
    recipeexchange = true,
    calendardate = true,
    calendarevent = true,
    calendarwire = true,
    recordwire = true,
    recordtransport = true,
    groupmodel = true,
    groupwire = true,
    groups = true,
    groupsview = true,
    competitionmodel = true,
    competitionwire = true,
    competitions = true,
    competitionevidence = true,
    battlegroundhonor = true,
    competitionview = true,
    calendartransport = true,
    calendar = true,
    core = true,
    widgets = true,
    memberdirectory = true,
    profileview = true,
    membersview = true,
    adminview = true,
    craftingview = true,
    upgradeview = true,
    recipeexchangeview = true,
    calendarform = true,
    calendarview = true,
    ui = true,
    commands = true,
    main = true,
    debuglog = true,
    livechecks = true,
    livecheckmodels = true,
    livechecknetwork = true,
    outbox = true,
}

local function integer(value, high)
    return addon.isInteger(value, 0, high)
end

local function plainString(value)
    return not (api.issecretvalue and api.issecretvalue(value)) and type(value) == "string"
end

local function site(text)
    local path = text:lower():gsub("\\", "/"):gsub('^%s*%[string "@', "")
    local file, line = path:match('^%s*@?interface/addons/viperium/(%a+)%.lua[%]" ]*:(%d+)')
    if not file then
        file, line = path:match('^%s*@?viperium/(%a+)%.lua[%]" ]*:(%d+)')
    end
    line = tonumber(line)
    if sources[file] and integer(line, 999999) then
        return ("%s.lua:%d"):format(file, line)
    end
end

local function validSite(value)
    if value == "native_api" then
        return true
    end
    if type(value) ~= "string" then
        return false
    end
    local file, line = value:match("^(%a+)%.lua:(%d+)$")
    return sources[file] == true and #line <= 6
end

local function timestamp()
    if type(api.GetServerTime) == "function" then
        local ok, value = pcall(api.GetServerTime)
        if ok and not (api.issecretvalue and api.issecretvalue(value)) and integer(value, 4294967295) then
            return value
        end
    end
    return 0
end

local function append(row)
    row.version = row.version or addon.version
    local last = entries[#entries]
    if
        last
        and row.version == last.version
        and row.code == last.code
        and row.site == last.site
        and row.stack == last.stack
        and row.at >= last.at
        and row.at - last.at < 30
    then
        last.at, last.count = row.at, math.min(last.count + row.count, 999999)
        return
    end
    if #entries == limit then
        local evict
        for i, entry in ipairs(entries) do
            if not entry.site then
                evict = i
                break
            end
        end
        if not evict and not row.site then
            return
        end
        table.remove(entries, evict or 1)
    end
    entries[#entries + 1] = row
end

function Log.event(code)
    if signals[code] then
        local at = timestamp()
        append({ code = code, at = at, count = 1 })
        if addon.LiveChecks and api.ViperiumTestReport then
            addon.LiveChecks.observeSignal(api.ViperiumTestReport, code, at)
        end
    end
end

local function classify(text)
    text = text:lower()
    if text:find("secret", 1, true) or text:find("protected", 1, true) or text:find("forbidden", 1, true) then
        return "restricted"
    elseif text:find("nil value", 1, true) then
        return "nil_value"
    elseif text:find("bad argument", 1, true) or text:find("usage:", 1, true) then
        return "arguments"
    elseif text:find("arithmetic", 1, true) then
        return "arithmetic"
    end
    return "lua"
end

function Log.capture(message, caught)
    if addon.releaseBlocked then
        return
    end
    if not plainString(message) then
        return
    end
    message = message:sub(1, 1536)
    local location = site(message)
    if not location and not caught then
        return
    end
    local stack, seen = {}, {}
    if type(api.debugstack) == "function" then
        local ok, trace = pcall(api.debugstack, 2, 16, 0)
        if ok and plainString(trace) then
            for line in trace:sub(1, 4096):gmatch("[^\r\n]+") do
                local frame = site(line)
                if frame and frame ~= location and not seen[frame] then
                    seen[frame] = true
                    stack[#stack + 1] = frame
                    if #stack == 6 then
                        break
                    end
                end
            end
        end
    end
    append({
        code = classify(message),
        site = location or "native_api",
        stack = table.concat(stack, ","),
        at = timestamp(),
        count = 1,
    })
end

local function recordedVersion(value)
    if type(value) ~= "string" or #value > 32 then
        return nil
    end
    local channel = value:match("^%d+%.%d+%.%d+%-(%a+)%.%d+$")
    if channel == "alpha" or channel == "beta" or channel == "rc" or value:match("^%d+%.%d+%.%d+$") then
        return value
    end
end

function Log.attach(saved)
    local pending = entries
    entries = {}
    local previous = type(saved) == "table" and saved.format == 1 and saved.entries
    if type(previous) == "table" then
        for i = math.max(1, #previous - limit + 1), #previous do
            local row = previous[i]
            if
                type(row) == "table"
                and integer(row.at, 4294967295)
                and integer(row.count, 999999)
                and row.count > 0
            then
                if not row.site and signals[row.code] then
                    append({
                        code = row.code,
                        at = row.at,
                        count = row.count,
                        version = recordedVersion(row.version) or "unknown",
                    })
                elseif validSite(row.site) and categories[row.code] then
                    local stack = {}
                    if type(row.stack) == "string" and #row.stack <= 200 then
                        for frame in row.stack:gmatch("[^,]+") do
                            if validSite(frame) and #stack < 6 then
                                stack[#stack + 1] = frame
                            end
                        end
                    end
                    append({
                        code = row.code,
                        site = row.site,
                        stack = table.concat(stack, ","),
                        at = row.at,
                        count = row.count,
                        version = recordedVersion(row.version) or "unknown",
                    })
                end
            end
        end
    end
    for _, row in ipairs(pending) do
        append(row)
    end
    return { format = 1, entries = entries }
end

local function formatEntry(row)
    local location = row.site and (" [" .. row.site .. "]") or ""
    local stack = row.stack and row.stack ~= "" and (" <- " .. row.stack) or ""
    local version = row.version ~= addon.version and (" | addon " .. row.version) or ""
    return ("%d %s %s%s x%d%s%s"):format(
        row.at,
        row.site and "ERROR" or "EVENT",
        row.code,
        location,
        row.count,
        stack,
        version
    )
end

function Log.appendErrors(lines, first, last)
    local found = false
    for _, row in ipairs(entries) do
        if row.site and row.version == addon.version and row.at >= first and row.at <= last then
            lines[#lines + 1] = formatEntry(row)
            found = true
        end
    end
    return found
end

function Log.errorCount(first)
    local count = 0
    for _, row in ipairs(entries) do
        if row.site and row.version == addon.version and row.at >= first then
            count = count + row.count
        end
    end
    return count
end

-- Counts only retained, validated errors in the local collaudo window.
function Log.localErrorCount(first, last)
    local count = 0
    for _, row in ipairs(entries) do
        if
            type(row) == "table"
            and row.version == addon.version
            and categories[row.code]
            and validSite(row.site)
            and integer(row.at, 4294967295)
            and row.at >= first
            and row.at <= last
            and integer(row.count, 999999)
            and row.count > 0
        then
            count = count + row.count
        end
    end
    return count
end

function Log.export()
    local lines = { "Viperium " .. addon.version .. " | debug | time=Unix UTC" }
    if type(api.GetBuildInfo) == "function" then
        local ok, version, build, _, interface = pcall(api.GetBuildInfo)
        if
            ok
            and plainString(version)
            and #version <= 16
            and version:match("^%d+%.%d+%.%d+$")
            and plainString(build)
            and #build <= 10
            and build:match("^%d+$")
            and integer(interface, 999999)
        then
            lines[#lines + 1] = ("WoW %s | build %s | interface %d"):format(version, build, interface)
        end
    end
    for _, row in ipairs(entries) do
        lines[#lines + 1] = formatEntry(row)
    end
    return table.concat(lines, "\n")
end

function Log.showReport(report, instruction)
    if not Log.window then
        local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        frame:SetSize(680, 420)
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("DIALOG")
        addon.Theme.solid(frame)
        frame:SetClampedToScreen(true)
        frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
        frame:SetBackdropColor(0.08, 0.11, 0.095, 0.99)
        local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        hint:SetPoint("TOPLEFT", 16, -16)
        local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -3, -3)
        close:SetScript("OnClick", function()
            frame:Hide()
        end)
        local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 16, -45)
        scroll:SetPoint("BOTTOMRIGHT", -30, 16)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetWidth(615)
        edit:SetFontObject("ChatFontNormal")
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetScript("OnEscapePressed", function()
            frame:Hide()
        end)
        scroll:SetScrollChild(edit)
        Log.window, Log.edit, Log.hint = frame, edit, hint
    end
    Log.hint:SetText(instruction)
    Log.edit:SetText(report)
    Log.window:Show()
    Log.edit:SetFocus()
    Log.edit:HighlightText()
end

-- Voluntary debug-only probe. Never retain or print an equipped link/name.
local function setProbe(slot)
    local L = addon.L
    local platform = addon.Platform.new(api)
    local build = platform:plain(platform:build().build)
    build = type(build) == "string" and build:match("^%d%d%d%d%d%d?$") and build or "?"
    local paperDoll = api.C_PaperDollInfo
    local index = paperDoll and platform:read(paperDoll.GetInventorySlotInfo, slot)
    local link = index and platform:read(api.GetInventoryItemLink, "player", index)
    local method = api.C_Item and api.C_Item.GetItemInfo
    local ready, state = false, L.debugSetUnknown
    if type(link) == "string" and type(method) == "function" then
        local result = { pcall(method, link) }
        ready = result[1] and plainString(result[2]) and plainString(result[3])
        if ready then
            -- GetItemInfo's setID is return #16; pcall adds the success value.
            local raw = result[17]
            if platform:plain(raw) ~= nil then
                if raw == 0 then
                    state = "0"
                elseif addon.isInteger(raw, 1, 4294967295) then
                    state = ("positive (%d)"):format(raw)
                end
            elseif not (api.issecretvalue and api.issecretvalue(raw)) then
                state = "nil"
            end
        end
    end
    api.print(L.debugSetResult:format(build, ready and L.debugSetReady or L.debugSetNotReady, state))
end

function Log.command(args)
    if addon.releaseBlocked then
        return
    end
    local L = addon.L
    local input = addon.trim(args or "")
    local action, slot = input:match("^(%S+)%s*(.*)$")
    if action == L.debugSetCommand then
        local slots = {
            [L.debugSetHead] = "HeadSlot",
            [L.debugSetNeck] = "NeckSlot",
            [L.debugSetShoulder] = "ShoulderSlot",
        }
        local selected = slot == "" and "NeckSlot" or slots[slot]
        if selected then
            setProbe(selected)
        else
            api.print(L.debugSetHelp)
        end
        return
    end
    if input == L.debugProbeCommand then
        local ok, message = pcall(function()
            error("Viperium debug probe")
        end)
        if not ok then
            Log.capture(message, true)
            Log.event("debug_probe")
        end
    end
    Log.showReport(Log.export(), L.debugCopy)
end

if type(api.geterrorhandler) == "function" and type(api.seterrorhandler) == "function" then
    local previous = api.geterrorhandler()
    if type(previous) == "function" then
        api.seterrorhandler(function(message, ...)
            pcall(Log.capture, message)
            return previous(message, ...)
        end)
    end
end

if type(api.CreateFrame) == "function" then
    local frame = api.CreateFrame("Frame")
    frame:RegisterEvent("ADDON_LOADED")
    frame:RegisterEvent("ADDON_ACTION_BLOCKED")
    frame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    frame:SetScript("OnEvent", function(self, event, source)
        if addon.releaseBlocked or not plainString(source) or source ~= name then
            return
        end
        if event == "ADDON_LOADED" then
            self:UnregisterEvent("ADDON_LOADED")
            api.ViperiumDebugLog = Log.attach(api.ViperiumDebugLog)
            Log.event("loaded")
        else
            append({ code = "restricted", site = "native_api", at = timestamp(), count = 1 })
        end
    end)
end
if api.SlashCmdList then
    api.SLASH_VIPERIUMLOG1 = "/viperiumlog"
    api.SlashCmdList.VIPERIUMLOG = Log.command
end
