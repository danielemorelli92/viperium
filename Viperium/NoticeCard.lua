local _, addon = ...
local L, Theme, Notice = addon.L, addon.Theme, addon.Notifications
local colors = Theme.colors

-- The small card of every notice over the game: a picture, what happened and
-- the names, and the time left. Plain notices and the proposals of the group
-- search (GroupAlert) share its look, its place on the screen and its size.
-- The player drags it anywhere; the place holds for all of them. Cards shown
-- together stand in a column, the oldest at the chosen place.
local Card = {}
addon.NoticeCard = Card

local stack = {}

Card.width = 340
Card.places = { "left", "top", "bottom" }
Card.scales = { 0.85, 1, 1.2 }
local TEXT_LEFT, TEXT_RIGHT, PANEL, TILE, MINIMUM = 76, 34, 66, 42, 70
Card.textWidth = Card.width - TEXT_LEFT - TEXT_RIGHT
local SOUND_PAUSE, GAP = 8, 8

--- The saved look of the notices. A rehearsal keeps what the player sets on
--- its cards, although nothing else of it is saved.
function Card.style(core, create)
    if core.noticeStyle then
        return core.noticeStyle(create)
    end
    return core.settings and Notice.preferences(core.settings, create) or {}
end

function Card.scale(style)
    for _, scale in ipairs(Card.scales) do
        if style.scale == scale then
            return scale
        end
    end
    return 1
end

local function fraction(value)
    return type(value) == "number" and value >= -0.5 and value <= 0.5 and value or nil
end

--- "left", "top", "bottom", or "custom" once the player dragged a card.
--- Earlier versions only stored whether the notices were at the bottom.
function Card.placement(style)
    if style.place == "custom" and fraction(style.x) and fraction(style.y) then
        return "custom"
    end
    for _, place in ipairs(Card.places) do
        if style.place == place then
            return place
        end
    end
    return style.bottom == true and "bottom" or "left"
end

function Card.setPlacement(core, place)
    local style = Card.style(core, true)
    style.place, style.x, style.y, style.bottom = place, nil, nil, nil
end

--- Over a page on the whole screen (GamepadStage.lua) a card would cover what is
--- read there: until it has the joystick it is a line at the foot (Card.news).
--- Then it is as large as the page, in its upper corner.
function Card.onPage(scale)
    Card.pageScale = scale
    Card.arrange()
end

local function quiet(self)
    return Card.pageScale ~= nil and not self.held
end

--- Whether another board, not one of these cards, waits behind the page as well.
function Card.behind(frame)
    return quiet(frame)
end

--- What a card says in one line, and how many more there are: `first` if it is
--- there, else the last that came; nil when none waits behind a page.
function Card.news(first)
    local last, many = nil, 0
    for _, card in ipairs(Card.pageScale and stack or {}) do
        if card:IsShown() and quiet(card) then
            last, many = first ~= nil and last == first and last or card, many + 1
        end
    end
    if not last then
        return nil
    end
    local title, kicker = last.title:GetText() or "", last.kicker:GetText() or ""
    return kicker ~= "" and title ~= "" and kicker .. " · " .. title or title .. kicker, many - 1
end

local function sizeOf(style)
    return Card.scale(style) * (Card.pageScale or 1)
end

-- Offsets are in the units of the card, so a scaled card divides them. A card
-- in the upper half of the screen grows downwards, in the lower half upwards.
local function place(self, offset)
    if self.dragging then
        return
    end
    local style = Card.style(self.core)
    local scale, where = sizeOf(style), Card.pageScale and "page" or Card.placement(style)
    self:SetScale(scale)
    self:ClearAllPoints()
    if where == "page" then
        self:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -74 - offset / scale)
    elseif where == "custom" then
        local x, y = style.x * UIParent:GetWidth(), style.y * UIParent:GetHeight()
        local upper = y >= 0
        y = y + (upper and -offset or offset)
        self:SetPoint(upper and "TOP" or "BOTTOM", UIParent, "CENTER", x / scale, y / scale)
    elseif where == "left" then
        -- Over the chat, where the client shows its own small notices.
        self:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 24 / scale, (270 + offset) / scale)
    elseif where == "top" then
        self:SetPoint("TOP", UIParent, "TOP", 0, -(60 + offset) / scale)
    else
        self:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, (170 + offset) / scale)
    end
end

-- The room the cards before this one take in the column.
local function offsetOf(self)
    local offset = 0
    for _, card in ipairs(stack) do
        if card == self then
            break
        end
        offset = offset + card:GetHeight() * sizeOf(Card.style(card.core)) + GAP
    end
    return offset
end

--- Puts every card in its place. One that is closed leaves the column; those
--- hidden with the whole interface (a cinematic) keep theirs.
function Card.arrange()
    for index = #stack, 1, -1 do
        if not stack[index]:IsShown() then
            table.remove(stack, index)
        end
    end
    for _, card in ipairs(stack) do
        place(card, offsetOf(card))
    end
end

--- Where a card of this size, centered at x, y on a screen, is kept: shares
--- of the screen from its middle, of the edge the card does not grow from.
--- `offset` is the room of the cards before it, which come along.
function Card.dragged(x, y, height, screenWidth, screenHeight, offset)
    local function share(value, size)
        return math.max(-0.5, math.min(0.5, value / size))
    end
    local upper = y >= screenHeight / 2
    local edge = y + (upper and height / 2 + offset or -height / 2 - offset) - screenHeight / 2
    -- The sign tells the edge, also for a card across the middle.
    edge = upper and math.max(0, edge) or math.min(-0.001, edge)
    return share(x - screenWidth / 2, screenWidth), share(edge, screenHeight)
end

local function finishDrag(self)
    if not self.dragging then
        return
    end
    self:StopMovingOrSizing()
    self.dragging = false
    local x, y = self:GetCenter()
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    if x and y and width > 0 and height > 0 then
        local scale, style = self:GetScale(), Card.style(self.core, true)
        style.place, style.bottom = "custom", nil
        style.x, style.y =
            Card.dragged(x * scale, y * scale, self:GetHeight() * scale, width, height, offsetOf(self))
    end
    Card.arrange()
end

-- The height of the small card, with the picture beside its texts.
local function setCompact(self, height)
    self.compact = height
    self.panel:SetHeight(height - 2)
end

-- The height the texts need; the picture sets the least.
local function fit(self)
    local height = 10 + self.kicker:GetStringHeight() + 4 + self.title:GetStringHeight()
    if self.detail:IsShown() then
        height = height + 4 + self.detail:GetStringHeight()
    end
    self.compact = math.max(MINIMUM, math.ceil(height) + 12)
    self:SetHeight(self.compact)
end

--- Shows the texts, the picture (a file of the addon), the item or the icon,
--- and starts the time. `seconds` nil keeps the card until it is closed.
local function present(self, content)
    local accent = content.accent or colors.gold
    Theme.setText(self.kicker, content.kicker)
    Theme.setText(self.title, content.title)
    self.title:SetWordWrap(content.wrap ~= false)
    self.detail:SetWordWrap(content.wrap ~= false)
    self.detail:SetShown(content.detail ~= nil)
    Theme.setText(self.detail, content.detail or "")
    self.kicker:SetTextColor(unpack(accent))
    self.stripe:SetColorTexture(unpack(accent))
    self.timer:SetColorTexture(unpack(accent))
    self.picture:SetShown(content.picture ~= nil)
    self.fade:SetShown(content.picture ~= nil)
    self.slot:SetShown(content.itemIcon ~= nil)
    self.icon:SetShown(content.picture == nil and content.itemIcon == nil)
    if content.picture then
        self.picture:SetTexture(content.picture)
    elseif content.itemIcon then
        self.slotIcon:SetTexture(content.itemIcon)
        self.slotIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    else
        Theme.setIcon(self.icon, content.icon or "notifications", colors.goldTitle)
    end
    self.sample = nil
    self.hint = content.hint
    self.open:SetShown(content.hint == L.noticeOpen)
    self.total, self.left, self.age = content.seconds, content.seconds, 0
    self.timer:SetShown(content.seconds ~= nil)
    fit(self)
    self:setCompact(self.compact)
    if content.picture then
        addon.Art.coverFile(self.picture, content.picture, PANEL, self.compact - 2)
    end
    if not self:IsShown() then
        -- The column drops it, if it still has it, before it joins the end.
        Card.arrange()
        stack[#stack + 1] = self
        self:SetAlpha(quiet(self) and 0 or 0.25)
    else
        self.age = 1
    end
    self:Show()
    Card.arrange()
end

local function update(self, elapsed)
    -- A short fade on arrival, so that nothing jumps into view.
    self.age = (self.age or 0) + elapsed
    self:SetAlpha(quiet(self) and 0 or math.min(1, 0.25 + self.age * 4))
    if not self.left then
        return
    end
    -- The pointer over the card stops the time.
    if not (self.dragging or self.held or type(self.IsMouseOver) == "function" and self:IsMouseOver()) then
        self.left = self.left - elapsed
    end
    self.timer:SetWidth(math.max(1, (Card.width - 2) * math.max(0, self.left) / self.total))
    if self.left <= 0 then
        self.onClose()
    end
end

--- A hidden card. onClose runs on its X and when the time is over, onClick on
--- a left click anywhere else.
function Card.new(core, onClose, onClick)
    local card = CreateFrame("Button", nil, UIParent)
    card.core, card.onClose = core, onClose
    -- Before our window, whose parts would cover it.
    card:SetFrameStrata("FULLSCREEN")
    Theme.solid(card)
    card:SetClampedToScreen(true)
    card:SetMovable(true)
    card:SetSize(Card.width, MINIMUM)
    card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    card:RegisterForDrag("LeftButton")
    Theme.raise(card, { 0.055, 0.078, 0.067, 0.95 })
    local glow = card:CreateTexture(nil, "BORDER")
    glow:SetPoint("TOPLEFT", 1, -1)
    glow:SetPoint("BOTTOMLEFT", 1, 1)
    glow:SetWidth(190)
    local green = colors.emerald
    Theme.gradient(
        glow,
        { green[1], green[2], green[3], 0.38 },
        { green[1], green[2], green[3], 0 },
        "HORIZONTAL"
    )
    card.stripe = Theme.rectangle(card, colors.gold, "ARTWORK")
    card.stripe:SetPoint("TOPLEFT", 1, -1)
    card.stripe:SetPoint("BOTTOMLEFT", 1, 1)
    card.stripe:SetWidth(3)

    -- The picture fills the left end of the card and fades into the stone.
    local panel = CreateFrame("Frame", nil, card)
    panel:SetPoint("TOPLEFT", 4, -1)
    panel:SetSize(PANEL, MINIMUM - 2)
    card.panel = panel
    card.picture = panel:CreateTexture(nil, "ARTWORK")
    card.picture:SetAllPoints()
    card.fade = panel:CreateTexture(nil, "OVERLAY")
    card.fade:SetPoint("TOPRIGHT")
    card.fade:SetPoint("BOTTOMRIGHT")
    card.fade:SetWidth(30)
    Theme.gradient(card.fade, { 0.07, 0.115, 0.093, 0 }, { 0.07, 0.115, 0.093, 1 }, "HORIZONTAL")
    -- An item keeps its square icon, a plain notice its glyph.
    card.slot = Theme.slot(panel, TILE)
    card.slot:EnableMouse(false)
    card.slot:SetPoint("CENTER", -1, 0)
    card.slotIcon = card.slot:CreateTexture(nil, "ARTWORK")
    local inset = Theme.pictureInset(TILE)
    card.slotIcon:SetPoint("TOPLEFT", inset, -inset)
    card.slotIcon:SetPoint("BOTTOMRIGHT", -inset, inset)
    card.icon = Theme.icon(panel, "notifications", 32, colors.goldTitle)
    card.icon:SetPoint("CENTER", -1, 0)

    local width = Card.textWidth
    card.kicker = Theme.text(card, "label", colors.gold)
    card.kicker:SetPoint("TOPLEFT", TEXT_LEFT, -11)
    card.kicker:SetWidth(width)
    card.kicker:SetWordWrap(false)
    card.title = Theme.text(card, "body", colors.goldBright)
    card.title:SetPoint("TOPLEFT", card.kicker, "BOTTOMLEFT", 0, -4)
    card.title:SetWidth(width)
    card.detail = Theme.text(card, "meta", colors.secondary)
    card.detail:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
    card.detail:SetWidth(width)
    if card.detail.SetSpacing then
        card.detail:SetSpacing(2)
    end
    if card.detail.SetMaxLines then
        card.detail:SetMaxLines(4)
    end

    card.close = Theme.iconButton(card, "close", L.noticeClose, 20, function()
        card.onClose()
    end)
    card.close:SetPoint("TOPRIGHT", -6, -6)
    card.open = Theme.iconButton(card, "right", L.noticeOpen, 22, function()
        onClick()
    end)
    card.open:SetPoint("BOTTOMRIGHT", -6, 8)
    -- Over the picture, which is a frame of its own.
    local edge = CreateFrame("Frame", nil, card)
    edge:SetAllPoints()
    edge:SetFrameLevel(panel:GetFrameLevel() + 3)
    card.timer = Theme.rectangle(edge, colors.gold, "OVERLAY")
    card.timer:SetPoint("BOTTOMLEFT", 1, 1)
    card.timer:SetHeight(2)

    card:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            if core.openNoticeOptions then
                core.openNoticeOptions()
            end
        elseif onClick then
            onClick()
        end
    end)
    Theme.hint(card, function(control)
        return control.hint or L.noticeMove, control.hint and { L.noticeMove } or nil
    end)
    card:SetScript("OnDragStart", function()
        Theme.hideTooltip()
        card.dragging = true
        card:StartMoving()
    end)
    card:SetScript("OnDragStop", finishDrag)
    card:SetScript("OnHide", function()
        finishDrag(card)
        Card.arrange()
    end)
    card:SetScript("OnUpdate", update)
    card.present, card.setCompact = present, setCompact
    card:Hide()
    return card
end

--- The picture of the dungeon a search is for, or nil.
function Card.dungeonPicture(core, row)
    local cover = addon.Art.custom[addon.GroupParts.subject(core, row).dungeonKey or ""]
    return cover and addon.Art.painting(cover.file) or nil
end

-- "Oggi 21:00", or with the date for another day.
local function moment(at, now)
    return addon.CalendarWords.sentence(addon.CalendarWords.shortMoment(at, now))
end

-- What each page knows about the subject of a notice: { detail, itemIcon,
-- picture }. The notice itself only stores a name.
local facts = {}

function facts.announcements(core, entity, at)
    local row = core.announcements:get(entity, at)
    return row and { detail = addon.Widgets.display(row.text) }
end

function facts.calendar(core, entity, at)
    local record = core.calendar:get(entity)
    local event = record and record.current
    if not event then
        return nil
    end
    local where = event.location
    local when = moment(event.start, at)
    return { detail = where and where ~= "" and when .. " · " .. addon.Widgets.display(where) or when }
end

function facts.competitions(core, entity, at)
    local record = core.competitions:get(entity)
    local event = record and record.event
    if not event then
        return nil
    end
    local finish = addon.CompetitionModel.finish(event)
    local detail = event.start > at and moment(event.start, at)
        or finish > at and L.noticeUntil:format(addon.CalendarWords.shortMoment(finish, at))
        or nil
    return { detail = detail, picture = addon.Art.competitionPicture(event.kind) }
end

function facts.crafting(core, entity)
    local owner, id = entity:match("^([^/]+)/([^/]+)$")
    local order = owner and core.crafting:get(owner, id)
    if not order then
        return nil
    elseif order.service then
        return { detail = addon.GameNames.recipe(core.crafting:recipeName(order)) }
    end
    local name = addon.GameNames.item(addon.DeliveryReader.itemInfo(core.platform, order.item))
    return { detail = name, itemIcon = addon.Widgets.itemTexture(order.item) }
end

--- The facts for a notice in the history, or an empty table.
function Card.facts(core, entry)
    local at = core.platform.serverTime and core.platform:serverTime()
    local read = entry and entry.entity and at and facts[entry.page]
    return read and read(core, entry.entity, at) or {}
end

-- The soft pop the client uses when a friend comes online.
local sounds = { "UI_BNET_TOAST", "MAP_PING", "IG_MAINMENU_OPTION_CHECKBOX_ON" }

--- One quiet sound for a notice, unless the player turned it off. Notices in
--- a row make one sound, not one each. Returns the sound played.
function Card.sound(core)
    local api = core.platform.api
    if Card.style(core).sound == false or not (api and api.SOUNDKIT) then
        return
    end
    local now = core.platform:time()
    if now and core.noticeSoundAt and now - core.noticeSoundAt < SOUND_PAUSE then
        return
    end
    for _, kit in ipairs(sounds) do
        local id = api.SOUNDKIT[kit]
        if type(id) == "number" then
            core.noticeSoundAt = now
            core.platform:read(api.PlaySound, id)
            return kit
        end
    end
end
