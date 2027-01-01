local _, addon = ...
-- What the client says of a trade, of a mail being written and of the inbox: with
-- whom, which objects, how many. Nil where it cannot be read whole.
local Reader = {}
addon.DeliveryReader = Reader

function Reader.transferable(platform, item)
    local api = platform.api
    local items = api.C_Item
    local kinds = api.Enum and api.Enum.ItemBind
    if not items or not kinds then
        return false
    end
    local name, _, bind = Reader.itemInfo(platform, item)
    return type(name) == "string"
        and type(bind) == "number"
        and (bind == kinds.None or bind == kinds.OnEquip or bind == kinds.OnUse)
end

function Reader.itemInfo(platform, item)
    local items = platform.api.C_Item
    local get = items and items.GetItemInfo
    if type(get) ~= "function" then
        return nil
    end
    local ok, name, link, _, _, _, _, _, _, _, _, _, _, _, bind = pcall(get, item)
    if ok then
        return platform:plain(name), platform:plain(link), platform:plain(bind)
    end
end

local function readSlot(platform, getInfo, getLink, slot)
    if type(getInfo) ~= "function" or type(getLink) ~= "function" then
        return nil, false
    end
    local linked, link = pcall(getLink, slot)
    local ok, name, _, count = pcall(getInfo, slot)
    if not linked or not ok then
        return nil, false
    end
    local secret = platform.api.issecretvalue
    if secret and (secret(link) or secret(name) or secret(count)) then
        return nil, false
    end
    local id, variant = addon.Order.item(link)
    if id and addon.isInteger(count, 1, addon.Order.maxQuantity) then
        return { item = id, variant = variant, quantity = count }, true
    end
    return nil, link == nil and name == nil and (count == nil or count == 0)
end

function Reader.trade(core)
    local platform, api = core.platform, core.platform.api
    local partner = addon.RosterReader.resolve(core.roster, platform:read(api.GetUnitName, "NPC"))
    if
        not partner
        or platform:read(api.GetTradePlayerItemLink, 7)
        or platform:read(api.GetTradeTargetItemLink, 7)
    then
        return nil
    end
    local incoming, outgoing, complete = {}, {}, true
    for slot = 1, 6 do
        local received, incomingReady =
            readSlot(platform, api.GetTradeTargetItemInfo, api.GetTradeTargetItemLink, slot)
        local offered, outgoingReady =
            readSlot(platform, api.GetTradePlayerItemInfo, api.GetTradePlayerItemLink, slot)
        complete = complete and incomingReady and outgoingReady
        if received then
            incoming[#incoming + 1] = received
        end
        if offered then
            outgoing[#outgoing + 1] = offered
        end
    end
    return {
        at = platform:time(),
        partner = partner.guid,
        incoming = incoming,
        outgoing = outgoing,
        method = "trade",
        complete = complete,
    }
end

-- The seventh trade slot ("Will not be traded") carries an item to enchant.
-- The partner who casts sees an enchantment on the target slot; the owner of
-- the item sees it on the player slot. Only the presence of a staged
-- enchantment is used: its text is not verified on Forever.
local enchantSlot = 7

local function stagedEnchant(platform, getInfo, position)
    if type(getInfo) ~= "function" then
        return nil
    end
    local values = { pcall(getInfo, enchantSlot) }
    if not values[1] then
        return nil
    end
    local name, enchantment = platform:plain(values[2]), platform:plain(values[position + 1])
    local secret = platform.api.issecretvalue
    if secret and (secret(name) or secret(enchantment)) then
        return nil
    end
    if
        type(name) == "string"
        and type(enchantment) == "string"
        and enchantment ~= ""
        and #enchantment <= 160
    then
        return enchantment
    end
end

function Reader.enchant(core)
    local platform, api = core.platform, core.platform.api
    local partner = addon.RosterReader.resolve(core.roster, platform:read(api.GetUnitName, "NPC"))
    if not partner then
        return nil
    end
    -- GetTradePlayerItemInfo: name, texture, count, quality, enchantment, …
    -- GetTradeTargetItemInfo: name, texture, count, quality, isUsable, enchantment, …
    local own = stagedEnchant(platform, api.GetTradePlayerItemInfo, 5)
    local cast = stagedEnchant(platform, api.GetTradeTargetItemInfo, 6)
    if not own and not cast then
        return nil
    end
    return {
        at = platform:time(),
        partner = partner.guid,
        method = "enchant",
        own = own,
        cast = cast,
    }
end

local function referenceFrom(subject)
    local reference = type(subject) == "string" and subject:match("%f[%w]VM%-([a-f0-9]+)%f[^%w]")
    return addon.isHex(reference, 16) and reference or nil
end

function Reader.mail(core, recipient, subject, slot, link)
    local platform, api = core.platform, core.platform.api
    if slot or not recipient then
        local name, title = api.SendMailNameEditBox, api.SendMailSubjectEditBox
        recipient = name and platform:read(name.GetText, name)
        subject = title and platform:read(title.GetText, title)
    end
    local partner = addon.RosterReader.resolve(core.roster, recipient)
    if not partner or type(api.GetSendMailItem) ~= "function" then
        return nil
    end
    local outgoing = {}
    local first, last = slot or 1, slot or platform:plain(api.ATTACHMENTS_MAX_SEND) or 12
    if not addon.isInteger(first, 1, 16) or not addon.isInteger(last, first, 16) then
        return nil
    end
    for index = first, last do
        local ok, name, actual, _, count = pcall(api.GetSendMailItem, index)
        actual, count = platform:plain(actual), platform:plain(count)
        if not ok then
            return nil
        end
        if actual ~= nil or platform:plain(name) ~= nil then
            local hyperlink = link
                or platform:read(api.GetSendMailItemLink, index)
                or (addon.Profile.id(actual) and ("item:" .. actual))
            local item, variant = addon.Order.item(hyperlink)
            if not item or actual ~= item or not addon.isInteger(count, 1, addon.Order.maxQuantity) then
                return nil
            end
            outgoing[index] = { item = item, variant = variant, quantity = count }
        end
    end
    if next(outgoing) then
        return {
            at = platform:time(),
            partner = partner.guid,
            reference = referenceFrom(subject),
            method = "mail",
            outgoing = outgoing,
        }
    end
end

function Reader.mailMatches(core, snapshot, recipient, subject)
    local partner = snapshot and addon.RosterReader.resolve(core.roster, recipient)
    return partner and snapshot.partner == partner.guid and snapshot.reference == referenceFrom(subject)
end

function Reader.draft(core, target, order)
    local platform, L = core.platform, addon.L
    local api = platform.api
    if platform:inCombat() then
        return "craftMailOpen"
    end
    local inbox, compose = api.MailFrame, api.SendMailFrame
    local name, title, body = api.SendMailNameEditBox, api.SendMailSubjectEditBox, api.SendMailBodyEditBox
    if
        not inbox
        or platform:read(inbox.IsShown, inbox) ~= true
        or not (compose and name and title and body)
    then
        return "craftMailOpen"
    end
    if platform:read(compose.IsShown, compose) ~= true then
        -- With the gamepad interface the player changes the tab (GameWindows.lua).
        if addon.GameWindows.gamepad(platform) then
            return "craftMailTab"
        end
        platform:read(api.MailFrameTab_OnClick, api.MailFrameTab2, 2)
        addon.GameWindows.did(platform, "mail")
    end
    if platform:read(compose.IsShown, compose) ~= true then
        return "craftMailOpen"
    end
    for _, field in ipairs({ name, title, body }) do
        local value = platform:read(field.GetText, field)
        if value ~= "" then
            return "craftMailOccupied"
        end
    end
    local limit = platform:plain(api.ATTACHMENTS_MAX_SEND) or 12
    if not addon.isInteger(limit, 1, 16) then
        return "craftMailOpen"
    end
    for slot = 1, limit do
        if platform:read(api.HasSendMailItem, slot) ~= false then
            return "craftMailOccupied"
        end
    end
    if
        type(name.SetText) ~= "function"
        or type(title.SetText) ~= "function"
        or type(body.SetText) ~= "function"
    then
        return "craftMailOpen"
    end
    name:SetText(target)
    title:SetText("VM-" .. order.id)
    body:SetText(L.craftMailBody:format(order.id, order.quantity - order.sent, order.item))
    return addon.MailAttachments.prepare(platform, order, limit) or "craftMailDrafted"
end

function Reader.inbox(core)
    local platform, api = core.platform, core.platform.api
    if type(api.GetInboxNumItems) ~= "function" then
        return nil
    end
    local countRead, count, total = pcall(api.GetInboxNumItems)
    count, total = platform:plain(count), platform:plain(total)
    local entries, positions = {}, {}
    if api.C_Mail and platform:read(api.C_Mail.IsCommandPending) == true then
        return nil
    end
    if
        not countRead
        or not addon.isInteger(count, 0, 100)
        or total ~= count
        or type(api.GetInboxHeaderInfo) ~= "function"
        or type(api.GetInboxItem) ~= "function"
        or type(api.GetInboxItemLink) ~= "function"
    then
        return nil
    end
    local unreferenced
    for index = 1, count do
        local ok, _, _, sender, subject, _, _, _, slots, _, returned = pcall(api.GetInboxHeaderInfo, index)
        if not ok then
            return nil
        end
        local reference = referenceFrom(platform:plain(subject))
        local partner = addon.RosterReader.resolve(core.roster, platform:plain(sender))
        local attached = ok and platform:plain(slots)
        local order = reference
            and partner
            and (core.crafting:get(core.character, reference) or core.crafting:get(partner.guid, reference))
        if not reference and partner and not unreferenced then
            unreferenced = {}
            for _, candidate in ipairs(core.crafting:list()) do
                if candidate.owner == core.character and candidate.assignee then
                    unreferenced[candidate.assignee] = true
                elseif candidate.assignee == core.character then
                    unreferenced[candidate.owner] = true
                end
            end
        end
        local relevant = not reference and partner and unreferenced[partner.guid]
            or order
                and ((order.owner == core.character and order.assignee == partner.guid) or (order.assignee == core.character and order.owner == partner.guid) or (order.owner == core.character and order.materialHolder == partner.guid))
        if relevant and addon.isInteger(attached, 1, 16) then
            local resolved = 0
            positions[index] = {}
            returned = platform:plain(returned)
            if returned ~= nil and type(returned) ~= "boolean" then
                return nil
            end
            for slot = 1, 16 do
                local read, _, itemID, _, quantity = pcall(api.GetInboxItem, index, slot)
                itemID = platform:plain(itemID)
                local hyperlink = platform:read(api.GetInboxItemLink, index, slot)
                local item, variant =
                    addon.Order.item(hyperlink or (addon.Profile.id(itemID) and ("item:" .. itemID)))
                quantity = read and platform:plain(quantity)
                if item and item == itemID and addon.isInteger(quantity, 1, addon.Order.maxQuantity) then
                    resolved = resolved + 1
                    local key = table.concat(
                        { partner.guid, reference or "-", variant, returned and "R" or "P" },
                        "|"
                    )
                    positions[index][slot] =
                        { key = key, item = item, quantity = quantity, returned = returned }
                    if entries[key] then
                        entries[key].quantity = entries[key].quantity + quantity
                    else
                        entries[key] = {
                            partner = partner.guid,
                            reference = reference,
                            item = item,
                            variant = variant,
                            quantity = quantity,
                            returned = returned,
                        }
                    end
                end
            end
            if resolved ~= attached then
                return nil
            end
        elseif relevant and attached ~= nil and attached ~= 0 then
            return nil
        end
    end
    return entries, positions
end
