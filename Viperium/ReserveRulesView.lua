local _, addon = ...
-- The rules of the loot of a raid, the tab of who organizes: the raid, how many
-- pieces each member reserves, when the choices are seen and when they close,
-- who has still to choose, and the pieces the guild keeps.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, sizes, display = Theme.colors, Theme.sizes, Widgets.display
local Catalogue, Reserves = addon.DungeonCatalogue, addon.RaidReserves
local View = addon.CalendarView
local text = L.reserves

local hardHeight = 58

--- The raids in the order they are met: { key, name }.
function Reserves.raidList(platform)
    local list = {}
    for index, key in ipairs(addon.Squads.order) do
        list[index] = { key = key, name = Catalogue.name(platform, key) }
    end
    return list
end

local function raidCaptions(list)
    local captions = {}
    for index, raid in ipairs(list) do
        captions[index] = display(raid.name)
    end
    return captions
end

--- The choice of the raid and how many pieces each one reserves, on the form of
--- the event and on the page of the rules. `onRaid(key)`, `onCount(count)`.
function Reserves.fields(parent, platform, onRaid, onCount)
    local raids = Reserves.raidList(platform)
    local self = {}
    self.raidCaption = Theme.caption(parent, text.raid)
    self.raid = Theme.choices(parent, raidCaptions(raids), function(index)
        onRaid(raids[index].key)
    end)
    self.countCaption = Theme.caption(parent, text.count)
    self.count = Theme.stepper(parent, function(delta)
        onCount(math.max(0, math.min(Reserves.maximum, (self.value or 0) + delta)))
    end)
    self.advice = Theme.text(parent, "meta", colors.muted)
    self.advice:SetWordWrap(true)
    self.parts = { self.raidCaption, self.raid, self.countCaption, self.count, self.advice }

    function self.show(_, shown)
        for _, part in ipairs(self.parts) do
            part:SetShown(shown)
        end
    end

    --- Writes the raid chosen and the count; without a raid no count.
    function self.set(_, raid, count)
        self.value = count
        local place
        for index, entry in ipairs(raids) do
            place = entry.key == raid and index or place
        end
        Theme.selectChoice(self.raid, place)
        Theme.setStepper(self.count, count, raid and 0 or count, raid and Reserves.maximum or count)
        Theme.setText(self.advice, raid and text.advised:format(Reserves.advised(raid)) or text.pickRaid)
    end

    --- Places them from `y` down within `width`; returns where they end.
    function self.layout(_, y, width)
        self.raidCaption:ClearAllPoints()
        self.raidCaption:SetPoint("TOPLEFT", 0, y)
        self.raid:ClearAllPoints()
        self.raid:SetPoint("TOPLEFT", 0, y - 18)
        y = y - 18 - Theme.layoutChoices(self.raid, width) - 14
        self.countCaption:ClearAllPoints()
        self.countCaption:SetPoint("TOPLEFT", 0, y)
        self.count:ClearAllPoints()
        self.count:SetPoint("TOPLEFT", 0, y - 18)
        self.advice:ClearAllPoints()
        self.advice:SetPoint("LEFT", self.count, "RIGHT", 12, 0)
        self.advice:SetWidth(math.max(60, width - 108))
        return y - 62
    end
    return self
end

function View:changeRules(changes)
    self:result(self.service:setReserveRules(self.service:get(self.key), changes))
end

function View:buildRules()
    local page = View.ui.frame(self.pane)
    self.rules = page
    page.back = Theme.pageBack(page, L.calendarBack, function()
        self:openBoard()
    end)
    page.back:SetPoint("TOPLEFT")
    local main, content = Theme.scrollPanel(page, text.rules)
    page.main, page.content = main, content
    main:SetPoint("TOPLEFT", 0, -34)
    main:SetPoint("BOTTOMLEFT", 0, 22)
    page.fields = Reserves.fields(content, self.core.platform, function(raid)
        self:changeRules({ raid = raid })
    end, function(count)
        local rules = Reserves.rules(self.service:get(self.key), self.core.platform:serverTime() or 0)
        self:changeRules({ count = count == rules.advised and "none" or count })
    end)
    page.shownCaption = Theme.caption(content, text.shown)
    page.shown = Theme.choices(content, text.shownChoices, function(index)
        self:changeRules({ hidden = index == 2 })
    end, true)
    page.closingCaption = Theme.caption(content, text.closing)
    page.closing = Theme.choices(content, text.closingChoices, function(index)
        self:changeRules({ manual = index == 2 })
    end, true)
    page.closingLine = Theme.text(content, "meta", colors.goldTitle)
    page.closingLine:SetWordWrap(true)
    page.close = Theme.actionButton(content, "secondary", text.closeNow, 130, function()
        self:askClosing()
    end, 30)
    page.people = Theme.text(content, "bar", colors.goldTitle)
    page.people:SetText(text.people)
    page.missing = Theme.text(content, "body", colors.text)
    page.missing:SetWordWrap(true)
    page.contested = Theme.text(content, "meta", colors.muted)
    page.contested:SetWordWrap(false)
    page.other = Theme.actionButton(content, "secondary", text.chooseOther, 180, function()
        self:pickMember()
    end, 30)
    page.other:SetWidth(math.ceil(Theme.textWidth(page.other.label, 7)) + 28)
    Theme.hint(page.other, text.chooseOther, { text.chooseOtherHelp })
    self:buildHard(page)
    page.picker = addon.NamePicker.new(page, true)
end

-- The pieces the guild keeps.
function View:buildHard(page)
    local side, content = Theme.scrollPanel(page, text.hardTitle)
    page.side, page.hardContent = side, content
    side:SetPoint("TOPRIGHT", 0, -34)
    side:SetPoint("BOTTOMRIGHT", 0, 22)
    side.scroll:SetPoint("BOTTOMRIGHT", -20, 44)
    page.main:SetPoint("RIGHT", side, "LEFT", -sizes.gap, 0)
    page.hardHelp = Theme.text(content, "meta", colors.muted)
    page.hardHelp:SetPoint("TOPLEFT")
    page.hardHelp:SetWordWrap(true)
    page.hardHelp:SetText(text.hardHelp)
    page.hardAdd = Theme.actionButton(side.body, "primary", text.hardAdd, 170, function()
        self:pickHard()
    end, 34)
    page.hardAdd:SetPoint("BOTTOMLEFT")
    page.hardAdd:SetPoint("BOTTOMRIGHT")
    page.hardRows = {}
end

function View:hardRow(index)
    local page = self.rules
    local row = page.hardRows[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, page.hardContent)
    row:SetHeight(hardHeight)
    row.rule = Theme.line(row, "BOTTOM", colors.divider)
    row.slot = Theme.itemSlot(row, 38)
    row.slot:SetPoint("LEFT", 0, 0)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetWordWrap(false)
    row.name:SetPoint("TOPLEFT", 48, -8)
    row.reason = addon.NamePicker.dropdown(row, text.reason, 132, 0, 0, function(_, menu)
        for _, letter in ipairs(Reserves.reasons) do
            menu:CreateRadio(text.reasons[letter], function(value)
                return not row.heir and value == row.letter
            end, function(value)
                self:result(self.service:keepPiece(self.service:get(self.key), row.id, value))
            end, letter)
        end
        menu:CreateButton(text.toPerson, function()
            self:pickHeir(row.id)
        end)
    end)
    row.reason:ClearAllPoints()
    row.reason:SetPoint("TOPLEFT", 48, -27)
    row.drop = Theme.iconButton(row, "close", text.drop, 24, function()
        self:result(self.service:keepPiece(self.service:get(self.key), row.id))
    end)
    row.drop:SetPoint("RIGHT", 0, 0)
    page.hardRows[index] = row
    return row
end

function View:askClosing()
    local record = self.service:get(self.key)
    local at = self.core.platform:serverTime()
    if not record or not at then
        return
    elseif Reserves.rules(record, at).closed then
        self:result(self.service:reopenReserves(record))
        return
    end
    self.confirm:ask({
        title = text.closeTitle,
        text = text.closeText,
        back = L.calendarDiscard,
        actions = {
            {
                text.closeNow,
                "primary",
                function()
                    self:result(self.service:closeReserves(self.service:get(self.key)))
                end,
            },
        },
    })
end

-- The pieces of the raid, to keep one for the guild.
function View:pickHard()
    local record, at = self.service:get(self.key), self.core.platform:serverTime()
    local rules = record and at and Reserves.rules(record, at)
    if not rules or not rules.raid then
        return
    end
    self.pieceRequests = 1000
    local function rows()
        local list = {}
        for _, id in ipairs(Catalogue.lootGroups(rules.raid).items) do
            local source = Catalogue.sources(rules.raid, id)[1]
            local name = addon.NameCatalog.itemName(self.core.platform, id)
            if name then
                list[#list + 1] = {
                    id = id,
                    name = name,
                    detail = Catalogue.sourceName(source),
                    item = true,
                }
            else
                self:pieceName(id)
            end
        end
        return list
    end
    self.rules.picker:open(text.hardAdd, function(query)
        return addon.NameCatalog.results(rows(), query)
    end, function(row)
        self:result(self.service:keepPiece(self.service:get(self.key), row.id, Reserves.reasons[1]))
    end)
end

-- Asks for a member, without the player unless `own`, or for the name of somebody
-- of another guild: choose(guid or place, name of the outsider).
local function pickPerson(self, title, outside, own, choose)
    local rows = {}
    for guid, member in pairs(self.core.roster.members) do
        local name = member.target
        if name and (own or guid ~= self.core.character) then
            rows[#rows + 1] = { id = guid, name = name, detail = member.className }
        end
    end
    self.rules.picker:open(title, function(query)
        local found = { unpack((addon.NameCatalog.results(rows, query))) }
        local outsider = Reserves.outside(query)
        local member = outsider and self.core.roster.byName[outsider:sub(2)]
        if outsider and not member then
            found[#found + 1] = { id = outsider, name = query, detail = outside, outsider = query }
        end
        return found
    end, function(row)
        choose(row.id, row.outsider)
    end)
end

-- Any member, to choose in their place.
function View:pickMember()
    pickPerson(self, text.chooseOther, text.outsiderAdd, false, function(guid, outsider)
        self:openReserves(self.key, guid, outsider)
    end)
end

-- Who has a piece the guild keeps.
function View:pickHeir(id)
    pickPerson(self, text.toPersonTitle, text.toOutsider, true, function(guid, outsider)
        self:result(self.service:keepPieceFor(self.service:get(self.key), id, guid, outsider))
    end)
end

local function put(region, y, width)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", 0, y)
    if width then
        region:SetWidth(width)
    end
end

function View:refreshRules(record, at)
    if not self.service:canAct(record.current, true) then
        self:openRaidTab("reserves")
        return
    end
    local page = self.rules
    local board = Reserves.read(self.core, record, at)
    local rules = board.rules
    local width = self:size()
    local sideWidth = math.max(230, math.min(360, math.floor(width * 0.4)))
    page.side:SetWidth(sideWidth)
    local inner = width - sideWidth - sizes.gap - 2 * sizes.panelPadding - 22
    Theme.setTrail(page.back, display(record.current.title))
    page.fields:set(rules.raid, rules.count)
    local y = page.fields:layout(0, inner)
    local soft = rules.count > 0
    for _, part in ipairs({
        page.shownCaption,
        page.shown,
        page.closingCaption,
        page.closing,
        page.closingLine,
        page.close,
        page.people,
        page.missing,
        page.contested,
        page.other,
    }) do
        part:SetShown(soft)
    end
    if soft then
        put(page.shownCaption, y)
        put(page.shown, y - 18)
        Theme.selectChoice(page.shown, rules.hidden and 2 or 1)
        Theme.layoutChoices(page.shown, inner)
        y = y - 64
        put(page.closingCaption, y)
        put(page.closing, y - 18)
        Theme.selectChoice(page.closing, rules.manual and 2 or 1)
        Theme.layoutChoices(page.closing, inner)
        y = y - 60
        Theme.setText(page.close, rules.closed and text.reopen or text.closeNow)
        put(page.close, y)
        page.closingLine:ClearAllPoints()
        page.closingLine:SetPoint("LEFT", page.close, "RIGHT", 12, 0)
        page.closingLine:SetWidth(math.max(60, inner - 142))
        Theme.setText(page.closingLine, View.closingWords(rules))
        y = self:drawPeople(board, y - 50, inner)
    end
    page.content:SetSize(inner, -y)
    self:drawHard(board, sideWidth - 2 * sizes.panelPadding - 22)
end

--- Who has still to choose, in words: how many have, the names and the pieces that
--- more than one wants.
function View.ui.peopleWords(board)
    local waiting, contested = {}, 0
    for _, entry in ipairs(board.members) do
        if entry.valid == 0 then
            waiting[#waiting + 1] = entry
        end
    end
    for _, wanted in pairs(board.byItem) do
        contested = contested + (#wanted > 1 and 1 or 0)
    end
    local words
    if #board.members == 0 then
        words = text.nobody
    elseif #waiting == 0 then
        words = text.allChosen
    else
        words = (#waiting == 1 and text.missingOne or text.missing):format((View.ui.reserveNames(waiting)))
    end
    local title = text.people
    if #board.members > 0 then
        title = title .. " · " .. text.chosenCount:format(board.chosen, #board.members)
    end
    return title, words, contested
end

-- Writes them. Returns where it ends.
function View:drawPeople(board, y, inner)
    local page = self.rules
    local title, words, contested = View.ui.peopleWords(board)
    put(page.people, y)
    Theme.setText(page.people, title)
    put(page.missing, y - 24, inner)
    Theme.setText(page.missing, words)
    y = y - 24 - math.ceil(page.missing:GetStringHeight() or 16) - 6
    put(page.contested, y)
    page.contested:SetShown(contested > 0)
    Theme.setText(page.contested, text.contested:format(contested))
    y = y - (contested > 0 and 24 or 4)
    put(page.other, y - 4)
    return y - 44
end

function View:drawHard(board, inner)
    local page, ids = self.rules, {}
    for id in pairs(board.hard) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    self.pieceRequests = Reserves.maxHard
    page.hardHelp:SetWidth(inner)
    local top = math.ceil(page.hardHelp:GetStringHeight() or 32) + 8
    for index, id in ipairs(ids) do
        local row = self:hardRow(index)
        row.id, row.letter, row.heir = id, board.hard[id], board.heirs[id]
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -top - (index - 1) * hardHeight)
        row:SetWidth(inner)
        row:Show()
        Theme.setItemSlot(row.slot, id)
        local name, color = self:pieceName(id)
        Theme.fitText(row.name, name, "body", inner - 80)
        row.name:SetTextColor(unpack(color))
        addon.NamePicker.caption(
            row.reason,
            row.heir and (View.ui.reserveNames({ row.heir })) or text.reasons[row.letter]
        )
        Theme.hint(row.reason, text.reason, { View.ui.keptWords(board, id) })
    end
    for index = #ids + 1, #page.hardRows do
        page.hardRows[index]:Hide()
    end
    page.hardContent:SetSize(inner, top + #ids * hardHeight)
    Theme.allow(
        page.hardAdd,
        board.rules.raid ~= nil and #ids < Reserves.maxHard,
        board.rules.raid and L.reservesHardLimit or text.pickRaid
    )
end
