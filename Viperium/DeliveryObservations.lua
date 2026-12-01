local _, addon = ...
local Order, Reader = addon.Order, addon.DeliveryReader
local Observations = {}
Observations.__index = Observations
addon.DeliveryObservations = Observations

local inboxWindow = 4
local observationLimit = 12
local observationLifetime = 7 * 86400

function Observations.new(core)
    return setmetatable({ core = core }, Observations)
end

function Observations:history(create)
    local crafting = self.core.crafting:data(create)
    if not crafting then
        return nil
    end
    if create then
        crafting.observations = crafting.observations or {}
        crafting.observations[self.core.character] = crafting.observations[self.core.character] or {}
    end
    return crafting.observations and crafting.observations[self.core.character]
end

function Observations:matchPickup()
    local update, success = self.inboxDelta, self.mailPickup
    if not update or not success or math.abs(update.at - success.at) > inboxWindow then
        return
    end
    local candidate
    for _, change in ipairs(update.items) do
        if change.stack.item == success.item then
            if candidate then
                candidate = nil
                break
            end
            candidate = change
        end
    end
    local intent = self.pickupIntent
    self.inboxDelta, self.mailPickup, self.pickupIntent = nil, nil, nil
    if candidate then
        local known = intent
            and intent.key == candidate.key
            and intent.quantity == candidate.quantity
            and math.abs(intent.at - success.at) <= inboxWindow
        self:recordInbox(candidate, "mail", known and #update.items == 1 and "receive")
    end
end

function Observations:recordInbox(change, method, automatic)
    local stack = change.stack
    self:record({
        partner = stack.partner,
        reference = stack.reference,
        method = method,
        automatic = automatic,
        incoming = { { item = stack.item, variant = stack.variant, quantity = change.quantity } },
    })
end

function Observations:inboxChanged(now)
    local current, positions = Reader.inbox(self.core)
    if not current then
        return
    end
    local previous = self.inbox
    self.inbox, self.inboxPositions = current, positions
    if not previous then
        return
    end
    local pickup, returned, returnCount = {}, nil, 0
    for key, stack in pairs(previous) do
        local remaining = current[key] and current[key].quantity or 0
        if not stack.returned and stack.quantity > remaining then
            pickup[#pickup + 1] = { key = key, stack = stack, quantity = stack.quantity - remaining }
        end
    end
    for key, stack in pairs(current) do
        local prior = previous[key] and previous[key].quantity or 0
        if stack.returned and stack.quantity > prior then
            returned, returnCount = { stack = stack, quantity = stack.quantity - prior }, returnCount + 1
        end
    end
    if returnCount == 1 then
        self:recordInbox(returned, "return")
    end
    if #pickup > 0 then
        self.inboxDelta = { at = now, items = pickup }
        self:matchPickup()
    end
end

function Observations:observe(event, first, second)
    local core = self.core
    if not core:verified() then
        self.trade, self.mail, self.inbox, self.mailPickup, self.inboxDelta = nil, nil, nil, nil, nil
        self.inboxPositions, self.pickupIntent, self.draftReference = nil, nil, nil
        return
    end
    local now, api = core.platform:time(), core.platform.api
    if not now then
        return
    end

    if event == "TRADE_ACCEPT_UPDATE" then
        self.trade = (first == 1 or second == 1) and Reader.trade(core) or nil
        if self.trade and self.trade.complete and first == 1 and second == 1 then
            self.trade.automatic = "receive"
        end
    elseif event == "TRADE_CLOSED" then
        if self.trade then
            self.trade.closed = now
        end
    elseif
        event == "TRADE_SHOW"
        or event == "TRADE_PLAYER_ITEM_CHANGED"
        or event == "TRADE_TARGET_ITEM_CHANGED"
        or event == "TRADE_REQUEST_CANCEL"
    then
        self.trade = nil
    elseif event == "UI_INFO_MESSAGE" or event == "UI_ERROR_MESSAGE" then
        if api.LE_GAME_ERR_TRADE_CANCELLED and first == api.LE_GAME_ERR_TRADE_CANCELLED then
            self.trade = nil
        elseif
            event == "UI_INFO_MESSAGE"
            and api.LE_GAME_ERR_TRADE_COMPLETE
            and first == api.LE_GAME_ERR_TRADE_COMPLETE
        then
            local staged = self.trade
            if staged and now - staged.at <= 15 and now - (staged.closed or now) <= inboxWindow then
                self:record(staged)
            end
            self.trade = nil
        end
    elseif event == "MAIL_SEND_ATTEMPT" then
        self.mail = Reader.mail(core, first, second)
        if self.mail and self.mail.reference and self.mail.reference == self.draftReference then
            self.mail.automatic = "sent"
        end
    elseif event == "MAIL_LOCK_SEND_ITEMS" then
        local attachment, previous = Reader.mail(core, nil, nil, first, second), self.mail
        if
            attachment
            and previous
            and previous.reference == attachment.reference
            and previous.partner == attachment.partner
            and now - previous.at <= 3
        then
            previous.outgoing[first], previous.at = attachment.outgoing[first], now
        else
            self.mail = attachment
        end
    elseif event == "MAIL_SEND_SUCCESS" then
        local staged = self.mail
        if staged and now - staged.at <= 15 then
            self:record(staged)
        end
        self.mail, self.draftReference = nil, nil
    elseif event == "MAIL_SHOW" then
        self.inbox, self.inboxPositions = Reader.inbox(core)
        self.inboxDelta, self.mailPickup, self.pickupIntent = nil, nil, nil
    elseif event == "MAIL_INBOX_UPDATE" then
        self:inboxChanged(now)
    elseif event == "MAIL_PICKUP_ATTEMPT" then
        local row = self.inboxPositions and self.inboxPositions[first]
        local item = row and row[second]
        self.pickupIntent = item
            and not item.returned
            and { key = item.key, quantity = item.quantity, at = now }
        if self.pickupIntent and addon.DebugLog then
            addon.DebugLog.event("mail_pickup_target_readable")
        end
    elseif event == "MAIL_SUCCESS" then
        if addon.isInteger(first, 1, 4294967295) then
            self.mailPickup = { at = now, item = first }
            self:matchPickup()
        end
    elseif event == "MAIL_CLOSED" or event == "MAIL_FAILED" then
        self.mail, self.mailPickup, self.inboxDelta, self.pickupIntent = nil, nil, nil, nil
        if event == "MAIL_CLOSED" then
            self.inbox, self.inboxPositions, self.draftReference = nil, nil, nil
        end
    end
end

local function addSuggestions(options, core, order, staged, server)
    local owner, artisan = core.character == order.owner, core.character == order.assignee
    local function suggest(action, row, item, variant, partner, direction, remaining)
        if remaining < 1 or partner ~= staged.partner or not Order.acceptsEvidence(action, staged.method) then
            return
        end
        local slotKey = direction .. item
        if staged.used[slotKey] then
            return
        end
        local amount = 0
        for _, stack in pairs(staged[direction] or {}) do
            if stack.item == item and (not variant or stack.variant == variant) then
                amount = amount + stack.quantity
            end
        end
        local observed = amount
        amount = math.min(amount, remaining)
        if
            amount > 0
            and Order.canApply(order, core.character, action, { quantity = amount, row = row }, server)
        then
            staged.keys[slotKey] = staged.keys[slotKey]
                or addon.sha256(staged.token .. ":" .. slotKey):sub(1, 16)
            options[#options + 1] = {
                action = action,
                row = row,
                quantity = amount,
                observed = observed,
                source = staged.method,
                token = staged.keys[slotKey],
                slotKey = slotKey,
                observation = staged,
            }
        end
    end
    if owner then
        suggest(
            "receive",
            0,
            order.item,
            order.variant,
            order.assignee,
            "incoming",
            (Order.open(order, server) and order.quantity or order.sent) - order.received
        )
    elseif artisan then
        suggest("sent", 0, order.item, order.variant, order.owner, "outgoing", order.quantity - order.sent)
        suggest(
            "returned",
            0,
            order.item,
            order.variant,
            order.owner,
            "incoming",
            order.sent - order.received
        )
    end
    for row, material in ipairs(order.materials) do
        local balance = material.received - material.returned
        if owner then
            suggest("refund", row, material.item, nil, order.materialHolder, "incoming", balance)
        elseif artisan then
            suggest("material", row, material.item, nil, order.owner, "incoming", material.needed - balance)
        end
    end
end

local function canApplyAutomatically(order, transfer, option)
    if not option or transfer.automatic ~= option.action or option.observed ~= option.quantity then
        return false
    end
    local sent = option.action == "sent"
    local items = transfer[sent and "outgoing" or "incoming"]
    local other = transfer[sent and "incoming" or "outgoing"]
    if next(other or {}) then
        return false
    end
    local count = 0
    for _, stack in pairs(items or {}) do
        if stack.item ~= order.item or (order.variant and stack.variant ~= order.variant) then
            return false
        end
        count = count + stack.quantity
    end
    if option.quantity ~= count then
        return false
    end
    if transfer.method == "trade" then
        return order.method ~= 2 and option.quantity == order.quantity - order.received
    end
    return transfer.reference ~= nil and (sent or option.quantity <= order.sent - order.received)
end

function Observations:record(transfer)
    local at = self.core.platform:serverTime()
    if not at then
        return
    end
    transfer.at, transfer.used, transfer.keys, transfer.matches = at, {}, {}, {}
    transfer.token = self.core.platform:nonce(self.core.character .. ":delivery")
    local automaticOrder, automaticOption
    for _, order in ipairs(self.core.crafting:list()) do
        if at >= order.created and (not transfer.reference or transfer.reference == order.id) then
            local options = {}
            addSuggestions(options, self.core, order, transfer, at)
            if #options > 0 then
                transfer.matches[Order.key(order.owner, order.id)] = order.generation
                if #options == 1 and canApplyAutomatically(order, transfer, options[1]) then
                    automaticOrder, automaticOption = order, options[1]
                end
            end
        end
    end
    local match = next(transfer.matches)
    if
        not match or (transfer.method == "mail" and not transfer.reference and next(transfer.matches, match))
    then
        return
    end
    if addon.DebugLog then
        if transfer.method == "mail" then
            addon.DebugLog.event("order_mail_observed")
            addon.DebugLog.event(
                transfer.outgoing and "order_mail_send_observed" or "order_mail_pickup_observed"
            )
        elseif transfer.method == "return" then
            addon.DebugLog.event("order_mail_return_observed")
        elseif transfer.method == "trade" then
            addon.DebugLog.event("order_trade_observed")
        end
    end
    local history = self:history(true)
    while #history >= observationLimit do
        table.remove(history, 1)
    end
    history[#history + 1] = transfer
    if automaticOrder and not self.core.rosterStaleAt and not next(transfer.matches, match) then
        local outcome = self.core.crafting:confirmDelivery(automaticOrder, automaticOption)
        if addon.DebugLog then
            addon.DebugLog.event(
                outcome == "craftSaved" and "order_delivery_applied"
                    or outcome == "craftAwaiting" and "order_delivery_pending"
                    or "order_delivery_manual"
            )
        end
    elseif transfer.automatic and addon.DebugLog then
        addon.DebugLog.event("order_delivery_manual")
    end
end

function Observations:suggestions(order)
    local options = {}
    local history, at = self:history(false), self.core.platform:serverTime()
    if at and history then
        for index = #history, 1, -1 do
            local staged = history[index]
            if
                at >= staged.at
                and at - staged.at <= observationLifetime
                and staged.at >= order.created
                and staged.matches
                and staged.matches[Order.key(order.owner, order.id)] == order.generation
                and (not staged.reference or staged.reference == order.id)
            then
                addSuggestions(options, self.core, order, staged, at)
            end
        end
    end
    return options
end

function Observations.consume(option)
    option.observation.used[option.slotKey] = true
end

function Observations:release(token)
    for _, staged in ipairs(self:history(false) or {}) do
        for key, candidate in pairs(staged.keys) do
            if candidate == token then
                staged.used[key] = nil
                return
            end
        end
    end
end
