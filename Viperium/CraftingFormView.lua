-- Order draft form, material editor and recipe detail panes of the crafting view.
local _, addon = ...
local L, Order, Theme = addon.L, addon.Order, addon.Theme
local colors = Theme.colors
local button, display = addon.Widgets.button, addon.Widgets.display
local Names, Picker = addon.NameCatalog, addon.NamePicker
local View = addon.CraftingView
local ui = View.ui
local text, edit, control, group, card = ui.text, ui.edit, ui.control, ui.group, ui.card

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
        or self.formService ~= row.service
    then
        self.formMaterials, self.materialsModified = {}, false
    end
    self.formItem, self.formRecipe, self.formProfession = row.item, row.recipe, row.profession
    self.formService = row.service
    if row.service then
        self.method = 1
    end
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
        service = self.formService,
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

function View:refreshCreate()
    self.itemChoice:SetText(display(self.formRecipeName or L.craftChooseRecipe))
    self.materialChoice:SetText(L.craftMaterialCount:format(#self.formMaterials))
    Picker.caption(self.durationButton, L.craftDurations[self.duration])
    Picker.caption(
        self.methodButton,
        self.formService and L.craftServiceMethod or L.craftMethods[self.method]
    )
    self.methodButton:SetEnabled(not self.formService)
    self.createScope:SetText(
        display(self.formProfessionName or L.none)
            .. (self.formService and (" · " .. L.craftServiceLabel) or "")
            .. " · "
            .. (self.target and L.craftTarget:format(display(self:name(self.target))) or L.craftPublic)
    )
    self.materialStatus:SetText(self.partialMaterials and L.craftPartialMaterials or "")
end

function View:refreshMaterials()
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
    self.materialTitle:SetText(self.materialEditItem and display(self:itemName(self.materialEditItem)) or "")
end

function View:buildRecipe(recipe)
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
    if row.service then
        lines[#lines + 1] = L.craftRecipeService
    elseif row.item and output then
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
    self.recipePublic:SetEnabled((row.item ~= nil or row.service == true) and self.service:hasSupplier(row))
    self.recipePersonal:SetEnabled(row.guid ~= self.core.character and self.service:eligible(row.guid, row))
end
