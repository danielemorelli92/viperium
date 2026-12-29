local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Model, Loot = addon.DungeonCatalogue, addon.DungeonLootModel, addon.DungeonLoot
local Picker, Portrait, Head = addon.DungeonPickerView, addon.BossPortrait, addon.DungeonHead
-- Dungeon › Dungeon e Raid: the illustrated list with a search over all
-- their loot. For a dungeon, what each boss or other source drops; the
-- comparison with the worn item shows only for the item selected.
local View = {}
View.__index = View
addon.DungeonLootView = View

local itemHeight, itemGap, sectionHeight = 52, 8, 28
local drawerHeight = 114
-- Item names requested per refresh (0.5 s).
local requestsPerRefresh = 20
-- The search reads the names the client had to load a batch per refresh, each
-- at most this many times.
local shortestSearch, namesPerRefresh, nameTries, resultLimit = 3, 100, 6, 200

local softStyle, gainStyle = Theme.chipStyles.gold, Theme.chipStyles.green

--- go: the navigation between the pages of a dungeon (UI.dungeonPages).
function View.new(core, frame, heading, go)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({
        core = core,
        pane = pane,
        go = go,
        upgrades = addon.DungeonUpgrades.of(core),
        mine = true,
        query = "",
        names = {},
        nameKeys = {},
        requested = {},
        itemRows = {},
        sectionRows = {},
        resultBosses = {},
        lines = {},
    }, View)
    self.page = CreateFrame("Frame", nil, pane)
    self.page:SetAllPoints()
    self.head = Head.new(self.page, "loot", function()
        go.guide(self.key, self.source)
    end, function(step)
        self:chooseSource(self:neighbour(step))
    end)
    self:buildLoot()
    self:buildDrawer()
    self.picker = Picker.new(pane, core.platform, go.dungeon, function(key)
        return self:describe(key)
    end)
    self:buildSearch()
    pane:HookScript("OnSizeChanged", function(_, width, height)
        self:arrange(width, height)
    end)
    return self
end

--- The path shown in the bar; the list of dungeons is a tab of its own.
function View:shellPath()
    if self.picking or not self.key then
        return nil
    end
    local platform = self.core.platform
    return Head.path(platform, self.go, self.key, {
        text = Widgets.display(Catalogue.sourceName(self.source)),
        menu = function()
            local rows = {}
            for _, group in ipairs(Catalogue.lootGroups(self.key).groups) do
                local better = self.upgrades:count(group.items)
                rows[#rows + 1] = {
                    text = Widgets.display(Catalogue.sourceName(group)),
                    info = better > 0 and L.dungeonRouteForYou:format(better) or nil,
                    selected = group == self.source,
                    open = function()
                        self:chooseSource(group)
                    end,
                }
            end
            return rows
        end,
    })
end

-- What a dungeon holds for this character: quests and upgrades.
function View:describe(key)
    local parts = {}
    local row = self.advised and self.advised[key]
    if row then
        local plan = row.plan or addon.DungeonPlan.with(nil, row)
        local quests = plan.total + #plan.found
        if quests > 0 then
            parts[1] = quests == 1 and L.dungeonOneQuest or L.dungeonQuestTotal:format(quests)
        end
    end
    local better = #self.upgrades:best(key, row)
    if better > 0 then
        parts[#parts + 1] = better == 1 and L.dungeonOneUpgrade or L.dungeonUpgrades:format(better)
    end
    return parts
end

-- The search covers every dungeon, from the list of them.
function View:buildSearch()
    self.search = Theme.textField(self.picker.pane, 300, L.dungeonLootSearch, 80)
    self.search:SetHeight(34)
    if self.search.SetTextInsets then
        self.search:SetTextInsets(34, 8, 0, 0)
    end
    self.search.placeholder:ClearAllPoints()
    self.search.placeholder:SetPoint("LEFT", 34, 0)
    Theme.icon(self.search, "search", 16, colors.gold):SetPoint("LEFT", 10, 0)
    self.search:SetPoint("TOPRIGHT", 0, 0)
    self.search:HookScript("OnTextChanged", function(box)
        local query = addon.trim(box:GetText() or "")
        if query ~= self.query then
            self.query = query
            self:layoutPage()
            self:rebuild(true)
        end
    end)
    -- The search shows how many results it has instead of the filters.
    self.results = Theme.text(self.picker.pane, "bar", colors.goldTitle)
    self.results:SetPoint("TOPLEFT", 0, -7)
    self.results:SetPoint("RIGHT", self.search, "LEFT", -12, 0)
    self.results:SetWordWrap(false)
end

function View:buildLoot()
    self.audience = Theme.segmented(self.head.frame, {
        { "mine", L.dungeonLootMine },
        { "all", L.dungeonLootEveryone },
    }, function(key)
        self.mine = key == "mine"
        self.audience.select(key)
        self:rebuild(true)
    end, 34)
    self.audience.select("mine")
    self.loot = CreateFrame("Frame", nil, self.page)
    self.list = CreateFrame("Frame", nil, self.loot)
    self.scroll = Widgets.scrollFrame(self.list)
    self.scroll:HookScript("OnVerticalScroll", function()
        self:draw()
    end)
    self.empty = Theme.text(self.list, "body", colors.muted)
    self.empty:SetPoint("TOPLEFT", 0, -14)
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
    Theme.outline(drawer, colors.frame)
    drawer.item = drawerItem(drawer)
    drawer.worn = drawerItem(drawer, L.dungeonLootWorn)
    drawer.divider = Theme.line(drawer.worn, "LEFT", colors.divider, 1, "ARTWORK", -12)
    drawer.close = Theme.iconButton(drawer, "close", L.upgradeDetailClose, 26, function()
        self:select(nil)
    end)
    drawer.close:SetPoint("TOPRIGHT", -8, -8)
    drawer.compare = Theme.actionButton(drawer, "secondary", L.dungeonLootCompare, 164, function()
        if self.selected then
            self.go.upgrade(self.selected.id)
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

function View:searching()
    return self.picking == true and #addon.NameCatalog.key(self.query) >= shortestSearch
end

--- Shows the list of dungeons.
function View:openList()
    self.picking, self.selected = true, nil
    local rows = {}
    local snapshot = self.core.activities and self.core.activities:snapshot()
    self.advised = {}
    for _, row in ipairs(snapshot and snapshot.dungeons or {}) do
        if row.dungeonKey and not self.advised[row.dungeonKey] then
            self.advised[row.dungeonKey] = row
            rows[#rows + 1] = row.dungeonKey
        end
    end
    self.snapshot, self.queueOwner = snapshot, nil
    self.picker:show(self.upgrades:level(), rows)
    self:layoutPage()
    self:rebuild()
    self:changed()
end

-- The path in the bar follows what is on screen.
function View:changed()
    if self.onTab then
        self.onTab()
    end
end

--- Opens the loot of a dungeon, on a source and an item when they are given.
function View:open(key, group, item)
    local journal = Catalogue.lootGroups(key)
    if not journal then
        return
    end
    self.key, self.source = key, group or journal.groups[1]
    Catalogue.chosen = key
    Portrait.stock(self.core, key)
    self.picking, self.selected = nil, nil
    self.picker.pane:Hide()
    self:layoutPage()
    self:rebuild(true)
    if item then
        self:select(item)
    end
    self:changed()
end

function View:chooseSource(group)
    self.source, self.selected = group, nil
    self:rebuild(true)
    self:changed()
end

function View:neighbour(step)
    local groups = Catalogue.lootGroups(self.key).groups
    for index, group in ipairs(groups) do
        if group == self.source then
            return groups[(index + step - 1) % #groups + 1]
        end
    end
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

-- The first search asks the client for the name of every item, once: those it
-- does not know yet wait here for learnNames.
function View:startNames()
    if self.unread then
        return
    end
    self.unread, self.nextName, self.nameCount, self.namesRead = {}, 1, 0, 0
    local seen = {}
    for _, entry in ipairs(Catalogue.journal()) do
        for _, id in ipairs(Catalogue.lootGroups(entry.key).items) do
            if not seen[id] then
                seen[id], self.nameCount = true, self.nameCount + 1
                if self:itemName(id) then
                    self.namesRead = self.namesRead + 1
                else
                    self.unread[#self.unread + 1] = { id = id, tries = 0 }
                end
            end
        end
    end
end

-- Reads the next batch of the names that wait. True when one matches.
function View:learnNames()
    local queue = self.unread
    local query, found = addon.NameCatalog.key(self.query), false
    local api = self.core.platform.api.C_Item
    local last = math.min(#queue, self.nextName + namesPerRefresh - 1)
    for index = self.nextName, last do
        local row = queue[index]
        queue[index] = false
        if self:itemName(row.id) then
            self.namesRead = self.namesRead + 1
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
    return self.nextName <= #self.unread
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
    if not self.picking and not self.key then
        return
    end
    local platform, member = self.core.platform, self.upgrades:member()
    local options = {
        classID = member and member.classID,
        level = member and member.level,
        everyone = not self.mine,
        facts = function(id)
            return Catalogue.itemFacts(platform, id)
        end,
        nameKey = function(id)
            return self.nameKeys[id]
        end,
    }
    if self:searching() then
        self:startNames()
        self.sections, self.found = Model.search(self.query, self.key, options, resultLimit)
        self:showResults()
    elseif self.picking then
        return
    else
        self.sections = Model.sections(self.source, options)
    end
    if top then
        self.scroll:SetVerticalScroll(0)
    end
    self:layoutHead()
    self:layoutItems()
    self:layoutDrawer()
end

function View:showResults()
    local text
    if self:namesPending() then
        text = L.dungeonLootSearching:format(math.floor(self.namesRead / self.nameCount * 100))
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
    self.search:SetWidth(math.max(160, math.min(300, width - 380)))
    Theme.setText(self.search.placeholder, width >= 720 and L.dungeonLootSearch or L.dungeonLootSearchShort)
    self.picker:arrange(width, height)
    self:layoutPage()
    self:rebuild()
end

-- The list of dungeons, the results of its search or the loot of a source.
function View:layoutPage()
    if not self.width then
        return
    end
    local searching = self:searching()
    self.page:SetShown(not self.picking or searching)
    self.picker.scroll:SetShown(not searching)
    self.picker.filters:SetShown(not searching)
    self.picker.note:SetShown(self.picker.none == true and not searching)
    self.results:SetShown(searching)
    self.head.frame:SetShown(not self.picking)
    self.compact = self.width < 720
    local top = searching and Picker.top or Head.height
    self.loot:ClearAllPoints()
    self.loot:SetPoint("TOPLEFT", 0, -top)
    self.loot:SetPoint("BOTTOMRIGHT", 0, 0)
    self.lootWidth, self.listWidth = self.width, self.width - 26
    self.lootHeight = self.height - top
end

local function itemCount(count)
    return count == 1 and L.dungeonLootOneItem or L.dungeonLootItems:format(count)
end

function View:layoutHead()
    if self.picking or not self.width then
        return
    end
    local group, parts, bosses = self.source, {}, 0
    for _, other in ipairs(Catalogue.lootGroups(self.key).groups) do
        bosses = bosses + (other.index and 1 or 0)
    end
    if group.index then
        parts[1] = L.dungeonLootPosition:format(group.index, bosses)
    end
    if group.rare then
        parts[#parts + 1] = L.dungeonLootRare
    end
    local better = self.upgrades:count(group.items)
    parts[#parts + 1] = better == 0 and itemCount(#group.items)
        or better == 1 and L.dungeonLootOneBetter
        or L.dungeonLootBetter:format(better)
    self.head:setSource(self.core.platform, group, table.concat(parts, " · "))
    self.head:arrange(self.width, self.audience)
end

-- Positions of every section, boss and item; only the visible ones get a
-- widget.
function View:layoutItems()
    if not self.sections or not self.listWidth then
        return
    end
    local columns = self.listWidth >= 900 and 3 or self.listWidth >= 520 and 2 or 1
    local width = math.floor((self.listWidth - (columns - 1) * itemGap) / columns)
    local lines, y = {}, 2
    local function grid(rows, field, section)
        for position, value in ipairs(rows) do
            local column = (position - 1) % columns
            lines[#lines + 1] = {
                [field] = value,
                section = section,
                x = column * (width + itemGap),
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
            x = 0,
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
    self.scroll.content:SetSize(self.listWidth + 4, math.max(1, y))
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
    local bottom = self.selected and drawerHeight + 8 or 0
    self.list:ClearAllPoints()
    self.list:SetPoint("TOPLEFT", 0, 0)
    self.list:SetPoint("BOTTOMRIGHT", 0, bottom)
    self.listHeight = math.max(itemHeight, self.lootHeight - bottom - 2)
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
            self.go.loot(control.dungeon.key, item.group, item)
        else
            -- A second click on the chosen card closes its drawer.
            local chosen = self.selected ~= nil and self.selected.id == item.id
            self:select(not chosen and item or nil)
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
                self.go.dungeon(control.dungeon.key)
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
            self.go.loot(control.dungeon.key, control.group)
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
    local value = self.upgrades.values[item.id]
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
    local value = self.upgrades.values[id]
    if value then
        return value.comparisonResult
    end
    local service, member = self.core.upgrades, self.upgrades:member()
    if not service or not member then
        return nil, "upgradeNoEquipment"
    end
    local loadout = self.upgrades:currentBuilds(service, member)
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
    if not result then
        drawer.item:SetWidth(self.lootWidth - 58)
    end
    local value, x = self.upgrades.values[item.id], 14
    -- Without a result a small drawer spends the line on the reason.
    local compare = wearable
        and addon.pageAvailable("upgrades")
        and (result ~= nil or value ~= nil or self.drawerPending or not self.compact)
    drawer.compare:SetShown(compare and true or false)
    local gain, color
    if value then
        gain = addon.ComparisonPresentation.percent(value.percent)
            or value.delta and L.activityDetailGain:format(value.delta)
        gain = gain and (self.compact and gain or L.dungeonLootForYou:format(gain))
        local note = Loot.note(value, self.upgrades.builds and self.upgrades.builds.second ~= nil)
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
    if compare then
        drawer.gain:SetPoint("RIGHT", drawer.compare, "LEFT", -12, 0)
    else
        drawer.gain:SetPoint("BOTTOMRIGHT", -14, 16)
    end
    -- A long reason is cut inside the drawer, not drawn over the list.
    drawer.gain:SetWidth(math.max(1, self.lootWidth - (compare and drawer.compare:GetWidth() + 40 or 28)))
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

-- The equipment still to compare: the open dungeon, or the suited ones while
-- the list of dungeons shows how many upgrades each holds.
function View:queue()
    if not self.picking then
        return Catalogue.equipment(self.key) or {}
    end
    local suited = self.picker:suited()
    if self.queueOwner ~= suited then
        self.queueOwner, self.queueItems = suited, {}
        for _, entry in ipairs(suited) do
            -- The advice already compared its own.
            local row = self.advised[entry.key]
            for _, id in ipairs(not (row and row.loot) and Catalogue.equipment(entry.key) or {}) do
                self.queueItems[#self.queueItems + 1] = id
            end
        end
    end
    return self.queueItems
end

function View:refresh()
    self.requests = requestsPerRefresh
    local snapshot = self.core.activities and self.core.activities:snapshot()
    if not self.key and not self.picking or self.picking and snapshot ~= self.snapshot then
        self:openList()
    end
    self:arrange()
    Portrait.settle(self.core.platform)
    local member = self.upgrades:member()
    local identity = member and ("%s:%s"):format(tostring(member.classID), tostring(self.upgrades:level()))
    if self.identity ~= identity then
        self.identity = identity
        if self.picking then
            self:openList()
        end
        self:rebuild()
    end
    local measured = self.upgrades:measure(self:queue())
    if self.picking and not self:searching() then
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
        self:layoutHead()
        self:layoutDrawer()
        self:draw()
    elseif self.pending or self.drawerPending then
        self:layoutDrawer()
        self:draw()
    end
end
