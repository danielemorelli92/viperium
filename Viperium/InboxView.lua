local _, addon = ...
local View = {}
View.__index = View
addon.InboxView = View
local L, Notice, Theme, colors = addon.L, addon.Notifications, addon.Theme, addon.Theme.colors
local Date = addon.CalendarDate
local tierColors = { high = colors.gold, medium = colors.mint, low = colors.muted }
local rowHeight, headHeight = 54, 46

-- The notices of the character: the list by day here, the options in
-- InboxSettings.lua.

local function visible(core, entry)
    return addon.pageAvailable(Notice.page(entry.key, entry.page)) and Notice.visible(core, entry)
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

    self:buildList(open)
    self:buildSettings(fixed == "settings" and 0 or headHeight)
    return self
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

-- The notices by day, the newest first.
function View:buildList(open)
    local core, pane = self.core, self.pane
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
            Theme.hint(row, function()
                return row.notice and row.cells.title:GetText(), { row.metas.title:GetText() }
            end)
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
    row:put("when", type(notice.at) == "number" and Date.ago(notice.at, self.now) or "")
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
    Theme.allow(self.markRead, unread > 0, L.why.allRead)
    local deleteText = L.noticeDeleteRead:format(read)
    self.deleteRead:SetText(deleteText)
    Theme.setText(self.deleteRead.label, deleteText)
    Theme.allow(self.deleteRead, read > 0, L.why.noneRead)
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
