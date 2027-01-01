local name, addon = ...
-- Where the addon begins: at ADDON_LOADED it makes the core and the interface,
-- hears the client's events (MainEvents) and starts the half-second beat.
local frame = CreateFrame("Frame")

-- In place of the addon, one line in the chat once the client shows it.
local function giveUp(text)
    frame:UnregisterAllEvents()
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:SetScript("OnUpdate", nil)
    frame:SetScript("OnEvent", function()
        frame:UnregisterAllEvents()
        if addon.L then
            print(addon.L[text])
        end
    end)
end

if not addon.complete() then
    giveUp("updateNeedsRestart")
    return
end

local platform = addon.Platform.new(_G)
local Events = addon.MainEvents
local handlers = Events.handlers
local core, ui, ticker

local function suspend(required)
    addon.releaseBlocked = true
    _G.SLASH_VIPERIUM1, _G.SLASH_VIPERIUM2, _G.SLASH_VIPERIUMLOG1 = nil, nil, nil
    SlashCmdList.VIPERIUM, SlashCmdList.VIPERIUMLOG = nil, nil
    local aliases = platform.api.hash_SlashCmdList
    if type(aliases) == "table" then
        aliases["/VM"], aliases["/VIPERIUM"], aliases["/VIPERIUMLOG"] = nil, nil, nil
    end
    if ticker and ticker.Cancel then
        ticker:Cancel()
    end
    ui:suspendRelease(required)
end

local function watchDeaths(on)
    for event in pairs(Events.hunt) do
        pcall(on and frame.RegisterEvent or frame.UnregisterEvent, frame, event)
    end
end

-- The lines of the channels and of the system, for the recruiting campaign; the
-- rolls for the loot of a raid need those of the system too.
local campaign, rolling = {}, false
local function watchLines()
    local wanted = { CHAT_MSG_CHANNEL = campaign.channel, CHAT_MSG_SYSTEM = campaign.system or rolling }
    for event in pairs(Events.recruit) do
        pcall(wanted[event] and frame.RegisterEvent or frame.UnregisterEvent, frame, event)
    end
end

local function watchRecruiting(channel, system)
    campaign.channel, campaign.system = channel, system
    watchLines()
end

local function watchRolls(on)
    rolling = on
    watchLines()
end

-- A version the owner suspended stays off and keeps the saved data as is, and so
-- does one without its facts.
local function staysOff()
    local suspended = addon.DesktopData.suspended(_G.ViperiumDesktop, addon.version)
    if suspended then
        addon.releaseBlocked = true
        addon.SuspendedView.new(suspended)
        return true
    elseif addon.databaseMissing then
        addon.releaseBlocked = true
        addon.SuspendedView.newWithoutData()
        return true
    end
    return false
end

local function makeCore()
    core = addon.Core.new(platform, _G.ViperiumDB)
    -- Frames drive the long computations; without this everything runs at once.
    core.slices = addon.Slices.new(platform, CreateFrame("Frame"))
    if addon.startBgAutoDiagnostic then
        addon.startBgAutoDiagnostic(core)
    end
    core.competitions.watchDeaths = watchDeaths
    core.recruitWatch = watchRecruiting
    core.lootWatch = watchRolls
    if core.db then
        _G.ViperiumDB = core.db
    end
    if addon.LiveChecks then
        _G.ViperiumTestReport = addon.LiveChecks.attach(_G.ViperiumTestReport)
        core.liveCheckNetwork:start(_G.ViperiumTestReport)
    end
end

local function makeInterface()
    ui = addon.UI.new(core)
    addon.WorldMap.pointer = ui.pointer
    addon.WorldMap.entrance = ui.entrance
    core.onReleaseBlocked = suspend
    core.onReleaseRestored = function()
        ui.releaseRestored()
    end
end

-- The login preload works a slice every frame until it is over.
local function pumpPreload()
    local preload = core.preload
    if not preload then
        return
    end
    -- After the steps, the Per me scan of the equipment step goes on
    -- here (an unfinished pass, follow-ups, retries) until it is
    -- settled or the page takes it over.
    preload.onFinish = function()
        ui:refresh()
    end
    frame:SetScript("OnUpdate", function()
        if not addon.releaseBlocked then
            preload:pump()
            if preload:idle() then
                frame:SetScript("OnUpdate", nil)
            end
        end
    end)
end

-- What the player asks of the mailbox, heard from the client's own functions.
local function watchMailbox()
    local api, private = platform.api, core.private
    local function hook(method, heard)
        if type(api.hooksecurefunc) == "function" and type(api[method]) == "function" then
            platform:read(api.hooksecurefunc, method, function(...)
                if not addon.releaseBlocked then
                    heard(...)
                end
            end)
        end
    end
    hook("SendMail", function(recipient, subject)
        core.crafting:observe("MAIL_SEND_ATTEMPT", platform:plain(recipient), platform:plain(subject))
        if addon.LiveChecks and _G.ViperiumTestReport then
            addon.LiveChecks.observe(_G.ViperiumTestReport, core, "MAIL_SEND_ATTEMPT")
        end
    end)
    hook("TakeInboxItem", function(index, slot)
        private:mailbox("MAIL_PICKUP_ATTEMPT")
        core.crafting:observe("MAIL_PICKUP_ATTEMPT", platform:plain(index), platform:plain(slot))
    end)
    hook("AutoLootMailItem", function()
        private:mailbox("MAIL_PICKUP_ATTEMPT")
    end)
end

local function installCommands()
    -- Bindings.xml calls this global from the native key bindings menu.
    _G.BINDING_HEADER_VIPERIUM = "Viperium"
    _G.BINDING_NAME_VIPERIUM_TOGGLE = addon.L.bindingToggle
    _G.ViperiumToggle = function()
        if not addon.releaseBlocked then
            ui:toggle()
        end
    end
    -- The wheel and the window of the joystick (GamepadWheel.lua).
    _G.BINDING_NAME_VIPERIUM_WHEEL = addon.L.gamepadWheel.bindingWheel
    _G.BINDING_NAME_VIPERIUM_TAKE = addon.L.gamepadWheel.bindingTake
    _G.ViperiumWheel = function()
        addon.GamepadWheel.open()
    end
    _G.ViperiumTake = function()
        addon.GamepadWheel.answer()
    end
    if addon.Wishes.enabled then
        _G.BINDING_NAME_VIPERIUM_WISH = addon.L.bindingWish
        _G.ViperiumWish = function()
            if not addon.releaseBlocked and ui.wishCapture then
                ui.wishCapture:press()
            end
        end
    end
    _G.SLASH_VIPERIUM1 = "/viperium"
    _G.SLASH_VIPERIUM2 = "/vm"
    SlashCmdList.VIPERIUM = function(input)
        if not addon.releaseBlocked then
            addon.GameWindows.command(platform)
            addon.Commands.run(ui, input)
        end
    end
end

-- One beat: the services, the private readings, then what the pages show.
local function beat()
    if addon.releaseBlocked then
        return
    end
    local private = core.private
    local report = addon.LiveChecks and _G.ViperiumTestReport
    local started = report and addon.LiveChecks.measureStart(report, platform)
    addon.guard(core.tick, core)
    if addon.releaseBlocked then
        return
    end
    local farmRead = addon.guard(private.tick, private)
    local guidamiInputsChanged = farmRead or core.guidamiInputsChanged
    core.guidamiInputsChanged = nil
    addon.guard(addon.GameWindows.tick)
    addon.guard(addon.GamepadWheel.tick, ui)
    addon.guard(ui.releaseNotices, ui)
    addon.guard(ui.refresh, ui, guidamiInputsChanged, true)
    if report then
        addon.LiveChecks.sampleSurfaces(report, core)
    end
    if started then
        addon.LiveChecks.measureEnd(report, platform, started)
    end
end

local function initialize(loadedName)
    if loadedName ~= name then
        return
    end
    frame:UnregisterEvent("ADDON_LOADED")
    if staysOff() then
        return
    end
    local ok = xpcall(function()
        makeCore()
        makeInterface()
    end, addon.fault)
    if not ok then
        -- A smaller piece may be missing.
        addon.releaseBlocked, core = true, nil
        giveUp("startFailed")
        return
    end
    pumpPreload()
    local playedTime = addon.PlayedTime.new(platform)
    watchMailbox()
    Events.bind({
        platform = platform,
        core = core,
        ui = ui,
        private = core.private,
        playedTime = playedTime,
        purchases = addon.AuctionPurchases.watch(platform, core.private),
    })
    addon.GameWindows.start(core, ui)
    installCommands()
    if type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
        ticker = C_Timer.NewTicker(0.5, beat)
    elseif core.db then
        core.reason = "clockUnavailable"
    end
end

frame:RegisterEvent("ADDON_LOADED")
-- An event unknown to the running build raises an error. Register each one
-- separately so the remaining handlers and the event script still install.
for event in pairs(handlers) do
    local ok
    if Events.hunt[event] or Events.recruit[event] then
        ok = true
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" and type(frame.RegisterUnitEvent) == "function" then
        ok = pcall(frame.RegisterUnitEvent, frame, event, "player")
    else
        ok = pcall(frame.RegisterEvent, frame, event)
    end
    if not ok and addon.DebugLog then
        addon.DebugLog.event("event_unavailable")
    end
end
if addon.LiveChecks then
    for _, event in ipairs(addon.LiveSurfaceChecks.optionalEvents) do
        pcall(frame.RegisterEvent, frame, event)
    end
end

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        initialize(...)
    elseif core and not addon.releaseBlocked then
        local handler = handlers[event]
        if handler then
            handler(event, ...)
        end
        if Events.guidami[event] then
            core.guidamiInputsChanged = true
        end
        if not addon.releaseBlocked and addon.LiveChecks and _G.ViperiumTestReport then
            addon.LiveChecks.observe(_G.ViperiumTestReport, core, event, ...)
        end
    elseif core and event == "CHAT_MSG_ADDON" then
        -- Suspended: Transport passes on only the administrator's release record.
        handlers[event](event, ...)
    end
end)
