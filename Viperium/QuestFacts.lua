local _, addon = ...
-- What a quest is worth and whom it is done on, from QuestTourData. The data is
-- one string, and a line is read only when somebody asks for that quest.
local Facts = {}
addon.QuestFacts = Facts

local read = {}

local function parse(line)
    local level, xp, flags, targets = line:match("^(%d*);(%d*);(%a*);(.*)$")
    if not level then
        return false
    end
    local names = {}
    for name in (targets .. "/"):gmatch("([^/]*)/") do
        names[#names + 1] = name
    end
    return {
        level = tonumber(level),
        xp = tonumber(xp),
        elite = flags:find("e", 1, true) ~= nil,
        escort = flags:find("s", 1, true) ~= nil,
        spread = flags:find("w", 1, true) ~= nil,
        names = names,
    }
end

--- { level?, xp? (in full), elite (takes a group), escort, spread (done all over
--- the zone), names = whom each objective of QuestPlaces is done on, "" when
--- it is nobody } or nil.
function Facts.read(id)
    if read[id] == nil then
        local _, last = addon.QuestTourData:find("\n" .. id .. ";", 1, true)
        read[id] = last and parse(addon.QuestTourData:match("[^\n]*", last + 1)) or false
    end
    return read[id] or nil
end

--- The share of its experience a quest still gives: all of it up to five levels
--- under the character, then a fifth less for each, never under a tenth.
function Facts.share(level, quest)
    local over = quest and level - quest - 5 or 0
    return over <= 0 and 1 or math.max(0.1, 1 - over * 0.2)
end

--- What a quest gives now and the share of the whole. `level` is the one of the
--- character, `quest` the one of the quest when the client says it, `told` what
--- the client says it gives: it may or may not take the share off already.
function Facts.worth(id, level, quest, told)
    local facts = Facts.read(id)
    local share = Facts.share(level, quest or facts and facts.level)
    local full = facts and facts.xp or told
    if not full then
        return nil, share
    end
    local xp = math.floor(full * share + 0.5)
    return told and math.min(told, xp) or xp, share
end

-- The quests the addon itself sends the player to, whatever experience they give,
-- with the last level at which they serve: the keys and the accesses, the bags, the
-- tools and the toys, what opens a rank or a specialization of a profession.
local serving
local function readServing()
    local found = {}
    local function put(id, last)
        if id then
            found[id] = math.max(found[id] or 0, last or 60)
        end
    end
    for _, entry in ipairs(addon.SpecialQuestData) do
        for _, step in ipairs(entry.steps) do
            put(step[1], entry.maximum)
            put(step[7], entry.maximum)
        end
    end
    for _, route in pairs(addon.RewardKeysData.routes) do
        for _, step in ipairs(route.steps) do
            for _, id in ipairs({ step.ready or 0, step.taken or 0, unpack(step.quests or {}) }) do
                put(id)
            end
        end
    end
    for _, route in pairs(addon.RewardAccessData.routes) do
        for _, quest in ipairs(route) do
            put(quest.id)
        end
    end
    for _, route in pairs(addon.RewardDalaranData.routes) do
        for _, quest in ipairs(route.quests) do
            put(quest.id)
        end
    end
    for _, path in pairs(addon.SpecializationData.paths) do
        for _, quests in ipairs({ path, path.plans or {} }) do
            for _, quest in ipairs(quests) do
                for _, id in ipairs(quest.ids) do
                    put(id)
                end
            end
        end
    end
    for _, ranks in pairs(addon.ProfessionAdviceData.ranks) do
        for _, rank in pairs(ranks) do
            put(rank.quest)
            put(rank.lead)
        end
    end
    return found
end

--- Whether a quest serves something else than experience at a level: one of the
--- addon's own lists names it, or it is only for who has a profession.
function Facts.serves(id, level)
    serving = serving or readServing()
    local needs = addon.QuestNeedsData[id]
    return needs ~= nil and needs.skill ~= nil or serving[id] ~= nil and level <= serving[id]
end
