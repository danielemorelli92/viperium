local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, texts = Theme.colors, L.entrance
-- The card outside a dungeon: the key or whatever else opens it, whether the
-- player has it and how to do without. DungeonEntrance decides when.
local Card = {}
Card.__index = Card
addon.DungeonEntranceCard = Card

local WIDTH, HEADER, PAD, ICON = 320, 26, 12, 32

function Card.new(ui, entrance)
    return setmetatable({ ui = ui, core = ui.core, entrance = entrance }, Card)
end

local function fraction(value)
    return type(value) == "number" and value >= -0.5 and value <= 0.5 and value or nil
end

function Card:saved()
    local record = self.entrance:record()
    if not record then
        return nil
    end
    if type(record.entranceCard) ~= "table" then
        record.entranceCard = {}
    end
    return record.entranceCard
end

function Card:place()
    local frame, saved = self.frame, self:saved()
    if frame.dragging then
        return
    end
    -- By default under the arrow.
    local x, y = fraction(saved and saved.x) or 0, fraction(saved and saved.y) or 0.26
    frame:ClearAllPoints()
    frame:SetPoint("TOP", UIParent, "CENTER", x * UIParent:GetWidth(), y * UIParent:GetHeight())
end

local function build(self)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("MEDIUM")
    Theme.solid(frame)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetWidth(WIDTH)
    Theme.rectangle(frame, { 0.055, 0.078, 0.067, 0.94 }, "BACKGROUND"):SetAllPoints()
    Theme.outline(frame, colors.frame)
    local header = CreateFrame("Button", nil, frame)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    header:RegisterForDrag("LeftButton")
    Theme.rectangle(header, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    local badge = Theme.icon(header, "dungeon", 14, colors.goldTitle)
    badge:SetPoint("LEFT", 8, 0)
    frame.dismiss = Theme.iconButton(header, "close", texts.close, 20, function()
        self.entrance:dismiss()
    end)
    frame.dismiss:SetPoint("RIGHT", -4, 0)
    frame.heading = Theme.text(header, "panel", colors.goldTitle)
    frame.heading:SetPoint("LEFT", badge, "RIGHT", 6, 0)
    frame.heading:SetPoint("RIGHT", frame.dismiss, "LEFT", -6, 0)
    frame.heading:SetWordWrap(false)
    header:SetScript("OnEnter", function(control)
        Theme.showTooltip(control, L.dungeonWalk.move)
    end)
    header:SetScript("OnLeave", Theme.hideTooltip)
    local function finishDrag()
        if not frame.dragging then
            return
        end
        frame:StopMovingOrSizing()
        frame.dragging = false
        local saved = self:saved()
        local x, top = frame:GetCenter(), frame:GetTop()
        local cx, cy = UIParent:GetCenter()
        if saved and x and top and cx then
            saved.x = math.max(-0.5, math.min(0.5, (x - cx) / UIParent:GetWidth()))
            saved.y = math.max(-0.5, math.min(0.5, (top - cy) / UIParent:GetHeight()))
        end
        self:place()
    end
    header:SetScript("OnDragStart", function()
        Theme.hideTooltip()
        frame.dragging = true
        frame:StartMoving()
    end)
    header:SetScript("OnDragStop", finishDrag)
    frame:SetScript("OnHide", finishDrag)
    frame.item = CreateFrame("Button", nil, frame)
    frame.item:SetSize(ICON, ICON)
    frame.item:SetPoint("TOPLEFT", PAD, -(HEADER + PAD))
    Widgets.itemIcon(frame.item, ICON)
    frame.item.itemIcon:SetPoint("CENTER")
    Theme.outline(frame.item, colors.gold)
    frame.chip = Theme.chip(frame, "grey", "")
    frame.title = Theme.text(frame, "body", colors.goldBright)
    frame.title:SetWordWrap(false)
    frame.open = Theme.text(frame, "body", colors.text)
    frame.open:SetWordWrap(true)
    frame.facts = addon.Facts.new(frame)
    frame.how = Theme.button(frame, texts.how, 120, 24, function()
        self.ui:openFromOutside("rewardAccess", self.need.access)
    end, true)
    frame.known = Theme.button(frame, texts.known, 120, 24, function()
        self.entrance:hide(self.key)
    end, true)
    for _, control in ipairs({ frame.how, frame.known }) do
        Theme.buttonFont(control, "meta")
        Theme.styleButton(control, "secondary", true)
    end
    frame.known:SetScript("OnEnter", function(control)
        Theme.showTooltip(control, texts.known, texts.knownTip)
    end)
    frame.known:SetScript("OnLeave", Theme.hideTooltip)
    frame:Hide()
    self.frame = frame
    return frame
end

function Card:shown()
    return self.frame ~= nil and self.frame:IsShown()
end

function Card:close()
    if self.frame then
        self.frame:Hide()
    end
end

--- Shows the need of a dungeon; drawn again only when something changed.
function Card:open(key, need)
    local frame = self.frame or build(self)
    local carried = need.item and addon.DungeonEntrance.carried(self.core.platform, need) or false
    if frame:IsShown() and self.key == key and self.need == need and self.carried == carried then
        return
    end
    self.key, self.need, self.carried = key, need, carried
    local name = Widgets.display(addon.DungeonCatalogue.name(self.core.platform, key))
    Theme.setText(frame.heading, texts.title:format(name))
    local left, y = PAD, HEADER + PAD
    frame.item:SetShown(need.item ~= nil)
    frame.chip:SetShown(need.item ~= nil)
    frame.title:ClearAllPoints()
    if need.item then
        Widgets.setItem(frame.item, need.item)
        Theme.setChip(frame.chip, carried and "green" or "grey", carried and texts.carried or texts.missing)
        left = PAD + ICON + 10
        frame.title:SetPoint("TOPLEFT", left, -(y + 9))
        frame.chip:ClearAllPoints()
        frame.chip:SetPoint("TOPRIGHT", -PAD, -(y + 7))
        frame.title:SetPoint("RIGHT", frame.chip, "LEFT", -8, 0)
        y = y + ICON + 10
    else
        frame.title:SetPoint("TOPLEFT", left, -y)
        frame.title:SetPoint("RIGHT", -PAD, 0)
        y = y + 20
    end
    Theme.setText(frame.title, need.title)
    Theme.setText(frame.open, need.open)
    frame.open:ClearAllPoints()
    frame.open:SetPoint("TOPLEFT", PAD, -y)
    frame.open:SetWidth(WIDTH - 2 * PAD)
    y = y + math.max(14, math.ceil(frame.open:GetStringHeight() or 0)) + 10
    -- Who has the item needs neither.
    local facts = {}
    if not carried and need.without then
        facts[#facts + 1] = { texts.without, need.without }
    end
    if not carried and need.get then
        facts[#facts + 1] = { texts.get, need.get }
    end
    frame.facts:setFacts(facts)
    if #facts > 0 then
        frame.facts:ClearAllPoints()
        frame.facts:SetPoint("TOPLEFT", PAD, -y)
        y = y + frame.facts:arrange(WIDTH - 2 * PAD) + 12
    end
    local how = not carried and need.access ~= nil
    local width = how and (WIDTH - 2 * PAD - 8) / 2 or WIDTH - 2 * PAD
    frame.how:SetShown(how)
    frame.how:ClearAllPoints()
    frame.how:SetPoint("TOPLEFT", PAD, -y)
    frame.how:SetWidth(width)
    frame.known:ClearAllPoints()
    frame.known:SetPoint("TOPRIGHT", -PAD, -y)
    frame.known:SetWidth(width)
    frame:SetHeight(y + 24 + PAD)
    self:place()
    frame:Show()
end
