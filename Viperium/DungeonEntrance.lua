local _, addon = ...
-- "Portami qui": leads to the entrance of a dungeon, one point after the other
-- (ViperiumDB/DungeonEntranceData.lua), with the map, the pin and the arrow of
-- WorldMap. Outside a door that needs something it shows the card of
-- DungeonEntranceCard.lua; a dungeon one just walks into shows nothing. The
-- way ends inside, when the arrow is closed or when another place is chosen.
local Entrance = {
    owner = "entrance",
    -- Yards within which a point is reached, a door is near and it is no longer.
    reached = 25,
    near = 120,
    far = 180,
    -- Seconds a way is kept, across a /reload too.
    keep = 7200,
}
Entrance.__index = Entrance
addon.DungeonEntrance = Entrance

local Pointer = addon.Pointer

function Entrance.new(ui)
    return setmetatable({ ui = ui, core = ui.core }, Entrance)
end

function Entrance.data(key)
    return key and addon.DungeonEntranceData[key]
end

--- The name of a second way in ("Entrata di servizio"), or nil.
function Entrance.other(key)
    local data = Entrance.data(key)
    return data and data.doors[2] and data.doors[2].label
end

--- What a door asks to who gets there, or nil.
function Entrance.need(key, door)
    local data = Entrance.data(key)
    for _, point in ipairs(data and data.doors[door or 1] or {}) do
        if point.need then
            return point.need
        end
    end
end

-- The way -------------------------------------------------------------------

--- Yards between two world points; nil on two continents or without one.
function Entrance.gap(a, b)
    return a and b and select(2, Pointer.direction(a, b)) or nil
end

-- Of two points as good, the nearest one.
local function choose(point, player, world)
    local other = point["or"]
    local here, there = Entrance.gap(world(point), player), other and Entrance.gap(world(other), player)
    return there and (not here or there < here) and other or point
end

--- The number of the point to go to now and the point itself. `world` turns a
--- point into yards; without the player's position the way stays where it was.
function Entrance.step(door, stage, player, world)
    local last = door[#door]
    while stage < #door do
        local point = choose(door[stage], player, world)
        local away = Entrance.gap(world(point), player)
        local left = Entrance.gap(world(last), player)
        local past = door.past or (Entrance.gap(world(point), world(last)) or 0) * 2 / 3
        if left and left <= past then
            stage = #door
        elseif away and away <= Entrance.reached and not point.travel then
            stage = stage + 1
        else
            break
        end
    end
    return stage, choose(door[stage], player, world)
end

--- What to do here: the need of the point in front or of the door, when the
--- player is within `reach` yards of it.
function Entrance.asked(door, stage, player, world, reach)
    for _, index in ipairs({ stage, #door }) do
        local point = door[index]
        local away = point.need and Entrance.gap(world(point), player)
        if away and away <= reach then
            return point.need
        end
    end
end

-- The player ----------------------------------------------------------------

--- Whether the item of a need is in the bags or in the keyring; nil when the
--- client does not say.
function Entrance.carried(platform, need)
    local api = platform.api
    local count = need.item
        and platform:read(
            api.C_Item and api.C_Item.GetItemCount or api.GetItemCount,
            need.item,
            false,
            false,
            false,
            false
        )
    return addon.isInteger(count, 0, 10000000) and count > 0 or nil
end

local function insideInstance(platform)
    return platform:read(function()
        local inside, kind = platform.api.IsInInstance()
        kind = platform:plain(kind)
        return platform:plain(inside) == true and (kind == "party" or kind == "raid")
    end) == true
end

--- Where a point is in yards; the conversion is done once for each.
function Entrance:world(point)
    self.points = self.points or {}
    local known = self.points[point]
    if not known then
        known = Pointer.worldPoint(self.core.platform, point.map, point.x, point.y)
        self.points[point] = known
    end
    return known
end

function Entrance:record()
    local private = self.core.private
    return private and type(private.record) == "function" and private:record() or nil
end

function Entrance:hidden(key)
    local settings = self.core.settings
    local list = settings and settings.entranceHidden
    return type(list) == "table" and list[key] == true
end

--- "Non mostrare più" for one dungeon, on every character.
function Entrance:hide(key)
    local settings = self.core.settings
    if settings then
        if type(settings.entranceHidden) ~= "table" then
            settings.entranceHidden = {}
        end
        settings.entranceHidden[key] = true
    end
    self:look()
end

-- Leading -------------------------------------------------------------------

function Entrance:point()
    local way, platform = self.way, self.core.platform
    local door = Entrance.data(way.key).doors[way.door]
    local player = Pointer.playerPoint(platform)
    local function world(point)
        return self:world(point)
    end
    local point
    way.stage, point = Entrance.step(door, way.stage, player, world)
    return point, door, player, world
end

function Entrance:label(point)
    return point.name or addon.Widgets.display(addon.DungeonCatalogue.name(self.core.platform, self.way.key))
end

--- Starts the way to a dungeon and opens the map on it. False when there is
--- nothing to lead to: in combat, or inside that dungeon already. `reason` is
--- what to do there ("Prendi la missione …"), said by the map and the arrow.
function Entrance:lead(key, door, reason)
    local platform = self.core.platform
    local data = Entrance.data(key)
    door = data and data.doors[door or 1] and (door or 1)
    if not door or platform:inCombat() or addon.DungeonLootModel.current(platform) == key then
        return false
    end
    self.way = { key = key, door = door, stage = 1, at = platform:serverTime() or 0, reason = reason }
    local point = self:point()
    self.led = point
    local record = self:record()
    if record then
        record.entrance = self.way
    end
    self.resumed = self.core.character
    local opened = addon.WorldMap.open(
        platform,
        point.map,
        point.x,
        point.y,
        self:label(point),
        Entrance.owner,
        self.way.reason
    )
    self:look()
    return opened
end

function Entrance:finish()
    self.way, self.led = nil, nil
    local record = self:record()
    if record then
        record.entrance = nil
    end
    if self.card then
        self.card:close()
    end
end

-- After a /reload, or on another character: its own way goes on.
function Entrance:resume()
    if self.resumed == self.core.character then
        return
    end
    self.resumed, self.way, self.led = self.core.character, nil, nil
    if self.card then
        self.card:close()
    end
    local record = self:record()
    local way, now = record and record.entrance, self.core.platform:serverTime()
    if type(way) ~= "table" or not now then
        return
    end
    local data = Entrance.data(way.key)
    local door = data and data.doors[way.door]
    if
        door
        and addon.isInteger(way.stage, 1, #door)
        and type(way.at) == "number"
        and way.at <= now + 60
        and now - way.at <= Entrance.keep
    then
        self.way = way
    else
        record.entrance = nil
    end
end

--- Shows the card of a dungeon, by default with what its usual door needs.
function Entrance:show(key, need)
    self.card = self.card or addon.DungeonEntranceCard.new(self.ui, self)
    self.card:open(key, need or Entrance.need(key))
end

--- Shows or hides the card for where the player stands.
function Entrance:look()
    local way = self.way
    local need
    if way and not way.closed and not self:hidden(way.key) then
        local _, door, player, world = self:point()
        local shown = self.card and self.card:shown()
        need = Entrance.asked(door, way.stage, player, world, shown and Entrance.far or Entrance.near)
        -- Who carries their own has nothing to do.
        if need and need.own and Entrance.carried(self.core.platform, need) then
            need = nil
        end
    end
    if need then
        self:show(way.key, need)
    elseif self.card then
        self.card:close()
    end
end

--- Closes the card for this way only.
function Entrance:dismiss()
    if self.way then
        self.way.closed = true
    end
    self.card:close()
end

--- Every half second while Viperium runs; nothing to do without a way.
function Entrance:tick()
    if not self.core:ready() then
        return
    end
    self:resume()
    local way, platform = self.way, self.core.platform
    if not way then
        return
    end
    local pointer = addon.WorldMap.pointer
    local chosen = self.led and pointer and pointer:enabled() and pointer.owner ~= Entrance.owner
    local now = platform:serverTime() or way.at
    if insideInstance(platform) or chosen or now - way.at > Entrance.keep then
        if not chosen and pointer and pointer.owner == Entrance.owner then
            addon.WorldMap.dropPin(platform)
            pointer:clear()
        end
        self:finish()
        return
    end
    -- The client's pin cannot move in combat.
    if not platform:inCombat() then
        local point = self:point()
        if point ~= self.led then
            self.led = point
            addon.WorldMap.lead(
                platform,
                point.map,
                point.x,
                point.y,
                self:label(point),
                Entrance.owner,
                self.way.reason
            )
        end
    end
    self:look()
end

-- The button ----------------------------------------------------------------

--- The lines of the tooltip of a button that leads there.
function Entrance.lines(key, door)
    local L, data, need = addon.L.entrance, Entrance.data(key), Entrance.need(key, door)
    local lines = {}
    if data and data.flight then
        lines[#lines + 1] = { L.flight, data.flight }
    end
    if need then
        lines[#lines + 1] = { L.needs, need.title }
    end
    return lines
end
