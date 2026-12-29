local _, addon = ...
-- The recipes of a profession that the character does not know, read from their
-- items a few at a time, each with who in the guild has a copy.
local Model = addon.RecipeExchangeModel
local Checklist = {}
Checklist.__index = Checklist
addon.RecipeChecklist = Checklist

function Checklist.new(exchange)
    return setmetatable({ exchange = exchange, jobs = {}, nextStep = 0, learnedRevision = 0 }, Checklist)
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

--- The learned state may have changed (the profession window was read, a
--- recipe was learned): every job rechecks the recipes it holds on its next
--- use, in place. The catalogue is not read again and no reading state shows.
function Checklist:relearn()
    self.learnedRevision, self.professionAt = self.learnedRevision + 1, nil
end

-- A recipe that the character could learn from this item, with its name.
local function listed(recipe, profession)
    return recipe and recipe.profession == profession and recipe.transferable ~= false and recipe.name
end

-- Of the items that teach the same recipe, the one with the lowest number.
local function addMissing(job, recipe, item)
    local previous = job.missing[recipe.spell]
    if not previous or item < previous.item then
        job.missing[recipe.spell] = recipe
    end
end

-- Rechecks the missing and pending recipes of a job against the current
-- learned state. Only recipes already read are rechecked (no client read);
-- items still unread stay pending, and the items not yet reached are
-- checked by the read as usual.
function Checklist:recheck(job, profession)
    if job.learnedRevision == self.learnedRevision then
        return
    end
    job.learnedRevision = self.learnedRevision
    local exchange = self.exchange
    for spell, recipe in pairs(job.missing) do
        if exchange:learning(recipe) == true then
            job.missing[spell] = nil
        end
    end
    local still = {}
    for _, item in ipairs(job.pending) do
        local cached = exchange.metadata[item]
        local recipe = cached and cached[1]
        local learned
        if listed(recipe, profession) then
            learned = exchange:learning(recipe)
        end
        if learned == false then
            addMissing(job, recipe, item)
        elseif learned == nil then
            still[#still + 1] = item
        end
    end
    job.pending = still
    job.projection = nil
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

-- Client reads per slice: the page asks the client for a few items every
-- half second, the login preload for more per frame (within its frame
-- budget). Items already read (this session, or saved across logins by
-- ReadCache) cost no client read and are checked at once, up to `quickLimit`
-- per slice. A pass that left items unresolved reads them again once, after
-- `retryDelay` seconds (the server answers meanwhile).
Checklist.pageReads, Checklist.preloadReads, Checklist.quickLimit = 8, 24, 600
Checklist.retryDelay, Checklist.preloadRetryDelay = 8, 3

function Checklist:job(profession)
    local job = self.jobs[profession]
    if not job then
        local ids = addon.RecipeItems[profession]
        if not ids then
            return nil
        end
        job = {
            input = ids,
            index = 1,
            pending = {},
            missing = {},
            resume = 0,
            learnedRevision = self.learnedRevision,
        }
        self.jobs[profession] = job
    end
    return job
end

function Checklist:read(job, profession, clock, reads, force, retryDelay)
    if not job.input or clock < job.resume or (not force and clock < self.nextStep) then
        return
    end
    local exchange = self.exchange
    local asked, checked = 0, 0
    while job.input and asked < (reads or Checklist.pageReads) and checked < Checklist.quickLimit do
        if job.index > #job.input then
            if job.retry or #job.pending == 0 then
                job.input = nil
            else
                job.input, job.pending = job.pending, {}
                job.index, job.retry = 1, true
                job.resume = clock + (retryDelay or Checklist.retryDelay)
            end
            break
        end
        local item = job.input[job.index]
        local recipe, problem, _, fresh = exchange:metadataFor(item)
        if listed(recipe, profession) then
            local learned = exchange:learning(recipe)
            if learned == false then
                addMissing(job, recipe, item)
            elseif learned == nil then
                job.pending[#job.pending + 1] = item
            end
        elseif problem == "unresolved" or (recipe and recipe.transferable ~= false and not recipe.name) then
            job.pending[#job.pending + 1] = item
        end
        job.index = job.index + 1
        checked = checked + 1
        asked = asked + (fresh and 1 or 0)
    end
    job.projection = nil
    if asked > 0 then
        self.nextStep = clock + 0.5
    end
end

--- One slice of the login preload: reads the catalogue of every profession
--- of the character. Returns true once all of them are read, false while
--- reading, nil when there is nothing to read (no verified membership);
--- then whether every item was resolved (none left pending).
function Checklist:preload(clock)
    if not self.exchange.core:verified() then
        return nil
    end
    local over, complete = true, true
    for _, skill in ipairs(self:professions(clock)) do
        local job = self:job(skill.id)
        if job then
            self:recheck(job, skill.id)
            self:read(job, skill.id, clock, Checklist.preloadReads, true, Checklist.preloadRetryDelay)
            over = over and job.input == nil
            complete = complete and #job.pending == 0
        end
    end
    return over, complete
end

function Checklist:rows(profession, at)
    if not profession or not self.exchange.core:verified() then
        return {}, "recipeNoProfession"
    end
    local job = self:job(profession.id)
    if not job then
        return {}, "recipeCatalogUnavailable"
    end
    local exchange = self.exchange
    local clock = exchange.platform:time()
    exchange:settleOpening(clock)
    self:recheck(job, profession.id)
    if clock then
        self:read(job, profession.id, clock)
    end
    -- Whether a read of the profession window is saved: without one the
    -- recipes the client cannot tell stay out of the list, and the page
    -- offers to open the window once (recipeLearnedUnknown).
    local known = exchange:savedLearned(profession.id) ~= nil
    local bags, bank = exchange:inventory("bags"), exchange:inventory("bank")
    local mailbox = exchange:inventory("mailbox")
    local offers, wishes = exchange:find("O"), exchange:find("W")
    local level = exchange.platform:read(exchange.platform.api.UnitLevel, "player")
    local saved = job.projection
    if
        saved
        and saved.bags == bags
        and saved.bank == bank
        and saved.mailbox == mailbox
        and saved.offers == offers
        and saved.wishes == wishes
        and saved.rank == profession.rank
        and saved.level == level
        and saved.known == known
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
            location = bags.recipes[spell] and "recipeInBags"
                or bank.recipes[spell] and "recipeInBank"
                or mailbox.recipes[spell] and "recipeInMail",
            ready = recipe.rank ~= nil
                    and profession.rank >= recipe.rank
                    and not recipe.restricted
                    and (not recipe.level or (level and level >= recipe.level))
                or false,
        }
    end
    table.sort(rows, better)
    local status = job.input and "recipeCatalogReading"
        or #job.pending > 0 and (known and "recipeCatalogPartial" or "recipeLearnedUnknown")
        or #rows == 0 and "recipeMissingEmpty"
        or nil
    job.projection = {
        bags = bags,
        bank = bank,
        mailbox = mailbox,
        offers = offers,
        wishes = wishes,
        rank = profession.rank,
        level = level,
        known = known,
        rows = rows,
        status = status,
    }
    return rows, status, job.input ~= nil and not job.retry
end
