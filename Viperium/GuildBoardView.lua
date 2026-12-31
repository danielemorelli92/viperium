local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, display = Theme.colors, addon.Widgets.display
local Board, Date = addon.GuildBoard, addon.CalendarDate

-- Gilda › Quadro: the state of the guild on one page, for who leads it
-- (GuildBoard). Every row leads to the page where something can be done.
local View = {}
View.__index = View
addon.GuildBoardView = View

local tileHeight, lineHeight, watchHeight = 84, 30, 50
local gap = 32

local function line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    return text
end

local function title(parent, text)
    local label = line(parent, "bar", colors.goldTitle)
    label:SetText(text)
    return label
end

local function hoverRow(parent, height, onClick)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(height)
    Theme.line(row, "BOTTOM", colors.divider)
    Theme.rectangle(row, colors.hover, "HIGHLIGHT"):SetAllPoints()
    row:SetScript("OnClick", function()
        onClick(row.entry)
    end)
    return row
end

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
        Theme.rectangle(tile, colors.surface):SetAllPoints()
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

local function memberName(member)
    return display(member.name or member.target or L.none)
end

function View:drawTiles(data)
    local raids, orders = data.raids, data.orders
    local reset = L.boardRaidsPlanned
    if raids.reset then
        local _, _, _, _, _, weekday = Date.parts(Date.toRome(raids.reset))
        reset = L.boardRaidsReset:format(L.dashboardWeekdays[weekday])
    elseif data.days > 7 then
        reset = L.boardRaidsMonth
    end
    local rows = {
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
    for index, row in ipairs(rows) do
        local tile = self.tiles[index]
        Theme.setText(tile.value, row[1])
        Theme.setText(tile.name, row[2])
        Theme.setText(tile.note, row[3])
    end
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
        Theme.setText(
            row.cells[1],
            band.low == band.high and tostring(band.low)
                or band.low == 1 and L.boardUpTo:format(band.high)
                or L.boardBand:format(band.low, band.high)
        )
        for cell, role in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
            Theme.setText(row.cells[cell + 1], tostring(band[role]))
            row.cells[cell + 1]:SetTextColor(unpack(band[role] == 0 and colors.dangerText or colors.text))
        end
    end
end

function View:drawCrafts(data)
    for index, craft in ipairs(data.crafts) do
        local row = self.crafts[index]
        if not row then
            row = hoverRow(self.scroll.content, lineHeight, function(entry)
                if entry.member then
                    self.go.member(entry.member.guid)
                else
                    self.go.members()
                end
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
        Theme.setText(
            row.count,
            craft.count == 1 and L.boardCraftOne:format(Board.top)
                or craft.count > 1 and L.boardCraftMany:format(craft.count, Board.top)
                or craft.member and L.boardCraftBest:format(memberName(craft.member), craft.rank)
                or L.boardCraftNone
        )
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

function View:drawWatch(data)
    self.watchCount = #data.watch
    for index, entry in ipairs(data.watch) do
        local row = self.watches[index]
        if not row then
            row = hoverRow(self.scroll.content, watchHeight, function(chosen)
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
        local name, note
        if entry.key == "squad" then
            local raid = display(addon.DungeonCatalogue.name(self.core.platform, entry.raid) or "")
            name = L.boardSquad:format(raid)
            note = L.boardSquadCount:format(entry.count)
        elseif entry.key == "orders" then
            name = entry.count == 1 and L.boardWaitingOne or L.boardWaiting:format(entry.count)
            note = L.boardWaitingNote:format(Board.waiting)
        elseif entry.key == "away" then
            name, note = memberName(entry.member), L.boardAway:format(entry.days)
        else
            name, note = memberName(entry.member), L.boardAlone:format(Board.alone)
        end
        Theme.setText(row.name, name)
        row.name:SetTextColor(unpack(entry.member and Theme.classColor(entry.member.classID) or colors.text))
        Theme.setText(row.note, note)
    end
    for index, row in ipairs(self.watches) do
        row:SetShown(index <= #data.watch)
    end
    self.quiet:SetShown(#data.watch == 0)
end

function View:arrange()
    local width = self.scroll:GetWidth() or 0
    if width <= 0 or not self.data then
        return
    end
    local content = self.scroll.content
    content:SetWidth(width)
    local function put(region, x, y, size)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
        if size then
            region:SetWidth(size)
        end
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
    self:arrange()
end
