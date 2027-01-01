local _, addon = ...
local L, Theme, Widgets, Keys = addon.L, addon.Theme, addon.Widgets, addon.GamepadKeys
local colors = Theme.colors

-- A page made of pictures, for who plays with the joystick: shelves of cards to
-- go through and, large above them, the one where the choice stands, with what
-- A and X do to it. Nothing has to be opened only to know what it is. The page
-- gives the shelves; here they are only drawn.
--
-- shelf = { title, tiles, entries }, with `tiles` low and with an icon instead
-- of a picture. entry = { key, kind, title, text, count, fraction, finished,
-- mark, subject, item, icon, color, label, headline, lines, verb, open,
-- primary = { caption, run } }: from `label` on for the large part, where the
-- title and the text of the card stand if it has none of its own.
local Shelves = {}
Shelves.__index = Shelves
addon.PadShelves = Shelves

local heroHeight, artHeight, artShare = 190, 330, 0.78
local headHeight, gap, shelfGap = 34, 14, 12
local cardHeight, cardColumns, tileHeight, tileColumns = 146, 5, 74, 3
local buttonHeight, pictureSide = 46, 28

local function line(parent, style, color)
    local region = Theme.textLine(parent, style, color)
    region.style = style
    if region.SetShadowOffset then
        region:SetShadowColor(0, 0, 0, 1)
        region:SetShadowOffset(1, -1)
    end
    return region
end

-- The large part -----------------------------------------------------------------

-- A button with the picture of what presses it inside. The one of A is only
-- drawn: A presses the card.
local function signedButton(self, kind, button, onClick)
    local control
    if onClick then
        control = Theme.actionButton(self.pane, kind, "", 120, onClick, buttonHeight)
        control.padSigned = true
    else
        control = CreateFrame("Frame", nil, self.pane)
        control:SetHeight(buttonHeight)
        Theme.roundBox(control, Theme.hex("#1B2A24"), Theme.hex("#9C7F48"), buttonHeight)
        control.label = Theme.text(control, "padHead", colors.text)
    end
    control.sign = control:CreateTexture(nil, "OVERLAY")
    control.sign:SetSize(pictureSide, pictureSide)
    control.sign:SetPoint("LEFT", 12, 0)
    control.button = button
    control.label:ClearAllPoints()
    control.label:SetPoint("LEFT", 12 + pictureSide + 9, 0)
    return control
end

local function writeButton(self, control, caption)
    control:SetShown(caption ~= nil)
    if caption then
        control.sign:SetAtlas(Keys.atlas(self.core.platform, control.button))
        Theme.setText(control.label, caption)
        Theme.font(control.label, "padHead")
        control:SetWidth(math.ceil(Theme.textWidth(control.label, 9)) + pictureSide + 41)
    end
end

local function buildHero(self)
    local pane = self.pane
    self.art = addon.Art.banner(pane, self.core.platform, Theme.hex("#141B18"), true)
    -- Under the bar, which has no ground of its own on the whole screen.
    self.art:SetFrameLevel(self.frame:GetFrameLevel())
    local fade = self.art.canvas:CreateTexture(nil, "OVERLAY", nil, 2)
    fade:SetPoint("BOTTOMLEFT")
    fade:SetPoint("BOTTOMRIGHT")
    fade:SetHeight(artHeight * 0.4)
    Theme.gradient(fade, Theme.hex("#141B18"), Theme.hex("#141B18", 0))
    self.label = line(pane, "padBody", colors.successText)
    self.label:SetPoint("TOPLEFT")
    self.headline = line(pane, "padHero", colors.goldBright)
    self.headline:SetPoint("TOPLEFT", 0, -23)
    self.lines = { line(pane, "padHead", colors.text), line(pane, "padBody", colors.secondary) }
    self.lines[1]:SetPoint("TOPLEFT", 0, -72)
    self.lines[2]:SetPoint("TOPLEFT", 0, -99)
    self.gold = signedButton(self, "primary", "PAD3", function()
        local entry = self.shown
        if entry and entry.primary then
            entry.primary[2]()
        end
    end)
    self.accept = signedButton(self, nil, "PAD1")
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
    writeButton(self, self.gold, entry and entry.primary and entry.primary[1])
    writeButton(self, self.accept, entry and entry.open and (entry.verb or L.gamepadPage.open))
    local x, y = 0, -heroHeight + buttonHeight + 12
    for _, control in ipairs({ self.gold, self.accept }) do
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", x, y)
        x = control:IsShown() and x + control:GetWidth() + 14 or x
    end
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
    card.kind:SetPoint("BOTTOMLEFT", 12, y + 24)
    for region, text in pairs({
        [card.kind] = entry.kind or "",
        [card.title] = entry.title or "",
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
    Theme.setText(head, shelf.title)
    head:Show()
    top = top + headHeight
    local name = shelf.tiles and "tiles" or "cards"
    local _, write, height, columns = unpack(kinds[name])
    local width = math.floor((self.width - (columns - 1) * gap) / columns)
    for place, entry in ipairs(shelf.entries) do
        local control = take(self, name)
        control.data, control.entry, control.shelfTop = entry, entry.key, shelfTop
        control:SetSize(width, height)
        control:ClearAllPoints()
        control:SetPoint(
            "TOPLEFT",
            (place - 1) % columns * (width + gap),
            -top - math.floor((place - 1) / columns) * (height + gap)
        )
        write(control, entry, width)
        control:Show()
    end
    return top + math.ceil(#shelf.entries / columns) * (height + gap) + shelfGap
end

--- Draws the shelves; those without entries are left out.
function Shelves:set(shelves)
    self.width = math.floor(self.pane:GetWidth() or 0)
    if self.width <= 1 then
        self.width = math.floor(self.frame:GetWidth() - 2 * addon.GamepadStage.margin)
    end
    self.art:SetWidth(self.width * artShare)
    for _, pool in pairs(self.pools) do
        pool.used = 0
    end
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
    tell(self, focused or first)
end

--- A page of shelves under the bar, drawn by `set`.
function Shelves.new(core, frame, title)
    local margin = addon.GamepadStage.margin
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -margin, 0)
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
    content:SetScript("OnSizeChanged", function(_, width, height)
        holder:SetSize(width + 12, height)
    end)
    return self
end
