local _, addon = ...
-- What the player can do with an order, in the list and on its page: the one next
-- step, the other actions, and what a click on them does.
local L, Order = addon.L, addon.Order
local display, printLine = addon.Widgets.display, addon.Widgets.printLine
local View = addon.CraftingView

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
