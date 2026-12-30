local _, addon = ...
local L = addon.L
-- The guides a player follows: a reputation, a dungeon key, a profession, a
-- holiday or the preparation of a dungeon. Every kind reads into the same
-- short summary (how far, what comes next, where it opens), which Panoramica
-- shows as a card. Until the player edits the list, the addon picks it with
-- the same rule for everybody (GuidesChoice.lua). GuidesReaders.lua reads how far
-- each kind is.
local Guides = {}
Guides.__index = Guides
addon.Guides = Guides

-- What Panoramica holds without turning into a list.
Guides.limit = 8
-- Comparing every recipe of a profession is most of the work here. The answer
-- is kept for a while; what a profession reads (`Guides:stale`: bags, bank,
-- mail, recipes, place), its rank or the level ends it before. Only prices may
-- wait.
local stepKept = 30
Guides.accesses = { "ubrs", "onyxia", "scholomance", "dalaran", "barrow" }
-- The instance each access opens.
Guides.accessInstances = {
    dalaran = "cityOfDalaran",
    scholomance = "scholomance",
    ubrs = "upperBlackrockSpire",
    onyxia = "onyxiasLair",
    barrow = "barrowDeeps",
}

function Guides.id(kind, key)
    return kind .. ":" .. tostring(key)
end

--- The kind and the key of an id, the key as a number when it is one.
function Guides.split(id)
    local kind, key = tostring(id):match("^(%a+):(.+)$")
    return kind, tonumber(key) or key
end

--- The guides of a character: one for each core.
function Guides.of(core)
    -- The sandbox of the rehearsals reads through to the real core: what is
    -- followed there must stay there.
    local guides = rawget(core, "guides")
    if not guides then
        guides = setmetatable({ core = core, steps = {}, revision = 0 }, Guides)
        core.guides = guides
    end
    return guides
end

--- Forgets the choice of the addon: quests, bags, standings or the level are
--- no longer what they were. The advice sees by itself whether it still holds.
function Guides:dirty()
    self.chosen = nil
    if self.owner ~= self.core.character then
        self.owner, self.steps, self.advised = self.core.character, {}, nil
    end
end

--- What the professions read has changed: every step is asked again, over a few
--- frames on a page that nobody has just opened (`patient`).
function Guides:stale()
    for _, kept in pairs(self.steps) do
        kept.til = 0
    end
    if self.patient and self.core.slices then
        self:renew()
    else
        self.chosen, self.advised = nil, nil
    end
end

function Guides:lists(create)
    local settings = self.core.settings
    if type(settings) ~= "table" then
        return {}
    end
    if type(settings.followed) ~= "table" then
        if not create then
            return {}
        end
        settings.followed = {}
    end
    return settings.followed
end

--- The list the player made for this character, nil until they edit it.
function Guides:own()
    local list = self.core.character and self:lists()[self.core.character]
    return type(list) == "table" and list or nil
end

--- Whether a reading under way can still bring guides to follow: the addon has
--- yet to choose, or those of the player cannot be read yet.
function Guides:waiting()
    local own = self:own()
    if not own then
        return true
    end
    local _, context = addon.ReputationGuide.read(self.core)
    return own[1] ~= nil and context == nil
end

--- The followed guides, chosen by the player or by the addon.
function Guides:ids()
    return self:own() or self:automatic()
end

function Guides:follows(id)
    for index, entry in ipairs(self:ids()) do
        if entry == id then
            return index
        end
    end
    return nil
end

--- Whether there is no place for one more: a guide that is over leaves its own.
--- The choice of the addon is always shorter than the limit.
function Guides:full()
    local list = self:own()
    return list ~= nil and #list >= Guides.limit and #self:cards() >= Guides.limit
end

--- Follows or leaves a guide. False when the list is full.
function Guides:follow(id, on)
    local owner = self.core.character
    if not owner or not Guides.split(id) then
        return false
    end
    local list = {}
    for _, entry in ipairs(self:ids()) do
        -- A guide that is over, such as last year's holiday, leaves its place.
        if entry ~= id and self:read(entry) then
            list[#list + 1] = entry
        end
    end
    if on and #list >= Guides.limit then
        return false
    elseif on then
        list[#list + 1] = id
    end
    self:lists(true)[owner] = list
    return true
end

--- Back to the choice of the addon.
function Guides:reset()
    self:lists(true)[self.core.character] = nil
end

-- When a step is asked again.
local function lasts(step, at)
    -- The level of what it crafts may still be on its way from the server.
    return at + (step and step.crafted and not step.requiredLevel and 5 or stepKept)
end

local function sameStep(first, second)
    if not first or not second then
        return first == second
    end
    for key, value in pairs(first) do
        if second[key] ~= value then
            return false
        end
    end
    for key in pairs(second) do
        if first[key] == nil then
            return false
        end
    end
    return true
end

--- What a profession asks for now (ProfessionStep), kept for a while. A page
--- that is not in a hurry gets the last answer while the next one is made.
function Guides:professionStep(id, context)
    local rank = context.skills and context.skills[id]
    local at = self.core.platform:serverTime()
    local kept = self.steps[id]
    if not kept or not self.patient or not self.core.slices then
        if not kept or kept.rank ~= rank or kept.level ~= context.level or at >= kept.til then
            local step = addon.ProfessionStep.read(self.core, id, context.level)
            kept = { rank = rank, level = context.level, step = step, til = lasts(step, at) }
            self.steps[id] = kept
        end
    elseif kept.rank ~= rank or kept.level ~= context.level or at >= kept.til then
        kept.rank, kept.level, kept.til = rank, context.level, 0
        self:renew()
    end
    return kept.step
end

-- Reads the steps that are too old in slices. The page changes only when one
-- says something else (`revision`).
function Guides:renew()
    local core = self.core
    core.slices:run("guides", function()
        local ids, steps = {}, self.steps
        for id in pairs(steps) do
            ids[#ids + 1] = id
        end
        for _, id in ipairs(ids) do
            local kept, at = steps[id], core.platform:serverTime()
            if at >= kept.til then
                -- Before reading: an error leaves the last answer for a while.
                kept.til = at + stepKept
                local step = addon.ProfessionStep.sliced(core, id, kept.level)
                if not sameStep(kept.step, step) then
                    kept.step, self.renewed = step, true
                end
                -- Unless something changed during the reading.
                if kept.til ~= 0 then
                    kept.til = lasts(step, at)
                end
                addon.breathe()
            end
        end
    end, function()
        if self.renewed then
            self.renewed, self.chosen, self.advised = nil, nil, nil
            self.revision = self.revision + 1
        end
    end)
end

--- The summary of a guide: { id, kind, title, subject, page, target, done,
--- total, part (of the step under way, 0-1), step (when it is not the one
--- after those done), count, next, finished }. Nil when it is not there now.
function Guides:read(id)
    local kind, key = Guides.split(id)
    local reader = Guides.readers[kind]
    local guide = reader and reader(self, key)
    if not guide then
        return nil
    end
    guide.id, guide.kind = id, kind
    guide.fraction = guide.finished and 1
        or guide.total > 0 and math.min(1, (guide.done + (guide.part or 0)) / guide.total)
        or 0
    if guide.finished then
        guide.count = L.guideFinished
        guide.next = nil
    elseif not guide.count and guide.total > 0 then
        -- Some steps may be done before the next one, as the gems of a key.
        guide.count = L.guideStep:format(guide.step or math.min(guide.total, guide.done + 1), guide.total)
    end
    return guide
end

--- The followed guides that are there now.
function Guides:cards()
    local rows = {}
    for _, id in ipairs(self:ids()) do
        rows[#rows + 1] = self:read(id)
    end
    return rows
end
