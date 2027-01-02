local _, addon = ...
-- The class quests of Guida di classe › Missioni: one file per class
-- (ViperiumDB/ClassGuideQuests<Class>.lua) holds the texts, this one the rules.
--
-- ClassGuideContent.addQuests(classID, { names = { [spell] = "English name" }, chains = { chain, ... } })
--
-- A chain is one goal, from the first quest to the reward:
--   id       short key, unique in the class
--   name     what the player gets, in Italian ("Posizione di difesa")
--   level    from which level it can be started
--   about    one or two sentences: what it is for and whether to do it
--   group    "alone", "help" (hard alone), "dungeon" (needs a party) or
--            "solo" (it has to be done outside a party)
--   icon     { spell = id } or { item = id }: the picture of the list
--   races    race IDs; without it every race of the class has the chain
--   rewards  { { spell = id, "why" } or { item = id, "why", choice = true } };
--            or { icon = { item = id }, name = "Ravenholdt Manor", "why" } for what
--            is neither (a place, a reputation);
--            `races` when only some races receive it. Without `choice` it is
--            always given, as the three of Sunken Temple on Forever
--   bring    { { item = id, count = 10, "where to get it" } }: what is worth
--            having before leaving, with its words on the page. Optional
--   tips     { "sentence" }: mistakes to avoid. Optional
--   steps    the quests in order, or
--   paths    { { races = { 5 }, steps = {...} }, ... } when the races start
--            from different quests. When the same race can choose between two
--            ways, both paths list it and each has a `name` ("Succube")
--
-- A step is one quest:
--   { quest, "English name", "What to do, in Italian.", ... }
--   quest    its ID, or a list of IDs that lead to the same place (letters of
--            different trainers): any of them counts. {} for a step that is no
--            quest: `get` is then the item to have, in the bags or in the bank,
--            and the name is in Italian (ClassGuideContent.book)
--   parts    { "sentence", ... }: what to do inside this one quest, in order,
--            when it has several moments. Start with "Facoltativo:" the ones
--            that can be skipped. A part with one of the three answers below
--            is { "sentence", first = , where = , sign = }
--   first    what must be done, worn or active before
--   where    whether it works anywhere or only in one spot
--   sign     how the player sees that it worked, after "Riuscito se"
--            Each is one short sentence, only where the player could wonder
--   items    { { itemID, count } }: what the quest asks for
--   spells   { spellID }: abilities to use here
--   pins     { { map, x, y, "Name, what is there" } }: places the quest itself
--            does not know (a chest, a cave entrance). Who gives and takes the
--            quest and where it is done come from QuestPlaceData, and the
--            enemies, objects and towns named in the sentences from
--            ClassQuestPlaceData; a pin with the same name comes first
--   warn     one sentence on what goes wrong here
--   lost     one sentence on how to get back an item of the quest
--   level    when it is higher than the chain's
--   group    as above, when only this step needs it
--   dungeon  key of DungeonData, when it is done inside
--   boss     creature ID of DungeonData.bossPortraits: its face is shown
--   after    { 3, 5 }: the steps to finish first, when it is not the one
--            just above ({} for none)
local Quests = {}
addon.ClassGuideQuests = Quests

local classes = addon.ClassGuideContent.quests
-- The quests of the texts by their title.
local titles = {}
for _, class in pairs(classes) do
    for _, chain in ipairs(class.chains) do
        for _, path in ipairs(chain.paths or { chain }) do
            for _, step in ipairs(path.steps) do
                titles[step[2]] = type(step[1]) == "table" and step[1][1] or step[1]
            end
        end
    end
end

--- A text of a step as the page shows it. ClassGuideQuestPlaces finds the places
--- by their English name, so the steps keep the original.
function Quests.shown(text)
    return addon.GameNames.prose(text, titles)
end

-- With QuestIT, the names in the other texts as it calls them.
for _, class in pairs(classes) do
    addon.GameNames.translate(class.chains, { steps = true }, titles)
end
Quests.groups = { alone = true, help = true, dungeon = true, solo = true }

-- What the player asks at a step, in the order of the page.
Quests.answers = { "first", "where", "sign" }

--- The parts of a step as { "sentence", first, where, sign }.
function Quests.parts(step)
    local rows = {}
    for index, part in ipairs(step.parts or {}) do
        rows[index] = type(part) == "table" and part or { part }
    end
    return rows
end

function Quests.get(classID)
    return classes[classID]
end

local function allows(races, race)
    if not races or not race then
        return true
    end
    for _, id in ipairs(races) do
        if id == race then
            return true
        end
    end
    return false
end

--- The ways a race has through a chain: { name, steps }. None when the race
--- does not have the chain.
function Quests.paths(chain, race)
    if not allows(chain.races, race) then
        return {}
    end
    if chain.steps then
        return { chain }
    end
    local rows = {}
    for _, path in ipairs(chain.paths) do
        rows[#rows + 1] = allows(path.races, race) and path or nil
    end
    return rows
end

--- The rewards of a chain for a race.
function Quests.rewards(chain, race)
    local rows = {}
    for _, reward in ipairs(chain.rewards) do
        rows[#rows + 1] = allows(reward.races, race) and reward or nil
    end
    return rows
end

--- The chains a race has, in level order: { chain, paths }.
function Quests.list(classID, race)
    local rows = {}
    for place, chain in ipairs(classes[classID] and classes[classID].chains or {}) do
        local paths = Quests.paths(chain, race)
        if #paths > 0 then
            rows[#rows + 1] = { chain = chain, paths = paths, place = place }
        end
    end
    table.sort(rows, function(a, b)
        if a.chain.level ~= b.chain.level then
            return a.chain.level < b.chain.level
        end
        return a.place < b.place
    end)
    return rows
end

--- The quest IDs of a step; none when it is an item to get.
function Quests.ids(step)
    return type(step[1]) == "table" and step[1] or { step[1] }
end

--- The steps to finish before this one.
function Quests.before(steps, index)
    return steps[index].after or index > 1 and { index - 1 } or {}
end

--- The chain with a quest, for a race: its row of Quests.list, the number of
--- the path and of the step.
function Quests.find(classID, race, quest)
    for _, row in ipairs(Quests.list(classID, race)) do
        for number, path in ipairs(row.paths) do
            for index, step in ipairs(path.steps) do
                for _, id in ipairs(Quests.ids(step)) do
                    if id == quest then
                        return row, number, index
                    end
                end
            end
        end
    end
end

-- "done", "ready", "active" or nil, and the quest of the step it is about.
local function stage(platform, step)
    local log, ids = platform.api.C_QuestLog, Quests.ids(step)
    if step.get then
        local items = platform.api.C_Item
        local count = platform:read(items and items.GetItemCount or platform.api.GetItemCount, step.get, true)
        return addon.isInteger(count, 1, 1000000) and "done" or nil
    end
    for _, id in ipairs(ids) do
        if log and platform:read(log.IsQuestFlaggedCompleted, id) == true then
            return "done", id
        end
    end
    for _, id in ipairs(ids) do
        local now = addon.Navigation.questStage(platform, id)
        if now then
            return now, id
        end
    end
    return nil, ids[1]
end

--- The states of a step that leads somewhere now.
Quests.open = { offer = true, active = true, ready = true }

--- How far the player is: for each step { state, quest } (no quest when it is an
--- item to get), where the state is
--- "done", "ready" (to hand in), "active", "offer" (to take now), "level"
--- (to take, at a higher level) or "waiting". Also how many are done and the
--- first step to do now. A quest taken or finished proves the ones before.
function Quests.progress(platform, chain, steps, level)
    local rows, finished = {}, 0
    for index, step in ipairs(steps) do
        local state, quest = stage(platform, step)
        rows[index] = { state = state, quest = quest }
    end
    local function prove(index)
        for _, before in ipairs(Quests.before(steps, index)) do
            if rows[before].state ~= "done" then
                rows[before].state = "done"
                prove(before)
            end
        end
    end
    for index = #steps, 1, -1 do
        if rows[index].state then
            prove(index)
        end
    end
    local current
    for index, step in ipairs(steps) do
        local row = rows[index]
        if not row.state then
            local open = true
            for _, before in ipairs(Quests.before(steps, index)) do
                open = open and rows[before].state == "done"
            end
            row.state = not open and "waiting"
                or level < math.max(chain.level, step.level or 0) and "level"
                or "offer"
        end
        if row.state == "done" then
            finished = finished + 1
        elseif row.state ~= "waiting" and not current then
            current = index
        end
    end
    return rows, finished, current
end

--- The name and the icon of a spell, also of one no build of the guide uses.
function Quests.spell(platform, classID, id)
    local name, icon = addon.ClassGuide.spell(platform, id)
    if name == "" then
        name = addon.GameNames.spell(classes[classID].names[id] or "")
    end
    return name, icon
end
