local _, addon = ...
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local Picker = {}
Picker.__index = Picker
addon.NamePicker = Picker

function Picker.dropdown(parent, caption, width, x, y, build)
    local control = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    control:SetPoint("TOPLEFT", x, y)
    control:SetSize(width, 24)
    control:SetDefaultText(caption)
    control:SetSelectionText(function()
        return control.selection or caption
    end)
    control:SetupMenu(build)
    return control
end

function Picker.caption(control, caption)
    if control.selection ~= caption then
        control.selection = caption
        control:SetDefaultText(caption)
        control:SetText(caption)
    end
end

function Picker.new(parent, detailRows)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints(parent)
    pane:SetFrameStrata("FULLSCREEN_DIALOG")
    pane:EnableMouse(true)
    local backdrop = Theme.rectangle(pane, Theme.colors.content)
    backdrop:SetAllPoints()
    local self = setmetatable({ pane = pane, rows = {} }, Picker)
    self.title = Theme.label(pane, "GameFontNormalLarge", Theme.colors.gold)
    self.title:SetPoint("TOPLEFT", 0, -4)
    local back = Widgets.button(pane, L.calendarBack, 90, function()
        self:close()
    end)
    back:SetPoint("TOPRIGHT", -4, 0)
    local input = CreateFrame("EditBox", nil, pane, "InputBoxTemplate")
    input:SetHeight(22)
    input:SetPoint("TOPLEFT", 5, -42)
    input:SetPoint("TOPRIGHT", -104, -42)
    input:SetAutoFocus(false)
    input:SetMaxLetters(160)
    input:SetScript("OnEnterPressed", function()
        self:run()
    end)
    input:SetScript("OnEscapePressed", function()
        self:close()
    end)
    self.search = input
    local find = Widgets.button(pane, L.pickerSearch, 91, function()
        self:run()
    end)
    find:SetPoint("TOPRIGHT", -4, -41)
    self.status = Theme.label(pane, "GameFontHighlight", Theme.colors.muted)
    self.status:SetPoint("TOPLEFT", 3, -75)
    self.status:SetPoint("TOPRIGHT", -4, -75)
    local rowCount, height = detailRows and 5 or 7, detailRows and 36 or 24
    for i = 1, rowCount do
        local row = Theme.button(pane, "", 300, height, function()
            local match = self.matches[(self.page - 1) * #self.rows + i]
            local choose = self.choose
            if choose then
                self:close()
                choose(match)
            end
        end)
        Widgets.span(row, pane, 0, -76 - (i - 1) * (height + 3), 4)
        Widgets.itemIcon(row, detailRows and 25 or 19, 5)
        if detailRows then
            row.label:SetPoint("BOTTOMRIGHT", -7, 15)
            row.sourceText = Theme.label(row, "GameFontHighlightSmall", Theme.colors.muted)
            row.sourceText:SetPoint("BOTTOMLEFT", 38, 4)
            row.sourceText:SetPoint("BOTTOMRIGHT", -7, 4)
            row.sourceText:SetWordWrap(false)
        end
        self.rows[i] = row
    end
    self.previous = Widgets.button(pane, L.membersPrevious, 95, function()
        self.page = self.page - 1
        self:refresh()
    end)
    local footer = -88 - rowCount * (height + 3)
    self.previous:SetPoint("TOPLEFT", 0, footer)
    self.next = Widgets.button(pane, L.membersNext, 95, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.next:SetPoint("TOPLEFT", 191, footer)
    self.pageText = Theme.label(pane, "GameFontHighlightSmall", Theme.colors.muted)
    self.pageText:SetPoint("TOPLEFT", 119, footer - 5)
    pane:Hide()
    return self
end

function Picker:open(title, search, choose, initial, empty, itemName)
    self.find, self.choose, self.empty, self.itemName = search, choose, empty, itemName
    self.title:SetText(title)
    self.search:SetText(initial or "")
    self.pane:Show()
    self:run()
    self.search:SetFocus()
end

function Picker:close()
    self.search:ClearFocus()
    self.pane:Hide()
end

function Picker:run()
    self.search:ClearFocus()
    self.query = addon.trim(self.search:GetText() or "")
    self.page = 1
    self:refreshMatches()
end

function Picker:refreshMatches()
    local matches, issue = self.find(self.query)
    self.matches, self.issue = matches or {}, issue
    self:refresh()
end

function Picker:refresh()
    self.pendingNames = false
    local pages = math.max(1, math.ceil(#self.matches / #self.rows))
    self.page = math.min(self.page, pages)
    self.previous:SetShown(pages > 1)
    self.next:SetShown(pages > 1)
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    self.pageText:SetText(pages > 1 and L.membersPage:format(self.page, pages) or "")
    self.status:SetText(#self.matches == 0 and (self.issue or self.empty or L.pickerEmpty) or "")
    for index, row in ipairs(self.rows) do
        local match = self.matches[(self.page - 1) * #self.rows + index]
        row:SetShown(match ~= nil)
        if match then
            Widgets.setItem(row, match.item and match.id, match.link)
            row.label:SetPoint("TOPLEFT", match.item and (row.sourceText and 38 or 31) or 10, 0)
            local name = match.name
            if self.itemName then
                name = self.itemName(match.id)
                self.pendingNames = self.pendingNames or name == nil
                name = name or match.name
            end
            if row.sourceText then
                Theme.setText(row.sourceText, Widgets.display(match.detail or ""))
                Theme.setText(row, Widgets.display(name))
            else
                Theme.setText(row, Widgets.display(name .. (match.detail and " · " .. match.detail or "")))
            end
        end
    end
end
