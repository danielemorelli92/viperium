local _, addon = ...
-- The loot of a boss, over the game: what each piece is for the player, or what
-- to do with it for who gives the loot; and the record of the evening, the same
-- for the whole raid. Also the choice of who has a piece.
local L, Theme, Kit = addon.L, addon.Theme, addon.LootKit
local texts, colors = L.lootNight, Kit.colors
local List = {}
List.__index = List
addon.LootListView = List

local width, medalSize, top, rowHeight, tallest = 530, 84, 116, 52, 470
local side = 24

function List.new(desk)
    return setmetatable({ desk = desk, core = desk.core, night = desk.core.lootNight, mode = "boss" }, List)
end

-- What the list says ---------------------------------------------------------------------

local function section(sections, key, rows)
    if #rows > 0 then
        sections[#sections + 1] = { title = key, rows = rows }
    end
end

local function names(self, piece)
    return Kit.names(self.night, piece.holders or {}, 3)
end

-- How a piece was given: "Need 71", "unica soft reserve".
local function reason(piece)
    local how = piece.how and texts.how[piece.how]
    if not how then
        return ""
    elseif piece.how == "N" or piece.how == "G" then
        return addon.LootRollView.choiceName(piece.how) .. " " .. (piece.value or "")
    end
    return piece.how == "S" and how:format(piece.value or 0) or how
end

local function givenTo(self, piece, evening)
    if piece.state == "B" then
        return texts.bankLine .. " · " .. texts.how.B
    end
    return texts.to:format(Kit.name(self.night, piece.target, evening)) .. " · " .. reason(piece)
end

-- Equal pieces still to give are one row.
local function open(pieces)
    local rows, seen = {}, {}
    for _, piece in ipairs(pieces) do
        if piece.state == "N" then
            local row = seen[piece.item]
            if row then
                row.count = row.count + 1
            else
                row = { piece = piece, count = 1 }
                seen[piece.item], rows[#rows + 1] = row, row
            end
        end
    end
    return rows
end

-- What the player sees of a piece still to give.
local function forPlayer(self, row, mine, free, others)
    local piece, character = row.piece, self.core.character
    if piece.kind == "S" then
        local with, own = {}, false
        for _, guid in ipairs(piece.holders or {}) do
            own = own or guid == character
            with[#with + 1] = guid ~= character and guid or nil
        end
        local alone = #piece.holders <= row.count
        if own then
            row.note = alone and texts.softOnlyYou or texts.softAlso:format(Kit.names(self.night, with, 3))
            row.fit = self.desk:fit(piece.item)
            mine[#mine + 1] = row
        else
            row.note = (alone and #with == 1 and texts.softHis or texts.softTheirs):format(names(self, piece))
            others[#others + 1] = row
        end
    elseif piece.kind == "H" then
        local heir = piece.holders and piece.holders[1]
        if heir == character then
            row.note, row.fit = texts.hardYou, self.desk:fit(piece.item)
            mine[#mine + 1] = row
        else
            row.note = heir and texts.hardFor:format(names(self, piece)) or texts.hard
            others[#others + 1] = row
        end
    else
        local classes = addon.LootFit.classNames(self.core.platform, piece.item)
        row.fit = self.desk:fit(piece.item)
        row.note = classes and texts.freeFor:format(classes) or texts.softNone
        row.dim = row.fit == "no"
        free[#free + 1] = row
    end
end

local order = { bis = 1, build = 2, use = 3, no = 4 }

--- The rows of a boss: { { title, rows = { { piece, count, note, fit, act, ... } } } }.
function List:sections(boss)
    local night, sections = self.night, {}
    local pieces, given = night:pieces(boss), {}
    for _, piece in ipairs(pieces) do
        if piece.state ~= "N" then
            given[#given + 1] = {
                piece = piece,
                count = 1,
                note = givenTo(self, piece),
                act = piece.state == "W" and night:gives() and "hand" or nil,
            }
        end
    end
    if night:gives() then
        local roll, give = {}, {}
        for _, row in ipairs(open(pieces)) do
            local piece = row.piece
            local what, who = night:next(piece)
            if piece.how == "X" then
                row.act, row.note = "bank", texts.unwanted
                give[#give + 1] = row
            elseif what == "roll" then
                local classes = addon.LootFit.classNames(self.core.platform, piece.item)
                row.act = "roll"
                local absent = piece.kind == "F" and night:absent(piece) or {}
                row.note = piece.kind == "S" and texts.softOf:format(names(self, piece))
                    or absent[1] and texts.absent:format(table.concat(absent, ", "))
                    or classes and texts.freeFor:format(classes)
                    or texts.freeRow
                roll[#roll + 1] = row
            else
                row.act = who[1] and "give" or "choose"
                local kept = piece.kind == "H"
                local absent = kept and not who[1] and night:absent(piece)[1]
                row.note = who[1] and (kept and texts.hardFor or texts.softOnly):format(names(self, piece))
                    or absent and texts.hardAbsent:format(absent)
                    or texts.hardFor:format(L.reserves.reasons[piece.reason] or "")
                give[#give + 1] = row
            end
        end
        local left = {}
        for index = #given, 1, -1 do
            if given[index].act then
                table.insert(left, 1, table.remove(given, index))
            end
        end
        for _, row in ipairs(left) do
            give[#give + 1] = row
        end
        section(sections, texts.toRoll, roll)
        section(sections, texts.toGive, give)
    else
        local mine, free, others = {}, {}, {}
        for _, row in ipairs(open(pieces)) do
            forPlayer(self, row, mine, free, others)
        end
        for index, row in ipairs(free) do
            row.index = index
        end
        table.sort(free, function(a, b)
            if a.fit ~= b.fit then
                return order[a.fit] < order[b.fit]
            end
            return a.index < b.index
        end)
        section(sections, texts.mine, mine)
        section(sections, texts.free, free)
        section(sections, texts.others, others)
    end
    section(sections, texts.given, given)
    return sections
end

--- The record of an evening: what is still to hand over, then the rest, the
--- last first. Without one, of this evening.
function List:record(evening)
    local night, left, done = self.night, {}, {}
    local now = not evening or evening == night:data()
    for _, piece in ipairs(night:pieces(nil, evening)) do
        local row = { piece = piece, count = 1, at = piece.done or piece.at }
        if piece.state == "W" then
            local seconds = night:timeLeft(piece)
            row.note, row.lit = givenTo(self, piece, evening), true
            row.time = seconds <= 0 and texts.leftOver
                or seconds >= 3600 and texts.left:format(
                    math.floor(seconds / 3600),
                    math.floor(seconds % 3600 / 60)
                )
                or texts.leftMinutes:format(math.max(1, math.floor(seconds / 60)))
            row.warn = true
            row.act = now and night:gives() and "hand" or nil
            left[#left + 1] = row
        elseif piece.state ~= "N" then
            row.note = givenTo(self, piece, evening)
            row.time = date("%H:%M", row.at)
            done[#done + 1] = row
        end
    end
    table.sort(done, function(a, b)
        return a.at > b.at or a.at == b.at and a.piece.id > b.piece.id
    end)
    local sections = {}
    section(sections, texts.toGive, left)
    section(sections, texts.handed, done)
    return sections, #left
end

-- The window ----------------------------------------------------------------------------------

local function act(self, row)
    local night, piece = self.night, row.piece
    if row.act == "roll" then
        self.desk.say(night:startRoll(piece.id))
    elseif row.act == "give" then
        local _, who = night:next(piece)
        for index, copy in ipairs(night:copies(piece)) do
            if who[index] then
                night:award(copy, who[index], copy.kind == "H" and "H" or "O")
                night:handOver(copy.id)
            end
        end
        -- Who had it reserved has it now: an equal piece left is for the others.
        night:review(piece.boss)
    elseif row.act == "bank" then
        for _, copy in ipairs(night:copies(piece)) do
            night:toBank(copy.id)
        end
    elseif row.act == "choose" then
        self.desk:pick(piece.id)
    elseif row.act == "hand" then
        self.pressed = piece.id
        self.answer = night:handOver(piece.id)
    end
    self.desk:refresh()
end

local function buildRow(self, index)
    local row = CreateFrame("Frame", nil, self.scroll.content)
    row:SetHeight(rowHeight - 4)
    row.band = Kit.band(row, 2)
    row.medal = Kit.medal(row, 46)
    row.medal:SetPoint("LEFT")
    row.name = Kit.text(row, 15, colors.title, "LEFT")
    row.name:SetPoint("TOPLEFT", 58, -6)
    row.name:SetWordWrap(false)
    row.note = Kit.text(row, 12, colors.soft, "LEFT")
    row.note:SetPoint("BOTTOMLEFT", 58, 6)
    row.note:SetWordWrap(false)
    row.badge = Kit.badge(row)
    row.badge:SetPoint("RIGHT")
    row.time = Kit.text(row, 14, colors.soft, "RIGHT")
    row.time:SetPoint("RIGHT")
    row.button = Kit.button(row, "plain", 36, 14, function()
        act(self, row.entry)
    end, "die")
    row.button:SetWidth(132)
    row.button:SetPoint("RIGHT")
    self.rows[index] = row
    return row
end

local labels = {
    roll = { "start", "die" },
    give = { "give", "gift" },
    hand = { "give", "gift" },
    bank = { "bank", "gift" },
    choose = { "choose", "gift" },
}

local function drawRow(self, row, entry, first)
    row.entry = entry
    local piece = entry.piece
    local quality = row.medal:set(piece.item, self.night.links and self.night.links[piece.item])
    local name = Kit.itemName(self.core, piece.item)
    row.name:SetText(entry.count > 1 and texts.copies:format(name, entry.count) or name)
    row.name:SetTextColor(unpack(quality))
    local note = entry.note
    if entry.act == "hand" and self.pressed == piece.id then
        note = self.night.refused == piece.id and texts.handRefused
            or self.answer == "later" and texts.handLater
            or self.answer == "trade" and texts.handTrade
            or note
    end
    row.note:SetText(note or "")
    local right = 0
    local label = entry.act and labels[entry.act]
    row.button:SetShown(label ~= nil)
    if label then
        row.button.label:SetText(texts[label[1]])
        Kit.setSign(row.button.sign, label[2])
        row.button:form(first and "primary" or "plain")
        right = 140
    end
    row.badge:SetShown(entry.fit ~= nil)
    if entry.fit then
        row.badge:set(entry.fit, texts.badges[entry.fit])
        right = row.badge:GetWidth() + 8
    end
    row.time:SetShown(entry.time ~= nil)
    if entry.time then
        row.time:SetText(entry.time)
        row.time:SetTextColor(unpack(entry.warn and colors.warn or colors.soft))
        row.time:ClearAllPoints()
        row.time:SetPoint("RIGHT", -right, 0)
        right = right + 92
    end
    row.name:SetPoint("RIGHT", -right, 0)
    row.note:SetPoint("RIGHT", -right, 0)
    row.band(first or entry.lit == true)
    row:SetAlpha(entry.dim and 0.5 or 1)
end

local function build(self)
    local frame = Kit.window(width, medalSize, function()
        self:close()
    end)
    self.frame, self.rows, self.dividers = frame, {}, {}
    self.place = addon.GuideWindow.movable(frame, frame.panel, {
        saved = function(create)
            return self.desk:saved("list", create)
        end,
        x = 0,
        y = 0.4,
    })
    frame.title = Kit.text(frame.panel, 20, colors.title)
    frame.title:SetPoint("TOPLEFT", 40, -50)
    frame.title:SetPoint("TOPRIGHT", -40, -50)
    frame.title:SetWordWrap(false)
    frame.about = Kit.text(frame.panel, 13, colors.good)
    frame.about:SetPoint("TOPLEFT", 40, -78)
    frame.about:SetPoint("TOPRIGHT", -40, -78)
    local scroll = addon.Widgets.scrollFrame(frame.panel)
    self.scroll = scroll
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT", side, -(top - 14))
    scroll:SetPoint("BOTTOMRIGHT", -side, 44)
    scroll.content:SetWidth(width - 2 * side)
    frame.other = Kit.quiet(frame.panel, 13, colors.soft, function()
        self.mode, self.evening = self.mode == "boss" and "record" or "boss", nil
        self:draw()
    end)
    frame.before = Kit.quiet(frame.panel, 13, colors.soft, function()
        self:turn(1)
    end)
    frame.before:set(texts.before)
    frame.before:SetPoint("BOTTOMLEFT", side, 16)
    frame.after = Kit.quiet(frame.panel, 13, colors.soft, function()
        self:turn(-1)
    end)
    frame.after:set(texts.after)
    frame.after:SetPoint("BOTTOMRIGHT", -side, 16)
    frame.time = Kit.quiet(frame.panel, 13, colors.soft, function()
        self.night:changeSeconds()
        self:draw()
    end)
    frame.time:SetPoint("BOTTOMRIGHT", -side, 16)
    Theme.hint(frame.time, texts.timeHelp)
    frame:SetScript("OnUpdate", function(_, elapsed)
        self.passed = (self.passed or 0) + (elapsed or 0)
        if self.passed >= 1 then
            self.passed = 0
            self:draw()
        end
    end)
    frame:Hide()
end

--- Opens the list of the last boss, or the record.
function List:open(mode)
    self.mode, self.wanted, self.evening = mode or "boss", true, nil
    self:draw()
end

-- The evening the record shows, by its place among `evenings`: the one chosen,
-- found again by its name, else the last.
function List:eveningAt(evenings)
    for index, evening in ipairs(evenings) do
        if evening.id == self.evening then
            return index
        end
    end
    return 1
end

--- Another evening: `step` 1 for the one before.
function List:turn(step)
    local evenings = self.night:evenings()
    local evening = evenings[self:eveningAt(evenings) + step]
    self.evening = evening and evening.id or self.evening
    self.scroll:SetVerticalScroll(0)
    self:draw()
end

function List:close()
    self.wanted = false
    if self.frame then
        self.frame:Hide()
    end
end

function List:draw()
    if not self.frame then
        build(self)
    end
    local night, frame = self.night, self.frame
    local boss = night:lastBoss() or night:lastBoss(true)
    if self.mode == "boss" and not boss then
        self.mode = "record"
    end
    local sections, left
    local before, after = false, false
    if self.mode == "boss" then
        sections = self:sections(boss.id)
        frame.title:SetText(boss.name or texts.common)
        local open_ = false
        for _, piece in ipairs(night:pieces(boss.id)) do
            open_ = open_ or piece.state == "N" or piece.state == "W"
        end
        local interrupted = night.interrupted and night:gives()
        frame.about:SetText(
            not open_ and texts.resting
                or interrupted and texts.interrupted
                or night:gives() and texts.active
                or texts.wait
        )
        frame.other:set(texts.toRecord)
    else
        local evenings = night:evenings()
        local index = self:eveningAt(evenings)
        local evening = evenings[index]
        sections, left = self:record(evening)
        frame.title:SetText(texts.record)
        -- With others to leaf through, the day; else how it stands.
        local day = evenings[2] and addon.CalendarWords.day(evening.at)
        local key = day and night.raidOf(evening)
        local raid = key and addon.DungeonCatalogue.name(self.core.platform, key)
        frame.about:SetText(
            day and (raid and texts.evening:format(day, raid) or day)
                or #sections == 0 and ""
                or left > 0 and texts.recordLeft:format(left)
                or texts.recordNone
        )
        before, after = evenings[index + 1] ~= nil, index > 1
        frame.other:set(texts.toLoot)
    end
    local times = self.mode == "boss" and night:gives()
    frame.time:SetShown(times)
    if times then
        frame.time:set(texts.time:format(night:seconds()))
    end
    frame.other:ClearAllPoints()
    frame.other:SetPoint(times and "BOTTOMLEFT" or "BOTTOM", times and side or 0, 16)
    frame.other:SetShown(boss ~= nil)
    frame.before:SetShown(before)
    frame.after:SetShown(after)
    frame.medal:set(nil)
    local y, rows, count = 0, 0, 0
    if #sections == 0 then
        sections = { { title = texts.empty, rows = {} } }
    end
    local lit = false
    for index, group in ipairs(sections) do
        count = index
        local divider = self.dividers[index]
        if not divider then
            divider = Kit.divider(self.scroll.content)
            self.dividers[index] = divider
        end
        divider.label:SetText(group.title)
        divider:SetPoint("TOPLEFT", 0, -y)
        divider:SetPoint("TOPRIGHT", 0, -y)
        divider:Show()
        y = y + 32
        for _, entry in ipairs(group.rows) do
            rows = rows + 1
            local row = self.rows[rows] or buildRow(self, rows)
            row:SetPoint("TOPLEFT", 0, -y)
            row:SetPoint("RIGHT")
            local first = not lit
                and self.mode == "boss"
                and (entry.act ~= nil or entry.fit ~= nil and not entry.dim)
            lit = lit or first
            drawRow(self, row, entry, first)
            row:Show()
            y = y + rowHeight
        end
        y = y + 6
    end
    for index = count + 1, #self.dividers do
        self.dividers[index]:Hide()
    end
    for index = rows + 1, #self.rows do
        self.rows[index]:Hide()
    end
    local height = math.min(y, tallest)
    frame:setHeight(math.max(230, top - 14 + height + 44))
    local tight = y > tallest
    self.scroll.content:SetWidth(width - 2 * side - (tight and 22 or 0))
    self.scroll:SetPoint("BOTTOMRIGHT", -side - (tight and 22 or 0), 44)
    addon.Widgets.fitScroll(self.scroll, y)
    if not frame:IsShown() and self.wanted then
        self.place()
        frame:Show()
    end
end

-- The choice of who has a piece ---------------------------------------------------------------------

local pickWidth, pickRow, perColumn = 440, 28, 14
local Pick = {}
Pick.__index = Pick
addon.LootPick = Pick

function Pick.new(desk)
    return setmetatable({ desk = desk, core = desk.core, night = desk.core.lootNight }, Pick)
end

local function buildPick(self)
    local frame = Kit.window(pickWidth, medalSize, function()
        self:close()
    end)
    frame:SetFrameStrata("DIALOG")
    self.frame, self.names = frame, {}
    self.place = addon.GuideWindow.movable(frame, frame.panel, {
        saved = function() end,
        x = 0,
        y = 0.38,
    })
    frame.title = Kit.text(frame.panel, 19, colors.title)
    frame.title:SetPoint("TOP", 0, -50)
    frame.title:SetText(texts.otherTitle)
    frame.about = Kit.text(frame.panel, 13, colors.soft)
    frame.about:SetPoint("TOP", 0, -78)
    frame:Hide()
end

--- Asks who has a piece: among `people` = { [guid] }, or the whole group, first
--- who had reserved it and who rolled.
function Pick:open(id, people)
    if not self.frame then
        buildPick(self)
    end
    local night, frame = self.night, self.frame
    local piece = night:data() and night:data().pieces[id]
    if not piece or not night:gives() then
        return
    end
    local list, rank = {}, {}
    for _, guid in ipairs(piece.holders or {}) do
        rank[guid] = 1
    end
    local roll = night.roll or night.outcome and night.outcome.roll
    for guid, person in pairs(roll and roll.piece == id and roll.people or {}) do
        rank[guid] = rank[guid] or person.value and 2 or 3
    end
    for _, member in ipairs(night:group()) do
        if not people or people[member.guid] then
            list[#list + 1] = member
        end
    end
    table.sort(list, function(a, b)
        local first, second = rank[a.guid] or 4, rank[b.guid] or 4
        if first ~= second then
            return first < second
        end
        return a.name < b.name
    end)
    frame.medal:set(piece.item)
    frame.about:SetText(Kit.itemName(self.core, piece.item) .. "\n" .. texts.otherText)
    local columns = math.max(1, math.ceil(#list / perColumn))
    local each = columns == 1 and 220 or (pickWidth - 40) / columns
    local lines = math.ceil(#list / columns)
    for index, member in ipairs(list) do
        local button = self.names[index]
        if not button then
            button = CreateFrame("Button", nil, frame.panel)
            button.label = Kit.text(button, 14)
            button.label:SetPoint("LEFT", 6, 0)
            button.label:SetPoint("RIGHT", -6, 0)
            button.label:SetWordWrap(false)
            for layer, color in pairs({
                BACKGROUND = Theme.hex("#050B08", 0.55),
                HIGHLIGHT = { 0.17, 0.5, 0.35, 0.5 },
            }) do
                local ground = Theme.rectangle(button, color, layer)
                local out = 2 * (Theme.roundFill(ground) and Theme.cornerUnit or 1)
                ground:SetPoint("TOPLEFT", out, -out)
                ground:SetPoint("BOTTOMRIGHT", -out, out)
            end
            button:SetScript("OnClick", function()
                self:close()
                self.desk.say(night:choose(self.piece, button.guid))
                self.desk:refresh()
            end)
            self.names[index] = button
        end
        button.guid = member.guid
        button.label:SetText(Kit.name(night, member.guid))
        button:SetSize(each, pickRow)
        local column, line = math.floor((index - 1) / lines), (index - 1) % lines
        button:ClearAllPoints()
        button:SetPoint("TOP", (column - (columns - 1) / 2) * each, -(124 + line * pickRow))
        button:Show()
    end
    for index = #list + 1, #self.names do
        self.names[index]:Hide()
    end
    self.piece = id
    frame:setHeight(124 + lines * pickRow + 28)
    self.place()
    frame:Show()
end

function Pick:close()
    if self.frame then
        self.frame:Hide()
    end
end
