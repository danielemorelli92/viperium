local _, addon = ...
-- What to have before leaving for the zone of a round: for all its quests, what
-- they ask for and what they use that lies in the bank, and what can be bought
-- and is neither in the bags nor in the bank, with the price of the auction.
local Details = addon.QuestDetails
local Pack = {
    -- Seconds between two looks at the bags.
    every = 2,
    -- Seconds that a bank or an auction house may be away.
    near = 900,
}
Pack.__index = Pack
addon.QuestTourPack = Pack

function Pack.new(core)
    return setmetatable({ core = core }, Pack)
end

local BOUND = 1 -- picked up

-- How many of an item are in the bags and, with the bank, in all.
local function owned(platform, item)
    local api = platform.api
    local count = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    local bags = platform:read(count, item)
    local all = platform:read(count, item, true)
    if not addon.isInteger(bags, 0, 1000000) then
        return nil
    end
    return bags, addon.isInteger(all, bags, 1000000) and all or bags
end

-- Whether an item can change hands: of the trade, or with a price at the auction.
local function traded(platform, part, price)
    if not part.goods and not price then
        return false
    end
    local read = platform.api.C_Item and platform.api.C_Item.GetItemInfo or platform.api.GetItemInfo
    local bind = platform:read(function()
        return platform:plain((select(14, read(part.item))))
    end)
    return bind ~= BOUND
end

-- The quests of a round, each once.
local function quests(round)
    local list, seen = {}, {}
    local function add(mission)
        if not seen[mission.id] then
            seen[mission.id] = true
            list[#list + 1] = mission
        end
    end
    for _, stop in ipairs(round.stops) do
        for _, task in ipairs(stop.tasks) do
            add(task.mission)
        end
    end
    for _, row in ipairs(round.meanwhile) do
        add(row.mission)
    end
    return list
end

local ORDER = { bank = 1, missing = 2, buy = 3, own = 4, have = 5 }

-- One thing: { item, name, state, need?, have, mission, price?, age?, how? }.
local function look(self, tour, mission, thing, objective)
    local platform = self.core.platform
    local item = thing.item
    local bags, all = owned(platform, item)
    if not bags or objective and objective.done then
        return nil
    end
    local need = objective and objective.need or nil
    local row = {
        item = item,
        mission = mission,
        need = need,
        have = bags,
        bank = all - bags,
        name = addon.GameNames.item(addon.NameCatalog.itemName(platform, item) or thing.name),
    }
    if all > bags and bags < (need or 1) then
        row.state = "bank"
        row.take = need and math.min(need - bags, all - bags) or nil
        return row
    elseif bags >= (need or 1) then
        row.state = "have"
        return row
    elseif not thing.kind then
        -- Something to use, which only the quest gives.
        return nil
    end
    local prices = self.core.prices
    local price = prices and prices:auction(item)
    if not traded(platform, thing, price) then
        return nil
    end
    local chosen = tour.choice and tour.choice[item]
    row.state = chosen or "missing"
    row.left = need and need - all or nil
    row.price, row.age = price and price.price, price and price.age
    row.how = addon.QuestTourDeeds.how(thing)
    return row
end

-- The nearest of some places that serve the player.
function Pack:nearest(places)
    local journey = self.core.tours.journey
    local here = addon.SignalReader.zone(self.core.platform)
    local player = addon.Pointer.playerPoint(self.core.platform)
    local near = {}
    for _, place in ipairs(places) do
        local at = journey:world(place)
        local away = player and at and select(2, addon.Pointer.direction(player, at))
        if away then
            near[#near + 1] = { place = place, away = away, here = place.map == here }
        end
    end
    table.sort(near, function(a, b)
        if a.here ~= b.here then
            return a.here
        end
        return a.away < b.away
    end)
    if near[1] and near[1].here then
        return near[1].place
    end
    local best, cost
    for index = 1, math.min(3, #near) do
        local way = journey:way(near[index].place)
        if way.cost and way.cost <= Pack.near and (not cost or way.cost < cost) then
            best, cost = near[index].place, way.cost
        end
    end
    return best
end

--- What there is to prepare for a round, nil when nothing: { rows, todo, place?,
--- kind = "bank" | "auction" | nil, sign }.
function Pack:read(tour, round)
    local now = self.core.platform:time() or 0
    local kept = self.kept
    if kept and kept.round == round and kept.choice == self.choices and now - kept.at < Pack.every then
        return kept.pack
    end
    local rows, seen = {}, {}
    for _, mission in ipairs(quests(round)) do
        local objectives = not mission.offered
                and addon.ActivityReader.objectives(self.core.platform, mission.id)
            or nil
        local function add(thing, objective)
            if thing.item and not seen[thing.item] then
                local row = look(self, tour, mission, thing, objective)
                if row then
                    seen[thing.item] = true
                    rows[#rows + 1] = row
                end
            end
        end
        for _, row in ipairs(Details.asked(mission.id, objectives)) do
            add(row.part, row.objective)
        end
        for _, thing in ipairs(mission.offered and {} or Details.read(mission.id).uses) do
            add(thing)
        end
    end
    table.sort(rows, function(a, b)
        if a.state ~= b.state then
            return ORDER[a.state] < ORDER[b.state]
        end
        return a.item < b.item
    end)
    local first = rows[1] and rows[1].state
    local todo = first == "bank" or first == "missing" or first == "buy"
    local pack
    if todo then
        local parts = {}
        for index, row in ipairs(rows) do
            parts[index] = ("%d%s%d%d"):format(row.item, row.state, row.have, row.bank)
        end
        local kind = first == "bank" and "bank" or "auction"
        local data = addon.JourneyData
        pack = { rows = rows, kind = kind, sign = table.concat(parts, ",") }
        pack.place = self:nearest(kind == "bank" and data.banks or data.auctions)
    end
    -- Too far from a bank and from an auction house there is nothing to propose.
    pack = pack and pack.place and pack or nil
    self.kept = { round = round, at = now, choice = self.choices, pack = pack }
    return pack
end

--- The player chose to buy an item ("buy") or to have it in another way ("own").
function Pack:choose(tour, item, way)
    tour.choice = tour.choice or {}
    tour.choice[item] = way
    self.choices = (self.choices or 0) + 1
end
