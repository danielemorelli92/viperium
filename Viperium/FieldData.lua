local _, addon = ...
local Records = addon.RecordWire

-- What the guild sees while playing, which corrects the published data:
-- merchant and trainer prices, fishing catches, where creatures and nodes give
-- a material, and the spell IDs of the abilities the guide only names.
--
-- Every character writes only its own rows and sends them itself, so a row
-- heard twice replaces itself and catches are never counted twice. The rows of
-- an author carry a growing sequence number; a peer that is behind asks for
-- what it misses. Nothing here names a player or tells when something was done,
-- apart from the day of a price.
local Field = { prefix = "VIPERIUMF1" }
Field.__index = Field
addon.FieldData = Field

Field.flushDelay = 120 -- seconds between two broadcasts of new rows
Field.flushPackets = 6 -- packets in one broadcast
Field.replyPackets = 60 -- packets in the answer to one request
Field.freshDays = 30 -- a newer price wins over one this much older
Field.redateDays = 7 -- a price seen again is dated again after this long
Field.minimumHits = 3 -- loots before a place nobody documented is proposed
Field.movedHits = 10 -- loots before a documented zone is corrected
-- One member never decides alone for the others: beyond these a member's
-- catches in a zone, and the loots of a material in a place, weigh no more.
Field.memberCatches, Field.memberHits = 500, 5

Field.memberSpots = 300 -- new gathering places one member tells the guild

-- A gathering place nobody listed is a material row whose creature number is
-- SPOT plus its cell on a grid of 128 by 128 over the map. Clients before 3.9
-- take it for an unnamed creature and leave it out, so they still get the rest.
local SPOT, GRID = 90000000, 128
local DAY = 86400
local MAX = 4000000000
local maxAuthors, maxQueue = 200, 240
local NEUTRAL, WORST = 4, 8

-- By kind: how many of the values are the key, their ranges, whether a text
-- follows, and the most rows of one author. `price` rows carry copper, the
-- merchant's reaction (4 neutral to 8 exalted), the day and the NPC.
local coins = { 1, 100000000 }
local id, count, reaction, day, npc =
    { 1, MAX }, { 1, 100000 }, { NEUTRAL, WORST }, { 1, 100000 }, { 0, 100000000 }
local kinds = {
    P = { keys = 1, limit = 500, id, coins, reaction, day, npc }, -- item at a merchant
    R = { keys = 1, limit = 200, id, coins, reaction, day, npc }, -- recipe pattern at a merchant
    T = { keys = 1, limit = 500, id, coins, reaction, day, npc }, -- recipe at a trainer
    -- An NPC: map and position in thousandths, 0 when unknown, then its name.
    N = { keys = 1, limit = 300, text = true, id, { 0, 1000000 }, { 0, 1000 }, { 0, 1000 } },
    F = { keys = 2, limit = 1500, id, id, count }, -- zone, fish, catches
    -- Material, map, creature (0 = node, SPOT and up = a place), loots, levels,
    -- 1 when skinned.
    M = { keys = 3, limit = 600, id, id, npc, count, { 0, 255 }, { 0, 255 }, { 0, 1 } },
    A = { keys = 1, limit = 200, id, npc }, -- spell cast by a creature of an instance
}

local digits = "0123456789abcdefghijklmnopqrstuvwxyz"
local function pack(value)
    local result = ""
    repeat
        local digit = value % 36
        result = digits:sub(digit + 1, digit + 1) .. result
        value = (value - digit) / 36
    until value == 0
    return result
end

local function unpackNumber(text)
    return text and #text <= 7 and text:match("^[0-9a-z]+$") and tonumber(text, 36) or nil
end

local function escape(text)
    return (
        Records.escape(text):gsub("[%.;]", function(byte)
            return ("%%%02X"):format(byte:byte())
        end)
    )
end

local function validName(text)
    -- Without a bar no colour, picture or link of the client can hide in it.
    return addon.Profile.validText(text, 60) and not text:find("|", 1, true) and #escape(text) <= 120
end

-- { kind, value, ... } checked against the kind, or nil.
local function valid(kind, values)
    local spec = kinds[kind]
    if not spec or #values ~= #spec + (spec.text and 1 or 0) then
        return false
    end
    for index, range in ipairs(spec) do
        if not addon.isInteger(values[index], range[1], range[2]) then
            return false
        end
    end
    return not spec.text or validName(values[#spec + 1])
end

local function encode(kind, values)
    local spec, parts = kinds[kind], {}
    for index = 1, #spec do
        parts[index] = pack(values[index])
    end
    if spec.text then
        parts[#parts + 1] = escape(values[#spec + 1])
    end
    return kind .. table.concat(parts, ".")
end

local function decode(text)
    local kind = text:sub(1, 1)
    local spec = kinds[kind]
    if not spec then
        return nil
    end
    local values = {}
    for index, part in ipairs(addon.fields(text:sub(2), ".")) do
        values[index] = index <= #spec and unpackNumber(part) or spec.text and Records.unescape(part) or nil
        if values[index] == nil then
            return nil
        end
    end
    if valid(kind, values) then
        return kind, values
    end
end

-- Rows are kept as rows[kind][first key][other keys] = values.
local function secondKey(kind, values)
    local keys = kinds[kind].keys
    return keys == 1 and 0 or keys == 2 and values[2] or values[2] .. "." .. values[3]
end

local function find(author, kind, values)
    local group = author.rows[kind] and author.rows[kind][values[1]]
    return group and group[secondKey(kind, values)]
end

local function put(author, kind, values)
    local rows, sizes = author.rows, author.sizes
    if not find(author, kind, values) then
        if (sizes[kind] or 0) >= kinds[kind].limit then
            return false
        end
        sizes[kind] = (sizes[kind] or 0) + 1
    end
    rows[kind] = rows[kind] or {}
    rows[kind][values[1]] = rows[kind][values[1]] or {}
    rows[kind][values[1]][secondKey(kind, values)] = values
    return true
end

function Field.new(core)
    return setmetatable({ core = core, revision = 0, cache = {}, looted = {}, lootOrder = {} }, Field)
end

function Field:reset()
    self.registered, self.queue, self.want, self.waiting, self.asked = nil, nil, nil, nil, nil
    self.helloAt, self.tellAt, self.answerAt, self.flushAt, self.sent = nil, nil, nil, nil, nil
    self.nextSend, self.interest = nil, nil
    self:touch()
end

function Field:touch()
    self.revision = self.revision + 1
    self.cache = {}
end

local function sound(author)
    return type(author) == "table"
        and type(author.rows) == "table"
        and type(author.sizes) == "table"
        and addon.isInteger(author.epoch, 1, MAX)
        and addon.isInteger(author.seq, 0, MAX)
end

--- The saved rows by author, nil outside a verified guild.
function Field:authors(create)
    local guild = self.core.guild
    if not guild then
        return nil
    end
    if type(guild.fieldData) ~= "table" then
        if not create then
            return nil
        end
        guild.fieldData = {}
    end
    return guild.fieldData
end

-- This character's own rows. The catches counted before 3.8 have no character:
-- the first one to start takes them, once.
function Field:own()
    local core = self.core
    local authors, at = self:authors(true), core.platform:serverTime()
    if not authors or not at or not core.character then
        return nil
    end
    local own = authors[core.character]
    if sound(own) then
        return own
    end
    own = { epoch = at, seq = 0, rows = {}, sizes = {} }
    authors[core.character] = own
    local settings = core.settings
    if settings and not settings.fieldSeeded then
        settings.fieldSeeded = true
        for _, row in ipairs(type(settings.fishingCounts) == "table" and settings.fishingCounts or {}) do
            for item, amount in pairs(type(row) == "table" and type(row.items) == "table" and row.items or {}) do
                self:write("F", { row.zone, item, amount })
            end
        end
    end
    return own
end

--- Writes a row of this character and has it sent with the next broadcast.
function Field:write(kind, values)
    local own = valid(kind, values) and self:own()
    if not own or not put(own, kind, values) then
        return false
    end
    own.seq = own.seq + 1
    values.s = own.seq
    local now = self.core.platform:time()
    if now and not self.flushAt then
        self.flushAt = now + Field.flushDelay
    end
    self:touch()
    return true
end

-- Observations --------------------------------------------------------------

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

--- The NPC the player is talking to, remembered with its name and place, and
--- how it sees the character: { npc, reaction }.
function Field:speaker()
    local platform = self.core.platform
    local api = platform.api
    local entry = creature(platform, "npc")
    local stance = platform:read(api.UnitReaction, "npc", "player")
    stance = addon.isInteger(stance, NEUTRAL, WORST) and stance or WORST
    local name = entry and platform:read(api.UnitName, "npc")
    local maps = api.C_Map
    local map = maps and platform:read(maps.GetBestMapForUnit, "player")
    if entry and validName(name) and addon.isInteger(map, 1, 1000000) then
        local x, y = standing(platform, map)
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
    local slots, map = platform:read(api.GetNumLootItems), core.competitions:zone()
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
                if validName(name) and not find(own, "N", { entry }) then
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
    local own, x, y = self:own(), standing(self.core.platform, map)
    -- The other things in the same window (stone, gems, scales) have no place.
    if not own or not x or not skill or (skill == 393) ~= (skinned == 1) then
        return false
    end
    if
        (own.spots or 0) < Field.memberSpots
        and (skinned == 0 or rank > 0)
        and not addon.GatheringAdvisor.known(map, item, skinned == 1, x, y, self)
    then
        local cell = math.floor(x * GRID) * GRID + math.floor(y * GRID)
        if self:write("M", { item, map, SPOT + cell, 1, rank, rank, skinned }) then
            own.spots = (own.spots or 0) + 1
        end
    end
    return true
end

--- PLAYER_ENTERING_WORLD and zone changes: the combat log is read only inside
--- an instance, and only while the guide still names a spell without its ID.
function Field:moved()
    local platform = self.core.platform
    self.unnamed = nil
    if platform:read(platform.api.IsInInstance) == true then
        local names = addon.DungeonGuide.unnamed()
        for name in pairs(names) do
            if self:ability(name) then
                names[name] = nil
            end
        end
        self.unnamed = next(names) and names or nil
    end
end

local casts = {
    SPELL_CAST_START = true,
    SPELL_CAST_SUCCESS = true,
    SPELL_AURA_APPLIED = true,
    SPELL_DAMAGE = true,
}

-- Every line of the combat log comes here.
function Field:combat()
    local names, platform = self.unnamed, self.core.platform
    if not names then
        return
    end
    local ok, _, action, _, source, _, _, _, _, _, _, _, spell, name =
        pcall(platform.api.CombatLogGetCurrentEventInfo)
    action, name = platform:plain(action), platform:plain(name)
    if not ok or not casts[action] or type(name) ~= "string" or not names[name] then
        return
    end
    source, spell = platform:plain(source), platform:plain(spell)
    local entry = type(source) == "string" and tonumber(source:match("^Creature%-.*%-(%d+)%-%x+$"))
    if entry and addon.Profile.id(spell) and self.core:ready() and self:write("A", { spell, entry }) then
        names[name] = nil
        self.unnamed = next(names) and names or nil
    end
end

-- Answers -------------------------------------------------------------------

-- One value for each question until a row changes; false stands for nothing.
function Field:cached(key, build)
    local value = self.cache[key]
    if value == nil then
        value = build() or false
        self.cache[key] = value
    end
    return value or nil
end

-- Calls `visit(values, guid)` for every row of a kind with this first key.
function Field:each(kind, first, visit)
    for guid, author in pairs(self:authors() or {}) do
        local group = sound(author) and author.rows[kind] and author.rows[kind][first]
        for _, values in pairs(group or {}) do
            visit(values, guid)
        end
    end
end

--- What a merchant (`kind` "P" or "R") or a trainer ("T") asks, as the guild
--- saw it: { price, npc, mine }. A character sees its own discount, so its own
--- reading comes first. Among the others the one with the least reputation is
--- nearest to the full price; then a price two members agree on, and then the
--- highest: a discount only lowers it. From three members on, a price far from
--- the middle one does not count.
function Field:seen(kind, key)
    return self:cached(kind .. key, function()
        local me, newest, rows, mine = self.core.character, 0, {}, nil
        self:each(kind, key, function(values, guid)
            newest = math.max(newest, values[4])
            rows[#rows + 1] = values
            mine = guid == me and values or mine
        end)
        local best = mine and mine[4] > newest - Field.freshDays and mine or nil
        if not best then
            local fresh, votes = {}, {}
            for _, row in ipairs(rows) do
                if row[4] > newest - Field.freshDays then
                    fresh[#fresh + 1] = row
                    local vote = row[3] .. "." .. row[2]
                    votes[vote] = (votes[vote] or 0) + 1
                end
            end
            table.sort(fresh, function(a, b)
                return a[2] < b[2]
            end)
            local middle = #fresh >= 3 and fresh[math.ceil(#fresh / 2)][2]
            local function rank(row)
                return votes[row[3] .. "." .. row[2]] >= 2 and 1 or 0
            end
            for _, row in ipairs(fresh) do
                local plausible = not middle or row[2] <= middle * 2 and row[2] * 2 >= middle
                if
                    plausible
                    and (
                        not best
                        or row[3] < best[3]
                        or row[3] == best[3]
                            and (rank(row) > rank(best) or rank(row) == rank(best) and row[2] > best[2])
                    )
                then
                    best = row
                end
            end
        end
        return best and { price = best[2], npc = best[5], mine = best == mine }
    end)
end

--- Every price of an item or a recipe the guild saw, one for each member.
function Field:prices(kind, key)
    local rows = {}
    self:each(kind, key, function(values)
        rows[#rows + 1] = { price = values[2], reaction = values[3], npc = values[5] }
    end)
    return rows
end

--- The items of a kind anybody saw: { [item] = true }.
function Field:items(kind)
    return self:cached("items" .. kind, function()
        local items = {}
        for _, author in pairs(self:authors() or {}) do
            for item in pairs(sound(author) and author.rows[kind] or {}) do
                items[item] = true
            end
        end
        return items
    end) or {}
end

--- Name and place of an NPC: { name, map, x, y }, without the place when
--- nobody talked to it. The place is in hundredths, as the published ones.
function Field:npc(entry)
    return entry ~= 0
            and self:cached("N" .. entry, function()
                local best
                self:each("N", entry, function(values)
                    if not best or best[2] == 0 and values[2] ~= 0 then
                        best = values
                    end
                end)
                local placed = best and best[2] ~= 0
                local point = placed and (best[3] > 0 or best[4] > 0)
                return best
                    and {
                        name = best[5],
                        map = placed and best[2] or nil,
                        x = point and best[3] / 10 or nil,
                        y = point and best[4] / 10 or nil,
                    }
            end)
        or nil
end

--- The catches of the whole guild in a zone: { total, items, others }, where
--- `others` tells whether at least two members fished there. A member counts
--- for `memberCatches` at most, with its own shares.
function Field:fishing(zone)
    return self:cached("F" .. tostring(zone), function()
        local result, members = { total = 0, items = {} }, {}
        self:each("F", zone, function(values, guid)
            members[guid] = (members[guid] or 0) + values[3]
        end)
        self:each("F", zone, function(values, guid)
            local weight = math.min(1, Field.memberCatches / members[guid])
            result.items[values[2]] = (result.items[values[2]] or 0) + values[3] * weight
        end)
        local size = 0
        for _, total in pairs(members) do
            size, result.total = size + 1, result.total + math.min(total, Field.memberCatches)
        end
        result.others = size >= 2
        return result.total > 0 and result
    end)
end

--- Who gives a material and where, the most looted first: { npc, name, map,
--- hits, low, high, skin }. A node has no `npc`; levels are nil when unread.
function Field:places(item)
    return self:cached("M" .. item, function()
        local rows, byKey = {}, {}
        self:each("M", item, function(values, guid)
            if values[3] >= SPOT then
                return
            end
            local key = values[2] .. "." .. values[3]
            local row = byKey[key]
            if not row then
                row = { map = values[2], hits = 0, npc = values[3] ~= 0 and values[3] or nil }
                byKey[key], rows[#rows + 1] = row, row
            end
            row.hits = row.hits
                + (guid == self.core.character and values[4] or math.min(values[4], Field.memberHits))
            row.low = values[5] > 0 and math.min(row.low or 255, values[5]) or row.low
            row.high = values[6] > 0 and math.max(row.high or 0, values[6]) or row.high
            row.skin = row.skin or values[7] == 1
        end)
        for _, row in ipairs(rows) do
            local known = row.npc and self:npc(row.npc)
            row.name = known and known.name
        end
        table.sort(rows, function(a, b)
            if a.hits ~= b.hits then
                return a.hits > b.hits
            end
            return a.map < b.map or a.map == b.map and (a.npc or 0) < (b.npc or 0)
        end)
        return rows[1] and rows
    end) or {}
end

--- The gathering places of a map the guild found and no list has: { item, x, y,
--- skin, high }, the position as shares of the map.
function Field:spots(map)
    return self:spotted()[map] or {}
end

--- The same for every map: { [map] = rows }.
function Field:spotted()
    return self:cached("spots", function()
        local result, seen = {}, {}
        for _, author in pairs(self:authors() or {}) do
            for item, group in pairs(sound(author) and author.rows.M or {}) do
                for _, values in pairs(group) do
                    local cell = values[3] - SPOT
                    local key = item .. "." .. values[2] .. "." .. cell
                    if cell >= 0 and cell < GRID * GRID and not seen[key] then
                        seen[key] = true
                        local line = cell % GRID
                        local rows = result[values[2]] or {}
                        result[values[2]] = rows
                        rows[#rows + 1] = {
                            item = item,
                            x = ((cell - line) / GRID + 0.5) / GRID,
                            y = (line + 0.5) / GRID,
                            skin = values[7] == 1,
                            high = values[6] > 0 and values[6] or nil,
                        }
                    end
                end
            end
        end
        return result
    end) or {}
end

--- The spell of an ability the guide only names, or nil.
function Field:ability(name)
    local spells = self:cached("abilities", function()
        local platform, result = self.core.platform, {}
        local reader = platform.api.C_Spell
        for spell in pairs(self:items("A")) do
            local title = reader and platform:read(reader.GetSpellName, spell)
            if type(title) == "string" and (not result[title] or spell < result[title]) then
                result[title] = spell
            end
        end
        return result
    end)
    return spells and spells[name]
end

--- How much there is, for Diagnostics: prices, catches, loots, authors.
function Field:totals()
    local prices, catches, loots, authors = 0, 0, 0, 0
    for _, author in pairs(self:authors() or {}) do
        if sound(author) and author.seq > 0 then
            authors = authors + 1
            for _, kind in ipairs({ "P", "R", "T" }) do
                prices = prices + (author.sizes[kind] or 0)
            end
            for _, group in pairs(author.rows.F or {}) do
                for _, values in pairs(group) do
                    catches = catches + values[3]
                end
            end
            for _, group in pairs(author.rows.M or {}) do
                for _, values in pairs(group) do
                    loots = loots + (values[3] < SPOT and values[4] or 0)
                end
            end
        end
    end
    return prices, catches, loots, authors
end

-- Exchange ------------------------------------------------------------------
--
--   S|epoch|seq   guild     a session starts; every peer answers with its T
--   T|epoch|seq   any       where the sender's rows are, no answer
--   Q|epoch|seq   whisper   send me your rows after `seq`
--   D|epoch|from|to|rows    the sender's rows after `from`, up to `to`
--
-- The epoch is when the author's rows began: a new one, after lost
-- SavedVariables, replaces what peers had.

function Field:start(now)
    if self.registered or not self.core.platform:register(Field.prefix) then
        return
    end
    self.registered = true
    self.queue, self.want, self.waiting, self.asked = {}, {}, {}, {}
    self.answered = {}
    self.helloAt = now + 10 + self.core.platform.jitter() * 5
    local own = self:own()
    self.sent = own and own.seq or 0
end

function Field:enqueue(message, recipient)
    if #self.queue >= maxQueue then
        return false
    end
    self.queue[#self.queue + 1] = { message = message, recipient = recipient }
    return true
end

function Field:position(kind)
    local own = self:own()
    return own and ("%s|%s|%s"):format(kind, pack(own.epoch), pack(own.seq))
end

-- Queues this character's rows after `from`, at most `limit` packets. Returns
-- the sequence number they reach.
function Field:share(from, recipient, limit)
    local own, rows = self:own(), {}
    if not own then
        return from
    end
    for kind, groups in pairs(own.rows) do
        for _, group in pairs(groups) do
            for _, values in pairs(group) do
                if (values.s or 0) > from then
                    rows[#rows + 1] = { kind, values }
                end
            end
        end
    end
    table.sort(rows, function(a, b)
        return a[2].s < b[2].s
    end)
    local parts, reached, size, packets = {}, from, 0, 0
    local function send()
        local message = ("D|%s|%s|%s|%s"):format(
            pack(own.epoch),
            pack(from),
            pack(reached),
            table.concat(parts, ";")
        )
        if not self:enqueue(message, recipient) then
            return false
        end
        from, parts, size, packets = reached, {}, 0, packets + 1
        return packets < limit
    end
    for _, row in ipairs(rows) do
        local text = encode(row[1], row[2])
        -- The head takes at most 28 bytes.
        if size > 0 and size + #text + 1 > addon.Wire.maxBytes - 28 and not send() then
            return from
        end
        parts[#parts + 1], size, reached = text, size + #text + 1, row[2].s
    end
    if size > 0 then
        send()
    end
    return from
end

-- An author's rows, made or renewed for `epoch`; nil when there is no room.
-- What the author says last holds: with two computers its epoch goes back too.
function Field:author(guid, epoch)
    local authors = self:authors(true)
    local author = authors[guid]
    if sound(author) and author.epoch == epoch then
        return author
    end
    if not author then
        local size, former = 0, nil
        for other in pairs(authors) do
            size = size + 1
            former = former or not self.core.roster.members[other] and other
        end
        if size >= maxAuthors then
            if not former then
                return nil
            end
            authors[former] = nil
        end
    end
    author = { epoch = epoch, seq = 0, rows = {}, sizes = {} }
    authors[guid] = author
    return author
end

-- Whether the sender's rows go beyond ours: then ask, spread over some seconds.
function Field:compare(sender, epoch, seq, now)
    local authors = self:authors() or {}
    local known = sound(authors[sender]) and authors[sender] or { epoch = 0, seq = 0 }
    if epoch == known.epoch and seq <= known.seq or seq == 0 then
        self.want[sender] = nil
    elseif not self.want[sender] then
        self.want[sender] =
            { epoch = epoch, seq = seq, at = now + 2 + self.core.platform.jitter() * 3, tries = 0 }
    else
        self.want[sender].epoch, self.want[sender].seq = epoch, seq
    end
end

function Field:accept(sender, epoch, from, to, body)
    local author = (self:authors() or {})[sender]
    local reached = sound(author) and author.epoch == epoch and author.seq or 0
    if to <= from or from > reached then
        return false
    elseif to <= reached then
        return true
    end
    local rows, latest = {}, math.floor((self.core.platform:serverTime() + 120) / DAY)
    for _, text in ipairs(addon.fields(body, ";")) do
        local kind, values = decode(text)
        if not kind or kinds[kind][4] == day and values[4] > latest then
            return false
        end
        rows[#rows + 1] = { kind, values }
    end
    author = self:author(sender, epoch)
    if not author then
        return false
    end
    local priced = false
    for _, row in ipairs(rows) do
        put(author, row[1], row[2])
        priced = priced or row[1] == "P" or row[1] == "R" or row[1] == "T"
    end
    author.seq = to
    self:touch()
    if priced then
        self.core.prices:changed()
    end
    return true
end

function Field:receive(message, channel, sender, now)
    if not Records.packet(message) or sender == self.core.character then
        return
    end
    local parts = addon.fields(message, "|")
    local kind, epoch = parts[1], unpackNumber(parts[2])
    local at = self.core.platform:serverTime()
    if not at or not addon.isInteger(epoch, 1, at + 120) then
        return
    end
    if kind == "D" and #parts == 5 then
        local from, to = unpackNumber(parts[3]), unpackNumber(parts[4])
        if addon.isInteger(from, 0, MAX) and addon.isInteger(to, 1, MAX) then
            local known = self:accept(sender, epoch, from, to, parts[5])
            local want = self.want[sender]
            if want and known then
                local author = self:authors()[sender]
                if author.epoch == want.epoch and author.seq >= want.seq then
                    self.want[sender] = nil
                else
                    -- The answer is coming: more of it may be on its way.
                    want.at, want.tries = math.max(want.at, now + 30), 0
                end
            elseif not known and to > from then
                -- A gap: something was lost before this packet.
                self:compare(sender, epoch, to, now)
            end
        end
        return
    end
    local seq = unpackNumber(parts[3])
    if #parts ~= 3 or not addon.isInteger(seq, 0, MAX) then
        return
    end
    if (kind == "S" and channel == "GUILD") or kind == "T" then
        self:compare(sender, epoch, seq, now)
        local own = kind == "S" and self:own()
        if own and own.seq > 0 then
            self.waiting[sender] = true
            self.tellAt = self.tellAt or now + 5 + self.core.platform.jitter() * 6
        end
    elseif kind == "Q" and channel == "WHISPER" then
        local own = self:own()
        if own and now >= (self.answered[sender] or 0) then
            self.answered[sender] = now + 20
            -- Another epoch than ours: the peer has nothing of these rows.
            self.asked[sender] = epoch == own.epoch and seq or 0
            self.answerAt = self.answerAt or now + 4
        end
    end
end

local function size(rows)
    local total = 0
    for _ in pairs(rows) do
        total = total + 1
    end
    return total
end

-- What is due goes to the queue. Three or more peers with the same need get
-- one packet on the guild channel.
function Field:prepare(now)
    if self.helloAt and now >= self.helloAt then
        self.helloAt = nil
        local message = self:position("S")
        if message then
            self:enqueue(message)
        end
    end
    if self.tellAt and now >= self.tellAt then
        self.tellAt = nil
        local message = self:position("T")
        if message and size(self.waiting) >= 3 then
            self:enqueue(message)
        elseif message then
            for guid in pairs(self.waiting) do
                self:enqueue(message, guid)
            end
        end
        self.waiting = {}
    end
    if self.answerAt and now >= self.answerAt and #self.queue == 0 then
        self.answerAt = nil
        local lowest = MAX
        for _, seq in pairs(self.asked) do
            lowest = math.min(lowest, seq)
        end
        if size(self.asked) >= 3 then
            self:share(lowest, nil, Field.replyPackets)
        else
            for guid, seq in pairs(self.asked) do
                self:share(seq, guid, Field.replyPackets)
            end
        end
        self.asked = {}
    end
    if self.flushAt and now >= self.flushAt and #self.queue == 0 then
        self.sent = self:share(self.sent, nil, Field.flushPackets)
        local own = self:own()
        self.flushAt = own and own.seq > self.sent and now + Field.flushDelay or nil
    end
    local peers = self.core.sync and self.core.sync.peers or {}
    for guid, want in pairs(self.want) do
        if now >= want.at then
            if want.tries >= 5 or not self.core.roster.members[guid] then
                self.want[guid] = nil
            elseif peers[guid] then
                local author = self:authors()[guid]
                local seq = sound(author) and author.epoch == want.epoch and author.seq or 0
                self:enqueue(("Q|%s|%s"):format(pack(want.epoch), pack(seq)), guid)
                want.tries, want.at = want.tries + 1, now + 60 * (want.tries + 1)
            end
        end
    end
end

function Field:tick(now, allowed)
    if not self.registered then
        return false
    end
    self:prepare(now)
    local packet = self.queue[1]
    if not allowed or not packet or now < (self.nextSend or 0) then
        return false
    end
    local result = self.core:sendAddon(packet.message, packet.recipient, Field.prefix)
    self.nextSend = now + (result == "throttled" and 3 or 1)
    if result ~= "throttled" then
        table.remove(self.queue, 1)
        if result ~= "sent" and not packet.recipient then
            -- Nobody got it: the next session or the next gap recovers it.
            self.helloAt = self.helloAt or now + 300
        end
    end
    return true
end
