local _, addon = ...
local Observations = {}
Observations.__index = Observations
addon.DeliveryObservations = Observations

function Observations.new(core)
    return setmetatable({ core = core }, Observations)
end

function Observations:observe(event, first, second)
    local core = self.core
    if not core:verified() then
        self.trade, self.mail, self.inbox, self.mailPickup = nil, nil, nil, nil
        return
    end
    local now = core.platform:time()
    if not now then
        return
    end
    local reader, api = addon.DeliveryReader, core.platform.api
    if event == "TRADE_ACCEPT_UPDATE" then
        self.trade = (first == 1 or second == 1) and reader.trade(core) or nil
    elseif event == "TRADE_CLOSED" then
        if self.trade then
            self.trade.closed = now
        end
    elseif
        event == "TRADE_SHOW"
        or event == "TRADE_PLAYER_ITEM_CHANGED"
        or event == "TRADE_TARGET_ITEM_CHANGED"
    then
        self.trade = nil
    elseif
        event == "UI_INFO_MESSAGE"
        and api.LE_GAME_ERR_TRADE_COMPLETE ~= nil
        and first == api.LE_GAME_ERR_TRADE_COMPLETE
    then
        local staged = self.trade
        if staged and staged.at and now - staged.at <= 15 and now - (staged.closed or now) <= 4 then
            staged.at = now
            self.observation = staged
        end
        self.trade = nil
    elseif event == "UI_ERROR_MESSAGE" and first == api.LE_GAME_ERR_TRADE_CANCELLED then
        self.trade = nil
    elseif event == "MAIL_LOCK_SEND_ITEMS" then
        local attachment = reader.mail(core, first, second)
        local previous = self.mail
        if
            attachment
            and previous
            and previous.reference == attachment.reference
            and previous.partner == attachment.partner
            and now - previous.at <= 3
        then
            previous.outgoing[first] = attachment.outgoing[first]
            previous.at = now
        else
            self.mail = attachment
        end
    elseif event == "MAIL_SEND_SUCCESS" then
        local staged = self.mail
        if staged and staged.at and now - staged.at <= 15 then
            staged.at = now
            self.observation = staged
        end
        self.mail = nil
    elseif event == "MAIL_SHOW" or event == "MAIL_INBOX_UPDATE" then
        local current = reader.inbox(core)
        local previous = self.inbox
        if current and previous then
            local result, matches
            for key, stack in pairs(current) do
                local prior = previous[key] and previous[key].quantity or 0
                if stack.returned and stack.quantity > prior then
                    matches = (matches or 0) + 1
                    result = { stack = stack, quantity = stack.quantity - prior, returned = true }
                end
            end
            if self.mailPickup and now - self.mailPickup.at <= 4 then
                for key, stack in pairs(previous) do
                    local remaining = current[key] and current[key].quantity or 0
                    if
                        stack.item == self.mailPickup.item
                        and stack.quantity > remaining
                        and not stack.returned
                    then
                        matches = (matches or 0) + 1
                        result = { stack = stack, quantity = stack.quantity - remaining }
                    end
                end
                self.mailPickup = nil
            end
            if matches == 1 then
                local stack = result.stack
                self.observation = {
                    at = now,
                    partner = stack.partner,
                    reference = stack.reference,
                    method = result.returned and "return" or "mail",
                    incoming = {
                        { item = stack.item, variant = stack.variant, quantity = result.quantity },
                    },
                }
            end
        end
        self.inbox = current
    elseif event == "MAIL_SUCCESS" then
        if addon.isInteger(first, 1, 4294967295) then
            self.mailPickup = { at = now, item = first }
        end
    elseif event == "MAIL_CLOSED" or event == "MAIL_FAILED" then
        self.mail, self.mailPickup = nil, nil
        if event == "MAIL_CLOSED" then
            self.inbox = nil
        end
    end
end

function Observations:deliveryObservation(order)
    local staged = self.observation
    local now = self.core.platform:time()
    local guid = self.core.character
    local owner = guid == order.owner
    local partner = owner and order.assignee or order.owner
    if
        not (owner or guid == order.assignee)
        or not staged
        or not now
        or now - staged.at > 90
        or partner ~= staged.partner
        or (staged.reference and staged.reference ~= order.id)
    then
        return nil
    end
    local amount = 0
    local items = (owner or staged.method == "return") and staged.incoming or staged.outgoing
    for _, item in pairs(items or {}) do
        if item.item == order.item and (not order.variant or order.variant == item.variant) then
            amount = amount + item.quantity
        end
    end
    if amount > 0 then
        return staged.method, amount
    end
end
