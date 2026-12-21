local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Order, Catalog, Picker = addon.Order, addon.CraftCatalog, addon.NamePicker
local colors = Theme.colors
local Board = {}
Board.__index = Board
addon.CraftingBoardView = Board

local rowHeight, maxRows = 39, 14
local filters = {
    "craftAll",
    "craftMine",
    "craftCompatible",
    "craftPersonalFilter",
    "craftWorkingFilter",
    "craftAuditFilter",
}

function Board.new(view, pane)
    local self = setmetatable({ owner = view, pane = pane, rows = {}, capacity = 6 }, Board)
    self.create = Theme.primaryButton(pane, L.craftNew, 142, function()
        view:chooseRecipe("board")
    end)
    self.create:SetPoint("TOPRIGHT", 0, -38)
    self.orderFilter = Picker.dropdown(pane, L.craftAll, 213, 0, -43, function(_, menu)
        local count = view:canViewAudit() and #filters or #filters - 1
        for index = 1, count do
            menu:CreateRadio(L[filters[index]], function(value)
                return view.filter == value
            end, function(value)
                view.filter, view.page = value, 1
                view:refresh()
            end, index)
        end
    end)
    self.catalog = CreateFrame("Frame", nil, pane)
    self.catalog:SetAllPoints()
    self.chooserBack = Widgets.button(self.catalog, L.calendarBack, 82, function()
        view:show(view.recipeReturn)
    end)
    self.chooserBack:SetPoint("TOPRIGHT")
    self.professionFilter = Picker.dropdown(self.catalog, L.craftAnyProfession, 154, 0, -43, function(_, menu)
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
            menu:CreateRadio(Widgets.display(row.name), function(value)
                return self.profession == value
            end, function(value)
                self.profession = value
                self:searchFor()
            end, row.id)
        end
    end)
    local search = CreateFrame("EditBox", nil, self.catalog, "InputBoxTemplate")
    local searchLabel = Theme.label(self.catalog, "GameFontHighlightSmall", colors.muted)
    searchLabel:SetPoint("TOPLEFT", 163, -33)
    searchLabel:SetText(L.craftSearch)
    search:SetPoint("TOPLEFT", 165, -47)
    search:SetPoint("TOPRIGHT", -94, -47)
    search:SetHeight(26)
    search:SetAutoFocus(false)
    search:SetMaxLetters(150)
    search:SetScript("OnEnterPressed", function(field)
        field:ClearFocus()
        self:searchFor()
    end)
    self.search = search
    local searchButton = Widgets.button(self.catalog, L.craftSearchButton, 82, function()
        self.search:ClearFocus()
        self:searchFor()
    end)
    searchButton:SetPoint("TOPRIGHT", 0, -48)

    self.summary = Theme.label(pane, "GameFontNormal", colors.gold)
    self.summary:SetPoint("TOPLEFT", 0, -86)
    self.summary:SetPoint("TOPRIGHT", 0, -86)
    self.loader = addon.LoadingView.new(pane)
    self.loader.pane:SetPoint("TOPLEFT", 0, -113)
    self.loader.pane:SetPoint("TOPRIGHT", 0, -113)
    self.loader.pane:SetHeight(108)
    self.empty = CreateFrame("Frame", nil, pane)
    self.empty:SetPoint("TOPLEFT", 0, -113)
    self.empty:SetPoint("TOPRIGHT", 0, -113)
    self.empty:SetHeight(61)
    Theme.rectangle(self.empty, colors.surface):SetAllPoints()
    Theme.outline(self.empty, colors.divider)
    local icon = Theme.icon(self.empty, "crafting", 23, colors.gold)
    icon:SetPoint("LEFT", 13, 0)
    self.emptyText = Theme.label(self.empty, "GameFontHighlight", colors.text)
    self.emptyText:SetPoint("LEFT", 47, 0)
    self.emptyText:SetPoint("RIGHT", -14, 0)
    self.emptyText:SetWordWrap(true)

    for index = 1, maxRows do
        local row = Theme.surface(pane, function(control)
            view:selectListing(control.entry)
        end)
        row:SetHeight(rowHeight - 4)
        Widgets.span(row, pane, 0, -113 - (index - 1) * rowHeight, 0)
        Widgets.itemIcon(row, 24, 7)
        row.title = Theme.label(row, "GameFontHighlight", colors.text)
        row.title:SetPoint("TOPLEFT", 40, -6)
        row.title:SetPoint("TOPRIGHT", -170, -6)
        row.title:SetWordWrap(false)
        row.subtitle = Theme.label(row, "GameFontHighlightSmall", colors.muted)
        row.subtitle:SetPoint("BOTTOMLEFT", 40, 5)
        row.subtitle:SetPoint("BOTTOMRIGHT", -170, 5)
        row.subtitle:SetWordWrap(false)
        row.status = Theme.label(row, "GameFontHighlightSmall", colors.mint)
        row.status:SetPoint("RIGHT", -11, 0)
        row.status:SetWidth(151)
        row.status:SetJustifyH("RIGHT")
        row.status:SetWordWrap(false)
        self.rows[index] = row
    end
    self.previous = Widgets.button(pane, L.membersPrevious, 90, function()
        view.page = view.page - 1
        self:refresh()
    end)
    self.previous:SetPoint("BOTTOMRIGHT", -166, 0)
    self.next = Widgets.button(pane, L.membersNext, 90, function()
        view.page = view.page + 1
        self:refresh()
    end)
    self.next:SetPoint("BOTTOMRIGHT")
    self.pageText = Theme.label(pane, "GameFontHighlightSmall", colors.muted)
    self.pageText:SetPoint("RIGHT", self.next, "LEFT", -16, 0)
    return self
end

function Board:resize(height)
    local capacity = math.max(1, math.min(maxRows, math.floor((height - 145) / rowHeight)))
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

local function boardOrders(view)
    local service, core, filter = view.service, view.core, view.filter
    local audit = filter == #filters and view:canViewAudit()
    if filter == #filters and not audit then
        filter, view.filter = 1, 1
    end
    local now, own = core.platform:serverTime(), core.character
    local profile = core.profiles:localProfile(own)
    local rows, total, compatible = {}, 0, 0
    for _, row in ipairs(service:list()) do
        if (audit and not row.target) or Order.boardVisible(row, own, now) then
            local state = Order.state(row, now)
            local claim = service:publicClaim(row, now)
            local matching = profile
                and row.owner ~= own
                and state == "open"
                and not claim
                and service:eligible(own, row, profile)
            total = total + 1
            compatible = compatible + (matching and 1 or 0)
            if
                filter == 1
                or (filter == 2 and row.owner == own)
                or (filter == 3 and matching)
                or (filter == 4 and row.target and (row.owner == own or row.target == own))
                or (filter == 5 and row.assignee == own and Order.open(row, now))
                or (audit and not row.target)
            then
                local pending = service:pendingFor(row)
                rows[#rows + 1] = {
                    entry = row,
                    status = service:incompatible(row, now) and L.craftIncompatibleShort
                        or pending and pending.action == "claim" and L.craftPendingShort
                        or claim and L.craftClaimProvisional
                        or L.craftStates[state],
                }
            end
        end
    end
    return rows, total, compatible
end

function Board:refresh()
    local view = self.owner
    local isBoard, choosing = view.screen == "board", view.screen == "choose"
    if not (isBoard or choosing or view.screen == "catalog") then
        return
    end
    self.create:SetShown(isBoard)
    self.orderFilter:SetShown(isBoard)
    self.catalog:SetShown(not isBoard)
    self.chooserBack:SetShown(choosing)
    local rows, title, empty
    if isBoard then
        local total, compatible
        rows, total, compatible = boardOrders(view)
        Picker.caption(self.orderFilter, L[filters[view.filter]])
        title = total > 0 and L.craftBoardStatus:format(total, compatible) or L.craftBoard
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
        title = choosing and L.craftChooseRecipe
            or self.guid and Widgets.display(view:name(self.guid))
            or loading and ""
            or L.craftCatalogCount:format(#rows)
        if #rows == 0 and not loading then
            empty = self.failed and L.craftReadFailed
                or self.query ~= "" and L.craftNoRecipe
                or self.profession and L.craftNoRecipe
                or L.craftNoArtisanRecipe
        end
    end
    Theme.setText(self.summary, title)
    self.empty:SetShown(empty ~= nil)
    Theme.setText(self.emptyText, empty or "")
    local pageCount = math.max(1, math.ceil(#rows / self.capacity))
    view.page = math.max(1, math.min(view.page, pageCount))
    self.pageText:SetShown(pageCount > 1)
    self.previous:SetShown(pageCount > 1)
    self.next:SetShown(pageCount > 1)
    self.previous:SetEnabled(view.page > 1)
    self.next:SetEnabled(view.page < pageCount)
    Theme.setText(self.pageText, L.membersPage:format(view.page, pageCount))
    for index, row in ipairs(self.rows) do
        local listing = index <= self.capacity and rows[(view.page - 1) * self.capacity + index]
        row:SetShown(not not listing)
        if listing then
            local entry = isBoard and listing.entry or listing
            row.entry = entry
            Widgets.setItem(row, entry.item, entry.variant)
            local name, subtitle, status
            if isBoard then
                name = L.craftOrderQuantity:format(view:orderTitle(entry), entry.quantity)
                subtitle = entry.owner == view.core.character and L.craftAsRequester
                    or entry.assignee == view.core.character and L.craftAsArtisan
                    or L.craftOrderBy:format(view:name(entry.owner))
                status = listing.status
            else
                name = entry.name
                subtitle = entry.service and (entry.professionName .. " · " .. L.craftServiceLabel)
                    or entry.professionName
                status = choosing
                        and not self.guid
                        and (entry.count == 1 and L.craftOneArtisan or L.craftArtisanCount:format(entry.count))
                    or entry.member
            end
            Theme.setText(row.title, Widgets.display(name))
            Theme.setText(row.subtitle, Widgets.display(subtitle))
            Theme.setText(row.status, Widgets.display(status or ""))
        end
    end
end
