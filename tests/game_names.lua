local addon, _, equal, test = ...
local Names, Catalog = addon.GameNames, addon.NameCatalog

-- A stand-in for the parts of QuestIT that GameNames calls, with names of
-- our own. settings plays the player's QuestIT options.
local function questIT(settings)
    local items = { ["Test Pants"] = "Pantaloni di Prova", ["Pattern: Test"] = "Schema: Prova" }
    return {
        Core = {
            Italian = function()
                return settings.language ~= "en"
            end,
            Enabled = function(area)
                return settings.language ~= "en" and not settings[area]
            end,
            NameLevel = function()
                return settings.level or "ufficiale"
            end,
        },
        Viewer = {
            ItemNameIT = function(name)
                return settings.language ~= "en" and items[name] or nil
            end,
            ItalianTitle = function(id, title)
                return id == 7 and title == "Test Quest" and "Missione di Prova" or nil
            end,
            ObjectiveTextIT = function(_, text)
                return text == "0/3 Test Pants" and "0/3 Pantaloni di Prova" or text
            end,
        },
        Interface = {
            SpellName = function(name)
                local spells = {
                    ["Smelt Test"] = "Fusione di Prova",
                    ["Test Strike"] = "Assalto di Prova",
                    ["Strike"] = "Assalto",
                    ["Nature's Test"] = "Prova della Natura",
                }
                return settings.language ~= "en" and spells[name] or nil
            end,
            PlaceName = function(name)
                return settings.language ~= "en" and name == "Test Bluff" and "Picco di Prova" or nil
            end,
        },
        Npc = {
            NameByName = function(name, kind)
                return name == "Test Boar" and kind == "mostro" and "Cinghiale di Prova" or nil
            end,
        },
        Search = {
            Find = function(text)
                return false, text == "pantaloni di prova" and { { en = "Test Pants" } } or {}
            end,
        },
        NpcNamesByIDIT = {
            [1] = { ["Test Trainer"] = { [3] = "Istruttrice di Prova" } },
            [2] = { ["Test Twin"] = { [3] = "Gemello Uno" } },
            [3] = { ["Test Twin"] = { [3] = "Gemello Due" } },
        },
    }
end

local function with(root, run)
    local previous = rawget(_G, "QuestIT")
    rawset(_G, "QuestIT", root)
    local ok, message = pcall(run)
    rawset(_G, "QuestIT", previous)
    if not ok then
        error(message, 0)
    end
end

local function expectOriginals()
    equal(Names.item("Test Pants"), "Test Pants")
    equal(Names.recipe("Smelt Test"), "Smelt Test")
    equal(Names.quest(7, "Test Quest"), "Test Quest")
    equal(Names.npc("Test Trainer"), "Test Trainer")
    equal(Names.originalItem("Pantaloni di Prova"), nil)
    equal(Names.item(nil), nil)
    equal(Names.npc(nil), nil)
    equal(Names.quest(7, nil), nil)
    equal(Names.objective(7, "0/3 Test Pants"), "0/3 Test Pants")
    equal(Names.objective(7, nil), nil)
end

test("names stay original without QuestIT, with it in English or with changed internals", function()
    with(nil, expectOriginals)
    with(questIT({ language = "en" }), expectOriginals)
    with({}, expectOriginals)
    with("QuestIT", expectOriginals)
    local broken = questIT({})
    for _, part in ipairs({ "Core", "Viewer", "Interface", "Npc", "Search" }) do
        for method in pairs(broken[part]) do
            broken[part][method] = function()
                error("changed")
            end
        end
    end
    with(broken, expectOriginals)
end)

test("a profession read from the client is named as in our texts", function()
    equal(Names.profession("Cooking"), "Cooking")
    local italian, cooking = addon.Terms.italian, addon.L.professionNames[185]
    addon.Terms.italian = function()
        return true
    end
    addon.L.professionNames[185] = "Cucina"
    local cooked, other, none =
        Names.profession("Cooking"), Names.profession("Sartoria"), Names.profession(nil)
    addon.Terms.italian, addon.L.professionNames[185] = italian, cooking
    equal(cooked, "Cucina")
    equal(other, "Sartoria")
    equal(none, nil)
end)

test("names follow QuestIT and its settings", function()
    local settings = {}
    with(questIT(settings), function()
        equal(Names.item("Test Pants"), "Pantaloni di Prova")
        equal(Names.item("Unknown Pants"), "Unknown Pants")
        equal(Names.recipe("Test Pants"), "Pantaloni di Prova")
        equal(Names.recipe("Smelt Test"), "Fusione di Prova")
        equal(Names.quest(7, "Test Quest"), "Missione di Prova")
        equal(Names.quest(8, "Test Quest"), "Test Quest")
        equal(Names.objective(7, "0/3 Test Pants"), "0/3 Pantaloni di Prova")
        equal(Names.objective(7, "Speak with Test"), "Speak with Test")
        equal(Names.npc("Test Boar", true), "Cinghiale di Prova")
        equal(Names.npc("Test Trainer"), "Istruttrice di Prova")
        -- Two creatures share the name and QuestIT tells them apart.
        equal(Names.npc("Test Twin"), "Test Twin")
        equal(Names.source({ kind = "bank", name = "Test Trainer" }), "Test Trainer")
        settings.level = "usato"
        equal(Names.npc("Test Trainer"), "Test Trainer")
        settings.level, settings.quests, settings.plates = nil, true, true
        equal(Names.quest(7, "Test Quest"), "Test Quest")
        equal(Names.objective(7, "0/3 Test Pants"), "0/3 Test Pants")
        equal(Names.npc("Test Trainer"), "Test Trainer")
    end)
end)

local function client()
    local names = { [5] = "Test Pants" }
    return addon.Platform.new({
        C_Item = {
            GetItemNameByID = function(id)
                return names[id]
            end,
            GetItemInfo = function(id)
                return names[id], "item:" .. id
            end,
            GetItemIDForItemInfo = function(text)
                return text == "Test Pants" and 5 or nil
            end,
        },
        C_QuestLog = {
            GetNumQuestLogEntries = function()
                return 1
            end,
            GetInfo = function()
                return { title = "Test Quest", questID = 7, difficultyLevel = 10, level = 10 }
            end,
            GetTitleForQuestID = function()
                return "Test Quest"
            end,
            IsOnQuest = function()
                return true
            end,
        },
    })
end

test("a search finds an item and a quest by both names", function()
    local platform = client()
    local core = { platform = platform }
    with(questIT({}), function()
        for _, query in ipairs({ "Pantaloni di Prova", "test pants" }) do
            local rows = assert(Catalog.items(core, query, { 5 }))
            equal(#rows, 1)
            equal(rows[1].name, "Pantaloni di Prova")
        end
        -- Not in the bags: the client is asked for the original name.
        equal(#assert(Catalog.items(core, "Pantaloni di Prova")), 1)
        local quests = assert(Catalog.quests(platform))
        equal(quests[1].name, "Missione di Prova")
        equal(#Catalog.results(quests, "test que"), 1)
        equal(#Catalog.results(quests, "missione"), 1)
        equal(#Catalog.results(quests, "altro"), 0)
    end)
    local rows = assert(Catalog.items(core, "test pants", { 5 }))
    equal(rows[1].name, "Test Pants")
    equal(rows[1].original, nil)
end)

test("the members who know a recipe are found by both its names, each name worked out once", function()
    local members, profiles = {}, {}
    for index, recipe in ipairs({ "Test Pants", "Test Pants", "Smelt Test", "Test Pants" }) do
        members[index] = { guid = index, nameKey = "member " .. index, presence = "memberStatusOnline" }
        profiles[index] = {
            recipes = { [1] = { name = "Craft", values = { [100 + index] = { name = recipe } } } },
        }
    end
    profiles[4].recipes[1].values[104].output = { item = 9 }
    local keyed, searchKey = 0, Names.searchKey
    function Names.searchKey(...)
        keyed = keyed + 1
        return searchKey(...)
    end
    local function found(query)
        keyed = 0
        local rows = addon.MemberDirectory.select(members, { name = "", recipe = query }, function(guid)
            return profiles[guid]
        end)
        local names = {}
        for index, member in ipairs(rows) do
            names[index] = member.guid
        end
        table.sort(names)
        return table.concat(names, " ")
    end
    with(questIT({}), function()
        equal(found("pantaloni"), "1 2 4")
        equal(keyed, 2)
        equal(found("test pants"), "1 2 4")
        equal(found("fusione"), "3")
        equal(found("102"), "2")
        equal(found("|cffffffff|hitem:9::::|h[test]|h|r"), "4")
        equal(keyed, 0)
        equal(found("altro"), "")
    end)
    equal(found("pantaloni"), "")
    equal(found("pants"), "1 2 4")
    Names.searchKey = searchKey
end)

test("groups publish the original quest name", function()
    local platform = client()
    with(questIT({}), function()
        equal(Catalog.questName(platform, 7), "Missione di Prova")
        equal((addon.SignalReader.helpQuest(platform, 7, 20)), "Test Quest")
        equal(addon.SignalReader.context(platform).names[7], "Test Quest")
    end)
end)

test("the recommended recipe and the source of a recipe follow QuestIT", function()
    local prices = {
        money = function(_, amount)
            return tostring(amount)
        end,
    }
    local choice =
        { best = { id = 2 }, second = { recipe = { id = 1, name = "Test Pants" }, cost = 9 }, cost = 5 }
    local function texts()
        return addon.ProfessionChoice.facts(prices, choice)[3][2],
            addon.RecipeSources.text({ kind = "drop", name = "Test Boar" }),
            addon.RecipeSources.text({ kind = "vendor", name = "Test Trainer" })
    end
    local L = addon.L
    with(questIT({}), function()
        local second, drop, vendor = texts()
        equal(second, "Pantaloni di Prova")
        equal(drop, L.recipeSourceDrop:format("Cinghiale di Prova"))
        equal(vendor, L.recipeSourceVendor:format("Istruttrice di Prova"))
    end)
    local second, drop, vendor = texts()
    equal(second, "Test Pants")
    equal(drop, L.recipeSourceDrop:format("Test Boar"))
    equal(vendor, L.recipeSourceVendor:format("Test Trainer"))
end)

test("names inside a sentence of ours follow QuestIT, and only whole ones", function()
    local text = "Usa Test Strike, poi Nature’s Test: a Test Bluff c'è Test Trainer. Strike!"
    local quests = { ["Test Quest"] = 7 }
    equal(Names.prose(text), text)
    equal(Names.spell("Test Strike"), "Test Strike")
    with(questIT({ language = "en" }), function()
        equal(Names.prose(text, quests), text)
    end)
    with(questIT({}), function()
        equal(
            Names.prose(text),
            "Usa Assalto di Prova, poi Prova della Natura: a Picco di Prova c'è Istruttrice di Prova. Assalto!"
        )
        equal(Names.prose("Finita Test Quest, torna.", quests), "Finita Missione di Prova, torna.")
        -- The article of the English name gives way to the one of the Italian.
        equal(Names.prose("Lo Nature's Test dura."), "La Prova della Natura dura.")
        equal(
            Names.prose("Usa il Test Strike o un Nature's Test."),
            "Usa l’Assalto di Prova o una Prova della Natura."
        )
        equal(Names.prose("Vai al Test Strike."), "Vai all’Assalto di Prova.")
        -- A longer name QuestIT does not know stays whole.
        for _, whole in ipairs({
            "la Strike Team",
            "il Great Strike",
            "la Order of the Strike",
            "Strike of the Dead",
        }) do
            equal(Names.prose(whole), whole)
        end
        local texts = { id = "Strike", rows = { "Test Strike" } }
        Names.translate(texts, { id = true })
        equal(texts.id, "Strike")
        equal(texts.rows[1], "Assalto di Prova")
    end)
end)
