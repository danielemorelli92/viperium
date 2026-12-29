local _, addon = ...
-- The page of a recipe that a member can make: what comes out, the materials, the
-- tools, and the buttons to order it.
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local display = addon.Widgets.display
local View = addon.CraftingView
local ui = View.ui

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
    local own = row.guid == self.core.character
    Theme.allow(self.recipeCompare, row.item ~= nil, L.why.noCompare)
    Theme.allow(
        self.recipePublic,
        (row.item ~= nil or row.service == true) and self.service:hasSupplier(row),
        L.why.noArtisan
    )
    Theme.allow(
        self.recipePersonal,
        not own and self.service:eligible(row.guid, row),
        own and L.why.ownRecipe or L.why.noOrders
    )
end
