local _, addon = ...
local L, Theme, Widgets, Art = addon.L, addon.Theme, addon.Widgets, addon.Art
local colors, Parts = Theme.colors, addon.WishParts
local Road = addon.WishRoad
-- Obiettivi › Percorso: where to go to get the followed pieces and, when asked,
-- the best ones of the build. On top the twelve places, then the next step
-- with its pieces, the steps after it and what goes on meanwhile.
local View = {}
View.__index = View
addon.WishRoadView = View

local iconSize, bandHeight, pieceHeight, rowHeight = 50, 72, 58, 62
local gap, title, footer = 10, 32, 52
-- Lists that can grow show this many and say how many are left.
local mostPieces, mostIcons, mostAside, mostRecent, mostSkipped = 9, 5, 6, 3, 3

local function fit(button)
    button:SetWidth(math.ceil(Theme.textWidth(button.label, 7)) + 32)
end

local function pieces(number)
    return number == 1 and L.wish.pieceOne or L.wish.pieces:format(number)
end

local function buildNext(self)
    local card = CreateFrame("Frame", nil, self.scroll.content)
    Theme.rectangle(card, Parts.ground):SetAllPoints()
    card.band = addon.PageParts.band(card, self.core, bandHeight, 0.4)
    card.band:SetPoint("TOPLEFT")
    card.band:SetPoint("TOPRIGHT")
    local top = card.band.top
    card.frame = CreateFrame("Frame", nil, card)
    card.frame:SetAllPoints()
    card.frame:SetFrameLevel((top:GetFrameLevel() or 1) + 2)
    Theme.outline(card.frame, colors.success, 2, 0, "OVERLAY")
    card.badge = Parts.badge(top, 30)
    card.badge:SetPoint("LEFT", 16, 0)
    card.badge:set(1)
    card.name = Parts.line(top, "bar", colors.goldBright)
    card.name:SetPoint("LEFT", 60, 10)
    card.name:SetPoint("RIGHT", -12, 10)
    card.meta = Parts.line(top, "body", colors.railText)
    card.meta:SetPoint("LEFT", 60, -12)
    card.meta:SetPoint("RIGHT", -12, -12)
    card.pieces = {}
    card.enter = Theme.actionButton(card, "primary", "", 120, function()
        card.enter.run()
    end, 30)
    card.enter:SetPoint("BOTTOMRIGHT", -14, 12)
    card.group = Theme.actionButton(card, "secondary", L.wish.group, 120, function()
        self.go.group(card.step.dungeon)
    end, 30)
    card.group:SetPoint("RIGHT", card.enter, "LEFT", -10, 0)
    -- Who else looks for something there.
    card.seek = CreateFrame("Frame", nil, card)
    card.seek:SetPoint("BOTTOMLEFT", 14, 12)
    card.seek:SetPoint("RIGHT", card.group, "LEFT", -10, 0)
    card.seek:SetHeight(30)
    card.seek:EnableMouse(true)
    local dot = Theme.icon(card.seek, "dot", 12, colors.successText)
    dot:SetPoint("LEFT")
    card.seek.text = Parts.line(card.seek, "body", colors.text)
    card.seek.text:SetPoint("LEFT", 18, 0)
    card.seek.text:SetPoint("RIGHT")
    Theme.hint(card.seek, function()
        return L.wish.seekers, Parts.seekerLines(self.core, card.seekers)
    end)
    return card
end

local function buildPiece(self, parent)
    local piece = CreateFrame("Frame", nil, parent)
    piece:SetHeight(pieceHeight)
    piece.icon = Parts.icon(piece, 42, self.go.piece)
    piece.icon:SetPoint("LEFT", 0, 0)
    piece.name = Parts.line(piece, "body", colors.text)
    piece.name:SetPoint("LEFT", 52, 9)
    piece.name:SetPoint("RIGHT", -4, 9)
    piece.text = Parts.line(piece, "meta", colors.secondary)
    piece.text:SetPoint("LEFT", 52, -10)
    piece.text:SetPoint("RIGHT", -4, -10)
    function piece.set(_, fact)
        piece.icon:set(fact.id)
        Theme.fitText(piece.name, Parts.name(self.core, fact.id), "body")
        piece.name:SetTextColor(unpack(Parts.quality(fact.id)))
        local text = Parts.source(self.core, fact)
        Theme.setText(piece.text, fact.target and L.wish.forSet:format(text) or text)
    end
    return piece
end

local function buildRow(self)
    local row = CreateFrame("Button", nil, self.scroll.content)
    row:SetHeight(rowHeight)
    Theme.rectangle(row, Parts.ground):SetAllPoints()
    row.band = addon.PageParts.band(row, self.core, rowHeight)
    row.band:SetPoint("TOPLEFT")
    row.band:SetWidth(130)
    row.over = CreateFrame("Frame", nil, row)
    row.over:SetAllPoints()
    row.over:SetFrameLevel((row.band.top:GetFrameLevel() or 1) + 2)
    row.edges = Theme.outline(row.over, colors.panelEdge)
    row.badge = Parts.badge(row.over, 28)
    row.badge:SetPoint("LEFT", 14, 0)
    row.name = Parts.line(row.over, "body", colors.text)
    row.meta = Parts.line(row.over, "meta", colors.secondary)
    row.more = Parts.line(row.over, "meta", colors.muted)
    row.more:SetPoint("RIGHT", -12, 0)
    row.icons = {}
    for index = 1, mostIcons do
        row.icons[index] = Parts.icon(row.over, 38, self.go.piece)
    end
    row:SetScript("OnClick", function()
        self:openStep(row.step)
    end)
    row:SetScript("OnEnter", function()
        Theme.setOutline(row.edges, colors.gold)
    end)
    row:SetScript("OnLeave", function()
        Theme.setOutline(row.edges, colors.panelEdge)
    end)
    return row
end

-- A piece before the raids that is not worth it, beside the one that comes.
local function buildSkipped(self)
    local card = CreateFrame("Frame", nil, self.scroll.content)
    card:SetHeight(118)
    Theme.rectangle(card, Parts.ground):SetAllPoints()
    Theme.outline(card, colors.panelEdge)
    card.first = Parts.icon(card, 36, self.go.piece)
    card.first:SetPoint("TOPLEFT", 10, -10)
    if card.first.itemIcon.SetDesaturated then
        card.first.itemIcon:SetDesaturated(true)
    end
    card.first.itemIcon:SetAlpha(0.45)
    Theme.icon(card, "right", 14, colors.gold):SetPoint("TOPLEFT", 51, -21)
    card.second = Parts.icon(card, 36, self.go.piece)
    card.second:SetPoint("TOPLEFT", 70, -10)
    card.name = Parts.line(card, "body", colors.text)
    card.name:SetPoint("TOPLEFT", 116, -11)
    card.name:SetPoint("RIGHT", -8, 0)
    card.place = Parts.line(card, "meta", colors.secondary)
    card.place:SetPoint("TOPLEFT", 116, -30)
    card.place:SetPoint("RIGHT", -8, 0)
    card.why = Parts.line(card, "meta", colors.secondary)
    card.why:SetPoint("TOPLEFT", 10, -56)
    card.why:SetPoint("RIGHT", -8, 0)
    card.want = Theme.actionButton(card, "secondary", L.wish.anyway, 150, function()
        self.go.want(card.id, true)
    end, 28)
    card.want:SetPoint("BOTTOMRIGHT", -10, 10)
    function card.set(_, row)
        card.id = row.id
        card.first:set(row.id)
        card.second:set(row.instead)
        Theme.fitText(card.name, Parts.name(self.core, row.instead), "body")
        card.name:SetTextColor(unpack(Parts.quality(row.instead)))
        Theme.setText(card.place, Parts.place(self.core, self.facts(row.instead)))
        Theme.setText(card.why, L.wish.skippedWhy)
    end
    return card
end

--- `anchor` is the row of the tabs: the count and the choice share it.
function View.new(core, parent, anchor, go)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    local self = setmetatable({ core = core, go = go, pane = pane, anchor = anchor }, View)
    self.choice = Theme.segmentedBar(pane, anchor:GetHeight(), function(mode)
        core.settings.wishMode = mode ~= "own" and mode or nil
        self.scroll:SetVerticalScroll(0)
        self.go.reread()
    end)
    local items = {}
    for index, mode in ipairs(Road.modes) do
        items[index] = { mode, L.wish.modes[mode] }
    end
    self.choice:set(items)
    for mode, control in pairs(self.choice.buttons) do
        Theme.hint(control, L.wish.modes[mode], { L.wish.modeHints[mode] })
    end
    self.count = Parts.line(pane, "body", colors.goldTitle)
    self.scroll = Widgets.scrollFrame(pane)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    self.places = {}
    for index = 1, addon.Wishes.limit do
        local icon = Parts.icon(content, iconSize, go.piece)
        icon.plus = Theme.text(icon, "bar", colors.muted)
        icon.plus:SetPoint("CENTER")
        icon.plus:SetText("+")
        icon:HookScript("OnClick", function()
            if not icon.id then
                go.list()
            end
        end)
        Theme.hint(icon, function()
            return not icon.id and L.wish.slotFree or nil
        end)
        self.places[index] = icon
    end
    self.note = Theme.text(content, "body", colors.secondary)
    self.note:SetWordWrap(true)
    self.toList = Theme.actionButton(content, "secondary", L.wish.toList, 170, go.list, 30)
    self.nextTitle, self.laterTitle = Parts.title(content, L.wish.next), Parts.title(content, L.wish.later)
    self.laterCount = Parts.line(content, "body", colors.muted)
    self.laterCount:SetPoint("LEFT", self.laterTitle, "RIGHT", 8, -1)
    self.asideTitle = Parts.title(content, L.wish.meanwhile)
    self.asideMore = Parts.line(content, "meta", colors.muted)
    self.recentTitle = Parts.title(content, L.wish.recent)
    self.skippedTitle = Parts.title(content, L.wish.skipped)
    self.next = buildNext(self)
    self.rows, self.aside, self.recent, self.skips = {}, {}, {}, {}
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

function View:mode()
    local mode = self.core.settings and self.core.settings.wishMode
    return (mode == "pre" or mode == "raid") and mode or "own"
end

--- `known` is the comparison of the player (Squads.fit), `cache` the facts of
--- the pieces and `facts(id)` the same, read when missing.
function View:refresh(known, cache, facts)
    self.facts, self.known = facts, known
    self.road = Road.read(self.core, self:mode(), known, cache)
    self:draw()
end

function View:openStep(step)
    if step.dungeon then
        (step.raid and self.go.guide or self.go.dungeon)(step.dungeon)
    else
        self.go.piece(step.pieces[1].id)
    end
end

-- What a step says beside its name, and whether it is good news.
function View:about(step, short)
    local W, gate, parts = L.wish, step.gate, {}
    if step.opens then
        parts[1] = W.opens:format(Parts.place(self.core, { dungeon = step.opens }))
        if short then
            return parts[1], true
        end
    end
    local count = pieces(#step.pieces)
    table.insert(
        parts,
        1,
        not short and step.dungeon and not step.raid and W.inDungeon:format(count) or count
    )
    if not short and step.quest then
        parts[#parts + 1] = W.chainHere
    end
    if step.reals then
        parts[#parts + 1] = W.realsHere:format(step.reals)
    end
    if step.raid then
        parts[#parts + 1] = W.raid
    elseif not short and step.effort then
        parts[#parts + 1] = L.equipmentEffortShort[step.effort]
    end
    if step.later then
        parts[#parts + 1] = W.fromLevel:format(gate.level)
    elseif gate.need then
        parts[#parts + 1] = (gate.need.own and W.needOwn or W.needGroup):format(gate.need.title)
    elseif gate.access then
        parts[#parts + 1] = W.needAccess
    end
    return table.concat(parts, " · ")
end

local function subject(step)
    return step.dungeon and Art.dungeonSubject(step.dungeon) or { zone = step.zone }
end

local function picture(band, step)
    if band.subject ~= step.key then
        band.subject, band.file = step.key, nil
        band.art:set(subject(step))
    end
end

function View:drawNext(step)
    local card, go = self.next, self.go
    card.step = step
    picture(card.band, step)
    Theme.setText(card.name, Parts.place(self.core, step))
    Theme.setText(card.meta, (self:about(step)))
    card.shown = math.min(#step.pieces, mostPieces)
    Parts.pool(card.pieces, card.shown, function()
        return buildPiece(self, card)
    end)
    for index = 1, card.shown do
        card.pieces[index]:set(step.pieces[index])
    end
    local caption, run
    if step.raid then
        caption, run = L.wish.raidGuide, function()
            go.guide(step.dungeon)
        end
    elseif step.dungeon and addon.DungeonEntrance.data(step.dungeon) then
        caption, run = L.wish.enter, function()
            go.enter(step.dungeon)
        end
    else
        caption, run = L.wish.open, function()
            self:openStep(step)
        end
    end
    Theme.setText(card.enter, caption)
    fit(card.enter)
    card.enter.run = run
    card.group:SetShown(
        step.dungeon ~= nil and not step.raid and go.can ~= nil and go.can("group", step.dungeon) == true
    )
    fit(card.group)
    card.seekers = step.dungeon and self.core.wishes:seekersIn(step.dungeon) or {}
    card.seek:SetShown(#card.seekers > 0)
    card.seek:SetPoint("RIGHT", card.group:IsShown() and card.group or card.enter, "LEFT", -10, 0)
    Theme.setText(card.seek.text, Parts.seeking(card.seekers))
end

function View:drawRow(row, step, number)
    row.step = step
    picture(row.band, step)
    row.badge:set(number)
    Theme.setText(row.name, Parts.place(self.core, step))
    local text, good = self:about(step, true)
    Theme.setText(row.meta, text)
    row.meta:SetTextColor(unpack(good and colors.successText or colors.secondary))
end

-- The button of a piece that waits for no trip.
function View:asideButton(fact)
    local go, way = self.go, fact.way
    if way and way.effort == "guild" then
        return {
            L.wish.order,
            function()
                go.order(fact.id)
            end,
        }
    elseif way and way.kind == "reputation" and type(way.data) == "table" then
        local faction = way.data.number
        if go.can and go.can("reputation", faction) then
            return {
                L.wish.open,
                function()
                    go.reputation(faction)
                end,
            }
        end
    end
    return {
        L.wish.open,
        function()
            go.piece(fact.id)
        end,
    }
end

function View:drawSide(road)
    local core, content, go = self.core, self.scroll.content, self.go
    local count = math.min(#road.meanwhile, mostAside)
    local function card()
        return Parts.card(content, core, go.piece)
    end
    Parts.pool(self.aside, count, card)
    for index = 1, count do
        local fact = road.meanwhile[index]
        self.aside[index]:set({
            id = fact.id,
            text = Parts.source(core, fact),
            button = self:asideButton(fact),
        })
    end
    self.asideTitle:SetShown(count > 0)
    local left = #road.meanwhile - count
    self.asideMore:SetShown(left > 0)
    Theme.setText(self.asideMore, left > 0 and "+" .. pieces(left) or "")
    -- What was saved and rests, while there is a free place.
    local recent = {}
    for _, row in ipairs(#core.wishes:followed() < addon.Wishes.limit and core.wishes:list() or {}) do
        if not row.followed and #recent < mostRecent then
            recent[#recent + 1] = row.id
        end
    end
    Parts.pool(self.recent, #recent, card)
    self.recentTitle:SetShown(#recent > 0)
    for index, id in ipairs(recent) do
        self.recent[index]:set({
            id = id,
            text = Parts.source(core, self.facts(id)),
            button = {
                L.wish.guide,
                function()
                    go.follow(id)
                end,
            },
        })
    end
    local skipped = math.min(#road.skipped, mostSkipped)
    Parts.pool(self.skips, skipped, function()
        return buildSkipped(self)
    end)
    self.skippedTitle:SetShown(skipped > 0)
    for index = 1, skipped do
        self.skips[index]:set(road.skipped[index])
    end
end

function View:draw()
    local road, followed = self.road, self.core.wishes:followed()
    if not road then
        return
    end
    self.choice:select(self:mode())
    local numbers = Road.numbers(road)
    for index, icon in ipairs(self.places) do
        local id = followed[index]
        icon:set(id, id and numbers[id])
        icon.plus:SetShown(id == nil)
        if not id then
            Theme.setOutline(icon.edges, colors.dividerStrong)
        end
    end
    local first = road.steps[1]
    local note
    if road.unread then
        note = L.goalsOwnState[self.known and self.known.state or "reading"]
    elseif not first then
        note = #road.meanwhile > 0 and L.wish.noTravel
            or self:mode() ~= "own" and L.wish.doneAll
            or L.wish.noPlace
    end
    self.note:SetShown(note ~= nil)
    Theme.setText(self.note, note or "")
    self.toList:SetShown(road.total == 0 and not road.unread and self:mode() == "own")
    self.next:SetShown(first ~= nil)
    self.nextTitle:SetShown(first ~= nil)
    if first then
        self:drawNext(first)
    end
    local later = math.max(0, #road.steps - 1)
    self.laterTitle:SetShown(later > 0)
    self.laterCount:SetShown(later > 0)
    Theme.setText(self.laterCount, later == 1 and L.wish.laterOne or L.wish.laterMany:format(later))
    Parts.pool(self.rows, later, function()
        return buildRow(self)
    end)
    for index = 1, later do
        self:drawRow(self.rows[index], road.steps[index + 1], index + 1)
    end
    self:drawSide(road)
    self:arrange()
end

-- The count and the choice beside the tabs, or under them. Returns the height
-- they take.
function View:arrangeBar()
    local bar = self.anchor:GetHeight()
    local room = (self.pane:GetWidth() or 0) - self.anchor:GetWidth() - self.choice:GetWidth() - 14
    local tight = room < 12
    self.choice:ClearAllPoints()
    self.choice:SetPoint("TOPRIGHT", -14, tight and -bar - 10 or 0)
    self.count:ClearAllPoints()
    local text = L.wish.progress:format(#self.core.wishes:followed(), addon.Wishes.limit)
    Theme.setText(self.count, text)
    if tight then
        self.count:SetPoint("TOPLEFT", 0, -bar - 18)
    else
        self.count:SetPoint("LEFT", self.anchor, "RIGHT", 6, 0)
        self.count:SetWidth(math.max(1, room - 12))
        self.count:SetJustifyH("CENTER")
        if Theme.textWidth(self.count, 7) > room - 12 then
            Theme.setText(self.count, "")
        end
    end
    return bar + 12 + (tight and bar + 10 or 0)
end

function View:arrangeNext(width)
    local card = self.next
    local columns = width >= 520 and 3 or width >= 360 and 2 or 1
    columns = math.min(columns, math.max(1, card.shown))
    local each = math.floor((width - 28) / columns)
    for index = 1, card.shown do
        local piece = card.pieces[index]
        piece:ClearAllPoints()
        piece:SetPoint(
            "TOPLEFT",
            14 + (index - 1) % columns * each,
            -bandHeight - 8 - math.floor((index - 1) / columns) * pieceHeight
        )
        piece:SetWidth(each)
    end
    local height = bandHeight + 8 + math.ceil(card.shown / columns) * pieceHeight + footer
    card:SetSize(width, height)
    return height
end

function View.arrangeRow(_, row, width)
    local step = row.step
    local most = width >= 560 and mostIcons or width >= 420 and 3 or 1
    local count = math.min(#step.pieces, most)
    local left = #step.pieces - count
    Theme.setText(row.more, left > 0 and "+" .. left or "")
    local x = left > 0 and 40 or 12
    for index, icon in ipairs(row.icons) do
        icon:SetShown(index <= count)
        if index <= count then
            icon:set(step.pieces[index].id)
            icon:ClearAllPoints()
            icon:SetPoint("RIGHT", -(x + (count - index) * 45), 0)
        end
    end
    local taken = x + count * 45 + 4
    for text, y in pairs({ [row.name] = 9, [row.meta] = -10 }) do
        text:ClearAllPoints()
        text:SetPoint("LEFT", 142, y)
        text:SetPoint("RIGHT", -taken, y)
    end
    row:SetWidth(width)
end

function View:arrange()
    local top = self:arrangeBar()
    self.scroll:SetPoint("TOPLEFT", 0, -top)
    local width = self.scroll:GetWidth() or 0
    if width <= 0 or not self.road then
        return
    end
    local content = self.scroll.content
    content:SetWidth(width)
    local function put(region, x, y, size)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
        if size then
            region:SetWidth(size)
        end
    end
    local count = #self.places
    local size = math.min(iconSize, math.floor((width - 12 - (count - 1) * 8) / count))
    local space = (width - 12 - count * size) / (count - 1)
    for index, icon in ipairs(self.places) do
        icon:resize(size)
        put(icon, 2 + math.floor((index - 1) * (size + space)), 2)
    end
    local start = size + 22
    -- Two columns, or everything in one in a narrow window.
    local wide = width >= 800
    local main = wide and math.floor((width - 20) * 0.66) or width
    local side = wide and width - main - 20 or width
    local y = start
    if self.note:IsShown() then
        put(self.note, 0, y, main)
        y = y + math.ceil(self.note:GetStringHeight() or 18) + 12
        if self.toList:IsShown() then
            put(self.toList, 0, y)
            y = y + 42
        end
    end
    if self.next:IsShown() then
        put(self.nextTitle, 0, y)
        put(self.next, 0, y + title)
        y = y + title + self:arrangeNext(main) + 18
    end
    if self.laterTitle:IsShown() then
        put(self.laterTitle, 0, y)
        y = y + title
        for _, row in ipairs(self.rows) do
            if row:IsShown() then
                put(row, 0, y)
                self:arrangeRow(row, main)
                y = y + rowHeight + gap
            end
        end
    end
    local bottom = y
    local x = wide and main + 20 or 0
    y = wide and start or y + 8
    for _, block in ipairs({
        { self.asideTitle, self.aside, self.asideMore },
        { self.skippedTitle, self.skips },
        { self.recentTitle, self.recent },
    }) do
        if block[1]:IsShown() then
            put(block[1], x, y)
            y = y + title
            for _, card in ipairs(block[2]) do
                if card:IsShown() then
                    put(card, x, y, side)
                    if card.fit then
                        card:fit()
                    end
                    y = y + card:GetHeight() + gap
                end
            end
            if block[3] and block[3]:IsShown() then
                put(block[3], x, y)
                y = y + 22
            end
            y = y + 8
        end
    end
    Widgets.fitScroll(self.scroll, math.max(bottom, y))
end
