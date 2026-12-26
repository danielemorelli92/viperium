local _, addon = ...
local View = {}
View.__index = View
addon.AnnouncementsView = View
local L = addon.L
local Theme, colors = addon.Theme, addon.Theme.colors
local display = addon.Widgets.display
-- List rows, list width, form width and the page width that fits three columns.
local rowHeight, maxRows, listWidth, formWidth, wideWidth = 52, 12, 290, 240, 820

local function remaining(seconds)
    local hours = math.floor(seconds / 3600)
    if hours >= 24 then
        return L.announcementDays:format(math.floor(hours / 24))
    end
    return hours > 0 and L.announcementHoursLeft:format(hours) or L.craftRemainingSoon
end

local function caption(parent, text)
    local label = Theme.text(parent, "label", colors.muted)
    label:SetText(text)
    return label
end

-- Height of the picture over an announcement.
local bandHeight = 72

function View.new(core, frame, heading)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -sizes.padX, sizes.frame + sizes.padBottom)
    local self = setmetatable({ core = core, frame = frame, pane = pane, rows = {}, page = 1 }, View)
    self:buildList(pane)
    self:buildDetail(pane)
    self:buildForm(pane)
    return self
end

function View:buildList(pane)
    local list = Theme.plate(pane)
    list:SetPoint("TOPLEFT")
    list:SetPoint("BOTTOMLEFT")
    self.list = list
    local header = CreateFrame("Frame", nil, list)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(Theme.sizes.tableHeader)
    Theme.rectangle(header, Theme.hex("#0A0F0D", 0.35)):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.divider)
    self.listCaption = Theme.text(header, "label", colors.muted)
    self.listCaption:SetPoint("LEFT", 12, 0)
    self.next = Theme.iconButton(header, "right", L.membersNext, 22, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.next:SetPoint("RIGHT", -6, 0)
    self.previous = Theme.iconButton(header, "left", L.membersPrevious, 22, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.previous:SetPoint("RIGHT", self.next, "LEFT", -4, 0)
    self.empty = addon.PageParts.notice(list, "announcements", Theme.sizes.tableHeader)
    for index = 1, maxRows do
        local row = Theme.tableRow(list, function(control)
            if control.record then
                self:select(control.record)
            end
        end)
        row:SetHeight(rowHeight)
        row:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -(index - 1) * rowHeight)
        row:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -(index - 1) * rowHeight)
        row.avatar = Theme.roundAvatar(row, 30)
        row.avatar:SetPoint("LEFT", 12, 0)
        row.title = Theme.text(row, "body", colors.text)
        row.title:SetPoint("TOPLEFT", 52, -9)
        row.title:SetPoint("RIGHT", -10, 0)
        row.title:SetWordWrap(false)
        row.meta = Theme.text(row, "meta", colors.muted)
        row.meta:SetPoint("BOTTOMLEFT", 52, 9)
        row.meta:SetPoint("RIGHT", -10, 0)
        row.meta:SetWordWrap(false)
        row:Hide()
        self.rows[index] = row
    end
end

function View:buildDetail(pane)
    local sizes = Theme.sizes
    local detail = Theme.panel(pane, L.announcementDetail)
    detail:SetPoint("TOP")
    detail:SetPoint("BOTTOM")
    detail:SetPoint("LEFT", self.list, "RIGHT", Theme.sizes.gap, 0)
    self.detail = detail
    -- The guild fire on top; the announcement reads below it.
    self.band = addon.PageParts.band(detail, self.core, bandHeight)
    self.band:SetPoint("TOPLEFT", detail.header, "BOTTOMLEFT")
    self.band:SetPoint("TOPRIGHT", detail.header, "BOTTOMRIGHT")
    Theme.showOutline(self.band.edges, false)
    Theme.line(self.band.top, "BOTTOM", colors.divider)
    self.band:show(addon.Art.picture("GuildFire"))
    self.vacant = addon.PageParts.notice(detail, "announcements", sizes.panelHeader)
    local body = CreateFrame("Frame", nil, detail.body)
    body:SetPoint("BOTTOMRIGHT")
    self.reader = body
    self.compose = Theme.link(detail.header, L.announcementNew, function()
        self:startCompose()
    end)
    self.compose:SetPoint("RIGHT", -Theme.sizes.panelPadding, 0)
    self.author = Theme.roundAvatar(body, 32)
    self.author:SetPoint("TOPLEFT")
    self.authorName = Theme.text(body, "body", colors.text)
    self.authorName:SetPoint("TOPLEFT", 42, -1)
    self.presence = Theme.text(body, "meta", colors.successText)
    self.presence:SetPoint("LEFT", self.authorName, "RIGHT", 6, 0)
    self.dates = Theme.text(body, "meta", colors.muted)
    self.dates:SetPoint("TOPLEFT", 42, -18)
    self.dates:SetPoint("RIGHT", -100, 0)
    self.dates:SetWordWrap(true)
    local api = self.core.platform.api
    local chat = api.ChatFrameUtil
    self.canContact = chat and type(chat.SendTell) == "function"
    self.whisper = Theme.actionButton(body, "secondary", L.profileContact, 92, function()
        local active = self.active
        local member = active and self.core.roster.members[active.owner]
        if member and member.target and active.owner ~= self.core.character then
            self.core.platform:read(chat.SendTell, member.target)
        end
    end, 30)
    self.whisper:SetPoint("TOPRIGHT")
    self.body = Theme.text(body, "body", colors.text)
    self.body:SetPoint("TOPLEFT", 0, -46)
    self.body:SetPoint("TOPRIGHT", 0, -46)
    self.body:SetJustifyV("TOP")
    self.body:SetWordWrap(true)
    self.body:SetSpacing(3)
    self.edit = Theme.actionButton(body, "secondary", L.announcementEdit, 110, function()
        if self.active then
            self:startCompose(self.active)
        end
    end, 32)
    self.edit:SetPoint("BOTTOMLEFT")
    self.remove = Theme.actionButton(body, "red", L.announcementWithdraw, 110, function()
        local active = self.active
        if active then
            local status = self.core.announcements:save("", nil, active, true)
            self:setStatus(status)
            if status == "announcementRemoved" then
                self.selected, self.editing = nil, nil
                self.message:SetText("")
            end
            self:refresh()
        end
    end, 32)
end

function View:buildForm(pane)
    local form = Theme.panel(pane, L.announcementNew)
    form:SetWidth(formWidth)
    form:SetPoint("TOPRIGHT")
    form:SetPoint("BOTTOMRIGHT")
    self.form = form
    local body = form.body
    self.cancel = Theme.link(form.header, L.announcementCancel, function()
        self.editing, self.composing = nil, nil
        self.message:SetText("")
        self:setStatus(nil)
        self:refresh()
    end)
    self.cancel:SetPoint("RIGHT", -Theme.sizes.panelPadding, 0)
    caption(body, L.announcementText):SetPoint("TOPLEFT")
    local box = CreateFrame("Frame", nil, body)
    box:SetPoint("TOPLEFT", 0, -16)
    box:SetPoint("TOPRIGHT", 0, -16)
    box:SetHeight(96)
    Theme.rectangle(box, colors.content):SetAllPoints()
    Theme.outline(box, Theme.hex("#6B5A36"))
    local message = CreateFrame("EditBox", nil, box)
    message:SetPoint("TOPLEFT", 8, -6)
    message:SetPoint("BOTTOMRIGHT", -8, 6)
    message:SetMultiLine(true)
    message:SetAutoFocus(false)
    message:SetMaxLetters(180)
    message:SetFontObject(Theme.fontObject("body") or "GameFontHighlight")
    message:SetScript("OnEscapePressed", message.ClearFocus)
    -- Announcements are one line on the wire: Enter saves instead of breaking.
    message:SetScript("OnEnterPressed", message.ClearFocus)
    self.message = message
    self.hoursCaption = caption(body, L.announcementDuration)
    self.hoursCaption:SetPoint("TOPLEFT", 0, -124)
    self.hours = Theme.textField(body, 60, "", 3)
    self.hours:SetPoint("TOPLEFT", 0, -140)
    self.hours:SetHeight(32)
    self.hours:SetNumeric(true)
    self.hours:SetText("24")
    self.hoursLabel = Theme.text(body, "meta", colors.muted)
    self.hoursLabel:SetPoint("LEFT", self.hours, "RIGHT", 8, 0)
    self.hoursLabel:SetText(L.announcementHours)
    self.save = Theme.actionButton(body, "primary", L.announcementPublish, formWidth, function()
        local editing = self.editing
        local status =
            self.core.announcements:save(self.message:GetText(), tonumber(self.hours:GetText()), editing)
        self:setStatus(status)
        if status == "announcementSaved" then
            self.editing, self.composing = nil, nil
            self.message:SetText("")
        end
        self:refresh()
    end, 34)
    self.save:SetPoint("TOPLEFT", 0, -186)
    self.save:SetPoint("TOPRIGHT", 0, -186)
    self.status = Theme.text(body, "meta", colors.muted)
    self.status:SetPoint("TOPLEFT", self.save, "BOTTOMLEFT", 0, -8)
    self.status:SetPoint("TOPRIGHT", self.save, "BOTTOMRIGHT", 0, -8)
    self.status:SetWordWrap(true)
end

function View:setStatus(status)
    self.status:SetText(status and L[status] or "")
    local good = status == "announcementSaved" or status == "announcementRemoved"
    self.status:SetTextColor(unpack(good and colors.successText or colors.muted))
end

function View:startCompose(row)
    self.editing, self.composing = row, true
    self.message:SetText(row and row.text or "")
    self:setStatus(nil)
    self:refresh()
end

function View:select(row)
    self.selected, self.composing = row, nil
    self:setStatus(nil)
    self:refresh()
end

function View:layout(width, height, form)
    local wide = width >= wideWidth
    local list = wide and listWidth or math.max(200, math.min(listWidth, math.floor(width * 0.42)))
    self.list:SetWidth(list)
    self.detail:SetPoint(
        "RIGHT",
        self.pane,
        "RIGHT",
        form and wide and -(formWidth + Theme.sizes.gap) or 0,
        0
    )
    self.form:ClearAllPoints()
    if wide then
        self.form:SetWidth(formWidth)
        self.form:SetPoint("TOPRIGHT")
        self.form:SetPoint("BOTTOMRIGHT")
    else
        -- Narrow pages swap the reader for the form while composing.
        self.form:SetPoint("TOPLEFT", self.list, "TOPRIGHT", Theme.sizes.gap, 0)
        self.form:SetPoint("BOTTOMRIGHT")
    end
    self.pageSize =
        math.max(1, math.min(maxRows, math.floor((height - Theme.sizes.tableHeader - 2) / rowHeight)))
    self.detailWidth = width - list - Theme.sizes.gap - (form and wide and formWidth + Theme.sizes.gap or 0)
    -- A low window keeps its height for the words.
    self.pictured = height >= 340
    return wide
end

function View:refresh()
    local core, service = self.core, self.core.announcements
    local at = core.platform:serverTime()
    local ready = at and core:verified()
    if ready then
        service:touch()
    end
    local rows = ready and service:list(at) or {}
    local publish = ready and core.policy:displayCan("publishAnnouncement") == true
    local sizes = Theme.sizes
    local width = math.floor(self.pane:GetWidth() or (self.frame:GetWidth() - sizes.contentLeft - sizes.padX))
    local height = math.floor(self.pane:GetHeight() or (self.frame:GetHeight() - sizes.contentTop - 18))
    local wide = self:layout(width, height, publish)
    -- Keep a live selection; otherwise read the newest announcement.
    local active = ready and self.selected and service:get(self.selected.owner .. ":" .. self.selected.id, at)
    if not active then
        active = rows[1]
        self.selected = active
    end
    self.active = active
    if self.editing and not (ready and service:get(self.editing.owner .. ":" .. self.editing.id, at)) then
        self.editing = nil
    end
    local composing = publish and (wide or self.composing or self.editing ~= nil or #rows == 0)
    self.form:SetShown(composing == true)
    self.detail:SetShown(wide or not composing)
    self:renderList(rows, at)
    self:renderDetail(active, at, publish, wide)
    local editing = self.editing ~= nil
    self.form.title:SetText(editing and L.announcementEditTitle or L.announcementNew)
    self.cancel:SetShown(editing or (not wide and #rows > 0))
    self.hoursCaption:SetShown(not editing)
    self.hours:SetShown(not editing)
    self.hoursLabel:SetShown(not editing)
    self.save:ClearAllPoints()
    local top = editing and -124 or -186
    self.save:SetPoint("TOPLEFT", 0, top)
    self.save:SetPoint("TOPRIGHT", 0, top)
end

function View:renderList(rows, at)
    local core = self.core
    local pages = math.max(1, math.ceil(#rows / self.pageSize))
    self.page = math.max(1, math.min(self.page, pages))
    self.previous:SetShown(pages > 1)
    self.next:SetShown(pages > 1)
    self.previous:SetEnabled(self.page > 1)
    self.previous:SetAlpha(self.page > 1 and 1 or 0.4)
    self.next:SetEnabled(self.page < pages)
    self.next:SetAlpha(self.page < pages and 1 or 0.4)
    Theme.setText(self.listCaption, L.announcementActive:format(#rows))
    self.empty:say(#rows == 0 and L.announcementEmpty or nil, L.announcementEmptyHint)
    for index, widget in ipairs(self.rows) do
        local row = index <= self.pageSize and rows[(self.page - 1) * self.pageSize + index] or nil
        widget.record = row
        widget:SetShown(row ~= nil)
        Theme.stripeRow(widget, index)
        Theme.markRow(widget, row ~= nil and row == self.selected)
        if row then
            local author = core.roster.members[row.owner] or {}
            Theme.setRoundAvatar(widget.avatar, author.target, colors.gold)
            addon.Art.setPortrait(widget.avatar, author.classID)
            Theme.setText(widget.title, display(row.text))
            Theme.setText(
                widget.meta,
                L.announcementRowMeta:format(display(author.target or L.none), remaining(row.expires - at))
            )
        end
    end
end

function View:renderDetail(active, at, publish, wide)
    local core = self.core
    self.compose:SetShown(publish and not wide)
    local shown = active ~= nil
    for _, region in ipairs({ self.author, self.authorName, self.presence, self.dates, self.whisper }) do
        region:SetShown(shown)
    end
    self.vacant:say(not shown and L.announcementEmpty or nil, L.announcementEmptyHint)
    self.band:SetShown(shown and self.pictured)
    self.reader:SetPoint("TOPLEFT", 0, shown and self.pictured and -bandHeight or 0)
    if not active then
        self.body:SetText("")
        self.edit:Hide()
        self.remove:Hide()
        return
    end
    local author = core.roster.members[active.owner] or {}
    local online = author.presence == "memberStatusOnline"
    local color = Theme.classColor(author.classID)
    Theme.setRoundAvatar(self.author, author.target, color, online)
    addon.Art.setPortrait(self.author, author.classID)
    Theme.setText(self.authorName, display(author.target or L.none))
    self.authorName:SetTextColor(unpack(color))
    Theme.setText(self.presence, online and L.announcementOnline or "")
    Theme.setText(
        self.dates,
        L.announcementDates:format(
            addon.CalendarDate.formatRome(active.changed),
            addon.CalendarDate.formatRome(active.expires)
        )
    )
    local own = active.owner == core.character
    -- The dates take the whisper's room on an own announcement and may
    -- wrap; the text starts below them.
    self.dates:SetPoint("RIGHT", own and 0 or -100, 0)
    local datesHeight = math.max(15, math.ceil(self.dates:GetStringHeight() or 15))
    local top = -math.max(46, 18 + datesHeight + 14)
    self.body:ClearAllPoints()
    self.body:SetPoint("TOPLEFT", 0, top)
    self.body:SetPoint("TOPRIGHT", 0, top)
    self.body:SetText(display(active.text))
    self.body:SetTextColor(unpack(colors.text))
    self.whisper:SetShown(not own)
    self.whisper:SetEnabled(not not self.canContact)
    local editOwn = publish and own
    local withdraw = editOwn or (at and core.policy:displayCan("moderatePublic"))
    self.edit:SetShown(editOwn == true)
    self.remove:SetShown(not not withdraw)
    -- Buttons fit their captions, so "Ritira annuncio" is never cut.
    local room = 0
    for _, control in ipairs({ self.edit, self.remove }) do
        control:SetWidth(math.max(96, math.ceil(Theme.textWidth(control.label, 7)) + 28))
        room = room + control:GetWidth()
    end
    self.remove:ClearAllPoints()
    if editOwn and room + 8 > self.detailWidth - 2 * Theme.sizes.panelPadding then
        -- A narrow reader stacks them.
        self.remove:SetPoint("BOTTOMLEFT", self.edit, "TOPLEFT", 0, 6)
    elseif editOwn then
        self.remove:SetPoint("LEFT", self.edit, "RIGHT", 8, 0)
    else
        self.remove:SetPoint("BOTTOMLEFT")
    end
end
