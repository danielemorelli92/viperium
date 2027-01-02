local _, addon = ...
-- The shell around every page: which pages there are, in which entry of the
-- menu, which of them the player can open now and what waits in each. An entry
-- names one thing a member looks for, and its pages are tabs in the bar.
-- ShellMenu draws the menu on the left, ShellBar the line on top.
local L = addon.L
local UI = addon.UI
local Theme = addon.Theme
local Shell = {}
addon.Shell = Shell

-- `section` starts a new block of the menu under that title. `icon` is a cell
-- of the painted icons, chosen for its drawing. A page whose view holds more
-- than one tab lists them as "page#screen": the view says which one is open
-- with shellTab(), opens one with openShellTab(screen) and calls onTab() when
-- it changes by itself. `inner` pages have no tab: they open from another page
-- and their view gives the way back with shellPath(), a list of
-- { text, open, menu } where menu() lists the places on the same step.
Shell.groups = {
    { key = "home", label = "overview", emblem = true, pages = { "overview" } },
    { key = "bis", section = "improve", icon = "tournaments", guild = true, pages = { "bisRoad" } },
    { key = "equipment", section = "improve", icon = "members", guild = true, pages = { "upgrades" } },
    {
        key = "class",
        section = "improve",
        icon = "classGuide",
        guild = true,
        pages = { "classGuide", "classGuide#pvp", "classGuide#quests" },
    },
    {
        key = "professions",
        section = "improve",
        icon = "upgrades",
        guild = true,
        pages = { "rewardRecipeMaterials", "recipeExchange" },
    },
    { key = "quests", section = "explore", icon = "quest", guild = true, pages = { "rewardExperience" } },
    {
        key = "dungeons",
        section = "explore",
        icon = "dungeon",
        guild = true,
        pages = { "dungeonLoot", "rewardAccess" },
        inner = { "activities", "dungeonGuide", "dungeonQuests" },
        opensFirst = true,
        -- Inside a dungeon the menu opens that one.
        start = function(ui)
            local key = addon.DungeonLootModel.current(ui.core.platform)
            return key and "activities", key and { dungeonKey = key }
        end,
    },
    {
        key = "reputations",
        section = "explore",
        icon = "administration",
        guild = true,
        pages = { "reputations" },
    },
    {
        key = "discoveries",
        section = "explore",
        icon = "activities",
        guild = true,
        pages = { "collection", "worldEvents" },
        -- The menu always opens the special items; Home links to a holiday.
        opensFirst = true,
    },
    {
        key = "help",
        section = "together",
        icon = "groups",
        guild = true,
        pages = { "groups#help", "groups" },
    },
    {
        key = "crafting",
        section = "together",
        icon = "crafting",
        guild = true,
        pages = { "crafting", "crafting#catalog", "crafting#registration" },
    },
    { key = "goals", section = "guild", icon = "competitions", guild = true, pages = { "goals" } },
    {
        key = "events",
        section = "guild",
        icon = "calendar",
        guild = true,
        pages = { "calendar", "competitions", "tournaments" },
    },
    {
        key = "guild",
        section = "guild",
        icon = "guild",
        guild = true,
        pages = { "members", "announcements", "recruiting", "treasury", "discord", "guildBoard" },
    },
    -- Opened from the bar: no entry in the menu.
    {
        key = "tools",
        hidden = true,
        pages = {
            "options",
            "notificationSettings",
            "sounds",
            "diagnostics",
            "publicCopies",
            "administration",
            "awardLog",
        },
    },
    { key = "inbox", hidden = true, label = "notifications", pages = { "notifications" } },
    { key = "find", hidden = true, label = "search", pages = { "search" } },
}
Shell.sections = { "improve", "explore", "together", "guild" }
local pageGroups = {} -- the entry of each page

--- The page of a tab, and its screen when the page has more than one.
local function split(key)
    local page, screen = key:match("^([^#]+)#(.+)$")
    return page or key, screen
end

for _, group in ipairs(Shell.groups) do
    for _, key in ipairs(group.pages) do
        pageGroups[split(key)] = group
    end
    for _, key in ipairs(group.inner or {}) do
        pageGroups[key] = group
    end
end

function UI:hasPage(page) -- luacheck: ignore 212
    return pageGroups[page] ~= nil
end

--- The entry of the menu that holds a page ("page" or "page#screen").
function Shell.groupOf(key)
    return pageGroups[(split(key))]
end

function Shell.caption(group)
    return group.label and L[group.label] or L.navigationNames[group.key]
end

function Shell.tabCaption(page)
    return L.navigationTabs[page] or L[page]
end

--- Opens the tab of a page, as a click on it.
function UI:openTab(key)
    local page, screen = split(key)
    self:navigate(page)
    local view = self.page == page and self:viewOf(page)
    if view and view.openShellTab and self.activeView == view then
        view:openShellTab(screen)
    end
end

--- The pages open to the player, for the search: { key, name, section, icon }.
function UI:searchPages()
    local pages = {}
    for _, group in ipairs(Shell.groups) do
        for _, key in ipairs(group.pages) do
            if self.tabs[key].available and key ~= "search" then
                local name, section = Shell.tabCaption(key), Shell.caption(group)
                pages[#pages + 1] = {
                    key = key,
                    name = name,
                    section = section ~= name and section or L.searchPage,
                    icon = group.icon or key == "notifications" and "notifications" or "options",
                }
            end
        end
    end
    return pages
end

--- The key of the tab on screen.
function UI:currentTab()
    local view = self:viewOf(self.page)
    local screen = view and view.shellTab and view:shellTab()
    return screen and self.page .. "#" .. screen or self.page
end

--- Opens an entry of the menu: the page its number belongs to, the place where
--- the player is, the page open there the last time, or its first one. With a
--- number, who is already in the entry stays where they are.
function UI:openGroup(group)
    for _, page in ipairs(group.pages) do
        if self.tabs[page].available and ((self.pageCounts or {})[page] or 0) > 0 then
            if pageGroups[self.page] ~= group then
                self:openTab(page)
            end
            return
        end
    end
    if group.start and self.core:ready() then
        local page, target = group.start(self)
        if page then
            return self:navigate(page, nil, target)
        end
    end
    local remembered = not group.opensFirst and self.groupPages[group.key]
    if remembered and self.tabs[remembered] and self.tabs[remembered].available then
        return self:navigate(remembered)
    end
    for _, page in ipairs(group.pages) do
        if self.tabs[page].available then
            return self:openTab(page)
        end
    end
end

--- The bar and the menu, before any page is drawn.
function UI:buildNavigation(frame)
    self:buildMenu(frame)
    self:buildBar(frame)
end

--- While the loading board covers the page the menu has nothing to open.
function UI:showMenu(shown)
    shown = shown and not self.stage
    if self.rail:IsShown() ~= shown then
        self.rail:SetShown(shown)
        self:hideFlyout()
        self:placeBar(shown)
    end
end

-- Whether the player can open a page now.
local function pageVisible(ui, page, group, memberAccess, adminVisible)
    if page == "classGuide#quests" then
        -- Some classes have no quests of their own for a race.
        local view = ui.classGuide
        if view and view.classID and not view:hasQuests() then
            return false
        end
    end
    page = split(page)
    if page == "rewardExperience" then
        -- Nothing to earn at the last level; a link to a quest still opens it.
        local platform = ui.core.platform
        local level = platform:read(platform.api.UnitLevel, "player")
        local view = ui:viewOf("rewardExperience")
        local linked = view and view.questLink
        if addon.isInteger(level, 60, 65535) and not linked then
            return false
        end
    end
    return (not group.guild or memberAccess)
        and addon.pageAvailable(page)
        and (page ~= "publicCopies" or memberAccess)
        and (page ~= "guildBoard" or ui.core.policy:displayModerates())
        and (page ~= "recruiting" or ui.core.recruiting:visible())
        and (page ~= "administration" and page ~= "awardLog" or adminVisible)
end

-- The counts of each page and entry: orders I can craft, events within a day
-- and group requests that suit me. Read at most every 5 s.
function UI:menuCounts(memberAccess)
    local core = self.core
    local at = core.platform:serverTime() or 0
    if not memberAccess or not core:ready() then
        return {}
    end
    local cache = self.railCountCache
    if cache and cache.expires > at and cache.character == core.character then
        return cache.values
    end
    local values = {}
    if core.crafting and addon.pageAvailable("crafting") then
        values.crafting = core.crafting:availableCount()
    end
    if core.raidRoster:decides(nil, true) then
        local asking = 0
        for _, entry in ipairs(core.raidRoster:list()) do
            asking = asking + #(core.raidRoster:proposals(entry.roster))
        end
        values.goals = asking
    end
    local events = 0
    for _, row in ipairs(core.calendar and core.calendar:list(at, at + 86400) or {}) do
        if not row.record.current.cancelled then
            events = events + 1
        end
    end
    values.calendar = events
    if core.recruiting and core.recruiting:active() then
        values.recruiting = #core.recruiting:lists().waiting
    end
    if core.groups and core.groups:ready() then
        local signals = 0
        for _, entry in ipairs(core.groups:list(nil, at)) do
            if entry.dashboard and not entry.own then
                signals = signals + 1
            end
        end
        values.groups = signals
    end
    self.railCountCache = { expires = at + 5, character = core.character, values = values }
    return values
end

--- The menu and the bar for the open page; a page that the player cannot open
--- now gives way to Home.
function UI:refreshNavigation(memberAccess, adminVisible, authority)
    local current = pageGroups[self.page]
    if not current or not pageVisible(self, self.page, current, memberAccess, adminVisible) then
        self.page, current = "overview", pageGroups.overview
    end
    self.groupPages[current.key] = self.page
    self.managesLinks = adminVisible and authority ~= nil
    self:refreshRail()
    local pageCounts, counts = self:menuCounts(memberAccess), {}
    self.pageCounts = pageCounts
    local shownTabs = {}
    for _, group in ipairs(Shell.groups) do
        local visible = false
        for _, page in ipairs(group.pages) do
            local tab = self.tabs[page]
            tab.available = pageVisible(self, page, group, memberAccess, adminVisible) and true or false
            visible = visible or tab.available
            local open = group == current and tab.available
            tab:SetShown(open)
            if open then
                shownTabs[#shownTabs + 1] = tab
            end
            if tab.available and pageCounts[page] then
                counts[group.key] = (counts[group.key] or 0) + pageCounts[page]
            end
            Theme.setCountBadge(tab.badge, pageCounts[page])
        end
        local item = self.railItems[group.key]
        if item then
            item:SetShown(visible)
        end
    end
    self.adminWaiting = authority == nil
    self.shownTabs = shownTabs
    self:layoutMenu(current, counts)
    Theme.setText(self.heading, Shell.caption(current))
    self:refreshScaglie(memberAccess)
    self:refreshBar()
    self:refreshBarButtons(current)
end
