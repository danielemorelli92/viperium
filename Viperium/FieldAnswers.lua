local _, addon = ...
-- What the pages ask of FieldData: the best price, who gives a material and
-- where, the catches of a zone, the people and the places that somebody saw.
local Field = addon.FieldData
local Rows = addon.FieldRows
local sound, SPOT, GRID = Rows.sound, Rows.SPOT, Rows.GRID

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
                    local key = cell >= 0 and cell < GRID * GRID and item .. "." .. values[2] .. "." .. cell
                    if key and not seen[key] then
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
