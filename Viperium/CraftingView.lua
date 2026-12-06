local _, addon = ...
local L, Order, Audit, Catalog = addon.L, addon.Order, addon.OrderAudit, addon.CraftCatalog
local button, display, printLine = addon.Widgets.button, addon.Widgets.display, addon.Widgets.printLine
local Names, Picker = addon.NameCatalog, addon.NamePicker
local View = {}
View.__index = View
addon.CraftingView = View

local PAGE_SIZE = 8
local filters = {
    "craftAll",
    "craftMine",
    "craftCompatible",
    "craftPersonalFilter",
    "craftWorkingFilter",
    "craftAuditFilter",
}

local function text(parent, x, y, template)
    local label = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    label:SetPoint("TOPLEFT", x, y)
    label:SetJustifyH("LEFT")
    return label
end

local function edit(parent, label, width, x, y, limit)
    text(parent, x, y, "GameFontNormalSmall"):SetText(label)
    local field = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    field:SetPoint("TOPLEFT", x + 4, y - 14)
    if width then
        field:SetSize(width, 22)
    else
        field:SetHeight(22)
        field:SetPoint("TOPRIGHT", -4, y - 14)
    end
    field:SetAutoFocus(false)
    field:SetMaxLetters(limit)
    return field
end

local function control(parent, label, width, x, y, callback)
    local widget = button(parent, label, width, callback)
    widget:SetPoint("TOPLEFT", x, y)
    return widget
end

local function group(parent)
    local section = CreateFrame("Frame", nil, parent)
    section:SetAllPoints()
    return section
end

function View.new(core, parent, heading, openUpgrade)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -8)
    pane:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -22, 16)
    local self = setmetatable({
        core = core,
        service = core.crafting,
        openUpgrade = openUpgrade,
        pane = pane,
        screen = "board",
        page = 1,
        filter = 1,
        duration = Order.defaultDuration,
        method = 0,
    }, View)
    self.picker = Picker.new(pane)
    self:build()
    return self
end

function View:show(screen)
    self.picker:close()
    self.screen, self.page, self.confirmPublic = screen, 1, nil
    self:refresh()
end

function View:itemName(id)
    local value = addon.DeliveryReader.itemInfo(self.core.platform, id)
    return value or L.pickerUnknownItem
end

function View:name(guid)
    local member = guid and self.core.roster.members[guid]
    return member and member.target or L.none
end

function View:canViewAudit()
    if not self.core.rosterStaleAt then
        self.auditViewGuild = self.core.guild
        self.auditViewAllowed = self.service:canModerate(self.core.character)
    end
    return self.auditViewGuild == self.core.guild and self.auditViewAllowed == true
end

function View:selectOrder(order)
    self.selected = { owner = order.owner, id = order.id }
    self.historyBody:SetText("")
    self.historyNext:Hide()
    self.reference:ClearFocus()
    self.quantity:SetText("")
    self.selectedMaterial = nil
    self.detailPage = 1
    self.service:request(order)
    self:show("detail")
end

function View:openForm(row, personal)
    self.target = personal and row.guid or nil
    local form = self.inputs
    self.formItem = row and row.item
    self.formItemLink = nil
    self.formRecipe, self.formProfession = row and row.recipe, row and row.profession
    self.professionName = row and row.professionName
    self.recipeOutput, self.partialMaterials = row and row.output, nil
    self.formMaterials, self.materialsModified = {}, false
    form.quantity:SetText("1")
    form.reason:SetText("")
    form.notes:SetText("")
    self:scaleMaterials()
    self.method, self.duration = 0, Order.defaultDuration
    self:show("create")
end

function View:scaleMaterials()
    local quantity = tonumber(self.inputs.quantity:GetText())
    if
        self.recipeOutput
        and not self.materialsModified
        and addon.isInteger(quantity, 1, Order.maxQuantity)
    then
        local fields, partial = Order.recipeMaterials(self.recipeOutput, quantity)
        self.formMaterials, self.partialMaterials = Order.materials(fields) or {}, partial
    end
end

function View:submit()
    local f, materials = self.inputs, {}
    for i, row in ipairs(self.formMaterials) do
        materials[i] = ("%d:%d:%d"):format(row.item, row.needed, row.promised)
    end
    local order, status = self.service:create({
        target = self.target,
        item = self.formItemLink or (self.formItem and tostring(self.formItem)) or "",
        recipe = self.formRecipe or 0,
        profession = self.formProfession or 0,
        quantity = tonumber(f.quantity:GetText()),
        reason = f.reason:GetText(),
        notes = f.notes:GetText(),
        materials = table.concat(materials, ","),
        method = self.method,
        duration = self.duration,
    })
    self:setStatus(status)
    if order then
        self:selectOrder(order)
    elseif status == "craftTransferUnknown" and self.formItem then
        local items = self.core.platform.api.C_Item
        if items then
            self.core.platform:read(items.RequestLoadItemDataByID, self.formItem)
        end
    end
end

function View:chooseItem(callback)
    self.picker:open(L.pickerItem, function(query)
        return Names.items(self.core, query)
    end, callback, nil, L.pickerItemsEmpty)
end

function View:editMaterial(index, item)
    local row = index and self.formMaterials[index]
    self.materialEditIndex, self.materialEditItem = index, row and row.item or item
    self.materialNeeded:SetText(tostring(row and row.needed or 1))
    self.materialPromised:SetText(tostring(row and row.promised or 0))
    self:show("materials")
end

function View:saveMaterial()
    local item, index = self.materialEditItem, self.materialEditIndex
    local needed, promised =
        tonumber(self.materialNeeded:GetText()), tonumber(self.materialPromised:GetText())
    if
        not item
        or not addon.isInteger(needed, 1, Order.maxQuantity)
        or not addon.isInteger(promised, 0, needed)
    then
        self:setStatus("craftMaterialInvalid")
        return
    end
    if not index and #self.formMaterials >= Order.maxMaterials then
        self:setStatus("craftMaterialLimit")
        return
    end
    self.formMaterials[index or (#self.formMaterials + 1)] =
        { item = item, needed = needed, promised = promised }
    self.materialsModified, self.materialEditItem = true, nil
    self:setStatus(nil)
    self:refresh()
end

function View:buildMaterials(parent)
    control(parent, L.calendarBack, 90, 0, 0, function()
        self.materialEditItem = nil
        self:show("create")
    end)
    control(parent, L.craftAddMaterial, 155, 99, 0, function()
        self:chooseItem(function(item)
            for i, row in ipairs(self.formMaterials) do
                if row.item == item.id then
                    self:editMaterial(i)
                    return
                end
            end
            self:editMaterial(nil, item.id)
        end)
    end)
    self.materialEmpty = text(parent, 2, -39)
    self.materialEmpty:SetText(L.craftNoMaterials)
    self.materialRows = {}
    for index = 1, Order.maxMaterials do
        local row = control(parent, "", 430, 0, -31 - (index - 1) * 23, function()
            self:editMaterial(index)
        end)
        row:SetHeight(22)
        self.materialRows[index] = row
    end
    local editPane = group(parent)
    self.materialEditor, self.materialTitle = editPane, text(editPane, 0, -224)
    self.materialNeeded = edit(editPane, L.craftMaterialNeeded, 88, 0, -247, 5)
    self.materialPromised = edit(editPane, L.craftMaterialPromised, 88, 102, -247, 5)
    control(editPane, L.craftSaveMaterial, 122, 200, -261, function()
        self:saveMaterial()
    end)
    self.materialRemove = control(editPane, L.lootRemove, 100, 331, -261, function()
        if self.materialEditIndex then
            table.remove(self.formMaterials, self.materialEditIndex)
            self.materialsModified, self.materialEditItem = true, nil
            self:refresh()
        end
    end)
end

function View:setStatus(key)
    self.status:SetText(L[key] or "")
end

function View:run(action, argument)
    local key = self.selected
    local order = key and self.service:get(key.owner, key.id)
    if not order then
        return
    end
    if action == "public" and not self.confirmPublic then
        self.confirmPublic = true
        printLine(L.craftConfirmPublic)
        self.status:SetText(L.craftConfirmPublic)
        return
    end
    self.confirmPublic = nil
    local quantity = argument or tonumber(self.quantity:GetText())
    local row = self.selectedMaterial
    local status = self.service:act(order, action, quantity, row)
    if status == "craftSaved" or status == "craftAwaiting" then
        self.quantity:SetText("")
        self.selectedMaterial = nil
    end
    self:setStatus(status)
    self:refresh()
end

function View:orderMenu(menu)
    if not self.core:verified() or not self.selected then
        return
    end
    local order = self.service:get(self.selected.owner, self.selected.id)
    if not order then
        return
    end
    local now = self.core.platform:serverTime()
    local owner, artisan = order.owner == self.core.character, order.assignee == self.core.character
    local function add(action, available)
        if available then
            menu:CreateButton(L.craftActionNames[action], function()
                self:run(action)
            end)
        end
    end
    if not self.service:pendingFor(order) then
        for _, option in ipairs(self.service:deliverySuggestions(order)) do
            local source = L.craftObservationMethods[option.source]
            local label = option.row > 0
                    and L.craftConfirmMaterialObservation:format(
                        L.craftActionNames[option.action],
                        option.quantity,
                        option.row,
                        source
                    )
                or L.craftConfirmObservation:format(
                    L.craftActionNames[option.action],
                    option.quantity,
                    source
                )
            menu:CreateButton(label, function()
                self:setStatus(self.service:confirmDelivery(order, option))
                self:refresh()
            end)
        end
    end
    if self.service:canDraft(order) then
        menu:CreateButton(L.craftDraftMail, function()
            self:setStatus(self.service:draftMail(order))
        end)
    end
    if Order.open(order, now) then
        add(
            "claim",
            not owner and order.status == "open" and self.service:eligible(self.core.character, order)
        )
        add("confirm", owner and self.service:candidate(order) ~= nil)
        add("wait", artisan)
        add("work", artisan)
        add("release", artisan and order.sent == 0 and order.received == 0)
        add("sent", artisan)
        add("material", artisan and #order.materials > 0)
        local manages = owner or (not order.target and self.service:canModerate(self.core.character))
        if manages then
            local extend = menu:CreateButton(L.craftActionNames.extend)
            for index, label in ipairs(L.craftDurations) do
                extend:CreateButton(label, function()
                    self:run("extend", index)
                end)
            end
            if order.sent == 0 and order.received == 0 then
                local method = menu:CreateButton(L.craftActionNames.method)
                for index = 0, 2 do
                    if order.method ~= index then
                        method:CreateButton(L.craftMethods[index], function()
                            self:run("method", index)
                        end)
                    end
                end
            end
        end
        add("public", owner and order.target and order.status == "open")
        add("cancel", owner)
        add("moderate", not owner and not order.target and self.service:canModerate(self.core.character))
    end
    add("receive", owner and Order.receivable(order, now))
    add("refund", owner and Order.materialBalance(order) > 0)
    add("returned", artisan and order.sent > order.received)
end

function View:buildList(parent)
    self.summary = text(parent, 0, -58)
    local rows, choices = {}, {}
    for index = 1, PAGE_SIZE do
        rows[index] = control(parent, "", 405, 0, -80 - (index - 1) * 27, function()
            if self.screen == "catalog" then
                self.selectedRecipe = choices[index]
                self:show("recipe")
            else
                self:selectOrder(choices[index])
            end
        end)
        addon.Widgets.span(rows[index], parent, 0, -80 - (index - 1) * 27, 4)
    end
    self.pageText = text(parent, 112, -304)
    self.previous = control(parent, L.membersPrevious, 90, 0, -298, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.next = control(parent, L.membersNext, 90, 178, -298, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.choices, self.rows = choices, rows
end

function View:build()
    local pane = self.pane
    control(pane, L.craftBoard, 105, 0, 0, function()
        self:show("board")
    end)
    control(pane, L.craftCatalog, 145, 111, 0, function()
        self.catalogOwner, self.catalogRows, self.catalogQuery = nil, nil, nil
        self.search:SetText("")
        self:show("catalog")
    end)
    control(pane, L.craftRegistration, 145, 262, 0, function()
        self:show("registration")
    end)
    self.status = text(pane, 0, -327)
    self.status:SetPoint("TOPRIGHT", -4, -327)
    local list, create, detail, registration, recipe, history =
        group(pane), group(pane), group(pane), group(pane), group(pane), group(pane)
    self.groups = {
        board = list,
        catalog = list,
        create = create,
        detail = detail,
        registration = registration,
        recipe = recipe,
        history = history,
    }
    self:buildList(list)
    self.new = control(list, L.craftNew, 140, 0, -28, function()
        self:openForm()
    end)
    self.filterButton = control(list, L.craftAll, 205, 147, -28, function()
        local count = self.service:canModerate(self.core.character) and #filters or #filters - 1
        self.filter = self.filter % count + 1
        self.page = 1
        self:refresh()
    end)
    self.searchPane = group(list)
    self.catalogLoader = addon.LoadingView.new(self.searchPane)
    self.catalogLoader.pane:SetPoint("TOPLEFT", 0, -89)
    self.catalogLoader.pane:SetPoint("TOPRIGHT", 0, -89)
    self.catalogLoader.pane:SetHeight(108)
    self.search = edit(self.searchPane, L.craftSearch, 264, 0, -27, 150)
    control(self.searchPane, L.craftSearchButton, 96, 276, -39, function()
        self:searchCatalog()
    end)
    self.search:SetScript("OnEnterPressed", function(field)
        field:ClearFocus()
        self:searchCatalog()
    end)
    self.inputs = {
        quantity = edit(create, L.craftCreateQty, 55, 370, -38, 5),
        reason = edit(create, L.craftCreateReason, nil, 0, -80, 60),
        notes = edit(create, L.craftCreateNotes, nil, 0, -122, 100),
    }
    self.itemChoice = control(create, L.pickerItem, 170, 0, -51, function()
        self:chooseItem(function(item)
            if self.recipeOutput and not self.materialsModified then
                self.formMaterials = {}
            end
            self.formItem, self.formRecipe, self.recipeOutput = item.id, nil, nil
            self.formItemLink, self.partialMaterials = item.link, nil
            self:refresh()
        end)
    end)
    self.professionChoice = Picker.dropdown(create, L.craftCreateProfession, 176, 181, -51, function(_, menu)
        local profile = self.core.profiles:localProfile(self.core.character)
        local skills = profile and profile.professions and profile.professions.values or {}
        menu:CreateButton(L.craftAnyProfession, function()
            self.formProfession, self.formRecipe, self.professionName = nil, nil, nil
            self:refresh()
        end)
        for _, skill in ipairs(skills) do
            if addon.Profile.id(skill.id) and addon.Profile.validText(skill.name, 90) then
                menu:CreateButton(display(skill.name), function()
                    if self.formProfession ~= skill.id then
                        self.formRecipe = nil
                    end
                    self.formProfession, self.professionName = skill.id, skill.name
                    self:refresh()
                end)
            end
        end
    end)
    self.materialChoice = control(create, L.craftCreateMaterials, 190, 0, -174, function()
        self.materialEditItem = nil
        self:show("materials")
    end)
    self.groups.materials = group(pane)
    self:buildMaterials(self.groups.materials)
    self.inputs.quantity:SetScript("OnTextChanged", function()
        self:scaleMaterials()
    end)
    self.durationButton = control(create, L.craftDurations[Order.defaultDuration], 112, 0, -214, function()
        self.duration = self.duration % #L.craftDurations + 1
        self:refresh()
    end)
    self.methodButton = control(create, L.craftMethods[0], 126, 117, -214, function()
        self.method = (self.method + 1) % 3
        self:refresh()
    end)
    self.createScope = text(create, 0, -248)
    control(create, L.craftCreateSubmit, 140, 0, -271, function()
        self:submit()
    end)
    control(create, L.craftBack, 86, 145, -271, function()
        self:show("board")
    end)
    self.detailBody = text(detail, 0, -38)
    self.detailBody:SetPoint("BOTTOMRIGHT", -5, 90)
    self.detailBody:SetJustifyV("TOP")
    self.detailNext = control(detail, L.craftMoreDetails, 118, 0, -241, function()
        self.detailPage = self.detailPage % self.detailPages + 1
        self:refresh()
    end)
    self.historyButton = control(detail, L.craftHistory, 145, 128, -241, function()
        local selection = self.selected
        local order = selection and self.service:get(selection.owner, selection.id)
        if order and order.owner ~= self.core.character then
            self:setStatus(Audit.request(self.service, order))
        end
        self:show("history")
    end)
    self.historyBody = text(history, 0, -43)
    self.historyBody:SetPoint("TOPRIGHT", -5, -43)
    self.historyBody:SetJustifyV("TOP")
    self.historyNext = control(history, L.craftMoreDetails, 118, 0, -271, function()
        self.page = self.page % self.historyPages + 1
        self:refresh()
    end)
    control(history, L.craftBack, 94, 125, -271, function()
        self:show("detail")
    end)
    self.historyRetry = control(history, L.craftAuditRefresh, 144, 225, -271, function()
        local key = self.selected
        local order = key and self.service:get(key.owner, key.id)
        if order then
            self:setStatus(Audit.request(self.service, order))
            self:refresh()
        end
    end)
    self.copyReference = control(detail, L.craftCopyReference, 140, 280, -241, function()
        local selection = self.selected
        local order = selection and self.service:get(selection.owner, selection.id)
        if order and self.canCopyReference then
            self.copyingReference = true
            self.copyReference:Hide()
            self.reference:SetText("VM-" .. order.id)
            self.reference:Show()
            self.reference:SetFocus()
            self.reference:HighlightText()
        end
    end)
    local reference = CreateFrame("EditBox", nil, detail, "InputBoxTemplate")
    reference:SetPoint("TOPLEFT", 284, -243)
    reference:SetSize(132, 22)
    reference:SetAutoFocus(false)
    reference:SetMaxLetters(19)
    reference:SetScript("OnEscapePressed", reference.ClearFocus)
    reference:SetScript("OnEnterPressed", reference.ClearFocus)
    reference:SetScript("OnEditFocusLost", function()
        self.copyingReference = nil
        reference:Hide()
        self.copyReference:SetShown(self.canCopyReference)
    end)
    self.reference = reference
    reference:Hide()
    self.quantity = edit(detail, L.craftAmountInput, 65, 0, -273, 5)
    self.material = Picker.dropdown(detail, L.craftMaterialInput, 137, 82, -290, function(_, menu)
        local key = self.selected
        local order = key and self.service:get(key.owner, key.id)
        for index, row in ipairs(order and order.materials or {}) do
            menu:CreateRadio(display(self:itemName(row.item)), function(value)
                return value == self.selectedMaterial
            end, function(value)
                self.selectedMaterial = value
                self:refresh()
            end, index)
        end
    end)
    local actions = CreateFrame("DropdownButton", nil, detail, "WowStyle1DropdownTemplate")
    actions:SetPoint("TOPLEFT", 224, -290)
    actions:SetSize(135, 22)
    actions:SetDefaultText(L.craftActions)
    actions:SetupMenu(function(_, menu)
        self:orderMenu(menu)
    end)
    control(detail, L.craftBack, 93, 365, -287, function()
        self:show("board")
    end)
    self.recipeBody = text(recipe, 0, -42)
    self.recipeBody:SetPoint("TOPRIGHT", -5, -42)
    self.recipeBody:SetJustifyV("TOP")
    self.recipeNext = control(recipe, L.craftMoreDetails, 118, 0, -244, function()
        self.page = self.page % self.recipePages + 1
        self:refresh()
    end)
    self.recipePublic = control(recipe, L.craftNew, 140, 0, -273, function()
        self:openForm(self.selectedRecipe)
    end)
    self.recipePersonal = control(recipe, L.craftPersonalWith, 145, 146, -273, function()
        self:openForm(self.selectedRecipe, true)
    end)
    self.recipeCompare = control(recipe, L.upgradeCompare, 112, 132, -244, function()
        self.openUpgrade(self.selectedRecipe)
    end)
    control(recipe, L.craftBack, 94, 297, -273, function()
        self:show("catalog")
    end)
    self.regRows = {}
    for index = 1, 7 do
        local offset = -44 - (index - 1) * 34
        local row = group(registration)
        local label = text(row, 0, offset)
        local toggle = control(row, "", 132, 280, offset + 4, function()
            local skill = self.regRows[index].skill
            if skill then
                self:setStatus(
                    self.service:setRegistration(
                        skill,
                        not self.service:registered(self.core.character, skill)
                    )
                )
            end
            self:refresh()
        end)
        self.regRows[index] = { pane = row, label = label, toggle = toggle }
    end
    self.registrationEmpty = text(registration, 0, -38)
    self.registrationEmpty:SetText(L.craftNoProfession)
    self.waiting = text(pane, 0, -48)
    self.waiting:SetText(L.craftWaitingRoster)
end

function View:searchCatalog()
    self.catalogQuery = self.search:GetText()
    self.catalogScan, self.catalogRows, self.catalogPending, self.catalogRefreshAt = nil, nil, nil, 0
    self.page = 1
    self:refresh()
end

function View:forMember(guid)
    self.catalogOwner, self.screen = guid, "catalog"
    self.search:SetText("")
    self:searchCatalog()
end

function View:refreshCatalog()
    local elapsed = self.core.platform:time()
    if not elapsed or not self.catalogQuery then
        return
    end
    local revision = self.core.upgrades.revision
    if self.catalogGuild ~= self.core.guild then
        self.catalogGuild = self.core.guild
        self.catalogScan, self.catalogRows, self.catalogRefreshAt = nil, nil, 0
    end
    if
        not self.catalogScan
        and elapsed >= self.catalogRefreshAt
        and (not self.catalogRows or (self.catalogPending or 0) > 0 or self.catalogRevision ~= revision)
    then
        self.catalogScan = Catalog.start(self.service, self.catalogQuery, self.catalogOwner)
        self.catalogRevision = revision
        self.catalogStepAt = elapsed
        self.searchPane:SetScript("OnUpdate", function()
            self:refreshCatalog()
        end)
    end
    if not self.catalogScan or elapsed < self.catalogStepAt then
        return
    end
    self.catalogStepAt = elapsed + 0.04
    local ok, rows, pending = coroutine.resume(self.catalogScan)
    if not ok or coroutine.status(self.catalogScan) == "dead" then
        self.catalogScan = nil
        self.searchPane:SetScript("OnUpdate", nil)
        self.catalogRefreshAt = elapsed + 6
        if ok then
            self.catalogRows, self.catalogPending = rows, pending
        else
            self.catalogRows, self.catalogPending = {}, 0
            if addon.DebugLog then
                addon.DebugLog.capture(rows, true)
            end
        end
    end
end

function View:refreshList()
    local list, own = {}, self.core.character
    local now = self.core.platform:serverTime()
    local catalog = self.screen == "catalog"
    local audit = self.filter == #filters and self:canViewAudit()
    if self.filter == #filters and not audit then
        self.filter = 1
    end
    self.searchPane:SetShown(catalog)
    self.new:SetShown(not catalog)
    self.filterButton:SetShown(not catalog)
    self.filterButton:SetText(L[filters[self.filter]])
    if catalog then
        self:refreshCatalog()
        list = self.catalogRows or {}
        local loading = self.catalogScan ~= nil and self.catalogRows == nil
        self.catalogLoader:set(loading and L.craftMissing or nil)
        self.summary:SetText(
            loading and ""
                or #list > 0 and L.craftCatalogCount:format(#list)
                or (
                    (self.catalogScan or (self.catalogPending or 0) > 0) and L.craftMissing
                    or self.catalogRows and L.craftNoRecipe
                    or L.craftSearch
                )
        )
    else
        self.catalogLoader:set(nil)
        local total, count = 0, 0
        local profile = self.core.profiles:localProfile(own)
        for _, order in ipairs(self.service:list()) do
            local visible = audit and not order.target or Order.boardVisible(order, own, now)
            local matching = visible
                and profile
                and order.owner ~= own
                and Order.state(order, now) == "open"
                and not self.service:publicClaim(order, now)
                and self.service:eligible(own, order, profile)
            if matching then
                count = count + 1
            end
            total = total + (visible and 1 or 0)
            if
                visible
                and (
                    self.filter == 1
                    or (self.filter == 2 and (order.owner == own or order.assignee == own or order.target == own))
                    or (self.filter == 3 and matching)
                    or (self.filter == 4 and order.target and (order.owner == own or order.target == own))
                    or (audit and not order.target)
                    or (
                        self.filter == 5
                        and order.assignee
                        and Order.open(order, now)
                        and (order.owner == own or order.assignee == own)
                    )
                )
            then
                list[#list + 1] = order
            end
        end
        self.summary:SetText(total > 0 and L.craftBoardStatus:format(total, count) or L.craftEmpty)
    end
    local pages = math.max(1, math.ceil(#list / PAGE_SIZE))
    self.page = math.max(1, math.min(self.page, pages))
    self.pageText:SetText(L.membersPage:format(self.page, pages))
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    for index, widget in ipairs(self.rows) do
        local row = list[(self.page - 1) * PAGE_SIZE + index]
        self.choices[index] = row
        if row then
            local label
            if catalog then
                label = L.craftRecipeRow:format(display(row.name), display(row.member))
            else
                local pending = self.service:pendingFor(row)
                local state = pending and pending.action == "claim" and L.craftPendingShort
                    or (self.service:publicClaim(row, now) and L.craftClaimProvisional)
                    or L.craftStates[Order.state(row, now)]
                label = L.craftOrderRow:format(display(self:itemName(row.item)), row.quantity, state)
            end
            widget:SetText(label)
        end
        widget:SetShown(row ~= nil)
    end
end

function View:refreshDetail()
    local selection = self.selected
    local order = selection and self.service:get(selection.owner, selection.id)
    if not order or not self.core.roster.members[order.owner] then
        self:show("board")
        return
    end
    local now = self.core.platform:serverTime()
    local state = Order.state(order, now)
    local lines = {
        L.craftOrderRow:format(display(self:itemName(order.item)), order.quantity, L.craftStates[state]),
        L.craftScope:format(order.target and L.craftPersonal or L.craftPublic),
        L.craftMethodLine:format(L.craftMethods[order.method]),
        L.craftIssuer:format(display(self:name(order.owner))),
        L.craftDue:format(addon.CalendarDate.formatRome(Order.workUntil(order))),
        L.craftAmounts:format(order.sent, order.received, order.quantity),
    }
    local candidate = order.owner == self.core.character and self.service:candidate(order)
    local pending = self.service:pendingFor(order)
    if order.assignee then
        lines[#lines + 1] = L.craftAssignee:format(display(self:name(order.assignee)))
        if Order.open(order, now) and not self.service:eligible(order.assignee, order) then
            lines[#lines + 1] = L.craftNoEligibility
        end
    elseif candidate then
        lines[#lines + 1] = L.craftProvisional:format(display(self:name(candidate)))
    elseif pending then
        lines[#lines + 1] = pending.action == "claim" and L.craftPendingClaim or L.craftAwaiting
    elseif order.target then
        lines[#lines + 1] = L.craftTarget:format(display(self:name(order.target)))
    end
    if order.reason ~= "" then
        lines[#lines + 1] = display(order.reason)
    end
    if order.notes ~= "" then
        lines[#lines + 1] = display(order.notes)
    end
    for _, row in ipairs(order.materials) do
        lines[#lines + 1] = L.craftMaterialRow:format(
            display(self:itemName(row.item)),
            row.promised,
            row.needed,
            row.received,
            row.returned
        )
    end
    local material = self.selectedMaterial and order.materials[self.selectedMaterial]
    self.material:SetShown(#order.materials > 0)
    Picker.caption(self.material, material and display(self:itemName(material.item)) or L.craftMaterialInput)
    if
        (state == "cancelled" or state == "expired" or not order.assignee)
        and Order.materialBalance(order) > 0
    then
        lines[#lines + 1] = L.craftMaterialsOutstanding:format(
            Order.materialBalance(order),
            display(self:name(order.materialHolder))
        )
    end
    self.canCopyReference = order.assignee
            and (order.assignee == self.core.character or order.owner == self.core.character)
        or order.materialHolder == self.core.character
    if not self.canCopyReference and self.copyingReference then
        self.reference:ClearFocus()
    end
    self.copyReference:SetShown(self.canCopyReference and not self.copyingReference)
    self.reference:SetShown(self.canCopyReference and self.copyingReference == true)
    local outcome = self.service:deliveryOutcome(order)
    if pending and pending.evidence then
        lines[#lines + 1] = L.craftEvidencePending
    elseif outcome then
        lines[#lines + 1] = L.craftEvidenceOutcomes[outcome]
    end
    if #self.service:deliverySuggestions(order) > 0 then
        lines[#lines + 1] = L.craftObservation
    end
    local ownHistory = order.owner == self.core.character
        and (#(order.history or {}) > 0 or #(order.auditHistory or {}) > 0)
    self.historyButton:SetShown(ownHistory or (not order.target and self:canViewAudit()))
    if order.lastAction then
        lines[#lines + 1] = L.craftEvidence:format(L.craftActionNames[order.lastAction])
    end
    self.detailPages = math.max(1, math.ceil(#lines / 11))
    self.detailPage = math.min(self.detailPage, self.detailPages)
    self.detailNext:SetShown(self.detailPages > 1)
    local from = (self.detailPage - 1) * 11 + 1
    self.detailBody:SetText(table.concat(lines, "\n", from, math.min(from + 10, #lines)))
end

function View:refresh()
    local ready = self.core:verified()
    self.waiting:SetShown(not ready)
    for name, section in pairs(self.groups) do
        if name ~= "board" and name ~= "catalog" then
            section:SetShown(ready and name == self.screen)
        end
    end
    self.groups.board:SetShown(ready and (self.screen == "board" or self.screen == "catalog"))
    if not ready then
        return
    end
    self.service:touch()
    if self.screen == "board" or self.screen == "catalog" then
        self:refreshList()
    elseif self.screen == "create" then
        self.itemChoice:SetText(self.formItem and display(self:itemName(self.formItem)) or L.pickerItem)
        Picker.caption(
            self.professionChoice,
            self.professionName and display(self.professionName) or L.craftCreateProfession
        )
        self.materialChoice:SetText(L.craftMaterialCount:format(#self.formMaterials))
        self.durationButton:SetText(L.craftDurations[self.duration])
        self.methodButton:SetText(L.craftMethods[self.method])
        self.createScope:SetText(
            L.craftScope:format(self.target and display(self:name(self.target)) or L.craftPublic)
                .. (self.partialMaterials and ("\n" .. L.craftPartialMaterials) or "")
        )
    elseif self.screen == "materials" then
        self.materialEmpty:SetShown(#self.formMaterials == 0)
        for index, buttonRow in ipairs(self.materialRows) do
            local row = self.formMaterials[index]
            buttonRow:SetShown(row ~= nil)
            if row then
                buttonRow:SetText(
                    L.craftMaterialDraft:format(display(self:itemName(row.item)), row.needed, row.promised)
                )
            end
        end
        self.materialEditor:SetShown(self.materialEditItem ~= nil)
        self.materialRemove:SetShown(self.materialEditIndex ~= nil)
        self.materialTitle:SetText(
            self.materialEditItem and display(self:itemName(self.materialEditItem)) or ""
        )
    elseif self.screen == "detail" then
        self:refreshDetail()
    elseif self.screen == "registration" then
        local profile = self.core.profiles:localProfile(self.core.character)
        local skills = profile and profile.professions and profile.professions.values or {}
        self.registrationEmpty:SetShown(#skills == 0)
        for index, row in ipairs(self.regRows) do
            local skill = skills[index]
            row.skill = skill and skill.id
            row.pane:SetShown(skill ~= nil)
            if skill then
                local active = self.service:registered(self.core.character, skill.id)
                row.label:SetText(
                    L.craftRegistrationLine:format(
                        display(skill.name),
                        active and L.craftActive or L.craftInactive
                    )
                )
                row.toggle:SetText(active and L.craftRegisterOff or L.craftRegisterOn)
            end
        end
    elseif self.screen == "recipe" then
        self:refreshRecipe()
    elseif self.screen == "history" then
        self:refreshHistory()
    end
end

function View:refreshRecipe()
    local row = self.selectedRecipe
    local lines = {
        display(row.name),
        display(row.professionName),
        display(row.member),
        L.craftRecipeKnown:format(date(L.profileDateFormat, row.observedAt)),
    }
    local output = row.output
    if row.item and output then
        local range = output.minimum == output.maximum and tostring(output.minimum)
            or ("%d–%d"):format(output.minimum, output.maximum)
        lines[#lines + 1] = L.craftRecipeOutput:format(display(self:itemName(row.item)), range)
    else
        lines[#lines + 1] = L.craftResultUnseen
    end
    if output and output.materials then
        lines[#lines + 1] = L.craftRecipeMaterials
        for _, ingredient in ipairs(output.materials) do
            local names = {}
            for _, option in ipairs(ingredient.options) do
                names[#names + 1] = option.currency and L.craftRecipeCurrency:format(option.id)
                    or display(self:itemName(option.id))
            end
            lines[#lines + 1] = L.craftRecipeReagent:format(ingredient.quantity, table.concat(names, " / "))
        end
    end
    if output and output.requirements then
        lines[#lines + 1] = L.craftRecipeRequirements
        for _, requirement in ipairs(output.requirements) do
            lines[#lines + 1] = display(requirement.name)
        end
    end
    if not output or not output.materials or not output.requirements then
        lines[#lines + 1] = L.craftRecipeMissingMetadata
    end
    self.recipePages = math.max(1, math.ceil(#lines / 10))
    self.page = math.min(self.page, self.recipePages)
    local from = (self.page - 1) * 10 + 1
    self.recipeBody:SetText(table.concat(lines, "\n", from, math.min(from + 9, #lines)))
    self.recipeNext:SetShown(self.recipePages > 1)
    self.recipeCompare:SetEnabled(row.item ~= nil)
    self.recipePublic:SetEnabled(row.item ~= nil)
    self.recipePersonal:SetEnabled(row.item ~= nil and row.registered and row.guid ~= self.core.character)
end

function View:refreshHistory()
    local selection = self.selected
    local order = selection and self.service:get(selection.owner, selection.id)
    if not order then
        self:show("board")
        return
    end
    if self.core.rosterStaleAt then
        self.historyRetry:Hide()
        return
    end
    local entries, status = Audit.entries(self.service, order)
    if status == "unavailable" then
        self:show("detail")
        return
    end
    self.historyRetry:SetShown(order.owner ~= self.core.character and status == "craftAuditRetry")
    if not entries then
        self.historyNext:Hide()
        self.historyBody:SetText(L[status])
        return
    end
    self.historyPages = math.max(1, math.ceil(#entries / PAGE_SIZE))
    self.page = math.min(self.page, self.historyPages)
    local lines = { #entries > 0 and L.craftHistory or L.craftAuditEmpty }
    local first = #entries - (self.page - 1) * PAGE_SIZE
    for index = first, math.max(1, first - PAGE_SIZE + 1), -1 do
        local entry = entries[index]
        local action = L.craftActionNames[entry.action]
        local material = order.materials[entry.row]
        if material then
            action = action .. " · " .. display(self:itemName(material.item))
        end
        lines[#lines + 1] = L.craftHistoryRow:format(
            date(L.profileDateFormat, entry.at),
            display(self:name(entry.actor)),
            action,
            entry.quantity,
            L.craftObservationMethods[entry.source]
        )
    end
    self.historyBody:SetText(table.concat(lines, "\n"))
    self.historyNext:SetShown(self.historyPages > 1)
end
