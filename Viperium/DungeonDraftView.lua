local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Reader, Parts = addon.SignalModel, addon.SignalReader, addon.GroupParts
local Draft = {}
Draft.__index = Draft
addon.DungeonDraftView = Draft

local colors = Theme.colors
-- The dungeon list of the search form, with the picture of each dungeon and
-- what the player finds there, then the role and the goals.
local rowHeight, listRows = 46, 2
local optionsHeight = 120
Draft.rowHeight = rowHeight
Draft.height = 30 + math.floor(rowHeight * listRows) + optionsHeight

local function label(parent, caption, x, y, color, style)
    local text = Theme.text(parent, style or "body", color)
    text:SetPoint("TOPLEFT", x, y)
    text:SetText(caption)
    return text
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

--- The height that shows every dungeon of the list, at least the two rows of a
--- short window.
function Draft:fullHeight()
    local rows = math.max(listRows, #(self.activities or {}))
    return Draft.height + (rows - listRows) * rowHeight + 2
end

function Draft.new(view, form)
    local pane = CreateFrame("Frame", nil, form)
    pane:SetAllPoints()
    local self = setmetatable({ pane = pane, view = view, rows = {}, viewport = 96, offset = 0 }, Draft)
    self:buildCatalogue()
    self:buildOptions()
    return self
end

function Draft:buildCatalogue()
    local caption = Theme.caption(self.pane, L.groupsWhichDungeon)
    caption:SetPoint("TOPLEFT", 0, -6)
    self.filter = Widgets.checkbox(self.pane, L.signalDungeonAllLevels, 104, function(checked)
        self.input.allDungeons = checked
        self:refresh(self.input)
    end)
    self.filter:SetPoint("TOPRIGHT", -108, 0)
    local shell = CreateFrame("Frame", nil, self.pane)
    shell:SetPoint("TOPLEFT", 0, -28)
    shell:SetPoint("BOTTOMRIGHT", 0, optionsHeight)
    Theme.rectangle(shell, colors.content):SetAllPoints()
    Theme.outline(shell, colors.panelEdge)
    self.empty = label(shell, "", 10, -14, colors.muted)
    self.empty:SetPoint("TOPRIGHT", -10, -14)

    local scroll = CreateFrame("ScrollFrame", nil, shell, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 1, -1)
    scroll:SetPoint("BOTTOMRIGHT", -21, 1)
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

--- Chooses a dungeon for the draft: the journal quests of that dungeon and
--- the goals that make sense for this character come already selected.
function Draft.select(view, activity)
    local input, level = view.input, view.service:level()
    input.activity = activity.id
    input.quests, input.questNames = Reader.dungeonQuests(view.core.platform, activity)
    local at = view.core.platform:serverTime()
    local needs = at and view.service.needs:dungeon(activity, at)
    input.xp = Model.level(level) and level < 60 and level >= activity.low and level <= activity.high
    input.loot = needs ~= nil and #needs.items > 0
    if not input.xp and not input.loot and #input.quests == 0 then
        input.loot = true
    end
    view.message = nil
end

function Draft:row()
    local control = CreateFrame("Button", nil, self.content)
    control:SetScript("OnClick", function(button)
        local activity = button.activity
        if activity and self.input.activity ~= activity.id then
            Draft.select(self.view, activity)
            self.view:refresh()
        end
    end)
    control:SetHeight(rowHeight)
    control.band = Parts.band(control, self.view.core)
    control.band:SetPoint("TOPLEFT", 0, 0)
    control.band:SetPoint("BOTTOMRIGHT", 0, 1)
    local top = control.band.top
    control.shade = Theme.rectangle(top, colors.selected, "BACKGROUND")
    control.shade:SetAllPoints()
    control.shade:SetAlpha(0.55)
    control.label = label(top, "", 14, -7, colors.text)
    control.label:SetPoint("TOPRIGHT", -124, -7)
    control.label:SetWordWrap(false)
    control.needs = label(top, "", 14, -26, colors.successText, "meta")
    control.needs:SetPoint("TOPRIGHT", -10, -26)
    control.needs:SetWordWrap(false)
    control.range = Theme.text(top, "meta", colors.railText)
    control.range:SetPoint("TOPRIGHT", -10, -9)
    control.range:SetWordWrap(false)
    control.hover = Theme.rectangle(top, colors.hover, "ARTWORK")
    control.hover:SetAllPoints()
    control.hover:Hide()
    control:SetScript("OnEnter", function()
        control.hover:Show()
    end)
    control:SetScript("OnLeave", function()
        control.hover:Hide()
    end)
    -- Who in the guild looks for pieces of that dungeon.
    Theme.hint(control, function()
        if #(control.seekers or {}) > 0 then
            return L.wish.seekers, addon.WishParts.seekerLines(self.view.core, control.seekers)
        end
    end)
    control.edges = Theme.outline(top, colors.goldTitle)
    local mark = Theme.rectangle(top, colors.goldTitle, "ARTWORK")
    mark:SetPoint("TOPLEFT")
    mark:SetPoint("BOTTOMLEFT")
    mark:SetWidth(4)
    control.mark = mark
    return control
end

function Draft:buildOptions()
    local pane = CreateFrame("Frame", nil, self.pane)
    pane:SetPoint("BOTTOMLEFT", 0, 0)
    pane:SetPoint("BOTTOMRIGHT", 0, 0)
    pane:SetHeight(optionsHeight - 10)
    local caption = Theme.caption(pane, L.signalOfferedRoles)
    caption:SetPoint("TOPLEFT", 0, 0)
    self.roles = Parts.roleChoice(pane, 32, function(mask)
        self.input.roles = mask
        self.view.service:chooseRoles(mask)
        self.view:refresh()
        self:drawOptions()
    end)
    self.roles:SetPoint("TOPLEFT", 0, -17)
    self.roles:SetPoint("TOPRIGHT", 0, -17)
    local goals = Theme.caption(pane, L.signalGoals)
    goals:SetPoint("TOPLEFT", 0, -61)
    self.xp = Widgets.checkbox(pane, L.signalXp, 84, function(checked)
        self.input.xp = checked
        self.view:refresh()
    end)
    self.xp:SetPoint("TOPLEFT", 0, -80)
    self.loot = Widgets.checkbox(pane, L.signalLoot, 70, function(checked)
        self.input.loot = checked
        self.view:refresh()
    end)
    self.loot:SetPoint("TOPLEFT", 118, -80)
    self.quests = Theme.actionButton(pane, "secondary", L.signalChooseQuest, 160, function()
        self.view:pickQuests()
    end, 28)
    self.quests:SetPoint("TOPRIGHT", -36, -78)
    Theme.hint(self.quests, function()
        local names = {}
        for _, id in ipairs(self.input.quests) do
            names[#names + 1] = Widgets.display(self.input.questNames[id])
        end
        return #names > 0 and table.concat(names, "\n") or nil
    end)
    self.clear = Theme.actionButton(pane, "secondary", "×", 30, function()
        self.input.quests, self.input.questNames = {}, {}
        self.view:refresh()
    end, 28)
    self.clear:SetPoint("TOPRIGHT", 0, -78)
    Theme.hint(self.clear, L.signalClearQuests)
end

function Draft:drawRows()
    local activities = self.activities
    if not activities or not self.input then
        return
    end
    local view = self.view
    local at = view.core.platform:serverTime()
    self.drawnActivity, self.drawnAt = self.input.activity, at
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
            local key = self.keys[activity.id]
            control.band:show(activity.id, key and addon.Art.dungeonSubject(key) or { icon = "dungeon" })
            control.label:SetTextColor(unpack(selected and colors.goldBright or colors.text))
            control.mark:SetShown(selected)
            control.shade:SetShown(selected)
            Theme.showOutline(control.edges, selected)
            Theme.setText(control.label, Widgets.display(activity.name))
            Theme.setText(control.range, rowRange(activity))
            local needs = at and view.service.needs:dungeon(activity, at)
            local wishes = view.core.wishes
            control.seekers = key and wishes and wishes:seekersIn(key) or {}
            local seeking = #control.seekers > 0 and addon.WishParts.seeking(#control.seekers) or nil
            local line = needs and Parts.needsLine(needs) or ""
            Theme.setText(
                control.needs,
                seeking and line ~= "" and line .. " · " .. seeking or seeking or line
            )
        end
    end
end

function Draft:drawOptions()
    local input = self.input
    self.roles:set(input.roles)
    local quests = #input.quests
    self.drawnQuestCount = quests
    Theme.setText(self.quests, quests > 0 and L.signalQuestCount:format(quests) or L.signalChooseQuest)
    Theme.allow(self.quests, input.activity ~= nil, L.why.dungeon)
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
        self.keys = addon.DungeonCatalogue.forActivities(view.core.platform, self.activities)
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
    if changed or self.drawnQuestCount ~= #input.quests or self.drawnActivity ~= input.activity then
        self:drawOptions()
    end
    -- What the player needs is still being read in the first seconds.
    if changed or self.drawnActivity ~= input.activity or (at and at >= (self.drawnAt or 0) + 2) then
        self:drawRows()
    end
end
