local _, addon = ...
local View = {}
View.__index = View
addon.InboxView = View
local L, Notice, Theme, colors = addon.L, addon.Notifications, addon.Theme, addon.Theme.colors
local size = 7
local tierColors = { high = colors.gold, medium = colors.mint, low = colors.muted }
local rowHeight = 52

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

-- A style choice of the side panel: an uppercase caption over the control.
local function styleChoice(parent, caption, items, onSelect)
    local block = CreateFrame("Frame", nil, parent)
    block:SetHeight(62)
    block.caption = Theme.text(block, "label", colors.muted)
    block.caption:SetPoint("TOPLEFT", 0, -2)
    block.caption:SetText(caption:upper())
    block.control = Theme.segmented(block, items, onSelect, 30)
    block.control:SetPoint("TOPLEFT", 0, -20)
    return block
end

local function ago(at, now)
    local minutes = math.max(0, math.floor(((now or at) - at) / 60))
    if minutes < 1 then
        return L.noticeNow
    elseif minutes < 60 then
        return L.noticeMinutesAgo:format(minutes)
    elseif minutes < 1440 then
        return L.noticeHoursAgo:format(math.floor(minutes / 60))
    end
    return L.noticeDaysAgo:format(math.floor(minutes / 1440))
end

-- The bell opens the inbox as a page of its own (fixed = "inbox", with a
-- button to the options); Impostazioni › Notifiche shows only the options
-- (fixed = "settings").
function View.new(core, frame, heading, open, fixed, openSettings)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetHeight(330)
    local self = setmetatable({
        core = core,
        frame = frame,
        pane = pane,
        page = 1,
        cards = {},
        mode = fixed or "inbox",
        fixed = fixed,
        preferences = {},
    }, View)
    self.modes = Theme.segmented(pane, {
        { "inbox", L.noticeInbox },
        { "settings", L.noticeSettings },
    }, function(mode)
        self.mode = mode
        self:refresh()
    end)
    self.modes:SetPoint("TOPLEFT")
    self.modes:SetShown(not fixed)
    if fixed == "inbox" and openSettings then
        self.optionsButton = Theme.actionButton(pane, "secondary", L.noticeOptionsOpen, 180, openSettings, 32)
        self.optionsButton:SetPoint("TOPLEFT", 0, -1)
    end
    self.filter = Theme.actionButton(pane, "secondary", "", 150, function()
        self.unreadOnly = not self.unreadOnly
        self.page = 1
        self:refresh()
    end, 32)
    self.markRead = Theme.actionButton(pane, "secondary", L.noticeMarkRead, 160, function()
        self:refresh(true)
    end, 32)
    self.deleteRead = Theme.actionButton(pane, "secondary", "", 150, function()
        Notice.deleteRead(core.settings, core.character, core.identity.key, core.platform:serverTime())
        self.page = 1
        self:refresh()
    end, 32)
    self.deleteRead:SetPoint("TOPRIGHT", 0, -1)
    self.markRead:SetPoint("RIGHT", self.deleteRead, "LEFT", -8, 0)
    self.filter:SetPoint("RIGHT", self.markRead, "LEFT", -8, 0)

    -- Inbox: one panel of notice rows.
    local list = Theme.panel(pane, L.notifications)
    list:SetPoint("TOPLEFT", 0, -34 - sizes.gap)
    list:SetPoint("BOTTOMRIGHT")
    self.list = list
    self.summary = list.count
    self.summary:SetTextColor(unpack(colors.goldTitle))
    self.empty = addon.PageParts.notice(list, "notifications", sizes.panelHeader)
    self.previous = Theme.iconButton(list, "left", L.membersPrevious, 28, function()
        self.page = self.page - 1
        self:refresh()
    end)
    Theme.styleButton(self.previous, "secondary", true)
    self.next = Theme.iconButton(list, "right", L.membersNext, 28, function()
        self.page = self.page + 1
        self:refresh()
    end)
    Theme.styleButton(self.next, "secondary", true)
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
        local tile = Theme.slot(card, 34)
        tile:SetPoint("LEFT", 14, 0)
        tile:EnableMouse(false)
        tile.icon = Theme.icon(tile, "notifications", 22, colors.gold)
        tile.icon:SetPoint("CENTER")
        local title = Theme.text(card, "body", colors.text)
        title:SetPoint("TOPLEFT", 60, -9)
        title:SetWordWrap(false)
        local category = Theme.text(card, "meta", colors.muted)
        category:SetPoint("TOPLEFT", 60, -28)
        category:SetWordWrap(false)
        local when = Theme.text(card, "meta", colors.muted)
        when:SetPoint("RIGHT", -14, 0)
        when:SetJustifyH("RIGHT")
        title:SetPoint("RIGHT", when, "LEFT", -12, 0)
        category:SetPoint("RIGHT", when, "LEFT", -12, 0)
        card:SetScript("OnEnter", function(control)
            Theme.showTooltip(control, control.title:GetText())
        end)
        card:SetScript("OnLeave", function()
            Theme.hideTooltip()
        end)
        card.stripe, card.category, card.title, card.tile, card.when = stripe, category, title, tile, when
        self.cards[index] = card
    end

    -- Preferences: the categories table and the style panel in one scroll,
    -- side by side when there is room.
    local settingsPanel = CreateFrame("Frame", nil, pane)
    settingsPanel:SetPoint("TOPLEFT", 0, fixed == "settings" and 0 or -34 - sizes.gap)
    settingsPanel:SetPoint("BOTTOMRIGHT")
    self.settingsPanel = settingsPanel
    local scroll = CreateFrame("ScrollFrame", nil, settingsPanel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT")
    Theme.styleScrollBar(scroll)
    local body = CreateFrame("Frame", nil, scroll)
    body:SetSize(1, 1)
    scroll:SetScrollChild(body)
    self.settingsScroll, self.settingsBody = scroll, body
    local function settings()
        return core.settings and Notice.preferences(core.settings, true)
    end
    local table_ = Theme.plate(body)
    self.categoryPanel = table_
    local header = Theme.tableHeader(table_)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    local whenCaption = Theme.text(header, "label", colors.muted)
    whenCaption:SetPoint("LEFT", sizes.panelPadding + 2, 0)
    whenCaption:SetText(L.noticeWhen:upper())
    local modeCaption = Theme.text(header, "label", colors.muted)
    modeCaption:SetPoint("RIGHT", -sizes.panelPadding, 0)
    modeCaption:SetText(L.noticeHow:upper())
    local modes = { { "auto", L.noticeModesShort.auto } }
    for _, value in ipairs(Notice.modes) do
        modes[#modes + 1] = { value, L.noticeModesShort[value] }
    end
    local y = sizes.tableHeader + 1
    for _, category in ipairs(Notice.categories) do
        local row = preferenceRow(table_, L.noticeCategories[category], modes, function(value)
            local stored = settings()
            if stored then
                stored[category] = value ~= "auto" and value or nil
                self:refresh()
            end
        end)
        row.category = category
        row:SetPoint("TOPLEFT", 1, -y)
        row:SetPoint("TOPRIGHT", -1, -y)
        y = y + row:GetHeight()
        self.preferences[#self.preferences + 1] = row
    end
    self.categoryHeight = y + 1

    local style = Theme.panel(body, L.noticeStyleTitle)
    self.stylePanel = style
    -- A choice shows at once on a sample notice.
    local Card, places, scales = addon.NoticeCard, {}, {}
    for index, value in ipairs(Card.places) do
        places[index] = { value, L.noticePlaces[value] }
    end
    for index, value in ipairs(Card.scales) do
        scales[index] = { value, L.noticeSizes[index] }
    end
    self.position = styleChoice(style.body, L.noticePosition, places, function(value)
        if settings() then
            Card.setPlacement(core, value)
            self:refresh()
            core.previewNotice()
        end
    end)
    self.position:SetPoint("TOPLEFT")
    self.position:SetPoint("TOPRIGHT")
    self.scale = styleChoice(style.body, L.noticeSize, scales, function(value)
        if settings() then
            Card.style(core, true).scale = value
            self:refresh()
            core.previewNotice()
        end
    end)
    self.scale:SetPoint("TOPLEFT", self.position, "BOTTOMLEFT", 0, -6)
    self.scale:SetPoint("TOPRIGHT", self.position, "BOTTOMRIGHT", 0, -6)
    local durations = {}
    for _, value in ipairs(Notice.durations) do
        durations[#durations + 1] = { value, L.noticeSeconds:format(value) }
    end
    self.duration = styleChoice(style.body, L.noticeDurationLabel, durations, function(value)
        local stored = settings()
        if stored then
            stored.duration = value
            self:refresh()
        end
    end)
    self.duration:SetPoint("TOPLEFT", self.scale, "BOTTOMLEFT", 0, -6)
    self.duration:SetPoint("TOPRIGHT", self.scale, "BOTTOMRIGHT", 0, -6)
    local function checkRow(caption, anchor, onToggle)
        local row = CreateFrame("Frame", nil, style.body)
        row:SetHeight(30)
        row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
        row:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
        row.control = addon.Widgets.checkbox(row, caption, 200, onToggle)
        row.control:SetPoint("LEFT", 0, 0)
        row.control.caption:SetPoint("RIGHT", row, "RIGHT")
        row.control.caption:SetWordWrap(false)
        Theme.font(row.control.caption, "meta")
        return row
    end
    -- On is the default, so only "off" is saved.
    local function kept(checked)
        if not checked then
            return false
        end
    end
    self.sound = checkRow(L.noticeSound, self.duration, function(checked)
        local stored = settings()
        if stored then
            -- The race sounds used to follow this one: keep what they were.
            stored.raceSounds = addon.RaceHud.soundsOn(stored)
            stored.sound = kept(checked)
        end
    end)
    self.groupSounds = checkRow(L.noticeGroupSounds, self.sound, function(checked)
        local stored = settings()
        if stored then
            stored.groupSounds = kept(checked)
        end
    end)
    self.raceSounds = checkRow(L.noticeRaceSounds, self.groupSounds, function(checked)
        local stored = settings()
        if stored then
            stored.raceSounds = checked and true or false
        end
    end)
    self.eventPersistent = checkRow(L.noticeEventKeep, self.raceSounds, function(checked)
        local stored = settings()
        if stored then
            stored.eventPersistent = kept(checked)
        end
    end)
    self.sample = Theme.actionButton(style.body, "secondary", L.noticeSample, 200, function()
        core.previewNotice()
    end, 32)
    Theme.buttonFont(self.sample, "meta")
    self.sample.label:SetTextColor(unpack(Theme.buttonStyles.secondary.text))
    self.sample:SetPoint("TOPLEFT", self.eventPersistent, "BOTTOMLEFT", 0, -8)
    self.sample:SetPoint("TOPRIGHT", self.eventPersistent, "BOTTOMRIGHT", 0, -8)
    self.styleHeight = sizes.panelHeader + 2 * sizes.panelPadding + 3 * 62 + 2 * 6 + 4 * 34 + 40
    scroll:HookScript("OnSizeChanged", function()
        self:layoutSettings()
    end)
    return self
end

function View:layoutSettings()
    local scroll, body = self.settingsScroll, self.settingsBody
    local width = math.floor(scroll:GetWidth() or 0)
    local shown = math.floor(scroll:GetHeight() or 0)
    if width <= 1 then
        return
    end
    local gap = Theme.sizes.gap
    local function place(available)
        local wide = available >= 720
        self.categoryPanel:ClearAllPoints()
        self.stylePanel:ClearAllPoints()
        self.categoryPanel:SetPoint("TOPLEFT")
        if wide then
            local side = 260
            local height = math.max(self.categoryHeight, self.styleHeight, shown)
            self.categoryPanel:SetSize(available - side - gap, height)
            self.stylePanel:SetPoint("TOPLEFT", available - side, 0)
            self.stylePanel:SetSize(side, height)
            return height
        end
        self.categoryPanel:SetSize(available, self.categoryHeight)
        self.stylePanel:SetPoint("TOPLEFT", 0, -(self.categoryHeight + gap))
        self.stylePanel:SetSize(available, self.styleHeight)
        return self.categoryHeight + gap + self.styleHeight
    end
    local height = place(width)
    local overflow = height > shown + 1
    if overflow then
        width = width - 18
        height = place(width)
    end
    body:SetSize(width, math.max(1, height))
    if scroll.ScrollBar then
        scroll.ScrollBar:SetShown(overflow)
    end
end

function View:refreshSettings()
    local core = self.core
    local stored = core.settings and Notice.preferences(core.settings)
    for _, row in ipairs(self.preferences) do
        row.control.select(core.settings and Notice.explicitMode(core.settings, row.category) or "auto")
    end
    local look = addon.NoticeCard.style(core)
    self.position.control.select(addon.NoticeCard.placement(look))
    self.scale.control.select(addon.NoticeCard.scale(look))
    self.duration.control.select(core.settings and Notice.duration(core.settings))
    self.sound.control:SetChecked(not (stored and stored.sound == false))
    self.groupSounds.control:SetChecked(not (stored and stored.groupSounds == false))
    self.raceSounds.control:SetChecked(stored ~= nil and addon.RaceHud.soundsOn(stored))
    self.eventPersistent.control:SetChecked(not (stored and stored.eventPersistent == false))
    self:layoutSettings()
end

-- Toolbar buttons as wide as their captions; a smaller font and shorter
-- captions when the row is short of room.
function View:layoutToolbar(width)
    local buttons = { self.filter, self.markRead, self.deleteRead }
    local left = self.optionsButton or self.modes
    local function caption(control, text)
        if control then
            control:SetText(text)
            Theme.setText(control.label, text)
        end
    end
    local function wide(control, padding)
        return math.ceil(Theme.textWidth(control.label, 8)) + padding
    end
    caption(self.markRead, L.noticeMarkRead)
    local total = 8 * (#buttons - 1)
    for _, control in ipairs(buttons) do
        total = total + wide(control, 28)
    end
    local room = width - (self.optionsButton and 180 or left:GetWidth() or 0) - 16
    local style = total > room and "meta" or "button"
    if style == "meta" then
        caption(self.markRead, L.noticeMarkReadShort)
    end
    caption(self.optionsButton, style == "meta" and L.noticeOptionsShort or L.noticeOptionsOpen)
    buttons[#buttons + 1] = self.optionsButton
    for _, control in ipairs(buttons) do
        if control.fontStyle ~= style then
            control.fontStyle = style
            Theme.buttonFont(control, style)
            control.label:SetTextColor(unpack(Theme.buttonStyles.secondary.text))
        end
        control:SetWidth(wide(control, style == "meta" and 18 or 28))
    end
    if self.optionsButton and style == "button" then
        self.optionsButton:SetWidth(180)
    end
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
    self.deleteRead:SetShown(inbox)
    self.settingsPanel:SetShown(not inbox)
    if not inbox then
        self:refreshSettings()
    end
    local now = core.platform:serverTime()
    local rows, offline, unread, read = {}, 0, 0, 0
    for _, entry in ipairs(Notice.list(core.settings, core.character, now)) do
        if visible(core, entry) then
            if markRead then
                entry.read = true
            end
            if not entry.read then
                unread = unread + 1
                if entry.offline then
                    offline = offline + 1
                end
            else
                read = read + 1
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
    local filterText = self.unreadOnly and L.noticeShowAll or L.noticeUnread:format(unread)
    self.filter:SetText(filterText)
    Theme.setText(self.filter.label, filterText)
    self.markRead:SetEnabled(unread > 0)
    local deleteText = L.noticeDeleteRead:format(read)
    self.deleteRead:SetText(deleteText)
    Theme.setText(self.deleteRead.label, deleteText)
    self.deleteRead:SetEnabled(read > 0)
    self:layoutToolbar(width)
    self.empty:say(#rows == 0 and (self.unreadOnly and L.noticeNoUnread or L.noNotifications) or nil)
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
            Theme.setIcon(card.tile.icon, Notice.page(entry.key, entry.page) or "notifications", colors.gold)
            Theme.setText(card.category, L.noticeCategories[Notice.category(entry.key)])
            Theme.setText(card.title, title .. count)
            Theme.setText(card.when, type(entry.at) == "number" and ago(entry.at, now) or "")
        end
    end
end
