local _, addon = ...
local View = {}
View.__index = View
addon.InboxView = View
local L, Notice, Theme, colors = addon.L, addon.Notifications, addon.Theme, addon.Theme.colors
local size = 7
local tierColors = { high = colors.gold, medium = colors.mint, low = colors.muted }

local function visible(core, entry)
    return addon.pageAvailable(Notice.page(entry.key, entry.page)) and Notice.visible(core, entry)
end

function View.new(core, frame, heading, open)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -12)
    pane:SetHeight(330)
    local self = setmetatable({ core = core, frame = frame, pane = pane, page = 1, cards = {} }, View)
    local empty = Theme.label(pane, "GameFontHighlight", colors.muted)
    empty:SetPoint("TOPLEFT", 8, -58)
    self.empty = empty
    local summary = Theme.label(pane, "GameFontHighlightSmall", colors.gold)
    summary:SetPoint("TOPLEFT", 8, -34)
    self.summary = summary
    local menu = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
    menu:SetSize(182, 24)
    menu:SetPoint("TOPLEFT", 0, 0)
    menu:SetDefaultText(L.noticeSettings)
    menu:SetupMenu(function(_, root)
        if not core.settings then
            return
        end
        local settings = Notice.preferences(core.settings, true)
        local function choose(category)
            return function(value)
                settings[category] = value ~= "auto" and value or nil
                self:refresh()
            end
        end
        for _, category in ipairs(Notice.categories) do
            local mode = Notice.categoryMode(core.settings, category)
            local group = root:CreateButton(L.noticeCategories[category] .. " · " .. L.noticeModes[mode])
            local function selected(value)
                return (Notice.explicitMode(core.settings, category) or "auto") == value
            end
            group:CreateRadio(L.noticeModeDefault, selected, choose(category), "auto")
            for _, value in ipairs(Notice.modes) do
                group:CreateRadio(L.noticeModes[value], selected, choose(category), value)
            end
        end
        root:CreateDivider()
        local position = root:CreateButton(
            L.noticePosition .. " · " .. L[settings.bottom and "noticeBottom" or "noticeTop"]
        )
        local function isBottom(value)
            return (settings.bottom == true) == value
        end
        local function setBottom(value)
            settings.bottom = value or nil
        end
        position:CreateRadio(L.noticeTop, isBottom, setBottom, false)
        position:CreateRadio(L.noticeBottom, isBottom, setBottom, true)
        local duration = root:CreateButton(L.noticeDuration:format(Notice.duration(core.settings)))
        local function isDuration(value)
            return Notice.duration(core.settings) == value
        end
        local function setDuration(value)
            settings.duration = value
        end
        for _, value in ipairs(Notice.durations) do
            duration:CreateRadio(L.noticeSeconds:format(value), isDuration, setDuration, value)
        end
        root:CreateButton(
            settings.eventPersistent == false and L.noticeEventTimed or L.noticeEventPersistent,
            function()
                settings.eventPersistent = settings.eventPersistent == false
            end
        )
        root:CreateButton(settings.sound and L.noticeSoundOn or L.noticeSoundOff, function()
            settings.sound = not settings.sound or nil
        end)
    end)
    self.filter = Theme.button(pane, "", 119, 24, function()
        self.unreadOnly = not self.unreadOnly
        self.page = 1
        self:refresh()
    end)
    self.filter:SetPoint("TOPLEFT", 190, 0)
    self.markRead = Theme.button(pane, L.noticeMarkRead, 147, 24, function()
        self:refresh(true)
    end)
    self.markRead:SetPoint("TOPLEFT", 317, 0)
    self.previous = Theme.button(pane, L.membersPrevious, 76, 22, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.next = Theme.button(pane, L.membersNext, 68, 22, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.previous:SetPoint("TOPRIGHT", -125, -308)
    self.next:SetPoint("TOPRIGHT", 0, -308)
    local pageNumber = Theme.label(pane, "GameFontHighlightSmall", colors.muted)
    pageNumber:SetPoint("RIGHT", self.next, "LEFT", -10, 0)
    self.pageNumber = pageNumber
    for index = 1, size do
        local card = Theme.surface(pane, function(card)
            local notice = card.notice
            if notice and visible(core, notice) then
                notice.read = true
                open(notice)
                self:refresh()
            end
        end)
        card:SetHeight(31)
        card:SetPoint("TOPLEFT", 0, -55 - (index - 1) * 35)
        card:SetPoint("TOPRIGHT", 0, -55 - (index - 1) * 35)
        local stripe = Theme.rectangle(card, colors.mint, "BORDER")
        stripe:SetWidth(2)
        stripe:SetPoint("TOPLEFT", 0, -3)
        stripe:SetPoint("BOTTOMLEFT", 0, 3)
        local category = Theme.label(card, "GameFontHighlightSmall", colors.muted)
        category:SetPoint("TOPLEFT", 11, -3)
        local title = Theme.label(card, "GameFontHighlight", colors.text)
        title:SetPoint("TOPLEFT", 11, -15)
        title:SetPoint("TOPRIGHT", -10, -15)
        title:SetWordWrap(false)
        card:SetScript("OnEnter", function(control)
            GameTooltip:SetOwner(control, "ANCHOR_TOP")
            GameTooltip:SetText(control.title:GetText())
            GameTooltip:Show()
        end)
        card:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        card.stripe, card.category, card.title = stripe, category, title
        self.cards[index] = card
    end
    return self
end

function View:refresh(markRead)
    local core = self.core
    local width = math.floor(self.frame:GetWidth() - Theme.sizes.contentLeft - 24)
    if self.width ~= width then
        self.width = width
        self.pane:SetWidth(width)
    end
    local rows, offline, unread = {}, 0, 0
    for _, entry in ipairs(Notice.list(core.settings, core.character, core.platform:serverTime())) do
        if visible(core, entry) then
            if markRead then
                entry.read = true
            end
            if not entry.read then
                unread = unread + 1
                if entry.offline then
                    offline = offline + 1
                end
            end
            if not self.unreadOnly or not entry.read then
                rows[#rows + 1] = entry
            end
        end
    end
    local pages = math.max(1, math.ceil(#rows / size))
    self.page = math.max(1, math.min(self.page, pages))
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    self.previous:SetShown(pages > 1)
    self.next:SetShown(pages > 1)
    self.pageNumber:SetShown(pages > 1)
    Theme.setText(self.pageNumber, ("%d / %d"):format(self.page, pages))
    Theme.setText(self.filter, self.unreadOnly and L.noticeShowAll or L.noticeUnread:format(unread))
    self.markRead:SetEnabled(unread > 0)
    self.empty:SetShown(#rows == 0)
    Theme.setText(self.empty, self.unreadOnly and L.noticeNoUnread or L.noNotifications)
    self.summary:SetShown(offline > 0)
    Theme.setText(self.summary, offline > 0 and L.noticeOffline:format(offline) or "")
    for index, card in ipairs(self.cards) do
        local entry = rows[#rows - (self.page - 1) * size - index + 1]
        card.notice = entry
        card:SetShown(entry ~= nil)
        if entry then
            local title = Notice.text(entry.key, entry.subject, entry.points)
            local count = entry.count and entry.count > 1 and (" ×%d"):format(entry.count) or ""
            card.stripe:SetShown(not entry.read)
            card.stripe:SetColorTexture(unpack(tierColors[Notice.tier(entry.key)]))
            card.fill:SetColorTexture(unpack(entry.read and colors.surface or colors.selected))
            Theme.setText(card.category, L.noticeCategories[Notice.category(entry.key)])
            Theme.setText(card.title, title .. count)
        end
    end
end
