local _, addon = ...
-- The lines on top of Panoramica: what waits for the player (HomeWaiting), each
-- with the button that takes care of it, and the first steps with the addon
-- (HomeData). And what stands where there is nothing: no guide followed, nothing
-- going on in the guild.
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local Dashboard = addon.Dashboard

local rowHeight, tallHeight, rowGap, textLeft = 38, 54, 6, 44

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
    Theme.roundSurface(row)
    Theme.shape(row.fill, "right")
    Theme.shape(row.hover, "right")
    local mark = Theme.rectangle(row, colors.goldTitle, "ARTWORK")
    mark:SetPoint("TOPLEFT")
    mark:SetPoint("BOTTOMLEFT")
    mark:SetWidth(3)
    row.icon = Theme.icon(row, "calendar", 20, colors.goldTitle)
    row.icon:SetPoint("LEFT", 14, 0)
    row.title = Theme.textLine(row, "body", colors.text)
    row.meta = Theme.textLine(row, "body", colors.goldTitle)
    row.go = Theme.actionButton(row, "secondary", "", 110, function()
        if row.entry.run then
            row.entry.run()
            self:refresh(true)
        else
            follow()
        end
    end, 28)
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

-- The first steps and what is still to read -------------------------------------

local dataHeight, stepHeight = 28, 34

-- A window the addon still has to read, or a first step, and what for.
local function dataRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    Theme.divider(row)
    row.title = Theme.text(row, "body", colors.text)
    row.title:SetPoint("LEFT", 2, 0)
    row.title:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("LEFT", row.title, "RIGHT", 14, 0)
    row.meta:SetWordWrap(false)
    return row
end

-- The button of a row, made the first time one asks for it; the room it takes.
local function rowButton(row, entry)
    if row.go then
        row.go:SetShown(entry.button ~= nil)
    end
    if not entry.button then
        return 0
    end
    if not row.go then
        row.go = Theme.actionButton(row, "secondary", "", 104, function()
            row.entry.run()
        end, 26)
        row.go:SetPoint("RIGHT", -2, 0)
    end
    Theme.setText(row.go.label, entry.button)
    return row.go:GetWidth() + 14
end

-- Title and reason of each entry, one below the other; where they end.
function Dashboard:drawRows(rows, entries, width, top, height)
    for index = 1, math.max(#rows, #entries) do
        local entry, row = entries[index], rows[index] or dataRow(self.content)
        rows[index] = row
        row:SetShown(entry ~= nil)
        row.entry = entry
        if entry then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -top - (index - 1) * height)
            row:SetSize(width, height)
            local room = width - rowButton(row, entry)
            row.title:SetWidth(0)
            Theme.setText(row.title, entry.title)
            local title = math.min(math.ceil(Theme.textWidth(row.title, 8)) + 2, room - 60)
            row.title:SetWidth(title)
            local meta = math.max(1, room - 20 - title)
            row.meta:SetWidth(meta)
            Theme.fitText(row.meta, entry.meta, "meta", meta)
        end
    end
    return top + #entries * height
end

--- What a new character does first (HomeData.steps), with what its buttons do.
function Dashboard:steps(missing, loading)
    local Data = addon.HomeData
    local entries = Data.steps(self.core, missing, #self.cards == 0, loading)
    for _, entry in ipairs(entries) do
        if entry.id == "guides" then
            entry.run = function()
                self:openSettings()
            end
        elseif entry.id == "discord" then
            entry.run = function()
                self.openLink("D")
                Data.linked(self.core)
                self:refresh(true)
            end
        end
    end
    return entries
end

function Dashboard:drawSteps(entries, width, top)
    self.stepHead:SetShown(#entries > 0)
    if #entries > 0 then
        top = Dashboard.placeHead(self.stepHead, top)
    end
    top = self:drawRows(self.stepRows, entries, width, top, stepHeight)
    return #entries > 0 and top + 12 or top
end

function Dashboard:drawData(missing, width, top)
    self.dataHead:SetShown(#missing > 0)
    if #missing > 0 then
        top = Dashboard.placeHead(self.dataHead, top + 14)
    end
    return self:drawRows(self.dataRows, missing, width, top, dataHeight)
end

-- Where there is nothing ----------------------------------------------------------

local panelHeight, tileHeight, loadingHeight = 132, 68, 108

--- What a column of the guild shows without rows: a sign, a sentence and the
--- way to its page. `none` = { icon, action, onClick }.
function Dashboard.emptyTile(parent, none)
    local tile = Theme.surface(parent, none[3])
    tile:SetHeight(tileHeight)
    Theme.roundSurface(tile)
    local icon = Theme.icon(tile, none[1], 28, colors.gold)
    icon:SetPoint("LEFT", 14, 0)
    icon:SetAlpha(0.7)
    tile.text = Theme.textLine(tile, "body", colors.secondary)
    tile.text:SetPoint("TOPLEFT", 56, -15)
    tile.text:SetPoint("RIGHT", -8, 0)
    local action = Theme.textLine(tile, "body", colors.goldTitle)
    action:SetPoint("BOTTOMLEFT", 56, 14)
    action:SetPoint("RIGHT", -8, 0)
    action:SetText(none[2])
    return tile
end

local function panelButton(panel, caption, onClick)
    local button = Theme.actionButton(panel.front, "secondary", caption, 100, onClick, 30)
    button:SetWidth(math.ceil(Theme.textWidth(button.label, 7)) + 30)
    return button
end

-- The invitation to choose the first guide, over a picture.
function Dashboard:followPanel()
    local panel = CreateFrame("Frame", nil, self.content)
    panel:SetHeight(panelHeight)
    panel.cover = addon.Art.banner(panel, self.core.platform, Theme.hex("#0A0F0D"), true, 0.2)
    Theme.inside(panel.cover, panel)
    local front = CreateFrame("Frame", nil, panel)
    front:SetAllPoints()
    front:SetFrameLevel((panel:GetFrameLevel() or 1) + 4)
    panel.front = front
    Theme.roundLine(front, colors.divider)
    panel.title = Theme.text(front, "bar", colors.goldBright)
    panel.title:SetPoint("TOPLEFT", 18, -16)
    panel.title:SetText(L.homeFollowingNone)
    panel.text = Theme.text(front, "body", colors.text)
    panel.text:SetPoint("TOPLEFT", 18, -42)
    panel.text:SetWordWrap(true)
    panel.text:SetText(L.homeFollowingAbout)
    panel.choose = panelButton(panel, L.homeFollowingChoose, function()
        self:openSettings()
    end)
    panel.choose:SetPoint("BOTTOMLEFT", 18, 14)
    panel.advised = panelButton(panel, L.homeFollowingAdvised, function()
        self.guides:reset()
        self:refresh(true)
    end)
    panel.advised:SetPoint("LEFT", panel.choose, "RIGHT", 10, 0)
    panel.cover:set({ file = addon.Art.picture("GuildFire") })
    return panel
end

--- In place of the followed guides when there are none (`shown`): the reading
--- that may still bring some, or the invitation to choose them. Its height.
function Dashboard:drawUnfollowed(shown, width, top, loading)
    local invites, reads = shown and not loading, shown and loading
    if reads and not self.followLoading then
        self.followLoading = addon.LoadingView.new(self.content)
    elseif invites and not self.followNone then
        self.followNone = self:followPanel()
    end
    if self.followLoading then
        self.followLoading:set(reads and L.activityReading or nil)
    end
    if self.followNone then
        self.followNone:SetShown(invites)
    end
    if not shown then
        return 0
    end
    local region = invites and self.followNone or self.followLoading.pane
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", 0, -top)
    region:SetSize(width, invites and panelHeight or loadingHeight)
    if invites then
        self.followNone.text:SetWidth(math.min(width * 0.58, 560))
        -- Only where the choice of the addon would bring something.
        self.followNone.advised:SetShown(self.guides:own() ~= nil and self.guides:automatic()[1] ~= nil)
    end
    return region:GetHeight() + 12
end
