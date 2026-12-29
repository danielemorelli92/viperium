local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
-- The choice of the guides Panoramica follows: on the left those followed, on
-- the right what can be followed besides, one button for each.
local Picker = {}
Picker.__index = Picker
addon.GuidePicker = Picker

local cardWidth, cardHeight = 660, 470
local listWidth, rowHeight, listTop = 310, 46, 96

local function guideRow(parent, caption, kind, onClick)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(rowHeight)
    Theme.divider(row)
    row.button = Theme.actionButton(row, kind, caption, 84, function()
        onClick(row.id)
    end, 28)
    row.button:SetPoint("RIGHT", -2, 0)
    row.title = Theme.text(row, "body", colors.text)
    row.title:SetPoint("TOPLEFT", 2, -7)
    row.title:SetPoint("RIGHT", row.button, "LEFT", -10, 0)
    row.title:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("TOPLEFT", 2, -26)
    row.meta:SetPoint("RIGHT", row.button, "LEFT", -10, 0)
    row.meta:SetWordWrap(false)
    return row
end

local function guideList(card, caption, left, action, kind, onClick)
    local list = { rows = {} }
    list.title = Theme.text(card, "panel", colors.goldTitle)
    list.title:SetPoint("TOPLEFT", left, -66)
    list.title:SetText(caption)
    list.meta = Theme.text(card, "meta", colors.muted)
    list.meta:SetPoint("LEFT", list.title, "RIGHT", 10, 0)
    list.scroll = Widgets.scrollFrame(card)
    list.scroll:ClearAllPoints()
    list.scroll:SetPoint("TOPLEFT", left, -listTop)
    list.scroll:SetSize(listWidth - 20, cardHeight - listTop - 74)
    list.empty = Theme.text(card, "body", colors.muted)
    list.empty:SetPoint("TOPLEFT", left, -listTop - 8)
    list.empty:SetWidth(listWidth - 20)
    list.empty:SetWordWrap(true)
    function list.fill(guides, empty)
        local content = list.scroll.content
        content:SetSize(listWidth - 22, math.max(1, #guides * rowHeight))
        for index = 1, math.max(#list.rows, #guides) do
            local guide = guides[index]
            local row = list.rows[index] or guideRow(content, action, kind, onClick)
            list.rows[index] = row
            row:SetShown(guide ~= nil)
            if guide then
                row.id = guide.id
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
                row:SetPoint("RIGHT")
                Theme.fitText(row.title, guide.title, "body")
                local parts = { L.guideKinds[guide.kind], guide.count }
                Theme.setText(row.meta, table.concat(parts, " · "))
            end
        end
        list.empty:SetShown(#guides == 0)
        Theme.setText(list.empty, #guides == 0 and empty or "")
        local bar = list.scroll.ScrollBar
        if bar and bar.SetShown then
            bar:SetShown(#guides * rowHeight > list.scroll:GetHeight())
        end
    end
    return list
end

-- `changed` redraws the page under it.
function Picker.new(pane, frame, guides, changed)
    local self = setmetatable({ guides = guides, changed = changed }, Picker)
    local shade = CreateFrame("Frame", nil, frame)
    shade:SetAllPoints()
    shade:SetFrameStrata("FULLSCREEN_DIALOG")
    shade:EnableMouse(true)
    Theme.rectangle(shade, { 0.02, 0.031, 0.027, 0.72 }):SetAllPoints()
    local card = CreateFrame("Frame", nil, shade)
    card:SetPoint("CENTER")
    card:SetSize(cardWidth, cardHeight)
    local fill = card:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    Theme.gradient(fill, colors.window, Theme.hex("#1E3128"))
    Theme.outline(card, colors.selectedEdge)
    local title = Theme.text(card, "page", colors.goldBright)
    title:SetPoint("TOPLEFT", 20, -18)
    title:SetText(L.guidePickerTitle)
    local close = Theme.iconButton(card, "close", L.homeSettingsClose, 26, function()
        shade:Hide()
    end)
    close:SetPoint("TOPRIGHT", -14, -14)
    self.followed = guideList(card, L.homeFollowing, 20, L.guideRemove, "secondary", function(id)
        self.guides:follow(id, false)
        self:apply()
    end)
    self.others = guideList(card, L.guideOthers, cardWidth - listWidth, L.guideFollow, "primary", function(id)
        self.guides:follow(id, true)
        self:apply()
    end)
    local done = Theme.actionButton(card, "primary", L.homeSettingsDone, 110, function()
        shade:Hide()
    end, 34)
    done:SetPoint("BOTTOMRIGHT", -20, 20)
    self.done = done
    self.resetButton = Theme.actionButton(card, "secondary", L.guideReset, 210, function()
        self.guides:reset()
        self:apply()
    end, 34)
    self.resetButton:SetPoint("RIGHT", done, "LEFT", -10, 0)
    -- It covers the whole window but closes with its page.
    pane:HookScript("OnHide", function()
        shade:Hide()
    end)
    shade:Hide()
    self.shade = shade
    return self
end

function Picker:draw()
    local cards = self.guides:cards()
    self.followed.fill(cards, L.homeFollowingNone)
    self.followed.meta:SetText(L.guideCount:format(#cards, addon.Guides.limit))
    self.others.fill(self.guides:others(), L.guideOthersNone)
    local full = #cards >= addon.Guides.limit
    for _, row in ipairs(self.others.rows) do
        Theme.allow(row.button, not full, L.why.guides:format(addon.Guides.limit))
    end
    self.resetButton:SetShown(self.guides:own() ~= nil)
end

function Picker:apply()
    self:draw()
    self.changed()
end

function Picker:open()
    self:draw()
    self.shade:Show()
end
