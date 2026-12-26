local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Model = addon.DungeonCatalogue, addon.DungeonLootModel
-- Dungeon & Raid › Bottini: the illustrated list of dungeons and raids.
local Picker = {}
Picker.__index = Picker
addon.DungeonPickerView = Picker

local cardHeight, gap, headerHeight, topHeight = 104, 10, 28, 42

-- "+3" with the upgrade arrow, on the lists of this page.
function Picker.upgradeChip(parent)
    local chip = Theme.chip(parent, "green", "")
    chip.arrow = Theme.icon(chip, "upgrades", 13, Theme.chipStyles.green[3])
    chip.arrow:SetPoint("LEFT", 5, 0)
    chip.label:ClearAllPoints()
    chip.label:SetPoint("LEFT", 21, 0)
    return chip
end

function Picker.setUpgrades(chip, count)
    chip:SetShown(count > 0)
    Theme.setText(chip.label, tostring(count))
    chip:SetWidth(math.ceil(Theme.textWidth(chip.label, 7)) + 28)
end

function Picker.levels(entry)
    if entry.low == 0 then
        return nil
    end
    local range = entry.low == entry.high and tostring(entry.low) or ("%d–%d"):format(entry.low, entry.high)
    return L.dungeonLootLevels:format(range)
end

function Picker.bosses(key)
    local count = 0
    for _, group in ipairs(Catalogue.lootGroups(key).groups) do
        count = count + (group.index and 1 or 0)
    end
    return count > 0 and L.dungeonLootBosses:format(count) or nil
end

function Picker.new(parent, platform, choose, close)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    pane:Hide()
    local self =
        setmetatable({ pane = pane, platform = platform, choose = choose, cards = {}, headers = {} }, Picker)
    self.title = Theme.text(pane, "page", colors.goldTitle)
    self.title:SetPoint("TOPLEFT", 0, -4)
    self.title:SetText(L.dungeonLootPick)
    self.back = Theme.actionButton(pane, "secondary", "", 140, close, 32)
    self.back:SetPoint("TOPRIGHT", 0, 0)
    self.title:SetPoint("RIGHT", self.back, "LEFT", -10, 0)
    self.title:SetWordWrap(false)
    self.scroll = Widgets.scrollFrame(pane)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -topHeight)
    self.scroll:SetPoint("BOTTOMRIGHT", -22, 0)
    self.scroll:HookScript("OnVerticalScroll", function()
        self:draw()
    end)
    return self
end

function Picker:card(index)
    local card = self.cards[index]
    if card then
        return card
    end
    card = CreateFrame("Button", nil, self.scroll.content)
    card:SetHeight(cardHeight)
    card.cover = addon.Art.banner(card, self.platform, Theme.hex("#0A0F0D"), true)
    card.cover:SetPoint("TOPLEFT", 1, -1)
    card.cover:SetPoint("BOTTOMRIGHT", -1, 1)
    local top = CreateFrame("Frame", nil, card)
    top:SetAllPoints()
    top:SetFrameLevel((card:GetFrameLevel() or 1) + 4)
    card.edges = Theme.outline(top, colors.frame)
    card.name = Theme.text(top, "panel", colors.goldBright)
    card.name:SetPoint("BOTTOMLEFT", 12, 28)
    card.name:SetPoint("BOTTOMRIGHT", -10, 28)
    card.name:SetWordWrap(false)
    card.info = Theme.text(top, "meta", colors.railText)
    card.info:SetPoint("BOTTOMLEFT", 12, 10)
    card.info:SetPoint("BOTTOMRIGHT", -10, 10)
    card.info:SetWordWrap(false)
    card.gain = Picker.upgradeChip(top)
    card.gain:SetPoint("TOPRIGHT", -8, -8)
    card.hover = Theme.rectangle(top, colors.hover, "ARTWORK")
    card.hover:SetAllPoints()
    card.hover:Hide()
    card:SetScript("OnEnter", function()
        card.hover:Show()
    end)
    card:SetScript("OnLeave", function()
        card.hover:Hide()
    end)
    card:SetScript("OnClick", function()
        self.choose(card.key)
    end)
    self.cards[index] = card
    return card
end

--- key: the open dungeon; count(key): the known upgrades of a dungeon.
function Picker:show(key, level, count)
    self.key, self.level, self.count = key, level, count
    local name = Widgets.display(Catalogue.name(self.platform, key))
    self.back:SetText(L.dungeonLootBack:format(name))
    self.back:SetWidth(math.min(280, math.ceil(Theme.textWidth(self.back.label, 7)) + 28))
    self.pane:Show()
    self.scroll:SetVerticalScroll(0)
    self:layout()
end

--- The dungeons whose loot is worth comparing first: the suited ones.
function Picker:suited()
    return self.shelves and self.shelves[1] or {}
end

function Picker:arrange(width, height)
    self.width, self.height = width - 22, math.max(cardHeight, height - topHeight)
    if self.pane:IsShown() then
        self:layout()
    end
end

function Picker:layout()
    if not self.width or not self.key then
        return
    end
    local columns = self.width >= 760 and 3 or 2
    local width = math.floor((self.width - (columns - 1) * gap) / columns)
    self.shelves = Model.shelves(self.level)
    self.lines = {}
    local y, header = 0, 0
    for index, shelf in ipairs(self.shelves) do
        if #shelf > 0 then
            header = header + 1
            local label = self.headers[header]
            if not label then
                label = Theme.text(self.scroll.content, "body", colors.goldTitle)
                self.headers[header] = label
            end
            Theme.setText(label, L.dungeonLootShelves[index])
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", 0, -y - 4)
            label:Show()
            y = y + headerHeight
            for position, entry in ipairs(shelf) do
                local column = (position - 1) % columns
                self.lines[#self.lines + 1] =
                    { entry = entry, x = column * (width + gap), y = y, width = width }
                if column == columns - 1 or position == #shelf then
                    y = y + cardHeight + gap
                end
            end
        end
    end
    for index = header + 1, #self.headers do
        self.headers[index]:Hide()
    end
    self.scroll.content:SetSize(self.width, math.max(1, y))
    self:draw()
end

-- Only the visible cards hold a picture.
function Picker:draw()
    if not self.lines then
        return
    end
    local from = self.scroll:GetVerticalScroll() or 0
    local to, used = from + self.height, 0
    for _, line in ipairs(self.lines) do
        if line.y + cardHeight > from and line.y < to then
            used = used + 1
            local card, entry = self:card(used), line.entry
            card:SetWidth(line.width)
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", line.x, -line.y)
            if card.key ~= entry.key then
                card.key = entry.key
                card.cover:set(addon.Art.dungeonSubject(entry.key))
                Theme.setText(card.name, Widgets.display(Catalogue.name(self.platform, entry.key)))
                local parts = {}
                parts[#parts + 1] = Picker.levels(entry)
                parts[#parts + 1] = Picker.bosses(entry.key)
                Theme.setText(card.info, table.concat(parts, " · "))
            end
            Theme.setOutline(card.edges, entry.key == self.key and colors.goldBright or colors.frame)
            Picker.setUpgrades(card.gain, self.count(entry.key))
            card:Show()
        end
    end
    for index = used + 1, #self.cards do
        self.cards[index]:Hide()
    end
end
