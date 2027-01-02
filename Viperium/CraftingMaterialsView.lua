local _, addon = ...
-- The materials of a new order changed by hand: the list, one added or removed,
-- its amounts.
local L, Order, Theme = addon.L, addon.Order, addon.Theme
local colors = Theme.colors
local display = addon.Widgets.display
local Names = addon.NameCatalog
local View = addon.CraftingView
local ui = View.ui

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
    -- Who brings a material is asked here only when each brings a part.
    self.promisedCaption:SetShown(self.supply == "share")
    self.materialPromised:SetShown(self.supply == "share")
    self:show("materials")
end

function View:saveMaterial()
    local item, index = self.materialEditItem, self.materialEditIndex
    local needed, promised =
        tonumber(self.materialNeeded:GetText()), tonumber(self.materialPromised:GetText())
    if self.supply ~= "share" then
        promised = 0
    end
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
    if self.supply == "share" then
        self.formPromises[item] = promised == needed and math.huge or promised
    end
    self:sharePromises()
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
    self.promisedCaption = promisedCaption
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
