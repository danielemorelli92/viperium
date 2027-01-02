local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, sizes = Theme.colors, Theme.sizes
local Rehearsal = addon.Rehearsal

-- What a rehearsal draws besides the real notices: the strip that says how it
-- went and how to go back, only once the notice is gone, and the page window,
-- where the real pages show the invented guild.

local STRIP_WIDTH, STRIP_HEIGHT = 650, 66

local function buildStrip(self)
    local strip = CreateFrame("Frame", nil, UIParent)
    strip:SetFrameStrata("DIALOG")
    strip:SetSize(STRIP_WIDTH, STRIP_HEIGHT)
    strip:SetPoint("TOP", UIParent, "TOP", 0, -20)
    strip:EnableMouse(true)
    Theme.raise(strip, colors.window, colors.info)
    strip.back = Theme.actionButton(strip, "primary", L.rehearsalBack, 130, function()
        self:finish(true)
    end, 30)
    strip.back:SetPoint("RIGHT", -12, 0)
    strip.again = Theme.actionButton(strip, "secondary", L.rehearsalAgain, 80, function()
        self:open(self.case.id)
    end, 30)
    strip.again:SetPoint("RIGHT", strip.back, "LEFT", -8, 0)
    strip.chip = Theme.chip(strip, "sky", L.rehearsalChip)
    strip.chip:SetPoint("TOPLEFT", 12, -10)
    strip.title = Theme.text(strip, "body", colors.goldTitle)
    strip.title:SetPoint("TOPLEFT", strip.chip, "TOPRIGHT", 8, -3)
    strip.title:SetPoint("RIGHT", strip.again, "LEFT", -10, 0)
    strip.title:SetWordWrap(false)
    strip.state = Theme.text(strip, "meta", colors.secondary)
    strip.state:SetPoint("BOTTOMLEFT", 12, 11)
    strip.state:SetPoint("RIGHT", strip.again, "LEFT", -10, 0)
    strip.state:SetWordWrap(false)
    strip:Hide()
    self.strip = strip
    -- While a notice is awaited or shown: a small sign at the edge of the
    -- screen, away from the notice.
    self.sign = Theme.chip(UIParent, "sky", L.rehearsalSign)
    self.sign:SetFrameStrata("DIALOG")
    self.sign:SetPoint("TOP", UIParent, "TOP", 0, -4)
    self.sign:Hide()
    return strip
end

local pages = {
    "overview",
    "upgrades",
    "competitions",
    "tournaments",
    "groups",
    "calendar",
    "announcements",
    "notifications",
    "awardLog",
    "collection",
    "worldEvents",
    "activities",
    "dungeonQuests",
    "rewardRecipeMaterials",
    "reputations",
    "bisRoad",
    "goals",
    "recruiting",
    "guildBoard",
    "rewardExperience",
    "rewardAccess",
}

-- A banner that says it is a rehearsal, a rail with the pages and the content
-- beside it.
local bannerHeight, railWidth, railMargin = 92, 206, 14
local contentLeft = sizes.frame + railWidth + sizes.padX

-- The buttons of the pages share the height of the window: lower and closer
-- where there is little.
local function layoutRail(window)
    local gap = 6
    local room = window:GetHeight() - 2 * (sizes.frame + railMargin) - bannerHeight
    local height = math.min(sizes.button, math.floor((room + gap) / #pages) - gap)
    for index, page in ipairs(pages) do
        window.items[page]:SetHeight(height)
        window.items[page]:SetPoint("TOPLEFT", 12, -railMargin - (index - 1) * (height + gap))
    end
end

local function buildWindow(self)
    local window = CreateFrame("Frame", "ViperiumRehearsalFrame", UIParent)
    addon.GameWindows.closeOnEscape("ViperiumRehearsalFrame")
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:SetPoint("CENTER")
    Theme.raise(window, colors.window, colors.info)
    local banner = CreateFrame("Frame", nil, window)
    banner:SetPoint("TOPLEFT", sizes.frame, -sizes.frame)
    banner:SetPoint("TOPRIGHT", -sizes.frame, -sizes.frame)
    banner:SetHeight(bannerHeight)
    Theme.rectangle(banner, colors.infoFill):SetAllPoints()
    banner:EnableMouse(true)
    banner:RegisterForDrag("LeftButton")
    banner:SetScript("OnDragStart", function()
        window:StartMoving()
    end)
    banner:SetScript("OnDragStop", function()
        window:StopMovingOrSizing()
    end)
    window.back = Theme.actionButton(banner, "primary", L.rehearsalBack, 130, function()
        self:finish(true)
    end)
    window.back:SetPoint("RIGHT", -16, 0)
    window.again = Theme.actionButton(banner, "secondary", L.rehearsalAgain, 80, function()
        self:open(self.case.id)
    end)
    window.again:SetPoint("RIGHT", window.back, "LEFT", -8, 0)
    window.chip = Theme.chip(banner, "sky", L.rehearsalInvented)
    window.chip:SetPoint("TOPLEFT", 18, -14)
    window.title = Theme.text(banner, "panel", colors.goldTitle)
    window.title:SetPoint("TOPLEFT", window.chip, "TOPRIGHT", 10, -2)
    window.title:SetPoint("RIGHT", window.again, "LEFT", -10, 0)
    window.title:SetWordWrap(false)
    window.help = Theme.text(banner, "meta", colors.secondary)
    window.help:SetPoint("TOPLEFT", 18, -42)
    window.help:SetPoint("RIGHT", window.again, "LEFT", -14, 0)
    window.help:SetWordWrap(true)
    window.help:SetMaxLines(3)
    local rail = CreateFrame("Frame", nil, window)
    rail:SetPoint("TOPLEFT", banner, "BOTTOMLEFT")
    rail:SetPoint("BOTTOMLEFT", sizes.frame, sizes.frame)
    rail:SetWidth(railWidth)
    Theme.rectangle(rail, colors.rail):SetAllPoints()
    window.items = {}
    for _, page in ipairs(pages) do
        window.items[page] = Theme.actionButton(rail, "secondary", L[page], railWidth - 24, function()
            self:openPage(page)
        end)
    end
    window.heading = Theme.text(window, "page", colors.goldTitle)
    window.heading:SetPoint("TOPLEFT", contentLeft, -(sizes.frame + bannerHeight + sizes.padTop))
    -- Where the views hang, as under the tabs of the main window.
    window.anchor = CreateFrame("Frame", nil, window)
    window.anchor:SetPoint("TOPLEFT", contentLeft, -(sizes.frame + bannerHeight + sizes.padTop + 27))
    window.anchor:SetSize(1, 1)
    window.views = {}
    window:Hide()
    -- Escape or the end of a rehearsal: nothing keeps running behind.
    window:SetScript("OnHide", function()
        if not self.switching then
            self:finish(false)
        end
    end)
    self.window = window
    return window
end

-- Buttons that lead to pages of the main window.
local function nowhere()
    return setmetatable({}, {
        __index = function()
            return Rehearsal.unavailable
        end,
    })
end

local function makeView(self, page)
    local core, window = self.core, self.window
    if page == "overview" then
        return addon.Dashboard.new(core, window, window.anchor, function(target, _, key)
            self:openPage(target, key)
        end, Rehearsal.unavailable)
    elseif page == "upgrades" then
        return addon.RehearsalCases.equipment(self)
    elseif page == "competitions" then
        return addon.CompetitionView.new(core, window, window.anchor)
    elseif page == "tournaments" then
        return addon.TournamentView.new(core, window, window.anchor)
    elseif page == "groups" then
        return addon.GroupsView.new(core, window, window.anchor, nowhere())
    elseif page == "goals" then
        return addon.GoalsView.new(core, window, window.anchor, nowhere())
    elseif page == "bisRoad" then
        -- The invented list answers to its buttons.
        local go, wishes = nowhere(), self.ui:wishes()
        for _, name in ipairs({ "want", "follow", "followAll", "pause", "drop" }) do
            go[name] = function(...)
                wishes[name](wishes, ...)
            end
        end
        return addon.BisView.new(core, window, window.anchor, go)
    elseif page == "guildBoard" then
        return addon.GuildBoardView.new(core, window, window.anchor, nowhere())
    elseif page == "rewardExperience" then
        return addon.RewardExperienceView.new(core, window, window.anchor)
    elseif page == "rewardAccess" then
        local view = addon.RewardAccessView.new(core, window, window.anchor)
        view.groupSearch = {
            can = function()
                return true
            end,
            open = Rehearsal.unavailable,
        }
        return view
    elseif page == "recruiting" then
        return addon.RecruitView.new(core, window, window.anchor, function()
            return self.ui.recruitHud
        end)
    elseif page == "awardLog" then
        return addon.AwardLogView.new(core, window, window.anchor)
    elseif page == "collection" then
        return addon.CollectionView.new(core, window, window.anchor)
    elseif page == "rewardRecipeMaterials" then
        return addon.RewardRecipeMaterialsView.new(core, window, window.anchor)
    elseif page == "reputations" then
        return addon.ReputationView.new(core, window, window.anchor)
    elseif page == "activities" then
        local view = addon.ActivitiesView.new(core, window, window.anchor, nowhere())
        view.rehearsal = true
        return view
    elseif page == "dungeonQuests" then
        return addon.DungeonQuestsView.new(core, window, window.anchor, nowhere())
    elseif page == "announcements" then
        return addon.AnnouncementsView.new(core, window, window.anchor)
    elseif page == "worldEvents" then
        local view = addon.WorldEventView.new(core, window, window.anchor)
        view.rehearsal = true
        return view
    elseif page == "calendar" then
        return addon.CalendarView.new(core, window, window.anchor, function(key)
            self:openPage("competitions", key)
        end, {
            access = Rehearsal.unavailable,
            pieces = function()
                self:openPage("bisRoad", "todo")
            end,
            fights = Rehearsal.unavailable,
        })
    end
    return addon.InboxView.new(core, window, window.anchor, function(notice)
        self:openPage(addon.Notifications.page(notice.key, notice.page), notice.entity)
    end, "inbox", Rehearsal.unavailable)
end

function Rehearsal.unavailable()
    Widgets.printLine(L.rehearsalNoPage)
end

-- Each rehearsal starts from the first screen of every page.
local first = {
    competitions = function(view)
        view:show("board")
    end,
    groups = function(view)
        view:open()
    end,
    recruiting = function(view)
        view.screen = nil
    end,
    guildBoard = function(view)
        view.readAt, view.screen = nil, nil
    end,
    calendar = function(view)
        view:openBoard()
    end,
}
local openers = {
    competitions = "open",
    groups = "select",
    calendar = "openEvent",
    goals = "choose",
    bisRoad = "choose",
    dungeonQuests = "open",
    rewardAccess = "choose",
}

--- Shows a page of the invented guild, optionally on one of its records.
function Rehearsal:openPage(page, key)
    local window = self.window or buildWindow(self)
    if not window.items[page] then
        self.unavailable()
        return
    end
    self.scene = true
    if not window:IsShown() then
        local main = self.main
        window:SetSize(
            main and main:GetWidth() or sizes.window[1],
            main and main:GetHeight() or sizes.window[2]
        )
        layoutRail(window)
        window:Show()
    end
    local view = window.views[page]
    if not view then
        view = makeView(self, page)
        window.views[page] = view
    end
    if page == "activities" then
        -- Each scene brings its own dungeon.
        view.key, view.target, view.chapter = nil, nil, key and key.chapter
    end
    for name, other in pairs(window.views) do
        other.pane:SetShown(name == page)
    end
    for name, item in pairs(window.items) do
        Theme.styleButton(item, name == page and "primary" or "secondary")
    end
    Theme.setText(window.heading, L[page])
    self.page = page
    if self.fresh and self.fresh[page] then
        self.fresh[page] = nil
        if first[page] then
            first[page](view)
        end
    end
    if key and openers[page] then
        view[openers[page]](view, key)
    end
    view:refresh()
    self:draw()
end

--- Starts a rehearsal from the list: the main window makes room for it.
function Rehearsal:open(id)
    if self.window then
        self.switching = true
        self.window:Hide()
        self.switching = nil
    end
    if self.main and not self.watched then
        -- Opening Viperium again, in any way, ends the rehearsal.
        self.watched = true
        self.main:HookScript("OnShow", function()
            if self.case then
                self:finish(false)
            end
        end)
    end
    self.scene, self.page, self.fresh = nil, nil, {}
    for _, page in ipairs(pages) do
        self.fresh[page] = true
    end
    self.changed = function()
        self:draw()
    end
    local started = self:start(id)
    if started and self.main then
        self.main:Hide()
    end
    self:draw()
    return started
end

--- Ends the rehearsal; `back` reopens the main window on the list.
function Rehearsal:finish(back)
    local joystick = addon.GamepadWheel.mode == "page"
    self:stop()
    self.scene = nil
    self:draw()
    if back and self.main then
        self.main:Show()
        if joystick then
            addon.GamepadWheel.take()
        end
    end
end

function Rehearsal:draw()
    local case = self.case
    local strip, window = self.strip or buildStrip(self), self.window
    if not case then
        strip:Hide()
        self.sign:Hide()
        if window and window:IsShown() then
            self.switching = true
            window:Hide()
            self.switching = nil
        end
        return
    end
    local text = L.rehearsalCases[case.id]
    strip:SetShown(not self.scene and self.over == true)
    self.sign:SetShown(not self.scene and not self.over)
    Theme.setText(strip.title, text[1])
    Theme.setText(strip.state, self:status())
    if window and window:IsShown() then
        Theme.setText(window.title, text[1])
        Theme.setText(window.help, text[2])
        local view = self.page and window.views[self.page]
        if view then
            view:refresh()
        end
    end
end
