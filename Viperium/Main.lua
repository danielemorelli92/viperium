local name, addon = ...
local frame = CreateFrame("Frame")
local platform = addon.Platform.new(_G)
local core, ui, private, purchases, playedTime, ticker

function addon.startBgAutoDiagnostic(session)
    if addon.debugBuild ~= true or addon.releaseBlocked or session.bgAutoDiagnostic then
        return
    end
    local state = { complete = 0, reward = 0, honor = 0, unknown = 0 }
    session.bgAutoDiagnostic = state
    local observer = CreateFrame("Frame")
    local function register(event)
        local ok, result = pcall(observer.RegisterEvent, observer, event)
        return ok and result ~= false
    end
    local function bump(key)
        state[key] = math.min(255, state[key] + 1)
    end
    state.completeHook = register("PVP_MATCH_COMPLETE")
    state.rewardHook = register("POST_MATCH_CURRENCY_REWARD_UPDATE")
    observer:SetScript("OnEvent", function(_, event, reward)
        if addon.debugBuild ~= true or addon.releaseBlocked then
            return
        end
        if event == "PVP_MATCH_COMPLETE" and state.completeHook then
            bump("complete")
        elseif event == "POST_MATCH_CURRENCY_REWARD_UPDATE" and state.rewardHook then
            bump("reward")
            local ok, honor = pcall(function()
                local row = session.platform:plain(reward)
                if type(row) ~= "table" then
                    return nil
                end
                local id = session.platform:plain(row.currencyType)
                if addon.isInteger(id, 1, 4294967295) then
                    return id == 1792
                end
            end)
            if not ok or honor == nil then
                bump("unknown")
            elseif honor then
                bump("honor")
            end
        end
    end)
end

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

-- Deaths and counts change all the time: heard only while a hunt is open.
local function watchDeaths(on)
    for _, event in ipairs({ "UNIT_DIED", "CRITERIA_UPDATE" }) do
        pcall(on and frame.RegisterEvent or frame.UnregisterEvent, frame, event)
    end
end

local function initialize(loadedName)
    if loadedName ~= name then
        return
    end
    frame:UnregisterEvent("ADDON_LOADED")
    -- A version the owner suspended stays off and keeps the saved data as is.
    local suspended = addon.DesktopData.suspended(_G.ViperiumDesktop, addon.version)
    if suspended then
        addon.releaseBlocked = true
        addon.SuspendedView.new(suspended)
        return
    end
    if addon.databaseMissing then
        addon.releaseBlocked = true
        addon.SuspendedView.newWithoutData()
        return
    end
    core = addon.Core.new(platform, _G.ViperiumDB)
    -- Frames drive the long computations; without this everything runs at once.
    core.slices = addon.Slices.new(platform, CreateFrame("Frame"))
    addon.startBgAutoDiagnostic(core)
    core.competitions.watchDeaths = watchDeaths
    if core.db then
        _G.ViperiumDB = core.db
    end
    if addon.LiveChecks then
        _G.ViperiumTestReport = addon.LiveChecks.attach(_G.ViperiumTestReport)
        core.liveCheckNetwork:start(_G.ViperiumTestReport)
    end
    ui = addon.UI.new(core)
    addon.WorldMap.pointer = ui.pointer
    addon.WorldMap.entrance = ui.entrance
    core.onReleaseBlocked = suspend
    core.onReleaseRestored = function()
        ui.releaseRestored()
    end
    -- The login preload works a slice every frame until it is over.
    local preload = core.preload
    if preload then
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
    private = core.private
    playedTime = addon.PlayedTime.new(platform)
    local api = platform.api
    if type(api.hooksecurefunc) == "function" and type(api.SendMail) == "function" then
        platform:read(api.hooksecurefunc, "SendMail", function(recipient, subject)
            if addon.releaseBlocked then
                return
            end
            core.crafting:observe("MAIL_SEND_ATTEMPT", platform:plain(recipient), platform:plain(subject))
            if addon.LiveChecks and _G.ViperiumTestReport then
                addon.LiveChecks.observe(_G.ViperiumTestReport, core, "MAIL_SEND_ATTEMPT")
            end
        end)
    end
    if type(api.hooksecurefunc) == "function" and type(api.TakeInboxItem) == "function" then
        platform:read(api.hooksecurefunc, "TakeInboxItem", function(index, slot)
            if not addon.releaseBlocked then
                private:mailbox("MAIL_PICKUP_ATTEMPT")
                core.crafting:observe("MAIL_PICKUP_ATTEMPT", platform:plain(index), platform:plain(slot))
            end
        end)
    end
    if type(api.hooksecurefunc) == "function" and type(api.AutoLootMailItem) == "function" then
        platform:read(api.hooksecurefunc, "AutoLootMailItem", function()
            if not addon.releaseBlocked then
                private:mailbox("MAIL_PICKUP_ATTEMPT")
            end
        end)
    end
    purchases = addon.AuctionPurchases.watch(platform, private)
    -- Bindings.xml calls this global from the native key bindings menu.
    _G.BINDING_HEADER_VIPERIUM = "Viperium"
    _G.BINDING_NAME_VIPERIUM_TOGGLE = addon.L.bindingToggle
    _G.ViperiumToggle = function()
        if not addon.releaseBlocked then
            ui:toggle()
        end
    end
    _G.SLASH_VIPERIUM1 = "/viperium"
    _G.SLASH_VIPERIUM2 = "/vm"
    SlashCmdList.VIPERIUM = function(input)
        if not addon.releaseBlocked then
            addon.Commands.run(ui, input)
        end
    end
    if type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
        ticker = C_Timer.NewTicker(0.5, function()
            if addon.releaseBlocked then
                return
            end
            local report = addon.LiveChecks and _G.ViperiumTestReport
            local started = report and addon.LiveChecks.measureStart(report, platform)
            core:tick()
            if addon.releaseBlocked then
                return
            end
            local farmRead = private:tick()
            local guidamiInputsChanged = farmRead or core.guidamiInputsChanged
            core.guidamiInputsChanged = nil
            ui:releaseNotices()
            ui:refresh(guidamiInputsChanged, true)
            if report then
                addon.LiveChecks.sampleSurfaces(report, core)
            end
            if started then
                addon.LiveChecks.measureEnd(report, platform, started)
            end
        end)
    elseif core.db then
        core.reason = "clockUnavailable"
    end
end

-- Reputation, skill, quest or level events: the reputation plan is read
-- again on its next use.
local function reputationChanged()
    if addon.ReputationGuide then
        addon.ReputationGuide.invalidate()
    end
end

local function retireEquipmentPilot()
    if ui.upgrades then
        ui.upgrades:retirePilotIfStale()
    end
end

local function equipmentPilotSourcesChanged()
    if ui.upgrades then
        ui.upgrades:pilotSourcesChanged()
    end
end

local function equipmentQuestLogChanged()
    local reader = addon.RewardEquipmentReader
    local view = ui.upgrades
    local scan = view and view.inventory
    local observed = scan and scan.pilotEnabled and scan.itemObservation.rewardQuests
    if observed or core.rewardTurnIns and next(core.rewardTurnIns) then
        local changed
        for _, id in ipairs(reader.rewardQuestIDs) do
            local available = reader.rewardQuestAvailable(core, id)
            if observed and available ~= (observed[id] == true) then
                changed = true
            end
        end
        if changed then
            equipmentPilotSourcesChanged()
        end
    end
end

local function talentChanged()
    core.profiles:markProfileDirty("talents", true)
    core.profiles:announceChange()
    retireEquipmentPilot()
end

local function rewardAccessChanged()
    if ui.dashboard then
        ui.dashboard.goalsDirty = true
    end
    if ui.rewardAccess then
        ui.rewardAccess.fresh = nil
    end
end

local function craftingContextChanged()
    local view = ui.rewardRecipeMaterials
    if view and view.farmDiagnostic and view.farmDiagnostic.vendor then
        view.fresh = nil
        core.guidamiInputsChanged = true
    end
    if view and ui.page == "rewardRecipeMaterials" and view.guardianSources then
        view:refreshGuardianSources()
        view:layout()
    end
end

local function fightWon(encounter)
    addon.GuildRuns.of(core):won(encounter)
end

-- The dungeon guide's window, once the interface is there.
local function dungeonWalk(method, ...)
    local walk = ui and ui.dungeonWalk
    if walk then
        walk[method](walk, ...)
    end
end

local function zoneContextChanged()
    if addon.FarmLeatherworkingSlice then
        core.farmLocalMap = addon.FarmLeatherworkingSlice.readStarterMap(platform)
    end
    craftingContextChanged()
    dungeonWalk("look")
end

local function tradeSkillsChanged()
    core.profiles:recipeDataChanged()
    core.recipes:itemChanged()
end

local function clubChanged(event, clubId, memberId)
    clubId = platform:plain(clubId)
    local membership = event == "CLUB_ADDED" or event == "CLUB_REMOVED" or event == "CLUB_UPDATED"
    if core.identity and core.identity.clubId == clubId then
        if event == "CLUB_MEMBER_REMOVED" then
            core.profiles:forgetRosterMember(platform:plain(memberId))
            core:invalidate(false)
            return
        end
        if event == "CLUB_REMOVED" then
            core:invalidate(true)
        else
            core:rosterChanged(event ~= "CLUB_MEMBER_UPDATED" and event ~= "CLUB_MEMBER_PRESENCE_UPDATED")
        end
    elseif membership and core.state ~= "authorized" then
        core:invalidate(true)
    end
end

local handlers = {
    PLAYER_ENTERING_WORLD = function(_, login, reload)
        rewardAccessChanged()
        if addon.DebugLog then
            addon.DebugLog.event("entering_world")
        end
        core:enter()
        core.activities:invalidate()
        addon.BattlegroundHonor.maintain(
            core.competitions,
            platform:serverTime(),
            platform:plain(login) == false and platform:plain(reload) == false
        )
        private:enter()
        playedTime:enter()
        zoneContextChanged()
        if core.build.project == addon.project then
            ui:attachMinimap()
            ui.questGuide = ui.questGuide or addon.QuestGuideButton.attach(ui)
        end
    end,
    PLAYER_LOGOUT = function()
        if addon.DebugLog then
            addon.DebugLog.event("logout")
        end
        core.profiles:recordLogout()
        private:checkpoint(platform:time())
        local record, at = private:record(), platform:serverTime()
        if record and at then
            private:observeProgression(record, "money", at)
            private:observeProgression(record, "spells", at)
        end
        addon.NoticeSession.checkpoint(core, platform:serverTime(), true)
        -- For the desktop companion; an unknown guild keeps the last calendar.
        _G.ViperiumExport = addon.DesktopData.export(core) or _G.ViperiumExport
    end,
    TIME_PLAYED_MSG = function(_, total, level)
        private:played(platform:plain(total), platform:plain(level))
        playedTime:answered()
    end,
    AUCTION_HOUSE_SHOW = function()
        core.prices:opened()
    end,
    AUCTION_HOUSE_CLOSED = function()
        core.prices:closed()
    end,
    AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = function()
        core.prices:results()
    end,
    AUCTION_HOUSE_BROWSE_RESULTS_ADDED = function(_, rows)
        core.prices:observe(platform:plain(rows))
    end,
    COMMODITY_PURCHASE_SUCCEEDED = function()
        purchases:commodityDone(true)
    end,
    COMMODITY_PURCHASE_FAILED = function()
        purchases:commodityDone(false)
    end,
    AUCTION_HOUSE_PURCHASE_COMPLETED = function(_, auction)
        purchases:auctionDone(platform:plain(auction))
    end,
    AUCTION_HOUSE_THROTTLED_SYSTEM_READY = function()
        core.prices:send()
    end,
    MERCHANT_SHOW = function()
        core.prices:merchant()
    end,
    BANKFRAME_OPENED = function()
        private:bank(true)
    end,
    BANKFRAME_CLOSED = function()
        private:bank(false)
    end,
    PLAYERBANKSLOTS_CHANGED = function()
        private:dirty("bank")
    end,
    BAG_UPDATE_DELAYED = function()
        rewardAccessChanged()
        core.upgrades:bagChanged()
        core.activities:bagChanged()
        private:dirty("bags")
        private:dirty("bank")
        retireEquipmentPilot()
        dungeonWalk("owned")
    end,
    CHAT_MSG_ADDON = function(_, prefix, message, channel, sender)
        core:receive(
            platform:plain(prefix),
            platform:plain(message),
            platform:plain(channel),
            platform:plain(sender)
        )
    end,
    PLAYER_EQUIPMENT_CHANGED = function(_, slot)
        rewardAccessChanged()
        core.profiles:equipmentChanged(platform:plain(slot))
        retireEquipmentPilot()
    end,
    ITEM_DATA_LOAD_RESULT = function(_, id, success)
        local item = platform:plain(id)
        local professions = ui.rewardRecipeMaterials
        if
            item
            and platform:plain(success) == true
            and professions
            and (ui.page == "rewardRecipeMaterials" or professions.farmingEnabled)
        then
            professions:previewItemInfoUpdated(item)
        end
    end,
    GET_ITEM_INFO_RECEIVED = function(_, id, success)
        local item, available = platform:plain(id), platform:plain(success) == true
        if item and ui.activities then
            ui.activities:itemInfoUpdated(item, available)
        end
        if item and ui.rewardExperience and ui.rewardExperience.itemInfoUpdated then
            ui.rewardExperience:itemInfoUpdated(item, available)
        end
        if available and item and ui.collection then
            ui.collection:itemInfoUpdated(item)
        end
        if available and item and ui.classGuide then
            ui.classGuide:itemInfoUpdated(item)
        end
        if available then
            core.profiles:itemInfoUpdated(item)
            core.upgrades:itemChanged(item)
            core.activities:itemChanged(item)
            core.recipes:itemChanged(item)
            core.prices:itemChanged(item)
            if item and ui.competitions then
                ui.competitions:itemInfoUpdated(item)
            end
            if ui.upgrades then
                ui.upgrades:retirePersonalRows()
            end
        end
    end,
    LOOT_READY = function()
        addon.LootEvidence.ready(core.competitions)
    end,
    LOOT_OPENED = function(_, _, fromItem)
        core.fieldData:loot(platform:plain(fromItem))
        addon.DataWatch.window(core.dataReports, platform:plain(fromItem))
        dungeonWalk("looted")
        addon.LootEvidence.open(core.competitions, platform:plain(fromItem))
    end,
    LOOT_SLOT_CLEARED = function(_, slot)
        addon.LootEvidence.clear(core.competitions, slot)
    end,
    LOOT_CLOSED = function()
        addon.LootEvidence.close(core.competitions)
    end,
    CHAT_MSG_LOOT = function(_, text, ...)
        local line, guid = select(10, ...)
        addon.LootEvidence.chat(core.competitions, text, line, guid)
    end,
    UNIT_SPELLCAST_SUCCEEDED = function(_, unit, cast, spell)
        addon.LootEvidence.cast(core.competitions, unit, cast, spell)
        core.fieldData:cast(spell)
    end,
    PARTY_KILL = function(_, attacker, target)
        addon.CompetitionEvidence.kill(core.competitions, attacker, target)
    end,
    DUEL_FINISHED = function()
        addon.CompetitionEvidence.hint(core.competitions, 4)
    end,
    QUEST_DETAIL = function()
        core.dataReports:quest("start")
    end,
    QUEST_COMPLETE = function()
        core.dataReports:quest("finish")
        addon.DataWatch.finishing(core.dataReports)
    end,
    ENCOUNTER_START = function(_, encounter, title)
        dungeonWalk("pulled", platform:plain(encounter), platform:plain(title))
    end,
    ENCOUNTER_END = function(_, encounter, title, _, _, success)
        local won = platform:plain(success) == 1
        dungeonWalk("ended", platform:plain(encounter), platform:plain(title), won)
        if won then
            fightWon(platform:plain(encounter))
        end
    end,
    BOSS_KILL = function(_, encounter, title)
        dungeonWalk("ended", platform:plain(encounter), platform:plain(title), true)
        fightWon(platform:plain(encounter))
    end,
    ENCOUNTER_LOOT_RECEIVED = function(_, encounter, item)
        addon.DataWatch.encounter(core.dataReports, encounter, item)
    end,
    LOOT_HISTORY_UPDATE_DROP = function(_, encounter, key)
        addon.DataWatch.rolled(core.dataReports, encounter, key)
    end,
    QUEST_TURNED_IN = function(_, id)
        reputationChanged()
        rewardAccessChanged()
        id = platform:plain(id)
        addon.DataWatch.finished(core.dataReports, id)
        if addon.RewardEquipmentReader.rewardTurnedIn(core, id) then
            equipmentPilotSourcesChanged()
        end
        core.groups:questTurnedIn(id)
        core.activities:turnedIn(id)
    end,
    QUEST_LOG_UPDATE = function()
        rewardAccessChanged()
        equipmentQuestLogChanged()
        core.activities:invalidate()
        dungeonWalk("owned")
    end,
    QUESTLINE_UPDATE = function()
        core.activities:invalidate()
    end,
    GOSSIP_SHOW = function()
        core.activities:observeNpc()
    end,
    QUEST_DATA_LOAD_RESULT = function(_, id, success)
        if platform:plain(success) == true then
            id = platform:plain(id)
            if id == 93848 or id == 2904 or id == 94972 then
                equipmentPilotSourcesChanged()
            end
            core.activities:questChanged(id)
        end
    end,
    PLAYER_LEAVING_WORLD = function()
        addon.DungeonLootModel.approach(platform)
    end,
    ZONE_CHANGED = zoneContextChanged,
    ZONE_CHANGED_INDOORS = zoneContextChanged,
    ZONE_CHANGED_NEW_AREA = function()
        core.activities:invalidate()
        addon.BattlegroundHonor.maintain(core.competitions, platform:serverTime())
        zoneContextChanged()
    end,
    CHAT_MSG_COMBAT_HONOR_GAIN = function(_, text, ...)
        addon.BattlegroundHonor.chat(core.competitions, text, (select(10, ...)))
    end,
    PVP_MATCH_COMPLETE = function(_, winner)
        addon.BattlegroundHonor.matchComplete(core.competitions, winner)
    end,
    UPDATE_BATTLEFIELD_STATUS = function()
        addon.BattlegroundHonor.matchComplete(core.competitions, nil)
    end,
    CURRENCY_DISPLAY_UPDATE = function(_, currency, _, change)
        addon.BattlegroundHonor.currency(core.competitions, currency, change)
    end,
    HEARTHSTONE_BOUND = craftingContextChanged,
    SPELLS_CHANGED = function()
        core.activities:invalidate()
        private:dirty("spells")
        if private.trainerOpen then
            private:dirty("trainer")
        end
    end,
    PLAYER_MONEY = function()
        private:dirty("money")
    end,
    UPDATE_FACTION = function()
        reputationChanged()
        equipmentPilotSourcesChanged()
        private:dirty("reputation")
    end,
    TRAINER_SHOW = function()
        private:trainer(true)
    end,
    TRAINER_UPDATE = function()
        if private.trainerOpen then
            private:dirty("trainer")
        end
    end,
    TRAINER_CLOSED = function()
        private:trainer(false)
    end,
    TRADE_SKILL_SHOW = function()
        core.profiles:setRecipePane(true)
        if core.profiles.recipeNoticePending then
            core.profiles.recipeNoticePending = nil
            core.profiles:announceChange()
        end
    end,
    TRADE_SKILL_CLOSE = function()
        core.profiles:setRecipePane(false)
        core.recipes:settleOpening(nil, true)
    end,
    SKILL_LINES_CHANGED = function()
        reputationChanged()
        core.activities:invalidate()
        core.profiles:recipeDataChanged()
        -- Skill-ups fire this constantly (weapons, defense, gathering); only
        -- a change of the trained skills retires the build and item reads.
        if core.profiles:skillLinesChanged() then
            core.profiles:markProfileDirty("combat", true)
            core.profiles:announceChange()
            retireEquipmentPilot()
        end
    end,
    TRADE_SKILL_LIST_UPDATE = tradeSkillsChanged,
    TRADE_SKILL_ITEM_CRAFTED_RESULT = function(_, data)
        data = platform:plain(data)
        core.upgrades:recordCraft(data)
        if
            type(data) == "table"
            and platform:plain(data.isEnchant) == false
            and addon.isInteger(platform:plain(data.quantity), 1, 100000)
        then
            local item = addon.Profile.id(platform:plain(data.itemID))
            if item and core.activities:invalidateLeatherworkingCraft(item) then
                private:dirty("bags")
                core.profiles:recipeDataChanged()
            end
        end
    end,
    TRADE_SKILL_DATA_SOURCE_CHANGED = tradeSkillsChanged,
    NEW_RECIPE_LEARNED = function(_, recipeID, _, baseRecipeID)
        local learned = addon.Profile.id(platform:plain(recipeID))
        core.recipes:recordLearning(learned)
        -- The saved read of its profession predates the new recipe: the next
        -- open reads again. The other professions keep theirs.
        if core.activities:forgetProfessionCaptures(addon.RecipeReader.professionOf(platform, learned)) then
            core.guidamiInputsChanged = true
        end
        addon.UpgradeRecipeNotice.learned(
            core.profiles,
            platform:plain(recipeID),
            platform:plain(baseRecipeID)
        )
        tradeSkillsChanged()
        if core.profiles.recipePaneOpen then
            core.profiles:announceChange()
        else
            core.profiles.recipeNoticePending = true
        end
    end,
    ACTIVE_TALENT_GROUP_CHANGED = talentChanged,
    PLAYER_TALENT_UPDATE = talentChanged,
    TRAIT_CONFIG_UPDATED = talentChanged,
    TRAIT_TREE_CHANGED = talentChanged,
    PLAYER_REGEN_ENABLED = function()
        core.profiles:equipmentCombatEnded()
        ui:combatEnded()
    end,
    PLAYER_GUILD_UPDATE = function(_, unit)
        unit = platform:plain(unit)
        if unit == "player" or unit == nil then
            rewardAccessChanged()
            if core.identity and core.state == "authorized" and platform:matches(core.identity) then
                core:rosterChanged()
            else
                core:invalidate(true)
            end
        end
    end,
    INITIAL_CLUBS_LOADED = function()
        core.clubsLoaded = true
        core:rosterChanged()
    end,
    GUILD_ROSTER_UPDATE = function()
        core:rosterChanged(false)
    end,
    PLAYER_LEVEL_UP = function(_, level)
        private:leveled(platform:plain(level))
        reputationChanged()
        rewardAccessChanged()
        talentChanged()
        core.activities:invalidate()
        private:dirty("spells")
        core:rosterChanged()
    end,
    CLUB_ADDED = clubChanged,
    CLUB_REMOVED = clubChanged,
    CLUB_UPDATED = clubChanged,
    CLUB_MEMBER_ADDED = clubChanged,
    CLUB_MEMBER_REMOVED = clubChanged,
    CLUB_MEMBER_ROLE_UPDATED = clubChanged,
    CLUB_MEMBER_UPDATED = clubChanged,
    CLUB_MEMBER_PRESENCE_UPDATED = clubChanged,
    CLUB_MEMBERS_UPDATED = clubChanged,
    CLUB_SELF_MEMBER_ROLE_UPDATED = clubChanged,
}

local deliveryEvents = {
    "TRADE_SHOW",
    "TRADE_REQUEST_CANCEL",
    "TRADE_ACCEPT_UPDATE",
    "TRADE_CLOSED",
    "TRADE_PLAYER_ITEM_CHANGED",
    "TRADE_TARGET_ITEM_CHANGED",
    "UI_INFO_MESSAGE",
    "UI_ERROR_MESSAGE",
    "MAIL_LOCK_SEND_ITEMS",
    "MAIL_SEND_INFO_UPDATE",
    "MAIL_SEND_SUCCESS",
    "MAIL_SHOW",
    "MAIL_INBOX_UPDATE",
    "MAIL_SUCCESS",
    "MAIL_CLOSED",
    "MAIL_FAILED",
}
for _, event in ipairs(deliveryEvents) do
    handlers[event] = function(kind, first, second)
        core.crafting:observe(kind, platform:plain(first), platform:plain(second))
        if kind == "MAIL_SHOW" or kind == "MAIL_INBOX_UPDATE" or kind == "MAIL_CLOSED" then
            private:mailbox(kind)
        end
        if kind == "MAIL_SHOW" then
            ui:attachMailbox()
        end
    end
end

for _, event in ipairs({
    "LFG_LIST_SEARCH_RESULTS_RECEIVED",
    "LFG_LIST_SEARCH_FAILED",
    "LFG_LIST_SEARCH_RESULT_UPDATED",
    "LFG_LIST_ACTIVE_ENTRY_UPDATE",
    "LFG_LIST_ENTRY_CREATION_FAILED",
    "CHAT_MSG_WHISPER",
    "CHAT_MSG_WHISPER_INFORM",
    "GROUP_ROSTER_UPDATE",
    "PLAYER_ROLES_ASSIGNED",
}) do
    handlers[event] = function(...)
        ui:outsideEvent(...)
    end
end

frame:RegisterEvent("ADDON_LOADED")
-- An event unknown to the running build raises an error. Register each one
-- separately so the remaining handlers and the event script still install.
for event in pairs(handlers) do
    local ok
    if event == "UNIT_SPELLCAST_SUCCEEDED" and type(frame.RegisterUnitEvent) == "function" then
        ok = pcall(frame.RegisterUnitEvent, frame, event, "player")
    else
        ok = pcall(frame.RegisterEvent, frame, event)
    end
    if not ok and addon.DebugLog then
        addon.DebugLog.event("event_unavailable")
    end
end
-- Not registered here: see watchDeaths.
handlers.UNIT_DIED = function(_, target)
    addon.CompetitionEvidence.died(core.competitions, target)
end
handlers.CRITERIA_UPDATE = function()
    addon.CompetitionEvidence.blow(core.competitions)
end
if addon.LiveChecks then
    for _, event in ipairs(addon.LiveSurfaceChecks.optionalEvents) do
        pcall(frame.RegisterEvent, frame, event)
    end
end
local guidamiEvents = {
    BAG_UPDATE_DELAYED = true,
    PLAYERBANKSLOTS_CHANGED = true,
    BANKFRAME_OPENED = true,
    BANKFRAME_CLOSED = true,
    MAIL_SHOW = true,
    MAIL_INBOX_UPDATE = true,
    MAIL_CLOSED = true,
    TRADE_SKILL_ITEM_CRAFTED_RESULT = true,
    PLAYER_LEVEL_UP = true,
    PLAYER_ENTERING_WORLD = true,
    PLAYER_GUILD_UPDATE = true,
    ZONE_CHANGED = true,
    ZONE_CHANGED_NEW_AREA = true,
    ZONE_CHANGED_INDOORS = true,
}

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        initialize(...)
    elseif core and not addon.releaseBlocked then
        local handler = handlers[event]
        if handler then
            handler(event, ...)
        end
        if guidamiEvents[event] then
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
