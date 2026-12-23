local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Model, Loot = addon.DungeonCatalogue, addon.DungeonLootModel, addon.DungeonLoot
local Picker, Portrait = addon.DungeonPickerView, addon.BossPortrait
-- Avventure › Bottini: a dungeon under its picture, its bosses with their
-- portraits on the left and the loot of the chosen one on the right. The
-- comparison with the worn item shows only for the item selected. Another
-- dungeon is chosen among illustrated cards; the search covers them all.
local View = {}
View.__index = View
addon.DungeonLootView = View

local gap, stripHeight = 10, 78
local bossHeight, kindHeight, bossGap = 62, 26, 6
local itemHeight, itemGap, sectionHeight = 52, 6, 26
local headHeight, drawerHeight = 92, 114
-- Work per refresh (0.5 s): items compared, item names requested and how
-- often an item the client cannot load is tried again.
local measuresPerRefresh, requestsPerRefresh, maximumTries = 12, 20, 20
-- The search reads the names of the whole catalogue a batch per refresh,
-- each at most this many times.
local shortestSearch, namesPerRefresh, nameTries, resultLimit = 3, 100, 6, 200
local budget = 4 -- milliseconds

local softStyle, gainStyle = Theme.chipStyles.gold, Theme.chipStyles.green

function View.new(core, frame, heading, openUpgrade, openGroup)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({
        core = core,
        pane = pane,
        openUpgrade = openUpgrade,
        openGroup = openGroup,
        mine = true,
        query = "",
        names = {},
        nameKeys = {},
        requested = {},
        values = {},
        tries = {},
        bossRows = {},
        kindLabels = {},
        itemRows = {},
        sectionRows = {},
        resultBosses = {},
        lines = {},
    }, View)
    self:buildSearch()
    self.page = CreateFrame("Frame", nil, pane)
    self.page:SetAllPoints()
    self:buildStrip()
    self:buildBosses()
    self:buildLoot()
    self:buildDrawer()
    self.picker = Picker.new(pane, core.platform, function(key)
        self:open(key)
    end, function()
        self:showPicker(false)
    end)
    pane:HookScript("OnSizeChanged", function(_, width, height)
        self:arrange(width, height)
    end)
    return self
end

-- The search field sits on the tab line, right of the tabs.
function View:buildSearch()
    self.search = Theme.textField(self.pane, 300, L.dungeonLootSearch, 80)
    self.search:SetHeight(32)
    if self.search.SetTextInsets then
        self.search:SetTextInsets(34, 8, 0, 0)
    end
    self.search.placeholder:ClearAllPoints()
    self.search.placeholder:SetPoint("LEFT", 34, 0)
    Theme.icon(self.search, "search", 16, colors.gold):SetPoint("LEFT", 10, 0)
    self.search:SetPoint("BOTTOMRIGHT", self.pane, "TOPRIGHT", 0, Theme.sizes.gap + 5)
    self.search:HookScript("OnTextChanged", function(box)
        local query = addon.trim(box:GetText() or "")
        if query ~= self.query then
            self.query = query
            self:showPicker(false)
        end
    end)
end

function View:buildStrip()
    local strip = CreateFrame("Frame", nil, self.page)
    strip:SetPoint("TOPLEFT")
    strip:SetPoint("TOPRIGHT")
    strip:SetHeight(stripHeight)
    self.cover = addon.Art.banner(strip, self.core.platform, Theme.hex("#0A0F0D"), true)
    self.cover:SetPoint("TOPLEFT", 1, -1)
    self.cover:SetPoint("BOTTOMRIGHT", -1, 1)
    local top = CreateFrame("Frame", nil, strip)
    top:SetAllPoints()
    top:SetFrameLevel((strip:GetFrameLevel() or 1) + 4)
    Theme.outline(top, colors.frame)
    -- The name opens the list of dungeons.
    local chooser = CreateFrame("Button", nil, top)
    chooser:SetPoint("TOPLEFT", 8, -10)
    chooser:SetHeight(34)
    chooser.name = Theme.text(chooser, "page", colors.goldBright)
    chooser.name:SetPoint("LEFT", 6, 0)
    chooser.name:SetWordWrap(false)
    chooser.arrow = Theme.icon(chooser, "down", 16, colors.goldBright)
    chooser.arrow:SetPoint("LEFT", chooser.name, "RIGHT", 6, -1)
    local hover = Theme.rectangle(chooser, colors.hover, "HIGHLIGHT")
    hover:SetAllPoints()
    chooser:SetScript("OnClick", function()
        self:showPicker(true)
    end)
    chooser:SetScript("OnEnter", function(control)
        Theme.showTooltip(control, L.dungeonLootPick)
    end)
    chooser:SetScript("OnLeave", Theme.hideTooltip)
    self.chooser = chooser
    self.meta = Theme.text(top, "meta", colors.railText)
    self.meta:SetPoint("TOPLEFT", 14, -50)
    self.meta:SetWordWrap(false)
    self.group = Theme.actionButton(top, "secondary", L.activityOpenGroup, 116, function()
        if self.activity then
            self.openGroup(self.activity)
        end
    end, 32)
    self.group:SetPoint("RIGHT", -14, 0)
    self.map = Theme.actionButton(top, "secondary", L.dungeonLootMap, 80, function()
        addon.Navigation.openMap(self.core.platform, self.entry.zone)
    end, 32)
    self.strip = strip
end

function View:buildBosses()
    self.bosses = Theme.plate(self.page)
    self.bossScroll = Widgets.scrollFrame(self.bosses)
end

function View:buildLoot()
    local loot = Theme.plate(self.page)
    self.loot = loot
    local head = CreateFrame("Frame", nil, loot)
    head:SetPoint("TOPLEFT", 1, -1)
    head:SetPoint("TOPRIGHT", -1, -1)
    head:SetHeight(headHeight)
    Theme.rectangle(head, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(head, "BOTTOM", colors.frame, 1, "ARTWORK")
    self.face = Portrait.new(head, 74)
    self.face:SetPoint("LEFT", 14, 0)
    self.bossName = Theme.text(head, "page", colors.goldBright)
    self.bossName:SetWordWrap(false)
    self.bossMeta = Theme.text(head, "meta", colors.secondary)
    self.bossMeta:SetWordWrap(false)
    self.audience = Theme.segmented(head, {
        { "mine", L.dungeonLootMine },
        { "all", L.dungeonLootEveryone },
    }, function(key)
        self.mine = key == "mine"
        self.audience.select(key)
        self:rebuild(true)
    end, 32)
    self.audience.select("mine")
    self.bossMeta:SetPoint("TOPLEFT", 104, -52)
    self.bossMeta:SetPoint("RIGHT", self.audience, "LEFT", -10, 0)
    self.head = head
    -- The search shows how many results it has instead of the boss.
    self.results = Theme.text(self.page, "page", colors.goldTitle)
    self.results:SetPoint("TOPLEFT", 0, -4)
    self.results:SetPoint("TOPRIGHT", 0, -4)
    self.results:SetWordWrap(false)
    self.list = CreateFrame("Frame", nil, loot)
    self.scroll = Widgets.scrollFrame(self.list)
    self.scroll:HookScript("OnVerticalScroll", function()
        self:draw()
    end)
    self.empty = Theme.text(self.list, "body", colors.muted)
    self.empty:SetPoint("TOPLEFT", 14, -14)
    self.empty:SetPoint("TOPRIGHT", -14, -14)
    self.empty:SetWordWrap(true)
end

local function drawerItem(drawer, caption)
    local side = CreateFrame("Button", nil, drawer)
    side:SetHeight(54)
    side.back = Theme.rectangle(side, colors.frame, "BORDER")
    side.back:SetSize(46, 46)
    side.back:SetPoint("LEFT", 0, 0)
    Widgets.itemIcon(side, 42, 2)
    side.caption = Theme.text(side, "meta", colors.muted)
    side.name = Theme.text(side, "body", colors.text)
    side.slot = Theme.text(side, "meta", colors.muted)
    for index, line in ipairs({ side.caption, side.name, side.slot }) do
        line:SetPoint("TOPLEFT", 56, -2 - (index - 1) * 17)
        line:SetPoint("RIGHT", 0, 0)
        line:SetWordWrap(false)
    end
    Theme.setText(side.caption, caption or "")
    return side
end

function View:buildDrawer()
    local drawer = CreateFrame("Frame", nil, self.loot)
    drawer:SetPoint("BOTTOMLEFT", 1, 1)
    drawer:SetPoint("BOTTOMRIGHT", -1, 1)
    drawer:SetHeight(drawerHeight)
    drawer:SetFrameLevel((self.loot:GetFrameLevel() or 1) + 6)
    drawer:EnableMouse(true)
    Theme.rectangle(drawer, Theme.hex("#101815")):SetAllPoints()
    Theme.line(drawer, "TOP", colors.frame, 2, "ARTWORK")
    drawer.item = drawerItem(drawer)
    drawer.worn = drawerItem(drawer, L.dungeonLootWorn)
    drawer.divider = Theme.line(drawer.worn, "LEFT", colors.divider, 1, "ARTWORK", -12)
    drawer.close = Theme.iconButton(drawer, "close", L.upgradeDetailClose, 26, function()
        self:select(nil)
    end)
    drawer.close:SetPoint("TOPRIGHT", -8, -8)
    drawer.compare = Theme.actionButton(drawer, "secondary", L.dungeonLootCompare, 164, function()
        if self.selected then
            self.openUpgrade(self.selected.id)
        end
    end, 30)
    drawer.compare:SetPoint("BOTTOMRIGHT", -12, 9)
    drawer.gain = Theme.text(drawer, "body", colors.successText)
    drawer.gain:SetJustifyH("RIGHT")
    drawer.gain:SetWordWrap(false)
    drawer.stats = {}
    drawer:Hide()
    self.drawer = drawer
end

function View:member()
    local roster = self.core.roster
    return roster and roster.members and roster.members[self.core.character]
end

function View:searching()
    return #addon.NameCatalog.key(self.query) >= shortestSearch
end

function View:showPicker(shown)
    self.picking = shown
    if shown then
        local member = self:member()
        self.picker:show(self.key, member and member.level, function(key)
            return self:upgradeCount(Catalogue.equipment(key) or {})
        end)
    else
        self.picker.pane:Hide()
    end
    self.page:SetShown(not shown)
    if not shown then
        self:layoutPage()
        self:rebuild(true)
    end
end

--- Opens a dungeon, on a source and an item when they are given.
function View:open(key, group, item)
    local journal = Catalogue.lootGroups(key)
    if not journal then
        return
    end
    self.key, self.source, self.cursor = key, group or journal.groups[1], 1
    for _, entry in ipairs(Catalogue.journal()) do
        if entry.key == key then
            self.entry = entry
        end
    end
    local entry, platform = self.entry, self.core.platform
    self.cover:set(addon.Art.dungeonSubject(key))
    Theme.setText(self.chooser.name, Widgets.display(Catalogue.name(platform, key)))
    local parts = {}
    if entry.raid then
        parts[#parts + 1] = L.dungeonLootRaid
    end
    parts[#parts + 1] = Picker.levels(entry)
    local zone = entry.zone and addon.NameCatalog.zoneName(platform, entry.zone)
    if zone then
        parts[#parts + 1] = Widgets.display(zone)
    end
    parts[#parts + 1] = Picker.bosses(key)
    Theme.setText(self.meta, table.concat(parts, " · "))
    self.activity = self:findActivity(key)
    self.search:SetText("")
    self.query, self.selected = "", nil
    self.bossScroll:SetVerticalScroll(0)
    self:showPicker(false)
    if item then
        self:select(item)
    end
end

-- The group finder activity of a dungeon, for the group form.
function View:findActivity(key)
    local platform, member = self.core.platform, self:member()
    if not self.activities then
        local rows = addon.SignalReader.dungeons(platform, member and member.level, true)
        if not rows then
            return nil
        end
        self.activities = select(2, Catalogue.forActivities(platform, rows))
    end
    return self.activities[key]
end

function View:chooseSource(group)
    self.source, self.selected = group, nil
    self:rebuild(true)
end

function View:itemName(id)
    local name = self.names[id]
    if not name then
        local original
        name, original = addon.NameCatalog.itemName(self.core.platform, id)
        self.names[id] = name
        self.nameKeys[id] = name and addon.GameNames.searchKey(name, original)
    end
    return name
end

-- Reads the next batch of names for the search. True when one matches.
function View:learnNames()
    local queue = self.unread
    if not queue then
        queue = {}
        local seen = {}
        for _, entry in ipairs(Catalogue.journal()) do
            for _, id in ipairs(Catalogue.lootGroups(entry.key).items) do
                if not seen[id] then
                    seen[id] = true
                    queue[#queue + 1] = { id = id, tries = 0 }
                end
            end
        end
        self.unread, self.nextName, self.nameCount, self.readNames = queue, 1, #queue, 0
    end
    local query, found = addon.NameCatalog.key(self.query), false
    local api = self.core.platform.api.C_Item
    local last = math.min(#queue, self.nextName + namesPerRefresh - 1)
    for index = self.nextName, last do
        local row = queue[index]
        queue[index] = false
        if self:itemName(row.id) then
            self.readNames = self.readNames + 1
            found = found or self.nameKeys[row.id]:find(query, 1, true) ~= nil
        else
            row.tries = row.tries + 1
            if row.tries == 1 then
                self.core.platform:read(api and api.RequestLoadItemDataByID, row.id)
            end
            if row.tries < nameTries then
                queue[#queue + 1] = row
            end
        end
    end
    self.nextName = last + 1
    return found
end

function View:namesPending()
    return not self.unread or self.nextName <= #self.unread
end

-- Asks the client for a name once; the refresh picks it up when it arrives.
function View:request(id)
    if not self.requested[id] and self.requests > 0 then
        self.requested[id], self.requests = true, self.requests - 1
        local api = self.core.platform.api.C_Item
        self.core.platform:read(api and api.RequestLoadItemDataByID, id)
    end
end

function View:rebuild(top)
    if not self.key then
        return
    end
    local platform, member = self.core.platform, self:member()
    local options = {
        classID = member and member.classID,
        level = member and member.level,
        everyone = not self.mine,
        facts = function(id)
            return Catalogue.itemFacts(platform, id)
        end,
        nameKey = function(id)
            return self:itemName(id) and self.nameKeys[id]
        end,
    }
    if self:searching() then
        self.sections, self.found = Model.search(self.query, self.key, options, resultLimit)
        self:showResults()
    else
        self.sections = Model.sections(self.source, options)
    end
    if top then
        self.scroll:SetVerticalScroll(0)
    end
    self:layoutBosses()
    self:layoutHead()
    self:layoutItems()
    self:layoutDrawer()
end

function View:showResults()
    local text
    if self:namesPending() then
        text = L.dungeonLootSearching:format(
            self.unread and math.floor(self.readNames / self.nameCount * 100) or 0
        )
    else
        local query = Widgets.display(self.query)
        text = self.found == 1 and L.dungeonLootOneResult:format(query)
            or L.dungeonLootResults:format(self.found, query)
    end
    Theme.setText(self.results, text)
end

function View:arrange(width, height)
    width, height = width or self.pane:GetWidth() or 0, height or self.pane:GetHeight() or 0
    if width <= 0 or (self.width == width and self.height == height) then
        return
    end
    self.width, self.height = width, height
    self.search:SetWidth(math.max(150, math.min(300, width * 0.36)))
    Theme.setText(self.search.placeholder, width >= 720 and L.dungeonLootSearch or L.dungeonLootSearchShort)
    self.picker:arrange(width, height)
    self:layoutPage()
    self:rebuild()
end

-- Places the panels: strip, bosses and loot, or the search results alone.
function View:layoutPage()
    if not self.width then
        return
    end
    local searching, wide = self:searching(), self.width >= 720
    self.strip:SetShown(not searching)
    self.bosses:SetShown(not searching)
    self.results:SetShown(searching)
    local top = searching and 40 or stripHeight + gap
    -- A small window keeps only the portraits of the bosses.
    local left = searching and 0 or (wide and 276 or 92)
    self.compact, self.bossWidth = not wide, left - 28
    self.bosses:ClearAllPoints()
    self.bosses:SetPoint("TOPLEFT", 0, -top)
    self.bosses:SetPoint("BOTTOMLEFT", 0, 0)
    self.bosses:SetWidth(math.max(1, left))
    self.loot:ClearAllPoints()
    self.loot:SetPoint("TOPLEFT", searching and 0 or left + gap, -top)
    self.loot:SetPoint("BOTTOMRIGHT", 0, 0)
    self.lootWidth = self.width - (searching and 0 or left + gap)
    self.listWidth = self.lootWidth - 40
    self.lootHeight = self.height - top
    self.audience:ClearAllPoints()
    self.bossName:ClearAllPoints()
    if wide then
        self.audience:SetPoint("RIGHT", -12, 0)
        self.bossName:SetPoint("TOPLEFT", 104, -24)
        self.bossName:SetPoint("RIGHT", self.audience, "LEFT", -10, 0)
    else
        self.audience:SetPoint("BOTTOMLEFT", 104, 12)
        self.bossName:SetPoint("TOPLEFT", 104, -14)
        self.bossName:SetPoint("TOPRIGHT", -10, -14)
    end
    self.bossMeta:SetShown(wide)
    local strip = self.width - 28
    local canMap = addon.Navigation.canOpenMap(self.core.platform) and self.entry and self.entry.zone
    self.map:SetShown(canMap and true or false)
    self.group:SetShown(self.activity ~= nil and self.openGroup ~= nil)
    self.map:ClearAllPoints()
    if self.group:IsShown() then
        self.map:SetPoint("RIGHT", self.group, "LEFT", -10, 0)
        strip = strip - 126
    else
        self.map:SetPoint("RIGHT", -14, 0)
    end
    strip = strip - (canMap and 90 or 0)
    self.meta:SetWidth(strip)
    local name = math.min(strip - 40, math.ceil(Theme.textWidth(self.chooser.name, 11)) + 4)
    self.chooser.name:SetWidth(math.max(60, name))
    self.chooser:SetWidth(math.max(60, name) + 38)
end

function View:bossRow(index)
    local row = self.bossRows[index]
    if row then
        return row
    end
    row = Theme.surface(self.bossScroll.content, function(control)
        self:chooseSource(control.group)
    end)
    row:SetHeight(bossHeight)
    row.edge:Hide()
    row.lip:Hide()
    row.edges = Theme.outline(row, colors.divider)
    row.face = Portrait.new(row, 50)
    row.face:SetPoint("LEFT", 8, 0)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 68, -13)
    row.name:SetPoint("RIGHT", -8, 0)
    row.name:SetWordWrap(false)
    row.info = Theme.text(row, "meta", colors.muted)
    row.info:SetPoint("TOPLEFT", 68, -34)
    row.info:SetWordWrap(false)
    row:HookScript("OnEnter", function(control)
        if self.compact then
            Theme.showTooltip(control, control.name:GetText())
        end
    end)
    row:HookScript("OnLeave", Theme.hideTooltip)
    row.gain = Picker.upgradeChip(row)
    row.gain:SetPoint("BOTTOMRIGHT", -8, 8)
    row.gain:EnableMouse(true)
    row.gain:SetScript("OnEnter", function(chip)
        Theme.showTooltip(chip, L.dungeonLootBetterHint)
    end)
    row.gain:SetScript("OnLeave", Theme.hideTooltip)
    self.bossRows[index] = row
    return row
end

local function itemCount(count)
    return count == 1 and L.dungeonLootOneItem or L.dungeonLootItems:format(count)
end

-- The upgrades known so far among some items.
function View:upgradeCount(items)
    local count = 0
    for _, id in ipairs(items) do
        count = count + (self.values[id] and 1 or 0)
    end
    return count
end

function View:layoutBosses()
    if not self.key or not self.width or self:searching() then
        return
    end
    local y, count, labels, kind = 6, 0, 0, "boss"
    for _, group in ipairs(Catalogue.lootGroups(self.key).groups) do
        local groupKind = group.common and "common" or group.kind
        if groupKind ~= kind then
            kind = groupKind
            labels = labels + 1
            local label = self.kindLabels[labels]
            if not label then
                label = Theme.text(self.bossScroll.content, "meta", colors.goldTitle)
                self.kindLabels[labels] = label
            end
            Theme.setText(label, self.compact and "" or L.dungeonLootKinds[kind])
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", 8, -y - 7)
            label:Show()
            y = y + kindHeight
        end
        count = count + 1
        local row, chosen = self:bossRow(count), group == self.source
        row.group = group
        row:SetWidth(self.bossWidth)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 6, -y)
        row.fill:SetColorTexture(unpack(chosen and colors.selected or colors.surface))
        Theme.setOutline(row.edges, chosen and colors.selectedEdge or colors.divider)
        Portrait.set(row.face, self.core.platform, group)
        Theme.setText(row.name, Widgets.display(Catalogue.sourceName(group)))
        row.name:SetTextColor(unpack(chosen and colors.selectedText or colors.text))
        Theme.setText(row.info, group.rare and L.dungeonLootRare or itemCount(#group.items))
        row.name:SetShown(not self.compact)
        row.info:SetShown(not self.compact)
        row.info:SetTextColor(
            unpack(group.rare and colors.sky or chosen and colors.secondary or colors.muted)
        )
        Picker.setUpgrades(row.gain, self.compact and 0 or self:upgradeCount(group.items))
        row:Show()
        y = y + bossHeight + bossGap
    end
    for index = count + 1, #self.bossRows do
        self.bossRows[index]:Hide()
    end
    for index = labels + 1, #self.kindLabels do
        self.kindLabels[index]:Hide()
    end
    self.bossScroll.content:SetSize(self.bossWidth + 6, y)
end

function View:layoutHead()
    local group = self.source
    Portrait.set(self.face, self.core.platform, group)
    Theme.setText(self.bossName, Widgets.display(Catalogue.sourceName(group)))
    local parts, bosses = {}, 0
    for _, other in ipairs(Catalogue.lootGroups(self.key).groups) do
        bosses = bosses + (other.index and 1 or 0)
    end
    if group.index then
        parts[1] = L.dungeonLootPosition:format(group.index, bosses)
    end
    if group.rare then
        parts[#parts + 1] = L.dungeonLootRare
    end
    local better = self:upgradeCount(group.items)
    parts[#parts + 1] = better == 0 and itemCount(#group.items)
        or better == 1 and L.dungeonLootOneBetter
        or L.dungeonLootBetter:format(better)
    Theme.setText(self.bossMeta, table.concat(parts, " · "))
end

-- Positions of every section, boss and item; only the visible ones get a
-- widget.
function View:layoutItems()
    if not self.sections or not self.listWidth then
        return
    end
    local columns = self.listWidth >= 520 and 2 or 1
    local width = math.floor((self.listWidth - (columns - 1) * itemGap) / columns)
    local lines, y = {}, 8
    local function grid(rows, field, section)
        for position, value in ipairs(rows) do
            local column = (position - 1) % columns
            lines[#lines + 1] = {
                [field] = value,
                section = section,
                x = 10 + column * (width + itemGap),
                y = y,
                width = width,
                height = itemHeight,
            }
            if column == columns - 1 or position == #rows then
                y = y + itemHeight + itemGap
            end
        end
    end
    for _, section in ipairs(self.sections) do
        local dungeon = section.dungeon
        lines[#lines + 1] = {
            caption = dungeon and Widgets.display(Catalogue.name(self.core.platform, dungeon.key))
                or L.dungeonLootGroups[section.kind],
            dungeon = dungeon,
            x = 10,
            y = y,
            width = self.listWidth,
            height = sectionHeight,
        }
        y = y + sectionHeight
        grid(section.groups or {}, "group", section)
        grid(section.rows, "item", section)
        y = y + 4
    end
    self.lines = lines
    self:placeList()
    self.scroll.content:SetSize(self.listWidth + 18, math.max(1, y))
    local range = math.max(0, y - self.listHeight)
    if (self.scroll:GetVerticalScroll() or 0) > range then
        self.scroll:SetVerticalScroll(range)
    end
    self.empty:SetShown(#lines == 0)
    if #lines == 0 then
        local searching = self:searching()
        Theme.setText(
            self.empty,
            searching and (self:namesPending() and L.activityLootSearchLoading or L.dungeonLootNoResults)
                or L.dungeonLootEmpty
        )
    end
    self:draw()
end

-- The list ends above the drawer when an item is selected.
function View:placeList()
    local bottom = self.selected and drawerHeight + 1 or 0
    -- In a low window the drawer takes the place of the header.
    local header = not self:searching() and not (self.selected and self.lootHeight < 340)
    self.head:SetShown(header)
    local top = header and headHeight + 1 or 0
    self.list:ClearAllPoints()
    self.list:SetPoint("TOPLEFT", 0, -top)
    self.list:SetPoint("BOTTOMRIGHT", 0, bottom)
    self.listHeight = math.max(itemHeight, self.lootHeight - top - bottom - 2)
end

function View:itemRow(index)
    local row = self.itemRows[index]
    if row then
        return row
    end
    row = Theme.surface(self.scroll.content, function(control)
        local item = control.item
        local api = self.core.platform.api.C_Item
        local modified = _G.IsModifiedClick
        if modified and modified() then
            local _, link = self.core.platform:read(api and api.GetItemInfo, item.id)
            if link and _G.HandleModifiedItemClick then
                _G.HandleModifiedItemClick(link)
            end
        elseif control.dungeon then
            self:open(control.dungeon.key, item.group, item)
        else
            self:select(self.selected and self.selected.id == item.id and nil or item)
        end
    end)
    row:SetHeight(itemHeight)
    row.edge:Hide()
    row.lip:Hide()
    row.edges = Theme.outline(row, colors.divider)
    row.iconBack = Theme.rectangle(row, colors.frame, "BORDER")
    row.iconBack:SetSize(40, 40)
    row.iconBack:SetPoint("LEFT", 6, 0)
    Widgets.itemIcon(row, 36, 8)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetWordWrap(false)
    row.sub = Theme.text(row, "meta", colors.muted)
    row.sub:SetWordWrap(false)
    row.gain = CreateFrame("Frame", nil, row)
    row.gain:SetSize(24, 24)
    row.gain:SetPoint("RIGHT", -8, 0)
    row.gain.fill = Theme.rectangle(row.gain, gainStyle[1])
    row.gain.fill:SetAllPoints()
    row.gain.edges = Theme.outline(row.gain, gainStyle[2])
    row.gain.arrow = Theme.icon(row.gain, "upgrades", 16, gainStyle[3])
    row.gain.arrow:SetPoint("CENTER")
    self.itemRows[index] = row
    return row
end

function View:sectionRow(index)
    local row = self.sectionRows[index]
    if not row then
        row = CreateFrame("Button", nil, self.scroll.content)
        row:SetHeight(sectionHeight)
        row.name = Theme.text(row, "meta", colors.goldTitle)
        row.name:SetPoint("LEFT", 0, 0)
        row.name:SetPoint("RIGHT", -60, 0)
        row.name:SetWordWrap(false)
        row.info = Theme.text(row, "chip", colors.sky)
        row.info:SetPoint("RIGHT", 0, 0)
        row:SetScript("OnClick", function(control)
            if control.dungeon then
                self:open(control.dungeon.key)
            end
        end)
        self.sectionRows[index] = row
    end
    return row
end

-- A boss among the search results.
function View:resultBoss(index)
    local row = self.resultBosses[index]
    if not row then
        row = Theme.surface(self.scroll.content, function(control)
            self:open(control.dungeon.key, control.group)
        end)
        row:SetHeight(itemHeight)
        row.edge:Hide()
        row.lip:Hide()
        row.edges = Theme.outline(row, colors.divider)
        row.face = Portrait.new(row, 42)
        row.face:SetPoint("LEFT", 6, 0)
        row.name = Theme.text(row, "body", colors.text)
        row.name:SetPoint("TOPLEFT", 58, -9)
        row.name:SetPoint("RIGHT", -8, 0)
        row.name:SetWordWrap(false)
        row.sub = Theme.text(row, "meta", colors.muted)
        row.sub:SetPoint("TOPLEFT", 58, -28)
        self.resultBosses[index] = row
    end
    return row
end

-- "Testa · Piastre", or the profession of a recipe; the sources in a search.
function View.detail(item, sources)
    local parts, facts = {}, item.facts
    -- Armor without a material and cloaks: the slot says it all.
    local generic = facts and facts.class == 4 and (facts.subclass == 0 or item.slot == "back")
    local subtype = facts and not generic and facts.subtype
    if item.slot ~= "recipes" then
        parts[1] = L.dungeonLootSlots[item.slot]
    end
    if subtype and subtype ~= parts[1] then
        parts[#parts + 1] = subtype
    end
    if sources then
        parts[#parts + 1] = Catalogue.sourceName(item.group)
    end
    return Widgets.display(table.concat(parts, " · "))
end

function View:draw()
    if not self.listWidth or not self.listHeight then
        return
    end
    self.requests = self.requests or requestsPerRefresh
    local from = self.scroll:GetVerticalScroll() or 0
    local to = from + self.listHeight
    local items, headers, bosses = 0, 0, 0
    self.pending = nil
    for _, line in ipairs(self.lines) do
        if line.y + line.height > from and line.y < to then
            local row
            if line.item then
                items = items + 1
                row = self:itemRow(items)
                self:drawItem(row, line)
            elseif line.group then
                bosses = bosses + 1
                row = self:resultBoss(bosses)
                row.group, row.dungeon = line.group, line.section.dungeon
                Portrait.set(row.face, self.core.platform, line.group)
                Theme.setText(row.name, Widgets.display(Catalogue.sourceName(line.group)))
                Theme.setText(row.sub, itemCount(#line.group.items))
            else
                headers = headers + 1
                row = self:sectionRow(headers)
                row.dungeon = line.dungeon
                Theme.setText(row.name, line.caption)
                Theme.setText(row.info, line.dungeon and L.dungeonLootOpen or "")
                row:EnableMouse(line.dungeon ~= nil)
            end
            row:SetWidth(line.width)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", line.x, -line.y)
            row:Show()
        end
    end
    for _, pool in ipairs({
        { self.itemRows, items },
        { self.sectionRows, headers },
        { self.resultBosses, bosses },
    }) do
        for index = pool[2] + 1, #pool[1] do
            pool[1][index]:Hide()
        end
    end
end

local function soft(value)
    return value.kind == "estimate" or value.kind == "role"
end

function View:showName(label, id)
    local name = self:itemName(id)
    if not name then
        self.pending = true
        self:request(id)
    end
    local color = name and Theme.qualityColor(Theme.itemQuality(id)) or colors.muted
    Theme.setText(label, Widgets.display(name or L.activityLootItemLoading))
    label:SetTextColor(unpack(color))
    return color
end

function View:drawItem(row, line)
    local item = line.item
    row.item, row.dungeon = item, line.section.dungeon
    Widgets.setItem(row, item.id)
    row.iconBack:SetColorTexture(unpack(self:showName(row.name, item.id)))
    Theme.setText(row.sub, View.detail(item, line.section.dungeon ~= nil))
    local value = self.values[item.id]
    row.gain:SetShown(value and true or false)
    if value then
        local style = soft(value) and softStyle or gainStyle
        row.gain.fill:SetColorTexture(unpack(style[1]))
        Theme.setOutline(row.gain.edges, style[2])
        row.gain.arrow:SetVertexColor(unpack(style[3]))
    end
    local right = value and -38 or -8
    row.name:ClearAllPoints()
    row.name:SetPoint("TOPLEFT", 54, -9)
    row.name:SetPoint("RIGHT", right, 0)
    row.sub:ClearAllPoints()
    row.sub:SetPoint("TOPLEFT", 54, -28)
    row.sub:SetPoint("RIGHT", right, 0)
    local chosen = self.selected and self.selected.id == item.id
    row.fill:SetColorTexture(unpack(chosen and colors.selected or colors.surface))
    Theme.setOutline(row.edges, chosen and colors.selectedEdge or colors.divider)
    row:SetAlpha(line.section.kind == "classes" and not chosen and 0.55 or 1)
end

--- Shows an item against the one worn, or closes the drawer (nil).
function View:select(item)
    self.selected = item
    self:layoutDrawer()
    self:layoutItems()
    if not item then
        return
    end
    -- The chosen card stays above the drawer.
    for _, line in ipairs(self.lines) do
        if line.item and line.item.id == item.id then
            local from = self.scroll:GetVerticalScroll() or 0
            if line.y + line.height > from + self.listHeight then
                self.scroll:SetVerticalScroll(line.y + line.height + itemGap - self.listHeight)
            elseif line.y < from then
                self.scroll:SetVerticalScroll(line.y)
            end
            break
        end
    end
end

-- The largest differences of a comparison, as many as asked.
local function statChanges(result, limit)
    local rows = {}
    for key, change in pairs(result.changes or {}) do
        if L.upgradeStats[key] and type(change.delta) == "number" and change.delta ~= 0 then
            rows[#rows + 1] = { label = L.upgradeStats[key], value = change.delta }
        end
    end
    table.sort(rows, function(a, b)
        if math.abs(a.value) ~= math.abs(b.value) then
            return math.abs(a.value) > math.abs(b.value)
        end
        return a.label < b.label
    end)
    for index = #rows, limit + 1, -1 do
        rows[index] = nil
    end
    return rows
end

-- The comparison behind the drawer: the one that made the item an upgrade,
-- or a new one for the active build.
function View:comparison(id)
    local value = self.values[id]
    if value then
        return value.comparisonResult
    end
    local service, member = self.core.upgrades, self:member()
    if not service or not member then
        return nil, "upgradeNoEquipment"
    end
    local loadout = self:currentBuilds(service, member)
    loadout = loadout and (loadout.loadout or loadout.active)
    if not loadout then
        return nil, "upgradeNoEquipment"
    end
    return service:measure(id, loadout)
end

function View:layoutDrawer()
    local drawer, item = self.drawer, self.selected
    drawer:SetShown(item ~= nil)
    if not item or not self.lootWidth then
        return
    end
    self.requests = self.requests or requestsPerRefresh
    local side = math.floor((self.lootWidth - 70) / 2)
    drawer.item:ClearAllPoints()
    drawer.item:SetPoint("TOPLEFT", 12, -10)
    drawer.item:SetWidth(side)
    drawer.worn:ClearAllPoints()
    drawer.worn:SetPoint("TOPLEFT", 12 + side + 24, -10)
    drawer.worn:SetWidth(side - 24)
    Widgets.setItem(drawer.item, item.id)
    drawer.item.back:SetColorTexture(unpack(self:showName(drawer.item.name, item.id)))
    Theme.setText(
        drawer.item.caption,
        L.dungeonLootFrom:format(Widgets.display(Catalogue.sourceName(item.group)))
    )
    Theme.setText(drawer.item.slot, View.detail(item))
    local wearable = item.facts and item.facts.invType ~= nil
    local result, problem
    if wearable then
        result, problem = self:comparison(item.id)
    end
    self.drawerPending = problem == "upgradeLoading" or problem == "upgradeNoEquipment"
    self:showWorn(result)
    local value, x = self.values[item.id], 14
    local compare = wearable and addon.pageAvailable("upgrades")
    drawer.compare:SetShown(compare and true or false)
    local gain, color
    if value then
        gain = addon.ComparisonPresentation.percent(value.percent)
            or value.delta and L.activityDetailGain:format(value.delta)
        gain = gain and (self.compact and gain or L.dungeonLootForYou:format(gain))
        local note = Loot.note(value, self.builds and self.builds.second ~= nil)
        if value.kind == "role" then
            gain = note
        elseif note then
            gain = gain and gain .. " · " .. note or note
        end
        color = soft(value) and colors.goldTitle or colors.successText
    elseif not wearable then
        gain = L.dungeonLootNotWorn
    else
        gain = result and L.dungeonLootNoGain or L[problem] or L.upgradeLoading
    end
    Theme.setText(drawer.gain, gain or "")
    drawer.gain:SetTextColor(unpack(color or colors.muted))
    drawer.gain:ClearAllPoints()
    if self.compact then
        drawer.gain:SetPoint("LEFT", drawer, "LEFT", 12, 0)
    end
    if compare then
        drawer.gain:SetPoint("RIGHT", drawer.compare, "LEFT", -12, 0)
    else
        drawer.gain:SetPoint("BOTTOMRIGHT", -14, 16)
    end
    -- Differences fill the line up to the verdict.
    local limit = self.lootWidth - (compare and 190 or 14) - math.ceil(Theme.textWidth(drawer.gain, 7)) - 14
    local used = 0
    for _, change in ipairs(result and not self.compact and statChanges(result, 4) or {}) do
        local label = drawer.stats[used + 1]
        if not label then
            label = Theme.text(drawer, "meta", colors.text)
            label:SetWordWrap(false)
            drawer.stats[used + 1] = label
        end
        local number =
            addon.ComparisonPresentation.number(change.value, change.value % 1 == 0 and 0 or 1, true)
        Theme.setText(label, number .. " " .. change.label)
        local width = math.ceil(Theme.textWidth(label, 6))
        if x + width > limit then
            break
        end
        label:SetTextColor(unpack(change.value > 0 and colors.successText or Theme.hex("#E79A86")))
        label:ClearAllPoints()
        label:SetPoint("BOTTOMLEFT", x, 18)
        label:Show()
        used, x = used + 1, x + width + 14
    end
    for index = used + 1, #drawer.stats do
        drawer.stats[index]:Hide()
    end
end

-- The item the comparison replaces, or the free slot.
function View:showWorn(result)
    local worn = self.drawer.worn
    worn:SetShown(result ~= nil)
    if not result then
        return
    end
    local slot = (result.replacementSlots or {})[1]
    local item = slot and result.equipped and result.equipped[slot]
        or result.bag and result.bag.id and result.bag
    Widgets.setItem(worn, item and item.id, item and item.link)
    local color = item and item.id and Theme.qualityColor(Theme.itemQuality(item.id)) or colors.muted
    worn.back:SetColorTexture(unpack(item and color or colors.divider))
    Theme.setText(worn.name, addon.ComparisonPresentation.replaced(result) or L.upgradeUnknownSlot)
    worn.name:SetTextColor(unpack(color))
    Theme.setText(worn.slot, slot and L.equipmentSlots[slot] or "")
end

function View:currentBuilds(service, member)
    if not self.builds then
        local builds = Loot.builds(service, member)
        if builds.loadout or builds.active then
            self.builds = builds
        end
    end
    return self.builds
end

-- The equipment still to compare: the open dungeon, and the suited ones
-- while the list of dungeons shows how many upgrades each holds.
function View:queue()
    local owner = self.picking and "picker" or self.key
    if self.queueOwner ~= owner then
        local items = {}
        for _, id in ipairs(Catalogue.equipment(self.key) or {}) do
            items[#items + 1] = id
        end
        for _, entry in ipairs(self.picking and self.picker:suited() or {}) do
            for _, id in ipairs(Catalogue.equipment(entry.key) or {}) do
                items[#items + 1] = id
            end
        end
        self.queueOwner, self.queueItems, self.cursor = owner, items, 1
    end
    return self.queueItems
end

-- Compares a few items per refresh. Results last until the character's
-- equipment, statistics or chosen profile change.
function View:measure()
    local core = self.core
    local service, member = core.upgrades, self:member()
    if not service or not member or (core.profiles and core.profiles.equipmentComparisonPending) then
        return false
    end
    if
        self.service ~= service
        or self.revision ~= service.personalRevision
        or self.profile ~= service.chosenProfile
        or self.owner ~= core.character
        or self.level ~= member.level
    then
        self.service, self.revision = service, service.personalRevision
        self.profile = service.chosenProfile
        self.owner, self.level = core.character, member.level
        self.values, self.tries, self.builds, self.queueOwner = {}, {}, nil, nil
    end
    local items = self:queue()
    local changed, left = false, measuresPerRefresh
    local platform = core.platform
    local timer = platform.api.debugprofilestop
    local started = platform:read(timer)
    for _ = 1, #items do
        local id = items[self.cursor] or items[1]
        self.cursor = self.cursor % #items + 1
        if self.values[id] == nil then
            local builds = self:currentBuilds(service, member)
            if not builds then
                return changed
            end
            local value, pending = Loot.value(id, service, builds)
            local tries = (self.tries[id] or 0) + 1
            self.tries[id] = tries
            if value then
                self.values[id], changed = value, true
            elseif not pending or tries >= maximumTries then
                self.values[id] = false
            end
            left = left - 1
            local elapsed = started and platform:read(timer)
            if left == 0 or (elapsed and elapsed - started >= budget) then
                break
            end
        end
    end
    return changed
end

function View:refresh()
    self.requests = requestsPerRefresh
    if not self.key then
        local member, core = self:member(), self.core
        local snapshot = core.activities and core.activities:snapshot()
        local row = snapshot and snapshot.dungeons and snapshot.dungeons[1]
        self:open(Model.initial(core.platform, member and member.level, row and row.dungeonKey))
    end
    self:arrange()
    Portrait.settle(self.core.platform)
    local member = self:member()
    local identity = member and ("%s:%s"):format(tostring(member.classID), tostring(member.level))
    if self.identity ~= identity then
        self.identity = identity
        self:rebuild()
    end
    local measured = self:measure()
    if self.picking then
        if measured then
            self.picker:draw()
        end
        return
    end
    if self:searching() and self:namesPending() then
        if self:learnNames() or not self:namesPending() then
            self:rebuild()
        end
        self:showResults()
    end
    if measured then
        self:layoutBosses()
        self:layoutHead()
        self:layoutDrawer()
        self:draw()
    elseif self.pending or self.drawerPending then
        self:layoutDrawer()
        self:draw()
    end
end
