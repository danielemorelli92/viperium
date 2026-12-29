local _, addon = ...
-- What the character keeps of its professions from one login to the next: the
-- reading of each profession window, the last plan of leatherworking and the
-- prices the trainers asked.
local TrainingReader = addon.TrainingReader
local Private = addon.Private

-- Within a character record, the plan is a consultation snapshot only.
-- The installed version also identifies the catalog used by the planner.
function Private:rememberLeatherworkingPlan(skill, batch)
    if
        skill.id ~= 165
        or not batch
        or (batch.evidence ~= "exact" and batch.evidence ~= "estimate")
        or not addon.isInteger(batch.recipe, 1, 4294967295)
        or not addon.isInteger(batch.craftCount, 1, 65535)
        or not addon.isInteger(batch.target, skill.rank + 1, skill.maximum)
    then
        return false
    end
    local record, at = self:record(), self.platform:serverTime()
    if not record or not addon.isInteger(at, 1, 4294967295) then
        return false
    end
    local reagents = {}
    for _, row in ipairs(batch.materials or {}) do
        reagents[#reagents + 1] = { id = row.id, total = row.total }
    end
    if #reagents == 0 then
        return false
    end
    record.leatherworkingPlan = {
        version = addon.version,
        rank = skill.rank,
        cap = skill.maximum,
        recipe = batch.recipe,
        count = batch.craftCount,
        target = batch.target,
        reagents = reagents,
        at = at,
        estimated = batch.evidence == "estimate",
    }
    return true
end

function Private:lastLeatherworkingPlan(skill, recipe)
    local record = self:record()
    local saved = record and record.leatherworkingPlan
    if
        skill.id ~= 165
        or type(saved) ~= "table"
        or saved.version ~= addon.version
        or saved.rank ~= skill.rank
        or saved.cap ~= skill.maximum
        or saved.recipe ~= recipe
        or not addon.isInteger(saved.count, 1, 65535)
        or not addon.isInteger(saved.target, skill.rank + 1, skill.maximum)
        or not addon.isInteger(saved.at, 1, 4294967295)
        or type(saved.estimated) ~= "boolean"
        or type(saved.reagents) ~= "table"
        or #saved.reagents < 1
        or #saved.reagents > 16
    then
        return nil
    end
    for _, row in ipairs(saved.reagents) do
        if
            type(row) ~= "table"
            or not addon.Profile.id(row.id)
            or not addon.isInteger(row.total, 1, 10000000)
        then
            return nil
        end
    end
    return saved
end

-- Profession reads (ProfessionAdvice.capture) persist per character, so one
-- open of the profession window is enough until the rank, the cap or the
-- learned recipes change. Data from SavedVariables is copied field by field
-- and validated on both write and read; anything malformed is dropped.
local CAPTURE_SCHEMA = 1

local difficulties = { optimal = true, medium = true, easy = true }

local gateStates = { clear = true, gated = true, unknown = true }

local function copyMaterials(slots)
    if type(slots) ~= "table" or #slots < 1 or #slots > 20 then
        return nil
    end
    local copy = {}
    for _, slot in ipairs(slots) do
        local options = type(slot) == "table" and slot.options
        if
            not addon.isInteger(slot.quantity, 1, 65535)
            or type(options) ~= "table"
            or #options < 1
            or #options > 16
        then
            return nil
        end
        local list = {}
        for _, option in ipairs(options) do
            if type(option) ~= "table" or not addon.isInteger(option.id, 1, 4294967295) then
                return nil
            end
            list[#list + 1] = { id = option.id, currency = option.currency == true or nil }
        end
        copy[#copy + 1] = { quantity = slot.quantity, options = list }
    end
    return copy
end

local function copyObservation(observation)
    if type(observation) ~= "table" or type(observation.values) ~= "table" or #observation.values > 16 then
        return nil
    end
    local values = {}
    for _, value in ipairs(observation.values) do
        if
            type(value) == "table"
            and addon.isInteger(value.category, 0, 255)
            and type(value.name) == "string"
            and #value.name <= 96
        then
            local met = value.met
            values[#values + 1] = {
                category = value.category,
                name = value.name,
                met = type(met) == "boolean" and met or nil,
            }
        end
    end
    return { listKnown = observation.listKnown == true, values = values }
end

local function copyCaptureRecipe(row, conversion)
    if type(row) ~= "table" or not addon.isInteger(row.id, 1, 4294967295) then
        return nil
    end
    local copy = {
        id = row.id,
        item = addon.isInteger(row.item, 1, 4294967295) and row.item or nil,
        outputMinimum = addon.isInteger(row.outputMinimum, 0, 65535) and row.outputMinimum or nil,
        outputMaximum = addon.isInteger(row.outputMaximum, 0, 65535) and row.outputMaximum or nil,
        materials = copyMaterials(row.materials),
    }
    if conversion then
        if row.conversionOnly ~= true then
            return nil
        end
        copy.conversionOnly = true
        return copy
    end
    if type(row.name) ~= "string" or #row.name > 160 or not difficulties[row.difficulty] then
        return nil
    end
    copy.name = row.name
    copy.difficulty = row.difficulty
    copy.grey = addon.isInteger(row.grey, 1, 1000) and row.grey or nil
    copy.gains = addon.isInteger(row.gains, 1, 10) and row.gains or nil
    copy.skillUpConfirmed = row.skillUpConfirmed == true
    copy.gates = gateStates[row.gates] and row.gates or "unknown"
    copy.requirementObservation = copyObservation(row.requirementObservation)
    copy.requirementsObservedAt = addon.isInteger(row.requirementsObservedAt, 1, 4294967295)
            and row.requirementsObservedAt
        or nil
    return copy
end

local function copyCapture(capture)
    if
        type(capture) ~= "table"
        or not addon.isInteger(capture.maximum, 1, 1000)
        or not addon.isInteger(capture.rank, 0, capture.maximum)
        or type(capture.recipes) ~= "table"
        or #capture.recipes > 1024
    then
        return nil
    end
    local recipes = {}
    for _, row in ipairs(capture.recipes) do
        local copy = copyCaptureRecipe(row)
        if not copy then
            return nil
        end
        recipes[#recipes + 1] = copy
    end
    for _, key in ipairs({ "ruggedConversion", "lightConversion" }) do
        if capture.recipes[key] ~= nil then
            recipes[key] = copyCaptureRecipe(capture.recipes[key], true)
        end
    end
    return { rank = capture.rank, maximum = capture.maximum, recipes = recipes }
end

function Private:rememberProfessionCapture(skill, capture)
    local copy = addon.isInteger(skill, 1, 100000) and copyCapture(capture)
    local record = copy and self:record()
    if not record then
        return false
    end
    local saved = type(record.professionCaptures) == "table" and record.professionCaptures or {}
    copy.schema, copy.at = CAPTURE_SCHEMA, self.platform:serverTime()
    saved[skill] = copy
    record.professionCaptures = saved
    return true
end

-- The saved reads of the current character, skill ID -> capture.
function Private:professionCaptures()
    local record = self:record()
    local saved = record and record.professionCaptures
    local result = {}
    if type(saved) ~= "table" then
        return result
    end
    for skill, capture in pairs(saved) do
        local copy = addon.isInteger(skill, 1, 100000)
            and type(capture) == "table"
            and capture.schema == CAPTURE_SCHEMA
            and copyCapture(capture)
        if copy then
            result[skill] = copy
        else
            saved[skill] = nil
        end
    end
    return result
end

-- Drops saved reads: one skill, or all of them (a newly learned recipe).
function Private:forgetProfessionCaptures(skill)
    local record = self:record()
    local saved = record and record.professionCaptures
    if type(saved) ~= "table" then
        return
    end
    if skill then
        saved[skill] = nil
    else
        record.professionCaptures = nil
    end
end

-- The last price a trainer asked this character for a recipe, or nil.
function Private:recipeCost(spell)
    local record = self:record()
    local costs = record and record.recipeCosts
    local cost = type(costs) == "table" and costs[spell]
    return addon.isInteger(cost, 1, 9007199254740991) and cost or nil
end

-- What learning a recipe costs: the price a trainer showed this character or
-- somebody of the guild (second result true), else the published one.
function Private:learningCost(spell)
    local seen = self:recipeCost(spell)
    if not seen and self.field then
        local heard = self.field:seen("T", spell)
        seen = heard and heard.price
    end
    return seen or addon.ProfessionCosts.recipe(spell), seen ~= nil
end

-- The same for the rank of a profession up to `cap`.
function Private:rankCost(skill, cap)
    local record = self:record()
    local costs = record and record.rankCosts
    local cost = type(costs) == "table" and type(costs[skill]) == "table" and costs[skill][cap]
    if addon.isInteger(cost, 1, 9007199254740991) then
        return cost, true
    end
    return addon.ProfessionCosts.rank(skill, cap), false
end

function Private:trainer(open)
    self.trainerOpen = open
    if open then
        self:dirty("trainer")
    elseif self.trainerRanks then
        self.trainerRanks = nil
        self:learningChanged()
    end
end

-- Prices or the open trainer's ranks changed: pages plan again.
function Private:learningChanged()
    self.learningRevision = (self.learningRevision or 0) + 1
    self.learningDue = true
end

function Private:observeTrainer(record)
    local costs, ranks = TrainingReader.recipeCosts(self.platform)
    if not ranks then
        return
    end
    local changed = false
    local function store(field, key, value)
        if type(field[key]) ~= type(value) or (type(value) == "number" and field[key] ~= value) then
            field[key], changed = value, true
        end
        return field[key]
    end
    if costs then
        local saved = type(record.recipeCosts) == "table" and record.recipeCosts
            or store(record, "recipeCosts", {})
        local speaker = self.field and next(costs) and self.field:speaker()
        for spell, cost in pairs(costs) do
            store(saved, spell, cost)
            if speaker then
                self.field:price("T", spell, cost, speaker)
            end
        end
    end
    local previous = self.trainerRanks or {}
    changed = changed or #previous ~= #ranks
    for index, rank in ipairs(ranks) do
        local before = previous[index]
        changed = changed
            or before.skill ~= rank.skill
            or before.cap ~= rank.cap
            or before.available ~= rank.available
        if rank.cost then
            local saved = type(record.rankCosts) == "table" and record.rankCosts
                or store(record, "rankCosts", {})
            local skill = type(saved[rank.skill]) == "table" and saved[rank.skill]
                or store(saved, rank.skill, {})
            store(skill, rank.cap, rank.cost)
        end
    end
    self.trainerRanks = ranks
    if changed then
        self:learningChanged()
    end
end
