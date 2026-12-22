local _, addon = ...
local View = {}
View.__index = View
addon.InboxView = View
local L, Notice, Theme, colors = addon.L, addon.Notifications, addon.Theme, addon.Theme.colors
local size = 7
local tierColors = { high = colors.gold, medium = colors.mint, low = colors.muted }
local rowHeight = 44

local function visible(core, entry)
    return addon.pageAvailable(Notice.page(entry.key, entry.page)) and Notice.visible(core, entry)
end

-- One preference row: a caption and a compact segmented control.
local function preferenceRow(parent, caption, items, onSelect)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(40)
    Theme.divider(row)
    row.caption = Theme.text(row, "body", colors.text)
    row.caption:SetPoint("LEFT", Theme.sizes.panelPadding + 2, 0)
    row.caption:SetText(caption)
    row.control = Theme.segmented(row, items, onSelect, 28)
    row.control:SetPoint("RIGHT", -Theme.sizes.panelPadding, 0)
    row.caption:SetPoint("RIGHT", row.control, "LEFT", -10, 0)
    row.caption:SetWordWrap(false)
    return row
end

function View.new(core, frame, heading, open)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetHeight(330)
    local self = setmetatable(
        { core = core, frame = frame, pane = pane, page = 1, cards = {}, mode = "inbox", preferences = {} },
        View
    )
    self.modes = Theme.segmented(pane, {
        { "inbox", L.noticeInbox },
        { "settings", L.noticeSettings },
    }, function(mode)
        self.mode = mode
        self:refresh()
    end)
    self.modes:SetPoint("TOPLEFT")
    self.filter = Theme.actionButton(pane, "secondary", "", 150, function()
        self.unreadOnly = not self.unreadOnly
        self.page = 1
        self:refresh()
    end, 32)
    self.markRead = Theme.actionButton(pane, "secondary", L.noticeMarkRead, 160, function()
        self:refresh(true)
    end, 32)
    self.markRead:SetPoint("TOPRIGHT", 0, -1)
    self.filter:SetPoint("RIGHT", self.markRead, "LEFT", -8, 0)

    -- Inbox: one panel of notice rows.
    local list = Theme.panel(pane, L.notifications)
    list:SetPoint("TOPLEFT", 0, -34 - sizes.gap)
    list:SetPoint("BOTTOMRIGHT")
    self.list = list
    self.summary = list.count
    self.summary:SetTextColor(unpack(colors.goldTitle))
    local empty = Theme.text(list, "body", colors.muted)
    empty:SetPoint("TOP", list.header, "BOTTOM", 0, -40)
    self.empty = empty
    self.previous = Theme.actionButton(list, "secondary", "<", 32, function()
        self.page = self.page - 1
        self:refresh()
    end, 28)
    self.next = Theme.actionButton(list, "secondary", ">", 32, function()
        self.page = self.page + 1
        self:refresh()
    end, 28)
    self.next:SetPoint("BOTTOMRIGHT", -10, 8)
    self.previous:SetPoint("RIGHT", self.next, "LEFT", -48, 0)
    local pageNumber = Theme.text(list, "meta", colors.muted)
    pageNumber:SetPoint("CENTER", self.previous, "RIGHT", 24, 0)
    self.pageNumber = pageNumber
    for index = 1, size do
        local card = Theme.tableRow(list, function(card)
            local notice = card.notice
            if notice and visible(core, notice) then
                notice.read = true
                open(notice)
                self:refresh()
            end
        end)
        card:SetHeight(rowHeight)
        local top = -sizes.panelHeader - 1 - (index - 1) * rowHeight
        card:SetPoint("TOPLEFT", 1, top)
        card:SetPoint("TOPRIGHT", -1, top)
        local stripe = Theme.rectangle(card, colors.mint, "ARTWORK")
        stripe:SetWidth(3)
        stripe:SetPoint("TOPLEFT", 0, -6)
        stripe:SetPoint("BOTTOMLEFT", 0, 6)
        local category = Theme.text(card, "label", colors.muted)
        category:SetPoint("TOPLEFT", 14, -6)
        local title = Theme.text(card, "body", colors.text)
        title:SetPoint("TOPLEFT", 14, -21)
        title:SetPoint("TOPRIGHT", -12, -21)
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

    -- Preferences: categories and presentation in one scrolling panel.
    local settingsPanel = Theme.plate(pane)
    settingsPanel:SetPoint("TOPLEFT", 0, -34 - sizes.gap)
    settingsPanel:SetPoint("BOTTOMRIGHT")
    self.settingsPanel = settingsPanel
    local scroll = CreateFrame("ScrollFrame", nil, settingsPanel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 1, -1)
    scroll:SetPoint("BOTTOMRIGHT", -24, 1)
    local body = CreateFrame("Frame", nil, scroll)
    body:SetSize(1, 1)
    scroll:SetScrollChild(body)
    self.settingsScroll, self.settingsBody = scroll, body
    local function settings()
        return core.settings and Notice.preferences(core.settings, true)
    end
    local blocks = {}
    blocks[#blocks + 1] = Theme.section(body, L.noticeWhen)
    local modes = { { "auto", L.noticeModesShort.auto } }
    for _, value in ipairs(Notice.modes) do
        modes[#modes + 1] = { value, L.noticeModesShort[value] }
    end
    for _, category in ipairs(Notice.categories) do
        local row = preferenceRow(body, L.noticeCategories[category], modes, function(value)
            local stored = settings()
            if stored then
                stored[category] = value ~= "auto" and value or nil
                self:refresh()
            end
        end)
        row.category = category
        self.preferences[#self.preferences + 1] = row
        blocks[#blocks + 1] = row
    end
    blocks[#blocks + 1] = Theme.section(body, L.noticeStyle)
    self.position = preferenceRow(body, L.noticePosition, {
        { false, L.noticeTop },
        { true, L.noticeBottom },
    }, function(value)
        local stored = settings()
        if stored then
            stored.bottom = value or nil
            self:refresh()
        end
    end)
    blocks[#blocks + 1] = self.position
    local durations = {}
    for _, value in ipairs(Notice.durations) do
        durations[#durations + 1] = { value, L.noticeSeconds:format(value) }
    end
    self.duration = preferenceRow(body, L.noticeDurationLabel, durations, function(value)
        local stored = settings()
        if stored then
            stored.duration = value
            self:refresh()
        end
    end)
    blocks[#blocks + 1] = self.duration
    local function switchRow(caption, onToggle)
        local row = CreateFrame("Frame", nil, body)
        row:SetHeight(40)
        Theme.divider(row)
        row.caption = Theme.text(row, "body", colors.text)
        row.caption:SetPoint("LEFT", sizes.panelPadding + 2, 0)
        row.caption:SetText(caption)
        row.control = Theme.toggle(row, onToggle)
        row.control:SetPoint("RIGHT", -sizes.panelPadding, 0)
        blocks[#blocks + 1] = row
        return row
    end
    self.sound = switchRow(L.noticeSound, function(checked)
        local stored = settings()
        if stored then
            stored.sound = checked or nil
        end
    end)
    self.eventPersistent = switchRow(L.noticeEventKeep, function(checked)
        local stored = settings()
        if stored then
            stored.eventPersistent = checked and nil or false
        end
    end)
    local y = 0
    for _, block in ipairs(blocks) do
        block:SetPoint("TOPLEFT", 0, -y)
        block:SetPoint("RIGHT", body, "RIGHT")
        y = y + block:GetHeight()
    end
    self.settingsHeight = y
    scroll:HookScript("OnSizeChanged", function(_, width)
        body:SetWidth(math.max(1, width or 1))
        body:SetHeight(y)
    end)
    return self
end

function View:refreshSettings()
    local core = self.core
    local stored = core.settings and Notice.preferences(core.settings)
    for _, row in ipairs(self.preferences) do
        row.control.select(core.settings and Notice.explicitMode(core.settings, row.category) or "auto")
    end
    self.position.control.select(stored and stored.bottom == true or false)
    self.duration.control.select(core.settings and Notice.duration(core.settings))
    self.sound.control:SetChecked(stored and stored.sound)
    self.eventPersistent.control:SetChecked(not (stored and stored.eventPersistent == false))
    self.settingsBody:SetWidth(math.max(1, self.settingsScroll:GetWidth() or 1))
    self.settingsBody:SetHeight(self.settingsHeight)
end

function View:refresh(markRead)
    local core = self.core
    local width = math.floor(self.frame:GetWidth() - Theme.sizes.contentLeft - Theme.sizes.padX)
    local height = math.floor((self.frame:GetHeight() or Theme.sizes.window[2]) - Theme.sizes.contentTop - 18)
    if self.width ~= width or self.height ~= height then
        self.width, self.height = width, height
        self.pane:SetWidth(width)
        self.pane:SetHeight(math.max(200, height))
    end
    local inbox = self.mode ~= "settings"
    self.modes.select(self.mode)
    self.list:SetShown(inbox)
    self.filter:SetShown(inbox)
    self.markRead:SetShown(inbox)
    self.settingsPanel:SetShown(not inbox)
    if not inbox then
        self:refreshSettings()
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
    self.modes.rename("inbox", unread > 0 and L.noticeInboxCount:format(unread) or L.noticeInbox)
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
            Theme.stripeRow(card, index)
            card.title:SetTextColor(unpack(entry.read and colors.secondary or colors.text))
            Theme.setText(card.category, L.noticeCategories[Notice.category(entry.key)]:upper())
            Theme.setText(card.title, title .. count)
        end
    end
end
