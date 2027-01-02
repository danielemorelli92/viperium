local _, addon = ...
-- The page of one search: who it is from, the places of the group or who wants
-- to join, what the author wants to do and what the player finds there.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Catalog, Parts = addon.SignalModel, addon.NameCatalog, addon.GroupParts
local View = addon.GroupsView
local ui = View.ui
local label, fit, kindIcons = ui.label, ui.fit, ui.kindIcons
local colors, compact = Theme.colors, Theme.sizes.compactButton
local detailBanner = 108

function View:buildDetails()
    local pane = CreateFrame("Frame", nil, self.pane)
    pane:SetAllPoints()
    self.details = pane
    self.detailBack = Theme.pageBack(pane, L.calendarBack, function()
        self:open()
    end, 34)
    self.detailBack:SetPoint("TOPLEFT", 0, 0)
    local band = Parts.band(pane, self.core)
    band:SetPoint("TOPLEFT", 0, -34)
    band:SetPoint("TOPRIGHT", 0, -34)
    band:SetHeight(detailBanner)
    self.detailBand = band
    Theme.roundLine(band.top, colors.frame)
    self.detailKindIcon = Theme.icon(band.top, "groups", 16, colors.goldTitle)
    self.detailKindIcon:SetPoint("TOPLEFT", 16, -14)
    self.detailKind = label(band.top, 38, -15, colors.goldTitle, "meta")
    self.detailTitle = label(band.top, 16, -36, colors.goldBright, "page")
    self.detailTitle:SetPoint("RIGHT", -16, 0)
    self.detailTitle:SetWordWrap(false)
    self.detailAuthor = label(band.top, 16, -72, colors.secondary)
    self.detailAuthor:SetWordWrap(false)
    self.detailTiming = Theme.text(band.top, "body", colors.successText)
    self.detailTiming:SetPoint("TOPRIGHT", -16, -15)

    local scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -(34 + detailBanner + Theme.sizes.gap))
    scroll:SetPoint("BOTTOMRIGHT", -20, 4)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.scroll, self.detailContent = scroll, content

    local group = Theme.panel(content, L.groupsComposition)
    self.groupPanel = group
    self.places, self.others = {}, {}
    local function personRow()
        local row = Parts.personRow(group.body, self.core, function(status)
            self.message = status
            self:refresh()
        end)
        row:Hide()
        return row
    end
    for index = 1, #Parts.places do
        self.places[index] = personRow()
    end
    self.personRow = personRow
    self.othersTitle = Theme.text(group.body, "meta", colors.goldTitle)
    self.roleTitle = Theme.text(group.body, "meta", colors.goldTitle)
    self.roleTitle:SetText(L.signalOfferedRoles)
    self.roleChoice = Parts.roleChoice(group.body, 32, function(mask)
        self.service:chooseRoles(mask)
        if self.interested then
            self.message = self.service:setInterest(self.key, true, mask)
        end
        self:refresh()
    end)
    self.needsPanel = Theme.panel(content, L.groupsForYou)
    self.needsBlock = Parts.needsBlock(self.needsPanel.body)
    self.needsBlock:SetPoint("TOPLEFT")
    self.needsBlock:SetPoint("TOPRIGHT")
    self.wantsPanel = Theme.panel(content, L.groupsAuthorWants)
    self.wants = {}

    self.contact = Theme.actionButton(band.top, "secondary", "", 220, function()
        Parts.whisper(self.core, self.author, nil, self.about)
    end, compact)
    self.withdraw = Theme.actionButton(band.top, "red", L.signalWithdraw, 170, function()
        local status, listing
        if self.moderating then
            status = self.service:moderate(self.key)
        else
            status, listing = self.core.outside:stop(self.key)
        end
        if status == "signalWithdrawn" or status == "signalModerated" then
            self:open()
        end
        self.message = listing or status
        self:refresh()
    end, compact)
    self.interest = Theme.actionButton(band.top, "primary", L.signalInterested, 160, function()
        self.message = self.service:setInterest(self.key, not self.interested)
        self:refresh()
    end, compact)
end

-- One line of "Cosa vuole fare": a glyph, the text and a note at the right.
function View:wantLine(index)
    local row = self.wants[index]
    if not row then
        row = CreateFrame("Frame", nil, self.wantsPanel.body)
        row:SetHeight(22)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 22)
        row:SetPoint("TOPRIGHT", 0, -(index - 1) * 22)
        row.icon = Theme.icon(row, "quest", 14, colors.gold)
        row.icon:SetPoint("LEFT", 2, 0)
        row.note = Theme.text(row, "meta", colors.successText)
        row.note:SetPoint("RIGHT", 0, 0)
        row.text = Theme.text(row, "meta", colors.text)
        row.text:SetPoint("LEFT", 24, 0)
        row.text:SetPoint("RIGHT", row.note, "LEFT", -6, 0)
        row.text:SetWordWrap(false)
        self.wants[index] = row
    end
    return row
end

-- What the author wants to do and the conditions, as { icon, text, note }.
function View:wantRows(row, at)
    local rows = {}
    local function add(icon, text, note)
        rows[#rows + 1] = { icon = icon, text = text, note = note }
    end
    if row.kind == "dungeon" then
        add("activities", addon.DungeonDraftView.range(row.low, row.high))
        if row.xp then
            add("upgrades", L.groupsXpGoal)
        end
        if row.loot then
            add("treasury", L.groupsLootGoal)
        end
    elseif row.kind == "help" then
        if row.minimum > 0 then
            add("activities", L.signalHelpLevel:format(row.minimum))
        end
    elseif row.kind == "pvp" then
        add("activities", L.signalBracketDetail:format(row.low, row.high))
        if row.activity == Model.pvp.battleground and row.level >= 51 then
            add("tournaments", L.signalExtraAlterac)
        end
    else
        add("quest", #row.quests == 1 and L.signalActiveQuestOne or L.signalActiveQuests:format(#row.quests))
    end
    local own = row.owner == self.core.character
    local common = not own and self.service.needs:common(row, at) or {}
    for index, id in ipairs(row.quests) do
        local name = Catalog.questName(self.core.platform, id)
            or (row.questNames[index] and addon.GameNames.quest(id, row.questNames[index]))
        -- Quest companions list only what both have; the rest is a number.
        if name and (row.kind ~= "questing" or common[id]) then
            add("quest", name, common[id] and L.groupsCommon or nil)
        end
    end
    return rows
end

-- The people panel: the five places of a dungeon group, or who wants to join.
function View:drawPeople(row, own)
    local people = self.service:people(self.key)
    local y, others = 0, {}
    local function put(control, person, role, height)
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", 0, -y)
        control:SetPoint("TOPRIGHT", 0, -y)
        control:Show()
        if person then
            control:set(person, role, own)
        end
        y = y + (height or 28)
    end
    local dungeon = row.kind == "dungeon"
    Theme.setText(self.groupPanel.title, dungeon and L.groupsComposition or L.groupsWhoWants)
    if dungeon then
        local seats, unseated, free = Model.seat(people)
        local taken = { T = 0, H = 0, D = 0 }
        for index, role in ipairs(Parts.places) do
            taken[role] = taken[role] + 1
            local person, control = seats[role][taken[role]], self.places[index]
            put(control, person, role)
            if not person then
                control:vacant(role)
            end
        end
        others = unseated
        Theme.setText(self.groupPanel.count, row.copy and "" or Parts.missing(free))
    else
        for _, control in ipairs(self.places) do
            control:Hide()
        end
        for index = 2, #people do
            others[#others + 1] = people[index]
        end
        Theme.setText(self.groupPanel.count, "")
    end
    self.othersTitle:SetShown(dungeon and #others > 0 or not dungeon and #others == 0)
    if self.othersTitle:IsShown() then
        y = y + (dungeon and 6 or 0)
        self.othersTitle:SetPoint("TOPLEFT", 0, -y)
        self.othersTitle:SetTextColor(unpack(dungeon and colors.goldTitle or colors.muted))
        Theme.setText(self.othersTitle, dungeon and L.groupsOthers or L.groupsNobodyYet)
        y = y + 20
    end
    -- A row in use is never hidden, not even for a moment: a click on it would
    -- be lost.
    for index = 1, math.max(#others, #self.others) do
        self.others[index] = self.others[index] or self.personRow()
        if others[index] then
            put(self.others[index], others[index])
        else
            self.others[index]:Hide()
        end
    end
    local asks = dungeon and not own and not row.copy
    self.roleTitle:SetShown(asks)
    self.roleChoice:SetShown(asks)
    if asks then
        y = y + 8
        self.roleTitle:SetPoint("TOPLEFT", 0, -y)
        self.roleChoice:SetPoint("TOPLEFT", 0, -(y + 18))
        self.roleChoice:SetPoint("TOPRIGHT", 0, -(y + 18))
        self.roleChoice:set(self.service:myRoles())
        y = y + 18 + 32
    end
    return y
end

-- The panel "Cosa vuole fare" with what stops the player, if anything. Returns
-- the height of its lines.
function View:drawWants(row, at, warning)
    local lines = {}
    if row.copy then
        lines[1] = { icon = "help", text = L.signalCopyDetail }
    end
    for _, line in ipairs(self:wantRows(row, at)) do
        lines[#lines + 1] = line
    end
    if warning then
        lines[#lines + 1] =
            { icon = "help", text = Widgets.display((warning:gsub("\n", " "))), warning = true }
    end
    -- Lines follow each other, as a long one takes more room.
    local y = 0
    for index = 1, math.max(#lines, #self.wants) do
        local line, control = lines[index], self:wantLine(index)
        control:SetShown(line ~= nil)
        if line then
            Theme.setIcon(control.icon, line.icon, line.warning and colors.goldTitle or colors.gold)
            Theme.setText(control.note, line.note or "")
            control.text:SetTextColor(unpack(line.warning and colors.goldTitle or colors.text))
            local long = line.warning or line.text == L.signalCopyDetail
            control.text:SetWordWrap(long and true or false)
            Theme.setText(control.text, line.warning and line.text or Widgets.display(line.text))
            control:SetHeight(long and 52 or 22)
            control:SetPoint("TOPLEFT", 0, -y)
            control:SetPoint("TOPRIGHT", 0, -y)
            y = y + control:GetHeight()
        end
    end
    return y
end

-- The buttons beside who searches: what this player can do with the search.
function View:drawActions(row, own, joinable, reason)
    local member = self.core.roster.members[row.owner]
    local interested = self.interested
    self.author, self.about = { guid = row.owner }, Parts.about(self.core, row)
    self.moderating = not own and not row.copy and self.service:canModerate(self.core.character)
    local canJoin = joinable and not row.copy and not own
    local refusal = not own and self:refusal(row, reason) or nil
    local x = 16
    local function button(control, shown, caption, kind)
        control:SetShown(shown)
        if shown then
            Theme.styleButton(control, kind)
            Theme.setText(control.label, caption)
            control:SetText(caption)
            fit(control, 110)
            control:ClearAllPoints()
            control:SetPoint("BOTTOMRIGHT", -x, 14)
            x = x + control:GetWidth() + 8
        end
    end
    button(
        self.interest,
        canJoin,
        interested and L.signalInterestCancel or L.signalInterested,
        interested and "secondary" or "primary"
    )
    Theme.allow(self.interest, interested or not refusal, refusal)
    local canChat = not own and Parts.canWhisper(self.core) and member.target ~= nil
    button(self.contact, canChat, L.groupsWhisper, canJoin and "secondary" or "primary")
    Theme.allow(self.contact, not refusal, refusal)
    button(
        self.withdraw,
        own or self.moderating,
        self.moderating and L.signalModerate or L.signalWithdraw,
        "red"
    )
    self.detailAuthor:SetPoint("RIGHT", -x - 4, 0)
end

function View:refreshDetails(row, at)
    local own = row.owner == self.core.character
    local category = Model.category(row)
    local context = row.kind == "questing" and self.service:questContext(at) or { quests = {} }
    local reason = not own and Model.relevance(row, self.service:level(), context) or nil
    local title = Widgets.display(self.service:label(row))
    Theme.setTrail(self.detailBack, title)
    self.detailBand:show(self.key, Parts.subject(self.core, row))
    Theme.setIcon(self.detailKindIcon, kindIcons[category], colors.goldTitle)
    Theme.setText(self.detailKind, own and L.signalOwn or L.signalKinds[category])
    Theme.setText(self.detailTitle, title)
    Theme.setText(self.detailAuthor, Parts.author(self.core.roster.members[row.owner], own))
    Theme.setText(self.detailTiming, Parts.waiting(self.service, row, at))
    self.interested = select(2, self.service:interestRoster(self.key))

    -- Two columns on a wide page, one under the other on a narrow one.
    local width = math.max(1, self.scroll:GetWidth() or 1)
    if width <= 1 then
        width = math.max(1, self.frame:GetWidth() - Theme.sizes.contentLeft - 60)
    end
    local gap, chrome = Theme.sizes.gap, Theme.sizes.panelHeader + 2 * Theme.sizes.panelPadding
    local wide = width >= 600
    local size = wide and math.floor((width - gap) / 2) or width
    local joinable = Model.joinable(row)
    local left, right = 0, 0
    local function place(panel, height, column)
        local top = wide and column == 2 and right or left
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT", wide and column == 2 and size + gap or 0, -top)
        panel:SetSize(size, height + chrome)
        top = top + height + chrome + gap
        if wide and column == 2 then
            right = top
        else
            left = top
        end
    end
    self.groupPanel:SetShown(joinable)
    if joinable then
        self.groupPanel:SetWidth(size)
        place(self.groupPanel, self:drawPeople(row, own), 1)
    end
    local warning = self:warning({ row = row, reason = reason })
    local needsShown = not warning and (category == "dungeon" or category == "help") and not own
    self.needsPanel:SetShown(needsShown or false)
    if needsShown then
        self.needsPanel:SetWidth(size)
        place(self.needsPanel, self.needsBlock:set(self.service.needs:of(row, at), 5), 2)
    end
    local height = self:drawWants(row, at, warning)
    self.wantsPanel:SetWidth(size)
    Theme.setText(self.wantsPanel.title, own and L.groupsYouWant or L.groupsAuthorWants)
    place(self.wantsPanel, height, joinable and right < left and 2 or 1)
    local contentHeight = math.max(1, math.max(left, right) - gap)
    self.detailContent:SetSize(width, contentHeight)
    local bar = self.scroll.ScrollBar
    if type(bar) == "table" and type(bar.SetShown) == "function" then
        bar:SetShown(contentHeight > (self.scroll:GetHeight() or 0) + 1)
    end
    self:drawActions(row, own, joinable, reason)
end
