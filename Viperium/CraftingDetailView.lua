-- Order detail: steps, next step, materials, history and the other actions.
local _, addon = ...
local L, Order, Audit, Theme = addon.L, addon.Order, addon.OrderAudit, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes
local display, printLine = addon.Widgets.display, addon.Widgets.printLine
local View = addon.CraftingView
local Board = addon.CraftingBoardView
local ui = View.ui
local sideWidth, partsGap, headHeight, timelineRows, materialHeight = 280, 32, 54, 6, 32
local redActions = { release = true, cancel = true, moderate = true }
-- These record an amount: they go through the box of the next step.
local countedActions = { sent = true, receive = true, material = true, refund = true, returned = true }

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
        self.core.platform:read(chat.SendTell, member.target)
    end
end

function View:selectedOrder()
    local key = self.selected
    return key and self.service:get(key.owner, key.id)
end

function View:run(action, argument, order, material)
    order = order or self:selectedOrder()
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
    local status = self.service:act(order, action, argument, material)
    if status == "craftSaved" or status == "craftAwaiting" then
        self.chosenAction, self.quantityFor, self.selectedMaterial = nil, nil, nil
    end
    self:setStatus(status)
    self:refresh()
end

--- Puts an action that records an amount in the box of the next step, where
--- the amount can be changed before the button records it.
function View:choose(action)
    local order = self:selectedOrder()
    if order and self.service:pendingFor(order) then
        self:setStatus("craftAwaiting")
        return
    end
    -- On a narrow page the box is under the other link.
    self.chosenAction, self.detailTab = action, "progress"
    self:setStatus(nil)
    self:refresh()
end

local function promisedLeft(material)
    return material.promised - Order.held(material)
end

-- What the requester promised comes first; more than that can arrive too.
local function materialLeft(material)
    local promised = promisedLeft(material)
    return promised > 0 and promised or material.needed - Order.held(material)
end

-- The material with something left to record: the selected one, else the first.
local function materialWith(order, selected, left, before)
    local material = order.materials[selected]
    if material and left(material) > 0 then
        return selected
    end
    for _, amount in ipairs({ before or left, left }) do
        for index, row in ipairs(order.materials) do
            if amount(row) > 0 then
                return index
            end
        end
    end
end

--- An action that records an amount, as the box of the next step shows it: all
--- that is left, for one material when it is about them. Nil when the player
--- can not do it now.
function View:countedStep(order, action)
    local now = self.core.platform:serverTime()
    local quantity, row, text
    if action == "sent" then
        quantity = order.quantity - order.sent
        text = L.craftStepSend:format(quantity)
    elseif action == "receive" then
        quantity = (order.sent > order.received and order.sent or order.quantity) - order.received
        text = L.craftStepReceive:format(quantity)
    elseif action == "returned" then
        quantity = order.sent - order.received
        text = L.craftStepReceive:format(quantity)
    elseif action == "material" then
        row = materialWith(order, self.selectedMaterial, materialLeft, promisedLeft)
        local material = order.materials[row]
        if material then
            local name = display(self:itemName(material.item))
            quantity = materialLeft(material)
            text = quantity == 1 and L.craftStepMissingOne:format(name)
                or L.craftStepMissing:format(quantity, name)
        end
    elseif action == "refund" then
        row = materialWith(order, self.selectedMaterial, Order.held)
        local material = order.materials[row]
        quantity = material and Order.held(material)
        text = L.craftMaterialsOutstanding:format(
            Order.materialBalance(order),
            display(self:name(order.materialHolder))
        )
    end
    local argument = { quantity = quantity, row = row or 0 }
    if quantity and Order.canApply(order, self.core.character, action, argument, now) then
        return {
            action = action,
            caption = self:actionName(order, action),
            text = text,
            quantity = quantity,
            material = row,
        }
    end
end

-- The single next step of an order for the player, or nil.
function View:nextStep(order)
    local service, core = self.service, self.core
    local now, me = core.platform:serverTime(), core.character
    local owner, artisan = order.owner == me, order.assignee == me
    local state = Order.state(order, now)
    local pending = service:pendingFor(order)
    if pending then
        return nil
    end
    local option = service:deliverySuggestions(order)[1]
    if option then
        local source = L.craftObservationMethods[option.source]
        local text = option.row > 0
                and L.craftConfirmMaterialObservation:format(
                    self:actionName(order, option.action),
                    option.quantity,
                    option.row,
                    source
                )
            or L.craftConfirmObservation:format(
                self:actionName(order, option.action),
                option.quantity,
                source
            )
        return { action = "observation", option = option, caption = L.craftConfirmDelivery, text = text }
    end
    if
        not owner
        and state == "open"
        and service:eligible(me, order)
        and not service:publicClaim(order, now)
    then
        return { action = "claim", caption = L.craftTakeOrder, text = L.craftStepClaim }
    end
    -- Who held it before still has materials: nobody else can take it until
    -- the requester confirms that they came back.
    if owner and Order.open(order, now) and not order.assignee and Order.materialBalance(order) > 0 then
        return self:countedStep(order, "refund")
    end
    if Order.open(order, now) and owner and service:candidate(order) then
        return {
            action = "confirm",
            caption = L.craftActionNames.confirm,
            text = L.craftProvisional:format(display(self:name(service:candidate(order)))),
        }
    end
    if artisan and service:canDraft(order) then
        local ready = service:inBags(order)
        if ready or order.status == "working" or order.sent > 0 then
            return {
                action = "mail",
                caption = L.craftDraftMail,
                text = ready and L.craftStepMail or L.craftStepSend:format(order.quantity - order.sent),
            }
        end
    end
    if artisan and Order.open(order, now) then
        if order.status == "assigned" or order.status == "materials" then
            for _, material in ipairs(order.materials) do
                if promisedLeft(material) > 0 then
                    return self:countedStep(order, "material")
                end
            end
            return { action = "work", caption = L.craftActionNames.work, text = L.craftStepWork }
        end
        if order.sent < order.quantity then
            return self:countedStep(order, "sent")
        end
    end
    if owner and Order.receivable(order, now) and order.sent > order.received then
        return self:countedStep(order, "receive")
    end
    if owner and Order.revivable(order, now) then
        return {
            action = "extend",
            argument = Order.defaultDuration,
            caption = L.craftActionNames.extend,
            text = L.craftExpiredExtend,
        }
    end
    if owner and not Order.open(order, now) then
        return self:countedStep(order, "refund")
    end
end

-- From the list a step that needs a quantity opens the order instead.
function View:runStep(order, step, fromList)
    if not step then
        return
    end
    if step.action == "observation" then
        self:setStatus(self.service:confirmDelivery(order, step.option))
        self:refresh()
    elseif step.action == "mail" then
        self:setStatus(self.service:draftMail(order))
        self:refresh()
    elseif step.quantity and fromList then
        self:selectOrder(order)
    elseif step.quantity then
        self:run(step.action, tonumber(self.quantity:GetText()) or step.quantity, order, step.material)
    else
        self:run(step.action, step.argument, order)
    end
end

-- Every other action the player may take on the order, in menu order.
function View:otherActions(order, primary)
    local service, core = self.service, self.core
    local now, me = core.platform:serverTime(), core.character
    local owner, artisan = order.owner == me, order.assignee == me
    local rows = {}
    local function add(action, available)
        if available and action ~= primary then
            rows[#rows + 1] = action
        end
    end
    if service:canDraft(order) then
        add("mail", true)
    end
    local extend, method = false, false
    if Order.open(order, now) then
        add("claim", not owner and order.status == "open" and service:eligible(me, order))
        add("confirm", owner and service:candidate(order) ~= nil)
        local none = { quantity = 0, row = 0 }
        add("wait", order.status ~= "materials" and Order.canApply(order, me, "wait", none, now))
        add("work", order.status ~= "working" and Order.canApply(order, me, "work", none, now))
        add("release", artisan and order.sent == 0 and order.received == 0)
        add("sent", self:countedStep(order, "sent") ~= nil)
        add("material", self:countedStep(order, "material") ~= nil)
        local manages = owner or (not order.target and service:canModerate(me))
        if manages then
            extend = true
            method = order.sent == 0 and order.received == 0 and not order.service
        end
        add("public", owner and order.target and order.status == "open")
        add("cancel", owner)
        add("moderate", not owner and not order.target and service:canModerate(me))
    end
    if owner and Order.revivable(order, now) then
        extend = true
    end
    add("receive", self:countedStep(order, "receive") ~= nil)
    add("refund", self:countedStep(order, "refund") ~= nil)
    add("returned", self:countedStep(order, "returned") ~= nil)
    return rows, extend, method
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

function View:buildDetail(detail)
    -- What the order is about, on top; who asked it is in the path.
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

    local progress = Theme.part(detail, L.craftProgress)
    self.progressPanel = progress
    local body = progress.body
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
    local nextBox = CreateFrame("Frame", nil, body)
    nextBox:SetPoint("TOPLEFT", 0, -68)
    nextBox:SetPoint("TOPRIGHT", 0, -68)
    nextBox:SetHeight(54)
    Theme.rectangle(nextBox, Theme.hex("#3A3018", 0.5)):SetAllPoints()
    Theme.outline(nextBox, colors.gold)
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
        self.materialRows[index] = row
    end

    local history = Theme.part(detail, L.craftHistoryTitle)
    history:SetPoint("TOPRIGHT", 0, -headHeight)
    history:SetPoint("BOTTOMRIGHT", 0, 22)
    self.historyPanel = history
    self:buildHistory(history.body)
end

function View:buildHistory(body)
    self.timeline = {}
    for index = 1, timelineRows do
        local row = CreateFrame("Frame", nil, body)
        row:SetHeight(36)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 38)
        row:SetPoint("TOPRIGHT", 0, -(index - 1) * 38)
        row.dot = Theme.rectangle(row, colors.gold, "ARTWORK")
        row.dot:SetSize(8, 8)
        row.dot:SetPoint("TOPLEFT", 0, -4)
        row.title = ui.text(row, "meta", colors.text)
        row.title:SetPoint("TOPLEFT", 16, 0)
        row.title:SetPoint("TOPRIGHT", 0, 0)
        row.title:SetWordWrap(false)
        row.when = ui.text(row, "meta", Theme.hex("#9FAD9C"))
        row.when:SetPoint("TOPLEFT", 16, -16)
        row.when:SetPoint("TOPRIGHT", 0, -16)
        row.when:SetWordWrap(false)
        self.timeline[index] = row
    end
    self.historyRetry = Theme.link(body, L.craftAuditRefresh, function()
        local order = self:selectedOrder()
        if order then
            self:setStatus(Audit.request(self.service, order))
            self:refresh()
        end
    end)
    self.historyRetry:SetPoint("TOPLEFT", 0, 0)

    -- Facts above the action buttons, bottom-aligned.
    local actions = CreateFrame("Frame", nil, body)
    actions:SetPoint("BOTTOMLEFT")
    actions:SetPoint("BOTTOMRIGHT")
    actions:SetHeight(30)
    self.actionArea = actions
    self.actionButtons = {}
    self.extendMenu = CreateFrame("DropdownButton", nil, actions, "WowStyle1DropdownTemplate")
    self.extendMenu:SetSize(110, 26)
    self.extendMenu:SetDefaultText(L.craftActionNames.extend)
    self.extendMenu:SetupMenu(function(_, menu)
        for index, label in ipairs(L.craftDurations) do
            menu:CreateButton(label, function()
                self:run("extend", index)
            end)
        end
    end)
    self.methodMenu = CreateFrame("DropdownButton", nil, actions, "WowStyle1DropdownTemplate")
    self.methodMenu:SetSize(110, 26)
    self.methodMenu:SetDefaultText(L.craftCreateMethod)
    self.methodMenu:SetupMenu(function(_, menu)
        local order = self:selectedOrder()
        for index = 0, 2 do
            if order and order.method ~= index then
                menu:CreateButton(L.craftMethods[index], function()
                    self:run("method", index)
                end)
            end
        end
    end)
    self.copyReference = Theme.actionButton(actions, "secondary", L.craftCopyReference, 120, function()
        local order = self:selectedOrder()
        if order and self.canCopyReference then
            self.copyingReference = true
            self.copyReference:Hide()
            self.reference:SetText("VM-" .. order.id)
            self.reference:Show()
            self.reference:SetFocus()
            self.reference:HighlightText()
        end
    end, 30)
    local reference = Theme.textField(actions, 120, "", 19)
    reference:SetHeight(30)
    reference:SetScript("OnEditFocusLost", function()
        self.copyingReference = nil
        reference:Hide()
        self.copyReference:SetShown(self.canCopyReference)
    end)
    reference:Hide()
    self.reference = reference
    self.contact = Theme.actionButton(actions, "secondary", L.profileContact, 96, function()
        local order = self:selectedOrder()
        if order then
            self:contactParty(order)
        end
    end, 30)
    self.facts = {}
    for index = 1, 4 do
        local key = ui.text(body, "meta", colors.muted)
        local value = ui.text(body, "meta", colors.text)
        value:SetJustifyH("RIGHT")
        value:SetWordWrap(false)
        self.facts[index] = { key = key, value = value }
    end
end

local function actionButton(self, index)
    local control = self.actionButtons[index]
    if not control then
        control = Theme.actionButton(self.actionArea, "secondary", "", 100, function(button)
            local action = button.action
            if action == "mail" then
                local order = self:selectedOrder()
                if order then
                    self:setStatus(self.service:draftMail(order))
                    self:refresh()
                end
            elseif countedActions[action] then
                self:choose(action)
            else
                self:run(action)
            end
        end, 30)
        self.actionButtons[index] = control
    end
    return control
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

function View:refreshDetail()
    local order = self:selectedOrder()
    if not order or not self.core.roster.members[order.owner] then
        self:show("board")
        return
    end
    self:layoutDetail(self.width or 600)
    local service, core = self.service, self.core
    local now, me = core.platform:serverTime(), core.character
    local state = Order.state(order, now)
    local owner, artisan = order.owner == me, order.assignee == me
    local ownerName = display(self:name(order.owner))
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

    -- Steps.
    self.progressPanel.count:SetText(owner and L.craftYouRequester or artisan and L.craftYouArtisan or "")
    local reached = Board.steps[state] or Board.steps[order.status] or 1
    local open = Order.open(order, now)
    for index, circle in ipairs(self.nodes) do
        setNode(
            circle,
            index,
            index <= reached and "done" or (open and index == reached + 1) and "current" or nil
        )
    end
    self.connectorDone:SetWidth(math.max(1, (self.stepWidth or 50) * (reached - 1)))

    -- One note line: what blocks or explains the current state.
    local note
    local candidate = owner and service:candidate(order)
    local pending = service:pendingFor(order)
    if service:incompatible(order, now) then
        note = L.craftIncompatible
    elseif order.assignee and open and not service:eligible(order.assignee, order) then
        note = L.craftNoEligibility
    elseif pending and pending.evidence then
        note = L.craftEvidencePending
    elseif pending then
        note = pending.action == "claim" and L.craftPendingClaim or L.craftAwaiting
    elseif service:deliveryOutcome(order) then
        note = L.craftEvidenceOutcomes[service:deliveryOutcome(order)]
    elseif order.service and open and (owner or artisan) and not candidate then
        note = L.craftServiceHint
    end
    self.detailNote:SetShown(note ~= nil)
    Theme.setText(self.detailNote, note or "")

    -- The next step, or the action chosen among the others.
    local step = self.chosenAction and not pending and self:countedStep(order, self.chosenAction)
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
    local top = step and 134 or 68
    if note == nil and not step then
        top = 54
    end

    -- Materials.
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

    self:refreshHistory(order, step and step.action)
end

local function timelineEntries(self, order)
    local entries, status = Audit.entries(self.service, order)
    if entries then
        return entries, nil
    end
    return nil, status
end

function View:refreshHistory(order, primary)
    local core = self.core
    local entries, status = timelineEntries(self, order)
    local rows = {}
    if entries then
        for index = #entries, 1, -1 do
            local entry = entries[index]
            local action = self:actionName(order, entry.action)
            local material = order.materials[entry.row]
            if material then
                action = action .. " · " .. display(self:itemName(material.item))
            end
            rows[#rows + 1] = {
                title = L.craftTimelineRow:format(display(self:name(entry.actor)), action, entry.quantity),
                when = date(L.profileDateFormat, entry.at)
                    .. " · "
                    .. L.craftObservationMethods[entry.source],
            }
        end
    elseif order.lastAction then
        rows[#rows + 1] = {
            title = L.craftEvidence:format(self:actionName(order, order.lastAction)),
            when = date(L.profileDateFormat, order.changed),
        }
    end
    rows[#rows + 1] = {
        title = L.craftTimelineCreated:format(display(self:name(order.owner))),
        when = date(L.profileDateFormat, order.created),
    }
    local retry = not core.rosterStaleAt
        and order.owner ~= core.character
        and (status == "craftAuditRetry" or status == "craftAuditRequested")
    self.historyRetry:SetShown(retry and status == "craftAuditRetry")
    local offset = retry and status == "craftAuditRetry" and 30 or 0

    -- Facts.
    local facts = {
        { L.craftFactRequester, display(self:name(order.owner)) },
    }
    if order.assignee then
        facts[#facts + 1] = { L.craftFactArtisan, display(self:name(order.assignee)) }
    elseif order.target then
        facts[#facts + 1] = { L.craftFactTarget, display(self:name(order.target)) }
    end
    facts[#facts + 1] =
        { L.craftCreateMethod, order.service and L.craftServiceMethod or L.craftMethods[order.method] }
    if order.notes ~= "" then
        facts[#facts + 1] = { L.craftFactNotes, L.craftQuoted:format(display(order.notes)) }
    end

    -- Other actions, wrapped from the bottom.
    local actions, extend, method = self:otherActions(order, primary)
    local width = self.historyWidth or 246
    local controls = {}
    local other = order.owner == core.character and order.assignee or order.owner
    if other and other ~= core.character and core.platform.api.ChatFrameUtil then
        controls[#controls + 1] = self.contact
    end
    self.contact:SetShown(controls[1] == self.contact)
    for index, action in ipairs(actions) do
        local control = actionButton(self, index)
        control.action = action
        local caption = action == "mail" and L.craftDraftMail or self:actionName(order, action)
        control:SetText(caption)
        Theme.setText(control.label, caption)
        Theme.styleButton(control, redActions[action] and "red" or "secondary")
        control:SetWidth(math.min(width, math.ceil(Theme.textWidth(control.label, 7)) + 24))
        controls[#controls + 1] = control
    end
    for index = #actions + 1, #self.actionButtons do
        self.actionButtons[index]:Hide()
    end
    self.extendMenu:SetShown(extend)
    if extend then
        controls[#controls + 1] = self.extendMenu
    end
    self.methodMenu:SetShown(method)
    if method then
        controls[#controls + 1] = self.methodMenu
    end
    self.canCopyReference = order.assignee
            and (order.assignee == core.character or order.owner == core.character)
        or order.materialHolder == core.character
    if not self.canCopyReference and self.copyingReference then
        self.reference:ClearFocus()
    end
    self.copyReference:SetShown(self.canCopyReference and not self.copyingReference)
    self.reference:SetShown(self.canCopyReference and self.copyingReference == true)
    if self.canCopyReference then
        controls[#controls + 1] = self.copyingReference and self.reference or self.copyReference
    end
    local x, line = 0, 0
    for _, control in ipairs(controls) do
        local w = control:GetWidth() or 100
        if x > 0 and x + w > width then
            x, line = 0, line + 1
        end
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", x, -line * 34)
        control:Show()
        x = x + w + 6
    end
    local actionHeight = #controls > 0 and (line + 1) * 34 or 0
    self.actionArea:SetHeight(math.max(1, actionHeight))
    local factTop = actionHeight + #facts * 20 + 8
    for index, fact in ipairs(self.facts) do
        local row = facts[index]
        fact.key:SetShown(row ~= nil)
        fact.value:SetShown(row ~= nil)
        if row then
            local y = factTop - (index - 1) * 20
            fact.key:ClearAllPoints()
            fact.key:SetPoint("BOTTOMLEFT", self.actionArea, "BOTTOMLEFT", 0, y - 16)
            fact.value:ClearAllPoints()
            fact.value:SetPoint("BOTTOMRIGHT", self.actionArea, "BOTTOMRIGHT", 0, y - 16)
            fact.value:SetPoint("LEFT", fact.key, "RIGHT", 8, 0)
            Theme.setText(fact.key, row[1])
            Theme.setText(fact.value, row[2])
        end
    end
    local panelHeight = (self.historyPanel:GetHeight() or 300) - sizes.partHeader - sizes.partGap
    local fit = math.max(0, math.floor((panelHeight - factTop - offset - 10) / 38))
    for index, row in ipairs(self.timeline) do
        local entry = index <= fit and rows[index]
        row:SetShown(not not entry)
        if entry then
            row:SetPoint("TOPLEFT", 0, -offset - (index - 1) * 38)
            row:SetPoint("TOPRIGHT", 0, -offset - (index - 1) * 38)
            row.dot:SetColorTexture(unpack(index == 1 and colors.goldTitle or colors.gold))
            Theme.setText(row.title, entry.title)
            Theme.setText(row.when, entry.when)
        end
    end
end
