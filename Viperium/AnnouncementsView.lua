local _, addon = ...
local L = addon.L
local Theme, colors = addon.Theme, addon.Theme.colors
local Widgets, display = addon.Widgets, addon.Widgets.display

-- Gilda › Annunci: every active announcement with its whole text, one under
-- the other, newest first. Who may publish writes in place, above the list.
local View = {}
View.__index = View
addon.AnnouncementsView = View

local headHeight, textLeft, formHeight = 46, 54, 190

local function remaining(seconds)
    local hours = math.floor(seconds / 3600)
    if hours >= 24 then
        local days = math.floor(hours / 24)
        return days == 1 and L.announcementOneDay or L.announcementDays:format(days)
    end
    return hours > 1 and L.announcementHoursLeft:format(hours)
        or hours == 1 and L.announcementOneHour
        or L.announcementSoon
end

View.remaining = remaining

local function key(row)
    return row.owner .. ":" .. row.id
end

function View.new(core, frame, heading)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -sizes.padX, sizes.frame + sizes.padBottom)
    local self = setmetatable({ core = core, frame = frame, pane = pane, rows = {} }, View)
    self.title = Theme.text(pane, "bar", colors.goldTitle)
    self.title:SetPoint("LEFT", pane, "TOPLEFT", 0, -17)
    self.title:SetText(L.announcements)
    self.count = Theme.text(pane, "body", colors.muted)
    self.count:SetPoint("LEFT", self.title, "RIGHT", 12, -1)
    self.compose = Theme.actionButton(pane, "primary", L.announcementNew, 150, function()
        self:startCompose()
    end, 34)
    self.compose:SetPoint("TOPRIGHT")
    self.status = Theme.text(pane, "body", colors.muted)
    self.status:SetPoint("LEFT", self.count, "RIGHT", 16, 0)
    self.status:SetPoint("RIGHT", self.compose, "LEFT", -12, 0)
    self.status:SetWordWrap(false)
    self:buildForm(pane)
    self.scroll = Widgets.scrollFrame(pane)
    self.empty = addon.PageParts.notice(pane, "announcements", headHeight)
    local chat = core.platform.api.ChatFrameUtil
    self.canContact = chat and type(chat.SendTell) == "function"
    return self
end

function View:whisper(record)
    local member = self.core.roster.members[record.owner]
    if member and member.target and record.owner ~= self.core.character then
        addon.GameWindows.whisper(self.core.platform, member.target, nil, { kind = "notice" })
    end
end

function View:withdraw(record)
    local status = self.core.announcements:save("", nil, record, true)
    self:setStatus(status)
    if status == "announcementRemoved" then
        self.selected = nil
        self:closeForm()
    end
    self:refresh()
end

-- One announcement: who wrote it, the text, until when it stays and what
-- can be done with it.
function View:row(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, self.scroll.content)
    row.fill = Theme.rectangle(row, colors.surface)
    row.fill:SetAllPoints()
    Theme.shape(row.fill, "right")
    row.edge = Theme.rectangle(row, colors.gold, "ARTWORK")
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:SetWidth(2)
    Theme.line(row, "BOTTOM", colors.divider)
    row.avatar = Theme.roundAvatar(row, 32)
    row.avatar:SetPoint("TOPLEFT", 10, -12)
    row.author = Theme.text(row, "body", colors.text)
    row.author:SetPoint("TOPLEFT", textLeft, -10)
    row.author:SetWordWrap(false)
    row.presence = Theme.text(row, "meta", colors.successText)
    row.presence:SetPoint("LEFT", row.author, "RIGHT", 8, 0)
    row.dates = Theme.text(row, "meta", colors.muted)
    row.dates:SetPoint("TOPRIGHT", -10, -11)
    row.dates:SetWordWrap(false)
    row.text = Theme.text(row, "body", colors.text)
    row.text:SetPoint("TOPLEFT", textLeft, -32)
    row.text:SetJustifyV("TOP")
    row.text:SetWordWrap(true)
    row.text:SetSpacing(3)
    row.whisper = Theme.actionButton(row, "secondary", L.profileContact, 96, function()
        self:whisper(row.record)
    end, 28)
    row.edit = Theme.actionButton(row, "secondary", L.announcementEdit, 96, function()
        self:startCompose(row.record)
    end, 28)
    row.remove = Theme.actionButton(row, "red", L.announcementWithdraw, 96, function()
        self:withdraw(row.record)
    end, 28)
    row.actions = { row.whisper, row.edit, row.remove }
    -- Buttons fit their captions, so "Ritira annuncio" is never cut.
    for _, control in ipairs(row.actions) do
        control:SetWidth(math.max(96, math.ceil(Theme.textWidth(control.label, 7)) + 28))
    end
    self.rows[index] = row
    return row
end

function View:buildForm(pane)
    local form = Theme.part(pane, L.announcementNew)
    form:SetPoint("TOPLEFT", 0, -headHeight)
    form:SetPoint("TOPRIGHT", 0, -headHeight)
    form:SetHeight(formHeight)
    form:Hide()
    self.form = form
    local body = form.body
    local box = CreateFrame("Frame", nil, body)
    box:SetPoint("TOPLEFT")
    box:SetPoint("TOPRIGHT")
    box:SetHeight(76)
    Theme.roundBox(box, colors.content, Theme.hex("#6B5A36"))
    local message = CreateFrame("EditBox", nil, box)
    message:SetPoint("TOPLEFT", 8, -6)
    message:SetPoint("BOTTOMRIGHT", -8, 6)
    message:SetMultiLine(true)
    message:SetAutoFocus(false)
    message:SetMaxLetters(180)
    Theme.limitBytes(message, 180)
    message:SetFontObject(Theme.fontObject("body") or "GameFontHighlight")
    message:SetScript("OnEscapePressed", message.ClearFocus)
    -- Announcements are one line on the wire: Enter leaves the field.
    message:SetScript("OnEnterPressed", message.ClearFocus)
    self.message = message
    self.hoursCaption = Theme.text(body, "body", colors.secondary)
    self.hoursCaption:SetPoint("LEFT", body, "TOPLEFT", 0, -103)
    self.hoursCaption:SetText(L.announcementDuration)
    self.hours = Theme.textField(body, 60, "", 3)
    self.hours:SetPoint("LEFT", self.hoursCaption, "RIGHT", 10, 0)
    self.hours:SetHeight(32)
    self.hours:SetNumeric(true)
    self.hours:SetText("24")
    self.hoursLabel = Theme.text(body, "meta", colors.muted)
    self.hoursLabel:SetPoint("LEFT", self.hours, "RIGHT", 8, 0)
    self.hoursLabel:SetText(L.announcementHours)
    self.save = Theme.actionButton(body, "primary", L.announcementPublish, 150, function()
        local editing = self.editing
        -- One line on the wire: a pasted text may hold more.
        local text = self.message:GetText():gsub("%s*[\r\n]+%s*", " ")
        local status = self.core.announcements:save(text, tonumber(self.hours:GetText()), editing)
        self:setStatus(status)
        if status == "announcementSaved" then
            self:closeForm()
        end
        self:refresh()
    end, 34)
    self.save:SetPoint("TOPRIGHT", 0, -86)
    self.cancel = Theme.actionButton(body, "secondary", L.announcementCancel, 96, function()
        self:closeForm()
        self:setStatus(nil)
        self:refresh()
    end, 34)
    self.cancel:SetPoint("RIGHT", self.save, "LEFT", -8, 0)
end

function View:closeForm()
    self.editing, self.composing = nil, nil
    self.message:SetText("")
end

function View:setStatus(status)
    self.status:SetText(status and L[status] or "")
    local good = status == "announcementSaved" or status == "announcementRemoved"
    self.status:SetTextColor(unpack(good and colors.successText or colors.danger))
end

function View:startCompose(row)
    self.editing, self.composing = row, true
    self.message:SetText(row and row.text or "")
    self:setStatus(nil)
    self:refresh()
end

--- Marks an announcement and brings it into sight, as when a notice leads here.
function View:select(row)
    self.selected, self.wanted = row and key(row), true
    self:closeForm()
    self:setStatus(nil)
    self:refresh()
end

-- Fills a row and returns its height.
function View:drawRow(row, record, width, at, publish)
    local core = self.core
    row.record = record
    local author = core.roster.members[record.owner] or {}
    local online = author.presence == "memberStatusOnline"
    local color = Theme.classColor(author.classID)
    local own = record.owner == core.character
    Theme.setRoundAvatar(row.avatar, author.target, color, online)
    addon.Art.setPortrait(row.avatar, author.classID)
    Theme.setText(row.author, display(author.target or L.none))
    row.author:SetTextColor(unpack(color))
    Theme.setText(row.presence, online and width >= 560 and L.announcementOnline or "")
    Theme.setText(
        row.dates,
        L.announcementDates:format(
            addon.CalendarWords.shortMoment(record.changed, at),
            remaining(record.expires - at)
        )
    )
    local selected = key(record) == self.selected
    row.fill:SetShown(selected)
    row.edge:SetShown(selected)
    row.text:SetWidth(width - textLeft - 10)
    row.text:SetText(display(record.text))
    local bottom = 32 + math.max(17, math.ceil(row.text:GetStringHeight() or 17))
    row.whisper:SetShown(not own)
    row.whisper:SetEnabled(not not self.canContact)
    row.edit:SetShown(publish and own)
    row.remove:SetShown(own or not not core.policy:displayCan("moderatePublic"))
    local x = textLeft
    for _, control in ipairs(row.actions) do
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", x, -bottom - 10)
            x = x + control:GetWidth() + 8
        end
    end
    row:Show()
    return bottom + 50
end

function View:refresh()
    local core, service = self.core, self.core.announcements
    local at = core.platform:serverTime()
    local ready = at and core:verified()
    if ready then
        service:touch()
    end
    local rows = ready and service:list(at) or {}
    local publish = ready and core.policy:displayCan("publishAnnouncement") == true or false
    if self.editing and not (ready and service:get(key(self.editing), at)) then
        self:closeForm()
    end
    local composing = publish and self.composing == true
    self.form:SetShown(composing)
    self.compose:SetShown(publish and not composing)
    local editing = self.editing ~= nil
    self.form.title:SetText(editing and L.announcementEditTitle or L.announcementNew)
    self.hoursCaption:SetShown(not editing)
    self.hours:SetShown(not editing)
    self.hoursLabel:SetShown(not editing)
    Theme.setText(
        self.count,
        #rows == 0 and "" or #rows == 1 and L.announcementActiveOne or L.announcementActive:format(#rows)
    )
    self.empty:say(#rows == 0 and not composing and L.announcementEmpty or nil, L.announcementEmptyHint)
    local top = headHeight + (composing and formHeight or 0)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -top)
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local sizes = Theme.sizes
    local width = math.floor(self.pane:GetWidth() or (self.frame:GetWidth() - sizes.contentLeft - sizes.padX))
        - 14
    self.scroll.content:SetWidth(width)
    local y, wanted = 0, nil
    for index, record in ipairs(rows) do
        local row = self:row(index)
        local height = self:drawRow(row, record, width, at, publish)
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetSize(width, height)
        if self.wanted and key(record) == self.selected then
            wanted = y
        end
        y = y + height
    end
    for index = #rows + 1, #self.rows do
        self.rows[index]:Hide()
    end
    Widgets.fitScroll(self.scroll, y)
    if wanted then
        self.scroll:SetVerticalScroll(math.max(0, math.min(wanted, y - (self.scroll:GetHeight() or 0))))
        self.wanted = nil
    end
end
