-- Order detail: steps, next step, materials, history and the other actions.
local _, addon = ...
local L, Order, Audit, Theme = addon.L, addon.Order, addon.OrderAudit, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes
local display, printLine = addon.Widgets.display, addon.Widgets.printLine
local View = addon.CraftingView
local Board = addon.CraftingBoardView
local ui = View.ui
local sideWidth, timelineRows, materialHeight = 270, 6, 32
local redActions = { release = true, cancel = true, moderate = true }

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
    self.quantity:SetText("")
    self.quantityFor, self.selectedMaterial = nil, nil
    self.detailTab = "progress"
    self.service:request(order)
    self:show("detail")
end

-- On a wide page a row fills the side card; otherwise it opens the order.
function View:previewOrder(order)
    if self.wide then
        self.board:preview(order)
    else
        self:selectOrder(order)
    end
end

function View:selectedOrder()
    local key = self.selected
    return key and self.service:get(key.owner, key.id)
end

function View:run(action, argument, order)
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
    local quantity = argument or tonumber(self.quantity:GetText())
    local status = self.service:act(order, action, quantity, self.selectedMaterial)
    if status == "craftSaved" or status == "craftAwaiting" then
        self.quantity:SetText("")
        self.quantityFor, self.selectedMaterial = nil, nil
    end
    self:setStatus(status)
    self:refresh()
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
    if Order.open(order, now) and owner and service:candidate(order) then
        return {
            action = "confirm",
            caption = L.craftActionNames.confirm,
            text = L.craftProvisional:format(display(self:name(service:candidate(order)))),
        }
    end
    if artisan and service:canDraft(order) then
        return { action = "mail", caption = L.craftDraftMail, text = L.craftStepMail }
    end
    if artisan and Order.open(order, now) then
        if order.status == "assigned" or order.status == "materials" then
            for index, material in ipairs(order.materials) do
                if material.promised > material.received then
                    return {
                        action = "material",
                        caption = L.craftActionNames.material,
                        text = L.craftStepMissing:format(
                            material.promised - material.received,
                            display(self:itemName(material.item))
                        ),
                        quantity = material.promised - material.received,
                        material = index,
                    }
                end
            end
            return { action = "work", caption = L.craftActionNames.work, text = L.craftStepWork }
        end
        local left = order.quantity - order.sent
        if left > 0 then
            return {
                action = "sent",
                caption = self:actionName(order, "sent"),
                text = L.craftStepSend:format(left),
                quantity = left,
            }
        end
    end
    if owner and Order.receivable(order, now) and order.sent > order.received then
        return {
            action = "receive",
            caption = self:actionName(order, "receive"),
            text = L.craftStepReceive:format(order.sent - order.received),
            quantity = order.sent - order.received,
        }
    end
    if owner and Order.revivable(order, now) then
        return {
            action = "extend",
            argument = Order.defaultDuration,
            caption = L.craftActionNames.extend,
            text = L.craftExpiredExtend,
        }
    end
    if owner and not Order.open(order, now) and Order.materialBalance(order) > 0 then
        for index, material in ipairs(order.materials) do
            if material.received > material.returned then
                return {
                    action = "refund",
                    caption = L.craftActionNames.refund,
                    text = L.craftMaterialsOutstanding:format(
                        Order.materialBalance(order),
                        display(self:name(order.materialHolder))
                    ),
                    quantity = material.received - material.returned,
                    material = index,
                }
            end
        end
    end
end

-- From the side card a step that needs a quantity opens the order instead.
function View:runStep(order, step, fromCard)
    if not step then
        return
    end
    if step.action == "observation" then
        self:setStatus(self.service:confirmDelivery(order, step.option))
        self:refresh()
    elseif step.action == "mail" then
        self:setStatus(self.service:draftMail(order))
        self:refresh()
    elseif step.quantity and fromCard then
        self:selectOrder(order)
    else
        if step.material and not self.selectedMaterial then
            self.selectedMaterial = step.material
        end
        self:run(step.action, step.argument or tonumber(self.quantity:GetText()) or step.quantity, order)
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
        add("wait", artisan)
        add("work", artisan)
        add("release", artisan and order.sent == 0 and order.received == 0)
        add("sent", artisan)
        add("material", artisan and #order.materials > 0)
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
    add("receive", owner and Order.receivable(order, now))
    add("refund", owner and Order.materialBalance(order) > 0)
    add("returned", artisan and order.sent > order.received)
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
    local crumb = ui.breadcrumb(detail, function()
        self:show("board")
    end)
    self.detailCrumb = crumb
    self.detailSeal = ui.seal(crumb, 24)
    self.detailSeal:SetPoint("LEFT", crumb.slash, "RIGHT", 8, 0)
    crumb.place:ClearAllPoints()
    crumb.place:SetPoint("LEFT", self.detailSeal, "RIGHT", 8, 0)
    crumb.place:SetTextColor(unpack(colors.goldBright))
    Theme.font(crumb.place, "panel")
    self.detailItem = Theme.itemSlot(crumb, 22)
    self.detailItem:SetPoint("LEFT", crumb.place, "RIGHT", 10, 0)
    self.detailCount = ui.text(crumb, "body", colors.text)
    self.detailCount:SetPoint("LEFT", self.detailItem, "RIGHT", 6, 0)
    self.detailScope = Theme.chip(crumb, "sky", "")
    self.detailState = Theme.chip(crumb, "gold", "")
    self.detailState:SetPoint("LEFT", self.detailScope, "RIGHT", 6, 0)
    self.detailDue = ui.text(crumb, "meta", colors.muted)
    self.detailDue:SetPoint("RIGHT", 0, 0)
    self.detailDue:SetJustifyH("RIGHT")
    self.detailSwitch = Theme.link(crumb, L.craftHistory, function()
        self.detailTab = self.detailTab == "history" and "progress" or "history"
        self:refresh()
    end)
    self.detailSwitch:SetPoint("RIGHT", 0, 0)

    local progress = Theme.panel(detail, L.craftProgress)
    progress:SetPoint("TOPLEFT", 0, -40)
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
    strip:SetPoint("TOPLEFT", -sizes.panelPadding + 1, -134)
    strip:SetPoint("TOPRIGHT", sizes.panelPadding - 1, -134)
    strip:SetHeight(26)
    Theme.rectangle(strip, Theme.hex("#0A0F0D", 0.35)):SetAllPoints()
    Theme.line(strip, "BOTTOM", colors.divider)
    local materialsCaption = ui.caption(strip, L.craftMaterialsCaption)
    materialsCaption:SetPoint("LEFT", sizes.panelPadding, 0)
    self.materialsFor = ui.text(strip, "meta", colors.muted)
    self.materialsFor:SetPoint("LEFT", materialsCaption, "RIGHT", 8, 0)
    self.materialStrip = strip
    self.materialRows = {}
    for index = 1, Order.maxMaterials do
        local row = Theme.tableRow(body, function()
            self.selectedMaterial = index
            self.quantity:SetText("")
            self.quantityFor = nil
            self:refresh()
        end)
        row:SetHeight(materialHeight)
        row:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", 0, -(index - 1) * materialHeight)
        row:SetPoint("TOPRIGHT", strip, "BOTTOMRIGHT", 0, -(index - 1) * materialHeight)
        row.slot = Theme.itemSlot(row, 24)
        row.slot:SetPoint("LEFT", sizes.panelPadding, 0)
        row.name = ui.text(row, "body", colors.text)
        row.name:SetPoint("LEFT", sizes.panelPadding + 32, 0)
        row.name:SetWordWrap(false)
        row.count = ui.text(row, "body", colors.mint)
        row.count:SetPoint("RIGHT", -sizes.panelPadding, 0)
        row.count:SetJustifyH("RIGHT")
        row.count:SetWidth(60)
        row.source = ui.text(row, "meta", colors.muted)
        row.source:SetPoint("RIGHT", row.count, "LEFT", -10, 0)
        row.source:SetJustifyH("RIGHT")
        row.source:SetWordWrap(false)
        row.name:SetPoint("RIGHT", row.source, "LEFT", -10, 0)
        self.materialRows[index] = row
    end

    local history = Theme.panel(detail, L.craftHistoryTitle)
    history:SetPoint("TOPRIGHT", 0, -40)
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
        local other = order and (order.owner == self.core.character and order.assignee or order.owner)
        local member = other and self.core.roster.members[other]
        local chat = self.core.platform.api.ChatFrameUtil
        if member and chat then
            self.core.platform:read(chat.SendTell, member.target)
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
    self.progressPanel:SetPoint("TOPLEFT", 0, -40)
    self.progressPanel:SetPoint("BOTTOMRIGHT", wide and -(sideWidth + sizes.gap) or 0, 22)
    self.progressPanel:SetShown(wide or not history)
    self.historyPanel:SetWidth(wide and sideWidth or width)
    self.historyPanel:SetShown(wide or history)
    self.detailSwitch:SetShown(not wide)
    self.detailDue:SetShown(wide)
    local inner = (wide and width - sideWidth - sizes.gap or width) - 2 * sizes.panelPadding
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
    self.historyWidth = (wide and sideWidth or width) - 2 * sizes.panelPadding
end

local function anchorChips(self)
    local anchor = self.detailItem:IsShown() and self.detailCount or self.detailCrumb.place
    self.detailScope:ClearAllPoints()
    self.detailScope:SetPoint("LEFT", anchor, "RIGHT", 10, 0)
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
    Theme.setText(self.detailCrumb.place, L.craftOrderOf:format(ownerName))
    Theme.setItemSlot(self.detailItem, order.item ~= 0 and order.item or nil, order.variant)
    self.detailItem:SetShown(self.detailItem.itemLink ~= nil)
    self.detailCount:SetShown(not order.service and self.detailItem:IsShown())
    Theme.setText(self.detailCount, ("×%d"):format(order.quantity))
    anchorChips(self)
    Theme.setChip(
        self.detailScope,
        order.target and "gold" or "sky",
        order.target and L.craftPersonal or L.craftPublic
    )
    local style, chip = Board.stateChip(self, order, now)
    Theme.setChip(self.detailState, style, chip)
    -- On a narrow page the "Storico" switch shares the crumb row: drop the
    -- chips that would run under it, scope first.
    Theme.setLink(self.detailSwitch, self.detailTab == "history" and L.craftProgress or L.craftHistoryTitle)
    if not self.detailDue:IsShown() then
        local crumb = self.detailCrumb
        local used = crumb.back:GetWidth() + 46 + Theme.textWidth(crumb.place, 8)
        if self.detailItem:IsShown() then
            used = used + 38 + Theme.textWidth(self.detailCount, 7)
        end
        local room = (self.width or 600) - self.detailSwitch:GetWidth() - 14
        local scope, stateWidth = self.detailScope:GetWidth() + 10, self.detailState:GetWidth() + 6
        self.detailScope:SetShown(used + scope + stateWidth <= room)
        self.detailState:SetShown(used + (self.detailScope:IsShown() and scope or 10) + stateWidth <= room)
        if not self.detailScope:IsShown() then
            self.detailState:ClearAllPoints()
            self.detailState:SetPoint(
                "LEFT",
                self.detailItem:IsShown() and self.detailCount or crumb.place,
                "RIGHT",
                10,
                0
            )
        end
    else
        self.detailScope:Show()
        self.detailState:Show()
        self.detailState:ClearAllPoints()
        self.detailState:SetPoint("LEFT", self.detailScope, "RIGHT", 6, 0)
    end
    Theme.setText(
        self.detailDue,
        Order.open(order, now) and L.craftDueIn:format(self:remaining(Order.workUntil(order) - now)) or ""
    )

    -- Steps.
    self.progressPanel.count:SetText(owner and L.craftYouRequester or artisan and L.craftYouArtisan or "")
    local reached = Board.steps[order.status] or Board.steps[state] or 1
    if state == "completed" then
        reached = 5
    end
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

    -- The next step.
    local step = self:nextStep(order)
    self.detailStep = step
    self.nextBox:SetShown(step ~= nil)
    if step then
        Theme.setText(self.nextText, step.text or "")
        self.detailPrimary:SetText(step.caption)
        Theme.setText(self.detailPrimary.label, step.caption)
        self.detailPrimary:SetWidth(
            math.max(120, math.ceil(Theme.textWidth(self.detailPrimary.label, 7)) + 28)
        )
        local needsQuantity = step.quantity ~= nil and not step.argument
        self.quantity:SetShown(needsQuantity)
        if needsQuantity and self.quantityFor ~= step.action then
            self.quantityFor = step.action
            self.quantity:SetText(tostring(step.quantity))
        end
        if step.material and not self.selectedMaterial then
            self.selectedMaterial = step.material
        end
    end
    local top = step and 134 or 68
    if note == nil and not step then
        top = 54
    end

    -- Materials.
    local materials = order.materials
    self.materialStrip:SetShown(#materials > 0)
    self.materialStrip:SetPoint("TOPLEFT", -sizes.panelPadding + 1, -top)
    self.materialStrip:SetPoint("TOPRIGHT", sizes.panelPadding - 1, -top)
    Theme.setText(self.materialsFor, order.service and "" or L.craftMaterialsForCount:format(order.quantity))
    local panelHeight = (self.progressPanel:GetHeight() or 300) - sizes.panelHeader - 2 * sizes.panelPadding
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
            Theme.setText(row.count, ("%d/%d"):format(material.received, material.needed))
            row.count:SetTextColor(
                unpack(material.received >= material.needed and colors.mint or Theme.hex("#F2A08F"))
            )
            Theme.stripeRow(row, index)
            Theme.selectRow(row, self.selectedMaterial == index)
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
    local panelHeight = (self.historyPanel:GetHeight() or 300) - sizes.panelHeader - 2 * sizes.panelPadding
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
