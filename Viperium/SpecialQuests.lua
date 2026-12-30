local _, addon = ...
local Special = {}
addon.SpecialQuests = Special

-- What the quests of SpecialQuestData mean for the character: to do now, for
-- a later level or already obtained.

-- The first quest still to do: nil once the last one is done, false while
-- the client cannot tell. In a chain a finished quest stands for the earlier
-- ones, which another faction's route may have skipped.
local function currentStep(platform, entry)
    local log = platform.api.C_QuestLog
    if not log then
        return false
    end
    local following, done = nil, {}
    for index, step in ipairs(entry.steps) do
        for _, id in ipairs({ step[1], step[7] }) do
            local finished = platform:read(log.IsQuestFlaggedCompleted, id)
            if type(finished) ~= "boolean" then
                return false
            end
            done[index] = done[index] or finished
            local stage = not finished and addon.Navigation.questStage(platform, id)
            -- One to hand in comes before one still in progress.
            if stage and (not following or stage == "ready" and following.stage ~= "ready") then
                following = { index = index, id = id, active = true, stage = stage, done = done }
            end
        end
    end
    local count = #entry.steps
    if done[count] then
        return nil
    elseif following then
        return following
    end
    local first = 1
    for index = 1, count do
        if done[index] and (not entry.free or index == first) then
            first = index + 1
        end
    end
    return { index = first, id = entry.steps[first][1], done = done }
end

--- Whether the character has the item: in the bags, in the bank or, for a
--- toy, already learned.
function Special.owned(platform, entry)
    local api = platform.api
    local count = platform:read(api.C_Item and api.C_Item.GetItemCount or api.GetItemCount, entry.item, true)
    if addon.isInteger(count, 1, 1000000) then
        return true
    end
    return entry.kind == "toy" and platform:read(api.PlayerHasToy, entry.item) == true
end

--- The items the state of a row depends on, with their pieces.
function Special.items()
    local ids = {}
    for _, entry in ipairs(addon.SpecialQuestData) do
        ids[#ids + 1] = entry.item
        ids[#ids + 1] = entry.pieces and entry.pieces.item or nil
    end
    return ids
end

-- How many of its pieces the character has, when the quests are finished and
-- the reward is still to be put together. Nil when there is nothing to join.
-- A client that cannot tell about toys counts only when pieces are at hand.
local function gathered(platform, entry)
    local pieces = entry.pieces
    if not pieces then
        return nil
    end
    local api = platform.api
    local held = platform:read(api.C_Item and api.C_Item.GetItemCount or api.GetItemCount, pieces.item, true)
    if addon.isInteger(held, 1, 1000000) then
        return held
    end
    return platform:read(api.PlayerHasToy, entry.item) == false and 0 or nil
end

-- The journal shows the real rewards of the last quest: when they do not
-- include the item or its pieces, the catalogue is wrong and the row goes away.
local function contradicted(platform, entry, step)
    if not step.active or step.index ~= #entry.steps then
        return false
    end
    if platform:read(platform.api.HaveQuestRewardData, step.id) == false then
        return false
    end
    local expected = entry.pieces and entry.pieces.item or entry.item
    local seen = false
    for _, kind in ipairs({ "reward", "choice" }) do
        for _, item in ipairs(addon.ActivityReader.rewards(platform, step.id, kind)) do
            if item == expected then
                return false
            end
            seen = true
        end
    end
    return seen
end

local function better(a, b)
    if a.active ~= b.active then
        return a.active
    elseif a.suited ~= b.suited then
        return a.suited
    elseif a.priority ~= b.priority then
        return a.priority > b.priority
    elseif a.special.level ~= b.special.level then
        return a.special.level < b.special.level
    end
    return a.special.key < b.special.key
end

local states = { now = 1, later = 2, done = 3 }

local function ordered(a, b)
    if a.state ~= b.state then
        return states[a.state] < states[b.state]
    elseif a.state == "now" then
        return better(a, b)
    elseif a.special.minimum ~= b.special.minimum then
        return a.special.minimum < b.special.minimum
    end
    return a.special.key < b.special.key
end

-- Where the current step leads: to its starter, to the objective or to who
-- takes it back.
local function locate(platform, row, step)
    local quest = row.special.steps[step.index]
    local start = { map = quest[3], x = quest[4], y = quest[5], npc = quest[6] }
    local place, stage = addon.Navigation.questPlace(platform, step.id, start, start)
    place = place or {}
    row.id, row.step = step.id, step.index
    row.active, row.ready = stage ~= nil, stage == "ready" or nil
    row.source = not stage and "special" or nil
    row.map, row.x, row.y, row.npc = place.map, place.x, place.y, place.npc
    row.finished = row.special.free and step.done or nil
end

--- Brings a row up to date with the journal: a quest may have been taken or
--- finished since the list was read. The rows of a rehearsal stay as they are.
function Special.update(platform, row)
    local step = row.state == "now" and not row.invented and currentStep(platform, row.special)
    if step then
        if step.id ~= row.id then
            local quest = row.special.steps[step.index]
            row.name = addon.NameCatalog.questName(platform, step.id)
                or addon.GameNames.quest(step.id, quest[2])
        end
        locate(platform, row, step)
    end
end

-- The row of one reward, or nil when it says nothing to this character: a
-- bag already carried or no bigger, a level gone by, a catalogue error.
-- `smallest()` returns the size of the smallest bag worn.
local function reward(platform, entry, level, smallest, title)
    local step
    local owned = Special.owned(platform, entry)
    if not owned then
        step = currentStep(platform, entry)
        if
            step == false
            or step and (level > (entry.maximum or 60) or contradicted(platform, entry, step))
        then
            return nil
        end
    end
    local held = not owned and not step and gathered(platform, entry)
    if held then
        return {
            kind = "quest",
            goal = "extra",
            state = "now",
            suited = true,
            active = false,
            priority = 10,
            special = entry,
            step = #entry.steps + 1,
            held = held,
        }
    elseif not step and not owned and entry.choice then
        return nil
    elseif not step then
        return entry.kind ~= "bag" and { state = "done", special = entry, step = #entry.steps + 1 } or nil
    end
    local worn = entry.slots and smallest()
    local gain = worn and entry.slots > worn and entry.slots - worn or nil
    if entry.slots and not gain and not entry.always then
        return nil
    end
    local now = level >= entry.minimum
    local quest = entry.steps[step.index]
    -- Bags first by what they add, then the sought-after rewards.
    local priority = gain and 20 + gain or entry.first and 24 or entry.kind == "tool" and 14 or 10
    local row = {
        kind = "quest",
        name = now and title(step.id) or addon.GameNames.quest(step.id, quest[2]),
        goal = "extra",
        state = now and "now" or "later",
        suited = level >= entry.level,
        priority = priority - (entry.group and 3 or 0),
        special = entry,
        worn = gain and worn or nil,
    }
    locate(platform, row, step)
    return row
end

--- The row of the largest bag a quest gives the player now, when it is larger than
--- the smallest one worn.
function Special.bag(core)
    local platform, member = core.platform, core.roster.members[core.character]
    local level = member and member.level
    if not level or platform:read(platform.api.UnitFactionGroup, "player") ~= "Horde" then
        return nil
    end
    local best
    local function smallest()
        return addon.BagUpgrade.smallest(platform)
    end
    for _, entry in ipairs(addon.SpecialQuestData) do
        local open = entry.kind == "bag" and (not entry.races or addon.contains(entry.races, member.raceID))
        if open and (not best or entry.slots > best.special.slots) then
            local row = reward(platform, entry, level, smallest, function() end)
            if row and row.state == "now" and row.suited and row.worn then
                best = row
            end
        end
    end
    return best
end

--- What the collection holds for a character: every reward with its state
--- (now, later, done), the quests to propose now, best first, and whether
--- they depend on the bags worn. `title` returns the client's name of a
--- quest, or nil.
function Special.list(platform, member, level, faction, title)
    local rows, offers = {}, {}
    if faction ~= "Horde" then
        return rows, offers, false
    end
    local size, comparesBags
    local function smallest()
        if not comparesBags then
            comparesBags, size = true, addon.BagUpgrade.smallest(platform)
        end
        return size
    end
    for _, entry in ipairs(addon.SpecialQuestData) do
        if not entry.races or addon.contains(entry.races, member.raceID) then
            rows[#rows + 1] = reward(platform, entry, level, smallest, title)
        end
    end
    table.sort(rows, ordered)
    -- One quest can lead to two rewards (the toolbox is on the way to the
    -- sleeping bag): it is proposed once. Pieces to join are no quest.
    local proposed = {}
    for _, row in ipairs(rows) do
        if row.state == "now" and row.id and not proposed[row.id] then
            proposed[row.id] = true
            offers[#offers + 1] = row
        end
    end
    return rows, offers, comparesBags == true
end
