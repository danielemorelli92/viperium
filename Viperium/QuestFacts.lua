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
