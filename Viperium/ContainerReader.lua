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
