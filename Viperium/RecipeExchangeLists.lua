local _, addon = ...
-- What the pages show: the listings of the members, the own copies, and who could
-- use a recipe.
local Model = addon.RecipeExchangeModel
local Reader = addon.RecipeItemReader
local Exchange = addon.RecipeExchange

local function knows(profile, recipe)
    local recipes = profile and profile.recipes
    local group = type(recipes) == "table" and recipes[recipe.profession]
    return type(group) == "table" and type(group.values) == "table" and group.values[recipe.spell] ~= nil
end

--- True when another guild member asked for the recipe or, unless this
--- character can use it, has its profession and does not know it yet. Professions come from the members' shared
--- addon profiles, so members without Viperium are not counted.
function Exchange:interested(recipe)
    local usable = self:usable(recipe)
    for _, candidate in ipairs(self:candidates(recipe)) do
        -- Ranked candidates are never excluded; tier 1 asked for the recipe.
        if candidate.tier == 1 or (not usable and candidate.rank ~= nil) then
            return true
        end
    end
    return false
end

function Exchange:checkMatches(at)
    local own = self:rows(self.core.character)
    local marked = {}
    for _, entry in ipairs(own and self:find("O") or {}) do
        local offer = entry.row
        local wish = own[Model.key("W", offer.spell)]
        if entry.active and entry.owner ~= self.core.character and Model.active(wish, at) then
            local key = entry.owner .. ":" .. wish.spell
            local revision = tostring(wish.revision) .. ":" .. tostring(offer.revision)
            marked[key] = revision
            if self.matched[key] ~= revision then
                local subject = addon.GameNames.item(entry.recipe.name)
                -- The revisions tell a new offer from the one of the last login.
                self.core:notify("noticeRecipeAvailable", false, subject, key .. ":" .. revision, nil, key)
            end
        end
    end
    self.matched = marked
end

-- The first moment when a list of the page changes by itself.
local function sooner(expires, timestamp)
    if timestamp and (not expires or timestamp < expires) then
        return timestamp
    end
    return expires
end

-- Every recipe with a copy of this character, in one row with all its places.
local function ownCopies(self, at, inventories)
    local rows, bySpell, expires = {}, {}, nil
    for _, place in ipairs({ "bags", "bank", "mailbox" }) do
        local inventory = inventories[place]
        for spell, entry in pairs(inventory.recipes) do
            local row = bySpell[spell]
            if not row then
                local acquired = place == "bags" and self.recent[spell]
                local recent = acquired and acquired > at - Model.day and acquired or nil
                expires = sooner(expires, recent and recent + Model.day)
                row = { recipe = entry.recipe, acquired = recent, places = {} }
                bySpell[spell] = row
                rows[#rows + 1] = row
            end
            row.places[#row.places + 1] = { place = place, count = entry.count, at = inventory.at }
        end
    end
    return rows, expires
end

-- The open listings of the members, "W" the requests and "O" the offers; the
-- closed ones too for this character.
local function listings(self, at, kind)
    local rows, expires = {}, nil
    for guid, records in pairs(self.core.guild.recipeExchange or {}) do
        local member = self.core.roster.members[guid]
        for _, row in pairs(member and records or {}) do
            local active = Model.active(row, at)
            if row.kind == kind and (active or guid == self.core.character) then
                local recipe = self:validated(row)
                if recipe then
                    expires = sooner(expires, active and row.expires > 0 and row.expires or nil)
                    rows[#rows + 1] =
                        { recipe = recipe, row = row, owner = guid, name = member.target, active = active }
                end
            end
        end
    end
    return rows, expires
end

-- What was just found first, then the open listings, then by item.
local function before(a, b)
    if a.acquired ~= b.acquired then
        return (a.acquired or 0) > (b.acquired or 0)
    end
    if a.active ~= b.active then
        return a.active
    end
    if a.recipe.item ~= b.recipe.item then
        return a.recipe.item < b.recipe.item
    end
    return (a.owner or "") < (b.owner or "")
end

--- The rows of a tab: "bags" for every copy that the character owns (bags, bank
--- and inbox), "W" or "O" for the listings. The same table until one changes.
function Exchange:find(kind)
    local at = self.platform:serverTime()
    if not kind or not at or not self.core:verified() then
        return {}
    end
    local own = kind == "bags"
    local bags = own and self:inventory("bags")
    local bank = own and self:inventory("bank")
    local mailbox = own and self:inventory("mailbox")
    local roster, cached = self.core.roster, self.findCache[kind]
    if
        cached
        and cached.roster == roster
        and cached.bags == bags
        and cached.bank == bank
        and cached.mailbox == mailbox
        and (not cached.expires or at < cached.expires)
    then
        return cached.rows
    end
    local rows, expires
    if own then
        rows, expires = ownCopies(self, at, { bags = bags, bank = bank, mailbox = mailbox })
    else
        rows, expires = listings(self, at, kind)
    end
    table.sort(rows, before)
    self.findCache[kind] =
        { rows = rows, roster = roster, bags = bags, bank = bank, mailbox = mailbox, expires = expires }
    return rows
end

function Exchange:candidates(recipe)
    local candidates = {}
    local at = self.platform:serverTime()
    local members = self.core:visibleMembers()
    if not at or not members then
        return candidates
    end
    for _, member in ipairs(members) do
        local guid = member.guid
        if guid ~= self.core.character then
            local profile = self.core.profiles:memberProfile(guid)
            local reference = at
            if member.presence == "memberStatusOffline" then
                reference = profile and profile.lastLogoutAt
                if not addon.isInteger(reference, 1, at) then
                    reference = nil
                end
            end
            local profession, primary = nil, {}
            for _, row in ipairs(addon.MemberDirectory.professionRows(profile)) do
                if row.id == recipe.profession then
                    profession = row
                elseif
                    row.slot
                    and row.slot <= 2
                    and reference
                    and addon.isInteger(row.observedAt, reference - Model.maxAge, reference)
                then
                    primary[row.slot] = true
                end
            end
            local wish = self:row(guid, Model.key("W", recipe.spell))
            local requested = Model.active(wish, at) and self:validated(wish) ~= nil
            local wrongProfession = not profession
                and primary[1]
                and primary[2]
                and Reader.primaryProfession(recipe.profession)
            local belowLevel = recipe.level and member.level and member.level < recipe.level
            local combat = profile and profile.combat
            local matchesSpec = recipe.specialization
                and combat
                and combat.professionSpecs
                and combat.professionSpecs[recipe.specialization] == true
                and reference
                and addon.isInteger(combat.observedAt, reference - Model.maxAge, reference)
            local excluded = (wrongProfession and not requested)
                or belowLevel
                or knows(profile, recipe)
                or (wish and self:validated(wish) and (wish.state == "learned" or wish.state == "acquired"))
            candidates[#candidates + 1] = {
                guid = guid,
                name = member.target,
                rank = profession and profession.rank,
                fresh = profession
                    and reference
                    and addon.isInteger(profession.observedAt, reference - Model.maxAge, reference),
                artisan = self.core.crafting:registered(guid, recipe.profession),
                requested = requested,
                specialization = matchesSpec,
                excluded = excluded,
                missing = not profession or not reference,
            }
        end
    end
    return Model.rank(recipe, candidates)
end
