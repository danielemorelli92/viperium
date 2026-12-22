local _, addon = ...
local ContainerReader = {}
addon.ContainerReader = ContainerReader

function ContainerReader.indices(platform, category)
    local api, enum = platform.api, platform.api.Enum
    local indices = enum and enum.BagIndex
    if not indices then
        return nil
    end
    if category == "bags" then
        local ids = {}
        for _, key in ipairs({ "Backpack", "Bag_1", "Bag_2", "Bag_3", "Bag_4", "ReagentBag" }) do
            if addon.isInteger(indices[key], 0, 255) then
                ids[#ids + 1] = indices[key]
            elseif key ~= "ReagentBag" then
                return nil
            end
        end
        return ids
    end
    local bank, bankType = api.C_Bank, enum.BankType and enum.BankType.Character
    if
        not bank
        or not addon.isInteger(bankType, 0, 255)
        or platform:read(bank.CanViewBank, bankType) ~= true
    then
        return nil
    end
    local ids = platform:read(bank.FetchPurchasedBankTabIDs, bankType)
    local first, last = indices.CharacterBankTab_1, indices.CharacterBankTab_9
    if
        type(ids) ~= "table"
        or #ids < 1
        or #ids > 9
        or not addon.isInteger(first, 0, 255)
        or not addon.isInteger(last, first, 255)
    then
        return nil
    end
    for i = 1, #ids do
        if not addon.isInteger(platform:plain(ids[i]), first, last) then
            return nil
        end
    end
    return ids
end

function ContainerReader.read(platform, id, allowEmpty, observedAt)
    local api, slots = platform.api, {}
    local container = api.C_Container
    if not container or type(container.GetContainerItemInfo) ~= "function" then
        return nil
    end
    local count = platform:read(container.GetContainerNumSlots, id)
    if not addon.isInteger(count, allowEmpty and 0 or 1, 128) then
        return nil
    end
    for slot = 1, count do
        local ok, item = pcall(container.GetContainerItemInfo, id, slot)
        if not ok or (api.issecretvalue and api.issecretvalue(item)) then
            return nil
        end
        if item ~= nil then
            if type(item) ~= "table" then
                return nil
            end
            local itemID, stack = platform:plain(item.itemID), platform:plain(item.stackCount)
            if not addon.isInteger(itemID, 1, 4294967295) or not addon.isInteger(stack, 1, 4294967295) then
                return nil
            end
            local link, bound = platform:plain(item.hyperlink), platform:plain(item.isBound)
            if type(bound) ~= "boolean" then
                bound = nil
            end
            slots[slot] = {
                id = itemID,
                count = stack,
                bound = bound,
                link = type(link) == "string" and #link <= 1024 and link or nil,
            }
        elseif type(container.GetContainerItemID) == "function" then
            local idOK, stillPresent = pcall(container.GetContainerItemID, id, slot)
            if not idOK or (api.issecretvalue and api.issecretvalue(stillPresent)) or stillPresent ~= nil then
                return nil
            end
        end
    end
    return { slots = slots, size = count, observedAt = observedAt }
end

-- Read the loaded inbox only. MAIL_SHOW alone can precede the first inbox update.
function ContainerReader.mailbox(platform, observedAt)
    local api = platform.api
    if
        type(api.GetInboxNumItems) ~= "function"
        or type(api.GetInboxHeaderInfo) ~= "function"
        or type(api.GetInboxItem) ~= "function"
        or type(api.HasInboxItem) ~= "function"
    then
        return nil
    end
    local pending = api.C_Mail and api.C_Mail.IsCommandPending
    if pending and platform:read(pending) ~= false then
        return nil
    end
    local ok, count, total = pcall(api.GetInboxNumItems)
    count, total = platform:plain(count), platform:plain(total)
    if not ok or not addon.isInteger(count, 0, 100) or count ~= total then
        return nil
    end
    local slots = {}
    for index = 1, count do
        local read, _, _, sender, _, _, cod, _, attached = pcall(api.GetInboxHeaderInfo, index)
        if not read or type(platform:plain(sender)) ~= "string" then
            return nil
        end
        local secret = api.issecretvalue
        if secret and (secret(cod) or secret(attached)) then
            return nil
        end
        if not addon.isInteger(cod or 0, 0, 4294967295) or not addon.isInteger(attached or 0, 0, 16) then
            return nil
        end
        if (cod or 0) == 0 and (attached or 0) > 0 then
            local found = 0
            for slot = 1, 16 do
                local exists, present = pcall(api.HasInboxItem, index, slot)
                if
                    not exists
                    or (secret and secret(present))
                    or (present ~= nil and type(present) ~= "boolean")
                then
                    return nil
                end
                if present then
                    local itemRead, _, id, _, quantity, _, _, currency = pcall(api.GetInboxItem, index, slot)
                    id, quantity = platform:plain(id), platform:plain(quantity)
                    if not itemRead or (secret and secret(currency)) then
                        return nil
                    end
                    if currency ~= true then
                        if
                            not addon.isInteger(id, 1, 4294967295)
                            or not addon.isInteger(quantity, 1, 4294967295)
                        then
                            return nil
                        end
                        slots[(index - 1) * 16 + slot] = { id = id, count = quantity }
                    end
                    found = found + 1
                end
            end
            if found ~= attached then
                return nil
            end
        end
    end
    return { slots = slots, observedAt = observedAt }
end
