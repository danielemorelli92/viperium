local _, addon = ...
-- What follows each event of the client: `handlers` by event, for the frame of
-- Main, which makes the parts of the addon and gives them to `bind`.
local Events = {}
addon.MainEvents = Events
local platform, core, ui, private, purchases, playedTime

function Events.bind(parts)
    platform, core, ui = parts.platform, parts.core, parts.ui
    private, purchases, playedTime = parts.private, parts.purchases, parts.playedTime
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
    if ui.dashboardPad then
        ui.dashboardPad.model.goalsDirty = true
    end
    local access = ui:viewOf("rewardAccess")
    if access then
        access.fresh = nil
    end
    -- The steps of a specialization follow the same quests.
    if ui.rewardRecipeMaterials then
        ui.rewardRecipeMaterials.questsChanged = true
        ui.rewardRecipeMaterials.specializationDue = true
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

local function monsterSpoke(_, text)
    dungeonWalk("heard", platform:plain(text))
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
    addon.CraftWaits.of(core):changed()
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
    ADDON_ACTION_FORBIDDEN = function(event, owner, method)
        addon.GameWindows.refused(event, platform:plain(owner), platform:plain(method))
    end,
    ADDON_ACTION_BLOCKED = function(event, owner, method)
        addon.GameWindows.refused(event, platform:plain(owner), platform:plain(method))
    end,
    -- From mouse and keyboard to the gamepad interface, or back.
    INPUT_DEVICE_INTERFACE_TRANSITION = function(_, style)
        addon.GameWindows.sync(platform, platform:plain(style))
    end,
    PLAYER_ENTERING_WORLD = function(_, login, reload)
        addon.GameWindows.sync(platform)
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
            ui.wishCapture:attach()
            ui.questGuide = ui.questGuide or addon.QuestGuideButton.attach(ui)
            addon.ToolsOverlap.attach(core)
            ui.gearBeside = addon.GearBesideView.attach(ui, ui.gearBeside)
            ui.rollHint = addon.RollHint.attach(ui, ui.rollHint)
            ui.bagMarks = addon.BagMarks.attach(ui, ui.bagMarks)
        end
    end,
    PLAYER_LOGOUT = function()
        if addon.DebugLog then
            addon.DebugLog.event("logout")
        end
        core.profiles:recordLogout()
        -- Written before the client saves the settings of the addons.
        platform:read(addon.ToolsOverlap.weigh, core)
        private:checkpoint(platform:time())
        local record, at = private:record(), platform:serverTime()
        if record and at then
            private:observeProgression(record, "money", at)
            private:observeProgression(record, "spells", at)
        end
        addon.NoticeSession.checkpoint(core, platform:serverTime(), true)
        addon.ReadCache.save(core)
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
    TAXIMAP_OPENED = function()
        core.tours.journey:learn()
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
        core.wishes:dirty()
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
        core.wishes:dirty()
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
        local quests = ui:viewOf("rewardExperience")
        if item and quests and quests.itemInfoUpdated then
            quests:itemInfoUpdated(item, available)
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
            local races = ui:viewOf("competitions")
            if item and races then
                races:itemInfoUpdated(item)
            end
            if ui.upgrades then
                ui.upgrades:retirePersonalRows()
            end
        end
    end,
    LOOT_READY = function()
        addon.LootEvidence.ready(core.competitions)
        -- With the automatic collection the body may be empty when it opens.
        core.lootNight:opened()
    end,
    PLAYER_CONTROL_LOST = function()
        addon.GameWindows.happened("control")
    end,
    PLAYER_DEAD = function()
        addon.GameWindows.happened("death")
    end,
    PLAYER_REGEN_DISABLED = function()
        addon.GameWindows.happened("fight")
    end,
    LOOT_OPENED = function(_, _, fromItem)
        addon.GameWindows.happened("loot")
        core.fieldData:loot(platform:plain(fromItem))
        addon.DataWatch.window(core.dataReports, platform:plain(fromItem))
        dungeonWalk("looted")
        addon.LootEvidence.open(core.competitions, platform:plain(fromItem))
        core.lootNight:opened()
        core.raidReport:looted(addon.GatheringSource.creatures(platform))
    end,
    LOOT_SLOT_CLEARED = function(_, slot)
        addon.LootEvidence.clear(core.competitions, slot)
        core.lootNight:slotCleared(platform:plain(slot))
    end,
    LOOT_CLOSED = function()
        addon.LootEvidence.close(core.competitions)
        core.lootNight:closed()
    end,
    CHAT_MSG_MONSTER_SAY = monsterSpoke,
    CHAT_MSG_MONSTER_YELL = monsterSpoke,
    CHAT_MSG_MONSTER_EMOTE = monsterSpoke,
    CHAT_MSG_LOOT = function(_, text, ...)
        local line, guid = select(10, ...)
        addon.LootEvidence.chat(core.competitions, text, line, guid)
    end,
    UNIT_SPELLCAST_SUCCEEDED = function(_, unit, cast, spell)
        addon.LootEvidence.cast(core.competitions, unit, cast, spell)
        core.fieldData:cast(spell)
        if unit == "player" then
            addon.ProfessionChoice.crafted(core.prices, platform:plain(spell))
        end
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
        core.lootNight:fight()
        core.raidReport:pulled(platform:plain(encounter), platform:plain(title))
        dungeonWalk("pulled", platform:plain(encounter), platform:plain(title))
    end,
    ENCOUNTER_END = function(_, encounter, title, _, _, success)
        local won = platform:plain(success) == 1
        core.raidReport:ended(platform:plain(encounter), platform:plain(title), won)
        dungeonWalk("ended", platform:plain(encounter), platform:plain(title), won)
        if won then
            core.lootNight:won(platform:plain(title))
            fightWon(platform:plain(encounter))
        end
    end,
    UPDATE_INSTANCE_INFO = function()
        addon.RaidWeek.arrived(core)
    end,
    BOSS_KILL = function(_, encounter, title)
        core.raidReport:ended(platform:plain(encounter), platform:plain(title), true)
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
        dungeonWalk("handed", id)
        core.activities:turnedIn(id)
        core.tours:journalChanged()
    end,
    QUEST_LOG_UPDATE = function()
        rewardAccessChanged()
        equipmentQuestLogChanged()
        core.activities:journalChanged()
        core.tours:journalChanged()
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
        addon.CraftWaits.of(core):changed(true)
    end,
    TRADE_SKILL_CLOSE = function()
        core.profiles:setRecipePane(false)
        addon.CraftWaits.of(core):closed()
        core.recipes:settleOpening(nil, true)
    end,
    SKILL_LINES_CHANGED = function()
        reputationChanged()
        -- Skill-ups fire this constantly (weapons, defense, gathering): the
        -- advice waits for a reading of the professions that finds a new rank,
        -- and only a change of the trained skills retires the build and item reads.
        core.profiles:recipeDataChanged()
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
        addon.CraftWaits.of(core):changed()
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
    TRADE_SKILL_DATA_SOURCE_CHANGED = function()
        tradeSkillsChanged()
        -- Another profession in the same window.
        addon.CraftWaits.of(core):changed(true)
    end,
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
        -- The step of a specialization that sent to learn it is over.
        rewardAccessChanged()
        -- The guild hears of it from the reading that finds the recipe.
        tradeSkillsChanged()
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
Events.handlers = handlers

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
        core.lootNight:tradeEvent(kind, platform:plain(first), platform:plain(second))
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
    "GROUP_ROSTER_UPDATE",
    "PLAYER_ROLES_ASSIGNED",
}) do
    handlers[event] = function(...)
        ui:outsideEvent(...)
    end
end

-- A whisper belongs to one of the two: the search outside the guild first, then
-- the recruiting campaign.
function handlers.CHAT_MSG_WHISPER(event, text, name, ...)
    local claimed = ui:outsideEvent(event, text, name, ...)
    local flag, guid = select(4, ...), select(10, ...)
    text, name = platform:plain(text), platform:plain(name)
    local contact =
        ui:recruitEvent("whispered", text, name, platform:plain(flag), platform:plain(guid), claimed)
    -- Who answers the campaign is on its card, with its own sentences.
    if not contact and addon.WhisperWindow.heard(platform, name, text) and not claimed then
        addon.GamepadBoards.whispered(ui)
    end
end

function handlers.CHAT_MSG_WHISPER_INFORM(event, text, name, ...)
    addon.WhisperWindow.answered(platform:plain(name))
    ui:outsideEvent(event, text, name, ...)
    ui:recruitEvent("wroteTo", platform:plain(name), platform:plain(text))
end

function handlers.CHAT_MSG_CHANNEL(_, text, name, ...)
    ui:recruitEvent(
        "channelLine",
        platform:plain(text),
        platform:plain(name),
        platform:plain((select(10, ...)))
    )
end

function handlers.CHAT_MSG_SYSTEM(_, text)
    ui:recruitEvent("systemLine", platform:plain(text))
    core.lootNight:systemLine(text)
end

--- Heard only while a message of the campaign is awaited or a contact is open.
Events.recruit = { CHAT_MSG_CHANNEL = true, CHAT_MSG_SYSTEM = true }

--- Deaths and counts change all the time: heard only while a hunt is open.
Events.hunt = { UNIT_DIED = true, CRITERIA_UPDATE = true }

handlers.UNIT_DIED = function(_, target)
    addon.CompetitionEvidence.died(core.competitions, target)
end

handlers.CRITERIA_UPDATE = function()
    addon.CompetitionEvidence.blow(core.competitions)
end

--- After these Guidami looks again at what it shows.
Events.guidami = {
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
