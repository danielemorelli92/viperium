local _, addon = ...
-- The lines on top of Panoramica: what waits for the player (HomeWaiting), each
-- with the button that takes care of it.
local Theme = addon.Theme
local colors = Theme.colors
local Dashboard = addon.Dashboard

local rowHeight, tallHeight, rowGap, textLeft = 38, 54, 6, 44

local function line(parent, color)
    local region = Theme.text(parent, "body", color)
    region:SetWordWrap(false)
    return region
end

function Dashboard:waitingRow(index)
    local row = self.waiting[index]
    if row then
        return row
    end
    local function follow()
        local entry = row.entry
        if entry.open then
            entry.open()
        end
        self.open(entry.page, nil, entry.target)
    end
    row = Theme.surface(self.content, follow)
    row.edge:Hide()
    row.lip:Hide()
    local mark = Theme.rectangle(row, colors.goldTitle, "ARTWORK")
    mark:SetPoint("TOPLEFT")
    mark:SetPoint("BOTTOMLEFT")
    mark:SetWidth(3)
    row.icon = Theme.icon(row, "calendar", 20, colors.goldTitle)
    row.icon:SetPoint("LEFT", 14, 0)
    row.title, row.meta = line(row, colors.text), line(row, colors.goldTitle)
    row.go = Theme.actionButton(row, "secondary", "", 110, follow, 28)
    row.go:SetPoint("RIGHT", -6, 0)
    self.waiting[index] = row
    return row
end

-- What is asked and the detail beside it, or below where the page is narrow.
local function writeRow(row, entry, width)
    row.entry = entry
    Theme.setIcon(row.icon, entry.icon, colors.goldTitle)
    row:EnableMouse(entry.page ~= nil)
    row.go:SetShown(entry.page ~= nil)
    if entry.page then
        Theme.setText(row.go.label, entry.button)
        Theme.styleButton(row.go, entry.primary and "primary" or "secondary")
    end
    row.title:SetWidth(0)
    row.meta:SetWidth(0)
    Theme.setText(row.title, entry.title)
    Theme.setText(row.meta, entry.meta or "")
    local room = width - textLeft - (entry.page and row.go:GetWidth() + 16 or 10)
    local title = math.ceil(Theme.textWidth(row.title, 7)) + 2
    local meta = entry.meta and math.ceil(Theme.textWidth(row.meta, 7)) + 2 or 0
    local below = meta > 0 and title + 12 + meta > room
    row.title:ClearAllPoints()
    row.meta:ClearAllPoints()
    row.title:SetPoint("LEFT", textLeft, below and 9 or 0)
    row.title:SetWidth(math.min(title, room))
    row.meta:SetPoint("LEFT", below and textLeft or textLeft + title + 12, below and -10 or 0)
    row.meta:SetWidth(math.max(1, math.min(meta, room)))
    return below and tallHeight or rowHeight
end

--- Draws them from `top`; where the rest of the page begins.
function Dashboard:drawWaiting(width, top, at)
    self.waiting = self.waiting or {}
    local entries = addon.HomeWaiting.list(self.core, at)
    for index = 1, math.max(#entries, #self.waiting) do
        local entry, row = entries[index], self:waitingRow(index)
        row:SetShown(entry ~= nil)
        if entry then
            local height = writeRow(row, entry, width)
            row:SetSize(width, height)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -top)
            top = top + height + rowGap
        end
    end
    return #entries > 0 and top + 8 or top
end
