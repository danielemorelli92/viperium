local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, display = Theme.colors, addon.Widgets.display
local Board, Date, Words = addon.GuildBoard, addon.CalendarDate, addon.CalendarWords

-- Gilda › Quadro: the state of the guild on one page, for who leads it
-- (GuildBoard). Every row leads to the page where something can be done.
local View = {}
View.__index = View
addon.GuildBoardView = View

local tileHeight, lineHeight, watchHeight = 84, 30, 50
local gap = 32
-- Names listed of who came and of who left.
local movesShown = 5

local line, title = Theme.textLine, Theme.blockTitle

--- go = { member(guid), members(), crafting(), goals(raid), dungeon(key) }.
function View.new(core, frame, heading, go)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({
        core = core,
        pane = pane,
        go = go,
        days = 7,
        tiles = {},
        bands = {},
        crafts = {},
        watches = {},
    }, View)
    self.board = Board.new(core)
    self.title = title(pane, L.boardTitle)
    self.title:SetPoint("TOPLEFT", 0, -6)
    self.hint = line(pane, "body", colors.muted)
    self.hint:SetPoint("LEFT", self.title, "RIGHT", 12, -1)
    self.hint:SetText(L.boardWho)
    self.period = Theme.segmentedBar(pane, 32, function(days)
        self.days = days
        self:draw()
    end)
    self.period:SetPoint("TOPRIGHT")
    self.period:set({ { 7, L.boardDays:format(7) }, { 30, L.boardDays:format(30) } })
    self.hint:SetPoint("RIGHT", self.period, "LEFT", -12, 0)
    -- The campaigns that are over, for the leader, the deputies and the
    -- administrator.
    self.screens = Theme.segmentedBar(pane, 32, function(screen)
        self.screen = screen
        self:draw()
    end)
    self.screens:SetPoint("TOPLEFT")
    self.screens:set({ { "guild", L.recruit.boardGuild }, { "recruiting", L.recruiting } })
    self.screens:Hide()
    self.recruitPlace = CreateFrame("Frame", nil, pane)
    self.recruitPlace:SetPoint("TOPLEFT", 0, -44)
    self.recruitPlace:SetPoint("BOTTOMRIGHT")
    self.recruitPlace:Hide()
    self.scroll = Widgets.scrollFrame(pane)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -44)
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    for index = 1, 4 do
        local tile = CreateFrame("Frame", nil, content)
        tile:SetHeight(tileHeight)
        Theme.roundGround(tile, colors.surface)
        tile.value = line(tile, "banner", colors.goldBright)
        tile.value:SetPoint("TOPLEFT", 14, -8)
        tile.name = line(tile, "body", colors.text)
        tile.name:SetPoint("TOPLEFT", 14, -40)
        tile.name:SetPoint("RIGHT", -8, 0)
        tile.note = line(tile, "meta", colors.muted)
        tile.note:SetPoint("TOPLEFT", 14, -60)
        tile.note:SetPoint("RIGHT", -8, 0)
        self.tiles[index] = tile
    end
    self.gear = addon.GuildGearView.new(core, content, go, function()
        self.gear:draw(self.data)
        self:arrange()
    end)
    self.roleTitle = title(content, L.boardRoles)
    self.roleHeads = {}
    for index, text in ipairs(L.boardRoleHeads) do
        self.roleHeads[index] = line(content, "meta", colors.muted)
        self.roleHeads[index]:SetText(text)
    end
    self.craftTitle = title(content, L.boardCrafts)
    self.watchTitle = title(content, L.boardWatch)
    self.quiet = Theme.text(content, "body", colors.secondary)
    self.quiet:SetWordWrap(true)
    self.quiet:SetText(L.boardQuiet)
    self.movesTitle = title(content, L.boardMoves.title)
    self.movesNote = Theme.text(content, "body", colors.secondary)
    self.movesNote:SetWordWrap(true)
    self.moveHeads, self.moveRows = {}, {}
    for index = 1, 2 do
        self.moveHeads[index] = line(content, "meta", colors.muted)
    end
    self.scroll:HookScript("OnSizeChanged", function()
        if pane:IsVisible() then
            self:arrange()
        end
    end)
    pane:SetScript("OnHide", function()
        self.readAt = nil
    end)
    -- Item levels the client had to load arrive a moment later.
    pane:SetScript("OnUpdate", function()
        local now = core.platform:time()
        if now and self.retries and now >= self.retryAt then
            self:draw(true)
        elseif now and self.board.squad and now >= (self.nextRead or 0) then
            self.nextRead = now + 0.1
            if addon.Squads.of(core):advance(self.board.squad, now) then
                self:draw()
            end
        end
    end)
    return self
end

local memberName = Widgets.memberName

--- The four numbers on top: each with what it counts and a word more.
function View.numbers(data)
    local raids, orders = data.raids, data.orders
    local reset = L.boardRaidsPlanned
    if raids.reset then
        local _, _, _, _, _, weekday = Date.parts(Date.toRome(raids.reset))
        reset = L.boardRaidsReset:format(L.dashboardWeekdays[weekday])
    elseif data.days > 7 then
        reset = L.boardRaidsMonth
    end
    return {
        {
            L.goalsOf:format(data.active, data.total),
            data.days > 7 and L.boardActiveMonth or L.boardActiveWeek,
            L.boardKnown[data.known == 1 and 1 or 2]:format(data.known),
        },
        {
            tostring(data.runs.count),
            L.boardRuns[data.runs.count == 1 and 1 or 2],
            L.boardTogether:format(data.runs.together),
        },
        {
            data.days > 7 and tostring(raids.done) or L.goalsOf:format(raids.done, raids.planned),
            data.days > 7 and L.boardRaidsDone or L.boardRaids,
            reset,
        },
        {
            tostring(orders.delivered),
            L.boardOrders[orders.delivered == 1 and 1 or 2],
            orders.unassigned == 0 and L.boardOrdersNone or L.boardOrdersOpen:format(orders.unassigned),
        },
    }
end

function View:drawTiles(data)
    for index, row in ipairs(View.numbers(data)) do
        local tile = self.tiles[index]
        Theme.setText(tile.value, row[1])
        Theme.setText(tile.name, row[2])
        Theme.setText(tile.note, row[3])
    end
end

--- The levels of a band, in words.
function View.levels(band)
    return band.low == band.high and tostring(band.low)
        or band.low == 1 and L.boardUpTo:format(band.high)
        or L.boardBand:format(band.low, band.high)
end

function View:drawRoles(data)
    for index, band in ipairs(data.roles) do
        local row = self.bands[index]
        if not row then
            row = CreateFrame("Frame", nil, self.scroll.content)
            row:SetHeight(lineHeight)
            Theme.line(row, "BOTTOM", colors.divider)
            row.cells = {}
            for cell = 1, 4 do
                row.cells[cell] = line(row, "body", colors.text)
            end
            self.bands[index] = row
        end
        Theme.setText(row.cells[1], View.levels(band))
        for cell, role in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
            Theme.setText(row.cells[cell + 1], tostring(band[role]))
            row.cells[cell + 1]:SetTextColor(unpack(band[role] == 0 and colors.dangerText or colors.text))
        end
    end
end

--- Who in the guild has a profession, in a few words.
function View.crafters(craft)
    return craft.count == 1 and L.boardCraftOne:format(Board.top)
        or craft.count > 1 and L.boardCraftMany:format(craft.count, Board.top)
        or craft.member and L.boardCraftBest:format(memberName(craft.member), craft.rank)
        or L.boardCraftNone
end

function View:openCraft(craft)
    if craft.member then
        self.go.member(craft.member.guid)
    else
        self.go.members()
    end
end

function View:drawCrafts(data)
    for index, craft in ipairs(data.crafts) do
        local row = self.crafts[index]
        if not row then
            row = Widgets.openingRow(self.scroll.content, lineHeight, function(entry)
                self:openCraft(entry)
            end)
            row.name = line(row, "body", colors.text)
            row.name:SetPoint("LEFT", 4, 0)
            row.count = line(row, "meta", colors.secondary)
            row.count:SetPoint("RIGHT", -4, 0)
            row.count:SetJustifyH("RIGHT")
            row.count:SetPoint("LEFT", row.name, "RIGHT", 10, 0)
            self.crafts[index] = row
        end
        row.entry = craft
        Theme.setText(row.name, L.professionNames[craft.id])
        Theme.setText(row.count, View.crafters(craft))
        row.count:SetTextColor(unpack(craft.count == 0 and colors.dangerText or colors.secondary))
    end
end

function View:openWatch(entry)
    if entry.key == "squad" then
        self.go.goals(entry.raid)
    elseif entry.key == "orders" then
        self.go.crafting()
    else
        self.go.member(entry.member.guid)
    end
end

--- What deserves a look: its name and why.
function View:watched(entry)
    if entry.key == "squad" then
        local raid = display(addon.DungeonCatalogue.name(self.core.platform, entry.raid) or "")
        return L.boardSquad:format(raid), L.boardSquadCount:format(entry.count)
    elseif entry.key == "orders" then
        return entry.count == 1 and L.boardWaitingOne or L.boardWaiting:format(entry.count),
            L.boardWaitingNote:format(Board.waiting)
    elseif entry.key == "away" then
        return memberName(entry.member), L.boardAway:format(entry.days)
    end
    return memberName(entry.member), L.boardAlone:format(Board.alone)
end

function View:drawWatch(data)
    self.watchCount = #data.watch
    for index, entry in ipairs(data.watch) do
        local row = self.watches[index]
        if not row then
            row = Widgets.openingRow(self.scroll.content, watchHeight, function(chosen)
                self:openWatch(chosen)
            end)
            row.name = line(row, "body", colors.text)
            row.name:SetPoint("TOPLEFT", 4, -7)
            row.name:SetPoint("RIGHT", -4, 0)
            row.note = line(row, "meta", colors.muted)
            row.note:SetPoint("TOPLEFT", 4, -27)
            row.note:SetPoint("RIGHT", -4, 0)
            self.watches[index] = row
        end
        row.entry = entry
        local name, note = self:watched(entry)
        Theme.setText(row.name, name)
        row.name:SetTextColor(unpack(entry.member and Theme.classColor(entry.member.classID) or colors.text))
        Theme.setText(row.note, note)
    end
    for index, row in ipairs(self.watches) do
        row:SetShown(index <= #data.watch)
    end
    self.quiet:SetShown(#data.watch == 0)
end

local function days(forms, seconds, brief)
    local count = math.floor(seconds / 86400)
    return count < 1 and brief or Widgets.counted(forms, count)
end

--- What is known of who came, or of who left.
function View:moveText(row, left, at)
    local words, parts = L.boardMoves, {}
    parts[1] = row.level and L.letters.level:format(row.level) or nil
    parts[#parts + 1] = (left and words.gone or words.joined):format(Words.between(row.from, row.to, at))
    if left then
        parts[#parts + 1] = row.came and days(words.stay, row.to - row.came[2], words.brief) or nil
    elseif self.core.roster.members[row.guid] then
        parts[#parts + 1] = days(words.since, at - row.to, words.today)
    else
        parts[#parts + 1] = words.away
    end
    return table.concat(parts, " · ")
end

--- What the two lists do not say: from when it counts, how many newcomers stayed.
function View.movesText(moves, at)
    local words, parts = L.boardMoves, {}
    if #moves.came + #moves.left == 0 then
        parts[1] = words.none
    end
    if moves.since > at - moves.days * 86400 then
        parts[#parts + 1] = words.from:format(Words.between(moves.since, moves.since, at))
    end
    if moves.new then
        parts[#parts + 1] = words.stayed:format(moves.stayed, moves.new)
    end
    return table.concat(parts, " ")
end

local function moveRow(self, index)
    local row = self.moveRows[index]
    if not row then
        row = Widgets.openingRow(self.scroll.content, watchHeight, function(entry)
            if entry and self.core.roster.members[entry.guid] then
                self.go.member(entry.guid)
            end
        end)
        row.name = line(row, "body", colors.text)
        row.name:SetPoint("TOPLEFT", 4, -7)
        row.name:SetPoint("RIGHT", -4, 0)
        row.note = line(row, "meta", colors.muted)
        row.note:SetPoint("TOPLEFT", 4, -27)
        row.note:SetPoint("RIGHT", -4, 0)
        self.moveRows[index] = row
    end
    return row
end

function View:drawMoves(data)
    local moves, at = data.moves, self.core.platform:serverTime()
    self.moveLists = {}
    self.movesTitle:SetShown(moves ~= nil)
    self.movesNote:SetShown(moves ~= nil)
    local count = 0
    for index, key in ipairs({ "came", "left" }) do
        local list = moves and moves[key] or {}
        self.moveHeads[index]:SetShown(#list > 0)
        self.moveHeads[index]:SetText(L.boardMoves[key]:format(#list))
        self.moveLists[index] = math.min(#list, movesShown)
        for place = 1, self.moveLists[index] do
            count = count + 1
            local row, entry = moveRow(self, count), list[place]
            row.entry = entry
            row:Show()
            row:EnableMouse(self.core.roster.members[entry.guid] ~= nil)
            Theme.setText(row.name, memberName({ target = entry.name }))
            row.name:SetTextColor(unpack(Theme.classColor(entry.class)))
            Theme.setText(row.note, self:moveText(entry, key == "left", at))
        end
        if #list > movesShown then
            local more = " · " .. L.boardMore:format(#list - movesShown)
            self.moveHeads[index]:SetText(L.boardMoves[key]:format(#list) .. more)
        end
    end
    for index = count + 1, #self.moveRows do
        self.moveRows[index]:Hide()
    end
    if moves then
        Theme.setText(self.movesNote, View.movesText(moves, at))
    end
end

-- Where the block of who came and who left ends.
local function arrangeMoves(self, put, x, y, width)
    if not self.data.moves then
        return y
    end
    y = y + 20
    put(self.movesTitle, x, y)
    y = y + 28
    local row = 0
    for index, count in ipairs(self.moveLists) do
        if count > 0 then
            put(self.moveHeads[index], x + 4, y, width - 4)
            y = y + 20
            for _ = 1, count do
                row = row + 1
                put(self.moveRows[row], x, y, width)
                y = y + watchHeight
            end
            y = y + 10
        end
    end
    put(self.movesNote, x, y, width)
    return y + math.ceil(self.movesNote:GetStringHeight() or 0)
end

function View:arrange()
    local width, put = Widgets.layScroll(self.scroll)
    if not width or not self.data then
        return
    end
    self.hint:SetShown(width >= 700)
    local columns = width >= 860 and 4 or 2
    local size = math.floor((width - (columns - 1) * 2) / columns)
    for index, tile in ipairs(self.tiles) do
        put(
            tile,
            (index - 1) % columns * (size + 2),
            math.floor((index - 1) / columns) * (tileHeight + 2),
            size
        )
    end
    local top = 4 / columns * (tileHeight + 2) + 18
    -- Three columns, two in a middle window, one under the other in a small one.
    local count = width >= 1000 and 3 or width >= 700 and 2 or 1
    local first = count == 1 and width
        or math.floor((width - (count - 1) * gap) * (count == 3 and 0.375 or 0.5))
    local other = count == 1 and width or math.floor((width - first - (count - 1) * gap) / (count - 1))

    local lowest = self.gear:arrange(0, top, first)
    local x = count == 1 and 0 or first + gap
    local y = self.gear:arrangeHelp(x, count == 1 and lowest + 24 or top, other)
    put(self.roleTitle, x, y)
    y = y + 28
    local cells = { 0, 0.34, 0.56, 0.8 }
    for index, head in ipairs(self.roleHeads) do
        put(head, x + 4 + math.floor(other * cells[index]), y)
    end
    y = y + 20
    for _, row in ipairs(self.bands) do
        put(row, x, y, other)
        for index, cell in ipairs(row.cells) do
            cell:ClearAllPoints()
            cell:SetPoint("LEFT", 4 + math.floor(other * cells[index]), 0)
        end
        y = y + lineHeight
    end
    y = y + 20
    put(self.craftTitle, x, y)
    y = y + 28
    for _, row in ipairs(self.crafts) do
        put(row, x, y, other)
        y = y + lineHeight
    end
    -- The last block takes the third column, or the room under the gear.
    if count == 3 then
        lowest, x, y = math.max(lowest, y), first + other + 2 * gap, top
    elseif count == 2 then
        lowest, x, y, other = y, 0, lowest + 24, first
    else
        lowest, y = y, y + 24
    end
    put(self.watchTitle, x, y)
    y = y + 28
    put(self.quiet, x, y, other)
    if self.watchCount == 0 then
        y = y + math.ceil(self.quiet:GetStringHeight() or 30)
    end
    for index = 1, self.watchCount do
        put(self.watches[index], x, y, other)
        y = y + watchHeight
    end
    y = arrangeMoves(self, put, x, y, other)
    Widgets.fitScroll(self.scroll, math.max(lowest, y) + 8)
end

--- The window refreshes twice a second; reading every member that often would
--- be work for nothing.
function View:refresh()
    local now = self.core.platform:time()
    if
        self.screen == "recruiting"
        or not (self.data and now and self.readAt and now >= self.readAt and now < self.readAt + 10)
    then
        self:draw()
    end
end

--- `again`: a second look for the item levels that were not loaded yet.
function View:draw(again)
    local core = self.core
    local at = core:verified() and core.platform:serverTime()
    if not at or not core.policy:displayModerates() then
        return
    end
    local directs = core.policy:displayDirects()
    self.screen = directs and self.screen or "guild"
    local recruiting = self.screen == "recruiting"
    self.screens:SetShown(directs)
    self.screens:select(self.screen)
    self.title:SetShown(not directs)
    self.title:SetPoint("TOPLEFT", 0, -6)
    self.hint:SetPoint("LEFT", directs and self.screens or self.title, "RIGHT", 12, -1)
    self.period:SetShown(not recruiting)
    self.hint:SetShown(not recruiting)
    self.scroll:SetShown(not recruiting)
    self.recruitPlace:SetShown(recruiting)
    if recruiting then
        self.recruit = self.recruit or addon.RecruitBoardView.new(core, self.recruitPlace)
        self.recruit:refresh()
        self.readAt, self.retries = core.platform:time(), nil
        return
    end
    self.board:request()
    local data = self.board:read(at, self.days)
    self.data = data
    local loading = self.gear:draw(data)
    local now = core.platform:time()
    self.retries = (data.pending or loading)
            and now
            and (again and (self.retries or 0) or 6) - (again and 1 or 0)
        or nil
    if self.retries and self.retries <= 0 then
        self.retries = nil
    end
    self.retryAt, self.readAt = now and now + 1, now
    self.period:select(self.days)
    self:drawTiles(data)
    self:drawRoles(data)
    self:drawCrafts(data)
    self:drawWatch(data)
    self:drawMoves(data)
    self:arrange()
end
