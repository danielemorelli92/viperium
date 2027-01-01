local _, addon = ...
-- The page of an order: what it is about, the steps done, the next one and the
-- materials. What the player can do is in CraftingStepView, the column beside it
-- in CraftingHistoryView.
local L, Order, Theme = addon.L, addon.Order, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes
local display = addon.Widgets.display
local View = addon.CraftingView
local Board = addon.CraftingBoardView
local ui = View.ui
local sideWidth, partsGap, headHeight, materialHeight = 280, 32, 54, 32

function View:canViewAudit()
    if not self.core.rosterStaleAt then
        self.auditViewGuild = self.core.guild
        self.auditViewAllowed = self.service:canModerate(self.core.character)
    end
    return self.auditViewGuild == self.core.guild and self.auditViewAllowed == true
end

function View.remaining(_, seconds)
    seconds = math.max(0, seconds or 0)
    local days, hours = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600)
    if days > 0 then
        return L.craftRemainingDays:format(days, hours)
    end
    return hours > 0 and L.craftRemainingHours:format(hours) or L.craftRemainingSoon
end

function View:selectOrder(order)
    if not addon.pageAvailable("crafting") then
        return
    end
    self:need("detail")
    self.selected = { owner = order.owner, id = order.id }
    self.reference:ClearFocus()
    self.chosenAction, self.quantityFor, self.selectedMaterial = nil, nil, nil
    self.detailTab = "progress"
    self.service:request(order)
    self:show("detail")
end

--- Shows an order in the list, open in its row.
function View:previewOrder(order)
    self:show("board")
    self.board:preview(order)
end

--- Whispers to the other side of an order.
function View:contactParty(order)
    local other = order.owner == self.core.character and order.assignee or order.owner
    local member = other and self.core.roster.members[other]
    local chat = self.core.platform.api.ChatFrameUtil
    if member and chat then
        local name = order.service and self.core.crafting:recipeName(order)
            or addon.DeliveryReader.itemInfo(self.core.platform, order.item)
        local kind = other == order.owner and "make" or "order"
        addon.GameWindows.whisper(self.core.platform, member.target, nil, { kind = kind, item = name })
    end
end

function View:selectedOrder()
    local key = self.selected
    return key and self.service:get(key.owner, key.id)
end

local function node(parent)
    local circle = CreateFrame("Frame", nil, parent)
    circle:SetSize(26, 26)
    circle.ring = Theme.disc(circle, 26, colors.muted, "BORDER", 0)
    circle.ring:SetPoint("CENTER")
    circle.fill = Theme.disc(circle, 22, colors.content, "BORDER", 1)
    circle.fill:SetPoint("CENTER")
    circle.mark = Theme.text(circle, "meta")
    circle.mark:SetPoint("CENTER")
    circle.label = Theme.text(parent, "meta")
    circle.label:SetPoint("TOP", circle, "BOTTOM", 0, -4)
    circle.label:SetJustifyH("CENTER")
    circle.label:SetWordWrap(false)
    return circle
end

local function setNode(circle, index, mode)
    local done, current = mode == "done", mode == "current"
    local color = done and colors.successText or current and colors.goldTitle or Theme.hex("#8A968C")
    circle.fill:SetVertexColor(
        unpack(done and Theme.chipStyles.green[1] or current and Theme.chipStyles.gold[1] or colors.content)
    )
    circle.ring:SetVertexColor(unpack(color))
    circle.mark:SetTextColor(unpack(color))
    circle.label:SetTextColor(unpack(color))
    Theme.setText(circle.mark, done and "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t" or tostring(index))
end

-- What the order is about, on top; who asked it is in the path.
local function buildHead(self, detail)
    local head = CreateFrame("Frame", nil, detail)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(headHeight)
    self.detailItem = Theme.itemSlot(head, 38)
    self.detailItem:SetPoint("TOPLEFT")
    self.detailName = ui.text(head, "bar", colors.goldTitle)
    self.detailName:SetWordWrap(false)
    self.detailDue = ui.text(head, "body", colors.muted)
    self.detailDue:SetPoint("TOPRIGHT", 0, -12)
    self.detailDue:SetJustifyH("RIGHT")
    self.detailState = Theme.chip(head, "gold", "")
    self.detailScope = Theme.chip(head, "sky", "")
    self.detailScope:SetPoint("LEFT", self.detailState, "RIGHT", 6, 0)
    self.detailSwitch = Theme.link(head, L.craftHistory, function()
        self.detailTab = self.detailTab == "history" and "progress" or "history"
        self:refresh()
    end)
    self.detailSwitch:SetPoint("TOPRIGHT", 0, -8)
end

local function buildNodes(self, body)
    self.connector = Theme.rectangle(body, Theme.hex("#3A463F"), "BACKGROUND")
    self.connector:SetHeight(2)
    self.connectorDone = Theme.rectangle(body, colors.successText, "BACKGROUND")
    self.connectorDone:SetHeight(2)
    self.nodes = {}
    for index = 1, 5 do
        self.nodes[index] = node(body)
        self.nodes[index].label:SetText(L.craftSteps[index])
    end
    self.detailNote = ui.text(body, "meta", colors.muted)
    self.detailNote:SetPoint("TOPLEFT", 0, -50)
    self.detailNote:SetPoint("TOPRIGHT", 0, -50)
    self.detailNote:SetWordWrap(false)
end

local function buildNextBox(self, body)
    local nextBox = CreateFrame("Frame", nil, body)
    nextBox:SetPoint("TOPLEFT", 0, -68)
    nextBox:SetPoint("TOPRIGHT", 0, -68)
    nextBox:SetHeight(54)
    Theme.roundBox(nextBox, Theme.hex("#3A3018", 0.5), colors.gold)
    self.nextBox = nextBox
    local nextCaption = ui.caption(nextBox, L.craftNextStep)
    nextCaption:SetTextColor(unpack(colors.goldTitle))
    nextCaption:SetPoint("TOPLEFT", 12, -9)
    self.nextText = ui.text(nextBox, "body", colors.text)
    self.nextText:SetPoint("TOPLEFT", 12, -26)
    self.nextText:SetWordWrap(false)
    self.detailPrimary = Theme.actionButton(nextBox, "primary", L.craftTakeOrder, 170, function()
        local order = self:selectedOrder()
        if order then
            self:runStep(order, self.detailStep)
        end
    end, 34)
    self.detailPrimary:SetPoint("RIGHT", -10, 0)
    local quantity = Theme.textField(nextBox, 52, "", 5)
    quantity:SetHeight(34)
    quantity:SetNumeric(true)
    quantity:SetPoint("RIGHT", self.detailPrimary, "LEFT", -8, 0)
    self.quantity = quantity
    self.nextText:SetPoint("RIGHT", quantity, "LEFT", -10, 0)
end

local function buildMaterialRow(self, body, index)
    local strip = self.materialStrip
    local row = Theme.tableRow(body, function()
        self.selectedMaterial = index
        self:refresh()
    end)
    row:SetHeight(materialHeight)
    row:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", 0, -(index - 1) * materialHeight)
    row:SetPoint("TOPRIGHT", strip, "BOTTOMRIGHT", 0, -(index - 1) * materialHeight)
    row.slot = Theme.itemSlot(row, 24)
    row.slot:SetPoint("LEFT", 4, 0)
    row.name = ui.text(row, "body", colors.text)
    row.name:SetPoint("LEFT", 36, 0)
    row.name:SetWordWrap(false)
    row.count = ui.text(row, "body", colors.mint)
    row.count:SetPoint("RIGHT", -4, 0)
    row.count:SetJustifyH("RIGHT")
    row.count:SetWidth(60)
    row.source = ui.text(row, "meta", colors.muted)
    row.source:SetPoint("RIGHT", row.count, "LEFT", -10, 0)
    row.source:SetJustifyH("RIGHT")
    row.source:SetWordWrap(false)
    row.name:SetPoint("RIGHT", row.source, "LEFT", -10, 0)
    return row
end

local function buildMaterialList(self, body)
    local strip = CreateFrame("Frame", nil, body)
    strip:SetPoint("TOPLEFT", 0, -134)
    strip:SetPoint("TOPRIGHT", 0, -134)
    strip:SetHeight(26)
    Theme.line(strip, "BOTTOM", colors.divider)
    local materialsCaption = ui.caption(strip, L.craftMaterialsCaption)
    materialsCaption:SetPoint("LEFT")
    self.materialsFor = ui.text(strip, "meta", colors.muted)
    self.materialsFor:SetPoint("LEFT", materialsCaption, "RIGHT", 8, 0)
    self.materialStrip = strip
    self.materialRows = {}
    for index = 1, Order.maxMaterials do
        self.materialRows[index] = buildMaterialRow(self, body, index)
    end
end

function View:buildDetail(detail)
    buildHead(self, detail)
    local progress = Theme.part(detail, L.craftProgress)
    self.progressPanel = progress
    buildNodes(self, progress.body)
    buildNextBox(self, progress.body)
    buildMaterialList(self, progress.body)
    local history = Theme.part(detail, L.craftHistoryTitle)
    history:SetPoint("TOPRIGHT", 0, -headHeight)
    history:SetPoint("BOTTOMRIGHT", 0, 22)
    self.historyPanel = history
    self:buildHistory(history.body)
end

function View:layoutDetail(width)
    if not self.progressPanel then
        return
    end
    local wide = width >= View.sideWidth
    local history = self.detailTab == "history"
    self.progressPanel:ClearAllPoints()
    self.progressPanel:SetPoint("TOPLEFT", 0, -headHeight)
    self.progressPanel:SetPoint("BOTTOMRIGHT", wide and -(sideWidth + partsGap) or 0, 22)
    self.progressPanel:SetShown(wide or not history)
    self.historyPanel:SetWidth(wide and sideWidth or width)
    self.historyPanel:SetShown(wide or history)
    self.detailSwitch:SetShown(not wide)
    self.detailDue:SetShown(wide)
    local inner = wide and width - sideWidth - partsGap or width
    -- Five equal columns: each node and its label centered in its column.
    local step = inner / 5
    for index, circle in ipairs(self.nodes) do
        circle:ClearAllPoints()
        circle:SetPoint("TOPLEFT", math.floor((index - 0.5) * step) - 13, 0)
        circle.label:SetWidth(math.floor(step) - 4)
    end
    self.connector:ClearAllPoints()
    self.connector:SetPoint("TOPLEFT", math.floor(step / 2), -12)
    self.connector:SetWidth(math.floor(step * 4))
    self.connectorDone:ClearAllPoints()
    self.connectorDone:SetPoint("TOPLEFT", math.floor(step / 2), -12)
    self.stepWidth = step
    self.historyWidth = wide and sideWidth or width
end

local function drawHead(self, order, now)
    local color = Theme.setItemSlot(self.detailItem, order.item ~= 0 and order.item or nil, order.variant)
    local pictured = self.detailItem.itemLink ~= nil
    self.detailItem:SetShown(pictured)
    local title = display(self:orderTitle(order))
    if not order.service and order.quantity > 1 then
        title = L.craftOrderQuantity:format(title, order.quantity)
    end
    Theme.setText(self.detailName, title)
    self.detailName:SetTextColor(unpack(order.service and Theme.qualityColor(4) or color))
    self.detailName:ClearAllPoints()
    self.detailName:SetPoint("TOPLEFT", pictured and 50 or 0, 0)
    self.detailName:SetPoint(
        "RIGHT",
        self.detailDue:IsShown() and self.detailDue or self.detailSwitch,
        "LEFT",
        -10,
        0
    )
    self.detailState:ClearAllPoints()
    self.detailState:SetPoint("TOPLEFT", pictured and 50 or 0, -22)
    Theme.setChip(
        self.detailScope,
        order.target and "gold" or "sky",
        order.target and L.craftPersonal or L.craftPublic
    )
    local style, chip = Board.stateChip(self, order, now)
    Theme.setChip(self.detailState, style, chip)
    Theme.setLink(self.detailSwitch, self.detailTab == "history" and L.craftProgress or L.craftHistoryTitle)
    Theme.setText(
        self.detailDue,
        Order.open(order, now) and L.craftDueIn:format(self:remaining(Order.workUntil(order) - now)) or ""
    )
end

-- The five steps of an order: those behind it and the one it waits for.
local function drawNodes(self, order, now)
    local me = self.core.character
    self.progressPanel.count:SetText(
        order.owner == me and L.craftYouRequester or order.assignee == me and L.craftYouArtisan or ""
    )
    local reached = Board.steps[Order.state(order, now)] or Board.steps[order.status] or 1
    local open = Order.open(order, now)
    for index, circle in ipairs(self.nodes) do
        setNode(
            circle,
            index,
            index <= reached and "done" or (open and index == reached + 1) and "current" or nil
        )
    end
    self.connectorDone:SetWidth(math.max(1, (self.stepWidth or 50) * (reached - 1)))
end

-- One line on what blocks or explains the current state, or nil.
local function noteOf(self, order, now)
    local service, me = self.service, self.core.character
    local owner, artisan = order.owner == me, order.assignee == me
    local candidate = owner and service:candidate(order)
    local open, pending = Order.open(order, now), service:pendingFor(order)
    if service:incompatible(order, now) then
        return L.craftIncompatible
    elseif order.assignee and open and not service:eligible(order.assignee, order) then
        return L.craftNoEligibility
    elseif pending and pending.evidence then
        return L.craftEvidencePending
    elseif pending then
        return pending.action == "claim" and L.craftPendingClaim or L.craftAwaiting
    elseif service:deliveryOutcome(order) then
        return L.craftEvidenceOutcomes[service:deliveryOutcome(order)]
    elseif order.service and open and (owner or artisan) and not candidate then
        return L.craftServiceHint
    end
end

View.noteOf = noteOf

-- The next step, or the action chosen among the others.
local function drawStep(self, order)
    local step = self.chosenAction
        and not self.service:pendingFor(order)
        and self:countedStep(order, self.chosenAction)
    if not step then
        self.chosenAction, step = nil, self:nextStep(order)
    end
    self.detailStep = step
    self.nextBox:SetShown(step ~= nil)
    if step then
        Theme.setText(self.nextText, step.text or "")
        self.detailPrimary:SetText(step.caption)
        Theme.setText(self.detailPrimary.label, step.caption)
        self.detailPrimary:SetWidth(
            math.max(120, math.ceil(Theme.textWidth(self.detailPrimary.label, 7)) + 28)
        )
        self.quantity:SetShown(step.quantity ~= nil)
        local subject = table.concat({ step.action, step.material or 0, step.quantity or 0 }, "/")
        if step.quantity and self.quantityFor ~= subject then
            self.quantityFor = subject
            self.quantity:SetText(tostring(step.quantity))
        end
    end
    return step
end

local function drawMaterials(self, order, step, top)
    local materials = order.materials
    self.materialStrip:SetShown(#materials > 0)
    self.materialStrip:SetPoint("TOPLEFT", 0, -top)
    self.materialStrip:SetPoint("TOPRIGHT", 0, -top)
    Theme.setText(
        self.materialsFor,
        order.service and ""
            or order.quantity == 1 and L.craftMaterialsForOne
            or L.craftMaterialsForCount:format(order.quantity)
    )
    local panelHeight = (self.progressPanel:GetHeight() or 300) - sizes.partHeader - sizes.partGap
    local fit = math.max(0, math.floor((panelHeight - top - 26) / materialHeight))
    local ownerName = display(self:name(order.owner))
    for index, row in ipairs(self.materialRows) do
        local material = index <= fit and materials[index]
        row:SetShown(not not material)
        if material then
            Theme.setItemSlot(row.slot, material.item)
            Theme.setText(row.name, display(self:itemName(material.item)))
            local source = material.promised > 0 and L.craftMaterialsFrom:format(ownerName)
                or L.craftMaterialsArtisan
            Theme.setText(row.source, source)
            local held = Order.held(material)
            Theme.setText(row.count, ("%d/%d"):format(held, material.needed))
            row.count:SetTextColor(unpack(held >= material.needed and colors.mint or Theme.hex("#F2A08F")))
            Theme.stripeRow(row, index)
            Theme.selectRow(row, (step and step.material or self.selectedMaterial) == index)
        end
    end
end

function View:refreshDetail()
    local order = self:selectedOrder()
    if not order or not self.core.roster.members[order.owner] then
        self:show("board")
        return
    end
    self:layoutDetail(self.width or 600)
    local now = self.core.platform:serverTime()
    drawHead(self, order, now)
    drawNodes(self, order, now)
    local note = noteOf(self, order, now)
    self.detailNote:SetShown(note ~= nil)
    Theme.setText(self.detailNote, note or "")
    local step = drawStep(self, order)
    drawMaterials(self, order, step, step and 134 or note and 68 or 54)
    self:refreshHistory(order, step and step.action)
end
