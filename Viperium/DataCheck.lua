local _, addon = ...
local L = addon.L

-- Where the published data and what the guild saw in the game disagree, for
-- the administrator to correct the data. FieldData already brings every
-- member's observations here, so nothing more is sent: the comparison runs on
-- the administrator's client, when the list is opened.
local Check = {}
addon.DataCheck = Check

-- A merchant or a trainer asks less to who has a reputation or a rank, down to
-- a fifth off, so a lower price within this part of the full one agrees.
Check.discount = 0.8
-- Catches in a zone before its shares are compared, and how far a share must
-- be: in points, and in standard errors of the sample.
Check.catches, Check.points, Check.errors = 200, 5, 3
-- An NPC this far from the published place, in hundredths of the map.
Check.distance = 2

local prices = {
    { "P", "item" },
    { "R", "item" },
    { "T", "spell" },
}

local function publishedPrice(kind, id)
    if kind == "T" then
        return addon.ProfessionCosts.recipe(id)
    elseif kind == "R" then
        return addon.ProfessionCosts.pattern(id)
    end
    local supply = addon.ProfessionCosts.supply(id)
    return supply or (addon.ReputationPrices.money(nil, id))
end

--- The price most of those who disagree saw, and how many they are, when they
--- are more than those who agree; else nil.
function Check.price(published, rows)
    local agree, votes, members = 0, {}, 0
    for _, row in ipairs(rows) do
        if row.price <= published + 1 and row.price >= published * Check.discount - 1 then
            agree = agree + 1
        else
            members = members + 1
            local vote = votes[row.price] or { count = 0, row = row }
            vote.count = vote.count + 1
            if row.reaction < vote.row.reaction then
                vote.row = row
            end
            votes[row.price] = vote
        end
    end
    if members <= agree then
        return nil
    end
    local best
    for _, vote in pairs(votes) do
        if
            not best
            or vote.count > best.count
            or vote.count == best.count
                and (vote.row.reaction < best.row.reaction or vote.row.reaction == best.row.reaction and vote.row.price > best.row.price)
        then
            best = vote
        end
    end
    return best.row, members
end

local function comparePrices(core, add)
    local field = core.fieldData
    for _, kind in ipairs(prices) do
        for id in pairs(field:items(kind[1])) do
            local published = publishedPrice(kind[1], id)
            local row, members = nil, nil
            if published then
                row, members = Check.price(published, field:prices(kind[1], id))
            end
            if row then
                add({
                    kind = "price",
                    subject = kind[2] .. ":" .. id,
                    published = core.prices:money(published),
                    seen = core.prices:money(row.price),
                    note = (members == 1 and L.reportMember or L.reportMembers):format(members),
                    raw = {
                        published = published,
                        seen = row.price,
                        reaction = row.reaction,
                        npc = row.npc,
                        members = members,
                    },
                    npc = field:npc(row.npc),
                })
            end
        end
    end
end

--- The lowest and the highest published share of every fish of a zone.
local function publishedShares(zone)
    local shares = {}
    for _, row in ipairs(zone.forever or {}) do
        shares[row[1]] = { row[2], row[2] }
    end
    for _, water in ipairs(not zone.forever and zone.waters or {}) do
        for index = 2, #water do
            local id, share = water[index][1], water[index][2]
            local known = shares[id]
            shares[id] = known and { math.min(known[1], share), math.max(known[2], share) }
                or { share, share }
        end
    end
    -- A fish that another water of the zone does not have.
    for id, share in pairs(shares) do
        for _, water in ipairs(not zone.forever and zone.waters or {}) do
            local found = false
            for index = 2, #water do
                found = found or water[index][1] == id
            end
            share[1] = found and share[1] or 0
        end
    end
    return shares
end

local function compareFishing(core, add)
    local field = core.fieldData
    for map, zone in pairs(addon.FishingData.zones) do
        local caught = field:fishing(map)
        if caught and caught.total >= Check.catches and (zone.forever or zone.waters) then
            local shares = publishedShares(zone)
            for id in pairs(caught.items) do
                shares[id] = shares[id] or { 0, 0 }
            end
            for id, share in pairs(shares) do
                local seen = (caught.items[id] or 0) * 100 / caught.total
                local near = math.max(share[1], math.min(share[2], seen))
                local spread = math.max(seen, near) / 100
                local sigma = 100 * math.sqrt(math.max(0, spread * (1 - spread)) / caught.total)
                if math.abs(seen - near) >= Check.points and math.abs(seen - near) > Check.errors * sigma then
                    add({
                        kind = "fish",
                        subject = "item:" .. id,
                        place = map,
                        published = L.reportShare:format(near),
                        seen = L.reportShare:format(seen),
                        note = L.reportCatches:format(caught.total),
                        raw = {
                            zone = map,
                            published = ("%.1f"):format(near),
                            seen = ("%.1f"):format(seen),
                            catches = math.floor(caught.total),
                        },
                    })
                end
            end
        end
    end
end

-- Who sells a recipe, where the data names other merchants or none.
local function compareSellers(core, add)
    local field = core.fieldData
    for item in pairs(field:items("R")) do
        local sellers, told = addon.RecipeSources.sellers(item), {}
        for _, row in ipairs(sellers and field:prices("R", item) or {}) do
            local npc = not sellers.ids[row.npc] and not told[row.npc] and field:npc(row.npc)
            local known = not npc or not npc.name
            for _, name in ipairs(sellers.names) do
                known = known or name == npc.name
            end
            if not known then
                told[row.npc] = true
                local seen = addon.GameNames.npc(npc.name)
                if npc.map then
                    seen = L.reportNamed:format(seen, Check.point(core, npc.map, npc.x or 0, npc.y or 0))
                end
                local names = table.concat(sellers.names, ", ")
                add({
                    kind = "seller",
                    subject = "item:" .. item,
                    published = sellers.names[1] and names,
                    seen = sellers.names[1] and seen or L.reportUnlisted:format(seen),
                    raw = {
                        published = sellers.names[1] and names or "none",
                        seen = row.npc,
                        name = npc.name,
                        place = npc.map and ("%d %.1f %.1f"):format(npc.map, npc.x or 0, npc.y or 0)
                            or "none",
                    },
                })
            end
        end
    end
end

local function compareMaterials(core, add)
    local field = core.fieldData
    local function zone(map)
        return addon.NameCatalog.zoneName(core.platform, map) or L.reportZone:format(map)
    end
    for item in pairs(field:items("M")) do
        for _, row in ipairs(addon.GatheringPlaces.differences(item, field:places(item))) do
            local levels = row.what == "levels"
            local published = levels and L.reportLevels:format(unpack(row.published)) or zone(row.published)
            local seen = levels and L.reportLevels:format(unpack(row.seen)) or zone(row.seen)
            add({
                kind = row.what,
                subject = "item:" .. item,
                source = row.name,
                published = published,
                seen = seen,
                note = L.reportLoots:format(row.hits),
                raw = {
                    name = row.name,
                    npc = row.npc,
                    published = levels and table.concat(row.published, "-") or row.published,
                    seen = levels and table.concat(row.seen, "-") or row.seen,
                    hits = row.hits,
                },
            })
        end
    end
end

local function compareVendors(core, add)
    local field, vendors = core.fieldData, {}
    for _, faction in ipairs(addon.ReputationGuide.factions) do
        if faction.vendor and faction.vendor.map then
            vendors[faction.vendor.npc] = faction.vendor
        end
    end
    for entry in pairs(field:items("N")) do
        local npc = field:npc(entry)
        local place = npc and npc.x and vendors[npc.name]
        if
            place
            and (
                place.map ~= npc.map
                or math.abs(place.x - npc.x) > Check.distance
                or math.abs(place.y - npc.y) > Check.distance
            )
        then
            add({
                kind = "npc",
                subject = "npc:" .. entry,
                published = Check.point(core, place.map, place.x, place.y),
                seen = Check.point(core, npc.map, npc.x, npc.y),
                raw = {
                    name = npc.name,
                    published = ("%d %.1f %.1f"):format(place.map, place.x, place.y),
                    seen = ("%d %.1f %.1f"):format(npc.map, npc.x, npc.y),
                },
            })
        end
    end
end

--- A place for the player to read, with the coordinates in hundredths
--- when they are known.
function Check.point(core, map, x, y)
    local zone = addon.NameCatalog.zoneName(core.platform, map) or L.reportZone:format(map)
    return x + y > 0 and L.reportPoint:format(zone, x, y) or zone
end

-- Herbs, veins and hides where no list has one: a row for each zone, without
-- the places the administrator already took out.
local function newSpots(core, add)
    local field, inbox = core.fieldData, core.dataReports:inbox()
    for map, rows in pairs(field:spotted()) do
        local list, keys = {}, {}
        for _, row in ipairs(rows) do
            local place = ("%d:%.1f/%.1f%s"):format(
                row.item,
                row.x * 100,
                row.y * 100,
                row.skin and "s" .. (row.high or 0) or ""
            )
            local key = ("spot|%d|%d:%.1f/%.1f"):format(map, row.item, row.x * 100, row.y * 100)
            if not (inbox and inbox.done[key]) then
                list[#list + 1], keys[#keys + 1] = place, key
            end
        end
        if list[1] then
            table.sort(list)
            add({
                kind = "spots",
                subject = "zone:" .. map,
                keys = keys,
                seen = L.reportSpots:format(#list),
                raw = { count = #list, places = table.concat(list, " ") },
            })
        end
    end
end

local order = { price = 1, seller = 2, npc = 3, zone = 4, levels = 5, fish = 6, spots = 7 }

--- Every difference: { key, kind, subject, published, seen, note, raw }. The
--- key changes with the values, so one taken off the list comes back only
--- when the game says something new.
function Check.rows(core)
    local rows = {}
    if not core.fieldData or not core:ready() then
        return rows
    end
    local function add(row)
        local raw = row.raw
        row.key = table.concat({
            row.kind,
            row.subject,
            row.place or "",
            row.source or "",
            row.kind == "fish" and "" or raw.published or "",
            row.kind == "fish" and "" or raw.seen or raw.count,
        }, "|")
        rows[#rows + 1] = row
    end
    comparePrices(core, add)
    compareSellers(core, add)
    compareVendors(core, add)
    compareMaterials(core, add)
    compareFishing(core, add)
    newSpots(core, add)
    table.sort(rows, function(a, b)
        if a.kind ~= b.kind then
            return order[a.kind] < order[b.kind]
        end
        return a.key < b.key
    end)
    return rows
end
