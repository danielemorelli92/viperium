local _, addon = ...
-- What this client adds to FieldData while the character plays: the people it
-- talks to, the prices they ask, the catches, and what creatures and nodes give.
local Field = addon.FieldData
local Rows = addon.FieldRows
local find, validName = Rows.find, Rows.validName
local SPOT, GRID, NEUTRAL, WORST = Rows.SPOT, Rows.GRID, Rows.NEUTRAL, Rows.WORST
local DAY = 86400
local CONTINENT = 2 -- Enum.UIMapType.Continent; the world is below it

local function creature(platform, unit)
    local guid = platform:read(platform.api.UnitGUID, unit)
    local entry = type(guid) == "string" and guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-%x+$")
    return addon.isInteger(tonumber(entry), 1, 100000000) and tonumber(entry) or nil, guid
end

Field.creature = creature

local function level(platform, unit)
    local value = platform:read(platform.api.UnitLevel, unit)
    return addon.isInteger(value, 1, 255) and value or 0
end

-- Where the player stands, as shares of the map; nil when unknown.
local function standing(platform, map)
    local maps = platform.api.C_Map
    local position = maps and platform:read(maps.GetPlayerMapPosition, map, "player")
    if type(position) == "table" and type(position.GetXY) == "function" then
        local ok, x, y = pcall(position.GetXY, position)
        x, y = platform:plain(x), platform:plain(y)
        if ok and type(x) == "number" and type(y) == "number" and x >= 0 and x < 1 and y >= 0 and y < 1 then
            return x, y
        end
    end
end

Field.standing = standing

--- The player's zone and place in it, as shares of the map. In some caves the
--- client names the whole continent: then it is the zone under the player.
function Field.whereabouts(platform)
    local maps = platform.api.C_Map
    local map = maps and platform:read(maps.GetBestMapForUnit, "player")
    if not addon.isInteger(map, 1, 1000000) then
        return nil
    end
    local x, y = standing(platform, map)
    local info = x and platform:read(maps.GetMapInfo, map)
    local kind = type(info) == "table" and platform:plain(info.mapType)
    if type(kind) == "number" and kind <= CONTINENT then
        local under = platform:read(maps.GetMapInfoAtPosition, map, x, y)
        local zone = type(under) == "table" and platform:plain(under.mapID)
        if addon.isInteger(zone, 1, 1000000) and zone ~= map then
            local left, top = addon.Pointer.onMap(platform, map, x * 100, y * 100, zone)
            if left and left >= 0 and left < 100 and top >= 0 and top < 100 then
                return zone, left / 100, top / 100
            end
        end
    end
    return map, x, y
end

--- The NPC the player is talking to, remembered with its name and place, and
--- how it sees the character: { npc, reaction }.
function Field:speaker()
    local platform = self.core.platform
    local api = platform.api
    local entry = creature(platform, "npc")
    local stance = platform:read(api.UnitReaction, "npc", "player")
    stance = addon.isInteger(stance, NEUTRAL, WORST) and stance or WORST
    local name = entry and platform:read(api.UnitName, "npc")
    local map, x, y = Field.whereabouts(platform)
    if entry and validName(name) and map then
        x, y = math.floor((x or 0) * 1000 + 0.5), math.floor((y or 0) * 1000 + 0.5)
        local own = self:own()
        local known = own and find(own, "N", { entry })
        -- The player stands a few steps away: small differences are no news.
        if
            not known
            or known[2] ~= map
            or math.abs(known[3] - x) > 10
            or math.abs(known[4] - y) > 10
            or known[5] ~= name
        then
            self:write("N", { entry, map, x, y, name })
        end
    end
    return { npc = entry or 0, reaction = stance }
end

--- A price in copper, as the merchant or the trainer of `speaker` asks it.
function Field:price(kind, key, copper, speaker)
    local at, own = self.core.platform:serverTime(), self:own()
    if not at or not own then
        return
    end
    local today = math.floor(at / DAY)
    local known = find(own, kind, { key })
    if
        known
        and known[2] == copper
        and known[3] == speaker.reaction
        and today - known[4] < Field.redateDays
    then
        return
    end
    self:write(kind, { key, copper, speaker.reaction, today, speaker.npc })
end

--- One more catch of this character in a zone.
function Field:catch(zone, item)
    local own = self:own()
    local known = own and find(own, "F", { zone, item })
    self:write("F", { zone, item, (known and known[3] or 0) + 1 })
end

--- A skinning cast that ended: the loot that follows is a hide.
function Field:cast(spell)
    if addon.GatheringSource.spells[self.core.platform:plain(spell)] == "Creature" then
        self.skinnedAt = self.core.platform:time()
    end
end

-- The materials worth a place. Building the set walks every known recipe.
function Field:interesting(now)
    local interest = self.interest
    if not interest or now >= interest.expires then
        interest = { items = addon.GatheringPlaces.items(self.core.prices:tracked()), expires = now + 600 }
        self.interest = interest
    end
    return interest.items
end

--- LOOT_OPENED: which creature or node gives the materials in the window.
function Field:loot(fromItem)
    local core = self.core
    local platform = core.platform
    local api, now = platform.api, platform:time()
    if fromItem ~= false or not now or not core:ready() or platform:read(api.IsFishingLoot) == true then
        return
    end
    local slots, map = platform:read(api.GetNumLootItems), Field.whereabouts(platform)
    if not map or not addon.isInteger(slots, 1, 24) or platform:read(api.IsInInstance) == true then
        return
    end
    local skinned = self.skinnedAt and now - self.skinnedAt <= 3 and 1 or 0
    self.skinnedAt = nil
    local items, placed = self:interesting(now), false
    for slot = 1, slots do
        local item = addon.Order.item(platform:read(api.GetLootSlotLink, slot))
        local source = item and items[item] and addon.GatheringSource.read(platform, slot)
        local key = source and source.guid .. ":" .. item
        if key and (source.node or source.kind == "Creature") and not self.looted[key] then
            -- The same corpse can be opened again.
            self.looted[key] = true
            table.insert(self.lootOrder, key)
            if #self.lootOrder > 64 then
                self.looted[table.remove(self.lootOrder, 1)] = nil
            end
            local rank = self:material(item, map, source, skinned)
            if rank and not placed and (source.node or skinned == 1) and not source.cultivated then
                placed = self:place(item, map, skinned, rank)
            end
        end
    end
end

function Field:material(item, map, source, skinned)
    local platform, own = self.core.platform, self:own()
    if not own then
        return
    end
    local entry, rank = 0, 0
    if source.kind == "Creature" then
        entry = tonumber(source.guid:match("%-(%d+)%-%x+$")) or 0
        for _, unit in ipairs({ "target", "mouseover" }) do
            local _, guid = creature(platform, unit)
            if guid == source.guid and rank == 0 then
                rank = level(platform, unit)
                local name = platform:read(platform.api.UnitName, unit)
                -- A name somebody of the guild already told is not told again.
                local known = self:npc(entry)
                if
                    validName(name)
                    and not find(own, "N", { entry })
                    and not (known and known.name == name)
                then
                    self:write("N", { entry, 0, 0, 0, name })
                end
            end
        end
        if entry == 0 then
            return
        end
    end
    local known = find(own, "M", { item, map, entry })
    local low, high = known and known[5] or 0, known and known[6] or 0
    if rank > 0 then
        low, high = low > 0 and math.min(low, rank) or rank, math.max(high, rank)
    end
    if
        known
        and known[4] >= Field.memberHits
        and known[5] == low
        and known[6] == high
        and known[7] >= skinned
    then
        -- For the others a member's loots weigh no more: only this client goes on counting.
        known[4] = math.min(known[4] + 1, Rows.maxCount)
        self.cache["M" .. item] = nil
        return rank
    end
    self:write("M", {
        item,
        map,
        entry,
        (known and known[4] or 0) + 1,
        low,
        high,
        math.max(skinned, known and known[7] or 0),
    })
    return rank
end

--- A herb, a vein or a skinned creature found where no list has one: its place
--- goes to the guild once. Returns true when the loot has been dealt with.
function Field:place(item, map, skinned, rank)
    local skill = addon.GatheringAdvisor.skillOf(item)
    local own, _, x, y = self:own(), Field.whereabouts(self.core.platform)
    -- The other things in the same window (stone, gems, scales) have no place.
    if not own or not x or not skill or (skill == 393) ~= (skinned == 1) then
        return false
    end
    if
        (own.spots or 0) < Field.memberSpots
        and (skinned == 0 or rank > 0)
        and not addon.GatheringAdvisor.known(map, item, skinned == 1, x, y, self, rank)
    then
        local cell = math.floor(x * GRID) * GRID + math.floor(y * GRID)
        if self:write("M", { item, map, SPOT + cell, 1, rank, rank, skinned }) then
            own.spots = (own.spots or 0) + 1
        end
    end
    return true
end
