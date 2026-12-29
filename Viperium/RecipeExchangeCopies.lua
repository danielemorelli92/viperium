local _, addon = ...
-- The copies of recipes that this character owns, in the bags, in the bank and in
-- the inbox: what arrives, and the own listings that a copy settles.
local Model = addon.RecipeExchangeModel
local Exchange = addon.RecipeExchange

-- "bags", "bank" or "mailbox": the last read of each. The bank and the
-- inbox are read only while open, so theirs is the one of the last visit.
function Exchange:inventory(category)
    local private = self.core.private
    local record = private:record()
    local snapshot = record and record[category]
    if category == "mailbox" then
        local farm = record and type(record.farmInventory) == "table" and record.farmInventory
        snapshot = farm and farm.mailbox
    end
    local cache = self.inventoryCache[category]
    if cache and cache.source == snapshot then
        return cache
    end
    local inventory = {
        source = snapshot,
        items = {},
        recipes = {},
        available = {},
        transferable = {},
        missing = {},
    }
    self.inventoryCache[category] = inventory
    -- The inbox read is one list of attachments, complete when it was made.
    local containers = type(snapshot) == "table"
        and (
            snapshot.containers
            or category == "mailbox"
                and type(snapshot.slots) == "table"
                and {
                    { slots = snapshot.slots },
                }
        )
    if type(containers) ~= "table" then
        return inventory
    end
    inventory.at = addon.isInteger(snapshot.observedAt, 1, 4294967295) and snapshot.observedAt or nil
    inventory.complete = (snapshot.complete == true or category == "mailbox") and inventory.at ~= nil
    for _, bag in pairs(containers) do
        if type(bag) == "table" and type(bag.slots) == "table" then
            for _, slot in pairs(bag.slots) do
                if
                    type(slot) == "table"
                    and addon.Profile.id(slot.id)
                    and addon.isInteger(slot.count, 1, 4294967295)
                then
                    inventory.items[slot.id] = (inventory.items[slot.id] or 0) + slot.count
                    if slot.bound == false then
                        inventory.available[slot.id] = true
                    end
                else
                    inventory.complete = false
                end
            end
        else
            inventory.complete = false
        end
    end
    for item, count in pairs(inventory.items) do
        local recipe, reason, profession = self:metadataFor(item)
        if recipe then
            local transferable = inventory.transferable[recipe.spell]
            if
                inventory.available[item]
                and recipe.transferable ~= false
                and (not transferable or item < transferable.item)
            then
                inventory.transferable[recipe.spell] = recipe
            end
            local entry = inventory.recipes[recipe.spell]
            if not entry then
                entry = { count = 0, recipe = recipe }
                inventory.recipes[recipe.spell] = entry
            end
            if item < entry.recipe.item then
                entry.recipe = recipe
            end
            entry.count = entry.count + count
        elseif reason == "unresolved" then
            inventory.missing[profession or 0] = true
        end
    end
    return inventory
end

function Exchange:bankStatus()
    local bank = self:inventory("bank")
    if not bank.complete then
        return "recipeBankMissing"
    end
    local at = self.platform:serverTime()
    if not at or bank.at > at then
        return "recipeBankMissing"
    end
    return at - bank.at >= Model.day and "recipeBankOld" or "recipeBankScanned", bank.at
end

function Exchange:trackDiscoveries(bags, at)
    local previous = self.baseline
    if not bags.complete or previous == bags or self.core.private.due.bags then
        return
    end
    self.baseline = bags
    if not previous then
        return
    end
    local found, resolved = {}, {}
    for spell, entry in pairs(bags.recipes) do
        local before = previous.recipes[spell]
        if
            not previous.missing[0]
            and not previous.missing[entry.recipe.profession]
            and entry.count > (before and before.count or 0)
        then
            found[spell] = at
        end
    end
    if previous.source ~= bags.source then
        for item, count in pairs(bags.items) do
            local _, reason = self:metadataFor(item)
            if reason == "unresolved" and count > (previous.items[item] or 0) then
                self.pendingFinds[item] = at
            end
        end
    end
    for item, stamped in pairs(self.pendingFinds) do
        local recipe, reason = self:metadataFor(item)
        if not bags.items[item] or stamped < at - Model.hintLifetime or reason == "other" then
            self.pendingFinds[item] = nil
        elseif recipe then
            found[recipe.spell] = math.max(found[recipe.spell] or 0, stamped)
            resolved[recipe.spell] = recipe
            self.pendingFinds[item] = nil
        end
    end
    local named, interesting = nil, 0
    for spell, stamped in pairs(found) do
        self.recent[spell] = stamped
        self.findCache.bags = nil
        local entry = bags.recipes[spell]
        local recipe = entry and entry.recipe or resolved[spell]
        if recipe and self:interested(recipe) then
            interesting = interesting + 1
            named = addon.GameNames.item(recipe.name)
        end
    end
    -- Only worth a notice when another member could use the recipe: someone
    -- else with that profession who does not know it yet, or who asked for it.
    -- One the finder can learn too is worth it only when somebody asked.
    if interesting == 1 then
        self.core:notify("noticeRecipeFound", true, named)
    elseif interesting > 1 then
        self.core:notify("noticeRecipeFound", true, addon.L.noticeRecipeFoundCount:format(interesting))
    end
end

function Exchange:checkLocal(at)
    local bags, bank = self:inventory("bags"), self:inventory("bank")
    self:trackDiscoveries(bags, at)
    local rows = self:rows(self.core.character)
    for _, row in pairs(rows or {}) do
        if Model.active(row, at) then
            local state
            if row.kind == "W" then
                if self:learning(row) then
                    state = "learned"
                elseif
                    (bags.complete and bags.at >= row.changed and bags.recipes[row.spell])
                    or (bank.complete and bank.at >= row.changed and bank.recipes[row.spell])
                then
                    state = "acquired"
                end
            elseif
                bags.complete
                and not self.core.private.due.bags
                and bags.at >= row.changed
                and not bags.available[row.item]
            then
                state = "cancelled"
            end
            if state then
                self:change(row.kind, row, state, at, row.expires)
            end
        end
    end
    return bags, bank
end
