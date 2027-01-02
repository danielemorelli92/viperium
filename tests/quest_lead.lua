-- What a page says of one quest (QuestLead), the quests before the reward of a
-- chain (ItemSteps) and the words on the map and the arrow.
local addon, World, equal, test = ...
local Lead, Steps, Sources, L = addon.QuestLead, addon.ItemSteps, addon.ItemSources, addon.L

-- Thrall's Resolve: 3906, 3981, 3982, 4001, 4002, 4003, then 4004.
local piece = 12544

local function character()
    local world = World.new()
    local player = world:player("Lead", 1)
    player.classID, player.level = 1, 56
    local core = world:connect(player)
    world:step(4)
    local journal = { done = {}, taken = {} }
    core.platform.api.C_QuestLog = {
        IsQuestFlaggedCompleted = function(id)
            return journal.done[id] == true
        end,
        IsOnQuest = function(id)
            return journal.taken[id] ~= nil
        end,
        ReadyForTurnIn = function(id)
            return journal.taken[id] == "ready"
        end,
        GetQuestObjectives = function()
            return {
                { type = "monster", text = "Guard slain: 2/2", finished = true },
                { type = "event", text = "Princess found: 0/1", finished = false },
            }
        end,
    }
    return core, journal
end

local function finish(journal, ...)
    for _, id in ipairs({ ... }) do
        journal.done[id], journal.taken[id] = true, nil
    end
end

local function has(text, part)
    assert(text and text:find(part, 1, true), ("%q is not in %q"):format(part, tostring(text)))
end

test("quest lead: each state says what to do, with whom, and what the map shows", function()
    local core, journal = character()
    local platform, states = core.platform, L.dungeonQuestStates
    -- Thrall gives it in Orgrimmar; the Princess is inside Blackrock Depths.
    local lead = Lead.read(platform, 4003)
    equal(lead.stage, "offer")
    equal(lead.state, states.offer)
    equal(lead.title, L.itemStepTake:format("The Royal Rescue"))
    has(lead.meta, L.dungeonQuestTake:format("Thrall"))
    equal(lead.caption, L.questLeadMap.offer)
    journal.taken[4003] = "active"
    lead = Lead.read(platform, 4003)
    equal(lead.state, states.active)
    has(lead.meta, "Princess found: 0/1")
    assert(not lead.meta:find("Guard", 1, true), "what is done is not named")
    equal(lead.caption, L.dungeonQuestGate)
    journal.taken[4003] = nil
    journal.taken[4004] = "ready"
    lead = Lead.read(platform, 4004)
    equal(lead.state, states.ready)
    has(lead.meta, L.dungeonQuestHand:format("Thrall"))
    equal(lead.caption, L.questLeadMap.ready)
    finish(journal, 4004)
    lead = Lead.read(platform, 4004)
    equal(lead.stage, "done")
    equal(lead.caption, nil)
end)

test("item steps: every quest before the reward says how it stands", function()
    local core, journal = character()
    local states = L.dungeonQuestStates
    local function notes()
        local list, guide = {}, Steps.read(core, piece)
        for _, step in ipairs(guide.steps) do
            list[#list + 1] = step.note
        end
        return table.concat(list, ","), guide
    end
    -- Nothing done: six before it, three named and the others together. The one
    -- to take now says in the next step what it asks for.
    local text, guide = notes()
    equal(text, states.offer .. "," .. table.concat({
        states.later,
        states.later,
        states.later,
        states.later,
        states.later,
        states.later,
    }, ","))
    equal(guide.steps[3].title, L.itemStepFinish:format(guide.steps[2].title:match("missione (.+)$")))
    equal(guide.steps[6].title, L.itemStepMore:format(3))
    finish(journal, 3906, 3981, 3982)
    text, guide = notes()
    equal(select(2, text:gsub(states.done, "")), 3)
    has(guide.next.title, "What Is Going On?")
    has(guide.next.meta, "Commander Gor'shak")
    equal(guide.next.actions[1][2], 4001)
    -- More than three behind stand on one line.
    finish(journal, 4001, 4002)
    journal.taken[4003] = "active"
    guide = select(2, notes())
    equal(guide.steps[2].title, L.itemStepPassed:format(5))
    equal(guide.next.note, states.active)
    -- The last one: in the journal it keeps its button until the hand-in.
    finish(journal, 4003)
    journal.taken[4004] = "ready"
    text, guide = notes()
    has(text, L.itemStepTaken)
    equal(guide.next.title, L.itemStepHandIn:format("The Princess Saved?"))
    equal(guide.next.actions[1][2], 4004)
end)

test("item steps: every quest on the way says who, where and what to do", function()
    local core, journal = character()
    -- Penelope's Rose: Eva Sarkhoff shows nothing until her story is heard.
    local function steps()
        return Steps.read(core, 15805).steps
    end
    local list = steps()
    local hidden = L.dungeonQuestTake:format("Eva Sarkhoff") .. ": " .. L.questTaken.talk
    equal(#list, 7)
    equal(list[1].title, L.itemStepLevel:format(56))
    has(list[2].meta, hidden)
    for index, boss in pairs({ [3] = "Krastinov", [4] = "Jandice Barov", [6] = "Kirtonos the Herald" }) do
        has(list[index].meta, L.itemStepWhere:format("Scholomance"))
        has(list[index].meta, boss)
        has(list[index].meta, "Eva Sarkhoff")
    end
    assert(not list[4].meta:find(L.questTaken.talk, 1, true), "the others are offered at once")
    has(list[6].meta, L.itemStepReward)
    -- In the journal the step to do now says it too.
    journal.taken[5382] = "active"
    has(steps()[2].meta, "Scholomance")
    -- The map and the arrow, for who is seen only by the dead too.
    local _, detail = Lead.words(core.platform, 5382, nil, addon.QuestPlaces.start(5382))
    equal(detail, hidden)
    _, detail = Lead.words(core.platform, 3802, nil, addon.QuestPlaces.start(3802))
    has(detail, L.questTaken.dead)
    -- Somebody to talk to is not somebody to kill.
    core.platform.api.C_QuestLog.GetQuestObjectives = function()
        return {}
    end
    local work = Lead.work(core.platform, 4941)
    equal(work[#work], "Parla con Eitrigg")
end)

test("item sources: a quest that asks for several counts them all, each open or not", function()
    local core, journal = character()
    -- Redemption (5742) wants the three quests of Tirion Fordring.
    local waiting, passed = Sources.chain(core.platform, 5742)
    equal(#waiting, 3)
    equal(#passed, 0)
    for _, row in ipairs(waiting) do
        equal(row.open, true)
    end
    finish(journal, 5543)
    waiting, passed = Sources.chain(core.platform, 5781)
    equal(#waiting, 3)
    equal(passed[1], 5543)
    equal(waiting[3].id, 5742)
    equal(waiting[3].open, false)
    -- A quest in the journal needs nothing of what comes before it.
    journal.taken[5781] = "active"
    waiting = Sources.chain(core.platform, 5781)
    equal(#waiting, 0)
end)

test("item sources: a reward already taken asks for nothing that was skipped", function()
    local core, journal = character()
    finish(journal, 4004, 4003)
    local waiting, passed = Sources.chain(core.platform, 4004)
    equal(#waiting, 0)
    equal(passed[1], 4003)
end)

test("item sources: no quest waits for itself, and one can always be taken", function()
    local core = character()
    local state = {}
    local function visit(id)
        assert(state[id] ~= "open", "circle at quest " .. id)
        if not state[id] then
            state[id] = "open"
            for _, other in ipairs((Sources.quest(id) or { before = {} }).before) do
                visit(other)
            end
            state[id] = "closed"
        end
    end
    local count = 0
    for id in addon.ItemSourceData.quests:gmatch("%f[^\n%z](%d+);") do
        count = count + 1
        visit(tonumber(id))
        local waiting = Sources.chain(core.platform, tonumber(id))
        equal(not waiting[1] or waiting[1].open, true)
    end
    assert(count > 1000, "the quests were read")
end)

test("item steps: a long chain names each quest once and six at most", function()
    local core = character()
    local way = { kind = "quest", data = { questID = 95063, name = "Bloodmaster's Ring" } }
    local more
    for _, step in ipairs(Steps.read(core, piece, { way }).steps) do
        if step.title:find("^Poi altre") then
            more = step.meta
        end
    end
    -- The Purple Ones are two quests there, named once.
    equal(select(2, more:gsub("The Purple Ones", "")), 1)
    equal(select(2, more:gsub(", ", "")), 5)
    has(more, L.itemStepNames:format("", 14))
end)

test("a map button of a quest names the quest and what to do there", function()
    local core = character()
    local platform, asked = core.platform, nil
    local WorldMap = addon.WorldMap
    local open = WorldMap.open
    WorldMap.open = function(_, map, _, _, label, _, detail)
        asked = { map, label, detail }
        return true
    end
    local ok, problem = pcall(addon.Navigation.openQuestPlace, platform, 4003)
    WorldMap.open = open
    assert(ok, problem)
    equal(asked[1], 1454)
    equal(asked[2], L.itemStepTake:format("The Royal Rescue"))
    equal(asked[3], L.dungeonQuestTake:format("Thrall"))
end)

test("the client's map says what the point is for until it closes", function()
    local core = character()
    local api = core.platform.api
    local shown, closed, text = true, nil, {}
    local function region()
        return setmetatable({}, {
            __index = function(own, key)
                if key == "edges" then
                    return nil
                elseif key == "Show" or key == "Hide" then
                    return function()
                        own.visible = key == "Show"
                    end
                end
                return function() end
            end,
        })
    end
    api.WorldMapFrame = {
        IsShown = function()
            return shown
        end,
        GetFrameStrata = function()
            return "HIGH"
        end,
        GetFrameLevel = function()
            return 1
        end,
    }
    api.EventRegistry = {
        RegisterCallback = function(_, name, action)
            equal(name, "WorldMapOnHide")
            closed = action
        end,
    }
    function api.OpenWorldMap() end
    local Theme, WorldMap = addon.Theme, addon.WorldMap
    local saved = { Theme.raisedPlate, Theme.text, Theme.setText, Theme.setOutline, WorldMap.note }
    local texts = {}
    Theme.raisedPlate, Theme.text, Theme.setOutline = region, region, function() end
    Theme.setText = function(target, value)
        texts[target] = value
    end
    WorldMap.note = nil
    local ok, problem = pcall(function()
        assert(addon.Navigation.openQuestPlace(core.platform, 4003))
        local note = WorldMap.note
        text = { texts[note.title], texts[note.detail] }
        equal(note.visible, true)
        equal(text[1], L.itemStepTake:format("The Royal Rescue"))
        has(text[2], L.dungeonQuestTake:format("Thrall"))
        closed()
        equal(note.visible, false)
        -- The map went elsewhere (World of Tools) or never opened: no words.
        shown = false
        addon.Navigation.openQuestPlace(core.platform, 4003)
        equal(note.visible, false)
    end)
    Theme.raisedPlate, Theme.text, Theme.setText, Theme.setOutline, WorldMap.note = unpack(saved, 1, 5)
    assert(ok, problem)
end)
