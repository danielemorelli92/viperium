local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes

-- Diagnostica › Segnalazioni: what the members reported and what the addon
-- found by itself, to copy out of the game and then take off the list.
local View = {}
View.__index = View
addon.ReportListView = View

-- Comparing the data again while it keeps arriving waits this long.
local RECHECK = 30

function View.new(core, parent, main, changed)
    local frame = CreateFrame("Frame", nil, parent)
    local self = setmetatable(
        { core = core, frame = frame, main = main, group = "written", rows = {}, lists = {} },
        View
    )
    self.changed = changed or function() end
    self.groups = Theme.segmented(frame, {
        { "written", L.reportWritten },
        { "found", L.reportFound },
    }, function(group)
        self.group = group
        self.scroll:SetVerticalScroll(0)
        self:refresh()
    end, 32)
    self.groups:SetPoint("TOPLEFT")
    self.copy = Theme.actionButton(frame, "primary", L.reportExport, 100, function()
        self:export()
    end, 32)
    self.copy:SetPoint("TOPRIGHT")
    self.clear = Theme.actionButton(frame, "secondary", L.reportClear, 170, function()
        self:remove(self.exported or {})
        self.exported = nil
        self:refresh()
    end, 32)
    self.note = Theme.text(frame, "meta", colors.secondary)
    self.note:SetWordWrap(true)
    self.note:SetHeight(32)
    self.note:SetJustifyV("TOP")
    self.panel = Theme.plate(frame)
    local scroll = CreateFrame("ScrollFrame", nil, self.panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 1, -1)
    scroll:SetPoint("BOTTOMRIGHT", -24, 1)
    local body = CreateFrame("Frame", nil, scroll)
    body:SetSize(1, 1)
    scroll:SetScrollChild(body)
    scroll:HookScript("OnSizeChanged", function()
        if self.frame:IsShown() then
            self:draw()
        end
    end)
    self.scroll, self.body = scroll, body
    self.empty = Theme.text(self.panel, "body", colors.muted)
    self.empty:SetPoint("TOPLEFT", sizes.panelPadding, -24)
    self.empty:SetPoint("RIGHT", -sizes.panelPadding, 0)
    self.empty:SetJustifyH("CENTER")
    self.empty:SetWordWrap(true)
    return self
end

--- The two lists, read again only after something changed; what is compared
--- with the game's data waits some seconds between two readings.
function View:read()
    local core = self.core
    local reports, field = core.dataReports, core.fieldData
    if self.guild ~= core.guild or self.revision ~= reports.revision then
        self.lists = { written = addon.ReportList.written(core) }
    end
    local now = core.platform:time() or 0
    if not self.lists.found or self.compared ~= field.revision and now >= (self.nextCheck or 0) then
        self.lists.found = addon.ReportList.found(core)
        self.compared, self.nextCheck = field.revision, now + RECHECK
    end
    self.guild, self.revision = core.guild, reports.revision
end

function View:export()
    self.window = self.window or addon.ReportExportWindow.new(self.main)
    self.window:open(addon.ReportList.export(self.core, self.lists.written, self.lists.found))
    self.exported = {}
    for _, list in pairs(self.lists) do
        for _, row in ipairs(list) do
            for _, key in ipairs(row.keys) do
                self.exported[#self.exported + 1] = key
            end
        end
    end
    self:refresh()
end

function View:remove(keys)
    self.core.dataReports:remove(keys)
    self.changed()
end

function View:row(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, self.body)
    if index % 2 == 0 then
        Theme.rectangle(row, colors.stripe):SetAllPoints()
    end
    row.drop = Theme.iconButton(row, "close", L.reportRemove, 24, function()
        self:remove(row.keys)
        self:refresh()
    end)
    row.drop:SetPoint("TOPRIGHT", -10, -10)
    row.title = Theme.text(row, "body", colors.goldTitle)
    row.title:SetPoint("TOPLEFT", sizes.panelPadding, -8)
    row.title:SetPoint("RIGHT", row.drop, "LEFT", -10, 0)
    row.title:SetWordWrap(true)
    row.detail = Theme.text(row, "body", colors.text)
    row.detail:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -4)
    row.detail:SetPoint("RIGHT", row.drop, "LEFT", -10, 0)
    row.detail:SetWordWrap(true)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("TOPLEFT", row.detail, "BOTTOMLEFT", 0, -4)
    row.meta:SetPoint("RIGHT", row.drop, "LEFT", -10, 0)
    row.meta:SetWordWrap(false)
    self.rows[index] = row
    return row
end

function View:draw()
    local width = math.max(1, self.scroll:GetWidth() or 1)
    local list, y = self.lists[self.group] or {}, 0
    local room = math.max(40, width - 2 * sizes.panelPadding - 36)
    for index, data in ipairs(list) do
        local row = self:row(index)
        row.keys = data.keys
        for _, name in ipairs({ "title", "detail", "meta" }) do
            row[name]:SetWidth(room)
            Theme.setText(row[name], data[name] or "")
        end
        row.meta:SetShown(data.meta ~= nil)
        local height = 8
            + math.ceil(row.title:GetStringHeight())
            + 4
            + math.ceil(row.detail:GetStringHeight())
            + (data.meta and 4 + math.ceil(row.meta:GetStringHeight()) or 0)
            + 10
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetPoint("TOPRIGHT", 0, -y)
        row:SetHeight(height)
        row:Show()
        y = y + height
    end
    for index = #list + 1, #self.rows do
        self.rows[index]:Hide()
    end
    self.body:SetSize(width, math.max(1, y))
end

--- The buttons go on a second line when the window is narrow.
function View:arrange()
    local width = self.frame:GetWidth() or 0
    local cleared = self.clear:IsShown() and self.clear:GetWidth() + 8 or 0
    local wide = width >= self.groups:GetWidth() + self.copy:GetWidth() + cleared + 12
    self.clear:ClearAllPoints()
    if wide then
        self.clear:SetPoint("RIGHT", self.copy, "LEFT", -8, 0)
    else
        self.clear:SetPoint("TOPRIGHT", 0, -38)
    end
    local top = wide and 42 or cleared > 0 and 80 or 42
    self.note:ClearAllPoints()
    self.note:SetPoint("TOPLEFT", 0, -top)
    self.note:SetPoint("RIGHT", 0, 0)
    self.panel:ClearAllPoints()
    self.panel:SetPoint("TOPLEFT", 0, -(top + 38))
    self.panel:SetPoint("BOTTOMRIGHT")
end

function View:refresh()
    self:read()
    self.core.dataReports:read()
    local written, found = #self.lists.written, #self.lists.found
    self.groups.rename("written", written > 0 and L.reportWrittenCount:format(written) or L.reportWritten)
    self.groups.rename("found", found > 0 and L.reportFoundCount:format(found) or L.reportFound)
    self.groups.select(self.group)
    self.copy:SetEnabled(written + found > 0)
    self.clear:SetShown(self.exported ~= nil and #self.exported > 0 and written + found > 0)
    Theme.setText(self.note, L.reportNotes[self.group])
    local shown = #self.lists[self.group]
    self.empty:SetShown(shown == 0)
    Theme.setText(self.empty, L.reportNone[self.group])
    self:arrange()
    self:draw()
end
