local _, addon = ...
local Theme, Widgets, Parts = addon.Theme, addon.Widgets, addon.PadParts
local colors, line = Theme.colors, Parts.line

-- A page made of pictures, for who plays with the joystick: shelves of cards to
-- go through and, large above them, the one where the choice stands, with what
-- A and X do to it. Nothing has to be opened only to know what it is. The page
-- gives the shelves; here they are only drawn.
--
-- shelf = { title, tiles, entries }, with `tiles` low and with an icon instead
-- of a picture. entry = { key, kind, title, text, count, fraction, finished,
-- mark, subject, item, icon, color, label, headline, lines, verb, open,
-- primary = { caption, run } }: from `label` on for the large part, where the
-- title and the text of the card stand if it has none of its own. What is `fresh`
-- blinks, as with the mouse.
local Shelves = {}
Shelves.__index = Shelves
addon.PadShelves = Shelves

local heroHeight, artHeight, artShare = 190, 330, 0.78
local headHeight, gap, shelfGap, namesHeight = 34, 14, 16, 50
local cardHeight, cardColumns, tileHeight, tileColumns = 146, 5, 74, 3

-- The large part -----------------------------------------------------------------

local function buildHero(self)
    local pane = self.pane
    self.art = addon.Art.banner(pane, self.core.platform, Theme.hex("#141B18"), true)
    -- Under the bar, which has no ground of its own on the whole screen.
    self.art:SetFrameLevel((self.frame:GetFrameLevel() or 1) + 1)
    local fade = self.art.canvas:CreateTexture(nil, "OVERLAY", nil, 2)
    fade:SetPoint("BOTTOMLEFT")
    fade:SetPoint("BOTTOMRIGHT")
    fade:SetHeight(artHeight * 0.4)
    Theme.gradient(fade, Theme.hex("#141B18"), Theme.hex("#141B18", 0))
    -- The names of the chapters stand over the brightest part of the picture.
    local top = self.art.canvas:CreateTexture(nil, "OVERLAY", nil, 2)
    top:SetPoint("TOPLEFT")
    top:SetPoint("TOPRIGHT")
    top:SetHeight(84)
    Theme.gradient(top, Theme.hex("#141B18", 0), Theme.hex("#141B18", 0.9))
    self.label = line(pane, "padBody", colors.successText)
    self.label:SetPoint("TOPLEFT")
    self.headline = line(pane, "padHero", colors.goldBright)
    self.headline:SetPoint("TOPLEFT", 0, -23)
    self.lines = { line(pane, "padHead", colors.text), line(pane, "padBody", colors.secondary) }
    self.lines[1]:SetPoint("TOPLEFT", 0, -72)
    self.lines[2]:SetPoint("TOPLEFT", 0, -99)
    self.gold = Parts.signed(pane, "primary", "PAD3", function()
        local entry = self.shown
        if entry and entry.primary then
            entry.primary[2]()
        end
    end)
    self.accept = Parts.signed(pane, nil, "PAD1")
end

-- What the large part says of the entry.
local function tell(self, entry)
    self.shown = entry
    self.focus = entry and entry.key
    local room = self.width * 0.56
    local lines = entry and entry.lines or entry and { entry.text or entry.count } or {}
    for region, text in pairs({
        [self.label] = entry and (entry.label or entry.kind) or "",
        [self.headline] = entry and (entry.headline or entry.title) or "",
        [self.lines[1]] = lines[1] or "",
        [self.lines[2]] = lines[2] or "",
    }) do
        region:SetWidth(room)
        Theme.fitText(region, text, region.style, room)
    end
    Parts.writeAnswers(self, entry, 0, -heroHeight + Parts.button + 12)
    self.art:SetShown(entry ~= nil and entry.subject ~= nil)
    if entry and entry.subject then
        self.art:set(entry.subject)
    end
end

-- The cards ------------------------------------------------------------------------

local function press(control)
    local data = control.data
    if data and data.open then
        data.open()
    end
end

local function plain(self)
    local control = CreateFrame("Button", nil, self.content)
    control:SetScript("OnClick", press)
    control:SetScript("OnEnter", function()
        tell(self, control.data)
    end)
    return control
end

local function buildCard(self)
    local card = plain(self)
    card.cover = addon.Art.banner(card, self.core.platform, Theme.hex("#0A0F0D"), true, 0.1)
    Theme.inside(card.cover, card)
    local front = CreateFrame("Frame", nil, card)
    front:SetAllPoints()
    front:SetFrameLevel((card:GetFrameLevel() or 1) + 4)
    Theme.roundLine(front, colors.divider)
    card.kind = line(front, "padNote", colors.successText)
    card.title = line(front, "padHead", colors.goldBright)
    card.text = line(front, "padNote", colors.text)
    card.text:SetPoint("BOTTOMLEFT", 12, 10)
    card.bar = Theme.progress(front, 6, colors.gold)
    card.mark = line(front, "padNote", colors.goldBright)
    card.ground = Theme.rectangle(front, Theme.hex("#0A0F0D", 0.88), "ARTWORK")
    card.ground:SetPoint("TOPLEFT", card.mark, -8, 4)
    card.ground:SetPoint("BOTTOMRIGHT", card.mark, 8, -4)
    card.mark:SetPoint("TOPRIGHT", -14, -10)
    return card
end

-- A name too long for its line takes a second one, rather than lose its end.
-- Returns how much higher it stands.
local function writeTitle(title, text, room)
    if title.written ~= text or title.room ~= room then
        title.written, title.room, title.fit, title.more = text, room, nil, 0
        title:SetWidth(room)
        title:SetWordWrap(false)
        Theme.fitText(title, text, title.style, room)
        if Theme.textWidth(title) > room then
            title:SetWordWrap(true)
            title:SetMaxLines(2)
            title.fit, title.more = nil, 20
            Theme.fitText(title, text, "padBody", room)
        end
    end
    return title.more
end

local function writeCard(card, entry, width)
    local room = width - 24
    if card.subject ~= entry.subject then
        card.subject = entry.subject
        card.cover:set(entry.subject)
    end
    local measured = entry.fraction ~= nil
    local y = 30
    card.bar:SetShown(measured)
    if measured then
        card.bar:ClearAllPoints()
        card.bar:SetPoint("BOTTOMLEFT", 12, 33)
        card.bar:SetWidth(room)
        Theme.setProgress(card.bar, entry.fraction, room, entry.finished and colors.success or colors.gold)
        y = 44
    end
    card.title:SetPoint("BOTTOMLEFT", 12, y)
    card.kind:SetPoint("BOTTOMLEFT", 12, y + 24 + writeTitle(card.title, entry.title or "", room))
    for region, text in pairs({
        [card.kind] = entry.kind or "",
        [card.text] = entry.count or entry.text or "",
    }) do
        region:SetWidth(room)
        Theme.fitText(region, text, region.style, room)
    end
    card.mark:SetShown(entry.mark ~= nil)
    card.ground:SetShown(entry.mark ~= nil)
    Theme.setText(card.mark, entry.mark or "")
end

local function buildTile(self)
    local tile = plain(self)
    Theme.roundBox(tile, colors.surface, colors.divider)
    tile.picture = tile:CreateTexture(nil, "ARTWORK")
    tile.picture:SetSize(48, 48)
    tile.picture:SetPoint("LEFT", 13, 0)
    tile.around = Theme.pictureEdge(tile, tile.picture, colors.frame, 48)
    tile.icon = Theme.icon(tile, "calendar", 34, colors.goldTitle)
    tile.icon:SetPoint("CENTER", tile, "LEFT", 37, 0)
    tile.title = line(tile, "padBody", colors.text)
    tile.title:SetPoint("TOPLEFT", 74, -14)
    tile.text = line(tile, "padNote", colors.secondary)
    tile.text:SetPoint("TOPLEFT", 74, -41)
    return tile
end

local function writeTile(tile, entry, width)
    local room = width - 74 - 12
    tile.picture:SetShown(entry.item ~= nil)
    tile.around:SetShown(entry.item ~= nil)
    tile.icon:SetShown(entry.item == nil)
    if entry.item then
        tile.picture:SetTexture(Widgets.itemTexture(entry.item) or 134400)
    else
        Theme.setIcon(tile.icon, entry.icon or "activities", colors.goldTitle)
    end
    tile.title:SetTextColor(unpack(entry.color or colors.text))
    tile.title:SetWidth(room)
    tile.text:SetWidth(room)
    Theme.fitText(tile.title, entry.title, "padBody", room)
    Theme.fitText(tile.text, entry.text or "", "padNote", room)
end

local kinds = {
    cards = { buildCard, writeCard, cardHeight, cardColumns },
    tiles = { buildTile, writeTile, tileHeight, tileColumns },
}

--- The cards without a picture, for the pages that are not shelves.
Shelves.tile = { build = buildTile, write = writeTile, height = tileHeight, columns = tileColumns, gap = gap }

-- The controls of the next entry of a kind, made when they are needed.
local function take(self, name)
    local pool = self.pools[name]
    pool.used = pool.used + 1
    pool[pool.used] = pool[pool.used] or kinds[name][1](self)
    return pool[pool.used]
end

local function drawShelf(self, index, shelf, top)
    local head = self.heads[index]
    if not head then
        head = line(self.content, "padHead", colors.goldTitle)
        self.heads[index] = head
    end
    head:SetPoint("TOPLEFT", 0, -top)
    local shelfTop = top - 4
    Theme.setText(head, shelf.title or "")
    head:Show()
    if shelf.title then
        self.rows[#self.rows + 1] = { top, top + headHeight - 8 }
        top = top + headHeight
    end
    local name = shelf.tiles and "tiles" or "cards"
    local _, write, height, columns = unpack(kinds[name])
    local width = math.floor((self.width - (columns - 1) * gap) / columns)
    for place, entry in ipairs(shelf.entries) do
        local control = take(self, name)
        control.data, control.entry, control.shelfTop = entry, entry.key, shelf.title and shelfTop or nil
        control:SetSize(width, height)
        control:ClearAllPoints()
        control:SetPoint(
            "TOPLEFT",
            (place - 1) % columns * (width + gap),
            -top - math.floor((place - 1) / columns) * (height + gap)
        )
        write(control, entry, width)
        Theme.blink(control, entry.fresh)
        control:Show()
    end
    for _ = 1, math.ceil(#shelf.entries / columns) do
        self.rows[#self.rows + 1] = { top, top + height }
        top = top + height + gap
    end
    return top + shelfGap
end

--- Names over the shelves, turned by LT and RT, when the cards are too many for
--- one page: onTurn(key) asks for another group.
function Shelves:turning(onTurn)
    self.bar = Parts.names(self.pane, self.core.platform, namesHeight, onTurn)
    self.bar:SetPoint("TOPLEFT", 0, -heroHeight)
    self.scroll:SetPoint("TOPLEFT", -6, -heroHeight - namesHeight)
end

--- Another group begins from its first card.
function Shelves:fresh()
    self.focus = nil
    self.scroll:SetVerticalScroll(0)
    local ui = addon.GamepadPage.ui
    if ui and ui.frame then
        ui.frame.begin = self.pools.cards[1]
    end
end

--- Whether the end of the screen cuts a row of cards.
function Shelves:follows()
    local seen = (self.scroll:GetVerticalScroll() or 0) + (self.scroll:GetHeight() or 0)
    local cut = false
    for _, row in ipairs(self.rows or {}) do
        cut = cut or row[1] < seen and row[2] > seen + 1
    end
    self.fade:SetShown(cut)
end

--- Draws the shelves; those without entries are left out. `message` when there
--- are none.
function Shelves:set(shelves, message)
    self.width = math.floor(self.pane:GetWidth() or 0)
    if self.width <= 1 then
        self.width = math.floor(self.frame:GetWidth() - 2 * addon.GamepadStage.margin)
    end
    self.art:SetWidth(self.width * artShare)
    for _, pool in pairs(self.pools) do
        pool.used = 0
    end
    self.rows = {}
    local top, lastTop, count, first, focused = 4, 4, 0, nil, nil
    for _, shelf in ipairs(shelves) do
        if shelf.entries[1] then
            count, lastTop = count + 1, top
            top = drawShelf(self, count, shelf, top)
            for _, entry in ipairs(shelf.entries) do
                first = first or entry
                focused = entry.key == self.focus and entry or focused
            end
        end
    end
    for index = count + 1, #self.heads do
        self.heads[index]:Hide()
    end
    for _, pool in pairs(self.pools) do
        for index = pool.used + 1, #pool do
            pool[index]:Hide()
        end
    end
    -- Also the last shelf can stand right under the large part, as the others.
    self.content:SetSize(self.width, math.max(top, lastTop - 4 + self.scroll:GetHeight()))
    self:follows()
    tell(self, focused or first)
    Theme.setText(self.message, message or "")
    addon.GamepadPage.settling = true
end

--- A page of shelves under the bar, drawn by `set`.
function Shelves.new(core, frame, title)
    local pane = Parts.pane(frame, title)
    -- Over the picture of the large part, which is as wide as the screen.
    pane:SetFrameLevel((frame:GetFrameLevel() or 1) + 8)
    local self = setmetatable({
        core = core,
        frame = frame,
        pane = pane,
        heads = {},
        pools = { cards = { used = 0 }, tiles = { used = 0 } },
        width = 1,
        -- The pictures of A and X are on the page (GamepadPage.lua).
        signed = true,
    }, Shelves)
    buildHero(self)
    self.art:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, addon.GamepadStage.top)
    self.art:SetHeight(artHeight)
    local scroll = CreateFrame("ScrollFrame", nil, pane)
    -- A little wider, for the gold frame around the cards at the sides.
    scroll:SetPoint("TOPLEFT", -6, -heroHeight)
    scroll:SetPoint("BOTTOMRIGHT", 6, 0)
    local holder = CreateFrame("Frame", nil, scroll)
    holder:SetSize(1, 1)
    scroll:SetScrollChild(holder)
    local content = CreateFrame("Frame", nil, holder)
    content:SetPoint("TOPLEFT", 6, 0)
    self.scroll, self.holder, self.content = scroll, holder, content
    -- A shelf cut by the end of the screen fades: others follow.
    local over = CreateFrame("Frame", nil, pane)
    over:SetPoint("BOTTOMLEFT", scroll)
    over:SetPoint("BOTTOMRIGHT", scroll)
    over:SetHeight(tileHeight)
    over:SetFrameLevel((pane:GetFrameLevel() or 1) + 12)
    self.fade = over:CreateTexture(nil, "OVERLAY")
    self.fade:SetAllPoints()
    Theme.gradient(self.fade, Theme.hex("#141B18"), Theme.hex("#141B18", 0))
    scroll:HookScript("OnVerticalScroll", function()
        self:follows()
    end)
    self.message = line(pane, "padHead", colors.secondary)
    self.message:SetPoint("TOPLEFT", scroll, 6, -12)
    content:SetScript("OnSizeChanged", function(_, width, height)
        holder:SetSize(width + 12, height)
    end)
    return self
end
