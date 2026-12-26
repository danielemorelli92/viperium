local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Catalog, Sources = addon.RecipeExchangeModel, addon.NameCatalog, addon.RecipeSources
local colors, sizes = Theme.colors, Theme.sizes
local View = {}
View.__index = View
addon.RecipeExchangeView = View

local states = {
    open = "recipeOpen",
    cancelled = "recipeCancelled",
    learned = "recipeLearned",
    acquired = "recipeAcquired",
}
local tabs = {
    { "missing", "recipeMissing" },
    { "bags", "recipeBags" },
    { "W", "recipeWishes" },
    { "O", "recipeOffers" },
}
local durations = { 7, 14, 30, 60, 90, 0 }
local defaultDuration = 2
local maxRows, sideWidth = 14, 250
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

local function nameOf(recipe)
    return recipe.name and Widgets.display(addon.GameNames.item(recipe.name)) or L.pickerUnknownItem
end

function View.new(core, parent, heading, openProfile)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -sizes.padX, sizes.frame + sizes.padBottom)
    local self = setmetatable({
        core = core,
        recipes = core.recipes,
        pane = pane,
        mode = "missing",
        page = 1,
        rows = {},
        capacity = 6,
        expanded = {},
        -- Lowest skill first until a column caption is clicked.
        sort = { field = "skill", descending = false },
    }, View)
    self.dateText = function(at)
        return self:date(at)
    end
    if openProfile then
        -- The artisan profile button of the Artigianato tab strip.
        local profile = Theme.button(pane, L.craftMyProfile, 200, 34, openProfile, true)
        Theme.styleButton(profile, "secondary")
        profile.fill:SetColorTexture(unpack(Theme.hex("#241F12")))
        profile.label:SetTextColor(unpack(Theme.chipStyles.gold[3]))
        profile.icon = Theme.icon(profile, "members", 16, colors.gold)
        profile.icon:SetPoint("LEFT", 12, 0)
        profile.label:SetPoint("TOPLEFT", 32, 0)
        profile:SetWidth(math.ceil(Theme.textWidth(profile.label, 7)) + 52)
        profile:SetPoint("BOTTOMRIGHT", heading, "TOPRIGHT", 0, 5)
        self.profileButton = profile
    end
    self.modes = Theme.segmentedBar(pane, 34, function(mode)
        self.mode, self.page, self.selection, self.status = mode, 1, nil, nil
        self.search:SetText("")
        self:refresh()
    end)
    self.modes:SetPoint("TOPLEFT")
    local items = {}
    for index, entry in ipairs(tabs) do
        items[index] = { entry[1], L[entry[2]] }
    end
    self.modes:set(items)
    self.search = Theme.textField(pane, 180, L.recipeSearch, 80)
    self.search:SetPoint("TOPRIGHT")
    self.search:HookScript("OnTextChanged", function(_, userInput)
        if userInput then
            self.page, self.status = 1, nil
            self:refresh()
        end
    end)
    self.skills = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
    self.skills:SetPoint("RIGHT", self.search, "LEFT", -10, 0)
    self.skills:SetSize(170, 30)
    self.skills:SetupMenu(function(_, menu)
        for _, skill in ipairs(self.professions or {}) do
            menu:CreateRadio(Widgets.display(skill.name), function(id)
                return id == self.profession
            end, function(id)
                self.profession, self.page, self.status = id, 1, nil
                self:refresh()
            end, skill.id)
        end
    end)
    self.skills:SetDefaultText(L.recipeChooseProfession)
    self:buildTable(pane)
    self:buildSide(pane)
    self.statusText = Theme.text(pane, "meta", colors.goldTitle)
    self.statusText:SetPoint("BOTTOMLEFT", 0, 2)
    self.statusText:SetPoint("BOTTOMRIGHT", -140, 2)
    self.statusText:SetWordWrap(false)
    -- Ricette mancanti before any read of the profession window: one click
    -- opens it (the client needs the player's click), the read is saved and
    -- the window closes again.
    self.openSkill = Theme.actionButton(pane, "secondary", "", 120, function()
        self:openProfession()
    end, 22)
    self.openSkill:SetPoint("BOTTOMLEFT")
    self.openSkill:Hide()
    pane:HookScript("OnSizeChanged", function(_, width, height)
        if width > 0 and height > 0 then
            self:layout(width, height)
            self:refresh()
        end
    end)
    self:layout(pane:GetWidth() or 600, pane:GetHeight() or 400)
    return self
end

function View:buildTable(pane)
    local list = Theme.plate(pane)
    list:SetPoint("TOPLEFT", 0, -48)
    self.list = list
    local header = Theme.tableHeader(list)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    local function sortable(field, caption, width)
        local control = Theme.sortCaption(header, caption, function()
            local sort = self.sort
            if sort and sort.field == field then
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
    for index = 1, maxRows do
        local function pick()
            local entry = self.visible[index]
            if entry and entry.tier then
                self:toggleTier(entry.tier)
            elseif entry then
                self:open(entry.recipe.item, entry.owner, entry.row, self.mode == "missing")
            end
        end
        local row = Theme.tableRow(list, pick)
        row:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -(index - 1) * sizes.row)
        row:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -(index - 1) * sizes.row)
        row.slot = Theme.itemSlot(row, 22)
        row.slot:SetPoint("LEFT", 10, 0)
        row.slot:SetScript("OnClick", pick)
        -- Rank group rows: an arrow instead of the item.
        row.chevron = Theme.icon(row, "down", 14, colors.gold)
        row.chevron:SetPoint("LEFT", 14, 0)
        row.chevron:Hide()
        row.name = Theme.text(row, "body", colors.text)
        row.name:SetPoint("LEFT", 40, 0)
        row.name:SetWordWrap(false)
        row.action = Theme.actionButton(row, "secondary", "", actionWidth, function()
            self:act(self.visible[index])
        end, 28)
        row.action:SetPoint("RIGHT", -12, 0)
        row.where = Theme.text(row, "meta", colors.secondary)
        row.where:SetWidth(whereWidth)
        row.where:SetPoint("RIGHT", -(actionWidth + 20), 0)
        row.where:SetWordWrap(false)
        row.skill = Theme.text(row, "body", colors.text)
        row.skill:SetWidth(skillWidth)
        row.skill:SetPoint("RIGHT", row.where, "LEFT", -8, 0)
        row.name:SetPoint("RIGHT", row.skill, "LEFT", -8, 0)
        row:SetFontString(row.name)
        self.rows[index] = row
    end
    self.body = addon.PageParts.notice(list, "crafting", Theme.sizes.tableHeader)
    self.loading = addon.LoadingView.new(list)
    self.loading.pane:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 12, -12)
    self.loading.pane:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -12, -12)
    self.loading.pane:SetHeight(108)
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

function View:buildSide(pane)
    local side = Theme.panel(pane, "")
    side:SetPoint("TOPRIGHT", 0, -48)
    side:SetPoint("BOTTOMRIGHT", 0, 22)
    self.side = side
    local body = side.body
    self.back = Theme.link(body, L.recipeBackShort, function()
        self.selection, self.status = nil, nil
        self:refresh()
    end)
    self.back:SetPoint("TOPLEFT")
    self.detailItem = Theme.itemSlot(body, 36)
    self.detailItem:SetPoint("TOPLEFT", 0, -28)
    self.detailName = Theme.text(body, "body", colors.text)
    self.detailName:SetPoint("TOPLEFT", 46, -30)
    self.detailName:SetPoint("TOPRIGHT", 0, -30)
    self.detailName:SetWordWrap(false)
    self.detailMeta = Theme.text(body, "meta", colors.muted)
    self.detailMeta:SetPoint("TOPLEFT", 46, -48)
    self.detailMeta:SetPoint("TOPRIGHT", 0, -48)
    self.detailMeta:SetWordWrap(false)
    self.detailFacts = addon.Facts.new(body)
    local function action(kind, caption, onClick)
        local control = Theme.actionButton(body, kind, caption, 200, onClick, 32)
        control:SetPoint("LEFT")
        control:SetPoint("RIGHT")
        return control
    end
    self.contact = action("primary", L.recipeContact, function()
        self:whisper(self.contactOwner)
    end)
    self.request = action("secondary", L.recipeCreateWish, function()
        self:statusOf(self.recipes:publish("W", self.selection.item, durations[self.duration]))
    end)
    self.durationButton = action("secondary", "", function()
        self.duration = self.duration % #durations + 1
        self:refresh()
    end)
    self.offer = action("secondary", L.recipeCreateOffer, function()
        self:statusOf(self.recipes:publish("O", self.selection.item, 7))
    end)
    self.cancel = action("red", L.recipeCancel, function()
        self:statusOf(self.recipes:cancel(self.current))
    end)
    self.candidatePage = Theme.link(body, L.recipeMoreCandidates, function()
        self.candidateOffset = self.candidateOffset + 3
        self:refresh()
    end)
    self.sideButtons = { self.contact, self.request, self.durationButton, self.offer, self.cancel }
end

function View:layout(width, height)
    self.wide = width >= 700
    -- The profession and search controls drop to a second line when the
    -- mode switch leaves them no room.
    local stacked = (self.modes:GetWidth() or 450) + 10 + 170 + 10 + 180 > width
    local top = stacked and 88 or 48
    self.listTop = top
    self.skills:ClearAllPoints()
    self.search:ClearAllPoints()
    self.search:SetPoint("TOPRIGHT", 0, stacked and -42 or 0)
    if stacked then
        self.skills:SetPoint("TOPLEFT", 0, -44)
        self.search:SetPoint("TOPLEFT", self.skills, "TOPRIGHT", 10, 2)
    else
        self.search:SetWidth(180)
        self.skills:SetPoint("RIGHT", self.search, "LEFT", -10, 0)
    end
    self.list:SetPoint("TOPLEFT", 0, -top)
    self.side:SetPoint("TOPRIGHT", 0, -top)
    self.capacity =
        math.max(1, math.min(maxRows, math.floor((height - top - 22 - sizes.tableHeader - 2) / sizes.row)))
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

function View:statusOf(status)
    self.status = status
    self:refresh()
end

function View:whisper(owner)
    local core = self.core
    local member = core:verified() and owner and core.roster.members[owner]
    local chat = core.platform.api.ChatFrameUtil
    if member and chat then
        core.platform:read(chat.SendTell, member.target)
    end
end

function View:act(entry)
    if not entry or not self.core:verified() then
        return
    end
    if not entry.location and entry.offer then
        self:whisper(entry.offer.owner)
    elseif entry.wish then
        self:statusOf(self.recipes:cancel(entry.wish))
    elseif not entry.location and entry.recipe.transferable ~= false then
        self:statusOf(self.recipes:publish("W", entry.recipe.item, durations[defaultDuration]))
    end
end

function View:open(item, owner, row, fromChecklist)
    self.status = nil
    self.selection = {
        item = item,
        owner = owner,
        key = row and Model.key(row.kind, row.spell),
        fromChecklist = fromChecklist,
    }
    self.candidateOffset, self.candidateItem, self.candidates, self.duration = 0, nil, nil, defaultDuration
    self:refresh()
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
local function whereText(entry, missing, date, core)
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
                local when = place.at and date and date(place.at) or L.none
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

-- Sorts a copy of entries by the chosen column; ties keep name, then item.
local function sorted(entries, sort, missing, core)
    if not sort then
        return entries
    end
    local keys, rows = {}, {}
    for index, entry in ipairs(entries) do
        rows[index] = entry
        local recipe = entry.recipe
        keys[entry] = {
            name = Catalog.key(addon.GameNames.item(recipe.name) or ""),
            skill = recipe.rank or 0,
            where = sort.field == "where" and Catalog.key((whereText(entry, missing, nil, core))) or "",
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
    local sort = self.sort
    local cache = self.filtered
    if
        not cache
        or cache.source ~= entries
        or cache.query ~= query
        or cache.sort ~= sort
        or (sort and cache.descending ~= sort.descending)
    then
        local filtered = entries
        if query ~= "" then
            filtered = {}
            for _, entry in ipairs(entries) do
                if
                    addon.GameNames
                        .searchKey(addon.GameNames.item(entry.recipe.name), entry.recipe.name)
                        :find(query, 1, true)
                then
                    filtered[#filtered + 1] = entry
                end
            end
        end
        cache = {
            source = entries,
            query = query,
            sort = sort,
            descending = sort and sort.descending,
            rows = sorted(filtered, sort, missing, self.core),
        }
        self.filtered = cache
    end
    entries = cache.rows
    for field, control in pairs(self.columns) do
        if control.arrow then
            Theme.setSortCaption(
                control,
                sort and sort.field == field and (sort.descending and "desc" or "asc") or nil
            )
        end
    end
    local shown = missing and #entries > 0 and self:grouped(entries, query ~= "") or entries
    local pageSize = self.capacity
    local pages = math.max(1, math.ceil(#shown / pageSize))
    self.page = math.max(1, math.min(self.page, pages))
    self.visible = {}
    local message = (#entries == 0 and query ~= "" and (not status or status == "recipeEmpty"))
            and L.recipeSearchEmpty
        or status and #entries == 0 and L[status]
        or ""
    self.body:say(#entries == 0 and not initial and message or nil)
    local selected = self.selection and self.selection.item
    for index, row in ipairs(self.rows) do
        local entry = index <= pageSize and shown[(self.page - 1) * pageSize + index]
        row:SetShown(not not entry)
        if entry then
            self.visible[index] = entry
            if entry.tier then
                View.fillTier(row, entry)
            else
                View.fillRecipe(row, entry, missing, self.dateText, self.core)
            end
            Theme.stripeRow(row, index)
            Theme.markRow(row, selected ~= nil and not entry.tier and entry.recipe.item == selected)
        end
    end
    -- The missing checklist keeps its status line even with rows; the owned
    -- list says that bank and inbox are as the last visit left them.
    self.listNote = missing and status and #entries > 0 and L[status] or nil
    if self.mode == "bags" then
        for _, entry in ipairs(entries) do
            for _, place in ipairs(entry.places or {}) do
                if place.place ~= "bags" then
                    self.listNote = L.recipeOwnedNote
                end
            end
        end
    end
    self.listStatus = missing and status or nil
    for _, widget in ipairs({ self.previous, self.next, self.pageLabel }) do
        widget:SetShown(pages > 1)
    end
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    Theme.setText(self.pageLabel, ("%d / %d"):format(self.page, pages))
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

function View.fillRecipe(row, entry, missing, date, core)
    row.slot:Show()
    row.chevron:Hide()
    row.name:SetPoint("RIGHT", row.skill, "LEFT", -8, 0)
    local color = Theme.setItemSlot(row.slot, entry.recipe.item)
    local recipe = entry.recipe
    row:SetText(nameOf(recipe))
    Theme.setText(row.name, nameOf(recipe))
    row.name:SetTextColor(unpack(color))
    Theme.setText(row.skill, recipe.rank and tostring(recipe.rank) or "")
    local where, tone = whereText(entry, missing, date, core)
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

function View:refreshDetail(at)
    local selection = self.selection
    local recipe, problem = self.recipes:metadataFor(selection.item)
    local color = Theme.setItemSlot(self.detailItem, selection.item)
    if not recipe then
        self.side.title:SetText("")
        Theme.setText(self.detailName, "")
        Theme.setText(self.detailMeta, "")
        self.detailFacts:setFacts({ L[problem == "other" and "recipeNotRecipe" or "recipeUnknown"] })
        return
    end
    self.side.title:SetText(nameOf(recipe))
    Theme.setText(self.detailName, nameOf(recipe))
    self.detailName:SetTextColor(unpack(color))
    local meta = {}
    if recipe.professionName then
        meta[#meta + 1] = recipe.rank
                and L.recipeRequires:format(Widgets.display(recipe.professionName), recipe.rank)
            or Widgets.display(recipe.professionName)
    elseif recipe.rank then
        meta[#meta + 1] = L.recipeSkill:format(recipe.rank)
    end
    if recipe.level then
        meta[#meta + 1] = L.recipeLevel:format(recipe.level)
    end
    Theme.setText(self.detailMeta, table.concat(meta, " · "))
    local sources, lines = {}, {}
    for _, source in ipairs(Sources.all(recipe, self.core)) do
        sources[#sources + 1] = Sources.fact(source)
    end
    if recipe.restricted then
        lines[#lines + 1] = L.recipeRestricted
    end
    if recipe.transferable == false then
        lines[#lines + 1] = L.recipePersonalOnly
    end
    local bags, bank = self.recipes:inventory("bags"), self.recipes:inventory("bank")
    local mailbox = self.recipes:inventory("mailbox")
    local owned = bags.recipes[recipe.spell] and "recipeInBags"
        or bank.recipes[recipe.spell] and "recipeInBank"
        or mailbox.recipes[recipe.spell] and "recipeInMail"
    if owned then
        lines[#lines + 1] = L[owned]
        if owned == "recipeInBank" then
            local status, scannedAt = self.recipes:bankStatus()
            lines[#lines + 1] = L[status]:format(scannedAt and self:date(scannedAt) or "")
        end
    end
    local records = selection.owner and self.recipes:rows(selection.owner)
    local row = records and records[selection.key]
    self.current, self.contactOwner = row, nil
    if row then
        local member = self.core.roster.members[selection.owner]
        local status = Model.active(row, at) and states.open
            or row.state == "open" and "recipeExpired"
            or states[row.state]
        lines[#lines + 1] = {
            L[status],
            Widgets.display(member and member.target or L.none),
            detail = row.expires == 0 and L.recipeNoExpiry or L.recipeUntil:format(self:date(row.expires)),
        }
        if Model.active(row, at) then
            if selection.owner == self.core.character then
                self.cancel:Show()
            else
                self.contactOwner = selection.owner
            end
        end
    elseif selection.fromChecklist then
        for _, entry in ipairs(self:missing(at)) do
            if entry.recipe.spell == recipe.spell then
                if entry.wish then
                    self.current = entry.wish
                    self.cancel:Show()
                    lines[#lines + 1] = L.recipeYouWant
                elseif not owned and not entry.offer and recipe.transferable ~= false then
                    local days = durations[self.duration]
                    local caption = days == 0 and L.recipeNoExpiry or L.recipeDays:format(days)
                    self.durationButton:SetText(caption)
                    Theme.setText(self.durationButton.label, caption)
                    self.durationButton:Show()
                    self.request:Show()
                end
                if #(entry.holders or {}) > 0 then
                    lines[#lines + 1] = { title = L.recipeInGuild }
                end
                for index = 1, math.min(3, #(entry.holders or {})) do
                    local holder = entry.holders[index]
                    self.contactOwner = self.contactOwner or holder.owner
                    lines[#lines + 1] = L.recipeHasOffer:format(Widgets.display(holder.name or L.none))
                end
                break
            end
        end
    end
    self.contact:SetShown(self.contactOwner ~= nil)
    if self.contactOwner then
        local member = self.core.roster.members[self.contactOwner]
        local caption = member and member.target and L.recipeAskFrom:format(Widgets.display(member.target))
            or L.recipeContact
        self.contact:SetText(caption)
        Theme.setText(self.contact.label, caption)
    end
    local inBags = bags.items[recipe.item]
    self.offer:SetShown(inBags ~= nil and not (row and row.kind == "O" and self.cancel:IsShown()))
    self.offer:SetEnabled(bags.available[recipe.item] == true)
    if inBags and not bags.available[recipe.item] then
        lines[#lines + 1] = L.recipeOfferBound
    end
    if inBags then
        self:appendCandidates(recipe, lines, at)
    end
    -- Where it is found first, then what is known of the copies.
    local facts = {}
    for _, group in ipairs({ { L.recipeSourcesTitle, sources }, { L.recipeStatusTitle, lines } }) do
        local first = group[2][1]
        if first and not (type(first) == "table" and first.title) then
            facts[#facts + 1] = { title = group[1] }
        end
        for _, fact in ipairs(group[2]) do
            facts[#facts + 1] = fact
        end
    end
    self.detailFacts:setFacts(facts)
end

function View:date(at)
    return self.core.platform:read(self.core.platform.api.date, L.profileDateFormat, at) or L.none
end

function View:appendCandidates(recipe, lines, at)
    if self.candidateItem ~= recipe.item or at >= self.candidateAt + 3 then
        self.candidateItem, self.candidateAt = recipe.item, at
        self.candidates = self.recipes:candidates(recipe)
    end
    if self.candidateOffset >= #self.candidates then
        self.candidateOffset = 0
    end
    if #self.candidates > 0 then
        lines[#lines + 1] = { title = L.recipeCandidates }
        for index = self.candidateOffset + 1, math.min(self.candidateOffset + 3, #self.candidates) do
            local candidate = self.candidates[index]
            lines[#lines + 1] = {
                Widgets.display(candidate.name or L.none),
                L.recipeCandidateRow:format(candidate.rank or L.none, L["recipeTier" .. candidate.tier]),
                detail = candidate.evidence and L[candidate.evidence] or nil,
            }
        end
    end
    self.candidatePage:SetShown(#self.candidates > 3)
end

-- Stack the visible side buttons from the bottom of the card.
local function stackButtons(self)
    local y = 0
    for index = #self.sideButtons, 1, -1 do
        local control = self.sideButtons[index]
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("BOTTOMLEFT", 0, y)
            control:SetPoint("BOTTOMRIGHT", 0, y)
            y = y + 38
        end
    end
    self.candidatePage:ClearAllPoints()
    self.candidatePage:SetPoint("BOTTOMLEFT", 0, y + 4)
end

function View:refresh()
    local at = self.core.platform:serverTime()
    local ready = at ~= nil and self.recipes.registered and self.core:verified()
    local detail = ready and self.selection ~= nil
    if detail or not ready then
        self.loading:set(nil)
    end
    self.modes:select(self.mode)
    for _, control in pairs(self.modes.buttons) do
        control:SetEnabled(ready)
    end
    if self.profileButton then
        self.profileButton:SetShown(ready)
    end
    -- On a wide page the detail is a side card next to the list; on a
    -- narrow one it replaces the list.
    local side = detail and self.wide
    local listShown = ready and (not detail or side)
    self.list:SetShown(listShown or not ready)
    self.list:SetPoint("BOTTOMRIGHT", side and -(sideWidth + sizes.gap) or 0, 22)
    self:fitColumns((self.pane:GetWidth() or 600) - (side and sideWidth + sizes.gap or 0))
    self.side:SetWidth(side and sideWidth or (self.pane:GetWidth() or 600))
    self.side:SetShown(detail)
    self.back:SetShown(detail and not side)
    self.detailItem:SetPoint("TOPLEFT", 0, side and 0 or -28)
    self.detailName:SetPoint("TOPLEFT", 46, side and -2 or -30)
    self.detailName:SetPoint("TOPRIGHT", 0, side and -2 or -30)
    self.detailMeta:SetPoint("TOPLEFT", 46, side and -20 or -48)
    self.detailMeta:SetPoint("TOPRIGHT", 0, side and -20 or -48)
    self.detailFacts:ClearAllPoints()
    self.detailFacts:SetPoint("TOPLEFT", 0, side and -50 or -78)
    self.skills:SetShown(ready and listShown and self.mode == "missing")
    self.search:SetShown(ready and listShown)
    for _, control in ipairs(self.sideButtons) do
        control:Hide()
    end
    self.candidatePage:Hide()
    if not ready or not listShown then
        for _, row in ipairs(self.rows) do
            row:Hide()
        end
        self.previous:Hide()
        self.next:Hide()
        self.pageLabel:Hide()
    end
    if not ready then
        if self.core.state ~= "authorized" then
            self.selection, self.status, self.skill, self.profession = nil, nil, nil, nil
        end
        self.body:say(L.unavailable)
    else
        if not self.nextRecovery or at >= self.nextRecovery then
            self.nextRecovery = at + 300
            self.recipes:touch()
        end
        if listShown then
            self:refreshList(at)
            local caption = self.skill and Widgets.display(self.skill.name) or L.recipeChooseProfession
            if self.skillCaption ~= caption then
                self.skillCaption = caption
                self.skills:SetDefaultText(caption)
            end
        end
        if detail then
            self:refreshDetail(at)
            self.detailFacts:arrange(
                (side and sideWidth or self.pane:GetWidth() or 600) - 2 * sizes.panelPadding
            )
            stackButtons(self)
        end
    end
    Theme.setText(self.statusText, ready and (self.status and L[self.status] or self.listNote) or "")
    self:refreshOpenSkill(ready and listShown and self.mode == "missing")
end

-- The "Apri <professione>" button of a checklist that lacks the learned
-- recipes; the status line moves to its right while it shows.
function View:refreshOpenSkill(shown)
    local skill = shown and self.listStatus == "recipeLearnedUnknown" and self.skill
    local control = self.openSkill
    control:SetShown(skill and true or false)
    self.statusText:ClearAllPoints()
    if skill then
        local caption = L.recipeOpenProfession:format(Widgets.display(skill.name))
        Theme.setText(control.label, caption)
        control:SetWidth(math.ceil(Theme.textWidth(control.label, 7)) + 28)
        self.statusText:SetPoint("LEFT", control, "RIGHT", 10, 0)
    else
        self.statusText:SetPoint("BOTTOMLEFT", 0, 2)
    end
    self.statusText:SetPoint("BOTTOMRIGHT", -140, 2)
end

function View:openProfession()
    local skill = self.skill
    if skill and not self.recipes:openProfession(skill.id) then
        self.status = "recipeOpenFailed"
    end
    self:refresh()
end
