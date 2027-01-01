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
                        -- Less than one in two thousand is not a chance to show.
                        assert(type(fact) == "string" or fact[2] ~= "0%", row.id)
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
    equal(facts[L.howTo.chance], "0,8%")
    -- Two hundredths of a percent are not "0%".
    equal(read(core, 14660)[L.howTo.chance], L.howToHardlyEver)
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
        equal(facts[L.howTo.make], "No, non hai Blacksmithing")
        equal(facts[L.howToGetRecipe], nil)
        equal(how.place, nil)
        equal(brief, "Blacksmithing 290 · Da un artigiano")

        mine, learned = { id = 164, rank = 275 }, false
        facts, how, brief = read(core, 12633)
        equal(facts[L.howTo.make], "Non ancora: ti mancano la ricetta e 15 punti di Blacksmithing")
        equal(facts[L.howToGetRecipe], true)
        equal(brief, "Blacksmithing 290 · Ti manca la ricetta")
        local sources = addon.RecipeSources.all({ item = 12711, spell = 16724 }, core)
        assert(#sources > 0)
        equal(how.mapCaption, L.howToMapRecipe)

        mine.rank = 300
        equal(read(core, 12633)[L.howTo.make], L.howToMake.recipe)

        learned = nil
        assert(read(core, 12633)[L.howTo.make]:find("Apri Blacksmithing", 1, true))

        learned = true
        facts, how, brief = read(core, 12633)
        equal(facts[L.howTo.make], L.howToMake.yes)
        equal(facts[L.howToGetRecipe], nil)
        equal(facts[L.howToMaterials], true)
        equal(how.place, nil)
        equal(brief, "Blacksmithing 290 · Puoi farlo")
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
    -- Every piece of every dungeon: a chance too small to write is not said.
    for id, chances in addon.ItemSourceData.dungeons:gmatch("(%d+);([%d:,]+)") do
        for npc in chances:gmatch("(%d+):") do
            local chance = Sources.dungeonChance(tonumber(id), { key = "dungeon:x:boss:" .. npc })
            assert(chance == nil or chance >= 5, id)
        end
    end
end)

local function described(core, id, code)
    return Sources.describe(core, id, Gear.source(core, id, code))
end

test("item sources: the map has every known place of the enemies", function()
    local core = connected(1)
    local how = described(core, 899, "d217@10")
    local places = Sources.places(how)
    equal(#places, 1)
    equal(places[1].map, 1431)
    assert(#places[1].points > 5, #places[1].points)
    equal(Sources.places(how), places, "worked out once")
    -- Where the enemy named by the text stands is one of them.
    local near
    for _, point in ipairs(places[1].points) do
        near = near
            or math.abs(point[1] * 100 - how.place.x) < 0.5
                and math.abs(point[2] * 100 - how.place.y) < 0.5
    end
    assert(near)
    -- A chest and a merchant.
    equal(#Sources.places(described(core, 12253, "v11874@8")), 0)
end)

test("item sources: a random drop shows where the enemies of its level stand", function()
    local checked = 0
    for _, slot in ipairs(slots) do
        for _, row in ipairs(Gear.list(slot)) do
            if ("," .. row.sources):find(",w", 1, true) then
                local entry = Sources.read(row.id)
                local random = entry.facts[1]
                if random and random.letter == "w" and random[2] ~= "" then
                    local _, zones = random[2]:gsub("%d+", "")
                    local how = { ground = { maps = random[2] } }
                    how.ground.low, how.ground.high = random[1]:match("(%d+)%-(%d+)")
                    how.ground.low, how.ground.high = tonumber(how.ground.low), tonumber(how.ground.high)
                    local places = Sources.places(how)
                    equal(#places, zones, tostring(row.id))
                    for _, place in ipairs(places) do
                        for _, point in ipairs(place.points) do
                            assert(point[1] > 0 and point[1] < 1 and point[2] > 0 and point[2] < 1)
                        end
                    end
                    checked = checked + 1
                end
            end
        end
    end
    assert(checked > 1400, checked)
end)

test("item sources: the map button leads into the zone chosen on the small map", function()
    local core = connected(1)
    local how = described(core, 809, "w")
    local places = Sources.places(how)
    equal(#places, 3)
    local open, asked = addon.WorldMap.open, nil
    addon.WorldMap.open = function(_, map, x, y)
        asked = { map, x, y }
        return true
    end
    local ok, problem = pcall(function()
        assert(not Sources.open(core, how), "no single place")
        assert(Sources.open(core, how, places[2].map))
        equal(asked[1], places[2].map)
        assert(asked[2] > 1 and asked[2] < 100 and asked[3] > 1 and asked[3] < 100)
    end)
    addon.WorldMap.open = open
    assert(ok, problem)
end)

-- 31 December 2026: the owner went to one point of Felwood and found nobody.
test("item sources: a drop shows the whole area of its creature", function()
    local area = Sources.area("Jadefire Trickster", 1448)
    equal(area.key, "d7107")
    assert(#Sources.points(area.key, 1448) > 10)
    -- The arrow leads among them, not to the lone one near Jaedenar.
    assert(area.x > 41 and area.x < 46 and area.y > 13 and area.y < 20, area.x .. " " .. area.y)
    equal(Sources.area("Jadefire Trickster", 1449), nil)
    equal(Sources.area("Nobody", 1448), nil)
    local source = addon.ProfessionAdvice.located({ npc = "Jadefire Trickster", map = 1448 })
    equal(source.area, "d7107")
    local core, led = connected(1), nil
    local lead, shared = addon.WorldMap.lead, addon.SourceMapView.shared
    local opened
    addon.WorldMap.lead = function(_, map, x, y)
        led = { map, x, y }
    end
    addon.SourceMapView.shared = function()
        return {
            open = function(title, _, places, map)
                opened = { title, #places[1].points, map }
            end,
        }
    end
    local ok, problem = pcall(function()
        assert(Sources.show(core, { spots = { "d7107" }, place = { map = 1448, x = 41, y = 21 } }, nil, "A"))
        equal(opened[1], "A")
        assert(opened[2] > 10)
        equal(opened[3], 1448)
        equal(led[2], area.x)
    end)
    addon.WorldMap.lead, addon.SourceMapView.shared = lead, shared
    assert(ok, problem)
end)

test("every supply has a merchant with its place, in each city of the Horde", function()
    local model = addon.RewardRecipeMaterials
    local core = connected(1)
    for item in pairs(addon.ProfessionCostsData.supplies) do
        local vendor = assert(model.guidamiMerchantSource(core, item), item)
        equal(vendor.map, 1454, item)
        assert(vendor.x > 0 and vendor.x < 1 and vendor.y > 0 and vendor.y < 1)
        assert(vendor.place:find("%d+%.%d, %d+%.%d"), vendor.place)
    end
    equal(model.guidamiMerchantSource(core, 1), nil)
    equal(addon.ProfessionAdvice.merchant("Werg Thickblade").map, 1420)
    -- Of no list: who the guild saw selling it.
    core.fieldData.prices = function(_, kind, item)
        return kind == "P" and item == 1 and { { price = 5, reaction = 4, npc = 77 } } or {}
    end
    core.fieldData.npc = function(_, id)
        return id == 77 and { name = "Zul", map = 1454, x = 50, y = 25 } or nil
    end
    local seen = model.guidamiMerchantSource(core, 1)
    equal(seen.name, "Zul")
    equal(seen.x, 0.5)
end)

test("a craft asks for the rank its trainer asks for", function()
    local ranks, compared = {}, 0
    for _, rows in pairs(addon.TrainerRecipes) do
        for _, row in ipairs(rows) do
            ranks[row[1]] = row[2]
        end
    end
    for _, slot in ipairs(slots) do
        for _, row in ipairs(Gear.list(slot)) do
            for _, fact in ipairs((Sources.read(row.id) or {}).facts or {}) do
                local asked = fact.letter == "c" and ranks[tonumber(fact[1])]
                if asked then
                    compared = compared + 1
                    equal(tonumber(fact[2]), asked, fact[1])
                end
            end
        end
    end
    assert(compared > 20)
end)

-- Dun Morogh, Elwynn Forest, Loch Modan, Westfall, Teldrassil and Darkshore.
test("nobody is sent to the first zones of the Alliance for a random drop", function()
    for _, slot in ipairs(slots) do
        for _, row in ipairs(Gear.list(slot)) do
            for _, fact in ipairs((Sources.read(row.id) or {}).facts or {}) do
                for map in (fact.letter == "w" and fact[2] or ""):gmatch("%d+") do
                    for _, land in ipairs({ 1426, 1429, 1432, 1436, 1438, 1439 }) do
                        assert(tonumber(map) ~= land, row.id .. " in " .. map)
                    end
                end
            end
        end
    end
end)
