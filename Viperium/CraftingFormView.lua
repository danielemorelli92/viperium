-- New order form, material editor and recipe detail of the crafting view.
local _, addon = ...
local L, Order, Theme = addon.L, addon.Order, addon.Theme
local colors = Theme.colors
local display = addon.Widgets.display
local Names, Picker = addon.NameCatalog, addon.NamePicker
local View = addon.CraftingView
local ui = View.ui
local materialHeight, twoColumns = 46, 760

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
        self.formMaterials, self.formPromises, self.materialsModified = {}, {}, false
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
    self.catalog:reset(returnTo == "create" and self.target or nil)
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
        for _, row in ipairs(self.formMaterials) do
            row.promised = math.min(row.needed, self.formPromises[row.item] or 0)
        end
    end
end

-- Artisans in the guild able to craft the chosen recipe: counted, never named
-- on the form; the names only feed the personal order picker. Read again when
-- a registration, a profile or the presence of a member changes.
function View:suppliers()
    local core, service, rows = self.core, self.service, {}
    if
        self.supplierRows
        and self.supplierRevision == service.catalogueRevision
        and self.supplierRoster == core.roster
    then
        return self.supplierRows
    end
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
    self.supplierRows, self.supplierRevision, self.supplierRoster =
        rows, service.catalogueRevision, core.roster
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
    local panel = Theme.part(parent, L.craftCreateMaterials)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT", 0, 22)
    local body = panel.body
    local add = Theme.link(panel.header, L.craftAddMaterial, function()
        self:addMaterial()
    end)
    add:SetPoint("RIGHT")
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
    box:SetSize(120, 32)
    Theme.outline(box, colors.wellEdge, 1, 0, "OVERLAY")
    local field = Theme.textField(box, 52, "", 5)
    field:SetNumeric(true)
    field:SetPoint("TOPLEFT", 34, 0)
    field:SetPoint("BOTTOMRIGHT", -34, 0)
    field:SetJustifyH("CENTER")
    local function step(delta)
        local value = (tonumber(field:GetText()) or 0) + delta
        field:SetText(tostring(math.max(1, math.min(Order.maxQuantity, value))))
    end
    local minus = Theme.button(box, "-", 34, 32, function()
        step(-1)
    end, true)
    minus:SetPoint("LEFT")
    local plus = Theme.button(box, "+", 34, 32, function()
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

-- One line of the form: its name on the left, its control beside.
local function field(parent, name, height)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(height or 46)
    row.name = ui.text(row, "body", colors.muted)
    row.name:SetPoint("TOPLEFT", 0, -15)
    row.name:SetText(name)
    row.rule = Theme.line(row, "BOTTOM", colors.divider)
    return row
end

local fieldLeft = 118

function View:buildDraft(pane)
    local scroll = addon.Widgets.scrollFrame(pane)
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -14, 20)
    self.draftScroll = scroll
    local details = CreateFrame("Frame", nil, scroll.content)
    local options = Theme.part(scroll.content, L.craftCreateMaterials)
    self.draftDetails, self.draftOptions = details, options

    -- The recipe: what is asked and how many can make it.
    local card = CreateFrame("Frame", nil, details)
    card:SetPoint("TOPLEFT")
    card:SetPoint("TOPRIGHT")
    card:SetHeight(82)
    Theme.rectangle(card, colors.surface):SetAllPoints()
    card.slot = Theme.itemSlot(card, 54)
    card.slot:SetPoint("LEFT", 14, 0)
    self.itemChange = Theme.actionButton(card, "secondary", L.craftChange, 90, function()
        self:chooseRecipe("create")
    end, 32)
    self.itemChange:SetPoint("RIGHT", -14, 0)
    card.name = ui.text(card, "bar", colors.text)
    card.name:SetPoint("TOPLEFT", 82, -16)
    card.name:SetPoint("RIGHT", self.itemChange, "LEFT", -10, 0)
    card.name:SetWordWrap(false)
    self.createScope = ui.text(card, "meta", colors.muted)
    self.createScope:SetPoint("TOPLEFT", 82, -46)
    self.createScope:SetPoint("RIGHT", self.itemChange, "LEFT", -10, 0)
    self.createScope:SetWordWrap(false)
    self.recipeCard = card

    local rows = {
        field(details, L.craftCreateQty),
        field(details, L.craftAskWho),
        field(details, L.craftCreateMethod),
        field(details, L.craftCreateDuration),
        field(details, L.craftCreateNotes, 60),
    }
    rows[5].rule:Hide()
    self.draftFields = rows
    self.quantityBox = stepper(rows[1])
    self.quantityBox:SetPoint("TOPLEFT", fieldLeft, -7)
    self.inputs = {
        quantity = self.quantityBox.field,
        notes = Theme.textField(rows[5], 200, L.craftNotesHint, 100),
    }
    self.inputs.notes:SetPoint("TOPLEFT", fieldLeft, -10)
    self.inputs.notes:SetPoint("RIGHT")
    self.inputs.notes:SetHeight(34)
    if self.inputs.notes.SetMaxBytes then
        self.inputs.notes:SetMaxBytes(100)
    end
    self.inputs.quantity:HookScript("OnTextChanged", function()
        self:scaleMaterials()
        if self.screen == "create" then
            self:layoutDraft(self.width or 600)
        end
    end)
    self.scopeChoice = Theme.segmentedBar(rows[2], 32, function(key)
        if key == "guild" then
            self.target = nil
            self:refresh()
        else
            local suppliers = self:suppliers()
            self.picker:open(L.craftAskWho, function(query)
                return Names.results(suppliers, query)
            end, function(row)
                self.target = row.id
                self:refresh()
            end)
        end
    end)
    self.scopeChoice:SetPoint("TOPLEFT", fieldLeft, -7)
    self.methodChoice = Theme.segmentedBar(rows[3], 32, function(key)
        if not self.formService then
            self.method = key
            self:refresh()
        end
    end)
    self.methodChoice:SetPoint("TOPLEFT", fieldLeft, -7)
    self.durationButton = Picker.dropdown(
        rows[4],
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
    self.durationButton:ClearAllPoints()
    self.durationButton:SetPoint("TOPLEFT", fieldLeft, -8)
    self.durationButton:SetSize(140, 30)

    -- The materials: how many are needed and how many the player brings.
    local add = Theme.link(options.header, L.craftAddShort, function()
        self:addMaterial()
    end)
    add:SetPoint("RIGHT")
    options.count:ClearAllPoints()
    options.count:SetPoint("RIGHT", add, "LEFT", -14, 0)
    local body = options.body
    self.materialHeads = {
        ui.text(body, "meta", colors.muted),
        ui.text(body, "meta", colors.muted),
        ui.text(body, "meta", colors.muted),
    }
    for index, text in ipairs({ L.craftColumnMaterial, L.craftColumnNeeded, L.craftIProvide }) do
        self.materialHeads[index]:SetText(text)
    end
    self.materialHeads[1]:SetPoint("TOPLEFT")
    self.materialHeads[2]:SetPoint("TOPRIGHT", -112, 0)
    self.materialHeads[3]:SetPoint("TOPRIGHT")
    self.draftRows = {}
    for index = 1, Order.maxMaterials do
        local row = CreateFrame("Frame", nil, body)
        row:SetHeight(materialHeight)
        Theme.line(row, "BOTTOM", colors.divider)
        row.slot = Theme.itemSlot(row, 28)
        row.slot:SetPoint("LEFT")
        row.mine = Theme.stepper(row, function(delta)
            local material = self.formMaterials[index]
            if material then
                material.promised = math.max(0, math.min(material.needed, material.promised + delta))
                -- Kept for a new quantity: who brings all of it still does.
                self.formPromises[material.item] = material.promised == material.needed and math.huge
                    or material.promised
                self:refresh()
            end
        end, 96)
        row.mine:SetPoint("RIGHT")
        row.count = ui.text(row, "body", colors.text)
        row.count:SetPoint("RIGHT", row.mine, "LEFT", -16, 0)
        row.count:SetJustifyH("RIGHT")
        row.count:SetWidth(40)
        row.name = Theme.button(row, "", 100, 20, function()
            self:editMaterial(index)
        end)
        row.name.fill:SetColorTexture(0, 0, 0, 0)
        row.name.edge:Hide()
        row.name.lip:Hide()
        row.name.label:ClearAllPoints()
        row.name.label:SetPoint("LEFT")
        row.name.label:SetPoint("RIGHT")
        row.name.label:SetJustifyH("LEFT")
        Theme.buttonFont(row.name, "body")
        row.name:SetPoint("TOPLEFT", 38, -5)
        row.name:SetPoint("RIGHT", row.count, "LEFT", -6, 0)
        row.have = ui.text(row, "meta", colors.muted)
        row.have:SetPoint("TOPLEFT", 38, -26)
        row.have:SetPoint("RIGHT", row.count, "LEFT", -6, 0)
        row.have:SetWordWrap(false)
        row:SetPoint("TOPLEFT", 0, -20 - (index - 1) * materialHeight)
        row:SetPoint("TOPRIGHT", 0, -20 - (index - 1) * materialHeight)
        self.draftRows[index] = row
    end
    self.materialChoice = ui.text(body, "body", colors.muted)
    self.materialChoice:SetPoint("TOPLEFT")
    self.materialChoice:SetText(L.craftNoMaterials)
    self.materialStatus = ui.text(body, "meta", colors.muted)
    self.materialStatus:SetWordWrap(true)
    self.draftSubmit = Theme.actionButton(pane, "primary", L.craftCreateSubmit, 140, function()
        self:submit()
    end, 34)
    self.draftBack = Theme.actionButton(pane, "secondary", L.craftCancelForm, 100, function()
        self:show("board")
    end, 34)
    scroll:HookScript("OnSizeChanged", function()
        if pane:IsVisible() then
            self:layoutDraft(self.width or 600)
        end
    end)
end

-- The order beside its materials, or one above the other on a narrow page,
-- where the buttons stay in sight below.
function View:layoutDraft(width)
    if not self.draftDetails or not self.formMaterials then
        return
    end
    local wide = width >= twoColumns
    self.draftNarrow = not wide
    self.draftScroll:SetPoint("BOTTOMRIGHT", -14, wide and 20 or 62)
    local room = width - 14
    self.draftScroll.content:SetWidth(room)
    local left = wide and math.floor((room - 36) * 0.55) or room
    local y = 82 + 6
    for _, row in ipairs(self.draftFields) do
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetWidth(left)
        y = y + row:GetHeight()
    end
    self.draftDetails:ClearAllPoints()
    self.draftDetails:SetPoint("TOPLEFT")
    self.draftDetails:SetSize(left, y)
    local materials = self:refreshDraftMaterials() + Theme.sizes.partHeader + Theme.sizes.partGap
    self.draftOptions:ClearAllPoints()
    self.draftOptions:SetPoint("TOPLEFT", wide and left + 36 or 0, wide and 0 or -y - 12)
    self.draftOptions:SetSize(wide and room - left - 36 or room, materials)
    self.draftSubmit:ClearAllPoints()
    self.draftBack:ClearAllPoints()
    if wide then
        self.draftSubmit:SetParent(self.draftScroll.content)
        self.draftBack:SetParent(self.draftScroll.content)
        self.draftSubmit:SetPoint("TOPLEFT", self.draftOptions, "BOTTOMLEFT", 0, -20)
        self.draftBack:SetPoint("LEFT", self.draftSubmit, "RIGHT", 8, 0)
        addon.Widgets.fitScroll(self.draftScroll, math.max(y, materials + 60))
    else
        self.draftSubmit:SetParent(self.groups.create)
        self.draftBack:SetParent(self.groups.create)
        self.draftSubmit:SetPoint("BOTTOMRIGHT", 0, 20)
        self.draftBack:SetPoint("RIGHT", self.draftSubmit, "LEFT", -8, 0)
        addon.Widgets.fitScroll(self.draftScroll, y + 12 + materials)
    end
end

-- What the player brings is checked against the bags; the rest is on the
-- artisan. Returns the height of the list.
function View:refreshDraftMaterials()
    local count = #self.formMaterials
    self.materialChoice:SetShown(count == 0)
    for _, head in ipairs(self.materialHeads) do
        head:SetShown(count > 0)
    end
    local quantity = tonumber(self.inputs.quantity:GetText()) or 1
    self.draftOptions.count:SetText(
        self.formService and "" or quantity == 1 and L.craftOneCraft or L.craftCraftCount:format(quantity)
    )
    local api, platform = self.core.platform.api, self.core.platform
    local readCount = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    local left = 0
    for index, row in ipairs(self.draftRows) do
        local material = self.formMaterials[index]
        row:SetShown(material ~= nil)
        if material then
            local color = Theme.setItemSlot(row.slot, material.item)
            local name = display(self:itemName(material.item))
            row.name:SetText(name)
            Theme.setText(row.name.label, name)
            row.name.label:SetTextColor(unpack(color))
            Theme.setText(row.count, tostring(material.needed))
            Theme.setStepper(row.mine, material.promised, 0, material.needed)
            left = left + material.needed - material.promised
            local have = platform:read(readCount, material.item, false)
            local line, tone = "", colors.muted
            if material.promised == 0 then
                line = L.craftArtisanCovers
            elseif type(have) == "number" and have >= material.promised then
                line, tone = L.craftHaveAll:format(have), colors.mint
            elseif type(have) == "number" then
                local short = material.promised - have
                line = short == 1 and L.craftHaveSomeOne:format(have) or L.craftHaveSome:format(have, short)
                tone = colors.goldTitle
            end
            Theme.setText(row.have, line)
            row.have:SetTextColor(unpack(tone))
        end
    end
    local y = count == 0 and 26 or 20 + count * materialHeight + 10
    local notes = {}
    if left > 0 then
        notes[1] = L.craftLeftToArtisan
    end
    if self.partialMaterials then
        notes[#notes + 1] = L.craftPartialMaterials
    end
    self.materialStatus:ClearAllPoints()
    self.materialStatus:SetPoint("TOPLEFT", 0, -y)
    self.materialStatus:SetPoint("RIGHT")
    self.materialStatus:SetText(table.concat(notes, "\n"))
    return y + (#notes > 0 and (self.materialStatus:GetStringHeight() or 16) or 0)
end

function View:refreshCreate()
    local card, color = self.recipeCard, colors.muted
    if self.formRecipeName then
        color = Theme.setItemSlot(card.slot, self.formItem, nil)
        if self.formService then
            color = Theme.qualityColor(4)
        end
    else
        Theme.setItemSlot(card.slot, nil)
    end
    Theme.setText(card.name, display(self.formRecipeName or L.craftChooseRecipe))
    card.name:SetTextColor(unpack(color))
    local suppliers = self:suppliers()
    local online = 0
    for _, row in ipairs(suppliers) do
        online = online + (row.online and 1 or 0)
    end
    local scope = #suppliers == 0 and L.craftNoSuppliers
        or L.craftSuppliers[#suppliers == 1 and 1 or 2]:format(#suppliers, online)
    if self.target then
        scope = L.craftTarget:format(display(self:name(self.target)))
    end
    if self.formProfessionName then
        scope = display(self.formProfessionName) .. " · " .. scope
    end
    Theme.setText(self.createScope, scope)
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
    self:layoutDraft(self.width or 600)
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
    local panel = Theme.part(recipe, "")
    panel:SetPoint("TOPLEFT")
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
    self.recipeNext:SetPoint("RIGHT")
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
    self.recipePanel.title:SetText(display(row.professionName))
    local color = Theme.setItemSlot(self.recipeItem, row.item, row.variant)
    Theme.setText(self.recipeName, display(addon.GameNames.recipe(row.name)))
    self.recipeName:SetTextColor(unpack(row.service and Theme.qualityColor(4) or color))
    Theme.setText(
        self.recipeMeta,
        display(row.member)
            .. " · "
            .. L.craftRecipeKnown:format(addon.CalendarDate.formatRome(row.observedAt))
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
