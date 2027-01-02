-- What a character carries before a raid, for the tests: the durability of what is worn
-- and how many of each item are in the bags.
return function(player, carries)
    player.carries = carries
    return function()
        local api = player.core.platform.api
        function api.GetInventoryItemDurability(slot)
            local repair = player.carries.repair
            if slot == 5 and repair then
                return repair, 100
            elseif slot == 7 and repair then
                return 100, 100
            end
        end
        local native = api.C_Item and api.C_Item.GetItemCount
        local function count(id, ...)
            local own = player.carries.items and player.carries.items[id]
            return own or native and native(id, ...) or 0
        end
        api.C_Item = setmetatable({ GetItemCount = count }, { __index = api.C_Item })
    end
end
