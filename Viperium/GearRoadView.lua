local _, addon = ...
local L, Theme, Widgets, Art = addon.L, addon.Theme, addon.Widgets, addon.Art
local colors, display = Theme.colors, addon.Widgets.display
local Road = addon.GearRoad

-- Obiettivi › Equipaggiamento: the road to the best pieces with the raids, in
-- pictures. On top one icon for each place, below where the missing pieces are
-- (without a raid first, then the raids) and, for the place chosen, the steps
-- from the worn piece to the last one.
local View = {}
addon.GearRoadView = View

local coverHeight, stepHeight, faceSize, stepIcon = 96, 158, 62, 54
local arrowWidth, cardGap, stepTitle = 34, 14, 40
local dark = Theme.hex("#10150F")
local faint = { 0.42, 0.45, 0.41, 0.8 }
-- The look of each state: outline, sign and its colour.
local looks = {
    raid = { colors.goldTitle, "diamond" },
    pre = { colors.success, "check" },
    missing = { faint },
}

local function line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    return text
end

local function mark(parent, size)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetSize(size, size)
    Theme.disc(badge, size, dark, "ARTWORK", 0):SetPoint("CENTER")
    badge.fill = Theme.disc(badge, size - 3, colors.gold, "ARTWORK", 1)
    badge.fill:SetPoint("CENTER")
    badge.sign = Theme.icon(badge, "check", size - 8, dark)
    badge.sign:SetDrawLayer("OVERLAY")
    badge.sign:SetPoint("CENTER")
    function badge.set(_, state)
        local look = looks[state]
        badge:SetShown(look ~= nil and look[2] ~= nil)
        if look and look[2] then
            badge.fill:SetVertexColor(unpack(look[1]))
            Theme.setIcon(badge.sign, look[2], dark)
        end
    end
    return badge
end

-- An item icon with its state; a click chooses its place.
local function gear(parent, size, onClick)
    local slot = Theme.itemSlot(parent, size)
    slot.compareTooltip = true
    slot.glow = Theme.outline(slot, colors.goldBright, 2, -3, "OVERLAY")
    slot.badge = mark(slot, 18)
    slot.badge:SetPoint("CENTER", slot, "BOTTOMRIGHT", -2, 2)
    if onClick then
        slot:SetScript("OnClick", function()
            onClick(slot.place)
        end)
    end
    function slot.resize(_, value)
        slot:SetSize(value, value)
        slot.itemIcon:SetSize(value - 2, value - 2)
    end
    --- `state` is a key of `looks`; `dim` greys the icon of a piece not owned.
    function slot.set(_, id, state, dim, chosen)
        Theme.setItemSlot(slot, id)
        local look = state and looks[state]
        if look then
            Theme.setOutline(slot.edges, look[1])
        end
        slot.badge:set(state)
        if slot.itemIcon.SetDesaturated then
            slot.itemIcon:SetDesaturated(dim and true or false)
        end
        slot.itemIcon:SetAlpha(dim and 0.45 or 1)
        Theme.showOutline(slot.glow, chosen and true or false)
    end
    return slot
end

local function itemName(self, id)
    return display(addon.NameCatalog.itemName(self.core.platform, id) or L.pickerUnknownItem)
end

-- Where a piece is, read once for each: the lists of the ways are long.
function View:where(id)
    local known = self.wheres[id]
    if not known then
        known = Road.where(self.core, id, true)
        self.wheres[id] = known
    end
    return known
end

local function buildCard(self, index)
    local content = self.scroll.content
    local card = CreateFrame("Frame", nil, content)
    Theme.rectangle(card, Theme.hex("#0E1411")):SetAllPoints()
    card.cover = addon.PageParts.band(card, self.core, coverHeight)
    card.cover:SetPoint("TOPLEFT")
    card.cover:SetPoint("TOPRIGHT")
    local top = card.cover.top
    card.edges = Theme.outline(top, colors.frame)
    card.border = Theme.outline(card, index == 1 and colors.success or colors.frame)
    local control = CreateFrame("Button", nil, top)
    control:SetAllPoints()
    Theme.rectangle(control, colors.hover, "HIGHLIGHT"):SetAllPoints()
    control:SetScript("OnClick", function()
        if card.key then
            self.go.guide(card.key)
        else
            self.go.equipment()
        end
    end)
    control:SetScript("OnEnter", function()
        Theme.showTooltip(control, card.key and L.goalsGuide or L.goalsAll)
    end)
    control:SetScript("OnLeave", Theme.hideTooltip)
    card.count = line(control, "panel", colors.text)
    card.count:SetPoint("BOTTOMRIGHT", -12, 9)
    card.name = line(control, "panel", colors.goldBright)
    card.name:SetPoint("BOTTOMLEFT", 12, 9)
    card.name:SetPoint("RIGHT", card.count, "LEFT", -8, 0)
    card.done = Theme.text(card, "body", colors.successText)
    card.done:SetPoint("TOPLEFT", card.cover, "BOTTOMLEFT", 14, -16)
    card.slots = {}
    return card
end

local function buildStep(self)
    local step = CreateFrame("Frame", nil, self.scroll.content)
    step:SetHeight(stepHeight)
    Theme.rectangle(step, Theme.hex("#0E1411")):SetAllPoints()
    step.edges = Theme.outline(step, colors.frame)
    step.label = line(step, "meta", colors.muted)
    step.label:SetPoint("TOPLEFT", 14, -11)
    step.icon = gear(step, stepIcon)
    step.icon:SetPoint("TOPLEFT", 14, -36)
    step.name = Theme.text(step, "body", colors.text)
    step.name:SetWordWrap(true)
    step.name:SetMaxLines(2)
    step.name:SetPoint("TOPLEFT", 14 + stepIcon + 12, -34)
    step.place = Theme.text(step, "meta", colors.secondary)
    step.place:SetWordWrap(true)
    step.place:SetMaxLines(2)
    step.place:SetPoint("TOPLEFT", step.name, "BOTTOMLEFT", 0, -5)
    step.face = addon.BossPortrait.new(step, faceSize)
    step.face:SetPoint("TOPRIGHT", -14, -32)
    step.button = Theme.actionButton(step, "secondary", "", 130, function()
        step.open()
    end, 30)
    step.button:SetPoint("BOTTOMRIGHT", -14, 12)
    step.arrow = Theme.icon(step, "right", 26, colors.gold)
    return step
end

--- `anchor` is the row of the tabs: the counts share it.
function View.new(core, parent, anchor, go)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT")
    pane:SetPoint("BOTTOMRIGHT")
    local self = setmetatable({ core = core, go = go, pane = pane, wheres = {} }, { __index = View })
    self.build = line(pane, "body", colors.goldTitle)
    self.build:SetPoint("LEFT", anchor, "RIGHT", 18, 0)
    self.counts = {}
    local previous
    for _, state in ipairs({ "missing", "pre", "raid" }) do
        local label = line(pane, "body", colors.text)
        if previous then
            label:SetPoint("RIGHT", previous, "LEFT", -20, 0)
        else
            label:SetPoint("RIGHT", pane, "TOPRIGHT", -14, -math.floor(anchor:GetHeight() / 2))
        end
        local sign
        if looks[state][2] then
            sign = mark(pane, 18)
            sign:set(state)
        else
            sign = Theme.icon(pane, "ring", 16, colors.muted)
        end
        sign:SetPoint("RIGHT", label, "LEFT", -6, 0)
        self.counts[state], previous = { label = label, sign = sign }, sign
    end
    self.build:SetPoint("RIGHT", previous, "LEFT", -14, 0)
    self.scroll = Widgets.scrollFrame(pane)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -anchor:GetHeight() - 14)
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    self.note = Theme.text(content, "body", colors.secondary)
    self.note:SetWordWrap(true)
    self.all = Theme.actionButton(content, "secondary", L.goalsAll, 200, function()
        go.equipment()
    end, 30)
    self.icons, self.cards, self.steps = {}, {}, {}
    self.pick = function(slot)
        self.chosen = slot
        self:draw()
    end
    for index = 1, #addon.PreRaidData.slots do
        self.icons[index] = gear(content, 50, self.pick)
    end
    for index = 1, #addon.Squads.order + 1 do
        self.cards[index] = buildCard(self, index)
    end
    for index = 1, 3 do
        self.steps[index] = buildStep(self)
    end
    self.title = line(content, "bar", colors.goldTitle)
    self.scroll:HookScript("OnSizeChanged", function()
        if pane:IsVisible() then
            self:arrange()
        end
    end)
    return self
end

function View:SetShown(shown)
    self.pane:SetShown(shown)
end

--- Reads the road again; `known` is the comparison of the player (Squads.fit).
function View:refresh(known)
    local core = self.core
    local fit = known.state == "read" and known.fit or nil
    local build = fit and fit.build or known.state == "level" and known.build or nil
    self.list, self.fit = nil, fit
    if build then
        local profile = core.profiles and core.profiles:localProfile(core.character)
        local worn = {}
        for slot, piece in pairs(profile and profile.equipment or {}) do
            worn[slot] = type(piece) == "table" and piece.id or nil
        end
        self.list, self.totals = Road.read(build, worn, function(id)
            return addon.ItemSteps.owned(core, id)
        end, fit)
        self.places = Road.places(self.list, function(id)
            return self:where(id)
        end)
        local name = addon.PreRaid.buildName(build)
        Theme.setText(
            self.build,
            fit and L.goalsBuild:format(name, fit.percent) or L.goalsAtLevel:format(name)
        )
    else
        Theme.setText(self.build, "")
        Theme.setText(self.note, L.goalsOwnState[known.state])
    end
    self:draw()
end

-- The two lines on where a piece is: who gives it and the place.
function View:source(id)
    local core, found = self.core, self:where(id)
    if not found.way then
        return L.goalsPlaces[addon.PreRaidData.places[id]] or ""
    end
    local dungeon = found.dungeon and display(addon.DungeonCatalogue.name(core.platform, found.dungeon) or "")
    local data = found.way.data
    local text = found.npc and display(addon.GameNames.source(data))
        or addon.EquipmentChoices.place(core, id, found.way)
    return dungeon and dungeon ~= text and text .. "\n" .. dungeon or text
end

function View:drawNow(card, stop)
    local id = stop.worn
    card.icon:set(id or stop.pre or stop.raid, not id and "missing" or nil, not id)
    Theme.setText(card.label, L.goalsNow)
    Theme.setText(card.name, id and itemName(self, id) or L.goalsEmpty)
    card.name:SetTextColor(unpack(id and Theme.qualityColor(Theme.itemQuality(id)) or colors.muted))
    Theme.setText(card.place, "")
    Theme.setOutline(card.edges, colors.panelEdge)
    card.pictured = false
    card.face:Hide()
    card.button:Hide()
end

function View:drawStep(card, step)
    local id, found = step.id, self:where(step.id)
    card.icon:set(id, step.owned and (step.kind == "pre" and "pre" or "raid") or nil)
    Theme.setText(card.label, step.next and L.goalsNextStep or L.bisShort[step.kind])
    Theme.setText(card.name, itemName(self, id))
    card.name:SetTextColor(unpack(Theme.qualityColor(Theme.itemQuality(id))))
    Theme.setText(card.place, step.owned and L.goalsHeld[step.owned] or self:source(id))
    Theme.setOutline(card.edges, step.next and colors.success or colors.panelEdge)
    local portrait = not step.owned and found.npc and addon.DungeonData.bossPortraits[found.npc]
    card.pictured = portrait ~= nil and portrait ~= false
    card.face:SetShown(card.pictured)
    if card.pictured then
        addon.BossPortrait.set(card.face, self.core.platform, { kind = "boss", portrait = portrait })
    end
    local caption
    if step.owned then
        caption = nil
    elseif found.raid then
        caption, card.open = L.goalsGuide, function()
            self.go.guide(found.raid)
        end
    elseif found.dungeon and addon.DungeonEntrance.data(found.dungeon) then
        caption, card.open = L.goalsGo, function()
            self.go.enter(found.dungeon)
        end
    elseif found.way then
        caption, card.open = L.helpGuide, function()
            self.go.piece(id)
        end
    end
    card.button:SetShown(caption ~= nil)
    if caption then
        Theme.styleButton(card.button, step.next and "primary" or "secondary")
        Theme.setText(card.button, caption)
        card.button:SetWidth(math.ceil(Theme.textWidth(card.button.label, 7)) + 32)
    end
end

function View:drawCard(card, place, chosen)
    card.key = place.key
    -- The first picture stands for all the dungeons.
    local subject = place.key or "blackrockDepths"
    if card.subject ~= subject then
        card.subject = subject
        card.cover.art:set(Art.dungeonSubject(subject))
    end
    Theme.setText(
        card.name,
        place.key and display(addon.DungeonCatalogue.name(self.core.platform, place.key) or "")
            or L.goalsNoRaid
    )
    Theme.setText(
        card.count,
        not place.key and tostring(#place.stops)
            or #place.stops > 0 and ("%d/%d"):format(place.have, #place.stops)
            or ""
    )
    Theme.setText(card.done, not place.key and #place.stops == 0 and L.goalsNoRaidDone or "")
    for index, entry in ipairs(place.stops) do
        local slot = card.slots[index]
        if not slot then
            slot = gear(card, 44, self.pick)
            card.slots[index] = slot
        end
        slot.place = entry.stop.slot
        slot:set(entry.id, entry.owned and "raid" or nil, false, slot.place == chosen)
        slot:Show()
    end
    for index = #place.stops + 1, #card.slots do
        card.slots[index]:Hide()
    end
    card.shown = #place.stops
end

function View:draw()
    local list = self.list
    self.note:SetShown(not list)
    self.all:SetShown(not list)
    self.title:SetShown(list ~= nil)
    for _, count in pairs(self.counts) do
        count.label:SetShown(list ~= nil)
        count.sign:SetShown(list ~= nil)
    end
    local stop
    for _, entry in ipairs(list or {}) do
        stop = entry.slot == self.chosen and entry or stop
    end
    if list and not stop then
        local slot = Road.first(list, self.fit)
        for _, entry in ipairs(list) do
            stop = entry.slot == slot and entry or stop
        end
    end
    for index, icon in ipairs(self.icons) do
        local entry = list and list[index]
        icon:SetShown(entry ~= nil)
        if entry then
            local id = entry.state == "raid" and entry.raid
                or entry.state == "pre" and (entry.preOwned and entry.pre or entry.worn)
                or entry.pre
                or entry.raid
            icon.place = entry.slot
            icon:set(id, entry.state, entry.state == "missing", entry == stop)
        end
    end
    for index, card in ipairs(self.cards) do
        card:SetShown(list ~= nil)
        if list then
            self:drawCard(card, self.places[index], stop and stop.slot)
        end
    end
    local steps = stop and Road.steps(stop) or {}
    self.stepCount = stop and #steps + 1 or 0
    if stop then
        Theme.setText(self.title, L.goalsSlots[stop.slot] or L.equipmentSlots[stop.slot])
        self:drawNow(self.steps[1], stop)
    end
    for index, card in ipairs(self.steps) do
        card:SetShown(index <= self.stepCount)
        if index > 1 and steps[index - 1] then
            self:drawStep(card, steps[index - 1])
        end
    end
    self:arrange()
end

-- The icons of a card: large when they fit in two rows, else small.
local function arrangeSlots(card, width)
    local size, space = 44, 10
    local columns = math.max(1, math.floor((width - 28 + space) / (size + space)))
    if card.shown > columns * 2 then
        size, space = 30, 7
        columns = math.max(1, math.floor((width - 28 + space) / (size + space)))
    end
    for index = 1, card.shown do
        local slot = card.slots[index]
        slot:resize(size)
        slot:ClearAllPoints()
        slot:SetPoint(
            "TOPLEFT",
            14 + (index - 1) % columns * (size + space),
            -coverHeight - 14 - math.floor((index - 1) / columns) * (size + space)
        )
    end
    return coverHeight + 14 + math.ceil(card.shown / columns) * (size + space) - space + 14
end

function View:arrange()
    local width = self.scroll:GetWidth() or 0
    if width <= 0 then
        return
    end
    local content = self.scroll.content
    content:SetWidth(width)
    -- In a narrow window the signs keep the number and lose the words.
    local wide = width >= 860
    for state, count in pairs(self.counts) do
        local total = self.list and tostring(self.totals[state]) or ""
        Theme.setText(count.label, wide and total .. " " .. L.goalsCounts[state] or total)
    end
    local function put(region, x, y, size)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
        if size then
            region:SetWidth(size)
        end
    end
    if not self.list then
        put(self.note, 0, 4, width)
        local bottom = 4 + math.ceil(self.note:GetStringHeight() or 20) + 12
        put(self.all, 0, bottom)
        Widgets.fitScroll(self.scroll, bottom + 38)
        return
    end
    -- One row for all the places; the glow and the signs stay inside.
    local count = #self.list
    local size = math.min(50, math.floor((width - 13 - (count - 1) * 8) / count))
    local space = math.min(12, (width - 13 - count * size) / math.max(1, count - 1))
    for index = 1, count do
        local icon = self.icons[index]
        icon:resize(size)
        put(icon, 3 + math.floor((index - 1) * (size + space)), 4)
    end
    local y = 4 + size + 24
    local columns = wide and #self.cards or 2
    local cardWidth = math.floor((width - (columns - 1) * cardGap) / columns)
    local tallest = coverHeight + 126
    for _, card in ipairs(self.cards) do
        tallest = math.max(tallest, arrangeSlots(card, cardWidth))
    end
    for index, card in ipairs(self.cards) do
        local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
        put(card, column * (cardWidth + cardGap), y + row * (tallest + cardGap), cardWidth)
        card:SetHeight(tallest)
    end
    y = y + math.ceil(#self.cards / columns) * (tallest + cardGap) + 6
    put(self.title, 0, y)
    y = y + stepTitle - 10
    -- From left to right, or one under the other in a narrow window.
    local shares = 0.7 + (self.stepCount - 1)
    local unit = wide and (width - (self.stepCount - 1) * arrowWidth) / shares or width
    local x = 0
    for index = 1, self.stepCount do
        local step = self.steps[index]
        local own = math.floor(wide and index == 1 and unit * 0.7 or unit)
        put(step, x, y, own)
        local text = own - 14 - stepIcon - 12 - 14 - (step.pictured and faceSize + 10 or 0)
        step.name:SetWidth(text)
        step.place:SetWidth(text)
        step.arrow:SetShown(wide and index < self.stepCount)
        step.arrow:ClearAllPoints()
        step.arrow:SetPoint("LEFT", step, "RIGHT", (arrowWidth - 26) / 2, 0)
        if wide then
            x = x + own + arrowWidth
        else
            y = y + stepHeight + 10
        end
    end
    Widgets.fitScroll(self.scroll, y + (wide and stepHeight or 0) + 6)
end
