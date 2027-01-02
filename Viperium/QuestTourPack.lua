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
    -- Yards from a banker within which the player is passing by; in a capital, all of it.
    beside = 400,
    capitals = { [1454] = true, [1456] = true, [1458] = true },
}
Pack.__index = Pack
addon.QuestTourPack = Pack

function Pack.new(core)
    return setmetatable({ core = core }, Pack)
end

local BOUND = 1 -- picked up

-- How many of an item the bank had when it was last read.
local function stored(core, item)
    local record = core.private and core.private:record(core.character)
    local count, bank = 0, record and record.bank
    for _, container in pairs(type(bank) == "table" and bank.containers or {}) do
        for _, slot in pairs(container.slots or {}) do
            if type(slot) == "table" and slot.id == item and addon.isInteger(slot.count, 1, 1000000) then
                count = count + slot.count
            end
        end
    end
    return count
end

-- How many of an item are in the bags and, with the bank, in all. Nothing says that the
-- client counts the bank from afar: then what was read there last holds.
local function owned(core, item)
    local platform = core.platform
    local api = platform.api
    local count = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    local bags = platform:read(count, item)
    local all = platform:read(count, item, true)
    if not addon.isInteger(bags, 0, 1000000) then
        return nil
    end
    if not addon.isInteger(all, bags + 1, 1000000) then
        all = bags + stored(core, item)
    end
    return bags, all
end

--- How many of an item are in the bank, nil when none is.
function Pack.banked(core, item)
    local bags, all = owned(core, item)
    return bags and all > bags and all - bags or nil
end

-- Whether an item can change hands: of the trade, or with a price at the auction. Nil
-- while the client has not loaded it: it may bind when picked up.
local function traded(platform, part, price)
    if not part.goods and not price then
        return false
    end
    local read = platform.api.C_Item and platform.api.C_Item.GetItemInfo or platform.api.GetItemInfo
    if type(read) ~= "function" then
        return true
    end
    local info = platform:read(function()
        return { read(part.item) }
    end)
    if not info or platform:plain(info[1]) == nil then
        return nil
    end
    return platform:plain(info[14]) ~= BOUND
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

-- What the quests ask for and what they use, one thing at a time: { mission, thing,
-- objective? }, and how many of each item in all: two quests may ask for the same one,
-- and the client counts those in the bags for both.
local function asks(platform, round)
    local list, total = {}, {}
    for _, mission in ipairs(quests(round)) do
        local objectives = not mission.offered and addon.ActivityReader.objectives(platform, mission.id)
            or nil
        local open = not objectives
        for _, row in ipairs(Details.asked(mission.id, objectives)) do
            local item, need = row.part.item, row.objective and row.objective.need
            if item then
                list[#list + 1] = { mission = mission, thing = row.part, objective = row.objective }
                total[item] = need and (total[item] or 0) + need or total[item]
            end
        end
        for _, objective in ipairs(objectives or {}) do
            open = open or not objective.done
        end
        -- What is used only serves while there is something left to do.
        for _, thing in ipairs(not mission.offered and open and Details.read(mission.id).uses or {}) do
            list[#list + 1] = { mission = mission, thing = thing }
        end
    end
    return list, total
end

-- One thing: { item, name, state, need?, have, mission, price?, age?, how?, some? }; nil
-- when there is nothing to say, and then whether the client may still tell.
local function look(self, tour, ask, need)
    local platform, thing, objective = self.core.platform, ask.thing, ask.objective
    local item = thing.item
    local bags, all = owned(self.core, item)
    if not bags or objective and objective.done and (need == objective.need or bags >= need) then
        return nil
    end
    local row = {
        item = item,
        mission = ask.mission,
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
        -- Of a quest still to be taken it is not known how many it asks for.
        row.state, row.some = "have", thing.kind and not need or nil
        return row
    elseif not thing.kind or not (objective or ask.mission.offered) then
        -- Something to use, which only the quest gives, or a count not loaded yet.
        return nil
    end
    local prices = self.core.prices
    local price = prices and prices:auction(item)
    local trade = traded(platform, thing, price)
    if not trade then
        return nil, trade == nil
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

-- The rows of a round, what to take first; the second result tells that the client is
-- still loading something.
local function gather(self, tour, round)
    local rows, seen, later = {}, {}, false
    local list, total = asks(self.core.platform, round)
    for _, ask in ipairs(list) do
        local item = ask.thing.item
        if item and not seen[item] then
            local row, loading = look(self, tour, ask, total[item])
            later = later or loading == true
            if row then
                seen[item] = true
                rows[#rows + 1] = row
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.state ~= b.state then
            return ORDER[a.state] < ORDER[b.state]
        elseif (a.price ~= nil) ~= (b.price ~= nil) then
            return a.price ~= nil
        end
        return a.item < b.item
    end)
    return rows, later
end

local function signOf(rows)
    local parts = {}
    for index, row in ipairs(rows) do
        parts[index] = ("%d:%s:%d:%d:%d"):format(row.item, row.state, row.have, row.bank, row.price or 0)
    end
    return table.concat(parts, ",")
end

-- The banker the player is passing by, nil far from all of them.
function Pack:banker()
    local here = addon.SignalReader.zone(self.core.platform)
    local player
    for _, place in ipairs(addon.JourneyData.banks) do
        if place.map == here then
            if Pack.capitals[here] then
                return place
            end
            player = player or addon.Pointer.playerPoint(self.core.platform)
            local at = player and self.core.tours.journey:world(place)
            local away = at and select(2, addon.Pointer.direction(player, at))
            if away and away <= Pack.beside then
                return place
            end
        end
    end
end

--- What to take from the bank the player is passing by, at any moment of the round, as
--- `read` says it, with `passing`; without what they chose to leave there.
function Pack:passing(tour, round)
    local place = self:banker()
    if not place then
        self.passed = nil
        return nil
    end
    local now, kept = self.core.platform:time() or 0, self.passed
    if kept and kept.round == round and kept.left == tour.stored and now - kept.at < Pack.every then
        return kept.pack
    end
    local rows = {}
    for _, row in ipairs(gather(self, tour, round)) do
        if row.state == "bank" and not (tour.stored and tour.stored[row.item]) then
            rows[#rows + 1] = row
        end
    end
    local pack = rows[1]
            and { rows = rows, sign = "passing" .. signOf(rows), kind = "bank", place = place, passing = true }
        or nil
    self.passed = { round = round, at = now, left = tour.stored, pack = pack }
    return pack
end

--- The player leaves in the bank what a pack proposes, until the round is over.
function Pack.leave(tour, pack)
    local stays = {}
    for item in pairs(tour.stored or {}) do
        stays[item] = true
    end
    for _, row in ipairs(pack.rows) do
        stays[row.item] = row.state == "bank" or stays[row.item]
    end
    tour.stored = stays
end

--- What there is to prepare for a round, nil when nothing: { rows, sign, kind = "bank" |
--- "auction" | nil, place? }: where to pass by, none while the player has still to say
--- whether to buy.
function Pack:read(tour, round)
    local now = self.core.platform:time() or 0
    local kept = self.kept
    if kept and kept.round == round and kept.choice == self.choices and now - kept.at < Pack.every then
        return kept.pack
    end
    local rows, later = gather(self, tour, round)
    local first = rows[1] and rows[1].state
    local data, pack = addon.JourneyData, nil
    if first == "bank" or first == "missing" or first == "buy" then
        -- Too far from a bank and from an auction house there is nothing to propose.
        local near = self:nearest(first == "bank" and data.banks or data.auctions)
        pack = near
                and {
                    rows = rows,
                    sign = signOf(rows),
                    kind = first == "bank" and "bank" or first == "buy" and "auction" or nil,
                    place = first ~= "missing" and near or nil,
                }
            or nil
    end
    -- What the client is loading is looked at again at once.
    self.kept = { round = round, at = later and now - Pack.every or now, choice = self.choices, pack = pack }
    return pack
end

--- The player chose to buy an item ("buy") or to have it in another way ("own").
function Pack:choose(tour, item, way)
    tour.choice = tour.choice or {}
    tour.choice[item] = way
    self.choices = (self.choices or 0) + 1
end
