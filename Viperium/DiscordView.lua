local _, addon = ...
local L = addon.L
local Theme, colors = addon.Theme, addon.Theme.colors
local display = addon.Widgets.display

-- Gilda › Discord e Telegram: the invites, ready to copy, and below them who
-- is on Discord with the name the player has there.
local View = {}
View.__index = View
addon.DiscordView = View

-- How long the header tells what the button did.
local answerTime = 20
local cardHeight, cardGap, stackWidth, nameHeight = 134, 24, 560, 50

--- `openLink` shows the invite of a channel; `manages` tells whether the player
--- may write a missing one.
function View.new(core, frame, heading, openLink, manages)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -sizes.padX, sizes.frame + sizes.padBottom)
    local self = setmetatable({ core = core, frame = frame, pane = pane }, View)
    self.openLink, self.manages = openLink, manages or function() end
    self:buildLinks(pane)
    self:buildPeople(pane)
    return self
end

--- The invites to Discord and Telegram, ready to copy.
function View:buildLinks(pane)
    self.links = {}
    for index, channel in ipairs(addon.GuildLinks.order) do
        local card = CreateFrame("Frame", nil, pane)
        card:SetHeight(cardHeight)
        Theme.rectangle(card, colors.surface):SetAllPoints()
        card.channel = channel
        local title = Theme.text(card, "bar", colors.goldTitle)
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText(L.guildLinkNames[channel])
        local about = Theme.text(card, "body", colors.text)
        about:SetPoint("TOPLEFT", 16, -40)
        about:SetPoint("RIGHT", -12, 0)
        about:SetWordWrap(false)
        about:SetText(L.guildLinkUses[channel])
        card.copy = Theme.actionButton(card, "primary", L.guildLinkCopy, 120, function()
            self.openLink(channel)
        end, 34)
        card.copy:SetPoint("TOPRIGHT", -16, -64)
        local field = CreateFrame("Frame", nil, card)
        field:SetPoint("TOPLEFT", 16, -64)
        field:SetPoint("RIGHT", card.copy, "LEFT", -10, 0)
        field:SetHeight(34)
        Theme.rectangle(field, colors.content):SetAllPoints()
        Theme.outline(field, Theme.hex("#6B5A36"))
        card.address = Theme.text(field, "body", colors.text)
        card.address:SetPoint("LEFT", 10, 0)
        card.address:SetPoint("RIGHT", -8, 0)
        card.address:SetWordWrap(false)
        card.note = Theme.text(card, "meta", colors.muted)
        card.note:SetPoint("TOPLEFT", 16, -108)
        card.note:SetPoint("RIGHT", -12, 0)
        card.note:SetWordWrap(false)
        self.links[index] = card
    end
end

--- The channels with an invite, side by side; one without shows only to the
--- administrator, who can write it. Returns the height the cards take.
function View:refreshLinks(ready, width)
    local shown = {}
    for _, card in ipairs(self.links) do
        local link = ready and self.core.discord:link(card.channel) or nil
        local visible = link ~= nil or ready and self.manages() == true
        card:SetShown(visible)
        if visible then
            shown[#shown + 1] = card
            Theme.setText(card.address, link and display((link:gsub("^https?://", ""))) or L.guildLinkNone)
            card.address:SetTextColor(unpack(link and colors.text or colors.muted))
            local caption = link and L.guildLinkCopy or L.guildLinkWrite
            card.copy:SetText(caption)
            card.copy:SetWidth(math.ceil(Theme.textWidth(card.copy.label, 8)) + 32)
            Theme.setText(card.note, link and L.guildLinkAbout or L.guildLinkMissing)
        end
    end
    if #shown == 0 then
        return 0
    end
    local beside = #shown > 1 and width >= stackWidth
    local columns = beside and #shown or 1
    local size = math.floor((width - (columns - 1) * cardGap) / columns)
    for index, card in ipairs(shown) do
        card:SetWidth(size)
        card:SetPoint(
            "TOPLEFT",
            beside and (index - 1) * (size + cardGap) or 0,
            beside and 0 or -(index - 1) * (cardHeight + 10)
        )
    end
    return (beside and cardHeight or #shown * (cardHeight + 10) - 10) + 14
end

function View:buildPeople(pane)
    local part = Theme.part(pane, L.discordSideTitle)
    part:SetPoint("BOTTOMRIGHT")
    self.people = part
    self.when = part.count
    Theme.font(self.when, "meta")
    self.update = Theme.actionButton(part.header, "secondary", L.discordUpdate, 100, function()
        self.answer = self.core.discord:update()
        self.answerUntil = (self.core.platform:time() or 0) + answerTime
        self:refresh()
    end, 26)
    self.update:SetPoint("RIGHT", 0, 2)
    self.update:SetWidth(math.ceil(Theme.textWidth(self.update.label, 7)) + 24)
    self.update:HookScript("OnEnter", function(control)
        Theme.showTooltip(control, L.discordUpdate, self.how)
    end)
    self.update:HookScript("OnLeave", Theme.hideTooltip)
    self.when:ClearAllPoints()
    self.when:SetPoint("RIGHT", self.update, "LEFT", -12, -1)
    self.when:SetPoint("LEFT", part.title, "RIGHT", 12, -1)
    self.when:SetWordWrap(false)
    -- The name of the player on Discord, with what the chosen one can do.
    local own = CreateFrame("Frame", nil, part.body)
    own:SetPoint("TOPLEFT")
    own:SetPoint("TOPRIGHT")
    own:SetHeight(nameHeight - 8)
    Theme.rectangle(own, colors.surface):SetAllPoints()
    self.choose = Theme.actionButton(own, "primary", L.discordNameChoose, 100, function()
        self:setName(self.selected)
    end, 28)
    self.choose:SetPoint("RIGHT", -8, 0)
    self.remove = Theme.actionButton(own, "secondary", L.discordNameRemove, 130, function()
        self:setName("")
    end, 28)
    self.remove:SetPoint("RIGHT", -8, 0)
    self.name = Theme.text(own, "body", colors.text)
    self.name:SetPoint("TOPLEFT", 12, -5)
    self.name:SetPoint("RIGHT", -150, 0)
    self.name:SetWordWrap(false)
    self.status = Theme.text(own, "meta", colors.muted)
    self.status:SetPoint("TOPLEFT", 12, -23)
    self.status:SetPoint("RIGHT", -150, 0)
    self.status:SetWordWrap(false)
    self.table = addon.ListTable.new(part.body, {
        columns = {
            { key = "name", share = 1 },
            { key = "member", share = 1 },
        },
        headless = true,
        rowHeight = 34,
        lead = 40,
        build = function(row)
            row.avatar = Theme.roundAvatar(row, 24)
            row.avatar:SetPoint("LEFT", 4, 0)
        end,
        draw = function(row, line)
            self:drawPerson(row, line)
        end,
        onClick = function(line)
            self:selectName(line.name)
        end,
    })
    self.table.frame:SetPoint("TOPLEFT", 0, -nameHeight)
    self.table.frame:SetPoint("BOTTOMRIGHT")
    self.empty = addon.PageParts.notice(self.table.frame, "groups", 0)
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
    -- The access with Discord decides the name.
    if self.core.discord:fromApp() then
        return
    end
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
    Theme.setText(self.name, own ~= "" and L.discordOwnName:format(display(own)) or L.discordNameNone)
    local status = self.message
    if taken then
        status = L.discordNameTakenBy:format(display(taken.target or ""))
    elseif free then
        status = L.discordNameSelected:format(display(selected))
    elseif ready and service.refused then
        local other = service:takenBy(service.refused)
        status = other and L.discordNameAppTaken:format(display(service.refused), display(other.target or ""))
            or status
    end
    if ready and service:fromApp() then
        status = L.discordNameApp
    elseif not status then
        status = own ~= "" and L.discordNameKept or #lines > 0 and L.discordNameHint or L.discordNameAbsent
    end
    Theme.setText(self.status, status)
    self.choose:SetShown(free == true)
    self.remove:SetShown(own ~= "" and not selected and not service:fromApp())
end

--- One line for each channel and each person, channels in the server's order.
function View.lines(presence)
    local lines = {}
    local function group(caption, names)
        if #names > 0 then
            lines[#lines + 1] = { heading = L.discordChannel:format(display(caption), #names) }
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

--- When the list was read, or for a while what the button did.
function View:headline(presence, at)
    local service = self.core.discord
    local now = self.core.platform:time() or 0
    if self.answer and now < self.answerUntil then
        -- A request to the guild is answered later.
        local answer = self.answer == "discordListAsked" and service:request() or self.answer
        return L[answer]
    end
    self.answer = nil
    return presence and L.discordWhen:format(presence.online, addon.CalendarDate.ago(presence.at, at)) or ""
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
    Theme.setText(self.when, self:headline(presence, at))
    local app = ready and service:own(at).app
    self.how = app and L.discordHowApp or L.discordHowNoApp
    self.empty:say(
        #lines == 0 and (presence and L.discordNobody or L.discordEmpty) or nil,
        L.discordEmptyHint
    )
    self:refreshName(ready, lines)
    local width = math.floor(self.pane:GetWidth() or 0)
    self.people:SetPoint("TOPLEFT", 0, -self:refreshLinks(ready, width))
    self.table:set(lines)
end

function View:drawPerson(row, line)
    row.avatar:SetShown(line.name ~= nil)
    if not line.name then
        return
    end
    local member = self.core.discord:member(line.name)
    local color = member and Theme.classColor(member.classID) or colors.muted
    Theme.setRoundAvatar(row.avatar, line.name, color)
    row:put("name", display(line.name))
    row:put("member", member and display(member.target or "") or "", color)
    if line.name == self.selected then
        row.fill:SetColorTexture(unpack(colors.surface))
    end
end
