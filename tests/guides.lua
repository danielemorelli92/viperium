local addon, _, equal, test = ...
local L, Guides = addon.L, addon.Guides

-- A character whose guides are only names: what matters here is the list.
local function world(automatic)
    local core = {
        character = "Player-1-A",
        settings = {},
        platform = {
            serverTime = function()
                return 1000
            end,
            time = function()
                return 0
            end,
        },
    }
    local guides = Guides.of(core)
    local over = {}
    function guides.read(_, id)
        return not over[id] and { id = id, kind = Guides.split(id) } or nil
    end
    guides.chosen, guides.chosenAt = automatic, 0
    return guides, core, over
end

test("a guide id keeps its kind and its key", function()
    local kind, key = Guides.split(Guides.id("reputation", 576))
    equal(kind, "reputation")
    equal(key, 576)
    kind, key = Guides.split("access:ubrs")
    equal(kind, "access")
    equal(key, "ubrs")
    equal(Guides.split("nonsense"), nil)
end)

test("the followed guides start from the addon's choice and become the player's", function()
    local guides, core = world({ "reputation:576", "access:ubrs" })
    equal(Guides.of(core), guides)
    equal(guides:own(), nil)
    equal(guides:follows("access:ubrs"), 2)
    equal(next(core.settings), nil)
    -- The first change writes the whole list for this character only.
    equal(guides:follow("dungeon:maraudon", true), true)
    equal(table.concat(guides:ids(), " "), "reputation:576 access:ubrs dungeon:maraudon")
    equal(guides:follow("reputation:576", false), true)
    equal(table.concat(guides:ids(), " "), "access:ubrs dungeon:maraudon")
    core.character = "Player-1-B"
    equal(guides:own(), nil)
    core.character = "Player-1-A"
    guides:reset()
    equal(guides:own(), nil)
    equal(guides:follows("reputation:576"), 1)
end)

test("a full list takes no more guides and one that is over leaves its place", function()
    local guides, _, over = world({})
    for index = 1, Guides.limit do
        equal(guides:follow("reputation:" .. index, true), true)
    end
    equal(guides:full(), true)
    equal(guides:follow("access:ubrs", true), false)
    equal(#guides:ids(), Guides.limit)
    over["reputation:3"] = true
    equal(guides:full(), false)
    equal(#guides:cards(), Guides.limit - 1)
    equal(guides:follow("access:ubrs", true), true)
    equal(guides:follows("reputation:3"), nil)
    equal(guides:follows("access:ubrs"), Guides.limit)
    -- Following the same guide twice keeps one.
    equal(guides:follow("access:ubrs", true), true)
    equal(#guides:ids(), Guides.limit)
end)

test("a damaged list of guides falls back to the addon's choice", function()
    local guides, core = world({ "access:ubrs" })
    core.settings.followed = "x"
    equal(guides:follows("access:ubrs"), 1)
    core.settings.followed = { ["Player-1-A"] = 4 }
    equal(guides:follows("access:ubrs"), 1)
    equal(guides:follow(nil, true), false)
    equal(guides:follow("access:onyxia", true), true)
    equal(#guides:own(), 2)
end)

-- A character with quests and items of its own, to read the guides themselves.
local function traveller(level, at)
    local quests, carried = { done = {}, active = {} }, {}
    local core = {
        character = "Player-1-A",
        settings = {},
        roster = { members = { ["Player-1-A"] = { level = level or 60 } } },
        platform = {
            serverTime = function()
                return at or 1000
            end,
            api = {
                UnitLevel = function()
                    return level or 60
                end,
                UnitFactionGroup = function()
                    return "Horde"
                end,
                C_Item = {
                    GetItemCount = function(id)
                        return carried[id] or 0
                    end,
                },
                C_QuestLog = {
                    IsQuestFlaggedCompleted = function(id)
                        return quests.done[id] == true
                    end,
                    IsOnQuest = function(id)
                        return quests.active[id] == true
                    end,
                },
            },
            read = function(_, fn, ...)
                if fn then
                    return fn(...)
                end
            end,
            plain = function(_, value)
                return value
            end,
        },
    }
    return Guides.of(core), quests, carried
end

test("a dungeon key tells how many steps are behind and which one is next", function()
    local guides, quests, carried = traveller()
    local guide = guides:read("access:ubrs")
    equal(guide.count, L.guideStep:format(1, 5))
    equal(guide.next, L.accessKeyRoutes.ubrs[1][1])
    equal(guide.fraction, 0)
    quests.done[4742] = true
    guide = guides:read("access:ubrs")
    equal(guide.done, 3)
    equal(guide.next, L.accessKeyRoutes.ubrs[4][1])
    -- The three gems without the seal: a step is done, the next is the first.
    quests.done[4742] = nil
    carried[12335], carried[12336], carried[12337] = 1, 1, 1
    guide = guides:read("access:ubrs")
    equal(guide.done, 1)
    equal(guide.count, L.guideStep:format(1, 5))
    equal(guide.next, L.accessKeyRoutes.ubrs[1][1])
    carried[12344] = 1
    guide = guides:read("access:ubrs")
    equal(guide.finished, true)
    equal(guide.next, nil)
    equal(guide.fraction, 1)
    equal(guides:read("access:nowhere"), nil)
    equal(guides:read("unknown:1"), nil)
end)

test("the way to Onyxia counts the quests already done, also between two of them", function()
    local guides, quests, carried = traveller()
    local function card()
        local guide = guides:read("access:onyxia")
        return guide.count, guide.next, guide.fraction
    end
    local count, next, fraction = card()
    equal(count, L.guideStep:format(1, 4))
    equal(next, L.accessGuideSteps.accessOnyxiaHordeStart[1])
    equal(fraction, 0)
    -- The next quest is not in the log yet: the ones behind still count, and
    -- nothing sends back to the start, not even without the first one.
    quests.done[4903] = true
    count, next, fraction = card()
    equal(count, L.guideStep:format(3, 4))
    equal(next, nil)
    equal(fraction, 0.5)
    quests.active[6569] = true
    count, next, fraction = card()
    equal(count, L.guideStep:format(3, 4))
    equal(next, L.accessActiveStep:format("Oculus Illusions"))
    equal(fraction, 0.5)
    -- Every quest done and the amulet in the bank.
    quests.active[6569], quests.done[6602] = nil, true
    count, next, fraction = card()
    equal(count, L.guideStep:format(4, 4))
    equal(next, L.accessGuideSteps.accessOnyxiaFindAmulet[1])
    equal(fraction, 1)
    carried[16309] = 1
    equal(card(), L.guideFinished)
end)

test("the card of a feast counts what is done, not what waits for a day or a level", function()
    local Date, Events = addon.CalendarDate, addon.WorldEvents
    local at = Date.fromRome(Date.timestamp(2026, 12, 16, 12, 0))
    local guides, quests = traveller(10, at)
    local id, open, later = Guides.id("holiday", "winterVeil"), {}, {}
    for _, event in ipairs(Events.active(at)) do
        for _, section in ipairs(event.key == "winterVeil" and event.guide.sections or {}) do
            for _, block in ipairs(section.blocks) do
                if block.quest and not block.skill and (block.level or 0) <= 10 then
                    table.insert(at < Events.opens(event, block) and later or open, block.quest)
                end
            end
        end
    end
    assert(#open > 0 and #later > 0)
    local guide = guides:read(id)
    equal(guide.count, L.guideStep:format(1, #open + #later))
    equal(guide.fraction, 0)
    for _, quest in ipairs(open) do
        quests.done[quest] = true
    end
    guide = guides:read(id)
    equal(guide.done, #open)
    equal(guide.finished, false)
    for _, quest in ipairs(later) do
        quests.done[quest] = true
    end
    equal(guides:read(id).finished, true)
end)

test("the bar of a followed reputation never goes back while the standing grows", function()
    local Reputations = addon.ReputationGuide
    local read = Reputations.read
    local guides = traveller()
    for _, faction in ipairs(Reputations.factions) do
        local last, start = 0, faction.initial and faction.initial.standing or 0
        for step = 0, 180 do
            local standing, rank = start + math.floor((42000 - start) * step / 180), 1
            for index, floor in ipairs(Reputations.floors) do
                rank = standing >= floor and index or rank
            end
            local context = { level = 60, skills = {} }
            local status = Reputations.status(faction, { rank = rank, standing = standing }, context)
            function Reputations.read()
                return { status }, context
            end
            local guide = guides:read(Guides.id("reputation", faction.id))
            assert(guide.fraction >= last and guide.fraction <= 1, faction.name .. " " .. standing)
            last = guide.fraction
        end
        equal(last, 1)
    end
    Reputations.read = read
end)

test("a list the player emptied waits for no reading", function()
    local guides, core = world({})
    local read, context = addon.ReputationGuide.read, nil
    addon.ReputationGuide.read = function()
        return nil, context
    end
    -- The addon still has to choose.
    equal(guides:waiting(), true)
    guides:follow("access:ubrs", true)
    equal(guides:waiting(), true)
    context = {}
    equal(guides:waiting(), false)
    guides:follow("access:ubrs", false)
    context = nil
    equal(#core.settings.followed["Player-1-A"], 0)
    equal(guides:waiting(), false)
    addon.ReputationGuide.read = read
end)
