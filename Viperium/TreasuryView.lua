local _, addon = ...
-- Tesoro: the Scaglie balance, those received or taken (Movimenti) and a
-- preview of the guild shop. The shop is not active yet (owner,
-- 2026-12-21): its items are fixed visual placeholders and Riscatta is
-- disabled; nothing can be redeemed. The administrator and the guild leader
-- also give and take Scaglie here, outside every event (Adjustments.lua).
local L, Widget, Date = addon.L, addon.Widgets, addon.CalendarDate
local Theme, Scaglie, Look = addon.Theme, addon.Scaglie, addon.ScaglieUI
local colors, sizes = Theme.colors, Theme.sizes
local View = {}
View.__index = View
addon.TreasuryView = View

local HERO, MOVEMENT_ROW, MOVEMENTS_WIDTH, GIVE = 82, 44, 250, 34
-- Placeholder shop items from the mockup. Item names come from the client
-- in English; the other two use plain interface icons.
View.preview = {
    { item = 14046, name = "Runecloth Bag", category = "guildBank", price = 300 },
    { item = 13510, name = "Flask of the Titans", category = "guildBank", price = 900 },
    { icon = "Interface\\Icons\\INV_Misc_Coin_01", category = "gold", price = 100 },
    { icon = "Interface\\Icons\\INV_Misc_Note_01", category = "events", price = 50 },
}
local filters = { "all", "guildBank", "gold", "events" }

local function caption(parent, text)
    local label = Theme.text(parent, "label", colors.muted)
    label:SetText(text:upper())
    return label
end

function View.new(core, parent, heading)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint(
        "BOTTOMRIGHT",
        parent,
        "BOTTOMRIGHT",
        -sizes.padX - sizes.frame,
        sizes.frame + sizes.padBottom
    )
    local self = setmetatable({ core = core, parent = parent, pane = pane }, View)
    self:buildHero(pane)
    self:buildShop(pane)
    self:buildMovements(pane)
    self.give = Theme.actionButton(pane, "secondary", L.adjustDirect, 200, function()
        self:need("adjustment")
        self.adjustment:open(core.competitions.adjustments:directKey())
        self.adjusting = true
        self:refresh()
    end, GIVE)
    self.give:SetPoint("BOTTOMRIGHT")
    self.give:Hide()
    return self
end

addon.PageParts.lazy(View, { adjustment = "buildAdjustment" })

function View:buildAdjustment()
    self.adjustment = addon.AdjustmentView.new(self.core, self.pane, "C", function()
        self.adjusting = nil
        self.adjustment:close()
        self:refresh()
    end)
end

-- Shows the page of what is given by hand instead of the treasury. False when
-- it is not open, or this character may no longer decide.
function View:showAdjustment(width, height)
    if self.adjusting and not self.adjustment:refresh(width, height) then
        self.adjusting = nil
        self.adjustment:close()
    end
    local open = self.adjusting == true
    if open or self.adjustment then
        self:showBuilt(open and "adjustment" or nil)
    end
    for _, part in ipairs({ self.hero, self.shop, self.movements }) do
        part:SetShown(not open)
    end
    return open
end

-- Balance, this week's prizes and the next race with prizes.
function View:buildHero(pane)
    local hero = Theme.plate(pane)
    hero:SetPoint("TOPLEFT")
    hero:SetPoint("TOPRIGHT")
    hero:SetHeight(HERO)
    local tint = Theme.rectangle(hero, colors.surface, "BORDER")
    tint:SetAllPoints()
    Theme.gradient(tint, Theme.hex("#2B5642", 0.55), Theme.hex("#1B2A24", 0.85), "HORIZONTAL")
    Theme.setOutline(hero.edges, colors.frame)
    self.hero = hero
    local mark = Look.mark(hero, 48)
    mark:SetPoint("LEFT", 18, 0)
    local balanceCaption = caption(hero, L.treasuryBalance)
    balanceCaption:SetPoint("TOPLEFT", 78, -16)
    self.balance = Theme.text(hero, "banner", colors.goldBright)
    self.balance:SetPoint("TOPLEFT", 78, -32)
    self.balanceUnit = Theme.text(hero, "body", colors.goldTitle)
    self.balanceUnit:SetPoint("BOTTOMLEFT", self.balance, "BOTTOMRIGHT", 8, 3)
    self.balanceUnit:SetText(L.scaglie)
    self.divider = Theme.rectangle(hero, colors.dividerStrong, "ARTWORK")
    self.divider:SetWidth(1)
    self.divider:SetPoint("TOP", 0, -14)
    self.divider:SetPoint("BOTTOM", 0, 14)
    self.weekCaption = caption(hero, L.treasuryWeek)
    self.week = Theme.text(hero, "panel", colors.successText)
    Theme.font(self.week, "rail")
    self.nextCaption = caption(hero, L.treasuryNext)
    self.nextCaption:SetJustifyH("RIGHT")
    self.nextCaption:SetPoint("TOPRIGHT", -18, -22)
    self.nextRace = Theme.text(hero, "body", colors.text)
    self.nextRace:SetJustifyH("RIGHT")
    self.nextRace:SetPoint("TOPRIGHT", -18, -40)
    self.nextRace:SetWordWrap(false)
end

-- The shop preview: "Non ancora attiva", the "In arrivo" band, dimmed
-- filters and item cards with a disabled Riscatta.
function View:buildShop(pane)
    local shop = Theme.panel(pane, L.treasuryShop)
    shop:SetPoint("TOPLEFT", 0, -HERO - sizes.gap)
    shop:SetPoint("BOTTOMLEFT")
    self.shop = shop
    self.inactive = Theme.chip(shop.header, "grey", L.treasuryInactive)
    self.inactive:SetPoint("RIGHT", -sizes.panelPadding, 0)
    local band = CreateFrame("Frame", nil, shop.body)
    band:SetPoint("TOPLEFT")
    band:SetPoint("TOPRIGHT")
    band:SetHeight(34)
    Theme.rectangle(band, Theme.hex("#3A3018", 0.45)):SetAllPoints()
    Theme.outline(band, colors.gold)
    local soon = Theme.text(band, "label", Theme.hex("#F1DDA8"))
    soon:SetPoint("LEFT", 12, 0)
    soon:SetText(L.treasuryComing:upper())
    local note = Theme.text(band, "meta", colors.secondary)
    note:SetPoint("LEFT", soon, "RIGHT", 10, 0)
    note:SetPoint("RIGHT", -10, 0)
    note:SetWordWrap(false)
    note:SetText(L.treasuryComingNote)
    self.band = band
    -- Everything below is a preview: dimmed and not interactive.
    local preview = CreateFrame("Frame", nil, shop.body)
    preview:SetPoint("TOPLEFT", band, "BOTTOMLEFT", 0, -10)
    preview:SetPoint("BOTTOMRIGHT")
    preview:SetAlpha(0.55)
    self.preview = preview
    local strip = CreateFrame("Frame", nil, preview)
    strip:SetPoint("TOPLEFT")
    strip:SetHeight(30)
    Theme.outline(strip, colors.frame)
    local x = 0
    for index, key in ipairs(filters) do
        local label = Theme.text(strip, "body", index == 1 and colors.selectedText or colors.secondary)
        label:SetText(L.treasuryFilters[key])
        local width = math.ceil(Theme.textWidth(label, 7)) + 28
        if index == 1 then
            local fill = Theme.rectangle(strip, colors.selected)
            fill:SetPoint("TOPLEFT", x + 1, -1)
            fill:SetSize(width, 28)
        end
        label:SetPoint("LEFT", x + 14, 0)
        x = x + width
        if index < #filters then
            local rule = Theme.rectangle(strip, Theme.hex("#6B5A36"), "ARTWORK")
            rule:SetPoint("TOPLEFT", x, -1)
            rule:SetSize(1, 28)
        end
    end
    strip:SetWidth(x + 2)
    self.filterStrip = strip
    self.cards = {}
    for index, entry in ipairs(View.preview) do
        local card = Theme.plate(preview)
        card:SetHeight(96)
        Theme.rectangle(card, Theme.hex("#141B18", 0.6), "BORDER"):SetAllPoints()
        if entry.item then
            card.slot = Theme.itemSlot(card, 40)
            Theme.setItemSlot(card.slot, entry.item)
        else
            card.slot = Theme.slot(card, 40)
            local icon = card.slot:CreateTexture(nil, "ARTWORK")
            icon:SetPoint("TOPLEFT", 1, -1)
            icon:SetPoint("BOTTOMRIGHT", -1, 1)
            icon:SetTexture(entry.icon)
        end
        card.slot:SetPoint("TOPLEFT", 10, -10)
        card.name = Theme.text(card, "body", colors.text)
        card.name:SetPoint("TOPLEFT", 60, -12)
        card.name:SetPoint("RIGHT", -10, 0)
        card.name:SetWordWrap(false)
        card.meta = Theme.text(card, "meta", colors.muted)
        card.meta:SetPoint("TOPLEFT", 60, -30)
        card.meta:SetPoint("RIGHT", -10, 0)
        card.meta:SetWordWrap(false)
        card.meta:SetText(L.treasuryFilters[entry.category])
        card.mark = Look.mark(card, 18)
        card.mark:SetPoint("BOTTOMLEFT", 10, 12)
        card.price = Theme.text(card, "rail", colors.goldBright)
        card.price:SetPoint("LEFT", card.mark, "RIGHT", 6, 0)
        card.price:SetText(Look.amount(entry.price))
        card.redeem = Theme.actionButton(card, "secondary", L.treasuryRedeem, 92, nil, 28)
        card.redeem:SetPoint("BOTTOMRIGHT", -10, 8)
        card.redeem:SetEnabled(false)
        card.entry = entry
        self.cards[index] = card
    end
end

function View:buildMovements(pane)
    local movements = Theme.panel(pane, L.treasuryMovements)
    movements:SetPoint("TOPRIGHT", 0, -HERO - sizes.gap)
    movements:SetPoint("BOTTOMRIGHT")
    movements:SetWidth(MOVEMENTS_WIDTH)
    self.movements = movements
    self.shop:SetPoint("RIGHT", movements, "LEFT", -sizes.gap, 0)
    self.movementRows = {}
    for index = 1, 12 do
        local row = CreateFrame("Frame", nil, movements.body)
        row:SetHeight(MOVEMENT_ROW)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * MOVEMENT_ROW)
        row:SetPoint("TOPRIGHT", 0, -(index - 1) * MOVEMENT_ROW)
        Theme.line(row, "BOTTOM", colors.divider)
        row.amount = Theme.text(row, "body", colors.successText)
        Theme.font(row.amount, "rail")
        row.amount:SetPoint("LEFT")
        row.amount:SetWidth(52)
        row.amount:SetJustifyH("RIGHT")
        row.title = Theme.text(row, "body", colors.text)
        row.title:SetPoint("TOPLEFT", 62, -7)
        row.title:SetPoint("RIGHT")
        row.title:SetWordWrap(false)
        row.meta = Theme.text(row, "meta", colors.muted)
        row.meta:SetPoint("TOPLEFT", 62, -25)
        row.meta:SetPoint("RIGHT")
        row.meta:SetWordWrap(false)
        self.movementRows[index] = row
    end
    self.movementsEmpty = addon.PageParts.notice(movements.body, "treasury")
    self.movementsMore = Theme.text(movements.body, "meta", colors.muted)
    self.movementsMore:SetPoint("BOTTOMLEFT")
    self.movementsPage = 1
    local function turn(by)
        return function()
            self.movementsPage = self.movementsPage + by
            self:refresh()
        end
    end
    self.movementsNext = Theme.iconButton(movements.body, "right", L.membersNext, 22, turn(1))
    self.movementsNext:SetPoint("BOTTOMRIGHT")
    self.movementsPrevious = Theme.iconButton(movements.body, "left", L.membersPrevious, 22, turn(-1))
    self.movementsPrevious:SetPoint("RIGHT", self.movementsNext, "LEFT", -4, 0)
end

local function shortDay(at, now)
    local _, month, day = Date.parts(Date.midnight(Date.toRome(at)))
    if Date.midnight(Date.toRome(at)) == Date.midnight(Date.toRome(now)) then
        local _, _, _, hour, minute = Date.parts(Date.toRome(at))
        return L.treasuryToday:format(hour, minute)
    end
    return ("%d %s"):format(day, L.calendarMonths[month]:sub(1, 3):lower())
end

--- The next race whose first place is worth Scaglie: a public competition
--- not yet over or an open tournament.
function View:nextPrize(at)
    local best
    local function consider(start, title, prizes)
        if prizes and (not best or start < best.start) then
            best = { start = start, title = title, prizes = prizes }
        end
    end
    local competitions = self.core.competitions
    for _, entry in ipairs(competitions:list(at - 1440 * 60, at + addon.CompetitionModel.horizon)) do
        local record = entry.record
        local event = record.event
        if
            not record.cancelled
            and not record.seal
            and not event.hidden
            and addon.CompetitionModel.limit(event) > at
        then
            consider(event.start, event.title, event.prizes)
        end
    end
    for _, record in ipairs(competitions.tournaments:list()) do
        local header = record.header
        if not header.closed and header.finish > at then
            consider(header.first, header.title, header.prizes)
        end
    end
    return best
end

function View:layout(width, height)
    local movementsWidth = width >= 640 and MOVEMENTS_WIDTH or 200
    self.movements:SetWidth(movementsWidth)
    local shopWidth = width - movementsWidth - sizes.gap
    local columns = shopWidth >= 520 and 2 or 1
    local inner = shopWidth - 2 * sizes.panelPadding
    local cardWidth = math.floor((inner - (columns - 1) * 10) / columns)
    -- Cards below the panel's bottom stay hidden: the shop is a preview.
    local room = height - HERO - sizes.gap - sizes.panelHeader - 2 * sizes.panelPadding - 44
    local strip = room >= 30 and self.filterStrip:GetWidth() <= inner
    self.filterStrip:SetShown(strip)
    local top = strip and -40 or 0
    for index, card in ipairs(self.cards) do
        local column = (index - 1) % columns
        local line = math.floor((index - 1) / columns)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", column * (cardWidth + 10), top - line * 106)
        card:SetWidth(cardWidth)
        card:SetShown(-top + line * 106 + 96 <= room)
    end
    -- The hero keeps the week figure beside the balance when there is room.
    local wide = width >= 640
    self.divider:ClearAllPoints()
    self.divider:SetPoint("TOPLEFT", 260, -14)
    self.divider:SetPoint("BOTTOMLEFT", 260, 14)
    self.divider:SetShown(wide)
    self.weekCaption:ClearAllPoints()
    self.weekCaption:SetPoint("TOPLEFT", 280, -22)
    self.week:ClearAllPoints()
    self.week:SetPoint("TOPLEFT", 280, -40)
    self.weekCaption:SetShown(wide)
    self.week:SetShown(wide)
    self.nextRace:SetWidth(math.max(80, width - (wide and 420 or 280)))
end

function View:refresh()
    local core = self.core
    local at = core.platform:serverTime()
    local ready = at and core:verified() and core.guild ~= nil
    local width = self.pane:GetWidth()
    if type(width) ~= "number" or width <= 0 then
        width = (self.parent:GetWidth() or sizes.window[1]) - sizes.contentLeft - sizes.padX - sizes.frame
    end
    local height = self.pane:GetHeight()
    if type(height) ~= "number" or height <= 0 then
        height = (self.parent:GetHeight() or sizes.window[2]) - sizes.contentTop - 18
    end
    local gives = ready and core.competitions.adjustments:canAdjust() or false
    local adjusting = self:showAdjustment(width, height)
    self.give:SetShown(gives and not adjusting)
    if adjusting then
        return
    end
    self:layout(width, height)
    local foot = gives and GIVE + sizes.gap or 0
    self.movements:SetPoint("BOTTOMRIGHT", 0, foot)
    self.give:SetWidth(self.movements:GetWidth())
    local me = core.character
    local rows = ready and Scaglie.movements(core, me) or {}
    local balance, week = 0, 0
    for _, row in ipairs(rows) do
        balance = balance + row.amount
        if at and row.at >= at - 7 * 86400 then
            week = week + row.amount
        end
    end
    Theme.setText(self.balance, Look.signed(balance))
    Theme.setText(self.week, (week > 0 and "+" or "") .. Look.signed(week))
    self.week:SetTextColor(unpack(week > 0 and colors.successText or colors.muted))
    local upcoming = ready and self:nextPrize(at)
    self.nextCaption:SetShown(upcoming ~= nil)
    self.nextRace:SetShown(upcoming ~= nil)
    if upcoming then
        Theme.setText(
            self.nextRace,
            ("%s · %s"):format(Widget.display(upcoming.title), Look.prizeLine(upcoming.prizes))
        )
    end
    -- Shop preview: item names from the client.
    for _, card in ipairs(self.cards) do
        local entry = card.entry
        local name, color = L.treasuryPreview[entry.category], colors.text
        if entry.item then
            local info = _G.C_Item and _G.C_Item.GetItemInfo or _G.GetItemInfo
            name = addon.GameNames.item(type(info) == "function" and info(entry.item) or entry.name)
            color = Theme.qualityColor(Theme.itemQuality(entry.item) or (entry.item == 13510 and 4 or 2))
        elseif entry.category == "events" then
            color = colors.shaman
        end
        Theme.setText(card.name, name)
        card.name:SetTextColor(unpack(color))
    end
    -- Movimenti: race prizes and what was given or taken by hand, newest first.
    local room = height - foot - HERO - sizes.gap - sizes.panelHeader - 30
    local slots = math.max(1, math.floor(room / MOVEMENT_ROW))
    slots = math.min(slots, #self.movementRows)
    local pages = math.max(1, math.ceil(#rows / slots))
    self.movementsPage = math.max(1, math.min(self.movementsPage, pages))
    local first = (self.movementsPage - 1) * slots
    for index, control in ipairs(self.movementRows) do
        local row = index <= slots and rows[first + index] or nil
        control:SetShown(row ~= nil)
        if row then
            Theme.setText(control.amount, (row.amount > 0 and "+" or "") .. Look.signed(row.amount))
            control.amount:SetTextColor(unpack(row.amount > 0 and colors.successText or colors.danger))
            local reason = row.place and L.scagliePlace:format(row.place) or Widget.display(row.reason or "")
            Theme.setText(
                control.title,
                row.direct and reason or ("%s · %s"):format(Widget.display(row.title or ""), reason)
            )
            Theme.setText(
                control.meta,
                shortDay(row.at, at)
                    .. " · "
                    .. (
                        row.direct and L.treasuryDirect
                        or row.kind == "tournament" and L.treasuryTournament
                        or L.treasuryCompetition
                    )
            )
        end
    end
    self.movements.count:SetText(#rows > 0 and tostring(#rows) or "")
    self.movementsEmpty:say(#rows == 0 and L.treasuryNoMovements or nil, L.treasuryNoMovementsHint)
    Theme.setText(self.movementsMore, pages > 1 and ("%d / %d"):format(self.movementsPage, pages) or "")
    for _, control in ipairs({ self.movementsPrevious, self.movementsNext }) do
        control:SetShown(pages > 1)
        local enabled = self.movementsPage ~= (control == self.movementsNext and pages or 1)
        control:SetEnabled(enabled)
        control:SetAlpha(enabled and 1 or 0.4)
    end
end
