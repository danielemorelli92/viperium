local _, addon = ...
-- The advice for the character: when it is worked out again, a slice at a time
-- (Service:scan is in ActivitiesScan), and the order in which it is shown.
local Reader, Signals = addon.ActivityReader, addon.SignalReader
local Service = {}
Service.__index = Service
addon.Activities = Service

-- The quests of the advice that were in the journal and no longer are, by ID;
-- nil when there are none.
local function leftJournal(platform, result)
    local log, gone = platform.api.C_QuestLog, nil
    for _, rows in ipairs({ result.quests, result.rewardQuests or {} }) do
        for _, row in ipairs(rows) do
            if not row.source and log and platform:read(log.IsOnQuest, row.id) == false then
                gone = gone or {}
                gone[row.id] = true
            end
        end
    end
    return gone
end

local function without(rows, gone)
    local kept = {}
    for _, row in ipairs(rows or {}) do
        -- What is on offer was not in the journal.
        if
            not gone[row.id]
            or row.kind and row.kind ~= "quest"
            or row.source
            or row.offered
            or row.catalogued
        then
            kept[#kept + 1] = row
        end
    end
    return kept
end

-- Takes quests that left the journal out of a zone and of its counts.
local function leaveZone(zone, gone, xp)
    local examples = without(zone.examples, gone)
    zone.active = math.max(0, (zone.active or 0) - (#(zone.examples or {}) - #examples))
    zone.examples = examples
    for id in pairs(gone) do
        if zone.turnIns and zone.turnIns[id] then
            zone.turnIns[id] = nil
            zone.readyCount = math.max(0, zone.readyCount - 1)
            local left = (zone.xp or 0) - (xp[id] or 0)
            zone.xp = left > 0 and left or nil
        end
    end
end

-- The same for a dungeon and its plan. What a finished prequest opens is for
-- the next scan to say.
local function leaveDungeon(dungeon, gone)
    dungeon.quests, dungeon.turnIn = without(dungeon.quests, gone), without(dungeon.turnIn, gone)
    dungeon.preparation = without(dungeon.preparation, gone)
    local plan = dungeon.plan
    if plan then
        plan = addon.copy(plan)
        plan.inside, plan.deliver = without(plan.inside, gone), without(plan.deliver, gone)
        local taken = #plan.inside + #plan.deliver
        plan.total, plan.taken = plan.total - plan.taken + taken, taken
        dungeon.plan = plan
    end
end

-- Takes the quests of `gone` (nil: none) out of the advice.
local function dropQuests(result, gone)
    if not gone then
        return
    end
    local xp = {}
    for _, row in ipairs(result.quests) do
        if gone[row.id] and not row.source then
            xp[row.id] = row.ready and row.xp or nil
        end
    end
    for _, amount in pairs(xp) do
        result.readyXP = math.max(0, (result.readyXP or 0) - amount)
    end
    for _, field in ipairs({ "quests", "class", "rewardQuests", "all", "overview" }) do
        if result[field] then
            result[field] = without(result[field], gone)
        end
    end
    for _, zone in ipairs(result.zones or {}) do
        leaveZone(zone, gone, xp)
    end
    for _, dungeon in ipairs(result.dungeons or {}) do
        leaveDungeon(dungeon, gone)
    end
end

function Service.new(core)
    return setmetatable({ core = core }, Service)
end

function Service:reset()
    self.result, self.job, self.nextRead, self.dungeons = nil, nil, nil, nil
    self.lastStep = nil
    self.carried, self.bagsMoved = nil, nil
    self.publishedRevision, self.publishedBagRevision = nil, nil
    self.publishedRecommendationRevision = nil
    self.questRequests, self.items, self.npc, self.mapRequests = {}, nil, nil, {}
    self.reagentRequests = {}
    self.followUp = nil
    self.journalMoved = nil
end

-- The profession reads of the current character: this session's, or the
-- ones saved by Private at the last open of each profession window.
function Service:professionCaptures()
    local core = self.core
    if core.character == nil then
        return nil
    end
    if self.professionOwner ~= core.character or type(self.professionRecipes) ~= "table" then
        self.professionOwner, self.professionRecipes = core.character, {}
        local private = core.private
        if private and type(private.professionCaptures) == "function" then
            self.professionRecipes = private:professionCaptures() or {}
        end
    end
    return self.professionRecipes
end

function Service:observeProfession(skill, rows)
    local captures = self:professionCaptures() or {}
    local capture = addon.ProfessionAdvice.capture(self.core.platform, skill, rows)
    captures[skill] = capture
    self.professionRecipes = captures
    local private = self.core.private
    if capture and private and type(private.rememberProfessionCapture) == "function" then
        private:rememberProfessionCapture(skill, capture)
    end
    self:invalidate()
end

-- Drops reads that no longer describe the profession window: one skill
-- (it was dropped, or a recipe of it was learned), or all of them (a recipe
-- of an unknown profession was learned).
function Service:forgetProfessionCaptures(skill)
    local captures = self.professionOwner == self.core.character and self.professionRecipes
    local changed = false
    if type(captures) == "table" then
        if skill then
            changed = captures[skill] ~= nil
            captures[skill] = nil
        else
            changed = next(captures) ~= nil
            self.professionRecipes = {}
        end
    end
    local private = self.core.private
    if private and type(private.forgetProfessionCaptures) == "function" then
        private:forgetProfessionCaptures(skill)
    end
    if changed then
        self:invalidate()
    end
    return changed
end

function Service:invalidateLeatherworkingCraft(item)
    local captures = self.professionOwner == self.core.character and self.professionRecipes
    local capture = captures and captures[165]
    if not capture then
        return false
    end
    for _, recipe in pairs(capture.recipes) do
        if recipe.item == item then
            return self:forgetProfessionCaptures(165)
        end
    end
    return false
end

-- How many the character has of what a scan counts: the materials of the
-- recipes read, in the bags alone, and the special rewards, in the bank too.
function Service:countCarried()
    local platform, api = self.core.platform, self.core.platform.api
    local read = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    local counts = { bags = {}, all = {} }
    local function note(kind, id)
        if id and counts[kind][id] == nil then
            counts[kind][id] = platform:read(read, id, kind == "all") or false
        end
    end
    for _, capture in pairs(self:professionCaptures() or {}) do
        for _, recipe in ipairs(capture.recipes) do
            for _, slot in ipairs(recipe.materials or {}) do
                for _, option in ipairs(slot.options) do
                    note("bags", not option.currency and option.id)
                end
            end
        end
    end
    for _, id in ipairs(addon.SpecialQuests.items()) do
        note("all", id)
    end
    return counts
end

local function sameCounts(one, other)
    for kind, counts in pairs(one) do
        for id, count in pairs(counts) do
            if other[kind][id] ~= count then
                return false
            end
        end
    end
    return true
end

--- Something moved in the bags. Most loot changes nothing of the advice: the
--- next look at it (snapshot) counts what the scan had counted.
function Service:bagChanged()
    self.bagsMoved = true
end

function Service:invalidate()
    self.recommendationRevision = (self.recommendationRevision or 0) + 1
    local now = self.core.platform:time()
    if now then
        self.nextRead = math.min(self.nextRead or now + 1, now + 1)
    end
end

-- Takes quests out of the advice on screen. The pages draw again when the advice
-- is another table.
function Service:leave(gone)
    if self.result and gone then
        self.result = addon.copy(self.result)
        dropQuests(self.result, gone)
    end
end

--- The journal changed. A scan takes a while: the next look at the advice drops
--- at once the quests that left the journal (handed in or abandoned).
function Service:journalChanged()
    self.journalMoved = true
    self:invalidate()
end

function Service:questChanged(id)
    if self.questRequests and self.questRequests[id] then
        self:invalidate()
    end
end

function Service:itemChanged(id)
    if self.items and self.items[id] then
        -- Consume this job's pending observation once. A later scan can
        -- register the ID again if its data is still needed.
        self.items[id] = nil
        self:invalidate()
    end
end

function Service:observeNpc()
    local core = self.core
    local now = core.platform:time()
    if not now or not core:ready() then
        return
    end
    local zone = Signals.zone(core.platform)
    local rows = Reader.npcOffers(core.platform, zone)
    if rows and #rows > 0 then
        self.npc = { rows = rows, zone = zone, expires = now + 120, owner = core.character }
        self:invalidate()
    end
end

function Service:turnedIn(id)
    local core = self.core
    local now = core.platform:time()
    if now and core:ready() and addon.Profile.id(id) then
        local nextQuest = Reader.followUp(core.platform, id)
        if nextQuest then
            self.followUp = { quest = nextQuest, owner = core.character, expires = now + 300 }
        end
    end
    -- The client may still list it for a moment.
    self:leave(addon.Profile.id(id) and { [id] = true } or nil)
    self:journalChanged()
end

function Service:mapOffers(zone, now)
    local platform = self.core.platform
    local provider = platform.api.C_QuestLine
    if not provider or not addon.Profile.id(zone) then
        return
    end
    local last = self.mapRequests[zone]
    if not last or now >= last + 45 then
        self.mapRequests[zone] = now
        platform:read(provider.RequestQuestLinesForMap, zone)
    end
    return Reader.mapOffers(platform, zone)
end

local function better(a, b)
    if a.priority ~= b.priority then
        return a.priority > b.priority
    elseif a.xp ~= b.xp then
        return (a.xp or 0) > (b.xp or 0)
    elseif a.name ~= b.name then
        return a.name < b.name
    elseif a.kind ~= b.kind then
        return a.kind < b.kind
    end
    return a.id < b.id
end

-- The page that shows a recommendation: expeditions stay in Dungeon & Raid,
-- quests and zones go to Esperienza, profession advice to Professioni.
function Service.page(row)
    if row.family == "profession" then
        return "rewardRecipeMaterials"
    elseif row.kind == "quest" or row.kind == "zone" then
        return "rewardExperience"
    end
    return "activities"
end

function Service.recommendedItem(row)
    local loot = row and row.loot
    -- An item that only serves the second build still beats none.
    local second = loot and loot.dual and loot.useful[1]
    local item = row
        and (loot and loot.upgrades[1] or row.reward or second and second.kind == "gain" and second)
    return item and addon.Profile.id(item.id) and item or nil
end

function Service:publish(result)
    -- The quests that left the journal while the scan was running.
    dropQuests(result, leftJournal(self.core.platform, result))
    result.all = {}
    for _, rows in ipairs({ result.quests, result.dungeons, result.zones, result.professions }) do
        table.sort(rows, better)
        for _, row in ipairs(rows) do
            result.all[#result.all + 1] = row
        end
    end
    table.sort(result.all, better)
    result.overview = {}
    for _, row in ipairs(result.all) do
        if row.kind ~= "quest" or (not row.ready and (row.goal == "unlock" or row.reward)) then
            result.overview[#result.overview + 1] = row
        end
    end
    for index, row in ipairs(result.overview) do
        if row.goal == "profession" then
            if index > 2 then
                table.remove(result.overview, index)
                table.insert(result.overview, 2, row)
            end
            break
        end
    end
    table.sort(result.offers, better)
    table.sort(result.class, better)
    self.result = result
end

function Service:currentRecommendation(snapshot, target)
    if
        not snapshot
        or self.result ~= snapshot
        or self.publishedRecommendationRevision ~= (self.recommendationRevision or 0)
        or self.owner ~= self.core.character
        or self.level ~= self.core.groups:level()
    then
        return false
    end
    for _, row in ipairs(snapshot.all or {}) do
        if row == target and row.id ~= nil then
            return true
        end
    end
    return false
end

--- Adds the rounds of Missioni to the advice: the pages draw again when it is
--- another table.
function Service:keepTours(tours)
    if self.result then
        self.result = addon.copy(self.result)
        self.result.tours = tours
    end
end

--- The advice and whether it is being read. The rounds of Missioni are made after
--- the rest and do not count: only their page waits for them.
function Service:snapshot()
    local core, now = self.core, self.core.platform:time()
    if not now or not core:ready() then
        return nil, false
    end
    local guid = core.character
    local member = guid and core.roster.members[guid]
    local level = core.groups:level()
    if not member or not addon.SignalModel.level(level) then
        return nil, false
    end
    if self.owner ~= guid or self.level ~= level then
        local npc, followUp = self.npc, self.followUp
        -- A level-up keeps the last recommendations on screen while the new
        -- scan runs (they are replaced in place), instead of the skeleton.
        local previous = self.owner == guid and self.result or nil
        self:reset()
        if npc and npc.owner == guid then
            self.npc = npc
        end
        if followUp and followUp.owner == guid then
            self.followUp = followUp
        end
        self.owner, self.level = guid, level
        if previous then
            self.result, self.nextRead = previous, now
        end
    end
    if self.npc and now >= self.npc.expires then
        self.npc = nil
        self:invalidate()
    end
    if self.followUp and now >= self.followUp.expires then
        self.followUp = nil
        self:invalidate()
    end
    if self.journalMoved then
        self.journalMoved = nil
        self:leave(self.result and leftJournal(core.platform, self.result))
    end
    if not self.job and not self.nextRead and self.publishedRevision ~= nil then
        local upgrades = core.upgrades
        if
            self.publishedRevision ~= (upgrades.personalRevision or 0)
            or self.publishedProfile ~= upgrades.chosenProfile
            or (self.publishedBagRevision ~= nil and self.publishedBagRevision ~= upgrades:wornBagRevision())
        then
            self:invalidate()
        end
    end
    if self.bagsMoved and not self.job and self.carried then
        self.bagsMoved = nil
        if not sameCounts(self.carried, self:countCarried()) then
            self:invalidate()
        end
    end
    if not self.job and (not self.result and not self.nextRead or self.nextRead and now >= self.nextRead) then
        self.nextRead = nil
        self.job = coroutine.create(function()
            self:scan(member, level, now)
        end)
    end
    self:continueScan(now)
    return self.result, self.job ~= nil
end

-- One slice of the scan under way. What it reads may ask for the advice in turn:
-- by then it is no longer due (continueScan).
function Service:advance(now)
    self.lastStep = now
    local ok, issue = coroutine.resume(self.job)
    if not ok or coroutine.status(self.job) == "dead" then
        self.job = nil
        if not ok then
            self.nextRead = now + 15
            addon.fault(issue)
        end
    end
end

function Service:continueScan(now)
    if self.job and (not self.lastStep or now >= self.lastStep + 0.1) then
        self:advance(now)
    end
end

--- Somebody is waiting for the rounds: a scan is asked for when none is due, and the
--- one under way goes on at every frame instead of at every look at the advice.
function Service:hurry()
    local slices, job = self.core.slices, self.job
    if not job then
        if not self.nextRead and not (slices and slices:busy("tours")) then
            self:invalidate()
        end
    elseif slices and not slices:busy("advice") then
        slices:run("advice", function()
            while self.job == job do
                self:advance(self.core.platform:time() or 0)
                coroutine.yield()
            end
        end)
    end
end
