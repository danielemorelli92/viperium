local _, addon = ...
-- The form of a new order: the recipe, how many, who can take it, how and until
-- when, and who brings the materials.
local L, Order, Theme = addon.L, addon.Order, addon.Theme
local colors = Theme.colors
local display = addon.Widgets.display
local Names, Picker = addon.NameCatalog, addon.NamePicker
local View = addon.CraftingView
local ui = View.ui
local materialHeight = 46
-- The line of the three choices over the materials, with the room under it.
local supplyHeight = 44
local fieldLeft, columnGap = 118, 36

function View:openForm(row, personal)
    if not addon.pageAvailable("crafting") then
        return
    end
    if not row then
        self:openShellTab("catalog")
        return
    end
    self:need("create")
    self.target = personal and row.guid or nil
    local form = self.inputs
    form.quantity:SetText("1")
    form.notes:SetText("")
    self.method, self.duration, self.supply = 0, Order.defaultDuration, "mine"
    self:applyRecipe(row, false)
    self:show("create")
end

--- "Ordina" beside a recipe: a new order, or another recipe for the one being
--- written when the list was opened by "Cambia".
function View:order(row, personal)
    if not self.changing then
        self:openForm(row, personal)
        return
    end
    self.target = personal and row.guid or self.target
    self:applyRecipe(row, true)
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

--- The list again, for another recipe: the rest of the order stays.
function View:changeRecipe()
    self.catalog:reset(self.target)
    -- Before it is shown: the way back to the form is drawn with the page.
    self.changing = true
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
        self:sharePromises()
    end
end

--- How many of an item the bags hold; nil when the client does not say.
function View:inBags(item)
    local api, platform = self.core.platform.api, self.core.platform
    local have = platform:read(api.C_Item and api.C_Item.GetItemCount or api.GetItemCount, item, false)
    return type(have) == "number" and have or nil
end

--- What the player brings of each material: all of it, nothing, or a part. The
--- part is what the bags hold, until the player changes it.
function View:sharePromises()
    for _, row in ipairs(self.formMaterials) do
        local promised = row.needed
        if self.supply == "maker" then
            promised = 0
        elseif self.supply == "share" then
            promised = math.min(row.needed, self.formPromises[row.item] or self:inBags(row.item) or 0)
        end
        row.promised = promised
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
                local place, wait = addon.CraftWaits.place(core, guid, self.formRecipe)
                rows[#rows + 1] = {
                    id = guid,
                    name = member.target or L.none,
                    place = place,
                    detail = wait,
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

-- A - [n] + stepper around a numeric field.
local function stepper(parent)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(120, 32)
    -- Over the two buttons and the field: one box with two divisions.
    local over = CreateFrame("Frame", nil, box)
    over:SetAllPoints()
    over:SetFrameLevel((box:GetFrameLevel() or 1) + 4)
    Theme.roundLine(over, colors.wellEdge)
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
    for side, control in pairs({ left = minus, right = plus }) do
        Theme.shape(control.fill, side)
        Theme.shape(control.hover, side)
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

-- The recipe: what is asked and how many can make it.
local function buildCard(self, details)
    local card = CreateFrame("Frame", nil, details)
    card:SetPoint("TOPLEFT")
    card:SetPoint("TOPRIGHT")
    card:SetHeight(82)
    Theme.roundGround(card, colors.surface)
    card.slot = Theme.itemSlot(card, 54)
    card.slot:SetPoint("LEFT", 14, 0)
    self.itemChange = Theme.actionButton(card, "secondary", L.craftChange, 90, function()
        self:changeRecipe()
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
end

local function buildInputs(self, quantity, notes)
    self.quantityBox = stepper(quantity)
    self.quantityBox:SetPoint("TOPLEFT", fieldLeft, -7)
    self.inputs = {
        quantity = self.quantityBox.field,
        notes = Theme.textField(notes, 200, L.craftNotesHint, 100),
    }
    self.inputs.notes:SetPoint("TOPLEFT", fieldLeft, -10)
    self.inputs.notes:SetPoint("RIGHT")
    self.inputs.notes:SetHeight(34)
    self.inputs.notes.notes, self.inputs.notes.letterLimit = L.letters.orderNotes, 100
    if self.inputs.notes.SetMaxBytes then
        self.inputs.notes:SetMaxBytes(100)
    end
    self.inputs.quantity:HookScript("OnTextChanged", function()
        self:scaleMaterials()
        if self.screen == "create" then
            self:layoutDraft(self.width or 600)
        end
    end)
end

-- The whole guild, or one artisan picked by name.
local function buildScopeChoice(self, row)
    self.scopeChoice = Theme.segmentedBar(row, 32, function(key)
        if key == "guild" then
            self.target = nil
            self:refresh()
        else
            local suppliers = self:suppliers()
            self.picker:open(L.craftAskWho, function(query)
                return Names.results(suppliers, query)
            end, function(supplier)
                self.target = supplier.id
                self:refresh()
            end)
        end
    end)
    self.scopeChoice:SetPoint("TOPLEFT", fieldLeft, -7)
end

local function buildMethodChoice(self, row)
    self.methodChoice = Theme.segmentedBar(row, 32, function(key)
        if not self.formService then
            self.method = key
            self:refresh()
        end
    end)
    self.methodChoice:SetPoint("TOPLEFT", fieldLeft, -7)
end

local function buildDurationChoice(self, row)
    local caption = L.craftDurations[Order.defaultDuration]
    self.durationButton = Picker.dropdown(row, caption, 130, 0, 0, function(_, menu)
        for index, label in ipairs(L.craftDurations) do
            menu:CreateRadio(label, function(value)
                return self.duration == value
            end, function(value)
                self.duration = value
                self:refresh()
            end, index)
        end
    end)
    self.durationButton:ClearAllPoints()
    self.durationButton:SetPoint("TOPLEFT", fieldLeft, -8)
    self.durationButton:SetSize(140, 30)
end

local function buildFields(self, details)
    local rows = {
        field(details, L.craftCreateQty),
        field(details, L.craftAskWho),
        field(details, L.craftCreateMethod),
        field(details, L.craftCreateDuration),
        field(details, L.craftCreateNotes, 60),
    }
    rows[5].rule:Hide()
    self.draftFields = rows
    buildInputs(self, rows[1], rows[5])
    buildScopeChoice(self, rows[2])
    buildMethodChoice(self, rows[3])
    buildDurationChoice(self, rows[4])
end

local function buildDraftRow(self, body, index)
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
    local top = supplyHeight + 20 + (index - 1) * materialHeight
    row:SetPoint("TOPLEFT", 0, -top)
    row:SetPoint("TOPRIGHT", 0, -top)
    return row
end

-- The materials: who brings them, how many are needed and, when each brings a
-- part, how many are the player's.
local function buildDraftMaterials(self, options)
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
    self.materialHeads[1]:SetPoint("TOPLEFT", 0, -supplyHeight)
    self.materialHeads[3]:SetPoint("TOPRIGHT", 0, -supplyHeight)
    self.supplyChoice = Theme.segmentedBar(body, 32, function(key)
        self.supply = key
        self:sharePromises()
        self:refresh()
    end)
    self.supplyChoice:SetPoint("TOPLEFT")
    self.supplyChoice:set({
        { "mine", L.craftSupply.mine },
        { "maker", L.craftSupply.maker },
        { "share", L.craftSupply.share },
    })
    self.draftRows = {}
    for index = 1, Order.maxMaterials do
        self.draftRows[index] = buildDraftRow(self, body, index)
    end
    self.materialChoice = ui.text(body, "body", colors.muted)
    self.materialChoice:SetPoint("TOPLEFT")
    self.materialChoice:SetText(L.craftNoMaterials)
    self.materialStatus = ui.text(body, "meta", colors.muted)
    self.materialStatus:SetWordWrap(true)
end

function View:buildDraft(pane)
    local scroll = addon.Widgets.scrollFrame(pane)
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -14, 20)
    self.draftScroll = scroll
    local details = CreateFrame("Frame", nil, scroll.content)
    local options = Theme.part(scroll.content, L.craftCreateMaterials)
    self.draftDetails, self.draftOptions = details, options
    buildCard(self, details)
    buildFields(self, details)
    buildDraftMaterials(self, options)
    self.draftSubmit = Theme.actionButton(pane, "primary", L.craftCreateSubmit, 140, function()
        self:submit()
    end, 34)
    scroll:HookScript("OnSizeChanged", function()
        if pane:IsVisible() then
            self:layoutDraft(self.width or 600)
        end
    end)
end

-- The order beside its materials, or one above the other on a narrow page,
-- where the button stays in sight below.
function View:layoutDraft(width)
    if not self.draftDetails or not self.formMaterials then
        return
    end
    local room = width - 14
    -- Each column is at least as wide as its choices.
    local fields = fieldLeft + math.max(self.scopeChoice:GetWidth(), self.methodChoice:GetWidth())
    local materialsWidth = self.supplyChoice:GetWidth()
    local wide = room >= fields + columnGap + materialsWidth
    self.draftNarrow = not wide
    self.draftScroll:SetPoint("BOTTOMRIGHT", -14, wide and 20 or 62)
    self.draftScroll.content:SetWidth(room)
    local left = wide and math.min(math.floor((room - columnGap) * 0.55), room - columnGap - materialsWidth)
        or room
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
    self.draftOptions:SetPoint("TOPLEFT", wide and left + columnGap or 0, wide and 0 or -y - 12)
    self.draftOptions:SetSize(wide and room - left - columnGap or room, materials)
    self.draftSubmit:ClearAllPoints()
    if wide then
        self.draftSubmit:SetParent(self.draftScroll.content)
        self.draftSubmit:SetPoint("TOPLEFT", self.draftOptions, "BOTTOMLEFT", 0, -20)
        addon.Widgets.fitScroll(self.draftScroll, math.max(y, materials + 60))
    else
        self.draftSubmit:SetParent(self.groups.create)
        self.draftSubmit:SetPoint("BOTTOMRIGHT", 0, 20)
        addon.Widgets.fitScroll(self.draftScroll, y + 12 + materials)
    end
end

-- What a material says under its name: how many the bags hold of what is asked of
-- the player. Nothing is missing when the artisan brings it all.
local function bagWords(have, wanted, supply)
    if wanted == 0 then
        return L.craftArtisanCovers, colors.muted
    elseif not have then
        return "", colors.muted
    elseif have >= wanted then
        return L.craftHaveAll:format(have), colors.mint
    end
    local short = wanted - have
    return short == 1 and L.craftHaveSomeOne:format(have) or L.craftHaveSome:format(have, short),
        supply == "maker" and colors.muted or colors.goldTitle
end

ui.bagWords = bagWords

function View:drawDraftRow(row, material)
    local share = self.supply == "share"
    local color = Theme.setItemSlot(row.slot, material.item)
    local name = display(self:itemName(material.item))
    row.name:SetText(name)
    Theme.setText(row.name.label, name)
    row.name.label:SetTextColor(unpack(color))
    Theme.setText(row.count, tostring(material.needed))
    row.count:ClearAllPoints()
    row.count:SetPoint("RIGHT", share and -112 or 0, 0)
    row.mine:SetShown(share)
    Theme.setStepper(row.mine, material.promised, 0, material.needed)
    local line, tone =
        bagWords(self:inBags(material.item), share and material.promised or material.needed, self.supply)
    Theme.setText(row.have, line)
    row.have:SetTextColor(unpack(tone))
end

-- Who brings the materials, and each of them. Returns the height of the list.
function View:refreshDraftMaterials()
    local count, share = #self.formMaterials, self.supply == "share"
    self.materialChoice:SetShown(count == 0)
    self.supplyChoice:SetShown(count > 0)
    self.supplyChoice:select(self.supply)
    for index, head in ipairs(self.materialHeads) do
        head:SetShown(count > 0 and (index < 3 or share))
    end
    self.materialHeads[2]:SetPoint("TOPRIGHT", share and -112 or 0, -supplyHeight)
    local quantity = tonumber(self.inputs.quantity:GetText()) or 1
    self.draftOptions.count:SetText(
        self.formService and "" or quantity == 1 and L.craftOneCraft or L.craftCraftCount:format(quantity)
    )
    local left = 0
    for index, row in ipairs(self.draftRows) do
        local material = self.formMaterials[index]
        row:SetShown(material ~= nil)
        if material then
            self:drawDraftRow(row, material)
            left = left + material.needed - material.promised
        end
    end
    local y = count == 0 and 26 or supplyHeight + 20 + count * materialHeight + 10
    local notes = {}
    if share and left > 0 then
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
        scope = display(addon.GameNames.profession(self.formProfessionName)) .. " · " .. scope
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
