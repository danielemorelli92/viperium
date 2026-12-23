local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Model, Picker = addon.DungeonCatalogue, addon.DungeonLootModel, addon.NamePicker
-- Avventure › Bottini: the loot of a dungeon by boss in encounter order, with
-- filters by class, slot and name and the upgrades for the character.
local View = {}
View.__index = View
addon.DungeonLootView = View

local fieldHeight, gap = 34, 8
local sourceHeight, headerHeight, rowHeight = 28, 30, 42
-- Work per refresh (0.5 s): items compared, item names requested and how
-- often an item the client cannot load is tried again.
local measuresPerRefresh, requestsPerRefresh, maximumTries = 12, 20, 20
-- A search of this length covers every dungeon. The names of the whole
-- catalogue are read a batch per refresh, each at most this many times.
local wideSearch, namesPerRefresh, nameTries, elsewhereLimit = 3, 100, 6, 200
local budget = 4 -- milliseconds

local function groupName(group)
    return Widgets.display(Catalogue.sourceName(group))
end

local function plain(control)
    control:SetHeight(fieldHeight)
    return control
end

local function scrollFrame(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 1, -1)
    scroll:SetPoint("BOTTOMRIGHT", -21, 1)
    scroll.content = CreateFrame("Frame", nil, scroll)
    scroll.content:SetSize(1, 1)
    scroll:SetScrollChild(scroll.content)
    return scroll
end

function View.new(core, frame, heading, openUpgrade)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({
        core = core,
        pane = pane,
        openUpgrade = openUpgrade,
        mine = true,
        query = "",
        names = {},
        nameKeys = {},
        requested = {},
        sourceRows = {},
        itemRows = {},
        headers = {},
        lines = {},
    }, View)
    -- A picture of the dungeon behind the filters.
    self.cover = addon.Art.banner(pane, core.platform, Theme.hex("#141B18"), true, 0.35)
    self.cover:SetPoint("TOPLEFT", -8, 8)
    self.cover:SetPoint("TOPRIGHT", 8, 8)
    self.cover:SetHeight(2 * fieldHeight + gap + 16)
    self.cover:SetFrameLevel(pane:GetFrameLevel() or 1)
    self.dungeon = plain(Picker.dropdown(pane, L.dungeonLootChoose, 280, 0, 0, function(_, menu)
        self:dungeonMenu(menu)
    end))
    self.search = Theme.textField(pane, 200, L.dungeonLootSearch, 80)
    self.search:HookScript("OnTextChanged", function(box)
        local query = addon.trim(box:GetText() or "")
        if query ~= self.query then
            self.query = query
            -- A search looks in every source.
            self.group = nil
            self:rebuild(true)
        end
    end)
    self.audience = Theme.segmented(pane, {
        { "mine", L.dungeonLootMine },
        { "all", L.dungeonLootEveryone },
    }, function(key)
        self.mine = key == "mine"
        self.audience.select(key)
        self:rebuild(true)
    end, fieldHeight)
    self.audience.select("mine")
    self.slotFilter = plain(Picker.dropdown(pane, L.dungeonLootAllSlots, 150, 0, 0, function(_, menu)
        self:slotMenu(menu)
    end))
    self.meta = Theme.text(pane, "meta", colors.muted)
    self.meta:SetWordWrap(false)

    local sources = Theme.plate(pane)
    self.sources = sources
    self.sourceScroll = scrollFrame(sources)
    self.list = CreateFrame("Frame", nil, pane)
    self.scroll = scrollFrame(self.list)
    self.scroll:HookScript("OnVerticalScroll", function()
        self:draw()
    end)
    self.empty = Theme.text(self.list, "body", colors.muted)
    self.empty:SetPoint("TOPLEFT", 8, -10)
    self.empty:SetPoint("TOPRIGHT", -8, -10)
    self.empty:SetWordWrap(true)
    pane:HookScript("OnSizeChanged", function(_, width, height)
        self:arrange(width, height)
    end)
    return self
end

function View:member()
    local roster = self.core.roster
    return roster and roster.members and roster.members[self.core.character]
end

function View:dungeonMenu(menu)
    if menu.SetScrollMode then
        menu:SetScrollMode(420)
    end
    local member = self:member()
    local level = member and member.level or 1
    local sections = { {}, {}, {} }
    for _, entry in ipairs(Catalogue.journal()) do
        local suited = entry.low > 0 and level >= entry.low - 2 and level <= entry.high + 2
        local section = sections[entry.raid and 3 or suited and 1 or 2]
        section[#section + 1] = entry
    end
    for index, section in ipairs(sections) do
        if #section > 0 then
            menu:CreateTitle(L.dungeonLootSections[index])
            for _, entry in ipairs(section) do
                local caption = Catalogue.name(self.core.platform, entry.key)
                if entry.low > 0 and not entry.raid then
                    caption = L.dungeonLootMenuRow:format(caption, View.levels(entry))
                end
                menu:CreateRadio(Widgets.display(caption), function()
                    return self.key == entry.key
                end, function()
                    self:open(entry.key)
                end)
            end
        end
    end
end

function View:slotMenu(menu)
    local function add(slot, caption)
        menu:CreateRadio(caption, function()
            return self.slot == slot
        end, function()
            self.slot = slot
            Picker.caption(self.slotFilter, caption)
            self:rebuild(true)
        end)
    end
    if menu.SetScrollMode then
        menu:SetScrollMode(420)
    end
    add(nil, L.dungeonLootAllSlots)
    for _, slot in ipairs(Model.slots) do
        add(slot, L.dungeonLootSlots[slot])
    end
end

function View.levels(entry)
    return entry.low == entry.high and tostring(entry.low) or ("%d-%d"):format(entry.low, entry.high)
end

function View:open(key)
    if not Catalogue.lootGroups(key) then
        return
    end
    self.key, self.group = key, nil
    for _, entry in ipairs(Catalogue.journal()) do
        if entry.key == key then
            self.entry = entry
        end
    end
    local entry, platform = self.entry, self.core.platform
    self.cover:set(addon.Art.dungeonSubject(key))
    Picker.caption(self.dungeon, Widgets.display(Catalogue.name(platform, key)))
    local parts = {}
    if entry.raid then
        parts[#parts + 1] = L.dungeonLootRaid
    end
    if entry.low > 0 then
        parts[#parts + 1] = L.dungeonLootLevels:format(View.levels(entry))
    end
    local zone = entry.zone and addon.NameCatalog.zoneName(platform, entry.zone)
    if zone then
        parts[#parts + 1] = Widgets.display(zone)
    end
    local bosses = 0
    for _, group in ipairs(Catalogue.lootGroups(key).groups) do
        bosses = bosses + (group.index and 1 or 0)
    end
    if bosses > 0 then
        parts[#parts + 1] = L.dungeonLootBosses:format(bosses)
    end
    self.summary = table.concat(parts, " · ")
    self.cursor = 1
    self.sourceScroll:SetVerticalScroll(0)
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

function View:searchesAll()
    return not self.group and #addon.NameCatalog.key(self.query) >= wideSearch
end

-- Reads the next batch of names for the wide search. True when one of the
-- new names matches.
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

function View:showMeta()
    local text = self.summary or ""
    if self:searchesAll() and self:namesPending() then
        local share = self.unread and math.floor(self.readNames / self.nameCount * 100) or 0
        text = L.dungeonLootSearching:format(share)
    end
    if self.metaText ~= text then
        self.metaText = text
        Theme.setText(self.meta, text)
    end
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
    self.waiting = {}
    local options = {
        group = self.group,
        classID = self.mine and member and member.classID or nil,
        level = member and member.level,
        slot = self.slot,
        query = self.query,
        facts = function(id)
            return Catalogue.itemFacts(platform, id)
        end,
        nameKey = function(id)
            if not self:itemName(id) then
                self.waiting[#self.waiting + 1] = id
            end
            return self.nameKeys[id]
        end,
    }
    self.sections, self.loading = Model.sections(self.key, options)
    if self:searchesAll() then
        options.nameKey = function(id)
            return self.nameKeys[id]
        end
        for _, section in ipairs(Model.elsewhere(self.key, options, elsewhereLimit)) do
            self.sections[#self.sections + 1] = section
        end
        self.loading = self.loading or self:namesPending()
    end
    self:showMeta()
    if top then
        self.scroll:SetVerticalScroll(0)
    end
    self:layoutSources()
    self:layoutItems()
end

function View:arrange(width, height)
    width, height = width or self.pane:GetWidth() or 0, height or self.pane:GetHeight() or 0
    if width <= 0 or (self.width == width and self.height == height) then
        return
    end
    self.width, self.height = width, height
    local wide = width >= 620
    local dungeonWidth = math.floor(math.min(320, width * 0.52))
    self.dungeon:SetWidth(dungeonWidth)
    self.search:ClearAllPoints()
    self.search:SetPoint("TOPLEFT", dungeonWidth + gap, 0)
    self.search:SetPoint("TOPRIGHT", 0, 0)
    local second = -fieldHeight - gap
    self.audience:ClearAllPoints()
    self.audience:SetPoint("TOPLEFT", 0, second)
    local audience = self.audience:GetWidth() or 0
    self.slotFilter:ClearAllPoints()
    self.slotFilter:SetPoint("TOPLEFT", audience + gap, second)
    self.slotFilter:SetWidth(wide and 170 or math.max(120, math.min(170, width - audience - gap)))
    self.meta:ClearAllPoints()
    local top = second - fieldHeight - gap
    if wide then
        self.meta:SetPoint("LEFT", self.slotFilter, "RIGHT", 14, 0)
        self.meta:SetPoint("RIGHT", self.pane, "TOPRIGHT", 0, second - fieldHeight / 2)
        self.meta:SetJustifyH("RIGHT")
    else
        self.meta:SetPoint("TOPLEFT", 2, top)
        self.meta:SetPoint("TOPRIGHT", 0, top)
        self.meta:SetJustifyH("LEFT")
        top = top - 14 - gap
    end
    self.sourceWidth = wide and 232 or 176
    self.sources:ClearAllPoints()
    self.sources:SetPoint("TOPLEFT", 0, top)
    self.sources:SetPoint("BOTTOMLEFT", 0, 0)
    self.sources:SetWidth(self.sourceWidth)
    self.list:ClearAllPoints()
    self.list:SetPoint("TOPLEFT", self.sourceWidth + gap, top)
    self.list:SetPoint("BOTTOMRIGHT", 0, 0)
    self.listWidth = width - self.sourceWidth - gap - 22
    self.listHeight = math.max(rowHeight, height + top - 2)
    self:layoutSources()
    self:layoutItems()
end

local function sourceRow(self, index)
    local row = self.sourceRows[index]
    if not row then
        row = Theme.tableRow(self.sourceScroll.content, function(control)
            if control.selectable then
                self.group = control.group
                self:rebuild(true)
            end
        end)
        row:SetHeight(sourceHeight)
        row.name = Theme.text(row, "meta", colors.text)
        row.name:SetWordWrap(false)
        row.name:SetJustifyH("LEFT")
        row.info = Theme.text(row, "chip", colors.muted)
        row.info:SetPoint("RIGHT", -6, 0)
        self.sourceRows[index] = row
    end
    return row
end

-- The upgrades found so far for the items a list shows.
function View:upgradeCount(items)
    local count = 0
    for _, id in ipairs(items) do
        count = count + (self.gains and self.gains[id] and 1 or 0)
    end
    return count
end

function View:layoutSources()
    if not self.key or not self.sourceWidth then
        return
    end
    local journal = Catalogue.lootGroups(self.key)
    local width, count, section = self.sourceWidth - 23, 0, nil
    local function add(caption, group, items, header)
        count = count + 1
        local row = sourceRow(self, count)
        row.group, row.selectable = group, not header
        row:EnableMouse(not header)
        row:SetWidth(width)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -(count - 1) * sourceHeight)
        Theme.markRow(row, not header and self.group == group)
        local upgrades = items and self:upgradeCount(items) or 0
        local info = upgrades > 0 and L.dungeonLootUpgrades:format(upgrades)
            or group and group.rare and L.dungeonLootRare
            or ""
        Theme.setText(row.info, info)
        row.info:SetTextColor(unpack(upgrades > 0 and colors.successText or colors.sky))
        row.name:ClearAllPoints()
        row.name:SetPoint("LEFT", header and 8 or 12, 0)
        row.name:SetPoint("RIGHT", row.info, "LEFT", -6, 0)
        Theme.font(row.name, header and "label" or "meta")
        local color = header and colors.mint or self.group == group and colors.selectedText or colors.text
        row.name:SetTextColor(unpack(color))
        Theme.setText(row.name, caption)
        row:Show()
    end
    add(L.dungeonLootEverything, nil, journal.items)
    for _, group in ipairs(journal.groups) do
        local kind = group.common and "common" or group.kind
        if kind ~= section and kind ~= "zone" then
            section = kind
            add(L.dungeonLootKinds[kind]:upper(), nil, nil, true)
        end
        add(groupName(group), group, group.items)
    end
    for index = count + 1, #self.sourceRows do
        self.sourceRows[index]:Hide()
    end
    self.sourceScroll.content:SetSize(width, count * sourceHeight)
end

-- Positions of every header and item; only the visible ones get a widget.
function View:layoutItems()
    if not self.sections or not self.listWidth then
        return
    end
    local columns = self.listWidth >= 560 and 2 or 1
    local lines, y = {}, 0
    for index, section in ipairs(self.sections) do
        local group = section.group
        -- The chosen source already names its own items.
        if section.recipes or not self.group then
            y = y + (index > 1 and gap or 0)
            local dungeon = section.dungeon
            local caption = section.recipes and L.dungeonLootRecipes:format(#section.rows)
                or dungeon and Widgets.display(Catalogue.name(self.core.platform, dungeon.key))
                or groupName(group)
            lines[#lines + 1] = {
                y = y,
                height = headerHeight,
                caption = caption,
                info = dungeon and L.dungeonLootOpen or group and group.rare and L.dungeonLootRare or "",
                dungeon = dungeon,
            }
            y = y + headerHeight
        end
        for position, item in ipairs(section.rows) do
            local column = (position - 1) % columns
            lines[#lines + 1] = {
                y = y,
                height = rowHeight,
                item = item,
                recipe = section.recipes,
                dungeon = section.dungeon,
                column = column,
            }
            if column == columns - 1 or position == #section.rows then
                y = y + rowHeight
            end
        end
    end
    self.lines, self.columns = lines, columns
    self.scroll.content:SetSize(self.listWidth, math.max(1, y))
    local range = math.max(0, y - self.listHeight)
    if (self.scroll:GetVerticalScroll() or 0) > range then
        self.scroll:SetVerticalScroll(range)
    end
    self.empty:SetShown(#lines == 0)
    if #lines == 0 then
        Theme.setText(self.empty, self.loading and L.activityLootSearchLoading or L.dungeonLootEmpty)
    end
    self:draw()
end

local function itemRow(self, index)
    local row = self.itemRows[index]
    if row then
        return row
    end
    row = Theme.tableRow(self.scroll.content, function(control)
        local item = control.item
        local info = self.core.platform.api.C_Item
        local _, link = self.core.platform:read(info and info.GetItemInfo, item.id)
        local modified = _G.IsModifiedClick
        if modified and modified() then
            if link and _G.HandleModifiedItemClick then
                _G.HandleModifiedItemClick(link)
            end
        elseif item.facts and item.facts.invType and addon.pageAvailable("upgrades") then
            self.openUpgrade(item.id)
        end
    end)
    row:SetHeight(rowHeight)
    Widgets.itemIcon(row, 30, 6)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetWordWrap(false)
    row.name:SetJustifyH("LEFT")
    row.sub = Theme.text(row, "meta", colors.muted)
    row.sub:SetPoint("TOPLEFT", 44, -23)
    row.sub:SetPoint("RIGHT", -8, 0)
    row.sub:SetWordWrap(false)
    row.sub:SetJustifyH("LEFT")
    row.gain = Theme.chip(row, "green", "")
    row.gain:SetPoint("TOPRIGHT", -8, -4)
    self.itemRows[index] = row
    return row
end

local function headerRow(self, index)
    local row = self.headers[index]
    if not row then
        row = CreateFrame("Button", nil, self.scroll.content)
        row:SetHeight(headerHeight)
        row:SetScript("OnClick", function(control)
            if control.dungeon then
                self:open(control.dungeon.key)
            end
        end)
        row.name = Theme.text(row, "panel", colors.goldTitle)
        row.name:SetPoint("BOTTOMLEFT", 6, 6)
        row.name:SetPoint("BOTTOMRIGHT", -60, 6)
        row.name:SetWordWrap(false)
        row.name:SetJustifyH("LEFT")
        row.info = Theme.text(row, "chip", colors.sky)
        row.info:SetPoint("BOTTOMRIGHT", -8, 7)
        Theme.divider(row, true)
        self.headers[index] = row
    end
    return row
end

-- "Testa · Piastre", or the profession and sources of a recipe.
function View:detail(line)
    local item = line.item
    local parts = {}
    local facts = item.facts
    -- Armor without a material and cloaks: the slot says it all.
    local generic = facts and facts.class == 4 and (facts.subclass == 0 or item.slot == "back")
    local subtype = facts and not generic and facts.subtype
    if item.slot == "recipes" then
        parts[1] = subtype or nil
    else
        parts[1] = item.slot ~= "other" and L.dungeonLootSlots[item.slot] or nil
        if subtype and subtype ~= parts[1] then
            parts[#parts + 1] = subtype
        end
    end
    if line.dungeon or (line.recipe and not self.group) then
        local key = line.dungeon and line.dungeon.key or self.key
        for _, group in ipairs(Catalogue.lootGroups(key).sources[item.id]) do
            parts[#parts + 1] = Catalogue.sourceName(group)
        end
    end
    return Widgets.display(table.concat(parts, " · "))
end

function View:draw()
    if not self.listWidth then
        return
    end
    self.requests = self.requests or requestsPerRefresh
    local from = self.scroll:GetVerticalScroll() or 0
    local to = from + self.listHeight
    local width = math.floor(self.listWidth / (self.columns or 1))
    local items, headers = 0, 0
    self.pending = nil
    for _, line in ipairs(self.lines) do
        if line.y + line.height > from and line.y < to then
            local row
            if line.item then
                items = items + 1
                row = itemRow(self, items)
                self:drawItem(row, line)
                row:SetWidth(width)
            else
                headers = headers + 1
                row = headerRow(self, headers)
                Theme.setText(row.name, line.caption)
                Theme.setText(row.info, line.info)
                row.dungeon = line.dungeon
                row:EnableMouse(line.dungeon ~= nil)
                row:SetWidth(self.listWidth)
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", (line.column or 0) * width, -line.y)
            row:Show()
        end
    end
    for index = items + 1, #self.itemRows do
        self.itemRows[index]:Hide()
    end
    for index = headers + 1, #self.headers do
        self.headers[index]:Hide()
    end
end

function View:drawItem(row, line)
    local item = line.item
    local id, name = item.id, self:itemName(item.id)
    if not name then
        self.pending = true
        self:request(id)
    end
    row.item = item
    Widgets.setItem(row, id)
    Theme.setText(row.name, Widgets.display(name or L.activityLootItemLoading))
    row.name:SetTextColor(unpack(name and Theme.qualityColor(Theme.itemQuality(id)) or colors.muted))
    Theme.setText(row.sub, self:detail(line))
    local gain = self.gains and self.gains[id]
    row.gain:SetShown(gain and true or false)
    if gain then
        Theme.setChip(row.gain, "green", gain)
    end
    row.name:ClearAllPoints()
    row.name:SetPoint("TOPLEFT", 44, -6)
    if gain then
        row.name:SetPoint("RIGHT", row.gain, "LEFT", -6, 0)
    else
        row.name:SetPoint("RIGHT", -8, 0)
    end
end

-- Compares a few items of the dungeon per refresh. Results last until the
-- character's equipment or statistics change.
function View:measure()
    local core = self.core
    local service, member = core.upgrades, self:member()
    if not service or not member or (core.profiles and core.profiles.equipmentComparisonPending) then
        return false
    end
    if
        self.service ~= service
        or self.revision ~= service.personalRevision
        or self.owner ~= core.character
        or self.level ~= member.level
    then
        self.service, self.revision = service, service.personalRevision
        self.owner, self.level = core.character, member.level
        self.gains, self.tries, self.loadout, self.cursor = {}, {}, nil, 1
    end
    local items = Catalogue.equipment(self.key)
    local changed, left = false, measuresPerRefresh
    local platform = core.platform
    local timer = platform.api.debugprofilestop
    local started = platform:read(timer)
    for _ = 1, #items do
        local id = items[self.cursor] or items[1]
        self.cursor = self.cursor % #items + 1
        if self.gains[id] == nil then
            self.loadout = self.loadout or service:loadout(member)
            if not self.loadout then
                return changed
            end
            local comparison, problem = service:measure(id, self.loadout)
            local tries = (self.tries[id] or 0) + 1
            self.tries[id] = tries
            if comparison and addon.Upgrade.isRecommendation(comparison) then
                self.gains[id], changed = addon.ComparisonPresentation.gain(comparison), true
            elseif problem ~= "upgradeLoading" or tries >= maximumTries then
                self.gains[id] = false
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
    local member = self:member()
    local identity = member and ("%s:%s"):format(tostring(member.classID), tostring(member.level))
    if self.identity ~= identity then
        self.identity = identity
        self:rebuild()
    end
    -- Names the search still misses: ask for a few, search again on arrival.
    local arrived = false
    for _, id in ipairs(self.waiting or {}) do
        if self:itemName(id) then
            arrived = true
        else
            self:request(id)
        end
    end
    if self:searchesAll() and self:namesPending() then
        arrived = self:learnNames() or arrived or not self:namesPending()
        self:showMeta()
    end
    local measured = self:measure()
    if arrived then
        self:rebuild()
    elseif measured then
        self:layoutSources()
        self:draw()
    elseif self.pending then
        self:draw()
    end
end
