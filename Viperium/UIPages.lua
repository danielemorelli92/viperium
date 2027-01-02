local _, addon = ...
-- The pages of the window: how each one is made, the one on screen, and what
-- happens when one cannot be made.
local UI = addon.UI

-- The view of each page, under the name used by `navigate` and by the menu.
local pageViews = {
    members = addon.MembersView,
    crafting = addon.CraftingView,
    upgrades = addon.UpgradeView,
    classGuide = addon.ClassGuideView,
    recipeExchange = addon.RecipeExchangeView,
    calendar = addon.CalendarView,
    groups = addon.GroupsView,
    goals = addon.GoalsView,
    bisRoad = addon.BisView,
    recruiting = addon.RecruitView,
    guildBoard = addon.GuildBoardView,
    search = addon.SearchView,
    activities = addon.ActivitiesView,
    dungeonGuide = addon.DungeonGuideView,
    dungeonLoot = addon.DungeonLootView,
    dungeonQuests = addon.DungeonQuestsView,
    competitions = addon.CompetitionView,
    tournaments = addon.TournamentView,
    worldEvents = addon.WorldEventView,
    treasury = addon.TreasuryView,
    awardLog = addon.AwardLogView,
    dashboard = addon.Dashboard,
    rewardAccess = addon.RewardAccessView,
    rewardExperience = addon.RewardExperienceView,
    rewardRecipeMaterials = addon.RewardRecipeMaterialsView,
    reputations = addon.ReputationView,
    collection = addon.CollectionView,
    notifications = addon.InboxView,
    notificationSettings = addon.InboxView,
    sounds = addon.SoundView,
    announcements = addon.AnnouncementsView,
    discord = addon.DiscordView,
    publicCopies = addon.PublicRelayView,
    options = addon.ReleaseView,
    administration = addon.AdminView,
    diagnostics = addon.DiagnosticsView,
}

-- The pages drawn apart for the joystick, under the name of the one they stand
-- for; the others are the same as with the mouse, on the whole screen.
local padViews = {
    dashboard = addon.PadHome,
    members = addon.PadMembers,
    groups = addon.PadGroups,
    calendar = addon.PadCalendar,
    activities = addon.PadDungeon,
    dungeonGuide = addon.PadGuide,
    dungeonLoot = addon.PadDungeons,
    bisRoad = addon.PadBis,
    notifications = addon.PadNotices,
    search = addon.PadSearch,
    treasury = addon.PadScales,
    guildBoard = addon.PadBoard,
    announcements = addon.PadAnnouncements,
    competitions = addon.PadRaces,
    tournaments = addon.PadTournaments,
    options = addon.PadOptions,
    sounds = addon.PadSounds,
    notificationSettings = addon.PadNoticeOptions,
    worldEvents = addon.PadFeast,
    dungeonQuests = addon.PadDungeonQuest,
    crafting = addon.PadCrafting,
    classGuide = addon.PadClass,
    reputations = addon.PadReputations,
    collection = addon.PadDiscoveries,
    rewardRecipeMaterials = addon.PadProfessions,
    rewardExperience = addon.PadQuests,
    recruiting = addon.PadRecruit,
    discord = addon.PadDiscord,
    rewardAccess = addon.PadAccess,
    recipeExchange = addon.PadRecipes,
    awardLog = addon.PadLog,
    goals = addon.PadGoals,
    publicCopies = addon.PadCopies,
    administration = addon.PadAdmin,
}

-- The form of a request for an expedition, in "Cerca compagni".
local function beginGroup(ui, activity)
    local groups = ui:goTo("groups")
    if groups then
        groups:begin("dungeon", activity)
    end
end

-- The form of a new event with this dungeon or raid already chosen. Who gives
-- up goes back to the page they come from: `back`, or that page as it was. `day`
-- is the one to start from, when the page knows a good one.
local function planEvent(ui, key, back)
    local page = ui.page
    local calendar = ui:goTo("calendar")
    if calendar then
        calendar:plan(key, back or function()
            ui:navigate(page)
        end)
    end
end

-- The way between the list of dungeons, a dungeon and its encounters.
local function dungeonPages(ui)
    return {
        home = function()
            ui:navigate("overview")
        end,
        list = function()
            ui:navigate("dungeonLoot")
        end,
        dungeon = function(key)
            ui:navigate("activities", nil, { dungeonKey = key })
        end,
        guide = function(key, group)
            ui:navigate("dungeonGuide", nil, { key = key, group = group })
        end,
        loot = function(key, group, item)
            ui:navigate("dungeonLoot", nil, { key = key, group = group, item = item })
        end,
        -- The list of the quests is a chapter of the page of the dungeon.
        quests = function(key, quest)
            if not quest then
                return ui:navigate("activities", nil, { dungeonKey = key, chapter = "quests" })
            end
            ui:navigate("dungeonQuests", nil, { key = key, quest = quest })
        end,
        group = function(activity)
            beginGroup(ui, activity)
        end,
        plan = function(key)
            planEvent(ui, key)
        end,
        upgrade = function(id)
            ui:navigate("upgrades", nil, { id = id })
        end,
        wish = function(id)
            ui:wishes():want(id)
        end,
        enter = function(key, door)
            return ui.entrance:lead(key, door)
        end,
        reputation = function(faction)
            ui:navigate("reputations", nil, faction)
        end,
        walk = function(key)
            ui.frame:Hide()
            ui.dungeonWalk:open(key)
        end,
    }
end

-- Where the steps of a piece of equipment lead (ItemGuideView, EquipmentBoard).
local function guidePages(ui)
    local core = ui.core
    local function expedition(key)
        local snapshot = core.activities:snapshot()
        for _, row in ipairs(snapshot and snapshot.dungeons or {}) do
            if row.dungeonKey == key then
                return row.activity
            end
        end
    end
    local function place(quest)
        local start = addon.QuestPlaces.start(quest)
        return start and start.map and start or nil
    end
    return {
        -- Whether an action has somewhere to lead now.
        can = function(name, target)
            if name == "group" then
                return addon.pageAvailable("groups") and expedition(target) ~= nil
            elseif name == "quest" then
                return place(target) ~= nil or addon.Navigation.questStage(core.platform, target) ~= nil
            elseif name == "source" then
                return target.zone ~= nil or target.letter ~= nil
            elseif name == "reputation" then
                return addon.ReputationGuide.faction(target) ~= nil
            elseif name == "wear" then
                return core.platform:canWear() and not core.platform:inCombat()
            end
            return true
        end,
        group = function(key)
            local activity = expedition(key)
            local groups = ui:goTo("groups")
            if activity and groups then
                groups:begin("dungeon", activity)
            end
        end,
        dungeon = function(key)
            ui:navigate("activities", nil, { dungeonKey = key })
        end,
        access = function(key)
            ui:navigate("rewardAccess", nil, key)
        end,
        reputation = function(faction)
            ui:navigate("reputations", nil, faction)
        end,
        profession = function(id)
            ui:navigate("rewardRecipeMaterials", nil, { id = id })
        end,
        order = function()
            ui:navigate("crafting")
        end,
        -- A piece of the bags: in the slot it was advised for, else where the
        -- client puts it.
        wear = function(id, _, choice)
            local held = choice and choice.held
            core.platform:wear(held and choice.link or id, held and choice.slot or nil)
        end,
        quest = function(id)
            local start = place(id)
            addon.Navigation.openQuestPlace(core.platform, id, start, nil, start and start.npc)
        end,
        map = function(target)
            addon.WorldMap.open(
                core.platform,
                target.map,
                target.x,
                target.y,
                target.label,
                nil,
                target.detail
            )
        end,
        -- "Lo voglio" of the guide of a piece.
        wish = function(id)
            if core.wishes:get(id) then
                ui:wishes():drop(id)
            else
                ui:wishes():want(id)
            end
        end,
        source = function(data, id)
            local how = addon.ItemSources.describe(core, id, data)
            if how then
                local places = addon.ItemSources.places(how)
                addon.ItemSources.show(
                    core,
                    how,
                    not how.place and places[1] and places[1].map or nil,
                    addon.NameCatalog.itemName(core.platform, id)
                )
            end
        end,
    }
end

-- What each page is given besides the core, the window and its place under the
-- bar: above all where its links lead. A page that is not here needs nothing.
local makers = {}

function makers.members(ui, make)
    return make(function(guid)
        local crafting = ui:goTo("crafting")
        if crafting then
            crafting:forMember(guid)
        end
    end, function(guid)
        ui:openComparison(guid)
    end)
end

function makers.crafting(ui, make)
    return make(function(row)
        ui:openUpgrade(row)
    end)
end

function makers.upgrades(ui, make)
    return make(function(row)
        ui:openOrderForm(row)
    end, function(source, snapshot)
        local page = addon.Activities.page(source)
        if snapshot then
            ui:navigate(page, "exactRecommendation", { source = source, snapshot = snapshot })
        else
            ui:navigate(page, "recommendation", source)
        end
    end, true, guidePages(ui))
end

function makers.search(ui, make)
    local function member(guid)
        ui:openMember(guid)
    end
    return make({
        pages = function()
            return ui:searchPages()
        end,
        page = function(key)
            ui:openTab(key)
        end,
        dungeon = function(key, group, item)
            if group then
                ui:navigate("dungeonLoot", nil, { key = key, group = group, item = item })
            else
                ui:navigate("activities", nil, { dungeonKey = key })
            end
        end,
        faction = function(id)
            ui:navigate("reputations", nil, id)
        end,
        feast = function(key)
            ui:navigate("worldEvents", nil, key)
        end,
        special = function(key)
            ui:navigate("collection", nil, { special = { key = key } })
        end,
        item = function(id)
            ui:navigate("upgrades", nil, { guide = id })
        end,
        recipe = function(recipe)
            ui:openRecipe(recipe, member)
        end,
        member = member,
        -- The places that only the words of SearchWords reach.
        access = function(key)
            ui:navigate("rewardAccess", nil, key)
        end,
        quests = function(key)
            ui:navigate("activities", nil, { dungeonKey = key, chapter = "quests" })
        end,
        group = function(activity)
            beginGroup(ui, activity)
        end,
        profession = function(id)
            ui:navigate("rewardRecipeMaterials", nil, { id = id })
        end,
        specialization = function(target)
            ui:navigate("rewardRecipeMaterials", nil, target)
        end,
        chapter = function(section)
            ui:openTab("classGuide")
            local guide = ui.classGuide
            if ui.page == "classGuide" and guide and guide.build then
                guide:open(section)
            end
        end,
        reserves = function(key)
            local calendar = ui:goTo("calendar")
            if calendar then
                calendar:openReserves(key)
            end
        end,
        event = function(key)
            ui:navigate("calendar", nil, key)
        end,
        lootRecord = function()
            ui.lootDesk:open("record")
        end,
        news = function()
            local notes = addon.ReleaseNews.available(ui)
            if notes then
                addon.ReleaseNews.showUpdate(ui, notes)
            else
                ui:navigate("options")
            end
        end,
        typed = function()
            local text = ui.typedSearch
            ui.typedSearch = nil
            return text
        end,
    })
end

function makers.recruiting(ui, make)
    return make(function()
        ui.recruitHud = ui.recruitHud or addon.RecruitHud.new(ui)
        return ui.recruitHud
    end)
end

function makers.guildBoard(ui, make)
    return make({
        member = function(guid)
            ui:openMember(guid)
        end,
        members = function()
            ui:navigate("members")
        end,
        crafting = function()
            ui:navigate("crafting")
        end,
        goals = function(raid)
            ui:navigate("goals", nil, raid)
        end,
        dungeon = function(key)
            planEvent(ui, key)
        end,
    })
end

function makers.goals(ui, make)
    return make({
        guide = function(key)
            ui:navigate("dungeonGuide", nil, { key = key })
        end,
        members = function()
            ui:navigate("members")
        end,
        event = function(key)
            ui:navigate("calendar", nil, key)
        end,
        member = function(guid)
            ui:openMember(guid)
        end,
        plan = function(wanted)
            local scroll = ui:viewOf("goals").scroll
            local offset = scroll and scroll:GetVerticalScroll()
            planEvent(ui, wanted, function()
                ui:navigate("goals", nil, wanted.roster or wanted.content)
                if scroll then
                    scroll:SetVerticalScroll(offset)
                end
            end)
        end,
    })
end

function makers.bisRoad(ui, make)
    local go, wishes = guidePages(ui), ui:wishes()
    for _, name in ipairs({ "want", "follow", "followAll", "pause", "drop" }) do
        go[name] = function(...)
            wishes[name](wishes, ...)
        end
    end
    function go.guide(key)
        ui:navigate("dungeonGuide", nil, { key = key })
    end
    function go.equipment()
        ui:navigate("upgrades")
    end
    function go.experience()
        ui:navigate("rewardExperience")
    end
    function go.piece(id)
        ui:navigate("upgrades", nil, { guide = id })
    end
    function go.enter(key)
        return ui.entrance:lead(key)
    end
    return make(go)
end

function makers.groups(ui, make)
    return make({
        guide = function(key)
            ui:navigate("dungeonGuide", nil, { key = key })
        end,
        upgrades = function(id)
            ui:navigate("upgrades", nil, id and { guide = id })
        end,
        special = function(key)
            ui:navigate("collection", nil, { special = { key = key } })
        end,
        recipe = function(row)
            local exchange = ui:goTo("recipeExchange")
            if exchange then
                exchange:open(row.item, row.guid, row.wish)
            end
        end,
        order = function(row)
            ui:openOrderForm(row)
        end,
        professions = function()
            ui:navigate("rewardRecipeMaterials")
        end,
    })
end

function makers.calendar(ui, make)
    return make(function(key)
        local competitions = ui:goTo("competitions")
        if competitions then
            competitions:open(key)
        end
    end, {
        access = function(key)
            ui:navigate("rewardAccess", nil, key)
        end,
        pieces = function()
            ui:navigate("bisRoad", nil, "todo")
        end,
        fights = function(raid, creature)
            local group = creature and addon.DungeonCatalogue.group(raid, creature)
            ui:navigate("dungeonGuide", nil, { key = raid, group = group or "boss" })
        end,
        -- What to carry, in the guide of the class.
        supplies = function()
            ui:navigate("classGuide", nil, "gear")
        end,
        lootRecord = function()
            ui.lootDesk:open("record")
        end,
        upgrade = function(id)
            ui:navigate("upgrades", nil, { id = id })
        end,
    })
end

function makers.dashboard(ui, make)
    return make(function(page, card, target)
        ui:navigate(page, card, target)
    end, function(channel)
        ui:openLink(channel)
    end)
end

-- The links of the pages of what there is to earn.
local function rewardPage(ui, make)
    return make(function()
        ui:navigate("overview")
    end, function(row, item)
        ui:navigate("upgrades", nil, { id = item.id, source = row, result = item.comparisonResult })
    end)
end

function makers.rewardAccess(ui, make)
    local page = rewardPage(ui, make)
    if page then
        page.openMember = function(guid)
            ui:openMember(guid)
        end
        page.groupSearch = {
            can = function(search)
                return ui:canSearchGroup(search)
            end,
            open = function(search)
                ui:openGroupSearch(search)
            end,
        }
    end
    return page
end

function makers.rewardExperience(ui, make)
    local page = rewardPage(ui, make)
    if page then
        page.openHelp = function(quest)
            ui:openGroupHelp(quest)
        end
    end
    return page
end

for _, name in ipairs({ "activities", "dungeonLoot", "dungeonGuide", "dungeonQuests" }) do
    makers[name] = function(ui, make)
        return make(dungeonPages(ui))
    end
end

function makers.rewardRecipeMaterials(ui, make)
    local professions = make()
    professions.guidamiChanged = function()
        ui:refreshGuidamiMinimap(professions)
        ui:refreshGuidamiObjective(professions)
    end
    professions.openCrafting = function(registered)
        local crafting = ui:goTo("crafting")
        if crafting and not registered then
            crafting:openShellTab("registration")
        end
    end
    professions.openDungeon = function(key)
        ui:navigate("activities", nil, { dungeonKey = key })
    end
    professions.openProfession = function(state)
        return ui:openGuidamiProfession(state)
    end
    professions.openGathering = function(request)
        return ui:openGathering(request)
    end
    return professions
end

function makers.options(ui, make)
    return make(function()
        ui:navigate("overview")
        local view = ui.activeView
        if view and (view == ui.dashboard or view == ui.dashboardPad) then
            view:openSettings()
        end
    end, function(enabled)
        local professions = ui.rewardRecipeMaterials
        if professions then
            professions:guidamiPreferenceChanged(enabled)
        end
    end, {
        size = function()
            return ui.preferredWidth, ui.preferredHeight
        end,
        resize = function(width, height)
            ui.preferredWidth, ui.preferredHeight = width, height
            ui:applyWindowBounds()
            ui:saveBounds()
        end,
        news = function()
            addon.ReleaseNews.showUpdate(ui, addon.ReleaseNews.available(ui))
        end,
        hasNews = function()
            return addon.ReleaseNews.available(ui) ~= nil
        end,
        menu = function()
            ui:applyRail()
            ui:refresh()
        end,
        hasMinimap = function()
            return ui.minimap ~= nil
        end,
        minimap = function(shown)
            if ui.minimap and not addon.releaseBlocked then
                ui.minimap:SetShown(shown)
            end
        end,
    })
end

function makers.diagnostics(ui, make)
    return make(function()
        ui:refresh()
    end)
end

function makers.administration(ui)
    return ui.admin:attach(ui.frame, ui.contentAnchor or ui.heading, function()
        ui:refresh()
    end)
end

function makers.notifications(ui, make)
    return make(
        function(notice)
            ui:openNotice(notice)
        end,
        "inbox",
        function()
            ui:navigate("notificationSettings")
        end
    )
end

function makers.notificationSettings(ui, make)
    return make(nil, "settings", function()
        ui:navigate("sounds")
    end)
end

function makers.discord(ui, make)
    return make(function(channel)
        ui:openLink(channel)
    end, function()
        return ui.managesLinks
    end, function(guid)
        ui:openMember(guid)
    end)
end

-- The name that the view of a page has in the window: with the joystick another
-- one, where there is a page made for it.
local function viewName(ui, name)
    return ui.stage and padViews[name] and name .. "Pad" or name
end

local function makePage(ui, key)
    local name = key:gsub("Pad$", "")
    local class = key ~= name and padViews[name] or pageViews[name]
    local function make(...)
        return class.new(ui.core, ui.frame, ui.contentAnchor or ui.heading, ...)
    end
    local maker = makers[name]
    local view
    if class.overMouse then
        -- It stands over the view of the mouse, which is the one the addon knows.
        local mouse = ui:pageView(name)
        view = mouse and make(mouse)
    elseif maker then
        view = maker(ui, make)
    else
        view = make()
    end
    if view and (view.shellTab or view.shellPath) then
        view.onTab = function()
            if ui.tabs and ui.activeView == view then
                ui:refreshBar()
            end
        end
    end
    return view
end

-- Builds a page view and contains a failure: the frames the attempt created
-- are hidden so they cannot cover other pages, and the error still reaches the
-- client's error handler for the report.
local function makePageSafely(ui, name)
    local frame = ui.frame
    local before = {}
    if frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do
            before[child] = true
        end
    end
    local view = addon.guard(makePage, ui, name)
    if view then
        return view
    end
    if frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do
            if not before[child] then
                child:Hide()
            end
        end
    end
    return nil
end

--- Keeps a page closed for this session.
function UI:breakPage(name)
    self.brokenPages = self.brokenPages or {}
    self.brokenPages[name] = true
end

--- The view of a page, made on first use; nil when it cannot be made. A page
--- that failed stays closed for this session: making it again on every refresh
--- would stack half-made panes.
function UI:pageView(name)
    if self.brokenPages and self.brokenPages[name] then
        return nil
    end
    if not self.frame then
        -- The link of a floating card, before the window was ever opened.
        self:build()
    end
    if not self[name] then
        self[name] = makePageSafely(self, name)
        if not self[name] then
            self:breakPage(name)
        end
    end
    return self[name]
end

--- The view on screen for a page, if it was made: with the joystick its own.
function UI:viewOf(name)
    return self[viewName(self, name)] or self[name]
end

--- The same, made if nobody opened it yet.
function UI:readyView(name)
    return self:pageView(viewName(self, name))
end

function UI:refreshPage(quiet)
    if not addon.pageAvailable(self.page) or self.brokenPages and self.brokenPages[self.page] then
        self.page = "overview"
    end
    local page = self.page
    if self.windowPage ~= page then
        self:applyWindowBounds()
    end
    -- Without its page Home is the plain text of the window.
    local home = self.core:ready() and not (self.brokenPages and self.brokenPages.dashboard)
    local name = page == "overview" and home and "dashboard" or page
    local view
    if pageViews[name] then
        view = self:pageView(viewName(self, name))
        if not view and viewName(self, name) ~= name then
            -- The one of the joystick cannot be made: the other is still there.
            view = self:pageView(name)
        end
        if not view then
            self.page = "overview"
            return self:refreshPage()
        end
    end
    if self.styledPage ~= page then
        self.styledPage = page
        self.summaryScroll:SetVerticalScroll(0)
    end
    local changedView = self.activeView ~= view
    if view and view ~= self[name .. "Pad"] then
        -- On the whole screen a page of the mouse is larger, until it has its
        -- own. The ones of the joystick see to it themselves (Stage.suit).
        local zoom = self.stage and addon.GamepadStage.zoom or 1
        if view.pane:GetScale() ~= zoom then
            view.pane:SetScale(zoom)
        end
    end
    if changedView then
        if self.activeView then
            self.activeView.pane:Hide()
            if self.activeView == self.dashboard then
                self.dashboard.drawn = nil
            end
        end
        self.activeView = view
        self.body:SetShown(view == nil)
        if view then
            view.pane:Show()
        end
    end
    if name == "rewardAccess" or name == "rewardExperience" or name == "rewardRecipeMaterials" then
        view:refresh(changedView)
    elseif
        name == "groups"
        or name == "calendar"
        or name == "competitions"
        or name == "treasury"
        or name == "awardLog"
    then
        view:refresh(quiet and not changedView)
    elseif view then
        view:refresh()
    end
    if view and view.failed then
        -- Its parts are made after the page itself: closed like one that failed.
        self:breakPage(name)
        self.page = "overview"
        return self:refreshPage()
    end
    if addon.LiveChecks and self.core:ready() then
        local report = self.core.platform.api.ViperiumTestReport
        local width = self.frame:GetWidth()
        if
            report
            and width
            and (self.testReport ~= report or self.testPage ~= page or self.testWide ~= (width >= 940))
        then
            addon.LiveChecks.observePage(report, page, width, self.core.platform:serverTime())
            self.testReport, self.testPage, self.testWide = report, page, width >= 940
        end
    end
    return view
end

-- Reputazioni is made in the background while another page is open, so it
-- opens already drawn. Never in combat.
function UI:prepareReputations()
    local core, name = self.core, "reputations"
    local preload = core.preload
    if self[name] or not core.slices or not preload or not core:ready() or not addon.pageAvailable(name) then
        return
    end
    local view = not preload:inCombat() and self:pageView(name)
    if view then
        view:prepare()
    end
end
