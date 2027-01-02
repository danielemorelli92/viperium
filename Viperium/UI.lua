local _, addon = ...
-- The main window and what the addon shows without it: this file creates them
-- and keeps them up to date. The rest of the class is in the other files whose
-- name starts with UI: the frame (UIWindow), the pages (UIPages), how they are
-- reached (UINavigation), the minimap and the mailbox (UIMinimap), Guidami
-- outside the window (UIGuidami) and the notices (UINotices). Shell.lua adds
-- the menu.
local L = addon.L
local printLine = addon.Widgets.printLine
local Theme = addon.Theme
local UI = {}
UI.__index = UI
addon.UI = UI

function UI.new(core)
    local self =
        setmetatable({ core = core, page = "overview", toasts = {}, admin = addon.AdminView.new(core) }, UI)
    self.pointer = addon.Pointer and addon.Pointer.new(self)
    self.entrance = addon.DungeonEntrance and addon.DungeonEntrance.new(self)
    self.raidElsewhere = addon.RaidElsewhere and addon.RaidElsewhere.new(self)
    self.tourCard = addon.QuestTourCard and addon.QuestTourCard.new(self)
    self.dungeonShare = addon.DungeonShare and addon.DungeonShare.new(self)
    self.lootDesk = addon.LootDesk and core.lootNight and addon.LootDesk.new(self) or nil
    self.dungeonWalk = addon.DungeonWalkHud and addon.DungeonWalkHud.new(self)
    self.wishCapture = addon.WishCapture and addon.WishCapture.new(self)
    if core.tours then
        core.tours.changed = function()
            self:refreshTours()
        end
    end
    core.wishFound = function(id)
        self:wishes():found(id)
    end
    core.toast = function(key, subject, points, entry, importance)
        self:notify(key, subject, points, entry, importance)
    end
    core.previewNotice = function()
        self:previewNotice()
    end
    core.openNoticeOptions = function()
        self:show()
        self:navigate("notificationSettings")
    end
    return self
end

-- Scaglie balances and the guild ranking, recomputed at most every 5 s.
function UI:scaglieStanding()
    local core = self.core
    local at = core.platform:serverTime() or 0
    if not core:ready() or not core.guild or not addon.Scaglie then
        return nil
    end
    local cache = self.scaglieCache
    if cache and cache.guild == core.guild and cache.character == core.character and at < cache.expires then
        return cache
    end
    local _, balances = addon.Scaglie.ledger(core.guild)
    local own = balances[core.character] or 0
    local rank
    if own > 0 then
        rank = 1
        for guid, amount in pairs(balances) do
            if guid ~= core.character and amount > own then
                rank = rank + 1
            end
        end
    end
    cache = { guild = core.guild, character = core.character, expires = at + 5, balance = own, rank = rank }
    self.scaglieCache = cache
    return cache
end

--- The small windows of "Lo voglio", made the first time.
function UI:wishes()
    self.wishCard = self.wishCard or addon.WishCard.new(self)
    return self.wishCard
end

-- The windows that live outside the main one: the group search, its
-- proposals and the race.
function UI:refreshFloating()
    if addon.RecruitHud then
        self.recruitHud = self.recruitHud or addon.RecruitHud.new(self)
        self.recruitHud:tick()
    end
    if addon.GroupHud then
        self.groupHud = self.groupHud or addon.GroupHud.new(self)
        local at = self.core:ready() and self.core.platform:serverTime()
        if at and self.core.groups:ready() and self.core.outside:tick(at) then
            self:refreshSearch()
        end
        self.groupQuick = self.groupQuick or addon.GroupQuick.new(self)
        self.groupAlert = self.groupAlert or addon.GroupAlert.new(self)
        self.groupQuick:tick()
        self.groupHud:tick()
        self.groupAlert:tick()
    end
    if self.entrance then
        self.entrance:tick()
    end
    if self.raidElsewhere then
        self.raidElsewhere:tick()
    end
    if self.tourCard then
        self.tourCard:tick()
    end
    if self.dungeonShare then
        self.dungeonShare:tick()
    end
    if self.wishCapture then
        self.wishCapture:tick()
    end
    if self.lootDesk then
        self.lootDesk:tick()
    end
    if self.dungeonWalk then
        self.dungeonWalk:pass()
        self.dungeonWalk:besideMinimap()
    end
    self:refreshRace()
end

--- Redraws the page Missioni when the round changes under it.
function UI:refreshTours()
    local view = self.page == "rewardExperience" and self:viewOf("rewardExperience")
    if view and self:onScreen() then
        view:refresh()
    end
end

--- Redraws the page of the player's own search, when it is the one open.
function UI:refreshSearch()
    local view = self.page == "groups" and self:viewOf("groups")
    if view and view.screen == "outside" and self:onScreen() then
        view:refresh()
    end
end

--- A client event of the search outside the guild.
function UI:outsideEvent(event, ...)
    local changed, wrote = self.core.outside:observe(event, ...)
    if wrote then
        addon.Sounds.play(self.core, "interest")
    end
    if changed then
        self:refreshSearch()
        if self.groupHud then
            self.groupHud:tick()
        end
    end
    return wrote
end

--- A client event of the recruiting campaign, for the method of its service.
--- Returns whether it was a whisper to the campaign, which has its own card.
function UI:recruitEvent(method, ...)
    local answered
    if self.core:ready() then
        answered = self.core.recruiting[method](self.core.recruiting, ...)
        if self.recruitHud then
            if answered and not self.core.recruiting:busy() then
                addon.Sounds.play(self.core, "recruitLine")
            end
            self.recruitHud:tick()
        end
    end
    return answered == true
end

-- The race window and the balance on the minimap button live outside the
-- main window, so they follow the ticker on every page.
function UI:refreshRace()
    if not addon.RaceHud then
        return
    end
    self.raceHud = self.raceHud or addon.RaceHud.new(self)
    self.raceHud:tick()
    local core = self.core
    local now = core.platform:time()
    if self.minimapBalance and now and now >= (self.minimapBalanceAt or 0) then
        self.minimapBalanceAt = now + 5
        local standing = core:ready() and self:scaglieStanding()
        local balance = standing and standing.balance or 0
        self.minimapBalance:SetShown(balance > 0)
        Theme.setText(self.minimapBalance, balance > 0 and addon.ScaglieUI.amount(balance) or "")
    end
end

-- The pages that read the data of the guild.
local guildPages = {
    rewardAccess = true,
    rewardExperience = true,
    rewardRecipeMaterials = true,
    reputations = true,
    collection = true,
}

-- Settles which page can be shown now. While the client reads the guild again
-- after a loading screen the page waits behind the loading notice, and comes
-- back with the guild.
local function settlePage(self)
    local core = self.core
    local ready = core:ready()
    if ready then
        if self.waitingPage and self.page == "overview" then
            self.page = self.waitingPage
        end
        self.waitingPage = nil
    elseif core.state ~= "denied" and self.page ~= "overview" then
        self.waitingPage = self.page
    end
    if self.page == "rewardExperience" then
        -- "Livella" ends at the last level, unless a quest of it was opened.
        local platform = core.platform
        local level = platform:read(platform.api.UnitLevel, "player")
        local view = self:viewOf("rewardExperience")
        local questLink = view and view.questLink
        if addon.isInteger(level, 60, 65535) and not questLink then
            self.page = "overview"
        end
    end
    if guildPages[self.page] and not ready then
        self.page = "overview"
    end
end

-- Returns whether the loading board covers the page: during the login preload,
-- and on Home until the guild and its members were read.
local function refreshLoading(self, preloading)
    local core, loading = self.core, self.loading
    local waiting = preloading
        or self.page == "overview"
            and not core:ready()
            and (core.reason == "checking" or core.state == "authorized" and not core.roster)
    if self.rail then
        self:showMenu(not waiting)
    end
    loading:set(
        waiting and L.loadingGuild or nil,
        waiting and (preloading and core.preload:screenSteps() or self:loadingSteps()) or nil,
        waiting and self:guildTitle() or nil
    )
    if loading.setProgress then
        if preloading then
            loading:setProgress(core.preload:progress())
        else
            loading:setProgress()
        end
    end
    if loading.enter then
        loading.enter:SetShown(preloading)
    end
    return waiting
end

-- The plain text of the window and its buttons. Diagnostica and Amministrazione
-- keep them under their page.
local function refreshSummary(self, view, preloading, waiting, authority)
    local core, page = self.core, self.page
    local diagnostics, administration = page == "diagnostics", page == "administration"
    self.body:SetShown(not view and not waiting)
    self.summary:SetShown(not view and not waiting)
    local lines, label
    if not preloading and (not view or diagnostics or administration) then
        lines, label = self:pageText(authority)
    end
    local content = lines and table.concat(lines, "\n") or ""
    if self.body:GetText() ~= content then
        self.body:SetText(content)
        self.arrangeSummary(nil, self.summaryScroll:GetWidth() or 1)
    end
    local undecided = administration and authority == nil
    self.adminStatus:SetShown(undecided)
    self.action:SetEnabled(not undecided)
    self.discovery:SetShown(diagnostics and core.sync ~= nil and core:ready())
    local report = diagnostics and self:reportAvailable()
    self.action:SetShown(label ~= nil and not report)
    self.equipCheckButton:SetEnabled(report)
    if self.equipCheckButton:IsShown() ~= report then
        self.equipCheckButton:SetShown(report)
        self.arrangeSummary(nil, self.summaryScroll:GetWidth() or 1)
    end
    if label then
        Theme.setText(self.action, label)
    end
end

--- Brings up to date everything that the addon shows. `inputsChanged` tells
--- that something the professions read has changed. `quiet` marks the periodic
--- refresh: nobody has just clicked, so the professions may take a few frames.
function UI:refresh(inputsChanged, quiet)
    local core = self.core
    local onProfessions = self:onProfessions()
    inputsChanged = self:followProfessions(inputsChanged, quiet)
    -- Home shows the next step of the professions from the same sources.
    if inputsChanged and self.dashboard then
        self.dashboard.stepsDirty = true
    end
    if inputsChanged and self.dashboardPad then
        self.dashboardPad.model.stepsDirty = true
    end
    self:refreshNotices()
    self:refreshFloating()
    if not self:onScreen() then
        return
    end
    settlePage(self)
    local adminVisible, authority = self.admin:refreshAccess()
    local member = core.state == "authorized"
    if not member and self.members then
        self.members:clearSelection()
    end
    if not member and self.membersPad then
        self.membersPad:clearSelection()
    end
    self:refreshNavigation(member, adminVisible, authority)
    local previous = self.activeView
    -- The loading screen covers the page while the login preload runs; the
    -- page is built once it ends.
    local preloading = self:preloadScreen()
    local view
    if preloading then
        self:hideActiveView()
    else
        view = self:refreshPage(quiet)
        self:prepareReputations()
    end
    local objective = self.guidamiObjective
    if previous ~= view or onProfessions and objective and objective:IsShown() then
        self:refreshGuidamiObjective(self.rewardRecipeMaterials)
    end
    local waiting = refreshLoading(self, preloading)
    refreshSummary(self, view, preloading, waiting, authority)
    self:layoutPageActions(view)
    self:refreshChrome(view)
end

-- Whether the loading screen covers the page: only while the login preload
-- runs, until it ends (its step timeouts and active-time cap bound it; no
-- separate screen cap since 3.2.4), and never again in the session once it
-- has ended. A window opened after the preload never shows it.
function UI:preloadScreen()
    local preload = self.core.preload
    if self.preloadScreenOver or not preload then
        return false
    end
    if not preload:running() then
        self.preloadScreenOver = preload.started ~= nil
        return false
    end
    return true
end

-- Ends the loading screen at once: a deep link (a notice, a comparison) or
-- "Entra subito" needs the page now. The preload goes on in the background.
function UI:leavePreloadScreen()
    if self.core.preload and self.core.preload:running() then
        self.preloadScreenOver = true
    end
end

function UI:hideActiveView()
    local view = self.activeView
    if view then
        view.pane:Hide()
        if view == self.dashboard then
            self.dashboard.drawn = nil
        end
        self.activeView = nil
    end
end

-- Checklist of the loading screen: what the client has confirmed so far.
function UI:loadingSteps()
    local core = self.core
    local member = core.reason ~= "checking"
    local authorized = core.state == "authorized"
    local function state(done, current)
        return done and "done" or current and "active" or "todo"
    end
    return {
        { label = L.loadingStepGuild, state = state(member, not member) },
        { label = L.loadingStepAccess, state = state(authorized, member and not authorized) },
        { label = L.loadingStepRoster, state = state(core.roster ~= nil, authorized and not core.roster) },
        { label = L.loadingStepData, state = "todo" },
    }
end

-- The guild name as the client reports it; the addon never stores it.
function UI:guildTitle()
    local platform = self.core.platform
    local name = platform:read(platform.api.GetGuildInfo, "player")
    return type(name) == "string" and name ~= "" and addon.Widgets.display(name) or L.title
end

function UI:pageText(authority)
    local core = self.core
    if self.page == "administration" then
        return self.admin:content(authority)
    end
    local diagnostics = self.page == "diagnostics"
    local lines = diagnostics and core:report() or { L.status:format(L[core.reason]) }
    local role = core.policy:role()
    if role then
        lines[#lines + 1] = L.currentRole:format(L.rankNames[role])
    end
    if diagnostics and addon.LiveChecks then
        local report = _G.ViperiumTestReport
        if report then
            lines[#lines + 1] = addon.LiveChecks.status(report, core, core.platform:serverTime())
        end
        return lines, report and L.liveChecksExport or L.liveChecksStart
    elseif not diagnostics and core.reason == "needsHash" then
        lines[#lines + 1] = L.configHelp
    end
    return lines
end

function UI:onScreen()
    return self.frame ~= nil and self.frame:IsShown()
end

function UI:show()
    if self.core.release.blocked then
        return
    end
    if not self.frame then
        self:build()
    end
    self.frame:Show()
    if self.dashboard then
        self.dashboard.drawn = nil
    end
    self:refresh()
end

function UI:releaseNotices()
    local core = self.core
    local release = core.release
    if not core:ready() then
        return
    end
    local latest = release.latest
    if latest and latest.code > release.current.code and self.reportedRelease ~= latest.text then
        self.reportedRelease = latest.text
        printLine(L.releaseUpdate:format(latest.text, release.current.text))
    end
    if not self.checkedReleaseNotes and release.mode == "P" then
        self.checkedReleaseNotes = true
        local settings = core.settings
        local previous = addon.Release.parse(settings.lastOperationalVersion)
        if not previous or previous.code < release.current.code then
            if settings.hideReleaseNotes ~= true then
                self.releaseNotes = release:notesSince(previous and previous.text)
            end
            -- The window never opens on its own: the notes wait for the
            -- player to open it, in a later session if need be.
            self.releaseNotesPending = self.releaseNotes ~= nil
            if not self.releaseNotesPending then
                settings.lastOperationalVersion = release.current.text
            end
        end
    end
end

-- The player has been shown the notes of the update.
function UI:releaseNotesSeen()
    if self.releaseNotesPending then
        self.releaseNotesPending = nil
        self.core.settings.lastOperationalVersion = self.core.release.current.text
    end
end

function UI:suspendRelease(required)
    self:hideNotices()
    if self.wishCard then
        self.wishCard:hide()
    end
    if self.wishCapture then
        self.wishCapture:hide()
    end
    for _, frame in pairs({
        self.frame,
        self.minimap,
        self.guidamiMinimap,
        self.guidamiObjective,
        self.guidamiWorldMap,
        self.mailOrder,
        self.gatheringMap and self.gatheringMap.frame,
        self.linkWindow and self.linkWindow.frame,
        self.pointer and self.pointer.card,
        self.dungeonWalk and self.dungeonWalk.card,
        self.entrance and self.entrance.card and self.entrance.card.frame,
        self.raidElsewhere and self.raidElsewhere.card,
        self.tourCard and self.tourCard.frame,
        self.dungeonShare and self.dungeonShare.card and self.dungeonShare.card.frame,
        self.groupHud and self.groupHud.card,
        self.groupHud and self.groupHud.minimap,
        self.groupQuick and self.groupQuick.card,
        self.raceHud and self.raceHud.card,
        self.raceHud and self.raceHud.flight,
        self.raceHud and self.raceHud.overtaking,
        addon.DebugLog and addon.DebugLog.window,
    }) do
        frame:Hide()
    end
    printLine(L.releaseBlocked:format(self.core.release.current.text, required))
end

-- The administrator lowered the minimum again: the client starts afresh.
function UI.releaseRestored()
    printLine(L.releaseRestored)
end

function UI:toggle()
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
        self:refreshGuidamiObjective(self.rewardRecipeMaterials)
    else
        -- The first opening after an update is Home, with its notes on top.
        local news = self.releaseNotesPending and self.core.settings.hideReleaseNotes ~= true
        if news then
            self.page = "overview"
        end
        self:show()
        if news and self.frame and self.frame:IsShown() then
            addon.ReleaseNews.showUpdate(self, self.releaseNotes)
            self:releaseNotesSeen()
        end
    end
end
