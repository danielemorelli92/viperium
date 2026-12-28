local _, addon = ...
local View = {}
View.__index = View
addon.InboxView = View
local L, Notice, Theme, colors = addon.L, addon.Notifications, addon.Theme, addon.Theme.colors
local Date = addon.CalendarDate
local tierColors = { high = colors.gold, medium = colors.mint, low = colors.muted }
local rowHeight, headHeight = 54, 46

local function visible(core, entry)
    return addon.pageAvailable(Notice.page(entry.key, entry.page)) and Notice.visible(core, entry)
end

-- One preference row: a caption and a compact segmented control.
local function preferenceRow(parent, caption, items, onSelect)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(40)
    Theme.divider(row)
    row.caption = Theme.text(row, "body", colors.text)
    row.caption:SetPoint("LEFT")
    row.caption:SetText(caption)
    row.control = Theme.segmented(row, items, onSelect, 28)
    row.control:SetPoint("RIGHT")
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
    block.caption:SetText(caption)
    block.control = Theme.segmented(block, items, onSelect, 30)
    block.control:SetPoint("TOPLEFT", 0, -20)
    return block
end

local function ago(at, now)
    local minutes = math.max(0, math.floor((now - at) / 60))
    if minutes < 1 then
        return L.noticeNow
    elseif minutes < 60 then
        return L.noticeMinutesAgo:format(minutes)
    end
    local _, _, _, hour, minute = Date.parts(Date.toRome(at))
    return ("%d:%02d"):format(hour, minute)
end

-- "Oggi", "Ieri", else the weekday with its date.
local function dayName(at, now)
    local civil = Date.toRome(at)
    local days = (Date.midnight(Date.toRome(now)) - Date.midnight(civil)) / Date.day
    if days < 1 then
        return L.dateToday
    elseif days < 2 then
        return L.noticeYesterday
    end
    local _, month, day, _, _, weekday = Date.parts(civil)
    local name = L.calendarWeekdayNames[weekday]:gsub("^%l", string.upper)
    return L.noticeDay:format(name, day, month)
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
    end
    self.filter = Theme.actionButton(pane, "secondary", "", 150, function()
        self.unreadOnly = not self.unreadOnly
        self:refresh()
    end, 32)
    self.markRead = Theme.actionButton(pane, "secondary", L.noticeMarkRead, 160, function()
        self:refresh(true)
    end, 32)
    self.deleteRead = Theme.actionButton(pane, "secondary", "", 150, function()
        Notice.deleteRead(core.settings, core.character, core.identity.key, core.platform:serverTime())
        self:refresh()
    end, 32)

    -- Inbox: the notices by day, the newest first.
    self.title = Theme.text(pane, "bar", colors.goldTitle)
    self.title:SetPoint("LEFT", pane, "TOPLEFT", 0, -17)
    self.title:SetText(L.notifications)
    self.summary = Theme.text(pane, "body", colors.muted)
    self.summary:SetPoint("LEFT", self.title, "RIGHT", 12, -1)
    self.summary:SetWordWrap(false)
    self.table = addon.ListTable.new(pane, {
        headless = true,
        rowHeight = rowHeight,
        lead = 44,
        trail = 24,
        columns = {
            { key = "title", share = 1, meta = true },
            { key = "when", width = 70, right = true, style = "meta", color = colors.muted },
        },
        build = function(row)
            row.icon = Theme.icon(row, "notifications", 24, colors.gold)
            row.icon:SetPoint("LEFT", 8, 0)
            row.dot = Theme.disc(row, 8, colors.gold, "ARTWORK")
            row.dot:SetPoint("RIGHT", -6, 0)
            row:HookScript("OnEnter", function()
                if row.notice then
                    Theme.showTooltip(row, row.cells.title:GetText(), { row.metas.title:GetText() })
                end
            end)
            row:HookScript("OnLeave", Theme.hideTooltip)
        end,
        draw = function(row, entry)
            self:drawNotice(row, entry)
        end,
        onClick = function(entry)
            local notice = entry.notice
            if visible(core, notice) then
                notice.read = true
                open(notice)
                self:refresh()
            end
        end,
    })
    local list = self.table.frame
    self.list = list
    list:SetPoint("TOPLEFT", 0, -headHeight)
    list:SetPoint("BOTTOMRIGHT")
    self.empty = addon.PageParts.notice(list, "notifications", 0)

    -- Preferences: the categories table and the style panel in one scroll,
    -- side by side when there is room.
    local settingsPanel = CreateFrame("Frame", nil, pane)
    settingsPanel:SetPoint("TOPLEFT", 0, fixed == "settings" and 0 or -headHeight)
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
    local table_ = Theme.panel(body, L.noticeWhen)
    self.categoryPanel = table_
    local modes = { { "auto", L.noticeModesShort.auto } }
    for _, value in ipairs(Notice.modes) do
        modes[#modes + 1] = { value, L.noticeModesShort[value] }
    end
    local y = sizes.panelHeader
    for _, category in ipairs(Notice.categories) do
        local row = preferenceRow(table_, L.noticeCategories[category], modes, function(value)
            local stored = settings()
            if stored then
                stored[category] = value ~= "auto" and value or nil
                self:refresh()
            end
        end)
        row.category = category
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetPoint("TOPRIGHT", 0, -y)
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
    local gap = 30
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

-- The buttons from the right edge, as wide as their captions; a smaller font
-- and shorter captions when the row is short of room.
function View:layoutToolbar(width)
    local buttons = { self.deleteRead, self.markRead, self.filter, self.optionsButton }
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
    caption(self.optionsButton, L.noticeOptionsOpen)
    local room = width - 16
    if self.fixed then
        room = room - Theme.textWidth(self.title, 9) - 12
    else
        room = room - (self.modes:GetWidth() or 0)
    end
    for _, control in ipairs(buttons) do
        room = room - wide(control, 28) - 8
    end
    -- What is still to read stands beside the title when it fits.
    local summary = Theme.textWidth(self.summary, 7) + 16
    self.summary:SetShown(self.fixed ~= nil and self.mode ~= "settings" and room > summary)
    local style = room < 0 and "meta" or "button"
    if style == "meta" then
        caption(self.markRead, L.noticeMarkReadShort)
        caption(self.optionsButton, L.noticeOptionsShort)
    end
    local x = 0
    for _, control in ipairs(buttons) do
        if control.fontStyle ~= style then
            control.fontStyle = style
            Theme.buttonFont(control, style)
            control.label:SetTextColor(unpack(Theme.buttonStyles.secondary.text))
        end
        control:SetWidth(wide(control, style == "meta" and 18 or 28))
        control:ClearAllPoints()
        control:SetPoint("TOPRIGHT", -x, -1)
        x = x + control:GetWidth() + 8
    end
end

function View:drawNotice(row, entry)
    local notice = entry.notice
    row.notice = notice
    row.icon:SetShown(notice ~= nil)
    row.dot:SetShown(notice ~= nil and not notice.read)
    if not notice then
        return
    end
    local _, title, detail = Notice.parts(notice.key, notice.subject, notice.points)
    if notice.count and notice.count > 1 then
        title = title .. (" ×%d"):format(notice.count)
    end
    local category = L.noticeCategories[Notice.category(notice.key)]
    Theme.setIcon(row.icon, Notice.page(notice.key, notice.page) or "notifications", colors.gold)
    row.dot:SetVertexColor(unpack(tierColors[Notice.tier(notice.key)]))
    row:put(
        "title",
        title,
        notice.read and colors.secondary or colors.text,
        detail and category .. " · " .. detail:gsub("%s*\n%s*", " · ") or category
    )
    row:put("when", type(notice.at) == "number" and ago(notice.at, self.now) or "")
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
    self.title:SetShown(inbox and self.fixed ~= nil)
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
    local filterText = self.unreadOnly and L.noticeShowAll or L.noticeUnread:format(unread)
    self.filter:SetText(filterText)
    Theme.setText(self.filter.label, filterText)
    self.markRead:SetEnabled(unread > 0)
    local deleteText = L.noticeDeleteRead:format(read)
    self.deleteRead:SetText(deleteText)
    Theme.setText(self.deleteRead.label, deleteText)
    self.deleteRead:SetEnabled(read > 0)
    Theme.setText(
        self.summary,
        offline > 0 and L.noticeOffline:format(offline) or unread > 0 and L.noticeToRead:format(unread) or ""
    )
    self:layoutToolbar(width)
    self.empty:say(#rows == 0 and (self.unreadOnly and L.noticeNoUnread or L.noNotifications) or nil)
    local entries, day = {}, nil
    for index = #rows, 1, -1 do
        local notice = rows[index]
        local name = dayName(type(notice.at) == "number" and notice.at or now, now)
        if name ~= day then
            day = name
            entries[#entries + 1] = { heading = name }
        end
        entries[#entries + 1] = { notice = notice }
    end
    self.now = now
    self.table:set(entries)
end
