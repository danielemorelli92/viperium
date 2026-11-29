local _, addon = ...
local Order, Reader = addon.Order, addon.DeliveryReader
local Observations = {}
Observations.__index = Observations
addon.DeliveryObservations = Observations

local inboxWindow = 4

function Observations.new(core)
    return setmetatable({ core = core }, Observations)
end

function Observations:record(transfer, now)
    transfer.token = self.core.platform:nonce(self.core.character .. ":delivery")
    transfer.at, transfer.used, transfer.keys = now, {}, {}
    self.observation = transfer
end

function Observations:matchPickup(now)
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
    self.inboxDelta, self.mailPickup = nil, nil
    if candidate then
        self:recordInbox(candidate, "mail", now)
    end
end

function Observations:recordInbox(change, method, now)
    local stack = change.stack
    self:record({
        partner = stack.partner,
        reference = stack.reference,
        method = method,
        incoming = { { item = stack.item, variant = stack.variant, quantity = change.quantity } },
    }, now)
end

function Observations:inboxChanged(now)
    local current = Reader.inbox(self.core)
    if not current then
        return
    end
    local previous = self.inbox
    self.inbox = current
    if not previous then
        return
    end
    local pickup, returned, returnCount = {}, nil, 0
    for key, stack in pairs(previous) do
        local remaining = current[key] and current[key].quantity or 0
        if not stack.returned and stack.quantity > remaining then
            pickup[#pickup + 1] = { stack = stack, quantity = stack.quantity - remaining }
        end
    end
    for key, stack in pairs(current) do
        local prior = previous[key] and previous[key].quantity or 0
        if stack.returned and stack.quantity > prior then
            returned, returnCount = { stack = stack, quantity = stack.quantity - prior }, returnCount + 1
        end
    end
    if returnCount == 1 then
        self:recordInbox(returned, "return", now)
    end
    if #pickup > 0 then
        self.inboxDelta = { at = now, items = pickup }
        self:matchPickup(now)
    end
end

function Observations:observe(event, first, second)
    local core = self.core
    if not core:verified() then
        self.trade, self.mail, self.inbox, self.mailPickup, self.inboxDelta, self.observation =
            nil, nil, nil, nil, nil, nil
        return
    end
    local now, api = core.platform:time(), core.platform.api
    if not now then
        return
    end

    if event == "TRADE_ACCEPT_UPDATE" then
        self.trade = (first == 1 or second == 1) and Reader.trade(core) or nil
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
                self:record(staged, now)
            end
            self.trade = nil
        end
    elseif event == "MAIL_LOCK_SEND_ITEMS" then
        local attachment, previous = Reader.mail(core, first, second), self.mail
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
            self:record(staged, now)
        end
        self.mail = nil
    elseif event == "MAIL_SHOW" then
        self.inbox, self.inboxDelta, self.mailPickup = Reader.inbox(core), nil, nil
    elseif event == "MAIL_INBOX_UPDATE" then
        self:inboxChanged(now)
    elseif event == "MAIL_SUCCESS" then
        if addon.isInteger(first, 1, 4294967295) then
            self.mailPickup = { at = now, item = first }
            self:matchPickup(now)
        end
    elseif event == "MAIL_CLOSED" or event == "MAIL_FAILED" then
        self.mail, self.mailPickup, self.inboxDelta = nil, nil, nil
        if event == "MAIL_CLOSED" then
            self.inbox = nil
        end
    end
end

function Observations:suggestions(order)
    local staged = self.observation
    local core = self.core
    local now, server = core.platform:time(), core.platform:serverTime()
    local options = {}
    if
        not staged
        or not now
        or not server
        or now - staged.at > 90
        or (staged.reference and staged.reference ~= order.id)
    then
        return options
    end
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
                source = staged.method,
                token = staged.keys[slotKey],
                slotKey = slotKey,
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
            order.quantity - order.received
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
    return options
end

function Observations:consume(option)
    self.observation.used[option.slotKey] = true
end
