local _, addon = ...
local L, Theme, Widgets, Parts = addon.L, addon.Theme, addon.Widgets, addon.PadParts
local View, Reserves, Catalogue = addon.PadCalendar, addon.RaidReserves, addon.DungeonCatalogue
local colors, display, nameOf = Theme.colors, Widgets.display, Widgets.memberName
local words, text = L.padReserves, L.reserves
local ui = View.ui

-- The soft reserves of a raid with the joystick: what the player chose, the loot and
-- who has chosen are lists of PadList.lua. X reserves a piece, «Altro» gives it up: X
-- never takes back what it did. The rules, and what each piece is worth, are as in
-- ReservesView.lua.

function View:buildReserves()
    local page = CreateFrame("Frame", nil, self.pane)
    page:SetAllPoints()
    self.reserves = page
    page.chapters = Parts.chapters(page, self.core.platform, function(chapter)
        self:openChapter(chapter)
    end)
    page.list = addon.PadList.new(self.core, page, function(key)
        self.reserveFilter = key
        self:refresh()
    end)
    page.line = Parts.line(page, "padNote", colors.secondary)
    page.line:SetPoint("TOPLEFT", page.list.table.frame, "BOTTOMLEFT", 2, -4)
    page.record = Parts.hidden(page, function()
        self.go.lootRecord()
    end)
    page.drop = Parts.hidden(page, function()
        local entry = page.list.shown
        if entry and entry.reserved then
            self:book(entry.reserved)
        end
    end)
    page.own = Parts.hidden(page, function()
        self:openReserves(self.key)
    end)
end

function View:openReserves(...)
    self.reserveFilter = nil
    addon.CalendarView.openReserves(self, ...)
end

-- The boss a piece comes from and where it is worn.
local function placeOf(self, board, id)
    local source = Catalogue.sources(board.rules.raid, id)[1]
    local set = addon.PieceCosts.raidToken(id)
    local slot = addon.DungeonLootModel.slot(Catalogue.itemFacts(self.core.platform, id))
    return source and display(Catalogue.sourceName(source)) or "",
        display(set and L.equipmentSlots[set.part.slot .. "Slot"] or L.dungeonLootSlots[slot] or "")
end

-- Who wants a piece, in two words.
local function wanted(self, board, id, mine)
    local many = #(board.byItem[id] or {})
    if mine then
        return words.mine
    elseif board.hard[id] then
        return text.hard
    elseif not Reserves.bookable(self.core, board.rules.raid, id) then
        return text.notBooked
    elseif many == 0 then
        return board.rules.count > 0 and text.open or ""
    end
    return many == 1 and text.one or text.many:format(many)
end

function View:pieceEntry(board, guid, piece)
    local id = piece.id
    local mine, open, full = ui.choiceOf(self, board, id)
    local name, color = self:pieceName(id)
    local boss, slot = placeOf(self, board, id)
    local state = wanted(self, board, id, mine)
    local may = self.reserveIssue == nil
    return {
        key = "piece:" .. id,
        item = id,
        name = name,
        color = color,
        text = slot ~= "" and boss ~= "" and slot .. " · " .. boss or slot .. boss,
        value = state,
        verb = self.go.upgrade and words.compare or nil,
        open = self.go.upgrade and function()
            self.go.upgrade(id)
        end or nil,
        primary = may and not mine and open and not full and {
            text.book,
            function()
                self:book(id)
            end,
        } or nil,
        reserved = may and mine and id or nil,
        sheet = function()
            local note = mine and ui.choiceWords(self, board, mine, guid)
                or board.hard[id] and ui.keptWords(board, id)
                or open and full and L.reservesFull
                or nil
            local who = {}
            for index, other in ipairs(not Reserves.secret(board.rules) and board.byItem[id] or {}) do
                who[index] = {
                    "members",
                    nameOf(other.member),
                    "",
                    Theme.classColor(other.member.classID),
                }
            end
            local gain = piece.value and addon.ComparisonPresentation.brief(piece.value)
            return {
                title = name,
                color = color,
                text = state,
                subject = self:subjectOf(self.service:get(self.key).current),
                note = note,
                facts = {
                    slot ~= "" and { words.slot, slot } or { words.from, boss },
                    slot ~= "" and boss ~= "" and { words.from, boss } or nil,
                    piece.best and { words.worth, text.bis }
                        or gain and { words.worth, text.gain:format(gain) }
                        or nil,
                },
                parts = who[mine and 2 or 1] and { { text.who, who, 2 } } or nil,
            }
        end,
    }
end

-- Each answer, with the pieces chosen: who organizes can choose for them.
function View:seatEntry(board, seat)
    local member, guid = seat.member, seat.guid
    local open = not Reserves.secret(board.rules) or guid == self.core.character
    local chosen = seat.valid > 0
    return {
        key = "seat:" .. guid,
        name = nameOf(member),
        color = Theme.classColor(member.classID),
        classID = member.classID,
        online = member.presence == "memberStatusOnline",
        text = seat.outside and text.outsider or nil,
        value = chosen and text.picked or text.waits,
        primary = self.canChoose and {
            words.choose,
            function()
                self:openReserves(self.key, guid, seat.outside and member.target or nil)
            end,
        } or nil,
        sheet = function()
            local pieces = {}
            for index, item in ipairs(open and seat.items or {}) do
                local name, color = self:pieceName(item.id)
                local state, tone = ui.choiceWords(self, board, item, guid)
                pieces[index] = { item.id, name, state, item.state == "ok" and color or tone }
            end
            local leader = seat.row and seat.row.actor ~= guid and not seat.row.final
            return {
                title = nameOf(member),
                color = Theme.classColor(member.classID),
                text = chosen and text.picked or text.waits,
                subject = self:subjectOf(self.service:get(self.key).current),
                note = leader and text.byLeader or seat.outside and text.outsider or nil,
                parts = pieces[1] and { { L.reserves.tabs.reserves, pieces } } or nil,
            }
        end,
    }
end

-- The pieces chosen and the places still free.
function View:ownEntries(board, guid)
    local entries, seat = {}, board.byGuid[guid]
    for index, choice in ipairs(seat and seat.items or {}) do
        entries[index] = self:pieceEntry(board, guid, { id = choice.id })
    end
    local free = self.reserveIssue == nil and board.rules.count - (seat and seat.valid or 0) or 0
    for index = 1, free do
        entries[#entries + 1] = {
            key = "free:" .. index,
            extra = true,
            name = words.free,
            text = words.freeAbout,
            icon = "chest",
            verb = L.gamepadPage.choose,
            open = function()
                self.reserveFilter = self.reserveFor and "all" or "best"
                self:refresh()
            end,
            sheet = function()
                return {
                    title = words.free,
                    text = text.help,
                    subject = self:subjectOf(self.service:get(self.key).current),
                }
            end,
        }
    end
    return entries
end

function View:reserveRows(board, guid, listed)
    local entries = {}
    if listed == "mine" then
        return self:ownEntries(board, guid)
    elseif listed == "people" then
        for index, seat in ipairs(board.members) do
            entries[index] = self:seatEntry(board, seat)
        end
        return entries
    end
    for _, piece in ipairs(self:reserveEntries(board, listed)) do
        if piece.id then
            entries[#entries + 1] = {
                key = "piece:" .. piece.id,
                make = function()
                    return self:pieceEntry(board, guid, piece)
                end,
            }
        end
    end
    return entries
end

-- Who the choices are of, or nobody when the player may not choose for them.
local function chosenFor(self)
    local own = self.core.character
    local member = self.reserveFor and self.reserveName and { name = self.reserveName }
        or self.core.roster.members[self.reserveFor or own]
    if self.reserveFor and not (member and self.canChoose) then
        self.reserveFor = nil
        member = self.core.roster.members[own]
    end
    return self.reserveFor or own, member
end

function View:refreshReserves(record, at)
    local page, core = self.reserves, self.core
    local board = Reserves.read(core, record, at)
    local rules = board.rules
    self.canChoose = self.service:canAct(record.current, true) == true
    local guid, member = chosenFor(self)
    self.reserveWho = self.reserveFor and nameOf(member)
    self.reserveBoard, self.pieceRequests = board, Reserves.maximum * 10
    self.reserveIssue = self.service:reserveProblem(record, guid, board)
    if self.reserveIssue == "reservesNoRaid" and self.canChoose then
        self.reserveIssue = "reservesNoRaidLeader"
    end
    local issue, seat = self.reserveIssue, board.byGuid[guid]
    local names = { { "mine", self.reserveFor and nameOf(member) or words.own, seat and #seat.items or 0 } }
    if rules.raid then
        names[#names + 1] = not self.reserveFor and { "best", text.filters.best } or nil
        names[#names + 1] = { "all", text.filters.all }
        names[#names + 1] = { "taken", text.filters.taken }
        names[#names + 1] = { "people", text.chosen, board.chosen }
        if not self.reserveFor then
            addon.DungeonUpgrades.of(core):measure(Catalogue.equipment(rules.raid) or {})
        end
    end
    local listed
    for _, name in ipairs(names) do
        listed = name[1] == self.reserveFilter and name[1] or listed
    end
    listed = listed or "mine"
    self.reserveFilter = listed
    page.chapters:set(self:chaptersOf(record), "reserves")
    local entries = self:reserveRows(board, guid, listed)
    page.list:set(
        names,
        listed,
        entries,
        not entries[1] and (issue and L[issue] or text.empty[listed] or text.nobody) or nil
    )
    local refused = self.message and self.message ~= "reservesSaved" and L[self.message]
    local said = refused
        or issue and entries[1] and L[issue]
        or not issue and words.line:format(seat and seat.valid or 0, rules.count) .. " · " .. View.closingWords(
            rules
        )
        or ""
    page.line:SetTextColor(unpack((refused or issue) and colors.goldTitle or colors.secondary))
    addon.PadFacts.fit(page.line, said, (page.list.table.frame:GetWidth() or 0) - 90)
end

--- What «Altro» offers over the reserves.
function View:reserveChoices()
    local more, night = {}, self.core.lootNight
    local shown = self.reserves.list.shown
    if shown and shown.reserved then
        more[1] = { text.drop, self.reserves.drop, own = true }
    end
    if self.reserveFor then
        more[#more + 1] = { text.back, self.reserves.own }
    end
    if self.go.lootRecord and night and night:evenings()[1] then
        more[#more + 1] = { words.record, self.reserves.record }
    end
    return more
end
