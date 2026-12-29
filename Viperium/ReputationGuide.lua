local _, addon = ...
local Guide = {}
addon.ReputationGuide = Guide

-- The facts are in ViperiumDB/ReputationGuideData.lua.
local Data = addon.ReputationGuideData
local factions = Data.factions

-- Reactions 1-8 (Hated to Exalted) and the standing where each one starts.
local floors = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000 }
local exalted = 8
Guide.floors = floors

Guide.factions = factions

local byID = {}
for _, faction in ipairs(factions) do
    byID[faction.id] = faction
end

function Guide.faction(id)
    return byID[id]
end

local function skillRank(context, skill)
    local rank = context.skills and context.skills[skill]
    return addon.isInteger(rank, 1, 65535) and rank or nil
end

-- The version of a reward for a level: the best one the character can already
-- use, else the first one it will be able to use. Returns item ID and level.
function Guide.version(reward, level)
    local versions = reward.versions
    if not versions then
        return reward.item, reward.level
    end
    for _, version in ipairs(versions) do
        if version[1] <= level then
            return version[2], version[1]
        end
    end
    return versions[#versions][2], versions[#versions][1]
end

-- "yes" for a reward this character can use now, "later" when only the level
-- or the profession rank is missing, "no" for another class or profession.
function Guide.usable(reward, context)
    if context.fits and not context.fits(reward) then
        return "no"
    end
    if reward.skill then
        local rank = skillRank(context, reward.skill)
        if not rank then
            return "no"
        elseif rank < (reward.need or 1) then
            return "later"
        end
    end
    local _, level = Guide.version(reward, context.level)
    return context.level >= (level or 1) and "yes" or "later"
end

-- The next reaction above the current one that unlocks something, with the
-- rewards this character can use first. Consumables are not a goal.
function Guide.nextRewards(faction, rank, context)
    local target
    local now, later = {}, {}
    for _, reward in ipairs(faction.rewards) do
        if not reward.minor and reward.rank > rank and reward.rank <= (target or exalted) then
            local use = Guide.usable(reward, context)
            if use ~= "no" then
                if reward.rank ~= target then
                    target, now, later = reward.rank, {}, {}
                end
                local rows = use == "yes" and now or later
                rows[#rows + 1] = reward
            end
        end
    end
    for _, reward in ipairs(later) do
        now[#now + 1] = reward
    end
    return target, now
end

-- The rewards by reaction, lowest first, for the character ("mine") or all;
-- consumables close the list in a section without a rank. Returns the
-- sections and how many rewards they hold.
function Guide.rewardSections(faction, context, mine)
    local sections, minor, total = {}, { rows = {} }, 0
    for _, reward in ipairs(faction.rewards) do
        local use = Guide.usable(reward, context)
        if not mine or use ~= "no" then
            local section = reward.minor and minor or sections[#sections]
            if not reward.minor and (not section or section.rank ~= reward.rank) then
                section = { rank = reward.rank, rows = {} }
                sections[#sections + 1] = section
            end
            local item, level = Guide.version(reward, context.level)
            section.rows[#section.rows + 1] = { reward = reward, item = item, level = level, use = use }
            total = total + 1
        end
    end
    if #minor.rows > 0 then
        sections[#sections + 1] = minor
    end
    return sections, total
end

-- The quests of the complete guide the character can take alone now: open
-- while there are any, done once every one the client knows is completed.
-- A step can name other reputations whose quests give it a `share` of theirs.
-- Returns the state and the points of those open, nil without any.
local function questsState(faction, step, rank, context)
    local solo, points, left = 0, 0, 0
    for _, id in ipairs(type(step.quests) == "table" and step.quests or { faction.id }) do
        local totals = addon.ReputationJourney.totals(id, rank, context)
        solo, points = solo + totals.solo, points + totals.soloPoints
        left = left + totals.count - totals.done
    end
    local state = solo > 0 and "open" or left == 0 and "done" or "locked"
    return state, points > 0 and math.floor(points * (step.share or 1)) or nil
end

local function stepState(step, rank, context)
    if step.quest and context.completed and context.completed(step.quest) then
        return "done"
    elseif step.upTo and rank >= step.upTo then
        return "done"
    elseif context.level < (step.level or 1) or rank < (step.from or 1) then
        return "locked"
    end
    return "open"
end

-- Reads one faction for a character. `standing` is a ReputationReader row or
-- nil when the client gives none; a missing row counts as a new reputation,
-- and `known` says so. context = { level, skills = { [id] = rank },
-- completed = function(questID) }.
function Guide.status(faction, standing, context)
    local known = standing ~= nil
    local start = standing or faction.initial or { rank = 4, standing = 0 }
    local rank, value = start.rank, start.standing
    local result = {
        faction = faction,
        known = known,
        rank = rank,
        standing = value,
        complete = rank >= exalted,
        steps = {},
    }
    local target, rewards = Guide.nextRewards(faction, rank, context)
    result.target, result.rewards = target, rewards
    if rank < exalted then
        local low, high = floors[rank], floors[rank + 1]
        result.progress = math.max(0, math.min(1, (value - low) / (high - low)))
        result.current, result.size = math.max(0, value - low), high - low
    end
    local goal = target or math.min(exalted, rank + 1)
    result.missing = math.max(0, floors[goal] - value)
    for index, step in ipairs(faction.steps) do
        local state = stepState(step, rank, context)
        local row = { index = index, step = step, state = state, gain = step.gain }
        if step.quests and state == "open" then
            row.state, row.gain = questsState(faction, step, rank, context)
            state = row.state
        end
        -- Completions left to the next goal, or to where the source stops.
        -- One-time steps have no count.
        if state == "open" and step.gain and not step.quest and not step.once then
            local ends = math.min(floors[goal], step.upTo and floors[step.upTo] or floors[goal])
            row.count = math.max(0, math.ceil((ends - value) / step.gain))
        end
        result.steps[index] = row
        if state == "open" and not result.step then
            -- A one-time step without a quest ID cannot be checked: once the
            -- standing shows more than it gives, move on to the next.
            if not (step.once and value >= step.gain) then
                result.step = row
            end
        end
    end
    return result
end

--- The points earned with a faction since the standing it starts from: below
--- zero when some were lost, zero when the client does not know it.
function Guide.earned(status)
    local initial = status.faction.initial
    return status.known and status.standing - (initial and initial.standing or 0) or 0
end

-- How useful a reputation is now; nil when there is nothing to do or to win.
function Guide.score(status, context)
    local faction, level = status.faction, context.level
    if status.complete or not status.step or not status.target or level < faction.low then
        return nil
    end
    if faction.started and Guide.earned(status) <= 0 then
        return nil
    end
    local score = 50
    if faction.high and level > faction.high then
        score = score - 30 -- outgrown: last resort
    end
    local usable, recipe = 0, false
    for _, reward in ipairs(status.rewards) do
        if Guide.usable(reward, context) == "yes" then
            usable = usable + 1
            recipe = recipe or reward.skill ~= nil
        end
    end
    score = score + (usable > 0 and 12 or 0) + (recipe and 10 or 0)
    -- Close goals first: up to 20 points for the last stretch.
    score = score + 20 * (1 - math.min(1, status.missing / 12000))
    -- A reputation opened by the latest levels is news.
    if level - faction.low <= 5 then
        score = score + 6
    end
    return faction.pvp and score - 15 or score
end

--- Every faction, the useful ones first: rows of Guide.status with `score`
--- (nil when it is not a suggestion) and `state` now, later or complete.
function Guide.plan(standings, context)
    local rows = {}
    for index, faction in ipairs(factions) do
        local status = Guide.status(faction, standings[faction.id], context)
        status.score = Guide.score(status, context)
        status.state = status.complete and "complete" or status.score and "now" or "later"
        status.position = index
        rows[#rows + 1] = status
    end
    local order = { now = 1, later = 2, complete = 3 }
    table.sort(rows, function(a, b)
        if a.state ~= b.state then
            return order[a.state] < order[b.state]
        elseif a.score ~= b.score then
            return a.score > b.score
        elseif a.faction.low ~= b.faction.low then
            return a.faction.low < b.faction.low
        end
        return a.position < b.position
    end)
    return rows
end

-- A reward worth comparing with what the character wears.
local function wearable(status, reward, context)
    return context.level >= status.faction.low
        and not reward.skill
        and not reward.minor
        and Guide.usable(reward, context) == "yes"
end

--- The item IDs to compare with the character's equipment.
function Guide.candidates(rows, context)
    local items, seen = {}, {}
    for _, status in ipairs(rows) do
        for _, reward in ipairs(status.faction.rewards) do
            local item = Guide.version(reward, context.level)
            if not seen[item] and wearable(status, reward, context) then
                seen[item] = true
                items[#items + 1] = item
            end
        end
    end
    return items
end

--- The rewards that improve the character's equipment, one for each
--- reputation: what can be taken now first, then the closest standing.
--- `gains` = { [item] = { name, delta, … } } from the comparison. Rows are
--- { status, reward, item, gain, unlocked, missing }.
function Guide.upgrades(rows, context, gains)
    local result = {}
    for _, status in ipairs(rows) do
        local faction, best = status.faction, nil
        local open = status.step and not (faction.started and Guide.earned(status) <= 0)
        for _, reward in ipairs(faction.rewards) do
            local item = Guide.version(reward, context.level)
            local gain = gains[item]
            local unlocked = status.rank >= reward.rank
            if gain and (unlocked or open) and wearable(status, reward, context) then
                local rank = unlocked and 0 or reward.rank
                if not best or rank < best.rank or (rank == best.rank and gain.delta > best.gain.delta) then
                    best = {
                        status = status,
                        reward = reward,
                        item = item,
                        gain = gain,
                        rank = rank,
                        unlocked = unlocked,
                        missing = unlocked and 0 or math.max(0, floors[reward.rank] - status.standing),
                    }
                end
            end
        end
        result[#result + 1] = best
    end
    table.sort(result, function(a, b)
        if a.unlocked ~= b.unlocked then
            return a.unlocked
        elseif (a.status.faction.pvp == true) ~= (b.status.faction.pvp == true) then
            return b.status.faction.pvp == true
        elseif a.missing ~= b.missing then
            return a.missing < b.missing
        elseif a.gain.delta ~= b.gain.delta then
            return a.gain.delta > b.gain.delta
        end
        return a.item < b.item
    end)
    return result
end

-- Whether the character's class can use an item. Armor and weapon types
-- answer for most; a trinket names its classes only in the tooltip, kept once
-- the client has loaded it.
local allowed = {}
local function classAllows(platform, item, className)
    local key = className .. ":" .. item
    if allowed[key] == nil then
        local prefix = tostring(platform.api.ITEM_CLASSES_ALLOWED or ""):match("^(.-)%%s")
        local lines = Guide.tooltip(platform, item)
        if not lines or #lines < 2 or not prefix or prefix == "" then
            return true
        end
        allowed[key] = true
        for _, line in ipairs(lines) do
            if line.left:sub(1, #prefix) == prefix then
                local names = ", " .. line.left:sub(#prefix + 1) .. ","
                allowed[key] = names:find(", " .. className .. ",", 1, true) ~= nil
            end
        end
    end
    return allowed[key]
end

--- The client's own tooltip of an item as { left, right, color } lines, or
--- nil while it is not loaded.
function Guide.tooltip(platform, item)
    local reader = platform.api.C_TooltipInfo
    local data = reader and platform:read(reader.GetHyperlink, "item:" .. item)
    local lines = type(data) == "table" and platform:plain(data.lines)
    if type(lines) ~= "table" then
        return nil
    end
    local result = {}
    for index = 1, math.min(#lines, 60) do
        local line = platform:plain(lines[index])
        local left = type(line) == "table" and platform:plain(line.leftText)
        if type(left) == "string" then
            local right, color = platform:plain(line.rightText), platform:plain(line.leftColor)
            result[#result + 1] = {
                left = left,
                right = type(right) == "string" and right ~= "" and right or nil,
                color = type(color) == "table" and color or nil,
            }
        end
    end
    return result
end

-- The builds of the character, as the suggestions of equipment value them.
local function builds(service, member)
    local loadout = service and service:loadoutBoth(member)
    local second = loadout and loadout.second and loadout.second.loadout
    local contexts = { loadout and loadout.context }
    contexts[#contexts + 1] = second and second.context
    return contexts
end

-- Asks the roster at each call: the read is kept for a while and may precede
-- the first roster.
local function fitsClass(core)
    local platform = core.platform
    local contexts, revision
    -- What the class wears, and the lighter armor that Equipaggiamento may
    -- suggest to one of the builds: Home and this page give the same answer.
    local function suits(facts, member, level)
        if addon.DungeonLootModel.forClass(facts, member.classID, level) then
            return true
        end
        local service = core.upgrades
        if not contexts or revision ~= (service and service.personalRevision) then
            contexts, revision = builds(service, member), service and service.personalRevision
        end
        for _, context in ipairs(contexts) do
            if addon.UpgradeSuggestions.wearable(facts, context, member.classID, level) then
                return true
            end
        end
        return false
    end
    return function(reward)
        local roster = core.roster
        local member = roster and roster.members and roster.members[core.character]
        if reward.skill or not (member and member.classID) then
            return true
        end
        local level = addon.isInteger(member.level, 1, 65535) and member.level or 1
        local item = Guide.version(reward, level)
        local facts = addon.DungeonCatalogue.itemFacts(platform, item)
        if not suits(facts, member, level) then
            return false
        elseif not facts or facts.invType ~= "INVTYPE_TRINKET" then
            return true
        end
        local className = platform:read(platform.api.UnitClass, "player")
        return type(className) ~= "string" or classAllows(platform, item, className)
    end
end

--- Reads the player's standings, level, professions and quests.
-- Session cache of the last read: 19 factions, the professions and the plan
-- are read again only after a reputation, skill, quest or level event
-- (`Guide.invalidate`), for another character, or after a minute.
local lastRead
local readLife = 60

function Guide.invalidate()
    lastRead = nil
end

function Guide.read(core)
    local clock = core.platform:time()
    local cached = lastRead
    if
        cached
        and cached.core == core
        and cached.character == core.character
        and type(clock) == "number"
        and clock >= cached.at
        and clock < cached.at + readLife
    then
        return cached.rows, cached.context
    end
    local rows, context = Guide.readNow(core)
    lastRead = rows
            and type(clock) == "number"
            and { core = core, character = core.character, at = clock, rows = rows, context = context }
        or nil
    return rows, context
end

function Guide.readNow(core)
    local platform = core.platform
    local api = platform.api
    local level = platform:read(api.UnitLevel, "player")
    if not addon.isInteger(level, 1, 65535) then
        return nil
    end
    local at = platform:serverTime()
    local standings = {}
    for _, faction in ipairs(factions) do
        standings[faction.id] = addon.ReputationReader.faction(platform, faction.id, at)
    end
    local skills = {}
    local professions = addon.ProfileReader.professions(platform, 0)
    for _, row in ipairs(professions and professions.values or {}) do
        skills[row.id] = row.rank
    end
    local log = api.C_QuestLog
    local context = {
        level = level,
        skills = skills,
        fits = fitsClass(core),
        completed = function(id)
            return log ~= nil and platform:read(log.IsQuestFlaggedCompleted, id) == true
        end,
    }
    return Guide.plan(standings, context), context
end
