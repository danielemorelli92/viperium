local _, addon = ...
-- Puts the objects of an order in the open mail, a stack at a time, and checks each
-- slot. The player sends it.
local Attachments = {}
addon.MailAttachments = Attachments

local function signal(key)
    if addon.DebugLog then
        addon.DebugLog.event(key)
    end
end

local function plan(platform, order, limit, at)
    local remaining, stacks = order.quantity - order.sent, {}
    if not addon.isInteger(remaining, 1, addon.Order.maxQuantity) then
        return nil
    end
    local ids = addon.ContainerReader.indices(platform, "bags")
    for index, bag in ipairs(ids or {}) do
        local inventory = addon.ContainerReader.read(platform, bag, index > 1, at)
        if not inventory then
            return nil
        end
        for slot = 1, inventory.size do
            local stack = inventory.slots[slot]
            if stack and stack.id == order.item and stack.bound == false then
                local _, variant = addon.Order.item(stack.link)
                if variant and (not order.variant or variant == order.variant) then
                    local amount = math.min(remaining, stack.count)
                    stacks[#stacks + 1] =
                        { bag = bag, slot = slot, variant = variant, count = stack.count, amount = amount }
                    remaining = remaining - amount
                    if remaining == 0 then
                        return stacks
                    elseif #stacks == limit then
                        return nil
                    end
                end
            end
        end
    end
end

local function cursor(platform)
    local api = platform.api
    local ok, kind, _, link = pcall(api.GetCursorInfo)
    local secret = api.issecretvalue
    if not ok or (secret and (secret(kind) or secret(link))) then
        return "unknown"
    end
    local _, variant = addon.Order.item(link)
    return kind or "empty", variant
end

local function stackIs(platform, stack, count)
    local api = platform.api
    local ok, found = pcall(api.C_Container.GetContainerItemInfo, stack.bag, stack.slot)
    if not ok or (api.issecretvalue and api.issecretvalue(found)) then
        return false
    elseif count == 0 then
        return found == nil
    elseif type(found) ~= "table" or platform:plain(found.isLocked) ~= false then
        return false
    end
    local _, variant = addon.Order.item(platform:plain(found.hyperlink))
    return variant == stack.variant
        and platform:plain(found.stackCount) == count
        and platform:plain(found.isBound) == false
end

local function attach(platform, stack, slot)
    local api, container = platform.api, platform.api.C_Container
    if
        cursor(platform) ~= "empty"
        or platform:read(api.HasSendMailItem, slot) ~= false
        or not stackIs(platform, stack, stack.count)
    then
        return false
    end
    if stack.count == stack.amount then
        pcall(container.PickupContainerItem, stack.bag, stack.slot)
    else
        pcall(container.SplitContainerItem, stack.bag, stack.slot, stack.amount)
    end
    local kind, variant = cursor(platform)
    if kind ~= "item" or variant ~= stack.variant then
        return false
    end
    pcall(api.ClickSendMailItemButton, slot, false)
    local ok, _, _, _, count = pcall(api.GetSendMailItem, slot)
    local _, attached = addon.Order.item(platform:read(api.GetSendMailItemLink, slot))
    if
        ok
        and attached == stack.variant
        and platform:plain(count) == stack.amount
        and cursor(platform) == "empty"
    then
        return true
    end
    kind, variant = cursor(platform)
    if
        kind == "item"
        and variant == stack.variant
        and stackIs(platform, stack, stack.count - stack.amount)
    then
        pcall(container.PickupContainerItem, stack.bag, stack.slot)
    end
    return false
end

function Attachments.prepare(platform, order, limit)
    local api = platform.api
    local container, at = api.C_Container, platform:serverTime()
    if
        not container
        or not at
        or type(container.PickupContainerItem) ~= "function"
        or type(container.SplitContainerItem) ~= "function"
        or type(api.ClickSendMailItemButton) ~= "function"
        or type(api.GetCursorInfo) ~= "function"
        or type(api.GetSendMailItem) ~= "function"
        or type(api.GetSendMailItemLink) ~= "function"
    then
        signal("mail_attachment_api_unavailable")
        return nil
    end
    if cursor(platform) ~= "empty" then
        signal("mail_attachment_cursor_busy")
        return nil
    end
    local stacks = plan(platform, order, limit, at)
    if not stacks then
        signal("mail_attachment_plan_unavailable")
        return nil
    end
    for _, stack in ipairs(stacks) do
        if not stackIs(platform, stack, stack.count) then
            signal("mail_attachment_plan_unavailable")
            return nil
        end
    end
    signal("mail_attachment_plan_ready")
    for slot, stack in ipairs(stacks) do
        if not attach(platform, stack, slot) then
            signal("mail_attachment_review")
            return "craftMailDraftReview"
        end
    end
    signal("mail_attachment_exact")
    return "craftMailDraftAttachments"
end
