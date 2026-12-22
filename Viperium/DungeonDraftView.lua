local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Reader = addon.SignalModel, addon.SignalReader
local Draft = {}
Draft.__index = Draft
addon.DungeonDraftView = Draft

local colors = Theme.colors
local roleAtlas = { T = "tank", H = "heal", D = "dps" }
local rowHeight = 24

local function label(parent, caption, x, y, color, style)
    local text = Theme.text(parent, style or "body", color)
    text:SetPoint("TOPLEFT", x, y)
    text:SetText(caption)
    return text
end

local function tooltip(control, caption)
    control:SetScript("OnEnter", function(anchor)
        local text = caption()
        if text then
            GameTooltip:SetOwner(anchor, "ANCHOR_TOP")
            GameTooltip:SetText(text, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    control:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

function Draft.range(low, high)
    if low > 0 and high < 100 then
        return L.signalDungeonRange:format(low, high)
    elseif low > 0 then
        return L.signalDungeonLowRange:format(low)
    elseif high < 100 then
        return L.signalDungeonHighRange:format(high)
    end
    return L.signalDungeonNoRange
end

local function rowRange(activity)
    local low, high = activity.low, activity.high
    if low > 0 and high < 100 then
        return low == high and L.signalLevelValue:format(low) or L.signalLevelRange:format(low, high)
    end
    if low > 0 or high < 100 then
        return Draft.range(low, high)
    end
    return L.signalDungeonNoRangeShort
end

function Draft.new(view, form)
    local pane = CreateFrame("Frame", nil, form)
    pane:SetPoint("TOPLEFT", 0, -48)
    pane:SetPoint("BOTTOMRIGHT", 0, 79)
    local self = setmetatable({ pane = pane, view = view, rows = {}, viewport = 96, offset = 0 }, Draft)
    self:buildRoles()
    self:buildCatalogue()
    self:buildGoals()
    return self
end

function Draft:buildRoles()
    local pane = self.pane
    label(pane, L.signalOfferedRoles:upper(), 0, -11, colors.muted, "label")
    local strip = CreateFrame("Frame", nil, pane)
    strip:SetPoint("TOPLEFT", 77, 0)
    strip:SetPoint("TOPRIGHT")
    strip:SetHeight(34)
    self.roles = {}
    for index, role in ipairs(Model.roles) do
        local caption = L.calendarRoles[role.name]
        local control = Theme.surface(strip, function()
            local input = self.input
            local selected = Model.hasRole(input.roles, role.bit)
            input.roles = input.roles + (selected and -role.bit or role.bit)
            self:drawOptions()
        end)
        control:SetHeight(34)
        control.lip:Hide()
        control.edge:Hide()
        control.edges = Theme.outline(control, colors.panelEdge)
        local icon = control:CreateTexture(nil, "ARTWORK")
        icon:SetAtlas("groupfinder-icon-role-large-" .. roleAtlas[role.name], false)
        icon:SetSize(23, 23)
        icon:SetPoint("LEFT", 8, 0)
        control.label = Theme.text(control, "body")
        control.label:SetPoint("LEFT", icon, "RIGHT", 6, 0)
        control.label:SetPoint("RIGHT", -5, 0)
        control.label:SetWordWrap(false)
        control:SetFontString(control.label)
        control:SetText(caption)
        control.icon = icon
        local mark = Theme.rectangle(control, colors.gold, "ARTWORK")
        mark:SetPoint("TOPLEFT")
        mark:SetPoint("BOTTOMLEFT")
        mark:SetWidth(2)
        control.mark = mark
        self.roles[index] = control
    end
    local function arrange(_, width)
        if width <= 12 then
            return
        end
        local size = (width - 12) / #self.roles
        for index, control in ipairs(self.roles) do
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", (index - 1) * (size + 6), 0)
            control:SetWidth(size)
        end
    end
    strip:SetScript("OnSizeChanged", arrange)
    local width = strip:GetWidth()
    arrange(strip, width and width > 12 and width or 380)
end

function Draft:buildCatalogue()
    local shell = CreateFrame("Frame", nil, self.pane)
    shell:SetPoint("TOPLEFT", 0, -42)
    shell:SetPoint("BOTTOMRIGHT", 0, 34)
    Theme.rectangle(shell, colors.surface):SetAllPoints()
    Theme.outline(shell, colors.panelEdge)
    local header = Theme.rectangle(shell, colors.panelHeader, "BORDER")
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(27)
    local headerLine = Theme.rectangle(shell, colors.frame, "ARTWORK")
    headerLine:SetPoint("TOPLEFT", header, "BOTTOMLEFT")
    headerLine:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT")
    headerLine:SetHeight(1)
    label(shell, L.signalKinds.dungeon, 10, -7, colors.goldTitle, "panel")
    self.filter = Widgets.checkbox(shell, L.signalDungeonAllLevels, 92, function(checked)
        self.input.allDungeons = checked
        self:refresh(self.input)
    end)
    self.filter:SetPoint("TOPRIGHT", -102, -2)
    self.empty = label(shell, "", 10, -41, colors.muted)
    self.empty:SetPoint("TOPRIGHT", -10, -41)

    local scroll = CreateFrame("ScrollFrame", nil, shell, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 3, -28)
    scroll:SetPoint("BOTTOMRIGHT", -25, 3)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.scroll, self.content = scroll, content
    local function arrange(_, width, height)
        if width > 0 and height > 0 then
            self.viewport = height
            content:SetWidth(width)
            self:drawRows()
        end
    end
    scroll:HookScript("OnSizeChanged", arrange)
    arrange(scroll, scroll:GetWidth() or 0, scroll:GetHeight() or 0)
    scroll:HookScript("OnVerticalScroll", function(_, offset)
        self.offset = offset
        self:drawRows()
    end)
end

function Draft.select(view, activity)
    local input = view.input
    input.activity = activity.id
    input.quests, input.questNames = Reader.dungeonQuests(view.core.platform, activity)
    view.message = nil
end

function Draft:row()
    local control = Theme.surface(self.content, function(button)
        local activity = button.activity
        if activity and self.input.activity ~= activity.id then
            Draft.select(self.view, activity)
            self.view:refresh()
        end
    end)
    control:SetHeight(rowHeight - 1)
    control.label = label(control, "", 11, -5)
    control.label:SetPoint("TOPRIGHT", -165, -5)
    control.label:SetWordWrap(false)
    control.lip:Hide()
    control.edge:SetColorTexture(unpack(colors.divider))
    control.range = Theme.text(control, "meta", colors.muted)
    control.range:SetPoint("TOPRIGHT", -9, -6)
    control.range:SetPoint("TOPLEFT", control.label, "TOPRIGHT", 5, -1)
    control.range:SetJustifyH("RIGHT")
    control.range:SetWordWrap(false)
    local mark = Theme.rectangle(control, colors.gold, "ARTWORK")
    mark:SetPoint("TOPLEFT", 0, -2)
    mark:SetPoint("BOTTOMLEFT", 0, 2)
    mark:SetWidth(3)
    control.mark = mark
    return control
end

function Draft:buildGoals()
    local pane = self.pane
    local heading = Theme.text(pane, "label", colors.muted)
    heading:SetPoint("BOTTOMLEFT", 0, 7)
    heading:SetText(L.signalGoals:upper())
    self.xp = Widgets.checkbox(pane, L.signalXp, 76, function(checked)
        self.input.xp = checked
    end)
    self.xp:SetPoint("BOTTOMLEFT", 73, 1)
    self.loot = Widgets.checkbox(pane, L.signalLoot, 63, function(checked)
        self.input.loot = checked
    end)
    self.loot:SetPoint("BOTTOMLEFT", 181, 1)
    self.quests = Theme.actionButton(pane, "secondary", L.signalChooseQuest, 160, function()
        self.view:pickQuests()
    end, 28)
    self.quests:SetPoint("BOTTOMRIGHT", -36, 0)
    tooltip(self.quests, function()
        local names = {}
        for _, id in ipairs(self.input.quests) do
            names[#names + 1] = Widgets.display(self.input.questNames[id])
        end
        return #names > 0 and table.concat(names, "\n") or nil
    end)
    self.clear = Theme.actionButton(pane, "secondary", "×", 30, function()
        self.input.quests, self.input.questNames = {}, {}
        self:drawOptions()
    end, 28)
    self.clear:SetPoint("BOTTOMRIGHT")
    tooltip(self.clear, function()
        return L.signalClearQuests
    end)
end

function Draft:drawRows()
    local activities = self.activities
    if not activities or not self.input then
        return
    end
    self.drawnActivity = self.input.activity
    local first = math.floor(self.offset / rowHeight) + 1
    local count = math.min(#activities, math.ceil(self.viewport / rowHeight) + 1)
    for index = 1, count do
        self.rows[index] = self.rows[index] or self:row()
    end
    for index, control in ipairs(self.rows) do
        local position = first + index - 1
        local activity = index <= count and activities[position] or nil
        control.activity = activity
        control:SetShown(activity ~= nil)
        if activity then
            if position ~= control.position then
                Widgets.span(control, self.content, 0, -(position - 1) * rowHeight, 0)
                control.position = position
            end
            local selected = self.input.activity == activity.id
            control.fill:SetColorTexture(unpack(selected and colors.selected or { 0, 0, 0, 0 }))
            control.label:SetTextColor(unpack(selected and colors.selectedText or colors.text))
            control.mark:SetShown(selected)
            Theme.setText(control.label, Widgets.display(activity.name))
            Theme.setText(control.range, rowRange(activity))
        end
    end
end

function Draft:drawOptions()
    local input = self.input
    for index, role in ipairs(Model.roles) do
        local control = self.roles[index]
        local selected = Model.hasRole(input.roles, role.bit)
        control.fill:SetColorTexture(unpack(selected and colors.selected or colors.surface))
        Theme.setOutline(control.edges, selected and colors.selectedEdge or colors.panelEdge)
        control.label:SetTextColor(unpack(selected and colors.selectedText or colors.muted))
        control.icon:SetAlpha(selected and 1 or 0.65)
        control.mark:SetShown(selected)
    end
    local quests = #input.quests
    self.drawnQuestCount = quests
    Theme.setText(self.quests, quests > 0 and L.signalQuestCount:format(quests) or L.signalChooseQuest)
    self.clear:SetShown(quests > 0)
    self.xp:SetChecked(input.xp == true)
    self.loot:SetChecked(input.loot == true)
    self.filter:SetChecked(input.allDungeons == true)
end

function Draft:refresh(input)
    local view = self.view
    local level, all = view.service:level(), input.allDungeons == true
    local at = view.core.platform:serverTime()
    local changed = self.input ~= input
        or self.level ~= level
        or self.all ~= all
        or (self.retry and at and at >= self.retry)
    if changed then
        self.input, self.level, self.all = input, level, all
        local activities = Reader.dungeons(view.core.platform, level, all)
        self.activities = activities or {}
        self.retry = not activities and at and at + 3 or nil
        local exists
        for _, activity in ipairs(self.activities) do
            if activity.id == input.activity then
                exists = true
                break
            end
        end
        if activities and input.activity and not exists then
            input.activity, input.quests, input.questNames = nil, {}, {}
        end
        self.offset = 0
        self.content:SetHeight(math.max(1, #self.activities * rowHeight))
        self.scroll:SetVerticalScroll(0)
        Theme.setText(
            self.empty,
            not activities and L.groupActivitiesUnavailable
                or #activities == 0 and (all and L.groupDungeonsEmpty or L.signalDungeonNoMatch)
                or ""
        )
    end
    if changed or self.drawnQuestCount ~= #input.quests then
        self:drawOptions()
    end
    if changed or self.drawnActivity ~= input.activity then
        self:drawRows()
    end
end
