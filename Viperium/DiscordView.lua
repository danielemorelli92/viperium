local _, addon = ...
local View = {}
View.__index = View
addon.DiscordView = View
local L = addon.L
local Theme, colors = addon.Theme, addon.Theme.colors
local display = addon.Widgets.display
local rowHeight, maxRows, sideWidth, narrowSide, wideWidth = 36, 18, 280, 210, 640
local linksHeight = 36

--- `openLink` shows the invite of a channel; `manages` tells whether the player
--- may write a missing one.
function View.new(core, frame, heading, openLink, manages)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -sizes.padX, sizes.frame + sizes.padBottom)
    local self = setmetatable({ core = core, frame = frame, pane = pane, rows = {}, page = 1 }, View)
    self.openLink, self.manages = openLink, manages or function() end
    self:buildLinks(pane)
    self:buildSide(pane)
    self:buildList(pane)
    return self
end

--- The invites to Discord and Telegram, ready to copy.
function View:buildLinks(pane)
    self.links = {}
    for index, channel in ipairs(addon.GuildLinks.order) do
        local control = Theme.actionButton(pane, index == 1 and "primary" or "secondary", "", 120, function()
            self.openLink(channel)
        end, linksHeight)
        control.channel = channel
        control:HookScript("OnEnter", function()
            local missing = not self.core.discord:link(channel)
            Theme.showTooltip(control, L.guildLinkTitles[channel], missing and L.guildLinkMissing or nil)
        end)
        control:HookScript("OnLeave", function()
            Theme.hideTooltip()
        end)
        self.links[index] = control
    end
    self.linksNote = Theme.text(pane, "body", colors.muted)
    self.linksNote:SetWordWrap(false)
    self.linksNote:SetText(L.guildLinkAbout)
end

--- The channels with an invite, side by side; one without shows only to the
--- administrator, who can write it. Returns the height the line takes.
function View:refreshLinks(ready)
    local x, written = 0, false
    for _, control in ipairs(self.links) do
        local link = ready and self.core.discord:link(control.channel)
        local shown = link ~= nil and link ~= false or ready and self.manages() == true
        control:SetShown(shown)
        if shown then
            local caption = L.guildLinkNames[control.channel]
            caption = link and caption or L.guildLinkAdd:format(caption)
            control:SetText(caption)
            control:SetWidth(math.ceil(Theme.textWidth(control.label, 8)) + 40)
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", x, 0)
            x = x + control:GetWidth() + 10
            written = written or link and true
        end
    end
    self.linksNote:SetShown(written)
    self.linksNote:ClearAllPoints()
    self.linksNote:SetPoint("LEFT", self.pane, "TOPLEFT", x + 6, -linksHeight / 2)
    self.linksNote:SetPoint("RIGHT", self.pane, "TOPRIGHT", 0, -linksHeight / 2)
    return x > 0 and linksHeight + Theme.sizes.gap or 0
end

function View:buildList(pane)
    local list = Theme.panel(pane, L.discord)
    list:SetPoint("TOPLEFT")
    list:SetPoint("BOTTOMLEFT")
    list:SetPoint("RIGHT", self.side, "LEFT", -Theme.sizes.gap, 0)
    self.list = list
    self.next = Theme.iconButton(list.header, "right", L.membersNext, 22, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.next:SetPoint("RIGHT", -6, 0)
    self.previous = Theme.iconButton(list.header, "left", L.membersPrevious, 22, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.previous:SetPoint("RIGHT", self.next, "LEFT", -4, 0)
    self.empty = addon.PageParts.notice(list, "groups", Theme.sizes.panelHeader)
    for index = 1, maxRows do
        local row = Theme.tableRow(list, function(control)
            if control.name then
                self:selectName(control.name)
            end
        end)
        row:SetHeight(rowHeight)
        row:SetPoint("TOPLEFT", list.header, "BOTTOMLEFT", 0, -(index - 1) * rowHeight)
        row:SetPoint("TOPRIGHT", list.header, "BOTTOMRIGHT", 0, -(index - 1) * rowHeight)
        row.avatar = Theme.roundAvatar(row, 26)
        row.avatar:SetPoint("LEFT", 12, 0)
        row.title = Theme.text(row, "body", colors.text)
        row.title:SetWordWrap(false)
        row.member = Theme.text(row, "meta", colors.muted)
        row.member:SetPoint("RIGHT", -12, 0)
        row.member:SetJustifyH("RIGHT")
        row.member:SetWordWrap(false)
        row:Hide()
        self.rows[index] = row
    end
end

function View:buildSide(pane)
    local side = Theme.panel(pane, L.discordSideTitle)
    side:SetWidth(sideWidth)
    side:SetPoint("TOPRIGHT")
    side:SetPoint("BOTTOMRIGHT")
    self.side = side
    local body = side.body
    local function text(style, color)
        local label = Theme.text(body, style, color)
        label:SetWordWrap(true)
        return label
    end
    self.when = text("body", colors.text)
    self.when:SetPoint("TOPLEFT")
    self.when:SetPoint("TOPRIGHT")
    self.how = text("meta", colors.muted)
    self.how:SetPoint("TOPLEFT", self.when, "BOTTOMLEFT", 0, -6)
    self.how:SetPoint("TOPRIGHT", self.when, "BOTTOMRIGHT", 0, -6)
    self.reload = Theme.actionButton(body, "secondary", L.discordReload, sideWidth, function()
        local api = self.core.platform.api
        if type(api.ReloadUI) == "function" then
            api.ReloadUI()
        end
    end, 32)
    self.reload:SetPoint("TOPLEFT", self.how, "BOTTOMLEFT", 0, -12)
    self.reload:SetPoint("TOPRIGHT", self.how, "BOTTOMRIGHT", 0, -12)
    self.caption = text("label", colors.muted)
    self.caption:SetPoint("TOPLEFT", self.reload, "BOTTOMLEFT", 0, -14)
    self.caption:SetPoint("TOPRIGHT", self.reload, "BOTTOMRIGHT", 0, -14)
    self.caption:SetText(L.discordOwnName)
    self.name = text("body", colors.text)
    self.name:SetPoint("TOPLEFT", self.caption, "BOTTOMLEFT", 0, -6)
    self.name:SetPoint("TOPRIGHT", self.caption, "BOTTOMRIGHT", 0, -6)
    self.status = text("meta", colors.muted)
    self.status:SetPoint("TOPLEFT", self.name, "BOTTOMLEFT", 0, -6)
    self.status:SetPoint("TOPRIGHT", self.name, "BOTTOMRIGHT", 0, -6)
    self.choose = Theme.actionButton(body, "primary", L.discordNameChoose, sideWidth, function()
        self:setName(self.selected)
    end, 32)
    self.choose:SetPoint("TOPLEFT", self.status, "BOTTOMLEFT", 0, -10)
    self.choose:SetPoint("TOPRIGHT", self.status, "BOTTOMRIGHT", 0, -10)
    self.remove = Theme.actionButton(body, "secondary", L.discordNameRemove, sideWidth, function()
        self:setName("")
    end, 32)
    self.remove:SetAllPoints(self.choose)
end

function View:setName(name)
    if not name then
        return
    end
    self.message = L[self.core.discord:setName(name)]
    self.selected = nil
    self:refresh()
end

function View:selectName(name)
    self.message = nil
    self.selected = name ~= self.selected and name or nil
    self:refresh()
end

--- The player's own name, and what the selected one can do.
function View:refreshName(ready, lines)
    local service = self.core.discord
    local listed = false
    for _, line in ipairs(lines) do
        listed = listed or line.name ~= nil and line.name == self.selected
    end
    if not listed then
        self.selected = nil
    end
    local own = ready and service:ownName() or ""
    local selected = ready and self.selected or nil
    local taken = selected and service:takenBy(selected)
    local free = selected and not taken and not service:isOwn(selected)
    Theme.setText(self.name, own ~= "" and display(own) or L.discordNameNone)
    self.name:SetTextColor(unpack(own ~= "" and colors.text or colors.muted))
    local status = self.message
    if taken then
        status = L.discordNameTakenBy:format(display(taken.target or ""))
    elseif free then
        status = L.discordNameSelected:format(display(selected))
    elseif not status then
        status = own ~= "" and L.discordNameKept or #lines > 0 and L.discordNameHint or L.discordNameAbsent
    end
    Theme.setText(self.status, status)
    self.choose:SetEnabled(free == true)
    self.choose:SetAlpha(free and 1 or 0.4)
    -- One button at a time: a small window has no room for both.
    local removes = own ~= "" and not selected
    self.choose:SetShown(not removes)
    self.remove:SetShown(removes)
end

--- One line for each channel and each person, channels in the server's order.
function View.lines(presence)
    local lines = {}
    local function group(caption, names)
        if #names > 0 then
            lines[#lines + 1] = { channel = caption, count = #names }
            for _, name in ipairs(names) do
                lines[#lines + 1] = { name = name }
            end
        end
    end
    for _, channel in ipairs(presence and presence.voice or {}) do
        group(channel.name, channel.members)
    end
    group(L.discordOthers, presence and presence.others or {})
    return lines
end

function View:refresh()
    local core, service = self.core, self.core.discord
    local at = core.platform:serverTime()
    local ready = at and core:verified()
    if ready then
        service:touch()
    end
    local presence = ready and service:presence(at) or nil
    local lines = View.lines(presence)
    Theme.setText(self.list.title, presence and display(presence.server) or L.discord)
    if presence then
        Theme.setText(
            self.when,
            L.discordWhen:format(presence.online, addon.CalendarDate.formatRome(presence.at))
        )
    else
        Theme.setText(self.when, L.discordNoList)
    end
    local app = ready and service:own(at).app
    Theme.setText(self.how, app and L.discordHowApp or L.discordHowNoApp)
    self.empty:say(
        #lines == 0 and (presence and L.discordNobody or L.discordEmpty) or nil,
        L.discordEmptyHint
    )
    self:refreshName(ready, lines)
    local top = self:refreshLinks(ready)
    self.list:SetPoint("TOPLEFT", 0, -top)
    self.side:SetPoint("TOPRIGHT", 0, -top)
    local width = math.floor(self.pane:GetWidth() or 0)
    local side = width >= wideWidth and sideWidth or narrowSide
    self.side:SetWidth(side)
    -- The character gets at most half of the row, after the avatar.
    self.memberWidth = math.max(40, math.floor((width - side - Theme.sizes.gap - 68) / 2))
    local height = math.floor(self.pane:GetHeight() or 0) - top
    local size =
        math.max(1, math.min(maxRows, math.floor((height - Theme.sizes.panelHeader - 2) / rowHeight)))
    local pages = math.max(1, math.ceil(#lines / size))
    self.page = math.max(1, math.min(self.page, pages))
    for control, active in pairs({ [self.previous] = self.page > 1, [self.next] = self.page < pages }) do
        control:SetShown(pages > 1)
        control:SetEnabled(active)
        control:SetAlpha(active and 1 or 0.4)
    end
    for index, row in ipairs(self.rows) do
        self:renderRow(row, index <= size and lines[(self.page - 1) * size + index] or nil)
    end
end

function View:renderRow(row, line)
    row:SetShown(line ~= nil)
    row.name = line and line.name
    if not line then
        return
    end
    local member = line.name and self.core.discord:member(line.name)
    row.avatar:SetShown(line.name ~= nil)
    row:EnableMouse(line.name ~= nil)
    row.title:ClearAllPoints()
    row.title:SetPoint("LEFT", line.name and 48 or 12, 0)
    row.title:SetPoint("RIGHT", row.member, "LEFT", -8, 0)
    row.title:SetTextColor(unpack(line.name and colors.text or colors.goldTitle))
    Theme.setText(row.title, display(line.name or line.channel))
    if line.name then
        local color = member and Theme.classColor(member.classID) or colors.muted
        Theme.setRoundAvatar(row.avatar, line.name, color)
        row.member:SetTextColor(unpack(color))
        Theme.setText(row.member, member and display(member.target or "") or "")
        row.member:SetWidth(math.min(self.memberWidth, math.ceil(Theme.textWidth(row.member, 7)) + 2))
        Theme.selectRow(row, line.name == self.selected)
    else
        Theme.selectRow(row, false)
        row.member:SetTextColor(unpack(colors.muted))
        Theme.setText(row.member, tostring(line.count))
        row.member:SetWidth(30)
        row.fill:SetColorTexture(unpack(colors.panelHeader))
    end
end
