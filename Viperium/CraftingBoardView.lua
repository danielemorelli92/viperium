local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Order, Catalog, Picker = addon.Order, addon.CraftCatalog, addon.NamePicker
local colors, sizes = Theme.colors, Theme.sizes
local display = Widgets.display
local Board = {}
Board.__index = Board
addon.CraftingBoardView = Board

local rowHeight, maxRows, sideWidth = 56, 14, 270
local steps = { open = 1, assigned = 2, materials = 2, working = 3, shipped = 4, partial = 4, completed = 5 }
Board.steps = steps

-- Chip of an order state: style and short caption.
function Board.stateChip(view, order, now)
    local service, state = view.service, Order.state(order, now)
    if service:incompatible(order, now) then
        return "grey", L.craftIncompatibleShort
    end
    local pending = service:pendingFor(order)
    if pending and pending.action == "claim" then
        return "sky", L.craftPendingShort
    elseif state == "open" and service:publicClaim(order, now) then
        return "sky", L.craftPendingShort
    elseif order.service and (state == "shipped" or state == "partial") then
        return "sky", L.craftStateChips.confirm
    end
    local style = ({
        open = "gold",
        assigned = "sky",
        materials = "red",
        working = "sky",
        shipped = "sky",
        partial = "sky",
        completed = "green",
    })[state] or "grey"
    return style, L.craftStateChips[state] or L.craftStates[state]
end

local function orderRow(board, parent)
    local view = board.owner
    local row = Theme.tableRow(parent, function(control)
        view:selectListing(control.entry)
    end)
    row:SetHeight(rowHeight)
    row.seal = view.ui.seal(row, 32)
    row.seal:SetPoint("LEFT", 12, 0)
    row.lead = Theme.itemSlot(row, 32)
    row.lead:SetPoint("LEFT", 12, 0)
    row.item = Theme.itemSlot(row, 22)
    row.item:SetPoint("TOPLEFT", 54, -7)
    for _, slot in ipairs({ row.seal, row.lead, row.item }) do
        slot:SetScript("OnClick", function()
            view:selectListing(row.entry)
        end)
    end
    row.title = Theme.text(row, "body", colors.text)
    row.title:SetPoint("TOPLEFT", 82, -11)
    row.title:SetWordWrap(false)
    -- The quantity follows the item name in plain text: [icon] Name ×N.
    row.quantity = Theme.text(row, "meta", colors.text)
    row.quantity:SetPoint("BOTTOMLEFT", row.title, "BOTTOMRIGHT", 5, 0)
    row.subtitle = Theme.text(row, "meta", colors.muted)
    row.subtitle:SetPoint("BOTTOMLEFT", 54, 9)
    row.subtitle:SetWordWrap(false)
    row.chips = { Theme.chip(row, "gold", ""), Theme.chip(row, "green", "") }
    row.chips[1]:SetPoint("RIGHT", -12, 0)
    row.chips[2]:SetPoint("RIGHT", row.chips[1], "LEFT", -6, 0)
    row.status = Theme.text(row, "meta", colors.mint)
    row.status:SetPoint("RIGHT", -12, 0)
    row.status:SetJustifyH("RIGHT")
    row.status:SetWordWrap(false)
    return row
end

function Board.new(view, pane)
    local self = setmetatable({ owner = view, pane = pane, rows = {}, capacity = 4 }, Board)
    self.filters = Theme.segmentedBar(pane, 34, function(key)
        view.filter, view.page = key, 1
        view:refresh()
    end)
    self.filters:SetPoint("TOPLEFT")
    self.create = Theme.actionButton(pane, "primary", L.craftNewButton, 150, function()
        view:chooseRecipe("board")
    end, 34)
    self.create:SetPoint("TOPRIGHT")

    self.catalog = CreateFrame("Frame", nil, pane)
    self.catalog:SetAllPoints()
    self.crumb = view.ui.breadcrumb(self.catalog, function()
        view:show(view.screen == "choose" and view.recipeReturn or "board")
    end)
    self.professionFilter = Picker.dropdown(self.catalog, L.craftAnyProfession, 170, 0, 0, function(_, menu)
        menu:CreateButton(L.craftAnyProfession, function()
            self.profession = nil
            self:searchFor()
        end)
        local rows = {}
        for id, name in pairs(self.professions or {}) do
            rows[#rows + 1] = { id = id, name = name }
        end
        table.sort(rows, function(a, b)
            return a.name < b.name or (a.name == b.name and a.id < b.id)
        end)
        for _, row in ipairs(rows) do
            menu:CreateRadio(display(row.name), function(value)
                return self.profession == value
            end, function(value)
                self.profession = value
                self:searchFor()
            end, row.id)
        end
    end)
    local search = Theme.textField(self.catalog, 200, L.craftSearchHint, 150)
    search:SetScript("OnEnterPressed", function(field)
        field:ClearFocus()
        self:searchFor()
    end)
    self.search = search
    local searchButton = Theme.actionButton(self.catalog, "secondary", L.craftSearchButton, 88, function()
        self.search:ClearFocus()
        self:searchFor()
    end, 34)
    self.searchButton = searchButton

    local list = Theme.plate(pane)
    self.listPanel = list
    self.loader = addon.LoadingView.new(list)
    self.loader.pane:SetPoint("TOPLEFT", 12, -12)
    self.loader.pane:SetPoint("TOPRIGHT", -12, -12)
    self.loader.pane:SetHeight(108)
    self.empty = addon.PageParts.notice(list, "crafting")
    for index = 1, maxRows do
        local row = orderRow(self, list)
        row:SetPoint("TOPLEFT", 1, -1 - (index - 1) * rowHeight)
        row:SetPoint("TOPRIGHT", -1, -1 - (index - 1) * rowHeight)
        self.rows[index] = row
    end
    self.previous = Theme.iconButton(pane, "left", L.membersPrevious, 26, function()
        view.page = view.page - 1
        self:refresh()
    end)
    self.next = Theme.iconButton(pane, "right", L.membersNext, 26, function()
        view.page = view.page + 1
        self:refresh()
    end)
    self.next:SetPoint("BOTTOMRIGHT")
    self.pageText = Theme.text(pane, "meta", colors.muted)
    self.pageText:SetPoint("RIGHT", self.next, "LEFT", -8, 0)
    self.previous:SetPoint("RIGHT", self.pageText, "LEFT", -8, 0)
    self:buildSide(pane)
    return self
end

function Board:buildSide(pane)
    local view = self.owner
    local side = Theme.panel(pane, L.craftOrderCard)
    side:SetWidth(sideWidth)
    side:SetPoint("TOPRIGHT", 0, -48)
    side:SetPoint("BOTTOMRIGHT", 0, 22)
    self.side = side
    local body = side.body
    self.sideItem = Theme.itemSlot(body, 44)
    self.sideItem:SetPoint("TOPLEFT")
    self.sideName = Theme.text(body, "body", colors.text)
    self.sideName:SetPoint("TOPLEFT", 54, -4)
    self.sideName:SetPoint("TOPRIGHT", 0, -4)
    self.sideName:SetWordWrap(false)
    self.sideMeta = Theme.text(body, "meta", colors.muted)
    self.sideMeta:SetPoint("TOPLEFT", 54, -24)
    self.sideMeta:SetPoint("TOPRIGHT", 0, -24)
    self.sideMeta:SetWordWrap(false)
    self.segments = {}
    for index = 1, 5 do
        self.segments[index] = Theme.rectangle(body, Theme.hex("#3A463F"), "ARTWORK")
        self.segments[index]:SetHeight(5)
    end
    self.sideState = Theme.text(body, "meta", colors.goldTitle)
    self.sideState:SetPoint("TOPLEFT", 0, -70)
    self.sideState:SetPoint("TOPRIGHT", 0, -70)
    self.sideState:SetWordWrap(false)
    self.sideMaterialsCaption = view.ui.caption(body, L.craftMaterialsCaption)
    self.sideMaterialsCaption:SetPoint("TOPLEFT", 0, -96)
    self.sideMaterials = {}
    for index = 1, 6 do
        local slot = Theme.itemSlot(body, 28)
        slot:SetPoint("TOPLEFT", (index - 1) * 32, -114)
        self.sideMaterials[index] = slot
    end
    self.sideProvider = Theme.text(body, "meta", colors.mint)
    self.sideProvider:SetPoint("TOPRIGHT", 0, -122)
    self.sideProvider:SetWordWrap(false)
    self.sideOpen = Theme.link(body, L.craftOpenDetail, function()
        local order = self.previewed
        if order then
            view:selectOrder(order)
        end
    end)
    self.sideOpen:SetPoint("BOTTOM", 0, 0)
    self.sidePrimary = Theme.actionButton(body, "primary", "", 200, function()
        local order = self.previewed
        if order then
            view:runStep(order, self.sideStep, true)
        end
    end)
    self.sidePrimary:SetPoint("BOTTOMLEFT", 0, 30)
    self.sidePrimary:SetPoint("BOTTOMRIGHT", 0, 30)
end

-- What can be ordered is a tab of its own; the choice of a recipe for an order
-- and the recipes of one member say where they come from in a line on top.
function Board:crumbed()
    return self.owner.screen == "choose" or self.owner.screen == "catalog" and self.guid ~= nil
end

function Board:listTop()
    return self:crumbed() and 86 or 48
end

function Board:resize(width, height)
    self.width = width
    local listTop = self:listTop()
    local capacity = math.max(1, math.min(maxRows, math.floor((height - listTop - 26) / rowHeight)))
    local inner = (self.side:GetWidth() or sideWidth) - 2 * sizes.panelPadding
    for index, segment in ipairs(self.segments) do
        local step = math.floor((inner - 16) / 5)
        segment:ClearAllPoints()
        segment:SetPoint("TOPLEFT", (index - 1) * (step + 4), -56)
        segment:SetWidth(step)
    end
    if self.capacity ~= capacity then
        self.owner.page = math.floor((self.owner.page - 1) * self.capacity / capacity) + 1
        self.capacity = capacity
        if self.pane:IsShown() and self.owner.core:verified() then
            self:refresh()
        end
    end
end

function Board:reset(guid, combine)
    self.guid, self.combine, self.profession, self.professions = guid, combine, nil, nil
    self.search:SetText("")
    self.query, self.scan, self.list, self.pending, self.retryAt = "", nil, nil, nil, 0
    self.failed = nil
end

function Board:searchFor()
    self.query, self.scan, self.list, self.pending, self.retryAt = self.search:GetText(), nil, nil, nil, 0
    self.failed = nil
    self.owner.page = 1
    self:refresh()
end

function Board:readCatalogue()
    local view, clock = self.owner, self.owner.core.platform:time()
    if not clock then
        return
    end
    local guild, roster = view.core.guild, view.core.roster
    local revision = view.service.catalogueRevision
    if guild ~= self.guild then
        self.guild, self.scan, self.list, self.professions, self.retryAt = guild, nil, nil, nil, 0
        self.pending, self.failed = nil, nil
    end
    if
        not self.scan
        and clock >= (self.retryAt or 0)
        and (not self.list or self.revision ~= revision or self.roster ~= roster or (self.pending or 0) > 0)
    then
        self.scan = Catalog.start(view.service, self.query or "", self.guid, {
            profession = self.profession,
            combine = self.combine,
        })
        self.revision, self.nextStep = revision, clock
        self.roster = roster
        self.catalog:SetScript("OnUpdate", function()
            if self:readCatalogue() then
                self:refresh()
            end
        end)
    end
    if not self.scan or clock < self.nextStep then
        return
    end
    self.nextStep = clock + 0.04
    local ok, rows, pending, professions = coroutine.resume(self.scan)
    if not ok or coroutine.status(self.scan) == "dead" then
        self.scan, self.retryAt, self.failed = nil, clock + 6, not ok
        self.catalog:SetScript("OnUpdate", nil)
        if ok then
            self.list, self.pending, self.professions = rows, pending, professions
        elseif addon.DebugLog then
            addon.DebugLog.capture(rows, true)
        end
        return true
    end
end

-- Orders of the current filter. "Per me" gathers what the player can take
-- (compatible public orders), personal orders addressed to them and their
-- open work as artisan.
local function boardOrders(view)
    local service, core, filter = view.service, view.core, view.filter
    local audit = filter == "audit" and view:canViewAudit()
    if filter == "audit" and not audit then
        filter, view.filter = "forMe", "forMe"
    end
    local now, own = core.platform:serverTime(), core.character
    local profile = core.profiles:localProfile(own)
    local rows, total, compatible, forMe = {}, 0, 0, 0
    for _, row in ipairs(service:list()) do
        if (audit and not row.target) or Order.boardVisible(row, own, now) then
            local state = Order.state(row, now)
            local claim = service:publicClaim(row, now)
            local matching = profile
                and row.owner ~= own
                and state == "open"
                and not claim
                and service:eligible(own, row, profile)
            local mine = matching
                or (row.target == own and row.owner ~= own)
                or (row.assignee == own and Order.open(row, now))
            total = total + 1
            compatible = compatible + (matching and 1 or 0)
            forMe = forMe + (mine and 1 or 0)
            if
                filter == "all"
                or (filter == "mine" and row.owner == own)
                or (filter == "forMe" and mine)
                or (audit and not row.target)
            then
                rows[#rows + 1] = { entry = row, matching = matching }
            end
        end
    end
    return rows, total, compatible, forMe
end

function Board:refresh()
    local view = self.owner
    local isBoard, choosing = view.screen == "board", view.screen == "choose"
    if not (isBoard or choosing or view.screen == "catalog") then
        return
    end
    self.filters:SetShown(isBoard)
    self.create:SetShown(isBoard)
    self.catalog:SetShown(not isBoard)
    local side = isBoard and view.wide
    local crumbed = self:crumbed()
    local line = crumbed and -38 or 0
    self.crumb:SetShown(crumbed)
    self.professionFilter:SetPoint("TOPLEFT", 0, line - 4)
    self.search:SetPoint("TOPLEFT", 182, line)
    self.search:SetPoint("TOPRIGHT", -96, line)
    self.searchButton:SetPoint("TOPRIGHT", 0, line)
    local listTop = self:listTop()
    self.listPanel:ClearAllPoints()
    self.listPanel:SetPoint("TOPLEFT", 0, -listTop)
    self.listPanel:SetPoint("BOTTOMRIGHT", side and -(sideWidth + sizes.gap) or 0, 22)
    self.listWidth = (self.width or 600) - (side and sideWidth + sizes.gap or 0)
    local rows, empty
    local now = view.core.platform:serverTime()
    if isBoard then
        local total, compatible, forMe
        rows, total, compatible, forMe = boardOrders(view)
        local items = {
            { "forMe", forMe > 0 and L.craftForMeCount:format(forMe) or L.craftForMe },
            { "all", L.craftAllShort },
            { "mine", L.craftMineShort },
        }
        if view:canViewAudit() then
            items[#items + 1] = { "audit", L.craftAuditShort }
        end
        self.filters:set(items)
        self.filters:select(view.filter)
        self.summary = total > 0 and L.craftBoardStatus:format(total, compatible) or nil
        empty = #rows == 0 and L.craftEmpty or nil
        self.loader:set(nil)
    else
        self:readCatalogue()
        rows = self.list or {}
        if addon.DebugLog and #rows > 0 then
            local capture = view.core.platform.api.ViperiumTestReport
            if capture and capture ~= self.loggedCatalogue then
                self.loggedCatalogue = capture
                addon.DebugLog.event("craft_catalogue_ready")
            end
        end
        local loading = #rows == 0 and (self.scan or (self.pending or 0) > 0)
        self.loader:set(loading and L.craftMissing or nil)
        Picker.caption(
            self.professionFilter,
            self.professions and self.professions[self.profession] or L.craftAnyProfession
        )
        local place = choosing and L.craftChooseRecipe
            or self.guid and display(view:name(self.guid))
            or L.craftCatalogCount:format(#rows)
        Theme.setText(self.crumb.place, place)
        if #rows == 0 and not loading then
            empty = self.failed and L.craftReadFailed
                or self.query ~= "" and L.craftNoRecipe
                or self.profession and L.craftNoRecipe
                or L.craftNoArtisanRecipe
        end
    end
    self.empty:say(empty, isBoard and L.craftEmptyHint or nil)
    if side and #rows == 0 then
        -- Nothing to preview: the list takes the whole page.
        self.listPanel:SetPoint("BOTTOMRIGHT", 0, 22)
        self.listWidth = self.width or 600
    end
    local pageCount = math.max(1, math.ceil(#rows / self.capacity))
    view.page = math.max(1, math.min(view.page, pageCount))
    for _, control in ipairs({ self.pageText, self.previous, self.next }) do
        control:SetShown(pageCount > 1)
    end
    self.previous:SetEnabled(view.page > 1)
    self.previous:SetAlpha(view.page > 1 and 1 or 0.4)
    self.next:SetEnabled(view.page < pageCount)
    self.next:SetAlpha(view.page < pageCount and 1 or 0.4)
    Theme.setText(self.pageText, ("%d / %d"):format(view.page, pageCount))
    local previewed
    for index, row in ipairs(self.rows) do
        local listing = index <= self.capacity and rows[(view.page - 1) * self.capacity + index]
        row:SetShown(not not listing)
        if listing then
            local entry = isBoard and listing.entry or listing
            row.entry = entry
            local selected = false
            if isBoard then
                selected = side and self.previewKey == entry.owner .. ":" .. entry.id
                if selected then
                    previewed = entry
                end
                self:drawOrder(row, entry, listing.matching, now)
            else
                self:drawRecipe(row, entry, choosing)
            end
            Theme.stripeRow(row, index)
            Theme.markRow(row, selected)
        end
    end
    if side and not previewed then
        local first = rows[(view.page - 1) * self.capacity + 1]
        previewed = first and first.entry
        if previewed then
            self.previewKey = previewed.owner .. ":" .. previewed.id
            Theme.markRow(self.rows[1], true)
        end
    end
    self.previewed = side and previewed or nil
    self.side:SetShown(side and previewed ~= nil)
    if self.previewed then
        self:drawSide(self.previewed, now)
    end
end

function Board:drawOrder(row, entry, matching, now)
    local view = self.owner
    row.seal:Show()
    row.lead:Hide()
    local color = Theme.setItemSlot(row.item, entry.item ~= 0 and entry.item or nil, entry.variant)
    row.item:SetShown(row.item.itemLink ~= nil)
    row.title:SetPoint("TOPLEFT", row.item:IsShown() and 82 or 54, -11)
    row.title:SetWidth(0)
    Theme.setText(row.title, display(view:orderTitle(entry)))
    Theme.setText(row.quantity, entry.service and "" or L.craftQuantityShort:format(entry.quantity))
    row.quantity:Show()
    row.title:SetTextColor(unpack(entry.service and Theme.qualityColor(4) or color))
    local own = view.core.character
    local subtitle = entry.owner == own and L.craftAsRequester
        or entry.assignee == own and L.craftAsArtisan
        or display(view:name(entry.owner))
    Theme.setText(row.subtitle, subtitle)
    local style, caption = Board.stateChip(view, entry, now)
    Theme.setChip(row.chips[1], style, caption)
    row.chips[1]:Show()
    row.chips[2]:SetShown(matching == true)
    if matching then
        Theme.setChip(row.chips[2], "green", L.craftCanMake)
    end
    row.status:Hide()
    local right = 12 + row.chips[1]:GetWidth() + (matching and row.chips[2]:GetWidth() + 6 or 0) + 10
    local room = (self.listWidth or 500) - right - (row.item:IsShown() and 82 or 54) - 36
    row.title:SetWidth(math.max(40, math.min(room, math.ceil(Theme.textWidth(row.title, 8)) + 2)))
    row.subtitle:SetPoint("RIGHT", -right, 0)
end

function Board:drawRecipe(row, entry, choosing)
    row.seal:Hide()
    row.item:Hide()
    row.lead:Show()
    local color = Theme.setItemSlot(row.lead, entry.item, entry.variant)
    row.title:SetPoint("TOPLEFT", 54, -11)
    row.quantity:Hide()
    row.title:SetWidth(math.max(40, (self.listWidth or 500) - 54 - 150))
    Theme.setText(row.title, display(addon.GameNames.recipe(entry.name)))
    row.title:SetTextColor(unpack(entry.service and Theme.qualityColor(4) or color))
    local subtitle = entry.service and (entry.professionName .. " · " .. L.craftServiceLabel)
        or entry.professionName
    Theme.setText(row.subtitle, display(subtitle))
    for _, chip in ipairs(row.chips) do
        chip:Hide()
    end
    local status = choosing
            and not self.guid
            and (entry.count == 1 and L.craftOneArtisan or L.craftArtisanCount:format(entry.count))
        or entry.member
    row.status:Show()
    Theme.setText(row.status, display(status or ""))
    row.subtitle:SetPoint("RIGHT", -150, 0)
end

function Board:drawSide(order, now)
    local view = self.owner
    local color = Theme.setItemSlot(self.sideItem, order.item ~= 0 and order.item or nil, order.variant)
    Theme.setText(self.sideName, display(view:orderTitle(order)))
    self.sideName:SetTextColor(unpack(order.service and Theme.qualityColor(4) or color))
    local owner = display(view:name(order.owner))
    Theme.setText(self.sideMeta, order.service and owner or L.craftQuantityBy:format(order.quantity, owner))
    local state = Order.state(order, now)
    local reached = steps[order.status] or steps[state] or 1
    for index, segment in ipairs(self.segments) do
        segment:SetColorTexture(unpack(index <= reached and colors.goldTitle or Theme.hex("#3A463F")))
    end
    local _, chip = Board.stateChip(view, order, now)
    local line = chip
    if Order.open(order, now) then
        line = L.craftStateDue:format(chip, view:remaining(Order.workUntil(order) - now))
    end
    Theme.setText(self.sideState, line)
    local materials = order.materials
    self.sideMaterialsCaption:SetShown(#materials > 0)
    local promised = 0
    for index, slot in ipairs(self.sideMaterials) do
        local material = materials[index]
        slot:SetShown(material ~= nil)
        if material then
            Theme.setItemSlot(slot, material.item)
            promised = promised + material.promised
        end
    end
    self.sideProvider:SetShown(#materials > 0)
    -- Who brings the materials reads on the icons' line where there is room.
    local shown = math.min(#materials, #self.sideMaterials)
    self.sideProvider:ClearAllPoints()
    if shown <= 3 then
        self.sideProvider:SetPoint("LEFT", self.sideMaterials[1], "LEFT", shown * 32 + 6, 0)
        self.sideProvider:SetPoint("RIGHT", self.side.body, "RIGHT")
    else
        self.sideProvider:SetPoint("TOPLEFT", 0, -150)
        self.sideProvider:SetPoint("TOPRIGHT", 0, -150)
    end
    Theme.setText(
        self.sideProvider,
        promised > 0 and L.craftMaterialsFrom:format(owner) or L.craftMaterialsArtisan
    )
    local step = view:nextStep(order)
    self.sideStep = step
    self.sidePrimary:SetShown(step ~= nil)
    if step then
        Theme.setText(self.sidePrimary.label, step.caption)
        self.sidePrimary:SetText(step.caption)
    end
end

function Board:preview(order)
    self.previewKey = order.owner .. ":" .. order.id
    self:refresh()
end
