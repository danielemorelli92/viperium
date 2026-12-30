local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes

-- Diagnostica › Differenze: what the guild saw in the game against the data of
-- the addon, to copy out of the game and then take off the list.
local View = {}
View.__index = View
addon.ReportListView = View

-- Comparing the data again while it keeps arriving waits this long, and is done
-- in the background under this name.
local RECHECK, JOB = 30, "reports"
-- Rows drawn at once: after a long absence hundreds can arrive.
View.shown = 100

function View.new(core, parent, main)
    local frame = CreateFrame("Frame", nil, parent)
    local self = setmetatable({ core = core, frame = frame, main = main, rows = {} }, View)
    self.copy = Theme.actionButton(frame, "primary", L.reportExport, 100, function()
        self:export()
    end, 32)
    self.copy:SetPoint("TOPLEFT")
    self.clear = Theme.actionButton(frame, "secondary", L.reportClear, 170, function()
        self:remove(self.exported or {})
        self.exported = nil
        self:refresh()
    end, 32)
    self.clear:SetPoint("LEFT", self.copy, "RIGHT", 8, 0)
    self.note = Theme.text(frame, "meta", colors.secondary)
    self.note:SetWordWrap(true)
    self.note:SetHeight(32)
    self.note:SetJustifyV("TOP")
    self.note:SetText(L.reportNote)
    self.note:SetPoint("TOPLEFT", 0, -42)
    self.note:SetPoint("RIGHT", 0, 0)
    self.panel = Theme.area(frame)
    self.panel:SetPoint("TOPLEFT", 0, -80)
    self.panel:SetPoint("BOTTOMRIGHT")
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
    self.empty:SetText(L.reportNone)
    return self
end

-- Marks what the next list is compared from. Whatever is still being compared
-- in the background is out of date.
function View:mark()
    local core = self.core
    self.guild, self.revision = core.guild, core.dataReports.revision
    self.compared, self.nextCheck = core.fieldData.revision, (core.platform:time() or 0) + RECHECK
    self.waiting = nil
end

--- The list. When something changed since, it is compared again, not more often
--- than every RECHECK seconds; the old one stays until the new one is ready.
function View:read()
    local core = self.core
    if not self.list or self.guild ~= core.guild then
        self:mark()
        self.list = addon.ReportList.rows(core)
    elseif
        (self.revision ~= core.dataReports.revision or self.compared ~= core.fieldData.revision)
        and (core.platform:time() or 0) >= self.nextCheck
    then
        self:compare()
    end
end

function View:compare()
    local core, job = self.core, {}
    self:mark()
    self.waiting = job
    core.slices:run(JOB, function()
        return addon.ReportList.rows(core)
    end, function(list)
        if self.waiting == job and self.guild == core.guild then
            self.list, self.waiting = list, nil
            if self.frame:IsVisible() then
                self:refresh()
            end
        end
    end)
end

--- Has the list ready while the administrator is on another tab.
function View:prepare()
    if not self.list and not self.waiting then
        self:compare()
    end
end

function View:export()
    self.window = self.window or addon.ReportExportWindow.new(self.main)
    self.window:open(addon.ReportList.export(self.core, self.list))
    self.exported = {}
    for _, row in ipairs(self.list) do
        for _, key in ipairs(row.keys) do
            self.exported[#self.exported + 1] = key
        end
    end
    self:refresh()
end

--- Takes rows off for good. The others stay as they were compared.
function View:remove(keys)
    local reports, gone, left = self.core.dataReports, {}, {}
    local before = reports.revision
    reports:remove(keys)
    if not self.list or reports.revision == before then
        return
    end
    for _, key in ipairs(keys) do
        gone[key] = true
    end
    for _, row in ipairs(self.list) do
        local off = 0
        for _, key in ipairs(row.keys) do
            off = off + (gone[key] and 1 or 0)
        end
        if off == 0 then
            left[#left + 1] = row
        elseif off < #row.keys then
            -- Some places of a zone stay, to be written again.
            self.list = nil
            return
        end
    end
    self.list = left
    if self.waiting then
        -- What is being compared may still have them.
        self:compare()
    elseif self.revision == before then
        self.revision = reports.revision
    end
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
    local list, y = self.list or {}, 0
    local size = math.min(#list, View.shown)
    local room = math.max(40, width - 2 * sizes.panelPadding - 36)
    for index = 1, size do
        local data, row = list[index], self:row(index)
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
    for index = size + 1, #self.rows do
        self.rows[index]:Hide()
    end
    self.body:SetSize(width, math.max(1, y))
end

function View:refresh()
    self:read()
    local size = #self.list
    Theme.allow(self.copy, size > 0, L.why.noReports)
    self.clear:SetShown(self.exported ~= nil and #self.exported > 0 and size > 0)
    self.empty:SetShown(size == 0)
    self.note:SetText(size > View.shown and L.reportNoteMany:format(View.shown, size) or L.reportNote)
    self:draw()
end
