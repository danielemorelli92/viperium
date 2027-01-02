local _, addon = ...
local Data = addon.DungeonData
local contains = addon.contains

-- What a character has to do for the quests of one dungeon, in the order it is
-- done: the prequests outside, the quests to pick up, the ones to do inside
-- and the ones to hand in. DungeonData holds the prerequisites, the client
-- tells which are finished or in the journal. The page only draws the result.
local Plan = {}
addon.DungeonPlan = Plan

-- The quests of a dungeon that no other quest of it needs, or that are done
-- inside: what a player goes there for. A step belongs to no dungeon: what it
-- needs is on the way to something, whatever the page.
local goalsByDungeon, needed = {}, {}
local function note(quest, dungeons)
    for _, list in ipairs({ quest.all or {}, quest.any or {} }) do
        for _, id in ipairs(list) do
            needed[id] = needed[id] or {}
            for _, key in ipairs(dungeons) do
                needed[id][key] = true
            end
        end
    end
end
for _, quest in pairs(Data.quests) do
    note(quest, quest.dungeons)
end
for _, step in pairs(Data.steps) do
    note(step, { "any" })
end
for id, quest in pairs(Data.quests) do
    local by = needed[id] or {}
    for _, key in ipairs(quest.dungeons) do
        if quest.objective or not (by.any or by[key]) then
            goalsByDungeon[key] = goalsByDungeon[key] or {}
            table.insert(goalsByDungeon[key], id)
        end
    end
end
for _, ids in pairs(goalsByDungeon) do
    table.sort(ids)
end

local function facts(id)
    return Data.quests[id] or Data.steps[id]
end

--- The character a plan is made for. A fact that is not known never hides a
--- quest.
function Plan.character(platform, member, level, faction)
    local professions
    local read = addon.ProfileReader and addon.ProfileReader.professions(platform, 0)
    if type(read) == "table" and type(read.values) == "table" then
        professions = {}
        for _, row in ipairs(read.values) do
            professions[row.id] = true
        end
    end
    return {
        level = level,
        faction = faction,
        class = member and member.classID,
        race = member and member.raceID,
        professions = professions,
    }
end

local Reading = {}
Reading.__index = Reading

local function newReading(platform, who, key)
    return setmetatable({ platform = platform, who = who, key = key, stages = {}, paths = {} }, Reading)
end

-- "done", "ready", "active" or false when the quest is not taken.
function Reading:stage(id)
    if self.stages[id] == nil then
        local log = self.platform.api.C_QuestLog
        local done = log and self.platform:read(log.IsQuestFlaggedCompleted, id) == true
        self.stages[id] = done and "done" or addon.Navigation.questStage(self.platform, id) or false
    end
    return self.stages[id]
end

function Reading:possible(id)
    local quest, who = facts(id), self.who
    if not quest then
        return false
    end
    if
        (quest.faction and who.faction and quest.faction ~= who.faction)
        or (quest.class and who.class and quest.class ~= who.class)
        or (quest.classes and who.class and not contains(quest.classes, who.class))
        or (quest.races and who.race and not contains(quest.races, who.race))
        or (quest.maximum and who.level > quest.maximum)
        or (quest.profession and who.professions and not who.professions[quest.profession])
    then
        return false
    end
    for _, other in ipairs(quest.excluded or {}) do
        if self:stage(other) then
            return false
        end
    end
    return true
end

--- The prerequisites of a quest still to finish, first to last, and how many
--- are finished; nil when this character can never get there.
function Reading:path(id)
    if self.paths[id] ~= nil then
        return self.paths[id] or nil
    end
    self.paths[id] = false
    local quest, path = facts(id), { finished = {} }
    local seen = {}
    local function add(previous, before)
        for _, step in ipairs(before) do
            if not seen[step] then
                seen[step], path[#path + 1] = true, step
            end
        end
        for step in pairs(before.finished) do
            path.finished[step] = true
        end
        if self:stage(previous) == "done" then
            path.finished[previous] = true
        elseif not seen[previous] then
            seen[previous], path[#path + 1] = true, previous
        end
    end
    -- A quest in the journal or finished needs nothing before it any more.
    local function before(previous)
        if self:stage(previous) then
            return self:finishedBefore(previous)
        end
        return self:possible(previous) and self:path(previous) or nil
    end
    for _, previous in ipairs(quest.all or {}) do
        local steps = before(previous)
        if not steps then
            return nil
        end
        add(previous, steps)
    end
    if quest.any and #quest.any > 0 then
        local choice, best, cost
        for _, previous in ipairs(quest.any) do
            local steps = before(previous)
            local stage = self:stage(previous)
            local own = steps and (stage == "done" and 0 or stage and 1 or 2 + #steps)
            if own and (not cost or own < cost) then
                choice, best, cost = previous, steps, own
            end
        end
        if not choice then
            return nil
        end
        add(choice, best)
    end
    self.paths[id] = path
    return path
end

-- What was finished on the way to a quest that is already taken.
function Reading:finishedBefore(id)
    local path, seen = { finished = {} }, {}
    local function walk(current)
        local quest = facts(current)
        for _, list in ipairs(quest and { quest.all or {}, quest.any or {} } or {}) do
            for _, previous in ipairs(list) do
                if not seen[previous] and self:stage(previous) == "done" then
                    seen[previous], path.finished[previous] = true, true
                    walk(previous)
                end
            end
        end
    end
    walk(id)
    return path
end

-- One quest as the page shows it. `map` and `npc` are where it leads now.
function Reading:entry(id)
    local quest, stage, places = facts(id), self:stage(id) or nil, addon.QuestPlaces
    local entry = {
        id = id,
        key = self.key,
        name = addon.NameCatalog.questName(self.platform, id) or addon.GameNames.quest(id, quest.name),
        stage = stage,
        start = { map = quest.map, npc = quest.npc },
        minimum = quest.minimum > self.who.level and quest.minimum or nil,
    }
    local needs = not stage and addon.QuestNeeds.read(self.platform, id) or {}
    entry.needs = needs[1] and needs or nil
    if stage == "ready" then
        local finish = places.finish(id)
        entry.map, entry.npc = finish and finish.map, finish and finish.npc
    elseif stage == "active" then
        entry.objectives = addon.ActivityReader.objectives(self.platform, id)
        local work = not quest.objective and places.work(id, entry.objectives)
        entry.map = work and work.map or nil
    else
        entry.map, entry.npc = quest.map, quest.npc
    end
    if quest.within == self.key then
        entry.within = not stage or nil
    elseif quest.within and not stage then
        entry.dungeon = quest.within
    end
    if quest.objective and not contains(quest.dungeons, self.key) then
        entry.dungeon = quest.dungeons[1]
    elseif not quest.objective then
        entry.outside = true
    end
    return entry
end

function Reading:open(id)
    local path = self:path(id)
    return path ~= nil and #path == 0
end

-- Quests that share a step are one job: their prequests are listed once.
local function group(groups, goal, path)
    local target
    for _, candidate in ipairs(groups) do
        for _, step in ipairs(path) do
            target = target or candidate.seen[step] and candidate
        end
    end
    if not target then
        target = { goals = {}, order = {}, seen = {}, finished = {} }
        groups[#groups + 1] = target
    end
    target.goals[#target.goals + 1] = goal
    for _, step in ipairs(path) do
        if not target.seen[step] then
            target.seen[step], target.order[#target.order + 1] = true, step
        end
    end
    for step in pairs(path.finished) do
        target.finished[step] = true
    end
end

-- Whether who takes a quest back stands in this dungeon.
local function handedInside(id, key)
    local place = addon.DungeonQuests.place({ id = id, stage = "ready" })
    return place ~= nil and place.inside == key
end

local function byPlace(a, b)
    if (a.map or 0) ~= (b.map or 0) then
        return (a.map or 0) < (b.map or 0)
    elseif (a.npc or "") ~= (b.npc or "") then
        return (a.npc or "") < (b.npc or "")
    end
    return a.id < b.id
end

local function empty()
    return { groups = {}, pickup = {}, inside = {}, found = {}, deliver = {}, later = {}, known = {} }
end

local function count(plan)
    plan.steps = 0
    plan.unlocks = 0
    for _, row in ipairs(plan.groups) do
        plan.steps = plan.steps + #row.steps
        plan.unlocks = plan.unlocks + #row.goals
    end
    plan.taken = #plan.inside + #plan.deliver
    plan.total = plan.taken + #plan.pickup + plan.unlocks
    return plan
end

-- A plan while it is made: `names` are those of the quests it shows already, `offered`
-- the ones to take inside.
local Draft = {}
Draft.__index = Draft

-- A quest given inside goes among those to take there.
function Draft:find(id)
    local reading, plan = self.reading, self.plan
    if not self.offered[id] and reading:open(id) and not reading:stage(id) then
        self.offered[id], plan.known[id] = true, true
        plan.found[#plan.found + 1] = reading:entry(id)
    end
end

-- What a later quest waits for inside, when it is no goal of its own: in
-- the journal, to be prepared outside, or given there.
function Draft:reach(id)
    local reading, plan, level = self.reading, self.plan, self.reading.who.level
    local quest, stage = facts(id), reading:stage(id)
    local fresh = not plan.known[id]
    local path = fresh and not stage and reading:path(id) or {}
    if fresh and stage then
        plan.known[id] = true
        table.insert(stage == "ready" and plan.deliver or plan.inside, reading:entry(id))
    elseif path[1] and facts(path[1]).minimum <= level then
        plan.known[id] = true
        group(plan.groups, reading:entry(id), path)
    elseif quest.within == reading.key and quest.minimum <= level then
        self:find(id)
    end
end

-- The goals of the dungeon in the journal, to do or to hand in; returns those still to
-- take with the way to each ({ id, path }), the shortest first: of quests that exclude
-- each other one is shown.
function Draft:readGoals()
    local reading, plan, ways = self.reading, self.plan, {}
    for _, id in ipairs(goalsByDungeon[reading.key] or {}) do
        local stage = reading:stage(id)
        plan.known[id] = true
        if stage == "ready" or stage == "active" then
            local entry = reading:entry(id)
            self.names[facts(id).name] = true
            table.insert(stage == "ready" and plan.deliver or plan.inside, entry)
        elseif not stage and reading:possible(id) then
            local path = reading:path(id)
            if path then
                ways[#ways + 1] = { id = id, path = path }
            end
        end
    end
    table.sort(ways, function(a, b)
        if #a.path ~= #b.path then
            return #a.path < #b.path
        end
        return a.id < b.id
    end)
    return ways
end

-- The first quest of a way that is done or handed in inside this dungeon.
function Draft:insideStep(path)
    local reading, key = self.reading, self.reading.key
    for _, previous in ipairs(path) do
        local before = facts(previous)
        if
            before.within == key
            or (before.objective and contains(before.dungeons, key))
            or (reading:stage(previous) and handedInside(previous, key))
        then
            return previous
        end
    end
end

-- A goal still to take: later, with its prequests, inside or to pick up now.
function Draft:place(id, path)
    local reading, plan, names = self.reading, self.plan, self.names
    local quest, inside = facts(id), self:insideStep(path)
    local first = path[1] and facts(path[1])
    local name = inside and quest.name .. inside or quest.name
    if names[name] then
        return
    end
    names[name] = true
    local entry = reading:entry(id)
    if inside then
        entry.after = reading:entry(inside).name
        plan.later[#plan.later + 1] = entry
        self:reach(inside)
    elseif (first or quest).minimum > reading.who.level then
        entry.before = first and #path or nil
        plan.later[#plan.later + 1] = entry
    elseif first then
        group(plan.groups, entry, path)
    elseif entry.within then
        self:find(id)
    else
        plan.pickup[#plan.pickup + 1] = entry
    end
end

-- The prequests of each job, with how many are finished; those started come first,
-- then the shortest.
function Draft:closeGroups()
    local reading, plan = self.reading, self.plan
    for _, row in ipairs(plan.groups) do
        row.steps, row.done = {}, addon.count(row.finished)
        for _, id in ipairs(row.order) do
            local entry = reading:entry(id)
            entry.now = not entry.minimum and (entry.stage ~= nil or reading:open(id))
            row.started = row.started or entry.stage ~= nil
            row.steps[#row.steps + 1], plan.known[id] = entry, true
        end
        row.started = row.started or row.done > 0
        row.order, row.seen, row.finished = nil, nil, nil
    end
    table.sort(plan.groups, function(a, b)
        if a.started ~= b.started then
            return a.started == true
        elseif #a.steps ~= #b.steps then
            return #a.steps < #b.steps
        end
        return a.goals[1].id < b.goals[1].id
    end)
end

--- The plan of a dungeon: `groups` ({ goals, steps, done }) are the prequests
--- and what they unlock, `pickup` the quests to take before going, `inside`
--- those in the journal, `found` those given inside, `deliver` the finished
--- ones, `later` those that wait
--- for a level or for another quest of the same dungeon.
function Plan.build(platform, key, who)
    local plan = empty()
    local draft = setmetatable(
        { reading = newReading(platform, who, key), plan = plan, names = {}, offered = {} },
        Draft
    )
    for _, way in ipairs(draft:readGoals()) do
        draft:place(way.id, way.path)
    end
    draft:closeGroups()
    table.sort(plan.pickup, byPlace)
    table.sort(plan.found, byPlace)
    table.sort(plan.later, function(a, b)
        if (a.minimum or 0) ~= (b.minimum or 0) then
            return (a.minimum or 0) < (b.minimum or 0)
        end
        return a.id < b.id
    end)
    return count(plan)
end

--- The offers of a dungeon ({ id, chain?, ... }) that its plan shows too: of
--- the quests with one name one counts, and a prequest must lead somewhere.
function Plan.offers(plan, offers)
    if not plan then
        return offers
    end
    local ids, names, kept = {}, {}, {}
    local function show(entries)
        for _, entry in ipairs(entries) do
            ids[entry.id], names[facts(entry.id).name] = true, true
        end
    end
    for _, field in ipairs({ "pickup", "inside", "found", "deliver", "later" }) do
        show(plan[field])
    end
    for _, job in ipairs(plan.groups) do
        show(job.steps)
        show(job.goals)
    end
    for _, offer in ipairs(offers) do
        local quest = facts(offer.id)
        if not quest or ids[offer.id] or not (offer.chain or names[quest.name]) then
            kept[#kept + 1] = offer
        end
    end
    return kept
end

--- One quest with the prequests still to finish (`before`, first to last), or
--- nil for a quest the catalogue does not know. A finished one has the stage
--- "done".
function Plan.quest(platform, key, who, id)
    if not facts(id) then
        return nil
    end
    local reading = newReading(platform, who, key)
    local entry = reading:entry(id)
    entry.dungeons = facts(id).dungeons
    entry.inside, entry.before = facts(id).within ~= nil, {}
    for _, step in ipairs(not entry.stage and reading:path(id) or {}) do
        local before = reading:entry(step)
        before.now = not before.minimum and (before.stage ~= nil or reading:open(step))
        table.insert(entry.before, before)
    end
    return entry
end

--- The quests done in a dungeon that the character could accept now, by ID:
--- not in the journal, not finished, prerequisites done. None with a journal
--- that is full.
function Plan.takeable(platform, key, who)
    local log, list = platform.api.C_QuestLog or {}, {}
    local held = platform:read(function()
        return (select(2, log.GetNumQuestLogEntries()))
    end)
    local room = platform:read(log.GetMaxNumQuestsCanAccept)
    if type(held) == "number" and type(room) == "number" and room > 0 and held >= room then
        return list
    end
    local reading = newReading(platform, who, key)
    for _, quests in ipairs({ Data.quests, Data.steps }) do
        for id, quest in pairs(quests) do
            if
                addon.DungeonShare.belongs(key, id)
                and reading:possible(id)
                and quest.minimum <= who.level
                and not reading:stage(id)
                and reading:open(id)
                and addon.QuestNeeds.met(platform, id)
            then
                list[#list + 1] = id
            end
        end
    end
    table.sort(list)
    return list
end

--- The plan with the journal quests and the offers that only the client knows,
--- as Activities lists them. Without a plan, those rows make one.
function Plan.with(plan, row)
    local result = empty()
    for _, field in ipairs({ "groups", "pickup", "inside", "found", "deliver", "later" }) do
        for _, entry in ipairs(plan and plan[field] or {}) do
            table.insert(result[field], entry)
        end
    end
    local known = plan and plan.known or {}
    local function missing(id)
        return not known[id] and not (plan and facts(id))
    end
    for _, field in ipairs({ "deliver", "inside" }) do
        local source = field == "deliver" and row.turnIn or row.quests
        for _, entry in ipairs(source or {}) do
            if missing(entry.id) then
                table.insert(result[field], {
                    id = entry.id,
                    name = entry.name,
                    stage = field == "deliver" and "ready" or "active",
                    objectives = entry.objectives,
                    xp = entry.xp,
                })
            end
            for index, own in ipairs(result[field]) do
                if own.id == entry.id and entry.xp and not own.xp then
                    local copy = {}
                    for key, value in pairs(own) do
                        copy[key] = value
                    end
                    copy.xp, result[field][index] = entry.xp, copy
                end
            end
        end
    end
    for _, entry in ipairs(row.preparation or {}) do
        if missing(entry.id) then
            local offer = {
                id = entry.id,
                name = entry.name,
                stage = not entry.source and entry.objectives and "active" or nil,
                objectives = entry.objectives,
                start = { map = entry.map, npc = entry.npc },
                map = entry.map,
                npc = entry.npc,
                now = true,
            }
            if entry.chain then
                table.insert(result.groups, { goals = {}, steps = { offer }, done = 0 })
            else
                table.insert(result.pickup, offer)
            end
        end
    end
    return count(result)
end
