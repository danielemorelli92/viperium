local _, addon = ...
-- What the character bought in the auction house and what waits in the mail:
-- it is owned, though not in the bags. Saved with the character, so a /reload
-- or a logout before the mail is opened loses nothing:
--   auctionBought = { [item] = { count, at } }  bought, not yet read in the mail
--   mailTaken = { [item] = units }  taken since the mail was last read whole
-- A purchase leaves `auctionBought` when a complete read of the mail shows it,
-- so a unit is counted either here or in the mail, never twice.
local Purchases = {}
Purchases.__index = Purchases
addon.AuctionPurchases = Purchases

-- Auction mail is deleted after thirty days.
local MAIL_LIFE = 30 * 86400
-- The client refreshes the list of the mail once a minute at most, and a
-- delivery can be late: until then a read without the item proves nothing.
Purchases.delivery = 600

local function units(value)
    return addon.isInteger(value, 1, 10000000) and value or 0
end

local function rowsOf(record, key)
    if type(record[key]) ~= "table" then
        record[key] = {}
    end
    return record[key]
end

local function alive(row, now)
    return type(row) == "table"
        and units(row.count) > 0
        and addon.isInteger(row.at, 1, 4294967295)
        and (not now or now - row.at < MAIL_LIFE)
end

--- Units of an item bought and not yet read in the mail.
function Purchases.bought(record, item)
    local rows = record and record.auctionBought
    local row = type(rows) == "table" and rows[item]
    return row and alive(row) and row.count or 0
end

--- { [item] = units } of a list of containers.
function Purchases.counts(containers)
    local result = {}
    for _, bag in pairs(type(containers) == "table" and containers or {}) do
        for _, slot in pairs(type(bag) == "table" and type(bag.slots) == "table" and bag.slots or {}) do
            if addon.isInteger(slot.id, 1, 4294967295) then
                result[slot.id] = (result[slot.id] or 0) + units(slot.count)
            end
        end
    end
    return result
end

--- Remembers a purchase the auction house confirmed.
function Purchases.add(record, item, count, now)
    if not record or not addon.isInteger(item, 1, 4294967295) or units(count) == 0 or not now then
        return false
    end
    local rows = rowsOf(record, "auctionBought")
    for id, row in pairs(rows) do
        if not alive(row, now) then
            rows[id] = nil
        end
    end
    rows[item] = { count = units(Purchases.bought(record, item) + count), at = now }
    return true
end

--- Brings purchases and mail in line after a read of the bags. `before` and
--- `after` are the bags, `known` the mail read last and `fresh` the one just
--- read, nil when it could not be read whole. `touched` says that the bags
--- changed at the mailbox: what they gained was taken from there, first from
--- the mail already read, then from the purchases not seen yet.
function Purchases.settle(record, change, now)
    local bought = rowsOf(record, "auctionBought")
    local taken = rowsOf(record, "mailTaken")
    local known = Purchases.counts({ change.known })
    local gained = {}
    if change.touched and change.before then
        local before = Purchases.counts(change.before.containers)
        for id, count in pairs(Purchases.counts(change.after.containers)) do
            gained[id] = math.max(0, count - (before[id] or 0))
        end
    end
    local fresh = change.fresh and Purchases.counts({ change.fresh })
    for id, row in pairs(bought) do
        local left = math.max(0, (known[id] or 0) - units(taken[id]))
        local got = gained[id] or 0
        local count = alive(row, now) and row.count - math.max(0, got - left) or 0
        if fresh then
            count = count - math.max(0, (fresh[id] or 0) - math.max(0, left - got))
            if now - row.at >= Purchases.delivery then
                count = 0
            end
        end
        if count > 0 then
            row.count = count
        else
            bought[id] = nil
        end
    end
    if fresh then
        record.mailTaken = nil
        return
    end
    for id, count in pairs(gained) do
        local all = math.min(known[id] or 0, units(taken[id]) + count)
        taken[id] = all > 0 and all or nil
    end
end

--- { [item] = units } still in the mail: the last read, less what was taken
--- since, with the purchases on their way.
function Purchases.waiting(record, now)
    local mail = type(record.farmInventory) == "table" and record.farmInventory.mailbox
    local result = {}
    if
        type(mail) == "table"
        and mail.complete ~= false
        and addon.isInteger(mail.observedAt, 1, 4294967295)
        and (not now or now - mail.observedAt < MAIL_LIFE)
    then
        result = Purchases.counts({ mail })
        for id, count in pairs(type(record.mailTaken) == "table" and record.mailTaken or {}) do
            result[id] = result[id] and math.max(0, result[id] - units(count))
        end
    end
    for id, row in pairs(type(record.auctionBought) == "table" and record.auctionBought or {}) do
        if alive(row, now) then
            result[id] = (result[id] or 0) + row.count
        end
    end
    return result
end

--- Follows the purchases of the player, whichever window makes them. A bid is
--- not a purchase: once won, the item is read in the mail.
function Purchases.watch(platform, private)
    local self = setmetatable({ platform = platform, private = private, buyouts = {} }, Purchases)
    local api = platform.api
    local house = api.C_AuctionHouse
    if type(api.hooksecurefunc) ~= "function" or type(house) ~= "table" then
        return self
    end
    local function hook(name, run)
        if type(house[name]) == "function" then
            platform:read(api.hooksecurefunc, house, name, function(first, second)
                if not addon.releaseBlocked then
                    run(platform:plain(first), platform:plain(second))
                end
            end)
        end
    end
    hook("ConfirmCommoditiesPurchase", function(item, count)
        self.commodity = { item = item, count = count }
    end)
    hook("PlaceBid", function(auction, amount)
        local info = auction and platform:read(house.GetAuctionInfoByID, auction)
        info = type(info) == "table" and info or {}
        local key, buyout = platform:plain(info.itemKey), platform:plain(info.buyoutAmount)
        local item = type(key) == "table" and platform:plain(key.itemID)
        if item and type(buyout) == "number" and type(amount) == "number" and amount >= buyout then
            self.buyouts[auction] = item
        end
    end)
    return self
end

--- COMMODITY_PURCHASE_SUCCEEDED or COMMODITY_PURCHASE_FAILED.
function Purchases:commodityDone(success)
    local order = self.commodity
    self.commodity = nil
    if order and success then
        self.private:purchased(order.item, order.count)
    end
end

--- AUCTION_HOUSE_PURCHASE_COMPLETED: an auction of a single item.
function Purchases:auctionDone(auction)
    local item = auction and self.buyouts[auction]
    if item then
        self.buyouts[auction] = nil
        self.private:purchased(item, 1)
    end
end
