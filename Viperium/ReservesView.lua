local _, addon = ...
-- The loot of a raid that is spoken for, as a tab of the page of its event: the
-- pieces of the player, all the loot with who wants it and, where there is
-- room, who has chosen. Who organizes opens the same page for another member.
-- The rules are in ReserveRulesView.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, display = Theme.colors, Widgets.display
local Catalogue, Reserves, Words = addon.DungeonCatalogue, addon.RaidReserves, addon.CalendarWords
local View = addon.CalendarView
local frame = View.ui.frame
local text = L.reserves

local top, cardHeight, cardGap = 34, 54, 8
local tabsHeight, sideWidth, sideFrom, seatHeight = 28, 250, 780, 36
local requestsPerRefresh = 20

local line = Theme.textLine

local nameOf = Widgets.memberName

--- The names of some members in the color of their class.
local function names(entries, without)
    local list = {}
    for _, entry in ipairs(entries) do
        if entry.guid ~= without then
            list[#list + 1] = Theme.colored(nameOf(entry.member), Theme.classColor(entry.member.classID))
        end
    end
    return table.concat(list, ", "), #list
end
View.ui.reserveNames = names

--- What is known of a piece the guild keeps: who has it, else the reason.
function View.ui.keptWords(board, id)
    local heir = board.heirs[id]
    return heir and text.keptFor:format((names({ heir }))) or text.reasonLines[board.hard[id]]
end

-- The tabs of a raid -------------------------------------------------------------

local screens = { detail = true, reserves = true, rules = true, report = true }

--- The tabs of a raid: { key, caption }. The rules are for who organizes. Once it is over
--- there is nothing left to choose, and what the evening was takes the place of both.
function View:raidTabsOf(record)
    local report, tabs = self:reportOf(record), { { "detail", text.tabs.detail } }
    if not (report and self:reportOver(record, report)) then
        tabs[2] = { "reserves", text.tabs.reserves }
        if self.service:canAct(record.current, true) then
            tabs[3] = { "rules", text.tabs.rules }
        end
    end
    if report then
        tabs[#tabs + 1] = { "report", L.raidReport.tab }
    end
    return tabs
end

--- The tabs over the page of a raid.
function View:drawRaidTabs(record)
    local shown = record ~= nil and record.current.kind == "raid" and screens[self.screen] == true
    if not shown then
        if self.raidTabs then
            self.raidTabs:Hide()
        end
        return
    end
    local bar = self.raidTabs
    if not bar then
        bar = Theme.segmentedBar(self.pane, tabsHeight, function(screen)
            self:openRaidTab(screen)
        end)
        bar:SetPoint("TOPRIGHT", 0, 2)
        self.raidTabs = bar
    end
    local tabs, keys = self:raidTabsOf(record), {}
    for index, tab in ipairs(tabs) do
        keys[index] = tab[1]
    end
    local drawn = table.concat(keys, " ")
    if bar.drawn ~= drawn then
        bar.drawn = drawn
        bar:set(tabs)
    end
    bar:select(self.screen)
    bar:Show()
end

function View:openRaidTab(screen)
    if screen == "detail" then
        self:openEvent(self.key)
    else
        self.screen, self.message, self.reserveFor = screen, nil, nil
        self.confirm:Hide()
        self:refresh()
    end
end

--- Opens the choices of a raid, for the player or for `target`, who has a
--- `name` when of another guild.
function View:openReserves(key, target, name)
    self.key, self.reserveFor = key, target ~= self.core.character and target or nil
    self.reserveName = name
    self.screen, self.message = "reserves", nil
    self.confirm:Hide()
    self:refresh()
end

--- When the choices close, in words.
function View.closingWords(rules)
    if rules.closed then
        return text.closed
    elseif not rules.closes then
        return text.closesByHand
    end
    return text.closesAt:format(Words.moment(rules.closes))
end

-- The page -------------------------------------------------------------------------

local function card(parent, onDrop)
    local box = CreateFrame("Frame", nil, parent)
    box:SetHeight(cardHeight)
    box.edges = select(2, Theme.roundBox(box, colors.surface, colors.divider))
    box.slot = Theme.itemSlot(box, 38)
    box.slot:SetPoint("LEFT", 8, 0)
    box.name = line(box, "body", colors.text)
    box.name:SetPoint("TOPLEFT", 56, -10)
    box.name:SetPoint("RIGHT", -34, 0)
    box.sub = line(box, "meta", colors.secondary)
    box.sub:SetPoint("TOPLEFT", 56, -30)
    box.sub:SetPoint("RIGHT", -34, 0)
    box.free = line(box, "body", colors.muted)
    box.free:SetPoint("LEFT", 14, 0)
    box.free:SetPoint("RIGHT", -10, 0)
    box.drop = Theme.iconButton(box, "close", text.drop, 24, function()
        onDrop(box.id)
    end)
    box.drop:SetPoint("RIGHT", -6, 0)
    return box
end

function View:buildReserves()
    local page = frame(self.pane)
    self.reserves = page
    page.back = Theme.pageBack(page, L.calendarBack, function()
        self:openBoard()
    end)
    page.back:SetPoint("TOPLEFT")
    page.title = line(page, "bar", colors.goldTitle)
    page.title:SetPoint("TOPLEFT", 0, -top)
    page.closes = line(page, "body", colors.goldTitle)
    page.closes:SetPoint("TOPRIGHT", 0, -top - 3)
    page.closes:SetJustifyH("RIGHT")
    page.help = line(page, "meta", colors.muted)
    page.help:SetPoint("TOPLEFT", 0, -top - 24)
    page.own = Theme.link(page, text.back, function()
        self:openReserves(self.key)
    end)
    page.own:SetPoint("LEFT", page.help, "RIGHT", 14, 0)
    page.cards = {}
    for index = 1, Reserves.maximum do
        page.cards[index] = card(page, function(id)
            self:book(id)
        end)
    end
    self.reserveFilter = "best"
    page.filters = Theme.segmentedBar(page, 32, function(key)
        self.reserveFilter = key
        page.list.scroll:SetVerticalScroll(0)
        self:refresh()
    end)
    page.record = Theme.link(page, L.lootNight.openRecord, function()
        self.go.lootRecord()
    end)
    page.list = self:reserveList(page)
    page.empty = Theme.text(page.list.frame, "body", colors.muted)
    page.empty:SetPoint("TOPLEFT", 0, -10)
    page.empty:SetPoint("TOPRIGHT", -10, -10)
    page.empty:SetWordWrap(true)
    page.side = self:reserveSide(page)
end

--- Takes or gives up a piece, for the player or for who the page is open on.
function View:book(id)
    self:result(self.service:toggleReserve(self.service:get(self.key), id, self.reserveFor, self.reserveName))
end

function View:reserveList(page)
    local list
    list = addon.ListTable.new(page, {
        columns = {
            { key = "piece", caption = text.piece, share = 11, meta = true },
            { key = "who", caption = text.who, share = 10, meta = true },
        },
        headless = true,
        rowHeight = 50,
        lead = 50,
        trail = 104,
        build = function(row)
            row.slot = Theme.itemSlot(row, 38)
            row.slot:SetPoint("LEFT", 2, 0)
            row.action = Theme.actionButton(row, "secondary", text.book, 92, function()
                self:book(row.entry.id)
            end, 28)
            row.action:SetPoint("RIGHT", -4, 0)
        end,
        draw = function(row, entry)
            self:drawPiece(row, entry)
        end,
    })
    list.frame:SetPoint("BOTTOM", 0, 22)
    return list
end

-- Who has chosen, beside the loot.
function View.reserveSide(_, page)
    local side = CreateFrame("Frame", nil, page)
    side:SetWidth(sideWidth)
    side:SetPoint("TOPRIGHT", 0, -top - 30)
    side:SetPoint("BOTTOMRIGHT", 0, 22)
    side.title = line(side, "bar", colors.goldTitle)
    side.title:SetPoint("TOPLEFT")
    side.title:SetText(text.chosen)
    side.count = line(side, "body", colors.text)
    side.count:SetPoint("TOPRIGHT", 0, -3)
    side.none = line(side, "body", colors.muted)
    side.none:SetPoint("TOPLEFT", 0, -32)
    side.none:SetText(text.nobody)
    side.scroll = Widgets.scrollFrame(side)
    side.scroll:ClearAllPoints()
    side.scroll:SetPoint("TOPLEFT", 0, -28)
    side.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    side.rows = {}
    return side
end

function View:reserveSeat(index)
    local side = self.reserves.side
    local row = side.rows[index]
    if row then
        return row
    end
    row = Theme.tableRow(side.scroll.content, function()
        if row.guid and self.canChoose then
            self:openReserves(self.key, row.guid, row.outsider)
        end
    end)
    row:SetHeight(seatHeight)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * seatHeight)
    row.name = line(row, "body", colors.text)
    row.name:SetPoint("LEFT", 6, 0)
    row.state = line(row, "meta", colors.muted)
    row.state:SetPoint("RIGHT", -6, 0)
    row.slots = {}
    for place = 1, Reserves.maximum do
        row.slots[place] = Theme.itemSlot(row, 26)
        row.slots[place]:SetPoint("RIGHT", -4 - (place - 1) * 29, 0)
    end
    side.rows[index] = row
    return row
end

function View:drawSeats(board)
    local side, secret = self.reserves.side, Reserves.secret(board.rules)
    Theme.setText(side.count, text.chosenCount:format(board.chosen, #board.members))
    side.none:SetShown(#board.members == 0)
    local width = sideWidth - 14
    side.scroll.content:SetWidth(width)
    for index, entry in ipairs(board.members) do
        local row = self:reserveSeat(index)
        local open = not secret or entry.guid == self.core.character
        local shown = open and #entry.items or 0
        row.guid, row.outsider = entry.guid, entry.outside and entry.member.target or nil
        row:SetWidth(width)
        row:Show()
        Theme.selectRow(row, entry.guid == (self.reserveFor or self.core.character))
        for place, slot in ipairs(row.slots) do
            local item = place <= shown and entry.items[place] or nil
            slot:SetShown(item ~= nil)
            if item then
                Theme.setItemSlot(slot, item.id)
                slot:SetAlpha(item.state == "ok" and 1 or 0.35)
            end
        end
        Theme.setText(row.state, shown > 0 and "" or entry.valid > 0 and text.picked or text.waits)
        row.state:SetTextColor(unpack(entry.valid > 0 and colors.successText or colors.muted))
        local taken = shown > 0 and shown * 29 + 6 or math.ceil(Theme.textWidth(row.state, 6)) + 10
        Theme.fitText(row.name, nameOf(entry.member), "body", width - 12 - taken)
        row.name:SetWidth(width - 12 - taken)
        row.name:SetTextColor(unpack(Theme.classColor(entry.member.classID)))
        Theme.hint(row, nameOf(entry.member), {
            entry.row and entry.row.actor ~= entry.guid and not entry.row.final and text.byLeader or nil,
            entry.outside and text.outsider or nil,
            self.canChoose and text.chooseFor or nil,
        })
    end
    for index = #board.members + 1, #side.rows do
        side.rows[index]:Hide()
    end
    Widgets.fitScroll(side.scroll, #board.members * seatHeight)
end

-- The loot ------------------------------------------------------------------------

-- The name of a piece; what the client does not know yet is asked for, a few
-- at a time.
function View:pieceName(id)
    local platform = self.core.platform
    local name = addon.NameCatalog.itemName(platform, id)
    if not name then
        self.pieceAsked = self.pieceAsked or {}
        if not self.pieceAsked[id] and (self.pieceRequests or 0) > 0 then
            self.pieceAsked[id], self.pieceRequests = true, self.pieceRequests - 1
            local items = platform.api.C_Item
            platform:read(items and items.RequestLoadItemDataByID, id)
        end
    end
    return display(name or text.loading), name and Theme.qualityColor(Theme.itemQuality(id)) or colors.muted
end

-- The best pieces of the player's build, by the lists of the guide, and the build.
function View:bestPieces()
    local core = self.core
    local squads = addon.Squads.of(core)
    squads:advance({ core.character }, core.platform:time() or 0)
    local known = squads:fit(core.character)
    local build = known.fit and known.fit.build or known.build
    return addon.PreRaid.pieces(build), build
end

--- The loot of a raid under a filter, in the order it is listed: for the player
--- the best of the build first and then the largest gain; else boss by boss.
function View:reserveEntries(board, filter)
    local loot, entries = Catalogue.lootGroups(board.rules.raid), {}
    if filter == "best" then
        local pieces, build = self:bestPieces()
        local values = addon.DungeonUpgrades.of(self.core).values
        for _, id in ipairs(loot.items) do
            local value = values[id] or nil
            -- What the player has already is not to be reserved.
            local best = (pieces[id] == "raid" or pieces[id] == "both")
                and addon.PreRaid.missing(self.core, build, id)
            if best or value then
                entries[#entries + 1] = {
                    id = id,
                    best = best,
                    value = value,
                    gain = value and value.percent or 0,
                }
            end
        end
        table.sort(entries, function(a, b)
            if a.best ~= b.best then
                return a.best
            end
            return a.gain > b.gain or a.gain == b.gain and a.id < b.id
        end)
        return entries
    end
    local listed = {}
    for _, group in ipairs(loot.groups) do
        local rows = {}
        for _, id in ipairs(group.items) do
            if not listed[id] and (filter == "all" or board.byItem[id] or board.hard[id]) then
                listed[id], rows[#rows + 1] = true, { id = id }
            end
        end
        if #rows > 0 then
            entries[#entries + 1] = { heading = display(Catalogue.sourceName(group)) }
            for _, row in ipairs(rows) do
                entries[#entries + 1] = row
            end
        end
    end
    return entries
end

-- The choice the open member made of a piece or false, and whether they may reserve it.
local function choiceOf(self, board, id)
    local target, mine = board.byGuid[self.reserveFor or self.core.character], false
    for _, choice in ipairs(target and target.items or {}) do
        mine = mine or choice.id == id and choice
    end
    local rules = board.rules
    local open = not self.reserveIssue
        and not mine
        and not board.hard[id]
        and Reserves.bookable(self.core, rules.raid, id)
    return mine, open, target ~= nil and target.valid >= rules.count
end

View.ui.choiceOf = choiceOf

-- The first of the best pieces that can be reserved now: the only gold button.
local function firstChoice(self, board, entries)
    for _, entry in ipairs(self.reserveFilter == "best" and entries or {}) do
        local _, open, full = choiceOf(self, board, entry.id)
        if open and not full then
            return entry.id
        end
    end
end

function View:drawPiece(row, entry)
    local shown = entry.heading == nil
    row.slot:SetShown(shown)
    row.action:SetShown(false)
    if not shown then
        return
    end
    local board = self.reserveBoard
    local id, rules = entry.id, board.rules
    Theme.setItemSlot(row.slot, id)
    local name, color = self:pieceName(id)
    local slot = addon.DungeonLootModel.slot(Catalogue.itemFacts(self.core.platform, id))
    local set = addon.PieceCosts.raidToken(id)
    -- A corrupted piece counts for the slot of the piece it becomes.
    local meta = set and L.equipmentSlots[set.part.slot .. "Slot"] or L.dungeonLootSlots[slot]
    if self.reserveFilter == "best" then
        local source = Catalogue.sources(rules.raid, id)[1]
        local gain = entry.value and addon.ComparisonPresentation.brief(entry.value)
        meta = display(Catalogue.sourceName(source))
            .. " · "
            .. (
                entry.best and text.bis .. " " .. display(meta)
                or gain and text.gain:format(gain)
                or display(meta)
            )
    end
    row:put("piece", name, color, display(meta))
    local wanted, reason = board.byItem[id] or {}, board.hard[id]
    local bookable = Reserves.bookable(self.core, rules.raid, id)
    if reason then
        row:put("who", text.hard, colors.goldTitle, View.ui.keptWords(board, id))
    elseif not bookable then
        row:put("who", text.notBooked, colors.muted, "")
    elseif #wanted == 0 then
        row:put("who", rules.count > 0 and text.open or "", colors.successText, "")
    else
        local secret = Reserves.secret(rules)
        row:put(
            "who",
            #wanted == 1 and text.one or text.many:format(#wanted),
            #wanted > 1 and colors.goldTitle or colors.text,
            secret and "" or (names(wanted))
        )
    end
    local mine, open, full = choiceOf(self, board, id)
    if self.reserveIssue or not (mine or open) then
        return
    end
    row.action:Show()
    Theme.setText(row.action, mine and text.drop or text.book)
    Theme.styleButton(row.action, id == self.reserveFirst and "primary" or "secondary")
    Theme.allow(row.action, mine or not full, L.reservesFull)
end

-- Refresh ---------------------------------------------------------------------------

-- What a chosen piece says under its name.
local function choiceWords(self, board, choice, guid)
    if choice.state ~= "ok" then
        return text.state[choice.state], colors.goldTitle
    end
    local others, count = names(board.byItem[choice.id], guid)
    if count == 0 then
        return guid == self.core.character and text.only or text.onlyOther, colors.successText
    elseif Reserves.secret(board.rules) then
        return text.alsoCount:format(count), colors.secondary
    end
    return (count == 1 and text.also or text.alsoMany):format(others), colors.secondary
end

View.ui.choiceWords = choiceWords

--- The chosen pieces and the places still free. Returns the height they take.
function View:drawChoices(board, guid, width)
    local page, entry, rules = self.reserves, board.byGuid[guid], board.rules
    local items = entry and entry.items or {}
    local free = math.max(0, rules.count - (entry and entry.valid or 0))
    local count = self.reserveIssue ~= nil and #items == 0 and not rules.closed and 0
        or math.min(Reserves.maximum, #items + free)
    local columns = math.max(1, math.min(count, width >= 720 and 3 or width >= 460 and 2 or 1))
    local size = math.floor((width - (columns - 1) * cardGap) / columns)
    for index, box in ipairs(page.cards) do
        local choice = items[index]
        box:SetShown(index <= count)
        if index <= count then
            box:ClearAllPoints()
            box:SetPoint(
                "TOPLEFT",
                (index - 1) % columns * (size + cardGap),
                -top - 48 - math.floor((index - 1) / columns) * (cardHeight + cardGap)
            )
            box:SetWidth(size)
            box.id = choice and choice.id
            for _, part in ipairs({ box.slot, box.name, box.sub }) do
                part:SetShown(choice ~= nil)
            end
            box.drop:SetShown(choice ~= nil and self.reserveIssue == nil)
            Theme.setText(box.free, choice and "" or self.reserveIssue and text.freeClosed or text.free)
            local good = choice ~= nil and choice.state == "ok"
            Theme.setOutline(box.edges, good and colors.success or choice and colors.gold or colors.divider)
            if choice then
                local name, color = self:pieceName(choice.id)
                Theme.setItemSlot(box.slot, choice.id)
                Theme.fitText(box.name, name, "body", size - 90)
                box.name:SetTextColor(unpack(color))
                local words, tone = choiceWords(self, board, choice, guid)
                Theme.setText(box.sub, words)
                box.sub:SetTextColor(unpack(tone))
            end
        end
    end
    return math.ceil(count / columns) * (cardHeight + cardGap)
end

function View:refreshReserves(record, at)
    local page, core = self.reserves, self.core
    local board = Reserves.read(core, record, at)
    local rules, guid = board.rules, self.reserveFor or core.character
    local member = self.reserveFor and self.reserveName and { name = self.reserveName }
        or core.roster.members[guid]
    self.canChoose = self.service:canAct(record.current, true) == true
    if self.reserveFor and (not member or not self.canChoose) then
        self.reserveFor, guid = nil, core.character
    end
    self.reserveBoard, self.pieceRequests = board, requestsPerRefresh
    self.reserveIssue = self.service:reserveProblem(record, guid, board)
    if self.reserveIssue == "reservesNoRaid" and self.canChoose then
        self.reserveIssue = "reservesNoRaidLeader"
    end
    Theme.setTrail(page.back, display(record.current.title))
    Theme.setText(page.title, self.reserveFor and text.of:format(nameOf(member)) or text.mine)
    page.own:SetShown(self.reserveFor ~= nil)
    Theme.setText(page.closes, rules.raid and rules.count > 0 and View.closingWords(rules) or "")
    -- Closed is already written on the right.
    local issue = self.reserveIssue ~= "reservesClosed" and self.reserveIssue
    Theme.setText(page.help, issue and L[issue] or text.help)
    page.help:SetTextColor(unpack(issue and colors.goldTitle or colors.muted))
    local width = self:size()
    local wide = width >= sideFrom and rules.raid ~= nil
    local main = wide and width - sideWidth - 24 or width
    page.side:SetShown(wide)
    page.filters:SetShown(rules.raid ~= nil)
    page.record:Hide()
    page.list.frame:SetShown(rules.raid ~= nil)
    if not rules.raid then
        for _, box in ipairs(page.cards) do
            box:Hide()
        end
        return
    end
    local y = top + 48 + self:drawChoices(board, guid, main) + 4
    if page.filterFor ~= (self.reserveFor or "") then
        page.filterFor = self.reserveFor or ""
        self.reserveFilter = self.reserveFor and "all" or "best"
        page.filters:set({
            not self.reserveFor and { "best", text.filters.best } or { "all", text.filters.all },
            not self.reserveFor and { "all", text.filters.all } or { "taken", text.filters.taken },
            not self.reserveFor and { "taken", text.filters.taken } or nil,
        })
    end
    page.filters:select(self.reserveFilter)
    page.filters:ClearAllPoints()
    page.filters:SetPoint("TOPLEFT", 0, -y)
    local night = core.lootNight
    page.record:SetShown(self.go.lootRecord ~= nil and night ~= nil and night:evenings()[1] ~= nil)
    page.record:ClearAllPoints()
    page.record:SetPoint("TOPLEFT", main - page.record:GetWidth(), -y - 4)
    page.list.frame:ClearAllPoints()
    page.list.frame:SetPoint("TOPLEFT", 0, -y - 40)
    page.list.frame:SetPoint("BOTTOM", 0, 22)
    page.list.frame:SetWidth(main)
    if not self.reserveFor then
        addon.DungeonUpgrades.of(core):measure(Catalogue.equipment(rules.raid) or {})
    end
    local entries = self:reserveEntries(board, self.reserveFilter)
    Theme.setText(page.empty, #entries == 0 and text.empty[self.reserveFilter] or "")
    self.reserveFirst = firstChoice(self, board, entries)
    page.list:set(entries)
    if wide then
        self:drawSeats(board)
    end
end

--- What the page of the event says of the loot, one line for each thing. `counted`
--- when the choices of the player are already in the rows before the raid.
function View:reserveNotes(record, board, notes, counted)
    if record.current.kind ~= "raid" then
        return
    end
    local rules, own = board.rules, not counted and board.byGuid[self.core.character]
    if rules.count > 0 then
        notes[#notes + 1] = (own and text.lineOwn or text.line):format(rules.count, own and own.valid or 0)
            .. " "
            .. View.closingWords(rules)
            .. "."
    end
    local hard = {}
    for id in pairs(board.hard) do
        hard[#hard + 1] = id
    end
    table.sort(hard)
    self.pieceRequests = requestsPerRefresh
    for index, id in ipairs(hard) do
        local name = self:pieceName(id)
        hard[index] = board.heirs[id] and text.pieceFor:format(name, (names({ board.heirs[id] }))) or name
    end
    if #hard > 0 then
        notes[#notes + 1] = text.lineHard:format(table.concat(hard, ", "))
    end
end
