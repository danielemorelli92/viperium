-- How to get a piece found outside the dungeons (ItemSources), on the data the
-- addon ships.
local addon, World, equal, test = ...
local Sources, Gear, L = addon.ItemSources, addon.WorldGear, addon.L

local slots = { "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet" }
for _, name in ipairs({ "Finger", "Trinket", "Weapon", "OffHand", "Ranged" }) do
    slots[#slots + 1] = name
end

local function connected(classID)
    local world = World.new()
    local player = world:player("Source" .. classID, 1)
    player.classID, player.level = classID, 58
    local core = world:connect(player)
    world:step(4)
    local clock = 0
    core.platform.api.GetTime = function()
        clock = clock + 60
        return clock
    end
    return core
end

local function rowOf(id)
    for _, slot in ipairs(slots) do
        for _, row in ipairs(Gear.list(slot)) do
            if row.id == id then
                return row
            end
        end
    end
end

-- Facts by name, sentences and titles by their text.
local function read(core, id, index)
    local codes = {}
    for code in assert(rowOf(id), id).sources:gmatch("[^,]+") do
        codes[#codes + 1] = code
    end
    local source = Gear.source(core, id, codes[index or 1])
    local how = Sources.describe(core, id, source)
    local facts = {}
    for _, fact in ipairs(how and how.facts or {}) do
        if type(fact) == "string" then
            facts[fact] = true
        elseif fact.title then
            facts[fact.title] = true
        else
            facts[fact[1]] = facts[fact[1]] or fact[2]
        end
    end
    return facts, how, Sources.brief(core, id, source)
end

test("item sources: every item outside the dungeons says how to get it", function()
    local core = connected(1)
    local checked = 0
    -- Bound recipes are listed only for who has the profession.
    local profession = Gear.profession
    Gear.profession = function(_, id)
        return { id = id, rank = 300 }
    end
    local ok, problem = pcall(function()
        for _, slot in ipairs(slots) do
            for _, row in ipairs(Gear.list(slot)) do
                assert(Sources.read(row.id), row.id)
                for code in row.sources:gmatch("[^,]+") do
                    local source = Gear.source(core, row.id, code)
                    local how = Sources.describe(core, row.id, source)
                    assert(how and #how.facts > 0, row.id .. " " .. code)
                    assert(Sources.brief(core, row.id, source), row.id .. " " .. code)
                    for _, fact in ipairs(how.facts) do
                        assert(type(fact) == "string" or fact.title or fact[2] ~= "", row.id)
                    end
                    checked = checked + 1
                end
            end
        end
    end)
    Gear.profession = profession
    assert(ok, problem)
    assert(checked > 4200, checked)
end)

test("item sources: a random drop gives the enemies' level and the auction house", function()
    local core = connected(11)
    local facts, how, brief = read(core, 943)
    equal(facts[L.howTo.from], "Nemici di livello 45-51")
    equal(facts[L.howTo.auction], L.howToAuctionSearch)
    equal(facts[L.howToRandom], true)
    equal(how.place, nil)
    equal(brief, "Nemici di livello 45-51")
end)

test("item sources: chests and named creatures come with their chance", function()
    local core = connected(11)
    local facts = read(core, 18709)
    equal(facts[L.howTo.inside], "Arena Treasure Chest")
    equal(facts[L.howTo.chance], "5,3%")
    equal(facts[L.howToRandom], nil)
    facts = read(core, 899)
    equal(facts[L.howTo.from], "Venom Web Spider")
    equal(facts[L.howTo.chance], "1%")
end)

test("item sources: nothing the Alliance alone gets, nor rank gear nobody sells", function()
    for _, id in ipairs({ 18854, 17901, 19084, 16369, 16537, 19538 }) do
        equal(rowOf(id), nil)
    end
    -- "of the Champion" names a random piece too.
    assert(rowOf(7538).sources:find("w", 1, true))
end)

test("item sources: rank gear asks honor and marks, the epic one a seal", function()
    local core = connected(8)
    local facts, how, brief = read(core, 272504)
    equal(facts[L.howTo.price], "7.500 Onore, 10 Marchi di Darkspear Islands")
    assert(facts[L.howTo.seal]:find("grado 9", 1, true))
    equal(how.place.map, 1454)
    equal(brief, "Grado 9, 7.500 Onore")
end)

test("item sources: a crafted piece says what is missing and where the recipe is", function()
    local core = connected(1)
    -- Whitesoul Helm: Blacksmithing 290.
    local mine, learned
    local profession = Gear.profession
    Gear.profession = function()
        return mine
    end
    core.recipes.learning = function(_, recipe)
        equal(recipe.spell, 16724)
        return learned
    end
    local ok, problem = pcall(function()
        local facts, how, brief = read(core, 12633)
        equal(facts[L.howTo.make], "No, non hai Forgiatura")
        equal(facts[L.howToGetRecipe], nil)
        equal(how.place, nil)
        equal(brief, "Forgiatura 290 · Da un artigiano")

        mine, learned = { id = 164, rank = 275 }, false
        facts, how, brief = read(core, 12633)
        equal(facts[L.howTo.make], "Non ancora: ti mancano la ricetta e 15 punti di Forgiatura")
        equal(facts[L.howToGetRecipe], true)
        equal(brief, "Forgiatura 290 · Ti manca la ricetta")
        local sources = addon.RecipeSources.all({ item = 12711, spell = 16724 }, core)
        assert(#sources > 0)
        equal(how.mapCaption, L.howToMapRecipe)

        mine.rank = 300
        equal(read(core, 12633)[L.howTo.make], L.howToMake.recipe)

        learned = nil
        assert(read(core, 12633)[L.howTo.make]:find("Apri Forgiatura", 1, true))

        learned = true
        facts, how, brief = read(core, 12633)
        equal(facts[L.howTo.make], L.howToMake.yes)
        equal(facts[L.howToGetRecipe], nil)
        equal(facts[L.howToMaterials], true)
        equal(how.place, nil)
        equal(brief, "Forgiatura 290 · Puoi farlo")
    end)
    Gear.profession = profession
    assert(ok, problem)
end)

test("item sources: a quest leads to the first of its chain still to do", function()
    local core = connected(11)
    local done, active = {}, {}
    core.platform.api.C_QuestLog = {
        IsQuestFlaggedCompleted = function(id)
            return done[id] == true
        end,
        IsOnQuest = function(id)
            return active[id] == true
        end,
    }
    -- 27 to 31: the chain of the aquatic form.
    local first, count = Sources.nextQuest(core.platform, 31)
    equal(first, 27)
    equal(count, 4 - 1)
    done[27] = true
    first, count = Sources.nextQuest(core.platform, 31)
    equal(first, 28)
    equal(count, 2)
    active[28] = true
    equal((Sources.nextQuest(core.platform, 31)), 28)
    done[28], done[30] = true, true
    first, count = Sources.nextQuest(core.platform, 31)
    equal(first, 31)
    equal(count, 0)
end)

test("item sources: a dungeon piece names its boss and the chance", function()
    local core = connected(1)
    -- Gizlock's Hypertech Buckler, Maraudon.
    local source = addon.RewardEquipmentReader.dungeonSources("maraudon", 17718, "unknown")[1]
    local how = Sources.describe(core, 17718, source)
    equal(how.facts[1][1], L.howTo.from)
    equal(how.facts[1][2], source.name)
    equal(how.facts[2][1], L.howTo.chance)
    assert(how.facts[2][2]:find("%%$"))
end)
