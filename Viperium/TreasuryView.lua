local _, addon = ...
-- Gilda › Scaglie: the balance and where Scaglie come from on the left, the
-- movements and a look at the guild shop on the right. The shop is not active
-- yet (owner, 2026-12-21): its items are fixed placeholders and nothing can be
-- redeemed. The administrator and the guild leader also give and take Scaglie
-- here, outside every event (Adjustments.lua).
local L, Widget, Date = addon.L, addon.Widgets, addon.CalendarDate
local Theme, Scaglie, Look = addon.Theme, addon.Scaglie, addon.ScaglieUI
local colors, sizes = Theme.colors, Theme.sizes
local View = {}
View.__index = View
addon.TreasuryView = View

local heroHeight, columnGap, lineHeight, tileHeight, giveHeight = 110, 32, 32, 96, 34
-- Placeholder shop items. Item names come from the client in English; the
-- other two use plain interface icons.
View.preview = {
    { item = 14046, name = "Runecloth Bag", category = "guildBank", price = 300 },
    { item = 13510, name = "Flask of the Titans", category = "guildBank", price = 900 },
    { icon = "Interface\\Icons\\INV_Misc_Coin_01", category = "gold", price = 100 },
    { icon = "Interface\\Icons\\INV_Misc_Note_01", category = "events", price = 50 },
}

local function line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    return text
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
    self:buildSources(pane)
    self:buildShop(pane)
    self:buildMovements(pane)
    self.give = Theme.actionButton(pane, "secondary", L.adjustDirect, 200, function()
        self:need("adjustment")
        self.adjustment:open(core.competitions.adjustments:directKey())
        self.adjusting = true
        self:refresh()
    end, giveHeight)
    self.give:SetPoint("BOTTOMLEFT")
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
    for _, part in ipairs({ self.hero, self.sources, self.shop, self.movements }) do
        part:SetShown(not open)
    end
    return open
end

function View:buildHero(pane)
    local hero = CreateFrame("Frame", nil, pane)
    hero:SetPoint("TOPLEFT")
    hero:SetHeight(heroHeight)
    Theme.rectangle(hero, colors.surface):SetAllPoints()
    self.hero = hero
    local mark = Look.mark(hero, 48)
    mark:SetPoint("LEFT", 20, 0)
    local caption = line(hero, "body", colors.secondary)
    caption:SetPoint("TOPLEFT", 88, -18)
    caption:SetText(L.treasuryBalance)
    self.balance = line(hero, "banner", colors.goldBright)
    self.balance:SetPoint("TOPLEFT", 88, -36)
    self.week = line(hero, "meta", colors.successText)
    self.week:SetPoint("TOPLEFT", 88, -76)
end

-- Where Scaglie come from and the next race that gives some.
function View:buildSources(pane)
    local part = Theme.part(pane, L.treasurySources)
    part:SetPoint("TOPLEFT", self.hero, "BOTTOMLEFT", 0, -16)
    self.sources = part
    for index, entry in ipairs(L.treasuryWays) do
        local row = CreateFrame("Frame", nil, part.body)
        row:SetHeight(lineHeight)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * lineHeight)
        row:SetPoint("RIGHT")
        Theme.line(row, "BOTTOM", colors.divider)
        local name = line(row, "body", colors.text)
        name:SetPoint("LEFT")
        name:SetText(entry[1])
        local note = line(row, "meta", colors.muted)
        note:SetPoint("RIGHT")
        note:SetText(entry[2])
    end
    local ways = #L.treasuryWays * lineHeight
    self.nextCaption = line(part.body, "meta", colors.muted)
    self.nextCaption:SetPoint("TOPLEFT", 0, -ways - 14)
    self.nextCaption:SetText(L.treasuryNext)
    self.nextRace = Theme.text(part.body, "body", colors.text)
    self.nextRace:SetPoint("TOPLEFT", 0, -ways - 30)
    self.nextRace:SetPoint("RIGHT")
    self.nextRace:SetWordWrap(true)
    part:SetHeight(sizes.partHeader + sizes.partGap + ways + 70)
end

-- The shop preview: dimmed tiles under "Non ancora aperta".
function View:buildShop(pane)
    local shop = Theme.part(pane, L.treasuryShop)
    shop:SetPoint("BOTTOMRIGHT")
    shop:SetHeight(sizes.partHeader + sizes.partGap + tileHeight)
    self.shop = shop
    self.inactive = Theme.chip(shop.header, "grey", L.treasuryInactive)
    self.inactive:SetPoint("LEFT", shop.title, "RIGHT", 10, 0)
    self.cards = {}
    for index, entry in ipairs(View.preview) do
        local card = CreateFrame("Frame", nil, shop.body)
        card:SetHeight(tileHeight)
        card:SetAlpha(0.6)
        Theme.rectangle(card, colors.surface):SetAllPoints()
        if entry.item then
            card.slot = Theme.itemSlot(card, 36)
            Theme.setItemSlot(card.slot, entry.item)
        else
            card.slot = Theme.slot(card, 36)
            local icon = card.slot:CreateTexture(nil, "ARTWORK")
            icon:SetPoint("TOPLEFT", 1, -1)
            icon:SetPoint("BOTTOMRIGHT", -1, 1)
            icon:SetTexture(entry.icon)
        end
        card.slot:SetPoint("TOP", 0, -8)
        card.name = line(card, "meta", colors.text)
        card.name:SetPoint("TOPLEFT", 6, -50)
        card.name:SetPoint("RIGHT", -6, 0)
        card.name:SetJustifyH("CENTER")
        card.price = line(card, "body", colors.goldBright)
        card.price:SetPoint("TOP", 9, -70)
        card.price:SetText(Look.amount(entry.price))
        card.mark = Look.mark(card, 16)
        card.mark:SetPoint("RIGHT", card.price, "LEFT", -4, 0)
        card.entry = entry
        self.cards[index] = card
    end
end

function View:buildMovements(pane)
    local movements = Theme.part(pane, L.treasuryMovements)
    movements:SetPoint("TOPRIGHT")
    movements:SetPoint("BOTTOMRIGHT", self.shop, "TOPRIGHT", 0, 14)
    self.movements = movements
    self.table = addon.ListTable.new(movements.body, {
        columns = {
            { key = "amount", width = 48, right = true, style = "rail" },
            { key = "title", share = 1, meta = true },
        },
        headless = true,
        rowHeight = 44,
        draw = function(row, entry)
            local amount = (entry.amount > 0 and "+" or "") .. Look.signed(entry.amount)
            row:put("amount", amount, entry.amount > 0 and colors.successText or colors.danger)
            row:put("title", entry.name, nil, entry.note)
        end,
    })
    self.table.frame:SetAllPoints()
    self.movementsEmpty = addon.PageParts.notice(movements.body, "treasury")
end

local function shortDay(at, now)
    local _, month, day = Date.parts(Date.midnight(Date.toRome(at)))
    if Date.midnight(Date.toRome(at)) == Date.midnight(Date.toRome(now)) then
        local _, _, _, hour, minute = Date.parts(Date.toRome(at))
        return L.treasuryToday:format(hour, minute)
    end
    return ("%d %s"):format(day, L.calendarMonths[month]:sub(1, 3):lower())
end

--- The next race whose first place is worth Scaglie: a competition not yet
--- over, hidden ones too, or an open tournament.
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
        if not record.cancelled and not record.seal and addon.CompetitionModel.limit(event) > at then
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

function View:layout(width, gives)
    local left = math.max(250, math.floor((width - columnGap) * 0.42))
    local right = width - left - columnGap
    self.hero:SetWidth(left)
    self.sources:SetWidth(left)
    self.movements:SetWidth(right)
    self.shop:SetWidth(right)
    self.give:SetShown(gives)
    self.give:SetWidth(math.min(left, math.ceil(Theme.textWidth(self.give.label, 8)) + 36))
    local size = math.floor((right - (#self.cards - 1) * 8) / #self.cards)
    for index, card in ipairs(self.cards) do
        card:SetPoint("TOPLEFT", (index - 1) * (size + 8), 0)
        card:SetWidth(size)
    end
end

-- A movement as it reads in the list: why, then when and from what.
local function describe(row, at)
    local reason = row.place and L.scagliePlace:format(row.place) or Widget.display(row.reason or "")
    local kind = row.direct and L.treasuryDirect
        or row.kind == "tournament" and L.treasuryTournament
        or L.treasuryCompetition
    return {
        amount = row.amount,
        name = row.direct and reason or ("%s · %s"):format(Widget.display(row.title or ""), reason),
        note = shortDay(row.at, at) .. " · " .. kind,
    }
end

--- `quiet` marks the refresh of every half second.
function View:refresh(quiet)
    local core = self.core
    local at = core.platform:serverTime()
    local ready = at and core:verified() and core.guild ~= nil
    if addon.PageParts.settled(self, ready and at, quiet) then
        return
    end
    local width = self.pane:GetWidth()
    if type(width) ~= "number" or width <= 0 then
        width = (self.parent:GetWidth() or sizes.window[1]) - sizes.contentLeft - sizes.padX - sizes.frame
    end
    local height = self.pane:GetHeight()
    if type(height) ~= "number" or height <= 0 then
        height = (self.parent:GetHeight() or sizes.window[2]) - sizes.contentTop - 18
    end
    if not ready and self.drawn == core.character then
        -- The client is reading the roster again: the page keeps what it shows.
        -- UI.lua closes it when the access is gone.
        return
    end
    self.drawn = ready and core.character or nil
    local gives = ready and core.competitions.adjustments:canAdjust() or false
    if self:showAdjustment(width, height) then
        self.give:Hide()
        return
    end
    self:layout(width, gives)
    local rows = ready and Scaglie.movements(core, core.character) or {}
    local balance, week = 0, 0
    local entries = {}
    for index, row in ipairs(rows) do
        balance = balance + row.amount
        if row.at >= at - 7 * 86400 then
            week = week + row.amount
        end
        entries[index] = describe(row, at)
    end
    Theme.setText(self.balance, Look.signed(balance))
    Theme.setText(
        self.week,
        week == 0 and L.treasuryWeekNone
            or L.treasuryWeek:format((week > 0 and "+" or "") .. Look.signed(week))
    )
    self.week:SetTextColor(unpack(week > 0 and colors.successText or colors.muted))
    local upcoming = ready and self:nextPrize(at)
    local shown = upcoming and true or false
    self.nextCaption:SetShown(shown)
    self.nextRace:SetShown(shown)
    if shown then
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
        end
        Theme.setText(card.name, name)
        card.name:SetTextColor(unpack(color))
    end
    Theme.setText(self.movements.count, #rows > 0 and tostring(#rows) or "")
    self.movementsEmpty:say(#rows == 0 and L.treasuryNoMovements or nil, L.treasuryNoMovementsHint)
    self.table:set(entries)
end
