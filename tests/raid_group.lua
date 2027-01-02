-- A raid group for the tests of the evenings: who is in it, where it is and the fights
-- the client announces. Every member of `world` in `group.inside` is in the raid;
-- `group.strangers` are not of the guild.

local Group = {}
Group.__index = Group

function Group.new(world, name)
    return setmetatable({ world = world, name = name, inside = {}, strangers = 0 }, Group)
end

local function units(self)
    local list = {}
    for _, player in ipairs(self.world.players) do
        if self.inside[player] then
            list[#list + 1] = { guid = player.guid, name = player.name }
        end
    end
    for index = 1, self.strangers do
        list[#list + 1] =
            { guid = ("Player-9-%08X"):format(index), name = "Stranger" .. ("abcdefgh"):sub(index, index) }
    end
    return list
end

-- The client of a member says where it is and with whom; again after a reload.
function Group:attach(player)
    local api, group = player.core.platform.api, self
    local guid = api.UnitGUID
    local function at(unit)
        local index = tonumber(tostring(unit):match("^raid(%d+)$"))
        return index and units(group)[index]
    end
    function api.IsInGroup()
        return group.inside[player] == true
    end
    api.IsInRaid = api.IsInGroup
    function api.UnitExists(unit)
        return at(unit) ~= nil
    end
    function api.UnitGUID(unit)
        if unit == nil or unit == "player" then
            return guid(unit)
        end
        local found = at(unit)
        -- In a fight the client may hide who they are.
        return found and not group.hides and found.guid or nil
    end
    function api.GetUnitName(unit)
        local found = at(unit)
        return found and found.name
    end
    function api.GetInstanceInfo()
        if group.inside[player] then
            return group.name, "raid", 9, "", 40, 0, false, 0
        end
        return "Azeroth", "none", 0, "", 0, 0, false, 0
    end
end

local function each(self, run)
    for _, player in ipairs(self.world.players) do
        if self.inside[player] and player.core then
            run(player.core.raidReport, player)
        end
    end
end

function Group:pull(encounter, title)
    each(self, function(report)
        report:pulled(encounter, title)
    end)
end

function Group:finish(encounter, title, won)
    each(self, function(report)
        report:ended(encounter, title, won)
        if won then
            -- BOSS_KILL comes after ENCOUNTER_END.
            report:ended(encounter, title, true)
        end
    end)
end

return Group
