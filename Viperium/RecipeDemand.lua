local _, addon = ...
-- The requests of the others for a recipe that this character has in the bags or in
-- the bank: one notice for each request.
local Model = addon.RecipeExchangeModel
local Demand = {}
addon.RecipeDemand = Demand

local function transferable(exchange, snapshot, category, at)
    local fresh = category == "bags" or (snapshot.at and snapshot.at <= at and at - snapshot.at < Model.day)
    return fresh and snapshot.complete and not exchange.core.private.due[category] and snapshot.transferable
end

function Demand.wish(exchange, entity, at)
    if not at or not exchange.core:verified() then
        return
    end
    local owner, spell = entity:match("^([^/]+)/(%d+)$")
    local rows = owner and exchange:rows(owner)
    local row = rows and rows[Model.key("W", tonumber(spell))]
    if
        not Model.active(row, at)
        or owner == exchange.core.character
        or not exchange.core.roster.members[owner]
    then
        return
    end
    local bags = transferable(exchange, exchange:inventory("bags"), "bags", at)
    local bank = transferable(exchange, exchange:inventory("bank"), "bank", at)
    local copy = (bags and bags[row.spell]) or (bank and bank[row.spell])
    if copy and copy.profession == row.profession then
        return row, owner, copy
    end
end

function Demand.check(exchange, bags, bank, at)
    local bagCopies = transferable(exchange, bags, "bags", at)
    local bankCopies = transferable(exchange, bank, "bank", at)
    if not ((bagCopies and next(bagCopies)) or (bankCopies and next(bankCopies))) then
        return
    end
    if not exchange.demandRecovery then
        exchange.demandRecovery = true
        exchange:touch()
    end
    local core = exchange.core
    local record = core.private:record()
    if not record then
        return
    end
    record.recipeDemand = type(record.recipeDemand) == "table" and record.recipeDemand or {}
    local guild = core.identity.key
    local seen = record.recipeDemand[guild]
    if type(seen) ~= "table" then
        seen = {}
        record.recipeDemand[guild] = seen
    end
    if not exchange.nextDemandCleanup or at >= exchange.nextDemandCleanup then
        exchange.nextDemandCleanup = at + 300
        for owner, spells in pairs(seen) do
            local rows = exchange:rows(owner)
            if type(spells) ~= "table" or not rows or not core.roster.members[owner] then
                seen[owner] = nil
            else
                for spell in pairs(spells) do
                    if not Model.active(rows[Model.key("W", spell)], at) then
                        spells[spell] = nil
                    end
                end
                if not next(spells) then
                    seen[owner] = nil
                end
            end
        end
    end
    for _, entry in ipairs(exchange:find("W")) do
        local wish = entry.row
        local spell, owner = wish.spell, entry.owner
        local copy = (bagCopies and bagCopies[spell]) or (bankCopies and bankCopies[spell])
        if
            entry.active
            and owner ~= core.character
            and copy
            and copy.profession == wish.profession
            and entry.name
        then
            local previous = seen[owner] or {}
            if previous[spell] ~= wish.revision then
                previous[spell], seen[owner] = wish.revision, previous
                local entity = owner .. "/" .. spell
                local subject = addon.L.recipeWantedBy:format(
                    entry.name,
                    addon.GameNames.item(copy.name or entry.recipe.name) or ""
                )
                core:notify(
                    "noticeRecipeWanted",
                    false,
                    subject,
                    entity .. ":" .. wish.revision,
                    "recipeExchange",
                    entity
                )
            end
        end
    end
end
