-- The quests of the dungeons: their guides, their steps and their list.
return function(addon, test, equal)
    local Quests, Plan, Catalogue = addon.DungeonQuests, addon.DungeonPlan, addon.DungeonCatalogue
    local Data, Diagram = addon.DungeonData, addon.DungeonGuideDiagram

    -- A client with this journal: { [id] = "done" | "ready" | "active" }.
    local function client(journal, objectives, api)
        api = api or {}
        api.C_QuestLog = {
            IsQuestFlaggedCompleted = function(id)
                return journal[id] == "done"
            end,
            IsOnQuest = function(id)
                return journal[id] == "active" or journal[id] == "ready"
            end,
            ReadyForTurnIn = function(id)
                return journal[id] == "ready"
            end,
            GetQuestObjectives = function(id)
                return objectives and objectives[id] or { { text = "?" } }
            end,
            IsUnitOnQuest = api.IsUnitOnQuest,
            IsPushableQuest = api.IsPushableQuest,
        }
        return {
            api = api,
            plain = function(_, value)
                return value
            end,
            read = function(_, method, ...)
                return method and method(...)
            end,
        }
    end
    local who = { level = 50, faction = "Horde", class = 11, race = 6 }
    local function steps(key, id, journal, objectives)
        local platform = client(journal, objectives)
        local list, left = Quests.steps(platform, assert(Plan.quest(platform, key, who, id)))
        local states = {}
        for index, step in ipairs(list) do
            assert(step.title ~= "" and not (step.title .. (step.meta or "")):find("[*~|]"), step.title)
            states[index] = step.kind .. (step.state == "done" and "+" or "-")
        end
        return table.concat(states, " "), list, left
    end

    test("every Horde quest done in a dungeon has a guide that reads well", function()
        for id, quest in pairs(Data.quests) do
            if quest.objective and quest.faction ~= "Alliance" then
                local guide = assert(Quests.guide(id), quest.name .. " " .. id)
                assert(#guide.work > 0 or guide.take or guide.finish, id)
                assert(addon.DungeonQuestFacts[id], id)
            end
        end
        for id, text in pairs(addon.DungeonQuestGuides) do
            assert(Data.quests[id] and Data.quests[id].objective, id)
            -- Every encounter between stars exists, and leads to its guide.
            for name in text:gmatch("%*(.-)%*") do
                assert(Quests.boss(Data.quests[id].dungeons, name), id .. " " .. name)
            end
            for field in text:gmatch("[^|]+") do
                assert(#field <= 170, id .. " " .. field)
            end
            for _, part in ipairs(Quests.guide(id).parts) do
                local parts = addon.DungeonGuide.get(part.key).parts
                assert(parts and parts[part.index] and parts[part.index].draw, id)
            end
        end
    end)

    test("the drawings of the quests use known names and light their encounters", function()
        for id, drawing in pairs(addon.DungeonQuestDrawings) do
            assert(addon.DungeonQuestGuides[id] and Diagram.known("ground", drawing.ground), id)
            for _, row in ipairs(drawing.shapes) do
                assert(Diagram.known("shape", row[1]) and Diagram.known("tint", row[6]), id)
            end
            for _, row in ipairs(drawing.tokens) do
                assert(Diagram.known("glyph", row[1]) or Diagram.known("token", row[1]), id)
            end
        end
        local drawings = Quests.drawings(4003)
        equal(#drawings, 1)
        assert(drawings[1].drawing.focus and drawings[1].drawing.height, "focus")
        equal(Quests.drawings(3447)[1].drawing.focus, nil)
        equal(#Quests.drawings(1), 0)
        for id in pairs(addon.DungeonQuestGuides) do
            assert(#Quests.drawings(id) <= 3, id)
        end
    end)

    test("the steps follow the journal from the giver to the hand-in", function()
        equal((steps("maraudon", 7068, {})), "take- work- hand-")
        local text, list, left = steps("maraudon", 7068, { [7068] = "active" }, {
            [7068] = {
                { text = "Shadowshard Fragment: 4/10", numFulfilled = 4, numRequired = 10, finished = false },
            },
        })
        equal(text, "take+ work- hand-")
        equal(list[2].note, addon.L.dungeonQuestCount:format(4, 10))
        equal(#left, 0)
        equal((steps("maraudon", 7068, { [7068] = "ready" })), "take+ work+ hand-")
        equal((steps("maraudon", 7068, { [7068] = "done" })), "take+ work+ hand+")
    end)

    test("an objective belongs to the step that names it, in any order", function()
        local text, _, left = steps("scarletLibrary", 1048, { [1048] = "active" }, {
            [1048] = {
                { text = "Herod slain: 1/1", numFulfilled = 1, numRequired = 1, finished = true },
                { text = "Houndmaster Loksey slain: 0/1", numFulfilled = 0, numRequired = 1 },
                { text = "Something else: 0/1", numFulfilled = 0, numRequired = 1 },
            },
        })
        equal(text, "take+ work- work+ work- work- hand-")
        equal(#left, 1)
    end)

    test("the prequests come first and a long chain folds", function()
        local text, list = steps("maraudon", 93404, {})
        assert(text:find("^before%- before%- before%- before%- take%-"), text)
        assert(list[1].quest and not list[4].quest and list[4].meta)
        -- A prequest opens its own steps, from what the client says.
        text = steps("maraudon", 92914, { [92914] = "active" }, {
            [92914] = { { text = "Pylon: 0/3", numFulfilled = 0, numRequired = 3 } },
        })
        equal(text, "take+ work- hand-")
        equal(Plan.quest(client({}), "maraudon", who, 1), nil)
    end)

    test("the list keeps the order of the plan and says what each quest waits for", function()
        local platform = client({ [7067] = "active", [7029] = "ready" })
        local rows, quests = Quests.rows(platform, Plan.with(Plan.build(platform, "maraudon", who), {}))
        equal(rows[1].heading, addon.L.dungeonQuestSections.deliver)
        equal(rows[2].id, 7029)
        local seen = {}
        for _, row in ipairs(quests) do
            assert(not seen[row.id], row.id)
            seen[row.id] = row
            assert(row.title ~= "" and row.state and row.about ~= "", row.id)
        end
        equal(seen[7067].tone, "active")
        equal(seen[93404].tone, "waiting")
        assert(seen[93404].entry.first and #seen[93404].rewards > 0)
        for _, entry in ipairs(Catalogue.journal()) do
            Quests.rows(platform, Plan.with(Plan.build(platform, entry.key, who), {}))
        end
    end)

    -- Where the page lists each quest, as "deliver", "step", "goal", ...
    local function lists(key, journal, other)
        local plan, found = Plan.build(client(journal), key, other or who), {}
        for _, field in ipairs({ "pickup", "inside", "found", "deliver", "later" }) do
            for _, entry in ipairs(plan[field]) do
                assert(not found[entry.id], entry.id)
                found[entry.id] = field
            end
        end
        for _, group in ipairs(plan.groups) do
            for field, entries in pairs({ step = group.steps, goal = group.goals }) do
                for _, entry in ipairs(entries) do
                    found[entry.id] = field
                end
            end
        end
        return found, plan
    end

    test("a quest between two others is on the page of its dungeon", function()
        -- 2284 is taken in Orgrimmar and ends in Uldaman, where 2318 begins.
        local found = lists("uldaman", { [2283] = "done" })
        equal(found[2284], "step")
        equal(found[2318], "goal")
        equal(found[2339], "later")
        found = lists("uldaman", { [2283] = "done", [2284] = "ready" })
        equal(found[2284], "deliver")
        equal(found[2318], nil)
        found = lists("uldaman", { [2283] = "done", [2284] = "done", [2318] = "ready" })
        equal(found[2318], "deliver")
        -- Taken inside and done inside.
        found = lists("razorfenDowns", { [3523] = "active" })
        equal(found[3523], "inside")
        equal(found[3525], "later")
        -- Who takes 3981 back is inside: nothing to prepare outside for 3982.
        local plan
        found, plan = lists("blackrockDepths", { [3981] = "ready" })
        equal(found[3981], "deliver")
        equal(found[3982], "later")
        for _, group in ipairs(plan.groups) do
            assert(group.goals[1].id ~= 3982)
        end
        -- On the way to a quest of Scholomance, and handed in at Stratholme.
        local old = { level = 60, faction = "Horde", class = 1, race = 2 }
        equal(lists("stratholme", { [5463] = "ready" }, old)[5463], "deliver")
        equal(lists("scholomance", { [5463] = "ready" }, old)[5463], "step")
    end)

    test("the advice counts the offers that the page shows", function()
        local function kept(key, other, offers)
            local ids = {}
            for _, offer in ipairs(Plan.offers(Plan.build(client({}), key, other), offers)) do
                ids[#ids + 1] = offer.id
            end
            return table.concat(ids, " ")
        end
        -- Its next quest is for Orcs and Undead alone.
        local orc = { level = 20, faction = "Horde", class = 1, race = 2 }
        local troll = { level = 20, faction = "Horde", class = 1, race = 8 }
        local patrol = { { id = 356, chain = true }, { id = 999999, chain = true } }
        equal(kept("ruinsOfLordaeron", orc, patrol), "356 999999")
        equal(kept("ruinsOfLordaeron", troll, patrol), "999999")
        -- Either quest leads to the next one, and three have one name: the
        -- player takes one of them.
        local warlock = { level = 54, faction = "Horde", class = 9, race = 2 }
        local either = { { id = 8419, chain = true }, { id = 8420, chain = true } }
        equal(kept("sunkenTemple", warlock, either), "8419")
        equal(kept("gnomeregan", warlock, { { id = 2951 }, { id = 4602 } }), "2951")
        equal(#Plan.offers(nil, patrol), 2)
    end)

    test("the party is told only where the client answers", function()
        local api = {
            IsInGroup = function()
                return true
            end,
            UnitExists = function(unit)
                return unit ~= "party4"
            end,
            UnitName = function(unit)
                return "Prova " .. unit:sub(-1)
            end,
            IsUnitOnQuest = function(unit)
                return unit == "party2"
            end,
            IsPushableQuest = function()
                return true
            end,
        }
        local with, without = Quests.party(client({}, nil, api), 7067)
        equal(table.concat(with, ","), "Prova 2")
        equal(#without, 2)
        assert(Quests.shareable(client({}, nil, api), { id = 7067, stage = "active" }))
        assert(not Quests.shareable(client({}, nil, api), { id = 7067 }))
        api.IsUnitOnQuest = nil
        equal(Quests.party(client({}, nil, api), 7067), nil)
        api.IsInGroup = nil
        equal(Quests.party(client({}, nil, api), 7067), nil)
    end)

    test("who stands inside a dungeon is never said to be in the zone outside", function()
        local inside = addon.L.dungeonQuestInside
        -- Gor'shak gives 3982 and takes 3981 back, both in Blackrock Depths.
        local text, list = steps("blackrockDepths", 3982, { [3981] = "ready" })
        assert(text:find("^before%- take%- .*hand%-$"), text)
        equal(list[1].meta, "Commander Gor'shak · " .. inside)
        equal(list[2].meta, inside)
        equal(list[#list].meta, inside)
        -- One mark, at the entrance, for the two steps done there.
        local spots = Quests.spots(client({}), list)
        equal(#spots, 1)
        equal(spots[1].step, 1)
        equal(spots[1].kind, "finish")
        assert(spots[1].name:find("Blackrock Depths", 1, true), spots[1].name)
        -- Somebody inside another dungeon is told with its name.
        for id, quest in pairs(Data.quests) do
            if quest.within then
                local place = Quests.place({ id = id, within = quest.within })
                assert(not (place and place.x) or place.inside == quest.within, id)
            end
        end
        -- Menethil's Gift is done in Scholomance and handed in at Stratholme.
        equal(Quests.place({ id = 5463, stage = "ready" }).inside, "stratholme")
        local function handed(key)
            local _, gift = steps(key, 5463, { [5463] = "ready" })
            return gift[#gift].meta
        end
        equal(handed("stratholme"), inside)
        assert(handed("scholomance"):find("Stratholme", 1, true))
    end)

    test("a quest done in several places leads to the first one still to do", function()
        local shaman = { level = 52, faction = "Horde", class = 7, race = 2 }
        local rows = {
            { type = "item", text = "Durotar" },
            { type = "item", text = "Spire" },
            { type = "item", text = "Badlands" },
        }
        local platform = client({ [8410] = "active" }, { [8410] = rows })
        local function now()
            local entry = Plan.quest(platform, "sunkenTemple", shaman, 8410)
            local place = Quests.place(entry)
            equal(place.map, entry.map)
            return place.map, place.inside
        end
        equal(now(), 1451)
        rows[1].finished = true
        -- At the door of Blackrock, which is not the dungeon of this quest.
        local map, inside = now()
        equal(map, 1427)
        equal(inside, nil)
        rows[2].finished = true
        equal(now(), 1418)
    end)

    test("the map shows where a quest is taken, then where it is handed in", function()
        local platform = client({})
        local _, list = steps("maraudon", 7067, {})
        local spots = Quests.spots(platform, list)
        equal(#spots, 1)
        equal(spots[1].kind, "start")
        equal(spots[1].map, 1443)
        equal(spots[1].name, "Centaur Pariah")
        -- With prequests: the first one and who gives the quest itself.
        _, list = steps("maraudon", 93404, {})
        spots = Quests.spots(platform, list)
        equal(#spots, 2)
        equal(spots[1].step, 1)
        equal(list[spots[2].step].kind, "take")
        -- Done in the dungeon: the drawings of the guide are enough.
        _, list = steps("maraudon", 7067, { [7067] = "active" })
        equal(#Quests.spots(platform, list), 0)
        _, list = steps("maraudon", 7067, { [7067] = "ready" })
        spots = Quests.spots(platform, list)
        equal(#spots, 1)
        equal(spots[1].kind, "finish")
        equal(spots[1].step, #list)
        _, list = steps("maraudon", 7067, { [7067] = "done" })
        equal(#Quests.spots(platform, list), 0)
    end)
end
