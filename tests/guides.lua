local addon, equal, test = ...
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
        },
    }
    local guides = Guides.of(core)
    local over = {}
    function guides.read(_, id)
        return not over[id] and { id = id, kind = Guides.split(id) } or nil
    end
    guides.chosen = automatic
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
    equal(guides:follow("access:ubrs", true), false)
    equal(#guides:ids(), Guides.limit)
    over["reputation:3"] = true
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

test("a dungeon key tells how many steps are behind and which one is next", function()
    local done, carried = {}, {}
    local core = {
        character = "Player-1-A",
        settings = {},
        platform = {
            api = {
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
                        return done[id] == true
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
    local guides = Guides.of(core)
    local guide = guides:read("access:ubrs")
    equal(guide.count, L.guideStep:format(1, 5))
    equal(guide.next, L.accessKeyRoutes.ubrs[1][1])
    equal(guide.fraction, 0)
    done[4742] = true
    guide = guides:read("access:ubrs")
    equal(guide.done, 3)
    equal(guide.next, L.accessKeyRoutes.ubrs[4][1])
    carried[12344] = 1
    guide = guides:read("access:ubrs")
    equal(guide.finished, true)
    equal(guide.next, nil)
    equal(guide.fraction, 1)
    equal(guides:read("access:nowhere"), nil)
    equal(guides:read("unknown:1"), nil)
end)
