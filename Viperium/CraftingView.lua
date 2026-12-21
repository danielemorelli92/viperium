local _, addon = ...
local L, Order, Audit, Theme = addon.L, addon.Order, addon.OrderAudit, addon.Theme
local colors = Theme.colors
local button, display, printLine = addon.Widgets.button, addon.Widgets.display, addon.Widgets.printLine
local Names, Picker = addon.NameCatalog, addon.NamePicker
local View = {}
View.__index = View
addon.CraftingView = View
local historyPageSize = 8
local recipeProfessions = {
    [129] = true,
    [164] = true,
    [165] = true,
    [171] = true,
    [185] = true,
    [186] = true,
    [197] = true,
    [202] = true,
    [333] = true,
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

local function card(parent)
    local section = CreateFrame("Frame", nil, parent)
    Theme.rectangle(section, colors.surface):SetAllPoints()
    Theme.outline(section, colors.divider)
    return section
end

function View.new(core, parent, heading, openUpgrade)
    if not addon.pageAvailable("crafting") then
        return
    end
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
    local initialWidth, initialHeight = pane:GetWidth(), pane:GetHeight()
    self:layout(
        initialWidth and initialWidth > 0 and initialWidth or 465,
        initialHeight and initialHeight > 0 and initialHeight or 355
    )
    pane:HookScript("OnSizeChanged", function(_, width, height)
        if width > 0 and height > 0 then
            self:layout(width, height)
        end
    end)
    return self
end

function View:show(screen, page)
    if not addon.pageAvailable("crafting") then
        return
    end
    self.picker:close()
    self.screen, self.page, self.confirmPublic = screen, page or 1, nil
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
    if not addon.pageAvailable("crafting") then
        return
    end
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
    if not addon.pageAvailable("crafting") then
        return
    end
    if not row then
        self:chooseRecipe("board")
        return
    end
    self.target = personal and row.guid or nil
    local form = self.inputs
    form.quantity:SetText("1")
    form.notes:SetText("")
    self.method, self.duration = 0, Order.defaultDuration
    self:applyRecipe(row, false)
    self:show("create")
end

function View:applyRecipe(row, preserve)
    if
        not preserve
        or self.formItem ~= row.item
        or self.formRecipe ~= row.recipe
        or self.formProfession ~= row.profession
    then
        self.formMaterials, self.materialsModified = {}, false
    end
    self.formItem, self.formRecipe, self.formProfession = row.item, row.recipe, row.profession
    self.formProfessionName, self.formRecipeName = row.professionName, row.name
    self.recipeOutput, self.partialMaterials = row.output, nil
    self:setStatus(nil)
    self:scaleMaterials()
end

function View:chooseRecipe(returnTo)
    self.recipeReturn = returnTo
    self.board:reset(returnTo == "create" and self.target or nil, true)
    self:show("choose")
end

function View:selectListing(row)
    if not row then
        return
    end
    if self.screen == "choose" then
        if self.recipeReturn == "create" then
            self:applyRecipe(row, true)
            self:show("create")
        else
            self:openForm(row)
        end
    elseif self.screen == "catalog" then
        self.selectedRecipe, self.recipeListPage = row, self.page
        self:show("recipe")
    else
        self:selectOrder(row)
    end
end

function View:forMember(guid)
    if not addon.pageAvailable("crafting") then
        return
    end
    self.board:reset(guid, false)
    self:show("catalog")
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
        item = self.formItem and tostring(self.formItem) or "",
        recipe = self.formRecipe or 0,
        profession = self.formProfession or 0,
        quantity = tonumber(f.quantity:GetText()),
        reason = "",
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

function View:chooseMaterial(callback)
    self.picker:open(L.craftMaterialInput, function(query)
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
    control(parent, L.calendarBack, 90, 0, -38, function()
        self.materialEditItem = nil
        self:show("create")
    end)
    control(parent, L.craftAddMaterial, 155, 99, -38, function()
        self:chooseMaterial(function(item)
            for i, row in ipairs(self.formMaterials) do
                if row.item == item.id then
                    self:editMaterial(i)
                    return
                end
            end
            self:editMaterial(nil, item.id)
        end)
    end)
    self.materialEmpty = text(parent, 2, -75)
    self.materialEmpty:SetText(L.craftNoMaterials)
    self.materialRows = {}
    for index = 1, Order.maxMaterials do
        local row = control(parent, "", 430, 0, -70 - (index - 1) * 23, function()
            self:editMaterial(index)
        end)
        row:SetHeight(22)
        addon.Widgets.span(row, parent, 0, -70 - (index - 1) * 23, 0)
        self.materialRows[index] = row
    end
    local editPane = group(parent)
    self.materialEditor, self.materialTitle = editPane, text(editPane, 0, -260)
    self.materialNeeded = edit(editPane, L.craftMaterialNeeded, 88, 0, -281, 5)
    self.materialPromised = edit(editPane, L.craftMaterialPromised, 88, 102, -281, 5)
    control(editPane, L.craftSaveMaterial, 122, 200, -295, function()
        self:saveMaterial()
    end)
    self.materialRemove = control(editPane, L.lootRemove, 100, 331, -295, function()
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

function View:buildDraft(pane)
    local details, options = card(pane), card(pane)
    self.draftDetails, self.draftOptions = details, options
    self.itemChoice = Theme.button(details, L.craftChooseRecipe, 170, 32, function()
        self:chooseRecipe("create")
    end)
    addon.Widgets.span(self.itemChoice, details, 12, -12, 12)
    self.createScope = Theme.label(details, "GameFontHighlightSmall", colors.muted)
    self.createScope:SetPoint("TOPLEFT", 12, -52)
    self.createScope:SetPoint("TOPRIGHT", -12, -52)
    self.createScope:SetWordWrap(false)
    self.inputs = {
        quantity = edit(options, L.craftCreateQty, 55, 12, -12, 5),
        notes = edit(details, L.craftCreateNotes, nil, 12, -77, 100),
    }
    if self.inputs.notes.SetMaxBytes then
        self.inputs.notes:SetMaxBytes(100)
    end
    self.inputs.notes:SetPoint("TOPRIGHT", -12, -91)
    self.inputs.quantity:SetScript("OnTextChanged", function()
        self:scaleMaterials()
    end)
    self.durationLabel = text(options, 88, -12, "GameFontNormalSmall")
    self.durationLabel:SetText(L.craftCreateDuration)
    self.methodLabel = text(options, 200, -12, "GameFontNormalSmall")
    self.methodLabel:SetText(L.craftCreateMethod)
    self.durationButton = Picker.dropdown(
        options,
        L.craftDurations[Order.defaultDuration],
        112,
        88,
        -26,
        function(_, menu)
            for index, label in ipairs(L.craftDurations) do
                menu:CreateRadio(label, function(value)
                    return self.duration == value
                end, function(value)
                    self.duration = value
                    self:refresh()
                end, index)
            end
        end
    )
    self.methodButton = Picker.dropdown(options, L.craftMethods[0], 120, 200, -26, function(_, menu)
        for index = 0, 2 do
            menu:CreateRadio(L.craftMethods[index], function(value)
                return self.method == value
            end, function(value)
                self.method = value
                self:refresh()
            end, index)
        end
    end)
    self.materialChoice = Theme.button(options, L.craftCreateMaterials, 190, 25, function()
        self.materialEditItem = nil
        self:show("materials")
    end)
    addon.Widgets.span(self.materialChoice, options, 12, -61, 12)
    self.materialStatus = Theme.label(options, "GameFontHighlightSmall", colors.gold)
    self.materialStatus:SetPoint("TOPLEFT", 12, -93)
    self.materialStatus:SetPoint("TOPRIGHT", -12, -93)
    self.materialStatus:SetWordWrap(true)
    local submit = Theme.primaryButton(pane, L.craftCreateSubmit, 145, function()
        self:submit()
    end)
    submit:SetPoint("BOTTOMRIGHT")
    local back = button(pane, L.craftBack, 86, function()
        self:show("board")
    end)
    back:SetPoint("BOTTOMLEFT", 0, 5)
end

function View:layout(width, height)
    local split = width >= 640
    local details, options = self.draftDetails, self.draftOptions
    local left = split and math.floor(width * 0.53) or width
    local right = split and (width - left - 12) or width
    details:ClearAllPoints()
    details:SetPoint("TOPLEFT", 0, -39)
    details:SetSize(left, 127)
    options:ClearAllPoints()
    options:SetPoint("TOPLEFT", split and (left + 12) or 0, split and -39 or -176)
    options:SetSize(right, 127)
    local step = math.floor((right - 110) / 2)
    self.durationButton:SetWidth(step)
    self.methodButton:SetWidth(right - 100 - step)
    self.methodLabel:ClearAllPoints()
    self.methodLabel:SetPoint("TOPLEFT", 94 + step, -12)
    self.methodButton:ClearAllPoints()
    self.methodButton:SetPoint("TOPLEFT", 94 + step, -26)
    self.board:resize(height)
end

function View:build()
    local pane = self.pane
    local function tab(caption, width, x, callback)
        local widget = Theme.tab(pane, caption, width, callback)
        widget:SetPoint("TOPLEFT", x, 0)
        return widget
    end
    self.tabs = {
        board = tab(L.craftBoard, 97, 0, function()
            self:show("board")
        end),
        catalog = tab(L.craftCatalog, 134, 103, function()
            self:forMember()
        end),
        registration = tab(L.craftRegistration, 134, 243, function()
            self:show("registration")
        end),
    }
    local divider = Theme.rectangle(pane, colors.divider)
    divider:SetPoint("TOPLEFT", 0, -30)
    divider:SetPoint("TOPRIGHT", 0, -30)
    divider:SetHeight(1)
    self.status = Theme.label(pane, "GameFontHighlightSmall", colors.gold)
    self.status:SetPoint("BOTTOMLEFT", 100, 8)
    self.status:SetPoint("BOTTOMRIGHT", -154, 8)
    self.status:SetWordWrap(true)
    local list, create, detail, registration, recipe, history =
        group(pane), group(pane), group(pane), group(pane), group(pane), group(pane)
    self.groups = {
        board = list,
        create = create,
        detail = detail,
        registration = registration,
        recipe = recipe,
        history = history,
    }
    self.board = addon.CraftingBoardView.new(self, list)
    self:buildDraft(create)
    self.groups.materials = group(pane)
    self:buildMaterials(self.groups.materials)
    local detailPanel = card(detail)
    detailPanel:SetPoint("TOPLEFT", 0, -39)
    detailPanel:SetPoint("BOTTOMRIGHT", 0, 110)
    self.detailRole = Theme.label(detailPanel, "GameFontHighlightSmall", colors.mint)
    self.detailRole:SetPoint("TOPLEFT", 12, -9)
    self.detailTitle = Theme.label(detailPanel, "GameFontNormalLarge", colors.text)
    self.detailTitle:SetPoint("TOPLEFT", 12, -24)
    self.detailTitle:SetPoint("TOPRIGHT", -161, -24)
    self.detailTitle:SetWordWrap(false)
    self.detailPrimary = Theme.primaryButton(detailPanel, L.craftTakeOrder, 144, function()
        local order = self.selected and self.service:get(self.selected.owner, self.selected.id)
        if order then
            if self.detailAction == "claim" then
                self:run("claim")
            elseif self.detailAction == "mail" then
                self:setStatus(self.service:draftMail(order))
                self:refresh()
            end
        end
    end)
    self.detailPrimary:SetPoint("TOPRIGHT", -10, -9)
    self.detailBody = Theme.label(detailPanel, "GameFontHighlight", colors.text)
    self.detailBody:SetPoint("TOPLEFT", 12, -48)
    self.detailBody:SetPoint("BOTTOMRIGHT", -12, 8)
    self.detailBody:SetJustifyV("TOP")
    local footer = CreateFrame("Frame", nil, detail)
    footer:SetPoint("BOTTOMLEFT", 0, 11)
    footer:SetPoint("BOTTOMRIGHT", 0, 11)
    footer:SetHeight(91)
    self.detailNext = control(footer, L.craftMoreDetails, 118, 0, -2, function()
        self.detailPage = self.detailPage % self.detailPages + 1
        self:refresh()
    end)
    self.historyButton = control(footer, L.craftHistory, 145, 128, -2, function()
        local selection = self.selected
        local order = selection and self.service:get(selection.owner, selection.id)
        if order and order.owner ~= self.core.character then
            self:setStatus(Audit.request(self.service, order))
        end
        self:show("history")
    end)
    local historyPanel = card(history)
    historyPanel:SetPoint("TOPLEFT", 0, -39)
    historyPanel:SetPoint("BOTTOMRIGHT", 0, 49)
    self.historyBody = Theme.label(historyPanel, "GameFontHighlight", colors.text)
    self.historyBody:SetPoint("TOPLEFT", 12, -10)
    self.historyBody:SetPoint("BOTTOMRIGHT", -12, 8)
    self.historyBody:SetJustifyV("TOP")
    self.historyNext = button(history, L.craftMoreDetails, 118, function()
        self.page = self.page % self.historyPages + 1
        self:refresh()
    end)
    self.historyNext:SetPoint("BOTTOMRIGHT")
    local closeHistory = button(history, L.craftBack, 94, function()
        self:show("detail")
    end)
    closeHistory:SetPoint("BOTTOMLEFT")
    self.historyRetry = button(history, L.craftAuditRefresh, 144, function()
        local key = self.selected
        local order = key and self.service:get(key.owner, key.id)
        if order then
            self:setStatus(Audit.request(self.service, order))
            self:refresh()
        end
    end)
    self.historyRetry:SetPoint("BOTTOMRIGHT", -126, 0)
    self.copyReference = control(footer, L.craftCopyReference, 140, 280, -2, function()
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
    local reference = CreateFrame("EditBox", nil, footer, "InputBoxTemplate")
    reference:SetPoint("TOPLEFT", 284, -3)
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
    self.quantity = edit(footer, L.craftAmountInput, 65, 0, -37, 5)
    self.material = control(footer, L.craftMaterialInput, 137, 82, -50, function()
        local key = self.selected
        local order = key and self.service:get(key.owner, key.id)
        local choices = {}
        for index, row in ipairs(order and order.materials or {}) do
            choices[#choices + 1] = {
                id = row.item,
                item = true,
                name = self:itemName(row.item),
                index = index,
            }
        end
        self.picker:open(L.craftMaterialInput, function(query)
            return Names.results(choices, query)
        end, function(row)
            self.selectedMaterial = row.index
            self:refresh()
        end)
    end)
    local actions = CreateFrame("DropdownButton", nil, footer, "WowStyle1DropdownTemplate")
    actions:SetPoint("TOPLEFT", 225, -50)
    actions:SetSize(135, 22)
    actions:SetDefaultText(L.craftActions)
    actions:SetupMenu(function(_, menu)
        self:orderMenu(menu)
    end)
    local closeDetail = button(footer, L.craftBack, 85, function()
        self:show("board")
    end)
    closeDetail:SetPoint("TOPRIGHT", 0, -50)
    local recipePanel = card(recipe)
    recipePanel:SetPoint("TOPLEFT", 0, -39)
    recipePanel:SetPoint("BOTTOMRIGHT", 0, 89)
    self.recipeBody = Theme.label(recipePanel, "GameFontHighlight", colors.text)
    self.recipeBody:SetPoint("TOPLEFT", 12, -10)
    self.recipeBody:SetPoint("BOTTOMRIGHT", -12, 8)
    self.recipeBody:SetJustifyV("TOP")
    self.recipeNext = button(recipe, L.craftMoreDetails, 118, function()
        self.page = self.page % self.recipePages + 1
        self:refresh()
    end)
    self.recipeNext:SetPoint("BOTTOMLEFT", 0, 52)
    self.recipePublic = Theme.primaryButton(recipe, L.craftNew, 140, function()
        self:openForm(self.selectedRecipe)
    end)
    self.recipePublic:SetPoint("BOTTOMRIGHT")
    self.recipePersonal = button(recipe, L.craftPersonalWith, 145, function()
        self:openForm(self.selectedRecipe, true)
    end)
    self.recipePersonal:SetPoint("BOTTOMRIGHT", -149, 5)
    self.recipeCompare = button(recipe, L.upgradeCompare, 112, function()
        self.openUpgrade(self.selectedRecipe)
    end)
    self.recipeCompare:SetPoint("BOTTOMRIGHT", 0, 52)
    local closeRecipe = button(recipe, L.craftBack, 85, function()
        self:show("catalog", self.recipeListPage)
    end)
    closeRecipe:SetPoint("BOTTOMLEFT", 0, 5)

    local intro = Theme.label(registration, "GameFontHighlight", colors.muted)
    addon.Widgets.span(intro, registration, 4, -40, 4)
    intro:SetWordWrap(true)
    intro:SetText(L.craftRegistrationIntro)
    local scroll = CreateFrame("ScrollFrame", nil, registration, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", -4, -10)
    scroll:SetPoint("BOTTOMRIGHT", -25, 28)
    local professions = CreateFrame("Frame", nil, scroll)
    professions:SetSize(1, 1)
    scroll:SetScrollChild(professions)
    scroll:HookScript("OnSizeChanged", function(_, width)
        if width > 0 then
            professions:SetWidth(width)
        end
    end)
    self.registrationList = professions
    self.regRows = {}
    for index = 1, 7 do
        local offset = -(index - 1) * 39
        local row = card(professions)
        row:SetPoint("TOPLEFT", 0, offset)
        row:SetPoint("TOPRIGHT", 0, offset)
        row:SetHeight(35)
        local label = Theme.label(row, "GameFontHighlight", colors.text)
        label:SetPoint("LEFT", 12, 0)
        label:SetPoint("RIGHT", -158, 0)
        label:SetWordWrap(false)
        local hint = Theme.label(row, "GameFontHighlightSmall", colors.gold)
        hint:SetPoint("BOTTOMLEFT", 12, 4)
        hint:SetPoint("BOTTOMRIGHT", -158, 4)
        hint:SetWordWrap(false)
        hint:SetText(L.craftRegistrationScan)
        local toggle = button(row, "", 132, function()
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
        toggle:SetPoint("RIGHT", -8, 0)
        self.regRows[index] = { pane = row, label = label, hint = hint, toggle = toggle }
    end
    self.registrationEmpty = text(professions, 4, -2)
    self.registrationEmpty:SetPoint("TOPRIGHT", -4, -2)
    self.registrationEmpty:SetWordWrap(true)
    self.registrationEmpty:SetText(L.craftNoProfession)
    self.waiting = text(pane, 0, -48)
    self.waiting:SetText(L.craftWaitingRoster)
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
    local owner, artisan = order.owner == self.core.character, order.assignee == self.core.character
    local candidate = owner and self.service:candidate(order)
    local pending = self.service:pendingFor(order)
    Theme.setText(
        self.detailRole,
        owner and L.craftAsRequester or artisan and L.craftAsArtisan or L.craftBoard
    )
    Theme.setText(
        self.detailTitle,
        L.craftOrderRow:format(display(self:itemName(order.item)), order.quantity, L.craftStates[state])
    )
    local canClaim = not owner
        and not pending
        and state == "open"
        and self.service:eligible(self.core.character, order)
        and not self.service:publicClaim(order, now)
    self.detailAction = canClaim and "claim" or artisan and self.service:canDraft(order) and "mail" or nil
    self.detailPrimary:SetShown(self.detailAction ~= nil)
    Theme.setText(self.detailPrimary, self.detailAction == "mail" and L.craftDraftMail or L.craftTakeOrder)
    local lines = {}
    if owner then
        lines[#lines + 1] = L.craftAmounts:format(order.sent, order.received, order.quantity)
    else
        lines[#lines + 1] = L.craftIssuer:format(display(self:name(order.owner)))
    end
    if order.assignee then
        if not artisan then
            lines[#lines + 1] = L.craftAssignee:format(display(self:name(order.assignee)))
        end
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
    lines[#lines + 1] = L.craftMethodLine:format(L.craftMethods[order.method])
    if order.sent > order.received and order.lastAction == "sent" then
        lines[#lines + 1] = L.craftDispatchedAt:format(addon.CalendarDate.formatRome(order.changed))
    end
    if Order.open(order, now) then
        lines[#lines + 1] = L.craftDue:format(addon.CalendarDate.formatRome(Order.workUntil(order)))
    end
    if order.notes ~= "" then
        lines[#lines + 1] = L.craftOrderNote:format(display(order.notes))
    end
    if #order.materials > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = artisan and L.craftArtisanMaterials or L.craftRequesterMaterials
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
    Theme.setText(self.material, material and display(self:itemName(material.item)) or L.craftMaterialInput)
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
    self.detailPages = math.max(1, math.ceil(#lines / 9))
    self.detailPage = math.min(self.detailPage, self.detailPages)
    self.detailNext:SetShown(self.detailPages > 1)
    local from = (self.detailPage - 1) * 9 + 1
    self.detailBody:SetText(table.concat(lines, "\n", from, math.min(from + 8, #lines)))
end

function View:refresh()
    if not addon.pageAvailable("crafting") then
        return
    end
    local ready = self.core:verified()
    self.waiting:SetShown(not ready)
    for name, section in pairs(self.groups) do
        if name ~= "board" then
            section:SetShown(ready and name == self.screen)
        end
    end
    local screen = self.screen
    local board = screen == "board" or screen == "catalog" or screen == "choose"
    self.groups.board:SetShown(ready and board)
    local selected = screen == "registration" and "registration"
        or (screen == "catalog" or screen == "recipe") and "catalog"
        or "board"
    for key, tab in pairs(self.tabs) do
        Theme.selectTab(tab, key == selected)
        tab:SetEnabled(ready)
    end
    if not ready then
        return
    end
    self.service:touch()
    if board then
        self.board:refresh()
    elseif self.screen == "create" then
        self.itemChoice:SetText(display(self.formRecipeName or L.craftChooseRecipe))
        self.materialChoice:SetText(L.craftMaterialCount:format(#self.formMaterials))
        Picker.caption(self.durationButton, L.craftDurations[self.duration])
        Picker.caption(self.methodButton, L.craftMethods[self.method])
        self.createScope:SetText(
            display(self.formProfessionName or L.none)
                .. " · "
                .. (self.target and L.craftTarget:format(display(self:name(self.target))) or L.craftPublic)
        )
        self.materialStatus:SetText(self.partialMaterials and L.craftPartialMaterials or "")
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
        self.registrationList:SetHeight(math.max(39, math.min(#skills, #self.regRows) * 39))
        self.registrationEmpty:SetShown(#skills == 0)
        for index, row in ipairs(self.regRows) do
            local skill = skills[index]
            row.skill = skill and skill.id
            row.pane:SetShown(skill ~= nil)
            if skill then
                local active = self.service:registered(self.core.character, skill.id)
                local needsScan = active
                    and recipeProfessions[skill.id]
                    and not (profile.recipes or {})[skill.id]
                row.hint:SetShown(needsScan == true)
                row.label:SetPoint("LEFT", 12, needsScan and 6 or 0)
                row.label:SetPoint("RIGHT", -158, needsScan and 6 or 0)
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
    self.recipePublic:SetEnabled(row.item ~= nil and self.service:hasSupplier(row))
    self.recipePersonal:SetEnabled(row.guid ~= self.core.character and self.service:eligible(row.guid, row))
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
    self.historyPages = math.max(1, math.ceil(#entries / historyPageSize))
    self.page = math.min(self.page, self.historyPages)
    local lines = { #entries > 0 and L.craftHistory or L.craftAuditEmpty }
    local first = #entries - (self.page - 1) * historyPageSize
    for index = first, math.max(1, first - historyPageSize + 1), -1 do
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
