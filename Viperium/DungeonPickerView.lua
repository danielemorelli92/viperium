local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Model = addon.DungeonCatalogue, addon.DungeonLootModel
-- Dungeon › Dungeon e Raid: every dungeon under its picture, those for
-- the character's level first.
local Picker = {}
Picker.__index = Picker
addon.DungeonPickerView = Picker

local cardHeight, gap = 132, 12
Picker.top = 48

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

--- choose(key) opens a dungeon; describe(key) returns what it holds for this
--- character: quests and upgrades, as a list of short texts.
function Picker.new(parent, platform, choose, describe)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    pane:Hide()
    local self = setmetatable(
        { pane = pane, platform = platform, choose = choose, describe = describe, cards = {}, order = {} },
        Picker
    )
    self.filters = Theme.segmented(pane, {
        { "suited", L.dungeonFilters.suited },
        { "all", L.dungeonFilters.all },
        { "raid", L.dungeonFilters.raid },
    }, function(key)
        self:filter(key)
    end, 34)
    self.filters:SetPoint("TOPLEFT")
    self.note = Theme.text(pane, "body", colors.muted)
    self.note:SetPoint("TOPLEFT", 0, -Picker.top - 4)
    self.note:SetPoint("RIGHT", -22, 0)
    self.note:SetWordWrap(true)
    self.scroll = Widgets.scrollFrame(pane)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -Picker.top)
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
    Theme.inside(card.cover, card)
    local top = CreateFrame("Frame", nil, card)
    top:SetAllPoints()
    top:SetFrameLevel((card:GetFrameLevel() or 1) + 4)
    card.edges = Theme.roundLine(top, colors.divider)
    card.name = Theme.text(top, "bar", colors.goldBright)
    card.name:SetPoint("BOTTOMLEFT", 14, 30)
    card.name:SetPoint("BOTTOMRIGHT", -10, 30)
    card.name:SetWordWrap(false)
    card.info = Theme.text(top, "body", colors.railText)
    card.info:SetPoint("BOTTOMLEFT", 14, 12)
    card.info:SetPoint("BOTTOMRIGHT", -10, 12)
    card.info:SetWordWrap(false)
    card:SetScript("OnEnter", function()
        Theme.setOutline(card.edges, colors.goldBright)
    end)
    card:SetScript("OnLeave", function()
        Theme.setOutline(card.edges, colors.divider)
    end)
    card:SetScript("OnClick", function()
        self.choose(card.key)
    end)
    self.cards[index] = card
    return card
end

--- The dungeons that suit the character's level.
function Picker:suited()
    return self.shelves and self.shelves[1] or {}
end

--- recommended: dungeon keys in the order the addon advises them.
function Picker:show(level, recommended)
    if level ~= self.level or not self.shelves then
        self.level, self.shelves = level, Model.shelves(level)
        self.chosen = nil
    end
    local rank = {}
    for index, key in ipairs(recommended or {}) do
        rank[key] = rank[key] or index
    end
    self.rank = rank
    self.pane:Show()
    self:filter(self.chosen or (#self.shelves[1] > 0 and "suited" or "all"), true)
end

function Picker:filter(key, keep)
    local shelves, order = self.shelves, {}
    self.chosen = key
    self.filters.select(key)
    local wanted = key == "suited" and { 1 } or key == "raid" and { 3 } or { 1, 2, 3 }
    for _, index in ipairs(wanted) do
        for _, entry in ipairs(shelves[index]) do
            order[#order + 1] = entry
        end
    end
    -- The advised ones first, then by level as the catalogue has them.
    local place = {}
    for index, entry in ipairs(order) do
        place[entry.key] = (key == "suited" and self.rank[entry.key] or 1000) + index / 1000
    end
    table.sort(order, function(a, b)
        return place[a.key] < place[b.key]
    end)
    if not keep then
        self.scroll:SetVerticalScroll(0)
    end
    -- Too low for all of them: the first one to come.
    local none = #order == 0
    if none then
        local first, range = Catalogue.forLevel(self.level or 1)
        for _, entry in ipairs(Catalogue.journal()) do
            order[1] = entry.key == first and entry or order[1]
        end
        local name = first and Widgets.display(Catalogue.name(self.platform, first))
        Theme.setText(self.note, first and L.dungeonNoneSuited:format(name, range[1]) or "")
    end
    self.none = none
    self.note:SetShown(none)
    self.order = order
    self:layout()
end

function Picker:arrange(width, height)
    self.width, self.height = width - 22, math.max(cardHeight, height - Picker.top)
    if self.pane:IsShown() then
        self:layout()
    end
end

function Picker:layout()
    if not self.width or not self.shelves then
        return
    end
    -- The note takes one line, two in a small window.
    local note = self.none and math.max(18, math.ceil(self.note:GetStringHeight() or 0)) + 16 or 0
    self.scroll:SetPoint("TOPLEFT", 0, -Picker.top - note)
    local columns = self.width >= 760 and 3 or 2
    local width = math.floor((self.width - (columns - 1) * gap) / columns)
    self.lines = {}
    for index, entry in ipairs(self.order) do
        local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
        self.lines[index] =
            { entry = entry, x = column * (width + gap), y = row * (cardHeight + gap), width = width }
    end
    local rows = math.ceil(#self.order / columns)
    local height = rows * (cardHeight + gap)
    self.scroll.content:SetSize(self.width, math.max(1, height))
    -- A shorter list than the one scrolled before starts from its top.
    if (self.scroll:GetVerticalScroll() or 0) > math.max(0, height - self.height) then
        self.scroll:SetVerticalScroll(0)
    end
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
            end
            local parts = { Picker.levels(entry) or L.dungeonLootRaid }
            if entry.raid and entry.low > 0 then
                parts[#parts + 1] = L.dungeonLootRaid
            end
            for _, text in ipairs(self.describe(entry.key)) do
                parts[#parts + 1] = text
            end
            if #parts == 1 then
                parts[2] = Picker.bosses(entry.key)
            end
            Theme.fitText(card.info, table.concat(parts, " · "), "body", line.width - 24)
            card:Show()
        end
    end
    for index = used + 1, #self.cards do
        self.cards[index]:Hide()
    end
end
