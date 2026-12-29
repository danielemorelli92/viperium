-- The search of the whole addon (SearchIndex): what it finds, in which order,
-- and how the names of the items arrive.
local addon, World, equal, test = ...
local Index = addon.SearchIndex

local function guild()
    local world, cores = World.new(), {}
    for index, name in ipairs({ "Leader", "Healer", "Fighter" }) do
        local player = world:player(name, index)
        player.classID, player.level = 11, 60
        cores[index] = world:connect(player)
    end
    world:step(4)
    return cores[1], cores
end

local function named(core, names)
    local requested = {}
    core.platform.api.C_Item = {
        GetItemNameByID = function(id)
            return names[id]
        end,
        RequestLoadItemDataByID = function(id)
            requested[id] = (requested[id] or 0) + 1
        end,
    }
    return requested
end

local function list(rows)
    local names = {}
    for index, row in ipairs(rows) do
        names[index] = row.name
    end
    return table.concat(names, ",")
end

test("search: short words find nothing, pages and dungeons need no loading", function()
    local core = guild()
    local index = Index.new(core)
    local pages = { { key = "treasury", name = "Scaglie", section = "Gilda" } }
    equal(index:find("s", pages), nil)
    equal(list(index:find("scagl", pages).pages), "Scaglie")
    local found = index:find("maraudon", pages).pages
    equal(found[1].name, "Maraudon")
    equal(found[1].dungeon, "maraudon")
    local boss = index:find("theradras", pages).pages
    equal(#boss, 1)
    equal(boss[1].dungeon, "maraudon")
    equal(boss[1].group.name, "Princess Theradras")
    equal(index:find("booty", {}).pages[1].name, "Booty Bay")
end)

test("search: item names are read in batches and asked once", function()
    local core = guild()
    local index = Index.new(core)
    local first = addon.DungeonCatalogue.lootGroups("maraudon").items[1]
    local names = {}
    local requested = named(core, names)
    index:advance()
    local steps = 1
    while index:pending() and steps < 1000 do
        steps = steps + 1
        if steps == 60 then
            names[first] = "Vipera di prova"
        end
        index:advance()
    end
    assert(steps < 1000, "the search never ends")
    equal(requested[first], 1)
    local found = index:find("vipera", {}).items
    equal(#found, 1)
    equal(found[1].id, first)
    equal(found[1].kind, "dungeon")
end)

test("search: a name the client sends after some seconds is still found", function()
    local core = guild()
    local index = Index.new(core)
    local wanted, now, asked = 19861, 0, nil
    function index.seeds()
        return { { id = wanted, tries = 0, kind = "world" } }
    end
    core.platform.api.C_Item = {
        GetItemNameByID = function()
            return asked and now >= asked + 4 and "Artiglio di prova" or nil
        end,
        RequestLoadItemDataByID = function()
            asked = now
        end,
    }
    repeat
        index:advance()
        now = now + index:wait()
    until not index:pending()
    equal(asked, 0)
    equal(#index:find("artiglio", {}).items, 1)
    -- One that never arrives does not keep the page waiting for long.
    wanted, now = 19862, 0
    core.platform.api.C_Item.GetItemNameByID = function() end
    index:reset()
    repeat
        index:advance()
        now = now + index:wait()
    until not index:pending()
    assert(now <= 12)
end)

test("search: a recipe is one row with who knows it; artisans come first", function()
    local core, cores = guild()
    local index = Index.new(core)
    local function teach(guid, profile)
        profile.professions =
            { observedAt = 1, values = { { id = 165, rank = 300, maximum = 300, slot = 1 } } }
        profile.recipes = {
            [165] = {
                name = "Leatherworking",
                values = {
                    [10] = { name = "Viper Cloak", output = { item = 8347 }, observedAt = 1 },
                    [11] = { name = "Bear Viper", output = { item = 8348 }, observedAt = 1 },
                },
            },
        }
        return guid
    end
    local second = teach(cores[2].character, addon.Store.remoteProfile(core.guild, cores[2].character, true))
    local third = teach(cores[3].character, addon.Store.remoteProfile(core.guild, cores[3].character, true))
    core.crafting.registered = function(_, guid)
        return guid == third
    end
    local rows = index:find("viper", {}).recipes
    equal(list(rows), "Viper Cloak,Bear Viper")
    equal(#rows[1].members, 2)
    equal(rows[1].artisan.guid, third)
    assert(second ~= third)
    equal(index:find("healer", {}).members[1].member.guid, second)
end)
