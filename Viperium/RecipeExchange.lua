local _, addon = ...
-- The recipes that the members look for and offer: the listings of each one, the
-- recipe that an item teaches, and the changes to the own listings. The class goes
-- on in RecipeExchangeCopies, RecipeExchangeLearning, RecipeExchangeLists and
-- RecipeExchangeSync.
local Model, Reader = addon.RecipeExchangeModel, addon.RecipeItemReader
local Exchange = { prefix = "VIPERIUMR1" }
Exchange.__index = Exchange
addon.RecipeExchange = Exchange

function Exchange.new(core)
    local self = setmetatable({ core = core, platform = core.platform }, Exchange)
    self:reset()
    return self
end

function Exchange:reset()
    self.outbox = nil
    self.metadata, self.inventoryCache, self.recent = {}, {}, {}
    self.boardItems = {}
    self.findCache = {}
    self.metadataCount = 0
    self.checklist = addon.RecipeChecklist.new(self)
    self.queue, self.queued, self.matched = {}, {}, {}
    self.learnedThisSession, self.pendingFinds = {}, {}
    self.baseline, self.reconciled = nil, nil
    self.demandBags, self.demandBank, self.nextDemandCleanup, self.demandRecovery = nil, nil, nil, nil
    self.nextSend, self.nextHello, self.nextReply, self.scanAt = 0, 0, 0, 0
    self.hello, self.startedGuild, self.sharedAt = false, nil, nil
    self.archiveCursor = {}
    self.turns = addon.ReplyTurns.new(self.core, function(...)
        return self:answer(...)
    end)
end

function Exchange:rows(owner, create, archived)
    local guild = self.core.guild
    if not guild then
        return nil
    end
    local key = archived and "recipeArchive" or "recipeExchange"
    local records = guild[key]
    if type(records) ~= "table" then
        if not create then
            return nil
        end
        records = {}
        guild[key] = records
    end
    if type(records[owner]) ~= "table" then
        if not create then
            return nil
        end
        records[owner] = {}
    end
    return records[owner]
end

function Exchange:row(owner, key)
    local rows, old = self:rows(owner), self:rows(owner, false, true)
    return (rows and rows[key]) or (old and old[key])
end

function Exchange:compact(owner, rows, at)
    local old = self:rows(owner, true, true)
    local total = 0
    for _ in pairs(old) do
        total = total + 1
    end
    for key, row in pairs(rows) do
        if total < 1024 and not Model.active(row, at) and row.changed <= at - 30 * Model.day then
            old[key], rows[key] = row, nil
            total = total + 1
        end
    end
end

-- The parsed recipe of an item: from this session, else from the reads saved
-- across logins (ReadCache), else read from the client. The fourth value is
-- true when the client was asked (a read that may have to wait for the
-- server); callers that read many items bound those.
function Exchange:metadataFor(item)
    local cached = self.metadata[item]
    local fresh = false
    if not cached then
        if self.metadataCount >= 4096 then
            self.metadata, self.metadataCount = {}, 0
            self.boardItems, self.findCache = {}, {}
        end
        self.metadataCount = self.metadataCount + 1
        local cache = addon.ReadCache
        local recipe = cache.recipe(self.core, item)
        if recipe then
            cached = { recipe, nil, recipe.profession }
        else
            local reason, profession
            recipe, reason, profession = Reader.read(self.platform, item)
            cached = { recipe, reason, profession }
            fresh = true
            -- Only a complete read is kept: the name and the bind are in.
            if recipe and recipe.name and recipe.transferable ~= nil then
                cache.rememberRecipe(self.core, item, recipe)
            end
        end
        self.metadata[item] = cached
    end
    return cached[1], cached[2], cached[3], fresh
end

function Exchange:itemChanged(item)
    if item then
        if not self.metadata[item] then
            return
        end
        self.metadata[item] = nil
        self.metadataCount = self.metadataCount - 1
        local inventoryItem
        for _, inventory in pairs(self.inventoryCache) do
            if inventory.items[item] then
                inventoryItem = true
                break
            end
        end
        if not inventoryItem and not self.boardItems[item] then
            return
        end
    else
        -- The profession data changed: the checklist rechecks what it holds,
        -- in place, without reading the catalogue again.
        self.checklist:relearn()
        for id, value in pairs(self.metadata) do
            if value[2] == "unresolved" then
                self.metadata[id] = nil
                self.metadataCount = self.metadataCount - 1
            end
        end
    end
    self.inventoryCache, self.reconciled = {}, nil
    self.findCache = {}
end

--- Forgets the provisional copies of `owner`: they were present long enough
--- to confirm them and did not.
function Exchange:forgetCopies(owner)
    local rows = self:rows(owner) or {}
    for key, row in pairs(rows) do
        if row.copied then
            rows[key] = row.base
            self.reconciled, self.findCache = nil, {}
        end
    end
end

-- `copied` marks a provisional copy handed over by a third member while the
-- owner is offline.
function Exchange:store(owner, row, copied)
    local rows = self:rows(owner, true)
    local key = Model.key(row.kind, row.spell)
    local previous = self:row(owner, key)
    local base = previous and previous.copied and previous.base
        or not (previous and previous.copied) and previous
        or nil
    if copied then
        row.copied, row.base = true, base
    else
        previous = base
    end
    if previous and (row.revision <= previous.revision or row.changed < previous.changed) then
        return false
    end
    if not rows[key] then
        local count = 0
        for _ in pairs(rows) do
            count = count + 1
        end
        if count >= Model.limit then
            local at = self.platform:serverTime()
            if not at then
                return false
            end
            self:compact(owner, rows, at)
            count = 0
            for _ in pairs(rows) do
                count = count + 1
            end
            if count >= Model.limit then
                return false
            end
        end
    end
    rows[key] = row
    self.boardItems[row.item] = true
    local old = self:rows(owner, false, true)
    if old then
        old[key] = nil
    end
    self.reconciled = nil
    self.findCache = {}
    return true
end

function Exchange:change(kind, recipe, state, at, expires)
    local owner = self.core.character
    local key = Model.key(kind, recipe.spell)
    if self.outbox and not self.outbox:canEnqueue(1, key) then
        return "syncQueueFull"
    end
    local previous = self:row(owner, key)
    local row = {
        kind = kind,
        state = state,
        item = recipe.item,
        spell = recipe.spell,
        profession = recipe.profession,
        revision = previous and previous.revision + 1 or 1,
        changed = at,
        expires = expires,
    }
    if row.revision > 4294967295 or not self:store(owner, row) then
        return "recipeLimit"
    end
    self:enqueue(row)
    if addon.DebugLog then
        addon.DebugLog.event("recipe_listing_changed")
    end
    return "recipeSaved"
end

function Exchange:publish(kind, item, days)
    if not self.registered or not self.core:transportReady() then
        return "unavailable"
    end
    local at = self.platform:serverTime()
    if not at or (kind ~= "W" and kind ~= "O") or not Model.duration(days) or (kind == "O" and days == 0) then
        return "unavailable"
    end
    if not addon.Profile.id(item) then
        return "recipeEnterItem"
    end
    local recipe, reason = self:metadataFor(item)
    if not recipe then
        return reason == "other" and "recipeNotRecipe" or "recipeUnknown"
    end
    local rows = self:rows(self.core.character)
    if rows and Model.active(rows[Model.key(kind, recipe.spell)], at) then
        return "recipeDuplicate"
    end
    local bags = self:inventory("bags")
    if kind == "W" then
        if recipe.transferable == false then
            return "recipePersonalOnly"
        end
        if self:learning(recipe) then
            return "recipeAlreadyLearned"
        end
        local professions = addon.ProfileReader.professions(self.platform, at)
        local known
        for _, row in ipairs(professions and professions.values or {}) do
            known = known or row.id == recipe.profession
        end
        if not known then
            return "recipeWrongProfession"
        end
        local bank = self:inventory("bank")
        if
            bags.items[item]
            or bags.recipes[recipe.spell]
            or bank.items[item]
            or bank.recipes[recipe.spell]
        then
            return "recipeAlreadyOwned"
        end
        if
            not bags.complete
            or self.core.private.due.bags
            or bags.missing[0]
            or bags.missing[recipe.profession]
        then
            return "recipeBagsMissing"
        end
        if
            self:bankStatus() == "recipeBankMissing"
            or self.core.private.due.bank
            or bank.missing[0]
            or bank.missing[recipe.profession]
        then
            return "recipeBankMissing"
        end
    elseif not bags.complete or self.core.private.due.bags or not bags.items[item] then
        return "recipeOfferMissing"
    elseif not bags.available[item] then
        return "recipeOfferBound"
    end
    return self:change(kind, recipe, "open", at, days == 0 and 0 or at + days * Model.day)
end

function Exchange:cancel(row)
    if not self.registered or not self.core:transportReady() then
        return "unavailable"
    end
    local at = self.platform:serverTime()
    local own = self:rows(self.core.character)
    if row and own and at and own[Model.key(row.kind, row.spell)] == row and Model.active(row, at) then
        return self:change(row.kind, row, "cancelled", at, row.expires)
    end
    return "unavailable"
end

function Exchange:validated(row)
    self.boardItems[row.item] = true
    local recipe = self:metadataFor(row.item)
    return recipe and recipe.spell == row.spell and recipe.profession == row.profession and recipe or nil
end
