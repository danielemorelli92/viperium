local _, addon = ...
local L, Theme, Order = addon.L, addon.Theme, addon.Order
local Mouse, View, Pad, Parts = addon.CraftingView, addon.PadCrafting, addon.PadForm, addon.PadParts
local display, Names = addon.Widgets.display, addon.GameNames

-- The form of an order with the joystick (PadForm.lua). The recipe is chosen
-- already, so it begins on how many. What an order holds and how it is sent are of
-- CraftingFormView.lua; a material is changed on its own row, without a page apart.

local words = L.padOrderForm

function View:buildDraft(pane)
    self.orderPad = Pad.new(self.core, pane, self.parent, self.heading)
    local function changed()
        self:refreshCreate()
    end
    self.inputs = {
        quantity = Pad.field(pane, { numeric = true, limit = 5, title = L.craftCreateQty }, function()
            self:scaleMaterials()
            self:refreshCreate()
        end),
        notes = Pad.field(
            pane,
            { limit = 100, title = L.craftCreateNotes, notes = L.letters.orderNotes },
            changed
        ),
    }
    -- How many of a material are needed, written over the row it is about.
    self.amount = Pad.field(pane, { numeric = true, limit = 5, title = L.craftColumnNeeded }, function(field)
        local material = self.formMaterials[self.editing or 0]
        if material then
            self:setNeeded(material, tonumber(field:GetText()) or 0)
        end
    end)
    self.remove = Parts.hidden(pane, function()
        local index = self:chosenMaterial()
        if index then
            table.remove(self.formMaterials, index)
            self.materialsModified = true
            self:refreshCreate()
            -- On what took its place.
            local after = self.formMaterials[index]
            self.orderPad:begin(after and "material:" .. after.item or "add")
        end
    end)
end

-- The rows are laid out as they are drawn.
function View.layoutDraft() end

function View:setNeeded(material, needed)
    material.needed = math.max(1, math.min(Order.maxQuantity, needed))
    self.materialsModified = true
    self:sharePromises()
    self:refreshCreate()
end

-- The material on the chosen row, if it is one.
function View:chosenMaterial()
    local item = (self.orderPad.told or ""):match("^material:(%d+)$")
    for index, material in ipairs(item and self.formMaterials or {}) do
        if material.item == tonumber(item) then
            return index
        end
    end
end

--- A material chosen from the names is a row at once: how many is changed there.
function View:editMaterial(index, item)
    if not index then
        if #self.formMaterials >= Order.maxMaterials then
            self:setStatus("craftMaterialLimit")
            return
        end
        index = #self.formMaterials + 1
        self.formMaterials[index] = { item = item, needed = 1, promised = 0 }
        self.materialsModified = true
        self:sharePromises()
    end
    self:show("create")
    self.orderPad:begin("material:" .. self.formMaterials[index].item)
end

-- Another word of the service: in the form it is said beside the golden button.
function View:setStatus(key)
    Mouse.setStatus(self, key)
    if self.screen == "create" and self.orderPad and self.orderPad.pane:IsVisible() then
        self:refreshCreate()
    end
end

function View:openForm(row, personal)
    local fields = { notes = self.inputs and self.inputs.notes }
    local kept = row and Pad.unsent(self, fields, true, row.item or row.recipe) or {}
    Mouse.openForm(self, row, personal)
    if row and self.screen == "create" then
        if kept.notes then
            self.inputs.notes:SetText(kept.notes)
            self:refreshCreate()
        end
        self.orderPad:begin("quantity")
    end
end

function View:submit()
    Mouse.submit(self)
    if self.screen ~= "create" then
        Pad.sent(self)
    end
end

function View:targetRow()
    local suppliers, values = self:suppliers(), { { "guild", L.craftWholeGuild } }
    local list = { unpack(suppliers) }
    table.sort(list, function(a, b)
        if a.place ~= b.place then
            return a.place < b.place
        elseif a.online ~= b.online then
            return a.online
        end
        return a.name < b.name
    end)
    for index, row in ipairs(list) do
        local name = display(row.name) .. (row.detail and " · " .. row.detail or "")
        values[index + 1] = { row.id, row.online and name .. " · " .. words.online or name }
    end
    return {
        key = "target",
        name = L.craftAskWho,
        value = self.target and display(self:name(self.target)) or L.craftWholeGuild,
        choices = Pad.list(values, function()
            return self.target or "guild"
        end, function(id)
            self.target = id ~= "guild" and id or nil
            self:refreshCreate()
        end),
        about = self:scopeWords(),
    }
end

-- Who can make it, in words.
function View:scopeWords()
    local suppliers, online = self:suppliers(), 0
    for _, row in ipairs(suppliers) do
        online = online + (row.online and 1 or 0)
    end
    local text = #suppliers == 0 and L.craftNoSuppliers
        or L.craftSuppliers[#suppliers == 1 and 1 or 2]:format(#suppliers, online)
    return addon.CalendarWords.sentence(text) .. "."
end

-- How many of it the player has, of those asked of them.
function View:bagWords(material)
    local asked = self.supply == "share" and material.promised or material.needed
    return Mouse.ui.bagWords(self:inBags(material.item), asked, self.supply)
end

function View:materialRow(index, material)
    local share = self.supply == "share"
    local text, tone = self:bagWords(material)
    return {
        key = "material:" .. material.item,
        item = material.item,
        name = display(self:itemName(material.item)),
        nameColor = Theme.qualityColor(Theme.itemQuality(material.item)),
        text = text,
        textColor = tone,
        value = share and words.share:format(material.promised, material.needed) or tostring(material.needed),
        turn = function(step)
            if share then
                material.promised = math.max(0, math.min(material.needed, material.promised + step))
                self.formPromises[material.item] = material.promised == material.needed and math.huge
                    or material.promised
                self:refreshCreate()
            else
                self:setNeeded(material, material.needed + step)
            end
        end,
        press = function()
            self.editing = index
            self.amount:SetText(tostring(material.needed))
            addon.GamepadPage.write(self.amount)
        end,
        verb = L.gamepadPage.write,
        about = share and words.shareAbout or words.materialAbout,
    }
end

function View:orderRows()
    local quantity = tonumber(self.inputs.quantity:GetText()) or 1
    local rows = {
        {
            key = "recipe",
            item = self.formItem,
            name = display(self.formRecipeName or L.craftChooseRecipe),
            nameColor = Theme.qualityColor(
                self.formService and 4 or self.formItem and Theme.itemQuality(self.formItem) or 1
            ),
            value = L.craftChange,
            verb = L.craftChange,
            press = function()
                self:changeRecipe()
            end,
            about = words.recipeAbout,
        },
        {
            key = "quantity",
            name = L.craftCreateQty,
            value = tostring(quantity),
            field = self.inputs.quantity,
            turn = function(step)
                self.inputs.quantity:SetText(
                    tostring(math.max(1, math.min(Order.maxQuantity, quantity + step)))
                )
                self:scaleMaterials()
                self:refreshCreate()
            end,
        },
        self:targetRow(),
    }
    local function put(row)
        rows[#rows + 1] = row
    end
    local function choice(key, name, list, about)
        local values = {}
        for _, entry in ipairs(list) do
            values[#values + 1] = entry
        end
        local shown
        for _, entry in ipairs(values) do
            shown = entry[1] == self[key] and entry[2] or shown
        end
        put({
            key = key,
            name = name,
            value = shown,
            choices = Pad.list(values, function()
                return self[key]
            end, function(value)
                self[key] = value
                if key == "supply" then
                    self:sharePromises()
                end
                self:refreshCreate()
            end),
            about = about,
        })
    end
    if not self.formService then
        local methods = {}
        for index = 0, 2 do
            methods[index + 1] = { index, L.craftMethods[index] }
        end
        choice("method", L.craftCreateMethod, methods, words.methodAbout)
    end
    local durations = {}
    for index, caption in ipairs(L.craftDurations) do
        durations[index] = { index, caption }
    end
    choice("duration", L.craftCreateDuration, durations, words.durationAbout)
    put({
        key = "notes",
        name = L.craftCreateNotes,
        field = self.inputs.notes,
        about = words.notesAbout,
    })
    put({ title = L.craftCreateMaterials })
    if self.formMaterials[1] then
        local supply = {}
        for index, key in ipairs({ "mine", "maker", "share" }) do
            supply[index] = { key, L.craftSupply[key] }
        end
        choice("supply", words.supply, supply, self.supply == "share" and L.craftLeftToArtisan or nil)
    end
    for index, material in ipairs(self.formMaterials) do
        put(self:materialRow(index, material))
    end
    put({
        key = "add",
        name = L.craftAddMaterial,
        press = function()
            self:addMaterial()
        end,
        off = #self.formMaterials >= Order.maxMaterials and L.craftMaterialLimit or nil,
    })
    return rows
end

function View:orderSummary()
    local facts = {
        { L.padCrafting.profession, display(Names.profession(self.formProfessionName or "")) },
        self.formService and { L.craftCreateMethod, L.craftServiceMethod } or nil,
    }
    -- They are the last rows of the form: here they are seen from the first.
    local materials = {}
    for index, material in ipairs(self.formMaterials) do
        local said, tone = self:bagWords(material)
        materials[index] = {
            material.item,
            L.craftOrderQuantity:format(display(self:itemName(material.item)), material.needed),
            said,
            tone,
        }
    end
    return {
        title = display(self.formRecipeName or L.craftChooseRecipe),
        text = self:scopeWords(),
        facts = facts,
        parts = materials[1] and { { L.craftCreateMaterials, materials } } or nil,
        note = self.partialMaterials and L.craftPartialMaterials or nil,
    }
end

function View:refreshCreate()
    if not self.orderPad or not self.formMaterials then
        return
    end
    if self.pictured ~= self.formProfession then
        -- The same table for the same profession: its picture is drawn once.
        self.pictured = self.formProfession
        self.picture = { file = addon.Art.professionPicture(self.formProfession) }
    end
    local said = self.status:GetText()
    self.orderPad:draw({
        title = L.craftNew,
        text = words.new,
        subject = self.picture,
        rows = self:orderRows(),
        summary = self:orderSummary(),
        answer = said ~= "" and said or nil,
        gold = {
            L.craftCreateSubmit,
            function()
                self:submit()
            end,
            not self.formRecipe and L.craftChooseRecipe or nil,
        },
    })
end

--- What «Altro» offers over the form: a material can only be taken away there.
function View:orderMore()
    return self:chosenMaterial() and { { L.lootRemove, self.remove, own = true } } or {}
end
