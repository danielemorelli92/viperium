local _, addon = ...
-- What there is to do at a stop, one thing at a time: kill so many, collect so
-- many and from whom, find, go, and for which quest. It joins the tasks of a
-- round with QuestDetails and with what the journal counts.
local Details, Stops = addon.QuestDetails, addon.QuestTourStops
local Deeds = {}
addon.QuestTourDeeds = Deeds

local ACTS = { monster = "kill", item = "collect", object = "find", event = "go" }

-- Who makes something, by its English name: read once from the trainers.
local crafts
--- The profession that makes an item, or nil.
function Deeds.craft(name)
    if not crafts then
        crafts = {}
        for skill, rows in pairs(addon.TrainerRecipes or {}) do
            for _, row in ipairs(rows) do
                crafts[row[6]] = skill
            end
        end
    end
    return name and crafts[name] or nil
end

local function nameOf(platform, part, mission)
    if part.kind == "monster" then
        return addon.GameNames.npc(part.from.name, true)
    elseif part.kind == "item" then
        return addon.GameNames.item(addon.NameCatalog.itemName(platform, part.item) or part.name)
    end
    return part.name or mission.name
end

--- How to have an item, in a line; nil when its name says enough.
function Deeds.how(part)
    local words = addon.L.tours.how
    if part.from and part.kind == "item" then
        local name, chance = addon.GameNames.npc(part.from.name, true), part.chance
        if not chance then
            return words.kill:format(name)
        elseif chance >= 80 then
            return words.always:format(name)
        end
        return words.often:format(name, math.max(2, math.floor(100 / chance + 0.5)))
    elseif part.lies then
        return part.lies == part.name and words.lies or words.take:format(part.lies)
    elseif part.sold then
        return words.sold
    end
    local skill = part.goods and Deeds.craft(part.name)
    return skill and words.craft:format(addon.L.professionNames[skill] or "") or nil
end

local function make(platform, mission, row)
    local part, objective = row.part, row.objective
    local from = part.from or {}
    return {
        act = part.talk and "talk" or ACTS[part.kind],
        quest = mission.id,
        mission = mission,
        name = nameOf(platform, part, mission),
        npc = from.npc,
        -- How strong a friend is says nothing.
        level = not part.talk and from.level or nil,
        elite = not part.talk and from.elite or nil,
        item = part.item,
        leaves = part.leaves,
        spot = from.npc and "d" .. from.npc or part.object and "o" .. part.object or nil,
        have = objective and objective.have,
        need = objective and objective.need,
        how = part.kind == "event" and objective and objective.text or Deeds.how(part),
    }
end

-- What is still open of a quest: all of it, or what one of its tasks stands for.
local function open(platform, mission, index)
    local objectives = addon.ActivityReader.objectives(platform, mission.id)
    local deeds = {}
    for _, row in ipairs(Details.asked(mission.id, objectives, index)) do
        if not (row.objective and row.objective.done) then
            deeds[#deeds + 1] = make(platform, mission, row)
        end
    end
    return deeds
end

--- What a quest asks for, one thing at a time, before it is in the journal.
function Deeds.asked(platform, id)
    return open(platform, { id = id })
end

-- A task whose quest the data does not tell.
local function plain(task)
    local objective = task.objective
    return {
        act = ACTS[task.asks] or "go",
        quest = task.quest,
        mission = task.mission,
        name = task.target and addon.GameNames.npc(task.target, true) or task.mission.name,
        have = objective and objective.have,
        need = objective and objective.need,
        how = not task.target and objective and objective.text or nil,
    }
end

local function key(deed)
    return ("%d:%s:%s"):format(deed.quest, deed.act, deed.name or "")
end

--- What there is to do at a stop of the field: { now = { deeds of the stop }, same =
--- { what the creature of the first one leaves for other quests }, later = { what
--- the quests of the stop still ask for elsewhere } }.
function Deeds.at(platform, round, stop)
    local result, seen = { now = {}, same = {}, later = {} }, {}
    local quests, listed = {}, {}
    local function add(list, deed)
        if not seen[key(deed)] then
            seen[key(deed)] = true
            list[#list + 1] = deed
        end
    end
    for _, task in ipairs(stop.tasks) do
        if task.kind == "work" then
            local deeds = open(platform, task.mission, task.index)
            for _, deed in ipairs(deeds[1] and deeds or { plain(task) }) do
                add(result.now, deed)
            end
            if not listed[task.quest] then
                listed[task.quest], quests[#quests + 1] = true, task.mission
            end
        end
    end
    local first = result.now[1]
    local function others(missions)
        for _, mission in ipairs(missions) do
            if first and first.npc and not mission.offered then
                for _, deed in ipairs(open(platform, mission)) do
                    if
                        deed.leaves and deed.leaves[first.npc]
                        or deed.act == "kill" and deed.npc == first.npc
                    then
                        add(result.same, deed)
                    end
                end
            end
        end
    end
    others(round.row.missions or {})
    for _, mission in ipairs(quests) do
        for _, deed in ipairs(open(platform, mission)) do
            add(result.later, deed)
        end
    end
    return result
end

--- What is done meanwhile, as deeds.
function Deeds.meanwhile(platform, round)
    local result = {}
    for _, row in ipairs(round.meanwhile) do
        local deeds = open(platform, row.mission)
        result[#result + 1] = deeds[1]
            or plain({
                quest = row.mission.id,
                mission = row.mission,
                target = row.target,
                objective = row.objective,
            })
    end
    return result
end

--- "Uccidine altri 7": what to do, for the line over the name.
function Deeds.verb(deed)
    local words = addon.L.tours.acts[deed.act]
    if not deed.need or deed.need <= 1 then
        return words.plain
    end
    local left = math.max(1, deed.need - (deed.have or 0))
    return ((deed.have or 0) > 0 and words.more or words.some):format(left)
end

--- What is wanted of the enemies, { item?, text }: that they die, or what they leave.
--- Nil for what is done without killing.
function Deeds.aim(deed)
    local words = addon.L.tours.aims
    local one = (deed.need or 1) <= 1
    if deed.act == "kill" then
        return { text = one and words.killOne or words.kill }
    elseif deed.act == "collect" and deed.npc then
        return { item = deed.item, text = one and words.dropOne or words.drop }
    end
end

--- "In banca ne hai 6", when an item still to be had lies there; nil otherwise.
function Deeds.bank(core, deed)
    local banked = deed.act == "collect" and deed.item and addon.QuestTourPack.banked(core, deed.item)
    if not banked then
        return nil
    end
    local words, left = addon.L.tours.bank, (deed.need or 1) - (deed.have or 0)
    return (deed.need and banked >= left and words.enough or words.some):format(banked)
end

--- "Raccogli altre 8 Webbed Pterrordax Scale": the same in one line.
function Deeds.line(deed)
    local words, name = addon.L.tours.lines[deed.act], deed.name or ""
    if not words then
        return name
    elseif not deed.need or deed.need <= 1 then
        return words.plain:format(name)
    end
    local left = math.max(1, deed.need - (deed.have or 0))
    return ((deed.have or 0) > 0 and words.more or words.some):format(left, name)
end

Deeds.count = function(deed)
    return Stops.progress(deed)
end

--- The person of a stop where quests are taken and handed in, when it is one:
--- its number for the picture.
function Deeds.person(stop)
    local person, name
    for _, task in ipairs(stop.tasks) do
        local details = Details.read(task.quest)
        local number = task.kind == "hand" and details.taker or details.giver
        if name and task.npc ~= name then
            return nil
        end
        name, person = task.npc, person or number
    end
    return person
end

--- The stop that comes next, in a line: what to do there, or whom to see.
function Deeds.title(stop)
    for _, task in ipairs(stop.tasks) do
        if task.kind == "work" then
            local row = Details.asked(task.quest, nil, task.index)[1]
            local act = row and (row.part.talk and "talk" or ACTS[row.part.kind])
            local words = act and addon.L.tours.lines[act]
            local part = row and row.part
            local name = part
                and (part.kind == "monster" and addon.GameNames.npc(part.from.name, true) or part.name)
            return words and name and words.plain:format(name) or stop.title
        end
    end
    return stop.title
end
