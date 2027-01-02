local _, addon = ...
local L, Widgets = addon.L, addon.Widgets
local Catalogue, Plan, Places = addon.DungeonCatalogue, addon.DungeonPlan, addon.QuestPlaces
-- The quests of a dungeon as their page shows them: the rows of the list and
-- the steps of one quest. The way through a quest is in DungeonQuestGuides,
-- the order and the prerequisites in DungeonPlan, the counts in the client.
local Quests = {}
addon.DungeonQuests = Quests

-- Prequests listed one by one before "and N more".
local before = 3
local maximumDrawings = 3

local function zone(platform, map)
    local name = map and addon.NameCatalog.zoneName(platform, map)
    return name and Widgets.display(name)
end

local function npcName(name)
    return name and Widgets.display(addon.GameNames.npc(name))
end

-- The entrances that stand in another zone than the one of their dungeon.
local entranceZones = {
    lowerBlackrockSpire = 1427,
    razorfenDowns = 1413,
    ruinsOfLordaeron = 1458,
    upperBlackrockSpire = 1427,
}

-- Which dungeon of a quest has its entrance in this zone, or nil.
local function dungeonAt(quest, map)
    local within = quest.within
    if within and (entranceZones[within] or addon.DungeonData.instances[within].zone) == map then
        return within
    end
    for _, key in ipairs(quest.dungeons or {}) do
        if (entranceZones[key] or addon.DungeonData.instances[key].zone) == map then
            return key
        end
    end
end

local function atEntrance(place)
    local key = ("%d %s %s"):format(place.map, tostring(place.x), tostring(place.y))
    return addon.DungeonEntrances[key] == true
end

--- Whether a point of the data stands for something inside a dungeon: the key
--- of the dungeon, true when the quest does not tell which, or nil.
function Quests.inside(id, place)
    if not (place and place.map and atEntrance(place)) then
        return nil
    end
    local quest = Catalogue.quest(id) or addon.DungeonData.steps[id]
    return quest and dungeonAt(quest, place.map) or true
end

-- A point of the data with the dungeon it stands for: who is inside has the
-- entrance as place.
local function spot(id, place)
    if not (place and place.map) then
        return nil
    end
    local quest = Catalogue.quest(id) or addon.DungeonData.steps[id]
    local inside = atEntrance(place) and quest and dungeonAt(quest, place.map)
    return { map = place.map, x = place.x, y = place.y, npc = place.npc, inside = inside or nil }
end

--- Where a quest leads now: { map, x?, y?, npc?, inside? = dungeon }, or nil.
--- Not taken to its giver, finished to who takes it back.
function Quests.place(entry)
    local place
    if entry.stage == "ready" then
        place = Places.finish(entry.id)
    elseif entry.stage == "active" then
        place = entry.map and Places.work(entry.id, entry.objectives)
    else
        place = Places.start(entry.id)
        if entry.within or entry.inside then
            place = place or { map = entry.start and entry.start.map }
        end
    end
    return spot(entry.id, place)
end

local function insideText(platform, entry, key)
    if not entry.key or key == entry.key then
        return L.dungeonQuestInside
    end
    return L.dungeonQuestInsideOf:format(Widgets.display(Catalogue.name(platform, key)))
end

local function placeText(platform, entry, place, map)
    return place and place.inside and insideText(platform, entry, place.inside) or zone(platform, map)
end

--- Who and where, for an entry of DungeonPlan: "Thrall · Orgrimmar".
function Quests.where(platform, entry)
    return addon.joined(npcName(entry.npc), placeText(platform, entry, Quests.place(entry), entry.map))
end
local placeOf = Quests.where

--- The encounter called `name` in one of the dungeons, and which one.
function Quests.boss(dungeons, name)
    for _, key in ipairs(dungeons or {}) do
        local journal = Catalogue.lootGroups(key)
        for _, group in ipairs(journal and journal.groups or {}) do
            if group.kind == "boss" and group.name == name then
                return group, key
            end
        end
    end
end

local function step(text, dungeons)
    local title, meta = text:match("^(.-)~(.*)$")
    local entry = { title = title or text, meta = meta }
    for name in text:gmatch("%*(.-)%*") do
        local group, key = Quests.boss(dungeons, name)
        if group and not entry.boss then
            entry.boss = { group = group, key = key }
        end
    end
    entry.title = entry.title:gsub("%*", "")
    entry.meta = meta and meta:gsub("%*", "") or nil
    return entry
end

local guides = {}

--- How a quest is done: { work = steps, take?, finish?, warnings, parts }, or
--- nil without a guide. A step is { title, meta?, boss? = { group, key } }.
function Quests.guide(id)
    if guides[id] == nil then
        local text, quest = addon.DungeonQuestGuides[id], Catalogue.quest(id)
        local guide = text and quest and { work = {}, warnings = {}, parts = {} } or false
        for field in guide and text:gmatch("[^|]+") or function() end do
            local mark, rest = field:sub(1, 1), field:sub(2)
            if mark == "!" then
                guide.warnings[#guide.warnings + 1] = rest
            elseif mark == "#" then
                local key, part = rest:match("^(%w+):(%d+)$")
                guide.parts[#guide.parts + 1] = { key = key, index = tonumber(part) }
            elseif mark == "+" then
                guide.take = step(rest, quest.dungeons)
            elseif mark == "=" then
                guide.finish = step(rest, quest.dungeons)
            else
                guide.work[#guide.work + 1] = step(field, quest.dungeons)
            end
        end
        guides[id] = guide
    end
    return guides[id] or nil
end

--- The drawings that help with a quest: its own, the parts of the dungeon
--- guide it names and those with the encounters of its steps; an encounter that
--- the guide does not draw is on the map of Seguimi. Each is
--- { drawing, title?, key }.
function Quests.drawings(id)
    local own = addon.DungeonQuestDrawings[id]
    if own then
        return { { drawing = own, key = Catalogue.quest(id).dungeons[1] } }
    end
    local guide, found, seen = Quests.guide(id), {}, {}
    if not guide then
        return found
    end
    local bosses = {}
    for _, list in ipairs({ guide.work, { guide.take }, { guide.finish } }) do
        for _, entry in ipairs(list) do
            if entry.boss then
                bosses[#bosses + 1] = entry.boss
            end
        end
    end
    local function focus(drawing)
        local wanted
        for _, token in ipairs(drawing.tokens) do
            for _, boss in ipairs(bosses) do
                if token[1] == boss.group.id then
                    wanted = wanted or {}
                    wanted[boss.group.id] = true
                end
            end
        end
        return wanted
    end
    local function add(key, index, wanted)
        local part = addon.DungeonGuide.get(key).parts[index]
        local name = key .. ":" .. index
        if part and part.draw and not seen[name] and #found < maximumDrawings then
            seen[name] = true
            found[#found + 1] = {
                drawing = setmetatable({ focus = wanted }, { __index = part.draw }),
                -- "1 · The two sides": the number belongs to the guide.
                title = part[1]:gsub("^%d+ · ", ""),
                key = key,
            }
        end
    end
    local function addLevel(boss)
        local walk = addon.DungeonWalkData[boss.key]
        for _, stop in ipairs(walk and walk.steps or {}) do
            local level = walk.levels[stop.level]
            local wanted = level and focus(level)
            local name = boss.key .. ":" .. stop.level
            if wanted and wanted[boss.group.id] and not seen[name] and #found < maximumDrawings then
                seen[name] = true
                found[#found + 1] = {
                    drawing = setmetatable({ focus = wanted }, { __index = level }),
                    title = level.name,
                    key = boss.key,
                }
            end
        end
    end
    for _, part in ipairs(guide.parts) do
        local source = addon.DungeonGuide.get(part.key).parts[part.index]
        add(part.key, part.index, source and focus(source.draw))
    end
    for _, boss in ipairs(bosses) do
        local drawn = false
        for index, part in ipairs(addon.DungeonGuide.get(boss.key).parts or {}) do
            local wanted = part.draw and focus(part.draw)
            if wanted and wanted[boss.group.id] then
                drawn = true
                add(boss.key, index, wanted)
            end
        end
        if not drawn then
            addLevel(boss)
        end
    end
    return found
end

--- Level and experience of a quest; what the client says wins.
function Quests.facts(platform, entry)
    local row = addon.DungeonQuestFacts[entry.id] or {}
    local xp = entry.xp
    if not xp and entry.stage and entry.stage ~= "done" then
        xp = platform:read(platform.api.GetQuestLogRewardXP, entry.id)
    end
    return row[1], addon.isInteger(xp, 1, 1000000) and xp or row[2]
end

--- The items of a quest: { id, choice } in the order of the game.
function Quests.rewards(id)
    local quest, rows = Catalogue.quest(id), {}
    for _, item in ipairs(quest and quest.reward or {}) do
        rows[#rows + 1] = { id = item }
    end
    for _, item in ipairs(quest and quest.choice or {}) do
        rows[#rows + 1] = { id = item, choice = #quest.choice > 1 }
    end
    return rows
end

-- What an objective is about: "Head of Kelris" from "Head of Kelris: 0/1".
local function subject(text)
    text = text:gsub("^%s*%d+%s*/%s*%d+%s*", ""):gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", "")
    return (text:gsub("%s+slain$", "")):lower()
end

-- Gives the steps the counts of the journal. An objective belongs to the step
-- that names it; a lone objective to a lone step. The others are returned.
local function follow(steps, objectives)
    local left = {}
    for _, objective in ipairs(objectives or {}) do
        local wanted, target = subject(objective.text), nil
        for _, entry in ipairs(steps) do
            local text = (entry.title .. " " .. (entry.meta or "")):lower()
            if not target and #wanted > 2 and text:find(wanted, 1, true) then
                target = entry
            end
        end
        if not target and #steps == 1 and #objectives == 1 then
            target = steps[1]
        end
        if target then
            target.objectives = target.objectives or {}
            table.insert(target.objectives, objective)
        else
            left[#left + 1] = objective
        end
    end
    local passed = false
    for index = #steps, 1, -1 do
        local entry = steps[index]
        if entry.objectives then
            local done = true
            for _, objective in ipairs(entry.objectives) do
                done = done and objective.done
                if not objective.done and (objective.need or 0) > 1 then
                    entry.note = L.dungeonQuestCount:format(objective.have, objective.need)
                end
            end
            entry.state = done and "done" or "todo"
            passed = passed or done
        elseif passed then
            -- Nobody gets to a later step without this one.
            entry.state = "done"
        end
    end
    return left
end

local function copy(entry, kind)
    return { title = entry.title, meta = entry.meta, boss = entry.boss, kind = kind, state = "todo" }
end

-- How to find who does not show that there is a quest (QuestLead).
local function hiddenText(id, npc)
    local hidden = npc and addon.QuestLead.hidden(id, npc)
    return hidden and hidden:gsub("^%l", string.upper) or nil
end

local function takeStep(platform, entry, guide)
    local take = guide and guide.take and copy(guide.take, "take")
    if not take then
        local npc = npcName(entry.start and entry.start.npc)
        take = {
            kind = "take",
            title = npc and L.dungeonQuestTake:format(npc) or L.dungeonQuestTakeAny,
            meta = addon.joined(
                placeText(
                    platform,
                    entry,
                    spot(entry.id, Places.start(entry.id)),
                    entry.start and entry.start.map
                ),
                hiddenText(entry.id, entry.start and entry.start.npc)
            ),
        }
        take.place = not entry.stage and Quests.place(entry) or nil
    end
    take.state = entry.stage and "done" or "todo"
    return take
end

local function handStep(platform, entry, guide)
    local hand = guide and guide.finish and copy(guide.finish, "hand")
    local place = spot(entry.id, Places.finish(entry.id))
    if not hand then
        local npc = npcName(place and place.npc)
        local same = place and entry.start and place.npc == entry.start.npc
        hand = {
            kind = "hand",
            title = npc and (same and L.dungeonQuestReturn or L.dungeonQuestHand):format(npc)
                or L.dungeonQuestHandAny,
            meta = addon.joined(
                placeText(platform, entry, place, place and place.map),
                hiddenText(nil, place and place.npc)
            ),
            place = place,
        }
    end
    hand.state = entry.stage == "done" and "done" or "todo"
    return hand
end

local function questName(entry)
    return Widgets.display(entry.name)
end

-- What the giver wants before offering a quest, each once: a chain can ask the
-- same twice. A dungeon to enter has its entrance as place.
local function addNeeds(steps, entry, seen)
    for _, need in ipairs(entry.needs or {}) do
        if not seen[need.title] then
            seen[need.title] = true
            local doors = need.dungeon and addon.DungeonEntrance.data(need.dungeon)
            local door = doors and doors.doors[1]
            local point = door and door[#door]
            steps[#steps + 1] = {
                kind = "need",
                need = need,
                title = need.title,
                meta = need.meta,
                place = point and { map = point[1], x = point[2], y = point[3], inside = need.dungeon }
                    or nil,
                state = "todo",
            }
        end
    end
end

--- The steps of a quest, the prequests first: { kind, title, meta?, state,
--- note?, boss?, quest?, need?, place? }. `entry` comes from DungeonPlan.
function Quests.steps(platform, entry)
    local guide, steps = Quests.guide(entry.id), {}
    local waiting = entry.before or {}
    local shown, asked = #waiting > before + 1 and before or #waiting, {}
    for index = 1, shown do
        local previous = waiting[index]
        local text = previous.stage == "ready" and L.dungeonQuestBeforeReady or L.dungeonQuestBefore
        addNeeds(steps, previous, asked)
        steps[#steps + 1] = {
            kind = "before",
            quest = previous,
            place = Quests.place(previous),
            title = text:format(questName(previous)),
            meta = addon.joined(
                placeOf(platform, previous),
                previous.minimum and L.specialFromLevel:format(previous.minimum)
            ),
            state = "todo",
        }
    end
    if #waiting > shown then
        local names = {}
        for index = shown + 1, #waiting do
            names[#names + 1] = questName(waiting[index])
        end
        steps[#steps + 1] = {
            kind = "before",
            title = L.dungeonQuestMore:format(#names),
            meta = table.concat(names, ", "),
            state = "todo",
        }
    end
    addNeeds(steps, entry, asked)
    steps[#steps + 1] = takeStep(platform, entry, guide)
    local work = {}
    for _, row in ipairs(guide and guide.work or {}) do
        work[#work + 1] = copy(row, "work")
    end
    local left = follow(work, entry.stage == "active" and entry.objectives or nil)
    if #work == 0 then
        for _, objective in ipairs(left) do
            work[#work + 1] = {
                kind = "work",
                title = Widgets.display(addon.GameNames.objective(entry.id, objective.text)),
                state = objective.done and "done" or "todo",
            }
        end
        left = {}
    end
    if entry.stage == "ready" or entry.stage == "done" then
        for _, row in ipairs(work) do
            row.state, row.note = "done", nil
        end
    end
    for _, row in ipairs(work) do
        -- Done out in the world: the whole work has one place.
        row.place = entry.outside and entry.stage == "active" and Quests.place(entry) or nil
        steps[#steps + 1] = row
    end
    steps[#steps + 1] = handStep(platform, entry, guide)
    return steps, left
end

local stagePlaces = { ready = "finish", active = "work" }
local kindPlaces = { take = "start", need = "work", hand = "finish", work = "work" }

--- The places to show on a map: where the next step is done and, before it is
--- taken, who gives the quest. The number is the one of the step, and two
--- steps at one place make one mark. { kind, map, x, y, name, step }
function Quests.spots(platform, steps)
    local places, seen, current = {}, {}, nil
    for index, row in ipairs(steps) do
        local place = row.place
        local first = row.state ~= "done" and not current
        current = current or first and index or nil
        if place and place.x and row.state ~= "done" and (first or row.kind == "take") then
            local key = place.map .. " " .. place.x .. " " .. place.y
            if not seen[key] then
                seen[key] = true
                places[#places + 1] = {
                    kind = row.quest and (stagePlaces[row.quest.stage] or "start") or kindPlaces[row.kind],
                    map = place.map,
                    x = place.x,
                    y = place.y,
                    name = place.inside
                            and L.classQuestEntrance:format(
                                Widgets.display(Catalogue.name(platform, place.inside))
                            )
                        or npcName(place.npc)
                        or row.title,
                    step = index,
                }
            end
        end
    end
    return places
end

--- What stands on the right of a row and under the title of the page.
function Quests.state(entry)
    if entry.stage then
        return L.dungeonQuestStates[entry.stage], entry.stage
    elseif entry.missing then
        return entry.missing == 1 and L.dungeonQuestPrequestOne or L.dungeonQuestPrequests:format(
            entry.missing
        ),
            "waiting"
    elseif entry.minimum then
        return L.specialFromLevel:format(entry.minimum), "waiting"
    elseif entry.after then
        return L.dungeonQuestStates.later, "waiting"
    elseif entry.needs then
        return L.dungeonQuestNeeds, "waiting"
    end
    return L.dungeonQuestStates.offer, "offer"
end

-- The second line of a row: who and where, or what to do.
local function about(platform, entry)
    if entry.stage == "active" then
        for _, objective in ipairs(entry.objectives or {}) do
            if not objective.done then
                return Widgets.display(addon.GameNames.objective(entry.id, objective.text))
            end
        end
        local guide = Quests.guide(entry.id)
        return guide and guide.work[1] and guide.work[1].title or L.activityDetailInJournal
    elseif entry.after then
        return L.planAfter:format(Widgets.display(entry.after))
    elseif entry.needs then
        return entry.needs[1].title
    elseif entry.within then
        return addon.joined(npcName(entry.npc), L.dungeonQuestInside)
    end
    local guide = not entry.stage and Quests.guide(entry.id)
    return guide and guide.take and guide.take.title or placeOf(platform, entry)
end

--- One quest as a row: { id, entry, title, about, state, tone, rewards }.
function Quests.single(platform, entry)
    local state, tone = Quests.state(entry)
    local first = entry.first
    if first then
        -- A chain often keeps one name: then who gives it says more.
        first = L.dungeonQuestFirst:format(
            first.needs and first.needs[1].title
                or first.name ~= entry.name and questName(first)
                or placeOf(platform, first)
        )
    end
    return {
        id = entry.id,
        entry = entry,
        title = questName(entry),
        about = first or about(platform, entry),
        state = state,
        tone = tone,
        rewards = Quests.rewards(entry.id),
    }
end

--- The rows of the list from a plan of DungeonPlan, under their headings, and
--- the quests alone in the same order.
function Quests.rows(platform, plan)
    local rows, quests = {}, {}
    local function add(caption, list)
        if #list > 0 then
            rows[#rows + 1] = { heading = caption }
        end
        for _, entry in ipairs(list) do
            local row = Quests.single(platform, entry)
            rows[#rows + 1], quests[#quests + 1] = row, row
        end
    end
    local take = {}
    for _, entry in ipairs(plan.pickup) do
        take[#take + 1] = entry
    end
    for _, group in ipairs(plan.groups) do
        local goals = #group.goals > 0 and group.goals or group.steps
        for _, goal in ipairs(goals) do
            local entry = goal
            if goals == group.goals then
                local first = group.steps[1]
                for _, previous in ipairs(group.steps) do
                    first = not first.now and previous.now and previous or first
                end
                entry = setmetatable({ missing = #group.steps, first = first }, { __index = goal })
            end
            take[#take + 1] = entry
        end
    end
    add(L.dungeonQuestSections.deliver, plan.deliver)
    add(L.dungeonQuestSections.take, take)
    add(L.dungeonQuestSections.work, plan.inside)
    add(L.dungeonQuestSections.found, plan.found)
    add(L.dungeonQuestSections.later, plan.later)
    return rows, quests
end

--- The character as the plans read it, or nil while the client does not tell.
function Quests.character(core)
    local platform, upgrades = core.platform, addon.DungeonUpgrades.of(core)
    local level = upgrades:level()
    return level
        and Plan.character(
            platform,
            upgrades:member(),
            level,
            platform:read(platform.api.UnitFactionGroup, "player")
        )
end

--- The plan of a dungeon now: the catalogue, the journal and what only the
--- client knows of this expedition.
function Quests.plan(core, key)
    local platform, who = core.platform, Quests.character(core)
    local snapshot, known = core.activities:snapshot(), {}
    for _, row in ipairs(snapshot and snapshot.dungeons or {}) do
        known = row.dungeonKey == key and row or known
    end
    return Plan.with(who and Plan.build(platform, key, who), known), who
end

--- Who of the party has the quest and who does not: two lists of names, or
--- nil outside a party or where the client does not tell.
function Quests.party(platform, id)
    local api = platform.api
    local log = api.C_QuestLog
    if platform:read(api.IsInGroup) ~= true or platform:read(api.IsInRaid) == true then
        return nil
    end
    local with, without = {}, {}
    for index = 1, 4 do
        local unit = "party" .. index
        local name = platform:read(api.UnitExists, unit) == true
            and platform:plain(platform:read(api.UnitName, unit))
        local has = name and platform:read(log and log.IsUnitOnQuest, unit, id)
        if type(has) == "boolean" and addon.Profile.validText(name, 60) then
            table.insert(has and with or without, Widgets.display(name))
        end
    end
    if #with + #without == 0 then
        return nil
    end
    return with, without
end

--- Whether the player can share the quest now.
function Quests.shareable(platform, entry)
    local log = platform.api.C_QuestLog
    return (entry.stage == "active" or entry.stage == "ready")
        and platform:read(log and log.IsPushableQuest, entry.id) == true
end
