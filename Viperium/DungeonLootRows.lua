local _, addon = ...
-- The list of the loot page: the sections with their items, the bosses and the
-- dungeons found by a search, and the item chosen. Only what is in sight has a
-- widget.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Loot, Portrait = addon.DungeonCatalogue, addon.DungeonLoot, addon.BossPortrait
local View = addon.DungeonLootView
local ui = View.ui

local itemHeight, itemGap, sectionHeight = 52, 8, 28
local softStyle, gainStyle = Theme.chipStyles.gold, Theme.chipStyles.green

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
    local bottom = self.selected and ui.drawerHeight + 8 or 0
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
                Theme.setText(row.sub, ui.itemCount(#line.group.items))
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

function View:drawItem(row, line)
    local item = line.item
    row.item, row.dungeon = item, line.section.dungeon
    Widgets.setItem(row, item.id)
    row.iconBack:SetColorTexture(unpack(self:showName(row.name, item.id)))
    Theme.setText(row.sub, View.detail(item, line.section.dungeon ~= nil))
    local value = self.upgrades.values[item.id]
    row.gain:SetShown(value and true or false)
    if value then
        local style = Loot.soft(value) and softStyle or gainStyle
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
