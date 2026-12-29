local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Parts, Quests, Model = addon.GroupParts, addon.GroupQuests, addon.SignalModel

-- The quest choice of a group search, over the form: one list that scrolls,
-- in the sections of GroupQuests. For a dungeon every row is a check box and
-- the quests still to pick up are only shown; for a request for help a click
-- chooses the quest and closes.
local View = {}
View.__index = View
addon.GroupQuestsView = View

local colors = Theme.colors
local BAND, SEARCH, FOOTER, ROW, CAPTION = 56, 34, 34, 42, 30

function View.new(parent, core, onChange)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints(parent)
    pane:SetFrameStrata("FULLSCREEN_DIALOG")
    pane:EnableMouse(true)
    Theme.rectangle(pane, colors.content):SetAllPoints()
    Theme.outline(pane, colors.panelEdge)
    local self =
        setmetatable({ pane = pane, core = core, onChange = onChange, captions = {}, rows = {} }, View)
    local band = Parts.band(pane, core, 0.25)
    band:SetPoint("TOPLEFT")
    band:SetPoint("TOPRIGHT")
    band:SetHeight(BAND)
    self.band = band
    self.caption = Theme.text(band.top, "meta", colors.goldTitle)
    self.caption:SetPoint("TOPLEFT", 14, -9)
    self.title = Theme.text(band.top, "panel", colors.goldBright)
    self.title:SetPoint("TOPLEFT", 14, -27)
    self.title:SetPoint("RIGHT", -110, 0)
    self.title:SetWordWrap(false)
    local back = Theme.actionButton(band.top, "secondary", L.calendarBack, 88, function()
        self:close()
    end, 28)
    back:SetPoint("RIGHT", -12, 0)
    self.back = back

    self.search = Theme.textField(pane, 200, "", 160)
    self.search:SetHeight(SEARCH - 4)
    self.search:SetPoint("TOPLEFT", 12, -(BAND + 10))
    self.search:SetPoint("TOPRIGHT", -12, -(BAND + 10))
    self.search:SetScript("OnEscapePressed", function()
        self:close()
    end)

    local shell = CreateFrame("Frame", nil, pane)
    shell:SetPoint("TOPLEFT", 11, -(BAND + 10 + SEARCH + 4))
    shell:SetPoint("BOTTOMRIGHT", -11, FOOTER + 18)
    self.shell = shell
    self.scroll = Widgets.scrollFrame(shell)
    self.content = self.scroll.content
    self.notice = addon.PageParts.notice(shell, "quest")

    self.count = Theme.text(pane, "meta", colors.secondary)
    self.count:SetPoint("BOTTOMLEFT", 14, 21)
    self.done = Theme.actionButton(pane, "primary", L.groupQuestsDone, 120, function()
        self:close()
    end, FOOTER)
    self.done:SetPoint("BOTTOMRIGHT", -12, 10)
    self.clear = Theme.actionButton(pane, "secondary", L.signalClearQuests, 130, function()
        self.input.quests, self.input.questNames = {}, {}
        self:changed()
    end, FOOTER)
    self.clear:SetPoint("RIGHT", self.done, "LEFT", -8, 0)
    self.count:SetPoint("RIGHT", self.clear, "LEFT", -8, 0)
    self.count:SetWordWrap(false)
    pane:Hide()
    -- Last: they draw with every control above.
    self.search:HookScript("OnTextChanged", function()
        if pane:IsShown() and self.input then
            self:refresh()
            self.scroll:SetVerticalScroll(0)
        end
    end)
    self.scroll:HookScript("OnSizeChanged", function(_, width)
        if (width or 0) > 0 then
            self.content:SetWidth(width)
        end
    end)
    return self
end

--- Opens the choice on a draft. `activity` is the dungeon, nil for a request
--- for help.
function View:open(input, activity)
    self.input, self.activity = input, activity
    self.band:show(
        activity and activity.id or "help",
        Parts.subject(self.core, {
            kind = activity and "dungeon" or "help",
            activity = activity and activity.id,
            activityName = activity and activity.name,
            quests = input.quests,
            zone = 0,
        })
    )
    Theme.setText(self.caption, activity and L.groupQuestsFor or L.signalKinds.help)
    Theme.setText(self.title, activity and Widgets.display(activity.name) or L.signalChooseHelp)
    Theme.setText(self.search.placeholder, activity and L.groupQuestsSearch or L.groupQuestsSearchHelp)
    self.search:SetText("")
    self.done:SetShown(activity ~= nil)
    self.back:SetShown(activity == nil)
    self.pane:Show()
    self.scroll:SetVerticalScroll(0)
    self:refresh()
end

function View:close()
    self.search:ClearFocus()
    self.pane:Hide()
end

function View:changed()
    self:refresh()
    self.onChange()
end

function View:toggle(quest)
    local input = self.input
    if quest.pickup then
        return
    elseif not self.activity then
        input.quests, input.questNames = { quest.id }, { [quest.id] = quest.name }
        self:close()
        self.onChange()
        return
    end
    if input.questNames[quest.id] then
        for index, id in ipairs(input.quests) do
            if id == quest.id then
                table.remove(input.quests, index)
                break
            end
        end
        input.questNames[quest.id] = nil
    elseif #input.quests < Model.maxSelected then
        input.quests[#input.quests + 1], input.questNames[quest.id] = quest.id, quest.name
    end
    self:changed()
end

function View:captionLine(index)
    local line = self.captions[index]
    if not line then
        line = Theme.text(self.content, "panel", colors.goldTitle)
        self.captions[index] = line
    end
    return line
end

function View:questRow(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = CreateFrame("Button", nil, self.content)
    row:SetHeight(ROW - 4)
    row.fill = Theme.rectangle(row, colors.surface)
    row.fill:SetAllPoints()
    row.edges = Theme.outline(row, colors.panelEdge)
    row.box = Theme.checkbox(row, 18)
    row.box:SetPoint("LEFT", 10, 0)
    -- The whole row is the button; the box only shows the state.
    row.box:EnableMouse(false)
    row.icon = Theme.icon(row, "quest", 18, colors.gold)
    row.icon:SetPoint("LEFT", 10, 0)
    row.label = Theme.text(row, "body", colors.text)
    row.label:SetPoint("TOPLEFT", 38, -4)
    row.label:SetPoint("RIGHT", -10, 0)
    row.label:SetWordWrap(false)
    row:SetFontString(row.label)
    row.note = Theme.text(row, "meta", colors.muted)
    row.note:SetPoint("BOTTOMLEFT", 38, 5)
    row.note:SetPoint("RIGHT", -10, 0)
    row.note:SetWordWrap(false)
    local hover = Theme.rectangle(row, colors.hover, "ARTWORK")
    hover:SetAllPoints()
    hover:Hide()
    row:SetScript("OnClick", function()
        self:toggle(row.quest)
    end)
    row:SetScript("OnEnter", function()
        hover:SetShown(not row.quest.pickup)
        Theme.showTooltip(row, Widgets.display(row.quest.name), { row.note:GetText() })
    end)
    row:SetScript("OnLeave", function()
        hover:Hide()
        Theme.hideTooltip()
    end)
    -- A quest still to take, or one too many, says its name and its note too.
    row:SetMotionScriptsWhileDisabled(true)
    self.rows[index] = row
    return row
end

function View:drawRow(row, quest)
    row.quest = quest
    local picked = self.input.questNames[quest.id] ~= nil
    local full = self.activity ~= nil and not picked and #self.input.quests >= Model.maxSelected
    local open = not quest.pickup and not full
    row:SetEnabled(open)
    row.box:SetShown(self.activity ~= nil and not quest.pickup)
    row.box:SetChecked(picked)
    row.icon:SetShown(self.activity == nil or quest.pickup == true)
    Theme.setIcon(row.icon, "quest", quest.pickup and colors.muted or colors.gold)
    row.fill:SetColorTexture(unpack(picked and colors.selected or colors.surface))
    row.fill:SetAlpha(quest.pickup and 0.4 or 1)
    Theme.setOutline(row.edges, picked and colors.selectedEdge or colors.panelEdge)
    row.label:SetTextColor(unpack(picked and colors.selectedText or open and colors.text or colors.secondary))
    Theme.setText(row, Widgets.display(quest.name))
    local note = Quests.note(self.core.platform, quest)
    Theme.setText(row.note, Widgets.display(note))
    row.label:SetPoint("TOPLEFT", 38, note == "" and -11 or -4)
    row.note:SetTextColor(unpack(quest.ready and colors.successText or colors.muted))
end

function View:refresh()
    local input, query = self.input, addon.trim(self.search:GetText() or "")
    local sections, issue
    if self.activity then
        sections, issue = Quests.dungeon(self.core, self.activity, query, input.questNames)
    else
        sections, issue = Quests.help(self.core, query)
    end
    sections = sections or {}
    local y, used = 0, 0
    for index, section in ipairs(sections) do
        local caption = self:captionLine(index)
        caption:ClearAllPoints()
        caption:SetPoint("TOPLEFT", 4, -(y + 8))
        caption:SetPoint("RIGHT", self.content, "RIGHT", -4, 0)
        Theme.setText(caption, section.title)
        caption:Show()
        y = y + CAPTION
        for _, quest in ipairs(section.rows) do
            used = used + 1
            local row = self:questRow(used)
            Widgets.span(row, self.content, 0, -y, 0)
            self:drawRow(row, quest)
            row:Show()
            y = y + ROW
        end
    end
    for index = #sections + 1, #self.captions do
        self.captions[index]:Hide()
    end
    for index = used + 1, #self.rows do
        self.rows[index]:Hide()
    end
    self.content:SetHeight(math.max(1, y))
    self.scroll:SetShown(used > 0)
    local bar = self.scroll.ScrollBar
    if type(bar) == "table" and type(bar.SetShown) == "function" then
        bar:SetShown(y > (self.scroll:GetHeight() or 0))
    end
    if used > 0 then
        self.notice:say(nil)
    elseif issue then
        self.notice:say(issue)
    elseif query ~= "" then
        self.notice:say(L.groupQuestsNotFound)
    elseif self.activity then
        self.notice:say(L.groupQuestsNone, L.groupQuestsNoneHint)
    else
        self.notice:say(L.groupNoActiveQuests)
    end
    local count = #input.quests
    self.clear:SetShown(self.activity ~= nil and count > 0)
    Theme.setText(
        self.count,
        not self.activity and L.groupQuestsPickOne
            or count >= Model.maxSelected and L.signalQuestLimit
            or L.groupQuestsCount:format(count, Model.maxSelected)
    )
end
