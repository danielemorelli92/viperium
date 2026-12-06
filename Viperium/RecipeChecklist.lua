local _, addon = ...
local Model = addon.RecipeExchangeModel
local Checklist = {}
Checklist.__index = Checklist
addon.RecipeChecklist = Checklist

function Checklist.new(exchange)
    return setmetatable({ exchange = exchange, jobs = {}, nextStep = 0 }, Checklist)
end

function Checklist:professions(now)
    if not self.professionAt or now >= self.professionAt then
        local own = addon.ProfileReader.professions(self.exchange.platform, now)
        self.own, self.professionAt = own and own.values or {}, now + 5
    end
    return self.own
end

function Checklist:invalidate()
    self.jobs, self.professionAt = {}, nil
end

local function better(a, b)
    if a.ready ~= b.ready then
        return a.ready
    elseif (a.offer ~= nil) ~= (b.offer ~= nil) then
        return a.offer ~= nil
    elseif a.recipe.name ~= b.recipe.name then
        return a.recipe.name < b.recipe.name
    end
    return a.recipe.item < b.recipe.item
end

function Checklist:read(job, profession, clock)
    if not job.input or clock < self.nextStep or clock < job.resume then
        return
    end
    self.nextStep = clock + 0.5
    local exchange = self.exchange
    for index = job.index, math.min(job.index + 7, #job.input) do
        local item = job.input[index]
        local recipe, problem = exchange:metadataFor(item)
        if recipe and recipe.profession == profession and recipe.name then
            local learned = exchange:learning(recipe)
            if learned == false then
                local previous = job.missing[recipe.spell]
                if
                    not previous
                    or (previous.transferable == false and recipe.transferable ~= false)
                    or (
                        (previous.transferable == false) == (recipe.transferable == false)
                        and item < previous.item
                    )
                then
                    job.missing[recipe.spell] = recipe
                end
            elseif learned == nil then
                job.pending[#job.pending + 1] = item
            end
        elseif problem == "unresolved" or (recipe and not recipe.name) then
            job.pending[#job.pending + 1] = item
        end
    end
    job.projection = nil
    job.index = job.index + 8
    if job.index > #job.input then
        if job.retry or #job.pending == 0 then
            job.input = nil
        else
            job.input, job.pending = job.pending, {}
            job.index, job.retry, job.resume = 1, true, clock + 8
        end
    end
end

function Checklist:rows(profession, at)
    if not profession or not self.exchange.core:verified() then
        return {}, "recipeNoProfession"
    end
    local ids = addon.RecipeItems[profession.id]
    if not ids then
        return {}, "recipeCatalogUnavailable"
    end
    local job = self.jobs[profession.id]
    if not job then
        job = { input = ids, index = 1, pending = {}, missing = {}, resume = 0 }
        self.jobs[profession.id] = job
    end
    local exchange = self.exchange
    local clock = exchange.platform:time()
    if clock then
        self:read(job, profession.id, clock)
    end
    local bags, bank = exchange:inventory("bags"), exchange:inventory("bank")
    local offers, wishes = exchange:find("O"), exchange:find("W")
    local level = exchange.platform:read(exchange.platform.api.UnitLevel, "player")
    local saved = job.projection
    if
        saved
        and saved.bags == bags
        and saved.bank == bank
        and saved.offers == offers
        and saved.wishes == wishes
        and saved.rank == profession.rank
        and saved.level == level
    then
        return saved.rows, saved.status, job.input ~= nil and not job.retry
    end

    local bySpell, rows = {}, {}
    for _, offer in ipairs(offers) do
        if
            offer.active
            and offer.owner ~= exchange.core.character
            and offer.recipe.profession == profession.id
        then
            local holders = bySpell[offer.recipe.spell] or {}
            bySpell[offer.recipe.spell] = holders
            holders[#holders + 1] = offer
        end
    end
    local mine = exchange:rows(exchange.core.character)
    for spell, recipe in pairs(job.missing) do
        local wish = mine and mine[Model.key("W", spell)]
        local holders = bySpell[spell]
        rows[#rows + 1] = {
            recipe = recipe,
            wish = Model.active(wish, at) and wish or nil,
            offer = holders and holders[1],
            holders = holders,
            location = bags.recipes[spell] and "recipeInBags" or bank.recipes[spell] and "recipeInBank",
            ready = recipe.rank ~= nil
                    and profession.rank >= recipe.rank
                    and not recipe.restricted
                    and (not recipe.level or (level and level >= recipe.level))
                or false,
        }
    end
    table.sort(rows, better)
    local status = job.input and "recipeCatalogReading"
        or #job.pending > 0 and "recipeCatalogPartial"
        or #rows == 0 and "recipeMissingEmpty"
        or nil
    job.projection = {
        bags = bags,
        bank = bank,
        offers = offers,
        wishes = wishes,
        rank = profession.rank,
        level = level,
        rows = rows,
        status = status,
    }
    return rows, status, job.input ~= nil and not job.retry
end
