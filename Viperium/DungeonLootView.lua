local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Model = addon.DungeonCatalogue, addon.DungeonLootModel
local Picker, Portrait, Head = addon.DungeonPickerView, addon.BossPortrait, addon.DungeonHead
-- Dungeon › Dungeon e Raid: the illustrated list with a search over all
-- their loot. For a dungeon, what each boss or other source drops; the
-- comparison with the worn item shows only for the item selected.
-- The list is in DungeonLootRows, the comparison in DungeonLootDrawer, the
-- search in DungeonLootSearch.
local View = {}
View.__index = View
addon.DungeonLootView = View

-- Item names requested per refresh (0.5 s), and the results a search lists.
local requestsPerRefresh, resultLimit = 20, 200
-- Over the list of a source: what is in it and for whom.
local barHeight = 38

local function itemCount(count)
    return count == 1 and L.dungeonLootOneItem or L.dungeonLootItems:format(count)
end

-- What the pieces of the page share: the drawer takes its space from the list.
View.ui = { itemCount = itemCount, drawerHeight = 114 }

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
        requests = requestsPerRefresh,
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

function View:buildLoot()
    self.loot = CreateFrame("Frame", nil, self.page)
    self.bar = CreateFrame("Frame", nil, self.page)
    self.bar:SetHeight(barHeight)
    self.bar:SetPoint("BOTTOMLEFT", self.loot, "TOPLEFT")
    self.bar:SetPoint("BOTTOMRIGHT", self.loot, "TOPRIGHT")
    self.summary = Theme.text(self.bar, "bar", colors.goldTitle)
    self.summary:SetPoint("LEFT")
    self.audience = Theme.segmented(self.bar, {
        { "mine", L.dungeonLootMine },
        { "all", L.dungeonLootEveryone },
    }, function(key)
        self.mine = key == "mine"
        self.audience.select(key)
        self:rebuild(true)
    end, 28)
    self.audience:SetPoint("RIGHT", -26, 0)
    self.audience.select("mine")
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

--- Opens the loot of a dungeon, on a source and an item (its entry or its ID)
--- when they are given.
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
    if type(item) == "number" then
        item = self:listed(item)
    end
    if item then
        self:select(item)
    end
    self:changed()
end

-- The entry of an item in the loot on screen.
function View:listed(id)
    for _, section in ipairs(self.sections) do
        for _, item in ipairs(section.rows) do
            if item.id == id then
                return item
            end
        end
    end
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

-- Asks the client for a name once; the refresh picks it up when it arrives.
function View:request(id)
    if not self.requested[id] and self.requests > 0 then
        self.requested[id], self.requests = true, self.requests - 1
        local api = self.core.platform.api.C_Item
        self.core.platform:read(api and api.RequestLoadItemDataByID, id)
    end
end

-- How much each piece of the source improves the player, once all of them are
-- compared: the list is ordered with these, and keeps its order while another
-- equipment is compared. Returns whether the order may be another one.
function View:readGains()
    local upgrades = self.upgrades
    if not upgrades:done(self:compared(self.source)) then
        return false
    end
    local gains, changed = {}, self.gains == nil
    for _, id in ipairs(self.source.items) do
        local value = upgrades.values[id]
        gains[id] = value and value.percent or nil
        changed = changed or gains[id] ~= self.gains[id]
    end
    self.gains, self.gainsOf = gains, self.source
    return changed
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
        contexts = function()
            return self.upgrades:contexts()
        end,
        gain = function(id)
            return not self:searching() and self.gains and self.gains[id] or nil
        end,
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
        self.builds = self.upgrades.builds
        if self.gainsOf ~= self.source then
            self.gains = nil
            self:readGains()
        end
        self.sections = Model.sections(self.source, options)
    end
    if top then
        self.scroll:SetVerticalScroll(0)
    end
    self:layoutHead()
    self:layoutItems()
    self:layoutDrawer()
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
    self.lootWidth, self.listWidth = self.width, self.width - 26
    self.bar:SetShown(not searching)
    self:placeLoot(searching and Picker.top or Head.height + barHeight)
end

function View:placeLoot(top)
    self.loot:ClearAllPoints()
    self.loot:SetPoint("TOPLEFT", 0, -top)
    self.loot:SetPoint("BOTTOMRIGHT", 0, 0)
    self.lootHeight = self.height - top
end

function View:layoutHead()
    if self.picking or not self.width then
        return
    end
    local better = self.upgrades:count(self.source.items)
    Theme.setText(
        self.summary,
        better == 0 and itemCount(#self.source.items)
            or better == 1 and L.dungeonLootOneBetter
            or L.dungeonLootBetter:format(better)
    )
    self.head:setSource(self.core.platform, self.key, self.source)
    self:placeLoot(self.head:arrange(self.width) + barHeight)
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

-- The equipment of a source: the rest is never compared.
function View:compared(source)
    if self.comparedOf ~= source then
        local equipment, list = {}, {}
        for _, id in ipairs(Catalogue.equipment(self.key) or {}) do
            equipment[id] = true
        end
        for _, id in ipairs(source.items) do
            list[#list + 1] = equipment[id] and id or nil
        end
        self.comparedOf, self.comparedItems = source, list
    end
    return self.comparedItems
end

-- The equipment still to compare: the open source and then its dungeon, or the
-- suited ones while the list of dungeons shows how many upgrades each holds.
function View:queue()
    if not self.picking then
        local source = self.source and self:compared(self.source) or {}
        return not self.upgrades:done(source) and source or Catalogue.equipment(self.key) or {}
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
    if not self:searching() and self.builds ~= self.upgrades.builds then
        -- Which lighter armor is the character's own follows its builds.
        self:rebuild()
    elseif not self:searching() and not self.loot:IsMouseOver() and self:readGains() then
        -- Never under the pointer: the rows would change place while read.
        self:rebuild()
    elseif measured then
        self:layoutHead()
        self:layoutDrawer()
        self:draw()
    elseif self.pending or self.drawerPending then
        self:layoutDrawer()
        self:draw()
    end
end
