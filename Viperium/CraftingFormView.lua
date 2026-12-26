-- New order form, material editor and recipe detail of the crafting view.
local _, addon = ...
local L, Order, Theme = addon.L, addon.Order, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes
local display = addon.Widgets.display
local Names, Picker = addon.NameCatalog, addon.NamePicker
local View = addon.CraftingView
local ui = View.ui
local materialHeight, sideMin, sideMax = 66, 230, 340

function View:openForm(row, personal)
    if not addon.pageAvailable("crafting") then
        return
    end
    if not row then
        self:chooseRecipe("board")
        return
    end
    self:need("create")
    self.target = personal and row.guid or nil
    local form = self.inputs
    form.quantity:SetText("1")
    form.notes:SetText("")
    self.method, self.duration = 0, Order.defaultDuration
    self:applyRecipe(row, false)
    self:show("create")
end

function View:applyRecipe(row, preserve)
    self:need("create")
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
    self.formProfessionName, self.formRecipeName = row.professionName, addon.GameNames.recipe(row.name)
    self.recipeOutput, self.partialMaterials = row.output, nil
    self.supplierRows = nil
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

-- Artisans in the guild able to craft the chosen recipe: counted, never named
-- on the form; the names only feed the personal order picker.
function View:suppliers()
    if self.supplierRows then
        return self.supplierRows
    end
    local core, service, rows = self.core, self.service, {}
    local data = service:data(false)
    local wanted = {
        profession = self.formProfession or 0,
        recipe = self.formRecipe or 0,
        item = self.formItem,
        service = self.formService,
    }
    if self.formRecipe then
        for guid in pairs(data and data.artisans or {}) do
            local member = core.roster.members[guid]
            if guid ~= core.character and member and service:eligible(guid, wanted) then
                rows[#rows + 1] = {
                    id = guid,
                    name = member.target or L.none,
                    online = member.presence == "memberStatusOnline",
                }
            end
        end
    end
    self.supplierRows = rows
    return rows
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

function View:addMaterial()
    self:chooseMaterial(function(item)
        for i, row in ipairs(self.formMaterials) do
            if row.item == item.id then
                self:editMaterial(i)
                return
            end
        end
        self:editMaterial(nil, item.id)
    end)
end

function View:editMaterial(index, item)
    local row = index and self.formMaterials[index]
    self:need("materials")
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
    self:show("create")
end

function View:buildMaterials(parent)
    local crumb = ui.breadcrumb(parent, function()
        self.materialEditItem = nil
        self:show("create")
    end)
    Theme.setLink(crumb.back, L.craftCrumbNewOrder)
    crumb.place:SetText(L.craftCreateMaterials)
    local panel = Theme.panel(parent, L.craftCreateMaterials)
    panel:SetPoint("TOPLEFT", 0, -40)
    panel:SetPoint("BOTTOMRIGHT", 0, 22)
    local body = panel.body
    local add = Theme.link(panel.header, L.craftAddMaterial, function()
        self:addMaterial()
    end)
    add:SetPoint("RIGHT", -sizes.panelPadding, 0)
    self.materialEmpty = ui.text(body, "body", colors.muted)
    self.materialEmpty:SetPoint("TOPLEFT", 0, -2)
    self.materialEmpty:SetText(L.craftNoMaterials)
    self.materialList = {}
    for index = 1, Order.maxMaterials do
        local row = Theme.tableRow(body, function()
            self:editMaterial(index)
        end)
        row:SetHeight(30)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 30)
        row:SetPoint("TOPRIGHT", 0, -(index - 1) * 30)
        row.slot = Theme.itemSlot(row, 22)
        row.slot:SetPoint("LEFT", 4, 0)
        row.label = ui.text(row, "body", colors.text)
        row.label:SetPoint("LEFT", 34, 0)
        row.label:SetPoint("RIGHT", -8, 0)
        row.label:SetWordWrap(false)
        row:SetFontString(row.label)
        self.materialList[index] = row
    end
    local editPane = CreateFrame("Frame", nil, body)
    editPane:SetPoint("BOTTOMLEFT")
    editPane:SetPoint("BOTTOMRIGHT")
    editPane:SetHeight(64)
    Theme.line(editPane, "TOP", colors.divider)
    self.materialEditor = editPane
    self.materialTitle = ui.text(editPane, "body", colors.goldTitle)
    self.materialTitle:SetPoint("TOPLEFT", 0, -10)
    local neededCaption = ui.caption(editPane, L.craftMaterialNeeded)
    neededCaption:SetPoint("TOPLEFT", 0, -32)
    self.materialNeeded = Theme.textField(editPane, 60, "", 5)
    self.materialNeeded:SetHeight(28)
    self.materialNeeded:SetPoint("LEFT", neededCaption, "RIGHT", 8, 0)
    local promisedCaption = ui.caption(editPane, L.craftMaterialPromised)
    promisedCaption:SetPoint("LEFT", self.materialNeeded, "RIGHT", 14, 0)
    self.materialPromised = Theme.textField(editPane, 60, "", 5)
    self.materialPromised:SetHeight(28)
    self.materialPromised:SetPoint("LEFT", promisedCaption, "RIGHT", 8, 0)
    local save = Theme.actionButton(editPane, "primary", L.craftSaveMaterial, 130, function()
        self:saveMaterial()
    end, 30)
    save:SetPoint("BOTTOMRIGHT", 0, 2)
    self.materialRemove = Theme.actionButton(editPane, "red", L.lootRemove, 90, function()
        if self.materialEditIndex then
            table.remove(self.formMaterials, self.materialEditIndex)
            self.materialsModified, self.materialEditItem = true, nil
            self:show("create")
        end
    end, 30)
    self.materialRemove:SetPoint("RIGHT", save, "LEFT", -8, 0)
end

-- A - [n] + stepper around a numeric field.
local function stepper(parent)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(120, 34)
    Theme.outline(box, Theme.hex("#6B5A36"), 1, 0, "OVERLAY")
    local field = Theme.textField(box, 52, "", 5)
    field:SetNumeric(true)
    field:SetPoint("TOPLEFT", 34, 0)
    field:SetPoint("BOTTOMRIGHT", -34, 0)
    field:SetJustifyH("CENTER")
    local function step(delta)
        local value = (tonumber(field:GetText()) or 0) + delta
        field:SetText(tostring(math.max(1, math.min(Order.maxQuantity, value))))
    end
    local minus = Theme.button(box, "-", 34, 34, function()
        step(-1)
    end, true)
    minus:SetPoint("LEFT")
    local plus = Theme.button(box, "+", 34, 34, function()
        step(1)
    end, true)
    plus:SetPoint("RIGHT")
    for _, control in ipairs({ minus, plus }) do
        control.label:SetTextColor(unpack(colors.goldTitle))
        control.edge:Hide()
        control.lip:Hide()
    end
    box.field = field
    return box
end

function View:buildDraft(pane)
    local crumb = ui.breadcrumb(pane, function()
        self:show("board")
    end)
    crumb.place:SetText(L.craftNew)
    self.draftCrumb = crumb
    local details = Theme.panel(pane, L.craftOrderCard)
    details:SetPoint("TOPLEFT", 0, -40)
    local options = Theme.panel(pane, L.craftCreateMaterials)
    options:SetPoint("TOPRIGHT", 0, -40)
    options:SetPoint("BOTTOMRIGHT", 0, 22)
    self.draftDetails, self.draftOptions = details, options
    local body = details.body

    self.whatCaption = ui.caption(body, L.craftWhatCaption)
    self.itemChoice = Theme.button(body, "", 200, 40, function()
        self:chooseRecipe("create")
    end)
    self.itemChoice.fill:SetColorTexture(unpack(colors.content))
    self.itemChoice.edge:Hide()
    self.itemChoice.lip:Hide()
    Theme.outline(self.itemChoice, Theme.hex("#6B5A36"))
    self.itemChoice.slot = Theme.itemSlot(self.itemChoice, 26)
    self.itemChoice.slot:SetPoint("LEFT", 8, 0)
    self.itemChoice.label:ClearAllPoints()
    self.itemChoice.label:SetPoint("LEFT", 42, 0)
    self.itemChoice.label:SetPoint("RIGHT", -150, 0)
    Theme.buttonFont(self.itemChoice, "body")
    self.itemChange = ui.text(self.itemChoice, "meta", colors.secondary)
    self.itemChange:SetPoint("RIGHT", -10, 0)
    self.itemChange:SetText(L.craftChange)
    self.itemSkill = ui.text(self.itemChoice, "meta", colors.muted)
    self.itemSkill:SetPoint("RIGHT", self.itemChange, "LEFT", -12, 0)
    self.itemSkill:SetJustifyH("RIGHT")
    self.itemSkill:SetWordWrap(false)
    self.createScope = ui.text(body, "meta", colors.successText)
    self.createScope:SetWordWrap(false)

    self.quantityBox = stepper(body)
    self.inputs = {
        quantity = self.quantityBox.field,
        notes = Theme.textField(body, 200, L.craftNotesHint, 100),
    }
    if self.inputs.notes.SetMaxBytes then
        self.inputs.notes:SetMaxBytes(100)
    end
    self.inputs.quantity:HookScript("OnTextChanged", function()
        self:scaleMaterials()
        if self.screen == "create" then
            self:refreshDraftMaterials()
        end
    end)
    self.quantityCaption = ui.caption(body, L.craftCreateQty)
    self.scopeCaption = ui.caption(body, L.craftAskWho)
    self.scopeChoice = Theme.segmentedBar(body, 32, function(key)
        if key == "guild" then
            self.target = nil
            self:refresh()
        else
            local rows = self:suppliers()
            self.picker:open(L.craftAskWho, function(query)
                return Names.results(rows, query)
            end, function(row)
                self.target = row.id
                self:refresh()
            end)
        end
    end)
    self.methodCaption = ui.caption(body, L.craftCreateMethod)
    self.methodChoice = Theme.segmentedBar(body, 32, function(key)
        if not self.formService then
            self.method = key
            self:refresh()
        end
    end)
    self.durationCaption = ui.caption(body, L.craftCreateDuration)
    self.durationButton = Picker.dropdown(
        body,
        L.craftDurations[Order.defaultDuration],
        130,
        0,
        0,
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
    self.notesCaption = ui.caption(body, L.craftCreateNotes)

    -- Materials column.
    local add = Theme.link(options.header, L.craftAddShort, function()
        self:addMaterial()
    end)
    add:SetPoint("RIGHT", -sizes.panelPadding, 0)
    options.count:ClearAllPoints()
    options.count:SetPoint("RIGHT", add, "LEFT", -10, 0)
    local mbody = options.body
    self.draftRows = {}
    for index = 1, Order.maxMaterials do
        local row = CreateFrame("Frame", nil, mbody)
        row:SetHeight(materialHeight - 4)
        Theme.line(row, "BOTTOM", colors.divider)
        row.slot = Theme.itemSlot(row, 28)
        row.slot:SetPoint("TOPLEFT", 0, -2)
        row.name = Theme.button(row, "", 100, 18, function()
            self:editMaterial(index)
        end)
        row.name.fill:SetColorTexture(0, 0, 0, 0)
        row.name.edge:Hide()
        row.name.lip:Hide()
        row.name.label:ClearAllPoints()
        row.name.label:SetPoint("LEFT")
        row.name.label:SetPoint("RIGHT")
        row.name:SetPoint("TOPLEFT", 36, -1)
        row.name:SetPoint("TOPRIGHT", -40, -1)
        row.have = ui.text(row, "meta", colors.successText)
        row.have:SetPoint("TOPLEFT", 36, -19)
        row.have:SetPoint("TOPRIGHT", -40, -19)
        row.have:SetWordWrap(false)
        row.count = ui.text(row, "body", colors.text)
        row.count:SetPoint("TOPRIGHT", 0, -4)
        row.count:SetJustifyH("RIGHT")
        row.provider = Theme.segmentedBar(row, 26, function(key)
            local material = self.formMaterials[index]
            if material then
                material.promised = key == "me" and material.needed or 0
                self.materialsModified = true
                self:refresh()
            end
        end)
        row.provider:SetPoint("BOTTOMLEFT", 0, 6)
        row.provider:set({ { "me", L.craftIProvide }, { "artisan", L.craftArtisanProvides } })
        row:SetPoint("TOPLEFT", 0, -(index - 1) * materialHeight)
        row:SetPoint("TOPRIGHT", 0, -(index - 1) * materialHeight)
        self.draftRows[index] = row
    end
    self.materialChoice = ui.text(mbody, "body", colors.muted)
    self.materialChoice:SetPoint("TOPLEFT", 0, -2)
    self.materialChoice:SetText(L.craftNoMaterials)
    self.materialStatus = ui.text(mbody, "meta", colors.goldTitle)
    self.materialStatus:SetPoint("BOTTOMLEFT", 0, 50)
    self.materialStatus:SetPoint("BOTTOMRIGHT", 0, 50)
    self.materialStatus:SetWordWrap(true)
    local submit = Theme.actionButton(mbody, "primary", L.craftCreateSubmit, 130, function()
        self:submit()
    end)
    local back = Theme.actionButton(mbody, "secondary", L.craftCancelForm, 100, function()
        self:show("board")
    end)
    self.draftSubmit, self.draftBack = submit, back
    -- On a narrow page one panel shows at a time: these links switch.
    self.draftToMaterials = Theme.link(details.header, L.craftMaterialsLink, function()
        self.draftPanel = "materials"
        self:refresh()
    end)
    self.draftToMaterials:SetPoint("RIGHT", -sizes.panelPadding, 0)
    self.draftToOrder = Theme.link(options.header, L.craftOrderBack, function()
        self.draftPanel = nil
        self:refresh()
    end)
    self.draftToOrder:SetPoint("LEFT", options.title, "RIGHT", 12, 0)
end

-- Two field columns when the form is wide enough, one otherwise.
function View:layoutDraft(width)
    if not self.draftDetails then
        return
    end
    local side = math.max(sideMin, math.min(sideMax, math.floor(width * 0.36)))
    -- Too narrow for both columns: the order and its materials take turns.
    local narrow = width - side - sizes.gap < 440
    local materials = narrow and self.draftPanel == "materials"
    self.draftDetails:SetShown(not materials)
    self.draftOptions:SetShown(not narrow or materials)
    self.draftToMaterials:SetShown(narrow)
    self.draftToOrder:SetShown(materials)
    -- Narrow: the buttons move up to the crumb row and the notes go to the
    -- materials panel, so the order panel fits the minimum window.
    local actions = narrow and self.draftCrumb or self.draftOptions.body
    for _, control in ipairs({ self.draftSubmit, self.draftBack }) do
        control:SetParent(actions)
        control:ClearAllPoints()
        control:SetHeight(narrow and 30 or sizes.button)
    end
    self.draftSubmit:SetPoint(narrow and "RIGHT" or "BOTTOMRIGHT")
    self.draftBack:SetPoint("RIGHT", self.draftSubmit, "LEFT", -8, 0)
    self.draftNarrow = narrow
    self.materialStatus:ClearAllPoints()
    self.materialStatus:SetPoint("BOTTOMLEFT", 0, narrow and 60 or 50)
    self.materialStatus:SetPoint("BOTTOMRIGHT", 0, narrow and 60 or 50)
    local notesParent = narrow and self.draftOptions.body or self.draftDetails.body
    self.notesCaption:SetParent(notesParent)
    self.inputs.notes:SetParent(notesParent)
    self.draftOptions:SetWidth(narrow and width or side)
    self.draftDetails:ClearAllPoints()
    self.draftDetails:SetPoint("TOPLEFT", 0, -40)
    self.draftDetails:SetPoint("BOTTOMRIGHT", narrow and 0 or -(side + sizes.gap), 22)
    local inner = (narrow and width or width - side - sizes.gap) - 2 * sizes.panelPadding
    self.draftDetails.body:SetWidth(inner)
    local two = inner >= 400
    local half = two and math.floor((inner - 16) / 2) or inner
    self.whatCaption:ClearAllPoints()
    self.whatCaption:SetPoint("TOPLEFT", 0, 0)
    self.itemChoice:ClearAllPoints()
    self.itemChoice:SetPoint("TOPLEFT", 0, -16)
    self.itemChoice:SetWidth(inner)
    self.createScope:ClearAllPoints()
    self.createScope:SetPoint("TOPLEFT", 0, -62)
    self.createScope:SetWidth(inner)
    local fields = {
        { self.quantityCaption, self.quantityBox },
        { self.scopeCaption, self.scopeChoice },
        { self.methodCaption, self.methodChoice },
        { self.durationCaption, self.durationButton },
    }
    local y = -84
    for index, field in ipairs(fields) do
        local column = two and (index - 1) % 2 or 0
        -- The second column starts after the first field, never under it.
        local left = fields[index - column][2]
        local x = column * math.max(half + 16, math.ceil(left:GetWidth() or 0) + 16)
        if column == 1 then
            x = math.min(x, inner - math.ceil(field[2]:GetWidth() or 0))
        end
        field[1]:ClearAllPoints()
        field[1]:SetPoint("TOPLEFT", x, y)
        field[2]:ClearAllPoints()
        field[2]:SetPoint("TOPLEFT", x, y - 16)
        if not two or column == 1 then
            y = y - 58
        end
    end
    self.durationButton:SetSize(130, 30)
    self.notesCaption:ClearAllPoints()
    self.inputs.notes:ClearAllPoints()
    if narrow then
        self.inputs.notes:SetPoint("BOTTOMLEFT", 0, 0)
        self.inputs.notes:SetPoint("BOTTOMRIGHT", 0, 0)
        self.inputs.notes:SetHeight(34)
        self.notesCaption:SetPoint("BOTTOMLEFT", self.inputs.notes, "TOPLEFT", 0, 4)
    else
        self.notesCaption:SetPoint("TOPLEFT", 0, y)
        self.inputs.notes:SetPoint("TOPLEFT", 0, y - 16)
        self.inputs.notes:SetSize(inner, 34)
    end
    self.draftCompact = not two
end

function View:refreshDraftMaterials()
    local count = #self.formMaterials
    self.materialChoice:SetShown(count == 0)
    local quantity = tonumber(self.inputs.quantity:GetText()) or 1
    self.draftOptions.count:SetText(
        self.formService and "" or quantity == 1 and L.craftOneCraft or L.craftCraftCount:format(quantity)
    )
    local panelHeight = (self.draftOptions:GetHeight() or 300) - sizes.panelHeader - 2 * sizes.panelPadding
    local reserved = self.draftNarrow and 104 or 50
    local fit = math.max(1, math.floor((panelHeight - reserved) / materialHeight))
    local api, platform = self.core.platform.api, self.core.platform
    local readCount = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    for index, row in ipairs(self.draftRows) do
        local material = index <= fit and self.formMaterials[index]
        row:SetShown(not not material)
        if material then
            local color = Theme.setItemSlot(row.slot, material.item)
            local name = display(self:itemName(material.item))
            row.name:SetText(name)
            Theme.setText(row.name.label, name)
            row.name.label:SetTextColor(unpack(color))
            Theme.setText(row.count, ("×%d"):format(material.needed))
            local mine = material.promised > 0
            local have = mine and platform:read(readCount, material.item, false)
            have = type(have) == "number" and have or nil
            local line, tone
            if not mine then
                line, tone = L.craftArtisanCovers, colors.muted
            elseif have and have >= material.needed then
                line, tone = L.craftHaveAll:format(have), colors.successText
            elseif have then
                line, tone = L.craftHaveSome:format(have, material.needed - have), colors.goldTitle
            else
                line, tone =
                    L.craftMaterialDraftShort:format(material.promised, material.needed), colors.muted
            end
            Theme.setText(row.have, line)
            row.have:SetTextColor(unpack(tone))
            row.provider:select(mine and "me" or "artisan")
        end
    end
    self.materialStatus:SetText(self.partialMaterials and L.craftPartialMaterials or "")
end

function View:refreshCreate()
    local color = colors.muted
    if self.formRecipeName then
        color = Theme.setItemSlot(self.itemChoice.slot, self.formItem, nil)
        if self.formService then
            color = Theme.qualityColor(4)
        end
    else
        Theme.setItemSlot(self.itemChoice.slot, nil)
    end
    local name = display(self.formRecipeName or L.craftChooseRecipe)
    self.itemChoice:SetText(name)
    Theme.setText(self.itemChoice.label, name)
    self.itemChoice.label:SetTextColor(unpack(color))
    Theme.setText(
        self.itemSkill,
        display(self.formProfessionName or "") .. (self.formService and (" · " .. L.craftServiceLabel) or "")
    )
    local suppliers = self:suppliers()
    local online = 0
    for _, row in ipairs(suppliers) do
        online = online + (row.online and 1 or 0)
    end
    local scope = #suppliers == 0 and L.craftNoSuppliers or L.craftSuppliers:format(#suppliers, online)
    if self.target then
        scope = L.craftTarget:format(display(self:name(self.target)))
    end
    Theme.setText(self.createScope, scope)
    self.createScope:SetTextColor(unpack(#suppliers > 0 and colors.successText or colors.muted))
    self.scopeChoice:set({ { "guild", L.craftWholeGuild }, { "one", L.craftOneArtisanChoice } })
    self.scopeChoice:select(self.target and "one" or "guild")
    if self.formService then
        self.methodChoice:set({ { 1, L.craftServiceMethod } })
        self.methodChoice:select(1)
    else
        self.methodChoice:set({ { 0, L.craftMethods[0] }, { 1, L.craftMethods[1] }, { 2, L.craftMethods[2] } })
        self.methodChoice:select(self.method)
    end
    Picker.caption(self.durationButton, L.craftDurations[self.duration])
    -- The segmented controls now have their widths: place the columns.
    self:layoutDraft(self.width or 600)
    self:refreshDraftMaterials()
end

function View:refreshMaterials()
    self.materialEmpty:SetShown(#self.formMaterials == 0)
    for index, row in ipairs(self.materialList) do
        local material = self.formMaterials[index]
        row:SetShown(material ~= nil)
        if material then
            Theme.setItemSlot(row.slot, material.item)
            row:SetText(
                L.craftMaterialDraft:format(
                    display(self:itemName(material.item)),
                    material.needed,
                    material.promised
                )
            )
            Theme.stripeRow(row, index)
            Theme.selectRow(row, self.materialEditIndex == index and self.materialEditItem ~= nil)
        end
    end
    self.materialEditor:SetShown(self.materialEditItem ~= nil)
    self.materialRemove:SetShown(self.materialEditIndex ~= nil)
    self.materialTitle:SetText(self.materialEditItem and display(self:itemName(self.materialEditItem)) or "")
end

function View:buildRecipe(recipe)
    local crumb = ui.breadcrumb(recipe, function()
        self:show("catalog", self.recipeListPage)
    end)
    Theme.setLink(crumb.back, L.craftCrumbCatalog)
    self.recipeCrumb = crumb
    local panel = Theme.panel(recipe, "")
    panel:SetPoint("TOPLEFT", 0, -40)
    panel:SetPoint("BOTTOMRIGHT", 0, 64)
    self.recipePanel = panel
    self.recipeItem = Theme.itemSlot(panel.body, 44)
    self.recipeItem:SetPoint("TOPLEFT")
    self.recipeName = ui.text(panel.body, "body", colors.text)
    self.recipeName:SetPoint("TOPLEFT", 54, -4)
    self.recipeName:SetPoint("TOPRIGHT", 0, -4)
    self.recipeName:SetWordWrap(false)
    self.recipeMeta = ui.text(panel.body, "meta", colors.muted)
    self.recipeMeta:SetPoint("TOPLEFT", 54, -24)
    self.recipeMeta:SetPoint("TOPRIGHT", 0, -24)
    self.recipeMeta:SetWordWrap(false)
    self.recipeBody = ui.text(panel.body, "body", colors.text)
    self.recipeBody:SetPoint("TOPLEFT", 0, -58)
    self.recipeBody:SetPoint("BOTTOMRIGHT", 0, 0)
    self.recipeBody:SetJustifyV("TOP")
    self.recipeBody:SetWordWrap(true)
    self.recipeNext = Theme.link(panel.header, L.craftMoreDetails, function()
        self.page = self.page % self.recipePages + 1
        self:refresh()
    end)
    self.recipeNext:SetPoint("RIGHT", -sizes.panelPadding, 0)
    self.recipePublic = Theme.actionButton(recipe, "primary", L.craftNew, 150, function()
        self:openForm(self.selectedRecipe)
    end)
    self.recipePublic:SetPoint("BOTTOMRIGHT", 0, 22)
    self.recipePersonal = Theme.actionButton(recipe, "secondary", L.craftPersonalWith, 150, function()
        self:openForm(self.selectedRecipe, true)
    end)
    self.recipePersonal:SetPoint("RIGHT", self.recipePublic, "LEFT", -8, 0)
    self.recipeCompare = Theme.actionButton(recipe, "secondary", L.upgradeCompare, 112, function()
        self.openUpgrade(self.selectedRecipe)
    end)
    self.recipeCompare:SetPoint("RIGHT", self.recipePersonal, "LEFT", -8, 0)
end

function View:refreshRecipe()
    local row = self.selectedRecipe
    Theme.setText(self.recipeCrumb.place, display(addon.GameNames.recipe(row.name)))
    self.recipePanel.title:SetText(display(row.professionName))
    local color = Theme.setItemSlot(self.recipeItem, row.item, row.variant)
    Theme.setText(self.recipeName, display(addon.GameNames.recipe(row.name)))
    self.recipeName:SetTextColor(unpack(row.service and Theme.qualityColor(4) or color))
    Theme.setText(
        self.recipeMeta,
        display(row.member) .. " · " .. L.craftRecipeKnown:format(date(L.profileDateFormat, row.observedAt))
    )
    local lines = {}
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
    local perPage = math.max(3, math.floor(((self.recipePanel:GetHeight() or 240) - 110) / 16))
    self.recipePages = math.max(1, math.ceil(#lines / perPage))
    self.page = math.min(self.page, self.recipePages)
    local from = (self.page - 1) * perPage + 1
    self.recipeBody:SetText(table.concat(lines, "\n", from, math.min(from + perPage - 1, #lines)))
    self.recipeNext:SetShown(self.recipePages > 1)
    self.recipeCompare:SetEnabled(row.item ~= nil)
    self.recipePublic:SetEnabled((row.item ~= nil or row.service == true) and self.service:hasSupplier(row))
    self.recipePersonal:SetEnabled(row.guid ~= self.core.character and self.service:eligible(row.guid, row))
end
