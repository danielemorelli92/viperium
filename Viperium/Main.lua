local name, addon = ...
local frame = CreateFrame("Frame")
local platform = addon.Platform.new(_G)
local core, ui, private, ticker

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

local function initialize(loadedName)
    if loadedName ~= name then
        return
    end
    frame:UnregisterEvent("ADDON_LOADED")
    core = addon.Core.new(platform, _G.ViperiumDB)
    if core.db then
        _G.ViperiumDB = core.db
    end
    if addon.LiveChecks then
        _G.ViperiumTestReport = addon.LiveChecks.attach(_G.ViperiumTestReport)
        core.liveCheckNetwork:start(_G.ViperiumTestReport)
    end
    ui = addon.UI.new(core)
    core.onReleaseBlocked = suspend
    private = core.private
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
                core.crafting:observe("MAIL_PICKUP_ATTEMPT", platform:plain(index), platform:plain(slot))
            end
        end)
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
            private:tick()
            ui:releaseNotices()
            ui:refresh()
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

local function rewardEquipmentChanged(reputation, quest)
    local equipment = ui.rewardEquipment
    if
        equipment
        and (equipment.slot == "ShoulderSlot"
            or reputation and equipment.slot == "HeadSlot"
            or quest and equipment.slot == "NeckSlot")
    then
        equipment.fresh = nil
    end
end

local handlers = {
    PLAYER_ENTERING_WORLD = function()
        rewardAccessChanged()
        rewardEquipmentChanged()
        if addon.DebugLog then
            addon.DebugLog.event("entering_world")
        end
        core:enter()
        core.activities:invalidate()
        private:enter()
        if core.build.project == addon.project then
            ui:attachMinimap()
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
    end,
    TIME_PLAYED_MSG = function(_, total, level)
        private:played(platform:plain(total), platform:plain(level))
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
    GET_ITEM_INFO_RECEIVED = function(_, id, success)
        local item, available = platform:plain(id), platform:plain(success) == true
        if item and ui.activities then
            ui.activities:itemInfoUpdated(item, available)
        end
        if available then
            core.profiles:itemInfoUpdated(item)
            core.upgrades:itemChanged(item)
            core.activities:itemChanged(item)
            core.recipes:itemChanged(item)
            if item and ui.competitions then
                ui.competitions:itemInfoUpdated(item)
            end
        end
    end,
    LOOT_READY = function()
        addon.LootEvidence.ready(core.competitions)
    end,
    LOOT_OPENED = function(_, _, fromItem)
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
    end,
    DUEL_FINISHED = function()
        addon.CompetitionEvidence.hint(core.competitions, 4)
    end,
    QUEST_TURNED_IN = function(_, id)
        rewardAccessChanged()
        rewardEquipmentChanged(false, true)
        id = platform:plain(id)
        if addon.RewardEquipmentReader.rewardTurnedIn(core, id) then
            equipmentPilotSourcesChanged()
        end
        core.groups:questTurnedIn(id)
        core.activities:turnedIn(id)
    end,
    QUEST_LOG_UPDATE = function()
        rewardAccessChanged()
        rewardEquipmentChanged(false, true)
        equipmentQuestLogChanged()
        core.activities:invalidate()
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
                rewardEquipmentChanged(false, id == 94972)
                equipmentPilotSourcesChanged()
            end
            core.activities:questChanged(id)
        end
    end,
    ZONE_CHANGED_NEW_AREA = function()
        core.activities:invalidate()
    end,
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
        rewardEquipmentChanged(true)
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
    end,
    SKILL_LINES_CHANGED = function()
        core.activities:invalidate()
        core.profiles:recipeDataChanged()
        core.profiles:markProfileDirty("combat", true)
        core.profiles:announceChange()
        retireEquipmentPilot()
    end,
    TRADE_SKILL_LIST_UPDATE = tradeSkillsChanged,
    TRADE_SKILL_ITEM_CRAFTED_RESULT = function(_, data)
        core.upgrades:recordCraft(platform:plain(data))
    end,
    TRADE_SKILL_DATA_SOURCE_CHANGED = tradeSkillsChanged,
    NEW_RECIPE_LEARNED = function(_, recipeID, _, baseRecipeID)
        core.recipes:recordLearning(platform:plain(recipeID))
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
        core:rosterChanged()
    end,
    GUILD_ROSTER_UPDATE = function()
        core:rosterChanged(false)
    end,
    PLAYER_LEVEL_UP = function()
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
        if kind == "MAIL_SHOW" then
            ui:attachMailbox()
        end
    end
end

frame:RegisterEvent("ADDON_LOADED")
for event in pairs(handlers) do
    if event == "UNIT_SPELLCAST_SUCCEEDED" and type(frame.RegisterUnitEvent) == "function" then
        frame:RegisterUnitEvent(event, "player")
    else
        frame:RegisterEvent(event)
    end
end
if
    type(platform.api.CombatLogGetCurrentEventInfo) == "function"
    and pcall(frame.RegisterEvent, frame, "COMBAT_LOG_EVENT_UNFILTERED")
then
    handlers.COMBAT_LOG_EVENT_UNFILTERED = function()
        addon.CompetitionEvidence.combat(core.competitions)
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
        if not addon.releaseBlocked and addon.LiveChecks and _G.ViperiumTestReport then
            addon.LiveChecks.observe(_G.ViperiumTestReport, core, event, ...)
        end
    end
end)
