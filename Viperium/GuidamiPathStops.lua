local _, addon = ...
-- What is left to do before a craft, as the stops to make: the materials to
-- take, buy, gather or make, in order, and the card of each stop.
local L, Names, View = addon.L, addon.GameNames, addon.RewardRecipeMaterialsView
local ui = View.ui
local bagCount, itemLabel, skillName = ui.bagCount, ui.itemLabel, ui.skillName

local function add(groups, kind, row)
    groups[kind] = groups[kind] or {}
    table.insert(groups[kind], row)
end

-- What the bank and the mail hold of the batch.
local function addStocks(groups, plan)
    for id, units in pairs(plan.bank) do
        local total = plan.used[id]
        add(groups, "withdraw", {
            kind = "withdraw",
            item = id,
            missing = units,
            total = total,
            -- In the bags: what waits in the mail is a step of its own.
            have = total - units - (plan.mail[id] or 0),
            place = L.farmBank,
        })
    end
    local short = {}
    for _, entry in ipairs(plan.missing) do
        short[entry[1]] = true
    end
    for id, units in pairs(plan.mail) do
        add(groups, "mail", {
            kind = "withdraw",
            mail = true,
            short = short[id],
            item = id,
            missing = units,
            total = plan.used[id],
            have = plan.used[id] - units,
        })
    end
    for _, rows in pairs(groups) do
        table.sort(rows, function(x, y)
            return x.item < y.item
        end)
    end
end

-- Where a missing material comes from, one function for each source of the plan.
-- `price` is what the missing units cost in the auction house, as text.
local from = {}

function from.vendor(view, row)
    local vendor = addon.RewardRecipeMaterials.guidamiMerchantSource(view.core, row.item)
    row.vendor, row.detail, row.facts = vendor, L.professionSourceVendor, {}
    if vendor then
        row.place = vendor.city and addon.Widgets.display(vendor.city) or nil
        row.detail = Names.npc(vendor.name)
        row.facts = view:vendorFacts(vendor, { { id = row.item, quantity = row.missing } })
    end
end

function from.gather(view, row, price, result)
    local place, labels = result.places[row.item], L.guidamiFacts
    local ground = place.how .. " · " .. place.zones
    row.kind, row.place, row.map = "gather", place.zone, place.map
    row.facts = {
        { labels.gather, ground },
        { labels.auction, price or labels.auctionUnread },
        unpack(view:finishedFacts(result)),
    }
    row.detail = ground .. (price and " · " .. L.professionSourceAuction .. " " .. price or "")
end

function from.auction(view, row, price, result)
    local labels = L.guidamiFacts
    row.auction, row.detail = true, L.professionSourceAuction .. (price and " · " .. price or "")
    row.facts = { { labels.auction, price or labels.auctionUnread } }
    -- Chosen on the page: where to gather it stays in sight.
    local ground = result.plan.chosen[row.item] and view:materialPlace(row.item)
    row.facts[2] = ground and { labels.orGather, ground.how .. " · " .. ground.zones } or nil
end

local function missingRow(view, result, plan, id, missing)
    local prices, have = view.core.prices, plan.used[id] or 0
    local row = { kind = "purchase", item = id, missing = missing, have = have, total = have + missing }
    row.waiting = plan.mail[id]
    local unit = prices:purchase(id, missing)
    row.price = unit and unit.price * missing
    local source = from[plan.sources[id]] or from.auction
    source(view, row, unit and prices:money(row.price), result)
    return row
end

-- What the character makes for the batch, or swaps at a merchant.
local function madeRow(view, entry, skillID)
    local platform, make = view.core.platform, entry.make
    local skill, inputs = make.skill or skillID, {}
    for index, input in ipairs(make.materials) do
        inputs[index] = {
            id = input[1],
            name = itemLabel(platform, input[1]),
            have = bagCount(platform, input[1]),
            need = input[2] * math.ceil(entry.quantity / make.quantity),
        }
    end
    local fact = skill ~= skillID and { L.guidamiFacts.profession, skillName(view:ownSkill(skill)) }
        or L.guidamiFacts.cheaper
    return {
        kind = "convert",
        item = entry.item,
        missing = entry.quantity,
        skill = skill,
        recipe = make.recipe,
        swap = make.swap,
        inputs = inputs,
        facts = not make.swap and { fact } or nil,
    }
end

-- What is left to do for a batch, by kind: { kind, item, missing, total, have,
-- map, vendor, place, facts, detail, inputs }. `facts` are the rows of the window
-- when the step is about this item alone, `detail` is its line among others.
function View:procurement(result, skillID)
    local plan, groups = result.plan or self:batchPlan(result, skillID), {}
    if not plan then
        return groups
    end
    addStocks(groups, plan)
    for _, entry in ipairs(plan.missing) do
        local row = missingRow(self, result, plan, entry[1], entry[2])
        add(groups, row.kind, row)
    end
    for _, entry in ipairs(plan.made) do
        add(groups, "convert", madeRow(self, entry, skillID))
    end
    return groups
end

--- Adds what is already bought and waits in the mail to the lines of the step
--- that buys the rest, leaving out the items of `rows` and those still `short`.
--- True when it added any.
function View:addBought(lines, mail, rows)
    local listed, added = {}, false
    for _, row in ipairs(rows) do
        listed[row.item] = true
    end
    for _, row in ipairs(mail or {}) do
        if not listed[row.item] and not row.short then
            added = true
            lines[#lines + 1] = {
                id = row.item,
                name = itemLabel(self.core.platform, row.item),
                have = row.total,
                need = row.total,
                detail = #rows > 1 and L.guidamiFacts.inMailbox or nil,
            }
        end
    end
    return added
end

--- Whether the recipe to learn is owned but still in the mail.
function View:patternInMail(recipe)
    local private, pattern = self.core.private, recipe.pattern
    if recipe.source ~= "owned" or not pattern or not private or type(private.mailStock) ~= "function" then
        return false
    end
    local mail, bags = private:mailStock(), bagCount(self.core.platform, pattern)
    return mail ~= nil and bags == 0 and mail(pattern, bags) > 0
end

--- The procurement of a batch as the stops to make, in order, the groups they
--- come from and the function that titles one of them.
function View:procurementOrder(result, skillID)
    local platform, titles = self.core.platform, L.professionStepTitles
    local groups = self:procurement(result, skillID)
    -- The mail comes after the last purchase in the auction house or the
    -- last material to gather: one visit takes everything.
    local later = groups.gather ~= nil
    for _, row in ipairs(groups.purchase or {}) do
        later = later or row.auction == true
    end
    local order = {}
    for _, kind in ipairs({ "withdraw", "mail", "gather", "purchase", "later", "convert" }) do
        local rows = groups[kind]
        if kind == "mail" or kind == "later" then
            rows = (kind == "later") == later and groups.mail or nil
        end
        order[#order + 1] = rows
    end
    local function titleOne(row)
        local text = row.kind == "gather" and L.guidamiProcure
            or row.swap and L.guidamiSwap
            or titles[row.kind .. "One"]
        return text:format(row.missing, itemLabel(platform, row.item))
    end
    -- Conversions go one at a time, each with its own materials.
    local function titleOf(rows)
        return rows[2] and rows[1].kind ~= "convert" and titles[rows[1].mail and "mailbox" or rows[1].kind]
            or titleOne(rows[1])
    end
    return order, groups, titleOf
end

--- One card of the page for each stop: its kind, title, place and materials.
function View:stepCards(order, titleOf)
    local cards, kinds = {}, L.professionStepKinds
    for index, rows in ipairs(order) do
        local first, lines = rows[1], {}
        for position, row in ipairs(rows) do
            local name = itemLabel(self.core.platform, row.item)
            -- A stop with several materials says where each one comes from.
            local place = row.kind == "gather" and row.place
            lines[position] = {
                id = row.item,
                name = place and ("%s · %s"):format(name, place) or name,
                count = ("%d/%d"):format(row.have or 0, row.total or row.missing),
            }
        end
        cards[index] = {
            kind = first.kind,
            tag = first.mail and L.guidamiKinds.mailbox or kinds[first.kind],
            title = titleOf(rows),
            place = first.place,
            lines = lines,
        }
    end
    return cards
end
