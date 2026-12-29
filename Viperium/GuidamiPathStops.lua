local _, addon = ...
-- What is left to do before a craft, as the stops to make: the materials to
-- take, buy, gather or make, in order, and the card of each stop.
local L, Names, View = addon.L, addon.GameNames, addon.RewardRecipeMaterialsView
local ui = View.ui
local bagCount, itemLabel, skillName = ui.bagCount, ui.itemLabel, ui.skillName

-- What is left to do for a batch, by kind: { kind, item, missing, total, have,
-- map, vendor, place, facts, detail, inputs }. `facts` are the rows of the window
-- when the step is about this item alone, `detail` is its line among others.
function View:procurement(result, skillID)
    local platform, prices = self.core.platform, self.core.prices
    local plan = result.plan or self:batchPlan(result, skillID)
    local groups = {}
    local function add(row)
        groups[row.kind] = groups[row.kind] or {}
        table.insert(groups[row.kind], row)
    end
    if not plan then
        return groups
    end
    for id, units in pairs(plan.bank) do
        local total = plan.used[id]
        add({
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
        groups.mail = groups.mail or {}
        table.insert(groups.mail, {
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
        table.sort(rows, function(a, b)
            return a.item < b.item
        end)
    end
    for _, entry in ipairs(plan.missing) do
        local id, missing = entry[1], entry[2]
        local have, unit = plan.used[id] or 0, prices:purchase(id, missing)
        local row = { item = id, missing = missing, have = have, total = have + missing, kind = "purchase" }
        row.waiting = plan.mail[id]
        local source, place, labels = plan.sources[id], result.places[id], L.guidamiFacts
        local facts, price = {}, unit and prices:money(unit.price * missing)
        if source == "vendor" then
            local vendor = addon.RewardRecipeMaterials.guidamiMerchantSource(platform, id)
            row.vendor, row.detail = vendor, L.professionSourceVendor
            row.place = vendor and vendor.city and addon.Widgets.display(vendor.city) or nil
            if vendor then
                facts = self:vendorFacts(vendor, { { id = id, quantity = missing } })
                row.detail = Names.npc(vendor.name)
            end
        elseif source == "gather" then
            row.kind, row.place, row.map = "gather", place.zone, place.map
            row.detail = place.how .. " · " .. place.zones
            facts[1] = { labels.gather, row.detail }
            facts[2] = { labels.auction, price or labels.auctionUnread }
            for _, fact in ipairs(self:finishedFacts(result)) do
                facts[#facts + 1] = fact
            end
            row.detail = row.detail .. (price and " · " .. L.professionSourceAuction .. " " .. price or "")
        else
            row.auction, row.detail = true, L.professionSourceAuction .. (price and " · " .. price or "")
            facts[1] = { labels.auction, price or labels.auctionUnread }
            -- Chosen on the page: where to gather it stays in sight.
            local ground = plan.chosen[id] and self:materialPlace(id)
            facts[2] = ground and { labels.orGather, ground.how .. " · " .. ground.zones } or nil
        end
        row.facts, row.price = facts, unit and unit.price * missing
        add(row)
    end
    for _, entry in ipairs(plan.made) do
        local inputs = {}
        for index, input in ipairs(entry.make.materials) do
            inputs[index] = {
                id = input[1],
                name = itemLabel(platform, input[1]),
                have = bagCount(platform, input[1]),
                need = input[2] * math.ceil(entry.quantity / entry.make.quantity),
            }
        end
        local skill = entry.make.skill or skillID
        add({
            kind = "convert",
            item = entry.item,
            missing = entry.quantity,
            skill = skill,
            swap = entry.make.swap,
            inputs = inputs,
            facts = not entry.make.swap
                    and {
                        skill ~= skillID and { L.guidamiFacts.profession, skillName(self:ownSkill(skill)) }
                            or L.guidamiFacts.cheaper,
                    }
                or nil,
        })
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
