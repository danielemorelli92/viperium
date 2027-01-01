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

local headerHeight, footerHeight = 40, 34

function Picker.new(parent, detailRows)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints(parent)
    pane:SetFrameStrata("FULLSCREEN_DIALOG")
    pane:EnableMouse(true)
    local backdrop = Theme.rectangle(pane, Theme.colors.content)
    backdrop:SetAllPoints()
    local card = Theme.dialog(pane, "")
    card:SetAllPoints()
    local body = card.body
    local self = setmetatable({ pane = pane, card = card, rows = {} }, Picker)
    self.title = card.title
    self.back = Theme.backLink(card.header, L.calendarBack, function()
        self:close()
    end)
    self.back:SetPoint("LEFT", Theme.sizes.dialogPadding, 0)
    card.title:ClearAllPoints()
    card.title:SetPoint("LEFT", self.back, "RIGHT", 14, 0)
    card.title:SetPoint("RIGHT", -Theme.sizes.dialogPadding, 0)
    card.title:SetWordWrap(false)
    local find = Theme.actionButton(body, "primary", L.pickerSearch, 91, function()
        self:run()
    end, 30)
    find:SetWidth(math.max(91, math.ceil(Theme.textWidth(find.label, 7)) + 28))
    find:SetPoint("TOPRIGHT")
    local input = Theme.input(body, 200, 160, 30)
    input:ClearAllPoints()
    input:SetPoint("TOPLEFT")
    input:SetPoint("TOPRIGHT", find, "TOPLEFT", -8, 0)
    input:SetAutoFocus(false)
    input:SetScript("OnEnterPressed", function()
        self:run()
    end)
    input:SetScript("OnEscapePressed", function()
        self:close()
    end)
    self.search = input
    self.status = addon.PageParts.notice(body, "search", headerHeight)
    self.rowHeight = detailRows and 40 or 32
    for i = 1, detailRows and 9 or 12 do
        local row = Theme.button(body, "", 300, self.rowHeight, function()
            local match = self.matches[(self.page - 1) * self.size + i]
            local choose = self.choose
            if choose then
                self:close()
                choose(match)
            end
        end)
        row.lip:Hide()
        row.fill:SetColorTexture(unpack(i % 2 == 0 and Theme.colors.stripe or { 0, 0, 0, 0 }))
        Widgets.span(row, body, 0, -headerHeight - (i - 1) * self.rowHeight, 0)
        Widgets.itemIcon(row, detailRows and 28 or 22, 5)
        if detailRows then
            row.label:SetPoint("BOTTOMRIGHT", -7, 17)
            row.sourceText = Theme.text(row, "meta", Theme.colors.muted)
            row.sourceText:SetPoint("BOTTOMLEFT", 42, 5)
            row.sourceText:SetPoint("BOTTOMRIGHT", -7, 5)
            row.sourceText:SetWordWrap(false)
        end
        self.rows[i] = row
    end
    self.size = #self.rows
    self.previous = Theme.actionButton(body, "secondary", L.membersPrevious, 95, function()
        self.page = self.page - 1
        self:refresh()
    end, 28)
    self.previous:SetPoint("BOTTOMLEFT")
    self.next = Theme.actionButton(body, "secondary", L.membersNext, 95, function()
        self.page = self.page + 1
        self:refresh()
    end, 28)
    self.next:SetPoint("BOTTOMRIGHT")
    self.pageText = Theme.text(body, "meta", Theme.colors.muted)
    self.pageText:SetPoint("BOTTOM", 0, 8)
    pane:Hide()
    pane:SetScript("OnSizeChanged", function()
        if self.matches and pane:IsShown() then
            self:refresh()
        end
    end)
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
    -- As many rows as the page holds over the page controls.
    local room = self.pane:GetHeight()
    if type(room) == "number" and room > 0 then
        local sizes = Theme.sizes
        room = room - sizes.panelHeader - 2 * sizes.dialogPadding - headerHeight - footerHeight
        self.size = math.max(1, math.min(#self.rows, math.floor(room / self.rowHeight)))
    end
    local pages = math.max(1, math.ceil(#self.matches / self.size))
    self.page = math.min(self.page, pages)
    self.previous:SetShown(pages > 1)
    self.next:SetShown(pages > 1)
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    self.pageText:SetText(pages > 1 and L.membersPage:format(self.page, pages) or "")
    self.status:say(#self.matches == 0 and (self.issue or self.empty or L.pickerEmpty) or nil)
    for index, row in ipairs(self.rows) do
        local match = index <= self.size and self.matches[(self.page - 1) * self.size + index] or nil
        row:SetShown(match ~= nil)
        if match then
            Widgets.setItem(row, match.item and match.id, match.link)
            row.label:SetPoint("TOPLEFT", match.item and (row.sourceText and 42 or 35) or 10, 0)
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
