local _, addon = ...
-- Ricette: the list of each tab, searched, sorted and, for the missing recipes,
-- grouped by the rank of the profession.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Catalog, Sources = addon.NameCatalog, addon.RecipeSources
local colors, sizes = Theme.colors, Theme.sizes
local moment = addon.CalendarWords.shortMoment
local View = addon.RecipeExchangeView
local ui = View.ui
local nameOf, states = ui.nameOf, ui.states

local maxRows = 14
local skillWidth, whereWidth = 64, 200

-- Profession ranks: the highest skill a recipe of each group asks for.
local tierCaps = { 75, 150, 225, 300 }

local function tierOf(skill)
    if not skill then
        return #tierCaps
    end
    for tier, cap in ipairs(tierCaps) do
        if skill <= cap then
            return tier
        end
    end
    return #tierCaps
end

-- The captions of the columns: a click on one sorts the list by it, a second
-- click the other way round.
local function buildHeader(self, list)
    local header = Theme.tableHeader(list)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    local function sortable(field, caption, width)
        local control = Theme.sortCaption(header, caption, function()
            local sort = self.sort
            if sort.field == field then
                sort.descending = not sort.descending
            else
                self.sort = { field = field, descending = false }
            end
            self.page = 1
            self:refresh()
        end)
        if width then
            control:SetWidth(width)
        end
        return control
    end
    -- The action column fits the widest caption its buttons can show.
    -- Measured on a real row button, whose font is larger than a cell's.
    local probe = Theme.actionButton(header, "secondary", "", 96, nil, 28)
    local actionWidth = 96
    for _, caption in ipairs({ L.recipeCreateWish, L.recipeAskIt, L.recipeCancel }) do
        Theme.setText(probe.label, caption)
        actionWidth = math.max(actionWidth, math.ceil(Theme.textWidth(probe.label, 8)) + 32)
    end
    probe:Hide()
    self.actionWidth = actionWidth
    local action = Theme.text(header, "label", colors.muted)
    action:SetText(L.recipeColumnAction)
    action:SetWidth(actionWidth)
    self.columns = {
        name = sortable("name", L.recipeColumnRecipe),
        skill = sortable("skill", L.recipeColumnSkill, skillWidth),
        where = sortable("where", L.recipeColumnWhere, whereWidth),
        action = action,
    }
    self.columns.name:SetPoint("LEFT", 12, 0)
    self.columns.action:SetPoint("RIGHT", -12, 0)
    self.columns.where:SetPoint("RIGHT", self.columns.action, "LEFT", -8, 0)
    self.columns.skill:SetPoint("RIGHT", self.columns.where, "LEFT", -8, 0)
    self.header = header
end

local function buildRow(self, index)
    local header = self.header
    local function pick()
        local entry = self.visible[index]
        if entry and entry.tier then
            self:toggleTier(entry.tier)
        elseif entry then
            self:open(entry.recipe.item, entry.owner, entry.row, self.mode == "missing")
        end
    end
    local row = Theme.tableRow(self.list, pick)
    row:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -(index - 1) * sizes.row)
    row:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -(index - 1) * sizes.row)
    row.slot = Theme.itemSlot(row, 22)
    row.slot:SetPoint("LEFT", 10, 0)
    -- Rank group rows: an arrow instead of the item.
    row.chevron = Theme.icon(row, "down", 14, colors.gold)
    row.chevron:SetPoint("LEFT", 14, 0)
    row.chevron:Hide()
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("LEFT", 40, 0)
    row.name:SetWordWrap(false)
    row.action = Theme.actionButton(row, "secondary", "", self.actionWidth, function()
        self:act(self.visible[index])
    end, 28)
    row.action:SetPoint("RIGHT", -12, 0)
    row.where = Theme.text(row, "meta", colors.secondary)
    row.where:SetWidth(whereWidth)
    row.where:SetPoint("RIGHT", -(self.actionWidth + 20), 0)
    -- The zone goes to a second line where the column is narrow.
    row.where:SetWordWrap(true)
    if row.where.SetMaxLines then
        row.where:SetMaxLines(2)
    end
    row.skill = Theme.text(row, "body", colors.text)
    row.skill:SetWidth(skillWidth)
    row.skill:SetPoint("RIGHT", row.where, "LEFT", -8, 0)
    row.name:SetPoint("RIGHT", row.skill, "LEFT", -8, 0)
    row:SetFontString(row.name)
    return row
end

local function buildPager(self, pane)
    self.next = Theme.iconButton(pane, "right", L.membersNext, 26, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.next:SetPoint("BOTTOMRIGHT")
    self.pageLabel = Theme.text(pane, "meta", colors.muted)
    self.pageLabel:SetPoint("RIGHT", self.next, "LEFT", -8, 0)
    self.previous = Theme.iconButton(pane, "left", L.membersPrevious, 26, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.previous:SetPoint("RIGHT", self.pageLabel, "LEFT", -8, 0)
end

function View:buildTable(pane)
    local list = Theme.area(pane)
    list:SetPoint("TOPLEFT", 0, -48)
    self.list = list
    buildHeader(self, list)
    for index = 1, maxRows do
        self.rows[index] = buildRow(self, index)
    end
    self.body = addon.PageParts.notice(list, "crafting", sizes.tableHeader)
    self.loading = addon.LoadingView.new(list)
    self.loading.pane:SetPoint("TOPLEFT", self.header, "BOTTOMLEFT", 12, -12)
    self.loading.pane:SetPoint("TOPRIGHT", self.header, "BOTTOMRIGHT", -12, -12)
    self.loading.pane:SetHeight(108)
    buildPager(self, pane)
end

-- A narrow page gives up "Dove trovarla" first, then the skill.
function View:layoutColumns(width)
    local narrow = width < 560
    self.columns.where:SetShown(not narrow)
    self.columns.skill:SetShown(width >= 480)
    for _, row in ipairs(self.rows) do
        row.where:SetShown(not narrow)
        row.skill:SetShown(width >= 480)
        row.skill:ClearAllPoints()
        if narrow then
            row.skill:SetPoint("RIGHT", -(self.actionWidth + 20), 0)
        else
            row.skill:SetPoint("RIGHT", row.where, "LEFT", -8, 0)
        end
    end
    self.columns.skill:ClearAllPoints()
    if narrow then
        self.columns.skill:SetPoint("RIGHT", self.columns.action, "LEFT", -8, 0)
    else
        self.columns.skill:SetPoint("RIGHT", self.columns.where, "LEFT", -8, 0)
    end
end

-- "Dove trovarla" takes up to two fifths of what the fixed columns leave,
-- so the recipe names keep room when the detail card narrows the list.
function View:fitColumns(listWidth)
    local free = listWidth - 24 - 40 - skillWidth - self.actionWidth - 24
    local width = math.floor(math.max(120, math.min(whereWidth, free * 0.4)))
    if width == self.whereWidth then
        return
    end
    self.whereWidth = width
    self.columns.where:SetWidth(width)
    for _, row in ipairs(self.rows) do
        row.where:SetWidth(width)
    end
end

function View:missing(at)
    self.professions = self.recipes.checklist:professions(at)
    self.skill = self.professions[1]
    for _, skill in ipairs(self.professions) do
        if skill.id == self.profession then
            self.skill = skill
            break
        end
    end
    self.profession = self.skill and self.skill.id
    return self.recipes.checklist:rows(self.skill, at)
end

-- Where the recipe is: text and tone for the "Dove trovarla" column.
local function whereText(entry, missing, core)
    if missing then
        if entry.location then
            return L[entry.location], colors.secondary
        elseif entry.offer then
            return L.recipeHasOffer:format(Widgets.display(entry.offer.name or L.none)), colors.mint
        elseif entry.wish then
            return L.recipeYouWant, Theme.chipStyles.gold[3]
        end
        local source = Sources.brief(Sources.of(entry.recipe, core))
        if source then
            return source, colors.secondary
        end
        return L.recipeNoOffer, Theme.hex("#F2A08F")
    end
    if entry.row then
        local status = entry.active and states.open
            or entry.row.state == "open" and "recipeExpired"
            or states[entry.row.state]
        return L.recipeWhereRow:format(Widgets.display(entry.name or L.none), L[status]), colors.secondary
    elseif entry.places then
        -- Bank and inbox are as the last visit left them: their date says so.
        local parts = {}
        for _, place in ipairs(entry.places) do
            if place.place == "bags" then
                parts[#parts + 1] = entry.acquired and L.recipeRecent or L.recipeOwnedBags
            else
                local when = place.at and moment(place.at, core.platform:serverTime()) or L.none
                parts[#parts + 1] = (place.place == "bank" and L.recipeOwnedBank or L.recipeOwnedMail):format(
                    when
                )
            end
        end
        return table.concat(parts, ", "), entry.acquired and colors.mint or colors.secondary
    elseif entry.acquired then
        return L.recipeRecent, colors.mint
    end
    return "", colors.secondary
end

ui.whereText = whereText

-- Sorts a copy of entries by the chosen column; ties keep name, then item.
local function sorted(entries, sort, missing, core)
    local keys, rows = {}, {}
    for index, entry in ipairs(entries) do
        rows[index] = entry
        local recipe = entry.recipe
        keys[entry] = {
            name = Catalog.key(addon.GameNames.item(recipe.name) or ""),
            skill = recipe.rank or 0,
            where = sort.field == "where" and Catalog.key((whereText(entry, missing, core))) or "",
            item = recipe.item or 0,
        }
    end
    local field, descending = sort.field, sort.descending
    table.sort(rows, function(a, b)
        local left, right = keys[a], keys[b]
        if left[field] ~= right[field] then
            if descending then
                return left[field] > right[field]
            end
            return left[field] < right[field]
        elseif left.name ~= right.name then
            return left.name < right.name
        end
        return left.item < right.item
    end)
    return rows
end

function View:toggleTier(tier)
    local open = self.expanded[self.profession or 0] or {}
    self.expanded[self.profession or 0] = open
    open[tier] = not self:tierOpen(tier)
    self:refresh()
end

-- The group of the character's own rank starts open, the others closed.
-- With nothing missing there, the next group up opens instead.
function View:tierOpen(tier)
    local open = self.expanded[self.profession or 0]
    if open and open[tier] ~= nil then
        return open[tier]
    end
    return tier == self.defaultTier
end

-- The missing recipes under one row per profession rank. A search opens
-- every group with a match.
function View:grouped(entries, searching)
    local byTier = {}
    for _, entry in ipairs(entries) do
        local tier = tierOf(entry.recipe.rank)
        byTier[tier] = byTier[tier] or {}
        table.insert(byTier[tier], entry)
    end
    local skill = self.skill
    local own = skill and tierOf(skill.maximum or skill.rank) or 1
    self.defaultTier = nil
    for tier = own, #tierCaps do
        if byTier[tier] then
            self.defaultTier = tier
            break
        end
    end
    local rows = {}
    for tier = 1, #tierCaps do
        local members = byTier[tier]
        if members then
            local open = searching or self:tierOpen(tier)
            rows[#rows + 1] = { tier = tier, count = #members, open = open }
            if open then
                for _, entry in ipairs(members) do
                    rows[#rows + 1] = entry
                end
            end
        end
    end
    return rows
end

-- The entries with the text of the search in their name, in the order of the
-- column clicked. Made again only when one of these changes.
function View:arranged(entries, query, missing)
    local sort, cache = self.sort, self.filtered
    if
        cache
        and cache.source == entries
        and cache.query == query
        and cache.sort == sort
        and cache.descending == sort.descending
    then
        return cache.rows
    end
    local found = entries
    if query ~= "" then
        found = {}
        for _, entry in ipairs(entries) do
            local name = entry.recipe.name
            if addon.GameNames.searchKey(addon.GameNames.item(name), name):find(query, 1, true) then
                found[#found + 1] = entry
            end
        end
    end
    self.filtered = {
        source = entries,
        query = query,
        sort = sort,
        descending = sort.descending,
        rows = sorted(found, sort, missing, self.core),
    }
    return self.filtered.rows
end

local function showOrder(self)
    local sort = self.sort
    for field, control in pairs(self.columns) do
        if control.arrow then
            Theme.setSortCaption(
                control,
                sort.field == field and (sort.descending and "desc" or "asc") or nil
            )
        end
    end
end

-- What an empty list says.
local function emptyText(query, status)
    if query ~= "" and (not status or status == "recipeEmpty") then
        return L.recipeSearchEmpty
    end
    return status and L[status] or ""
end

local function drawRows(self, shown, missing)
    self.visible = {}
    local selected = self.selection and self.selection.item
    for index, row in ipairs(self.rows) do
        local entry = index <= self.capacity and shown[(self.page - 1) * self.capacity + index]
        row:SetShown(not not entry)
        if entry then
            self.visible[index] = entry
            if entry.tier then
                View.fillTier(row, entry)
            else
                View.fillRecipe(row, entry, missing, self.core)
            end
            Theme.stripeRow(row, index)
            Theme.selectRow(row, selected ~= nil and not entry.tier and entry.recipe.item == selected)
        end
    end
end

-- The missing checklist keeps its status line even with rows; the owned list
-- says that bank and inbox are as the last visit left them.
local function noteOf(mode, entries, status)
    if mode == "missing" then
        return status and #entries > 0 and L[status] or nil
    elseif mode == "bags" then
        for _, entry in ipairs(entries) do
            for _, place in ipairs(entry.places or {}) do
                if place.place ~= "bags" then
                    return L.recipeOwnedNote
                end
            end
        end
    end
end

local function drawPager(self, pages)
    for _, widget in ipairs({ self.previous, self.next, self.pageLabel }) do
        widget:SetShown(pages > 1)
    end
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    Theme.setText(self.pageLabel, ("%d / %d"):format(self.page, pages))
end

function View:refreshList(at)
    local missing = self.mode == "missing"
    local entries, status, initial
    if missing then
        entries, status, initial = self:missing(at)
    else
        entries, status = self.recipes:find(self.mode), "recipeEmpty"
    end
    self.loading:set(initial and L.recipeCatalogReading or nil)
    if initial then
        entries, status = {}, nil
    end
    local query = Catalog.key(self.search:GetText())
    entries = self:arranged(entries, query, missing)
    showOrder(self)
    local shown = missing and #entries > 0 and self:grouped(entries, query ~= "") or entries
    local pages = math.max(1, math.ceil(#shown / self.capacity))
    self.page = math.max(1, math.min(self.page, pages))
    self.body:say(#entries == 0 and not initial and emptyText(query, status) or nil)
    drawRows(self, shown, missing)
    self.listNote = noteOf(self.mode, entries, status)
    self.listStatus = missing and status or nil
    drawPager(self, pages)
end

function View:hideRows()
    for _, row in ipairs(self.rows) do
        row:Hide()
    end
    self.previous:Hide()
    self.next:Hide()
    self.pageLabel:Hide()
end

function View.fillTier(row, entry)
    local tier = entry.tier
    local caption = L.recipeTierGroup:format(
        L.recipeTiers[tier],
        tier == 1 and 1 or tierCaps[tier - 1] + 1,
        tierCaps[tier]
    )
    row.slot:Hide()
    row.chevron:Show()
    -- The group caption runs over the empty skill column.
    row.name:SetPoint("RIGHT", row.where, "LEFT", -8, 0)
    -- Open groups point down, closed ones right.
    Theme.setIcon(row.chevron, entry.open and "down" or "right", colors.gold)
    row:SetText(caption)
    Theme.setText(row.name, caption)
    row.name:SetTextColor(unpack(colors.goldTitle))
    Theme.setText(row.skill, "")
    Theme.setText(
        row.where,
        entry.count == 1 and L.recipeTierCountOne or L.recipeTierCount:format(entry.count)
    )
    row.where:SetTextColor(unpack(colors.muted))
    row.action:Hide()
end

function View.fillRecipe(row, entry, missing, core)
    row.slot:Show()
    row.chevron:Hide()
    row.name:SetPoint("RIGHT", row.skill, "LEFT", -8, 0)
    local color = Theme.setItemSlot(row.slot, entry.recipe.item)
    local recipe = entry.recipe
    row:SetText(nameOf(recipe))
    Theme.fitText(row.name, nameOf(recipe), "body")
    row.name:SetTextColor(unpack(color))
    Theme.setText(row.skill, recipe.rank and tostring(recipe.rank) or "")
    local where, tone = whereText(entry, missing, core)
    Theme.setText(row.where, where)
    row.where:SetTextColor(unpack(tone))
    local action, primary
    if missing then
        if not entry.location and entry.offer then
            action, primary = L.recipeAskIt, true
        elseif entry.wish then
            action = L.recipeCancel
        elseif not entry.location and entry.recipe.transferable ~= false then
            action = L.recipeCreateWish
        end
    end
    row.action:SetShown(action ~= nil)
    if action then
        row.action:SetText(action)
        Theme.setText(row.action.label, action)
        Theme.styleButton(row.action, primary and "primary" or "secondary")
    end
end
