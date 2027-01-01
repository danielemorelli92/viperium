local _, addon = ...
-- The conversations of the page of an own dungeon search, in the place of the
-- guild: who wrote, the words of the open one and the line to answer.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Parts, PageParts, Model = addon.GroupParts, addon.PageParts, addon.OutsideModel
local View = addon.OutsideView
local ui = View.ui
local action, line, colored = ui.action, ui.line, ui.colored
local heading, list = ui.heading, ui.list
local colors, compact = Theme.colors, Theme.sizes.compactButton
local chatRow = 40

function View:buildChats()
    local pane = CreateFrame("Frame", nil, self.frame)
    self.chatPane = pane
    heading(pane, "announcements", L.outsideMessages)
    self.chatClose = action(pane, "secondary", L.outsideCloseMessages, function()
        self.messages = nil
        self.owner:refresh()
    end, 24)
    self.chatClose:SetPoint("TOPRIGHT", 0, -4)
    self.chatList = list(pane, chatRow, function(row)
        row.token = Parts.medallion(row, 28)
        row.token:SetPoint("LEFT", 6, 0)
        row.invite = action(row, "primary", L.groupsInvite, function()
            self:act(self.service:invite(row.chat))
        end, 22)
        row.invite:SetPoint("RIGHT", -6, 0)
        row.badge = Theme.badge(row)
        row.badge:SetPoint("RIGHT", -8, 0)
        row.name = line(row, "meta", colors.text)
        row.name:SetPoint("LEFT", 42, 0)
        row.name:SetPoint("RIGHT", row.invite, "LEFT", -6, 0)
        row:EnableMouse(true)
        row:SetScript("OnMouseUp", function()
            self:openChat(row.chat)
        end)
    end, function(row, chat)
        self:drawChat(row, chat)
    end)
    self.chatList.scroll:SetPoint("TOPLEFT", 0, -36)
    self.chatNotice = PageParts.notice(pane, "announcements", 36)
    self.send = action(pane, "secondary", L.outsideSend, function()
        self:reply()
    end)
    self.send:SetPoint("BOTTOMRIGHT")
    self.input = Theme.input(pane, 200, Model.maxText, compact)
    self.input:SetPoint("BOTTOMLEFT")
    self.input:SetPoint("BOTTOMRIGHT", self.send, "BOTTOMLEFT", -8, 0)
    self.input:SetScript("OnEnterPressed", function()
        self:reply()
    end)
    self.talk = CreateFrame("Frame", nil, pane)
    if self.talk.SetClipsChildren then
        self.talk:SetClipsChildren(true)
    end
    self.talk:EnableMouseWheel(true)
    self.talk:SetScript("OnMouseWheel", function(_, delta)
        self.older = math.max(0, (self.older or 0) + delta)
        self:drawTalk()
    end)
    self.bubbles = {}
end

function View:openChat(chat, greet)
    self.messages, self.chat, self.older = true, chat, 0
    if not self.wide then
        self.side = "guild"
    end
    self.input:SetText(greet and #chat.lines == 0 and self.service:greeting() or "")
    Theme.focus(self.input)
    self.owner:refresh()
end

function View:reply()
    if not self.chat then
        return
    end
    local failure = self.service:say(self.chat, self.input:GetText())
    if not failure then
        self.input:SetText("")
        self.older = 0
    end
    self:act(failure)
end

function View:drawChat(row, chat)
    row.chat = chat
    local open = chat == self.chat
    row.fill:SetColorTexture(unpack(open and colors.selected or colors.surface))
    Theme.setOutline(row.edges, open and colors.selectedEdge or colors.panelEdge)
    row.token:set(chat)
    Theme.setText(row.name, colored(chat) .. (chat.level and "  " .. chat.level or ""))
    Theme.setBadge(row.badge, chat.unread)
    row.invite:SetShown(open and not self.service:state(chat.key) and not self.knows(chat.key))
end

-- The last lines of the open conversation, from the bottom up.
function View:drawTalk()
    local lines = self.chat and self.chat.lines or {}
    self.older = math.min(self.older or 0, math.max(0, #lines - 1))
    local width, room = self.talk:GetWidth() or 0, self.talk:GetHeight() or 0
    local y, used = 0, 0
    for index = #lines - self.older, 1, -1 do
        local entry = lines[index]
        if y >= room or width < 40 then
            break
        end
        used = used + 1
        local bubble = self.bubbles[used]
        if not bubble then
            bubble = CreateFrame("Frame", nil, self.talk)
            bubble.fill = Theme.rectangle(bubble, colors.surface)
            bubble.fill:SetAllPoints()
            bubble.mark = Theme.rectangle(bubble, colors.gold, "ARTWORK")
            bubble.mark:SetWidth(3)
            bubble.text = Theme.text(bubble, "meta", colors.text)
            bubble.text:SetWordWrap(true)
            bubble.text:SetPoint("TOPLEFT", 10, -6)
            self.bubbles[used] = bubble
        end
        local size = math.floor(width * 0.82)
        bubble.text:SetWidth(size - 20)
        Theme.setText(bubble.text, Widgets.display(entry.text))
        local height = math.max(14, bubble.text:GetStringHeight() or 14) + 12
        bubble:SetSize(size, height)
        bubble:ClearAllPoints()
        bubble:SetPoint(entry.own and "BOTTOMRIGHT" or "BOTTOMLEFT", 0, y)
        Theme.shape(bubble.fill, entry.own and "left" or "right")
        bubble.fill:SetColorTexture(unpack(entry.own and Theme.chipStyles.gold[1] or colors.surface))
        bubble.mark:ClearAllPoints()
        bubble.mark:SetPoint(entry.own and "TOPRIGHT" or "TOPLEFT")
        bubble.mark:SetPoint(entry.own and "BOTTOMRIGHT" or "BOTTOMLEFT")
        bubble.mark:SetColorTexture(unpack(entry.own and colors.gold or Theme.classColor(self.chat.classID)))
        bubble:Show()
        y = y + height + 6
    end
    for index = used + 1, #self.bubbles do
        self.bubbles[index]:Hide()
    end
end

function View:drawChats()
    local chats = self.service.chats
    local talking = #chats > 0
    if talking and not self.chat then
        self.chat = chats[1]
    end
    if self.chat then
        self.service:seen(self.chat)
    end
    self.chatNotice:say(not talking and L.outsideNoMessages or nil, L.outsideNoMessagesHint)
    self.chatList.scroll:SetShown(talking)
    self.input:SetShown(talking)
    self.send:SetShown(talking)
    self.talk:SetShown(talking)
    if not talking then
        return
    end
    -- Most of the room is for the words.
    local room = self.chatPane:GetHeight() or 0
    local shown = math.max(1, math.min(#chats, 3, math.floor((room - 120) / chatRow)))
    self.chatList.scroll:SetPoint("BOTTOMRIGHT", self.chatPane, "TOPRIGHT", -20, -36 - shown * chatRow)
    self.chatList:set(chats)
    self.talk:SetPoint("TOPLEFT", 0, -36 - shown * chatRow - 4)
    self.talk:SetPoint("BOTTOMRIGHT", 0, compact + 8)
    self:drawTalk()
end
