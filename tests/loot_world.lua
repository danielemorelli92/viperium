-- What the tests of the loot of a raid share: a guild whose members are in one
-- group, with a body, Master Loot, `/roll` and the lines of the chat.
local addon, World, equal = ...
local calendar = assert(loadfile("tests/calendar_world.lua"))(addon, World, equal)
local Loot = {}

Loot.raid = "barrowDeeps"
-- What Sonya Darkhallow gives.
Loot.items = addon.DungeonCatalogue.lootGroups(Loot.raid).groups[8].items

local function unitOf(group, player, unit)
    if unit == "player" then
        return player
    elseif unit == "NPC" then
        return player.partner
    end
    return group[tonumber(tostring(unit):match("^raid(%d+)$"))]
end

-- The part of the client that a group and its loot need.
local function extend(world, api, player)
    local group = world.group
    function api.IsInGroup()
        return player.grouped == true
    end
    function api.IsInRaid()
        return player.grouped == true
    end
    function api.UnitExists(unit)
        return unitOf(group, player, unit) ~= nil
    end
    function api.UnitGUID(unit)
        local found = unitOf(group, player, unit)
        return found and found.guid
    end
    function api.GetUnitName(unit)
        local found = unitOf(group, player, unit)
        return found and found.name
    end
    function api.UnitClass(unit)
        local found = unitOf(group, player, unit)
        return "Guerriero", "WARRIOR", found and found.classID or 1
    end
    function api.UnitIsConnected(unit)
        local found = unitOf(group, player, unit)
        return found ~= nil and not found.dropped
    end
    function api.UnitIsGroupLeader(unit)
        return unitOf(group, player, unit) == group[1]
    end
    api.C_PartyInfo = {
        GetLootMethod = function()
            if world.freeLoot then
                return 0
            end
            return 2, nil, world.giver or 1
        end,
        SetLootMethod = function(method)
            world.freeLoot = method ~= 2 or nil
        end,
    }
    function api.GetLootThreshold()
        return world.threshold or 2
    end
    function api.GetInstanceInfo()
        local name = addon.DungeonData.instances[Loot.raid].names[1]
        return world.elsewhere and "" or name, "raid", nil, nil, nil, nil, nil, world.elsewhere
    end
    function api.GetNumLootItems()
        return #(world.body or {})
    end
    function api.GetLootSlotLink(slot)
        local item = world.body[slot]
        return item and World.itemLink(item)
    end
    function api.GetLootSlotInfo()
        return nil, "Pezzo", 1, nil, 4
    end
    function api.GetMasterLootCandidate(_, index)
        return group[index] and not group[index].far and group[index].name or nil
    end
    function api.GiveMasterLoot(slot, index)
        world.handed = { item = world.body[slot], to = group[index] }
        if not world.refuse then
            player.core.lootNight:slotCleared(slot)
        end
    end
    function api.RandomRoll(low, high)
        world:roll(player, table.remove(world.numbers, 1) or 50, low, high)
    end
    api.LE_GAME_ERR_TRADE_COMPLETE = 231
    function api.GetTradePlayerItemLink(slot)
        return slot == 1 and player.offers and World.itemLink(player.offers) or nil
    end
    api.C_ChatInfo.SendChatMessage = function(text, channel)
        world.said[#world.said + 1] = { text = text, channel = channel, by = player }
    end
    return api
end

--- A raid of `names` led by the first one, who gives the loot; the reserves are
--- those of `choices`: { [index] = { items } }, and `hard` { [item] = reason }. The
--- last `outside` of the names have no addon.
function Loot.start(names, choices, hard, plain)
    local ranks = {}
    for index, name in ipairs(names) do
        ranks[index] = { name, index == 1 and 1 or 6 }
    end
    local world, players = calendar.guild(ranks)
    world.group, world.said, world.numbers = {}, {}, {}
    local api = world.api
    function world.api(self, player)
        return extend(self, api(self, player), player)
    end
    --- A line of `/roll`, which everybody of the group reads.
    function world.roll(self, player, value, low, high)
        local line = ("%s rolls %d (%d-%d)"):format(player.name, value, low or 1, high or 100)
        if self.lost then
            return
        end
        for _, other in ipairs(self.group) do
            if other.core then
                other.core.lootNight:systemLine(self.hide and self.secret or line)
            end
        end
    end
    local cores = {}
    for index, player in ipairs(players) do
        if index <= #names - (plain or 0) then
            cores[index] = world:connect(player)
        end
    end
    world:step(8)
    local start = cores[1].platform:serverTime() + 7200
    local key = calendar.create(cores[1], { kind = "raid", capacity = 40, start = start, cutoff = start })
    world:step(8)
    for index = 2, #cores do
        cores[index].calendar:respond(cores[index].calendar:get(key), "C", "D")
    end
    local lead = cores[1].calendar
    equal(lead:setReserveRules(lead:get(key), { raid = Loot.raid }), "reservesSaved")
    world:step(8)
    for index, items in pairs(choices or {}) do
        for _, item in ipairs(items) do
            equal(lead:toggleReserve(lead:get(key), item, players[index].guid), "reservesSaved")
        end
    end
    for item, reason in pairs(hard or {}) do
        equal(lead:keepPiece(lead:get(key), item, reason), "reservesSaved")
    end
    world:step(10)
    for index, player in ipairs(players) do
        world.group[index], player.grouped = player, true
    end
    world:step(3)
    return world, players, cores, key
end

--- The boss falls and who gives the loot opens the body.
function Loot.kill(world, cores, items, name)
    for _, core in pairs(cores) do
        core.lootNight:won(name or "Sonya Darkhallow")
    end
    world.body = items
    cores[world.giver or 1].lootNight:opened()
    world:step(3)
end

return Loot
