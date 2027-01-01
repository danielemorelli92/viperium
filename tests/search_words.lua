-- The words of the players in Cerca (SearchWords): what each one opens, the
-- shortcuts before typing and the search from chat.
local addon, World, equal, test = ...
local L = addon.L

-- The window opens once, for the first test that needs it: a Warrior of level
-- 58, leatherworker and cook, whose guild has events but no raid with reserves.
local stage
local function open()
    stage = stage or assert(loadfile("tests/preview_world.lua"))()(addon, World)
    stage.ui:navigate("search")
    stage.client.settle()
    return stage.ui.search, stage.ui
end

-- What the first answer leads to, as one word.
local function first(index, word, pages)
    local result = index:find(word, pages)
    local row = result and result[result.order[1]][1] or result and result.pages[1]
    if not row then
        return "nothing"
    elseif row.go then
        return row.go .. ":" .. tostring(row.target)
    end
    return row.dungeon and "dungeon:" .. row.dungeon or row.faction and "faction" or row.page or "other"
end

-- Each line: where it leads, then the words.
local expected = {
    { "bisRoad", "bis", "pre-raid", "preraid", "Pre Raid", "set" },
    {
        "upgrades",
        "equipaggiamento",
        "gear",
        "equip",
        "pezzi",
        "migliorie",
        "upgrade",
        "borse",
        "borsa",
        "bag",
    },
    { "chapter:talents", "talenti", "talents", "spec" },
    { "chapter:rotation", "rotazione", "rotation", "abilità", "abilita" },
    { "chapter:gear", "consumabili", "pozioni", "statistiche", "stat" },
    { "classGuide", "build", "guida", "guide", "classe", "warrior", "Guerriero" },
    { "classGuide#pvp", "pvp", "bg", "battleground", "campi di battaglia" },
    { "profession:165", "conciatura", "leatherworking", "cuoio" },
    { "profession:185", "cucina", "cooking" },
    { "profession:356", "pesca", "fishing" },
    -- Not learned.
    { "rewardRecipeMaterials", "professioni", "miniera", "minatore", "mining", "erbe", "sarto", "fabbro" },
    { "recipeExchange", "ricette", "ricetta", "recipe", "pattern", "schema" },
    { "rewardExperience", "missioni", "missione", "quest", "esperienza", "livellare", "exp", "xp", "zona" },
    { "dungeonLoot", "dungeon", "mappa", "mappe", "boss", "bottino", "loot", "istanza" },
    { "rewardAccess", "chiave", "chiavi", "accesso", "attunement", "key" },
    { "reputations", "reputazione", "rep", "fazione", "fazioni" },
    { "faction", "argent dawn" },
    { "collection", "cavalcatura", "mount", "oggetti", "pet" },
    { "groups", "gruppo", "gruppi", "compagni", "cerca", "party", "lfg" },
    { "groups#help", "aiuto", "aiutare", "help" },
    { "crafting", "artigianato", "ordine", "ordini", "ordinare", "craft" },
    { "crafting#registration", "artigiano" },
    -- No raid with its reserves open: the page of the raids.
    { "goals", "raid", "soft reserve", "reserve", "sr" },
    { "calendar", "eventi", "evento", "serata", "calendario", "feste" },
    { "competitions", "gara", "gare" },
    { "tournaments", "torneo", "tornei" },
    { "members", "gilda", "membri" },
    { "announcements", "annunci" },
    { "recruiting", "reclutamento", "recluta" },
    { "treasury", "scaglie", "punti", "premi", "bottega" },
    { "discord", "discord", "telegram" },
    { "guildBoard", "quadro" },
    { "options", "opzioni", "impostazioni", "minimappa", "dimensione", "finestra", "scala", "seguimi" },
    { "options", "guidami", "freccia", "tasto", "generali" },
    { "notificationSettings", "avvisi", "avviso" },
    { "sounds", "suono", "suoni", "audio", "silenzio" },
    { "notifications", "notifiche" },
    { "news:nil", "novita", "novità", "versione", "aggiornamento" },
    { "awardLog", "registro" },
    { "publicCopies", "dati" },
    { "diagnostics", "diagnostica" },
    { "dungeon:onyxiasLair", "onyxia", "ony" },
    { "dungeon:maraudon", "maraudon", "mara", "mar" },
    { "dungeon:blackrockDepths", "brd", "blackrock" },
    { "dungeon:upperBlackrockSpire", "ubrs", "UBRS" },
    { "dungeon:lowerBlackrockSpire", "lbrs" },
    { "dungeon:ragefireChasm", "rfc" },
    { "dungeon:wailingCaverns", "wc" },
    { "dungeon:deadmines", "vc", "deadm" },
    { "dungeon:shadowfangKeep", "sfk" },
    { "dungeon:blackfathomDeeps", "bfd" },
    { "dungeon:gnomeregan", "gnomer" },
    { "dungeon:razorfenKraul", "rfk" },
    { "dungeon:razorfenDowns", "rfd" },
    { "dungeon:scarletArmory", "sm", "sm arm" },
    { "dungeon:scarletLibrary", "sm lib" },
    { "dungeon:scarletCathedral", "sm cath" },
    { "dungeon:scarletGraveyard", "sm gy" },
    { "dungeon:uldaman", "ulda" },
    { "dungeon:zulfarrak", "zf" },
    { "dungeon:sunkenTemple", "st" },
    { "dungeon:direMaulEast", "dm", "dm east" },
    { "dungeon:direMaulNorth", "dm north" },
    { "dungeon:direMaulWest", "dm west" },
    { "dungeon:scholomance", "scholo" },
    { "dungeon:stratholme", "strat" },
}

test("search: the words of every day have the answer they ask for first", function()
    local view, ui = open()
    local pages, wrong = ui:searchPages(), {}
    for _, line in ipairs(expected) do
        for index = 2, #line do
            local found = first(view.index, line[index], pages)
            if found ~= line[1] then
                wrong[#wrong + 1] = line[index] .. " = " .. found
            end
        end
    end
    equal(table.concat(wrong, ", "), "")
end)

test("search: no word of the table is without an answer, at any level", function()
    local view, ui = open()
    local words = addon.SearchWords
    local lists = { words.classes[1] }
    for key, list in pairs(words.dungeons) do
        assert(addon.DungeonData.instances[key], key)
        lists[#lists + 1] = list
    end
    for id, list in pairs(words.professions) do
        assert(L.professionNames[id], id)
        lists[#lists + 1] = list
    end
    for _, place in ipairs(words.places) do
        for _, key in ipairs(place.pages) do
            assert(ui.tabs[key], key)
        end
        lists[#lists + 1] = place.words
    end
    -- A member without charges at the last level: the fewest pages.
    local few = {}
    for _, page in ipairs(ui:searchPages()) do
        if page.key ~= "rewardExperience" and page.key ~= "recruiting" and page.key ~= "guildBoard" then
            few[#few + 1] = page
        end
    end
    local missing = {}
    for _, pages in ipairs({ ui:searchPages(), few }) do
        for _, list in ipairs(lists) do
            for _, word in ipairs(list) do
                local result = view.index:find(word, pages)
                if #result.pages == 0 or result.pages[1].rank ~= 0 then
                    missing[#missing + 1] = word
                end
            end
        end
    end
    equal(table.concat(missing, ", "), "")
    equal(first(view.index, "quest", few), "classGuide#quests")
    equal(first(view.index, "livellare", few), "bisRoad")
end)

test("search: one dungeon brings its access, its quests and who to go with", function()
    local view, ui = open()
    local pages = ui:searchPages()
    view.index:find("ubrs", pages)
    view.index.expeditions = { upperBlackrockSpire = { id = 9 } }
    local function names(word)
        local list = {}
        for index, row in ipairs(view.index:find(word, pages).pages) do
            list[index] = row.go or row.boss and "boss" or "page"
        end
        return table.concat(list, " ")
    end
    equal(names("ubrs"), "page access quests group")
    equal(names("upper black"), "page access quests group")
    equal(names("lbrs"), "page quests")
    -- More than one: only their pages.
    equal(names("dire maul"), "page page page")
    equal(names("blackrock"), "page page page")
    view.index:reset()
end)

test("search: two letters find whole words and where words begin", function()
    local view, ui = open()
    local pages = ui:searchPages()
    for _, row in ipairs(view.index:find("ra", pages).pages) do
        assert((row.match .. " " .. table.concat(row.words or {}, " ")):find("%f[%w]ra"), row.name)
    end
    local inside = false
    for _, row in ipairs(view.index:find("rau", pages).pages) do
        inside = inside or row.dungeon == "maraudon"
    end
    equal(inside, true)
    -- A name that begins with the words goes before one that has them later.
    local index = addon.SearchIndex.new(stage.core)
    index.items = {
        { id = 1, name = "Grande ascia", match = "grande ascia" },
        { id = 2, name = "Lascia", match = "lascia" },
        { id = 3, name = "Ascia", match = "ascia" },
    }
    local found = index:find("ascia", {}).items
    equal(found[1].id .. found[2].id .. found[3].id, "312")
    -- Nothing in the pages: the items stay first.
    equal(index:find("ascia", {}).order[1], "items")
end)

test("search: the places are read once, not at each letter", function()
    local view, ui = open()
    local index, prepared = addon.SearchIndex.new(stage.core), 0
    local prepare = index.prepare
    function index:prepare(pages)
        prepared = prepared + 1
        prepare(self, pages)
    end
    local pages = ui:searchPages()
    for _, word in ipairs({ "ub", "ubr", "ubrs" }) do
        index:find(word, pages)
    end
    index:shortcuts(pages)
    equal(prepared, 1)
    assert(view)
end)

test("search: before typing there are six shortcuts, and Enter opens none", function()
    local view, ui = open()
    view.field:SetText("")
    view:draw()
    local rows = view.sections.shortcuts.rows
    equal(view.sections.shortcuts.shown, 6)
    equal(view.note:GetText(), "")
    equal(view.first, nil)
    equal(rows[1].entry.dungeon, (addon.DungeonCatalogue.forLevel(58)))
    equal(rows[2].entry.page, "classGuide")
    equal(rows[3].entry.page, "bisRoad")
    equal(rows[4].entry.go, "event")
    equal(rows[5].entry.page, "groups")
    equal(rows[6].entry.page, "options")
    rows[6]:Click()
    equal(ui.page, "options")
    -- Results take their place.
    view = open()
    view.field:SetText("ubrs")
    view:draw()
    equal(view.sections.shortcuts.shown, 0)
    equal(rows[1]:IsShown(), false)
    equal(view.first.dungeon, "upperBlackrockSpire")
    -- Nothing planned: the calendar says so.
    local calendar = stage.core.calendar
    calendar.data = function()
        return {}
    end
    local row = view.index:shortcuts({ { key = "calendar", name = "Calendario" } })[1]
    calendar.data = nil
    equal(row.detail, L.homeNoEvents)
end)

test("search: each kind of place opens", function()
    local function choose(word)
        local view, ui = open()
        view.field:SetText(word)
        view:draw()
        view:choose(view.first)
        stage.client.settle()
        equal(stage.client.errors[1], nil)
        return ui
    end
    local ui = choose("rotazione")
    equal(ui.page, "classGuide")
    equal(ui.classGuide.section, "rotation")
    ui = choose("talenti")
    equal(ui.classGuide.section, "talents")
    equal(choose("conciatura").page, "rewardRecipeMaterials")
    ui = choose("aiutare")
    equal(ui:currentTab(), "groups#help")
    ui = choose("novità")
    equal(ui.frame.newsWindow:IsShown(), true)
    ui.frame.newsWindow:Hide()
    local function around(number, word)
        local view = open()
        view.field:SetText(word)
        view:draw()
        view:choose(view.result.pages[number])
        stage.client.settle()
        equal(stage.client.errors[1], nil)
    end
    around(2, "ubrs")
    equal(ui.page, "rewardAccess")
    equal(ui.rewardAccess.target, "ubrs")
    around(3, "ubrs")
    equal(ui.page, "activities")
    equal(ui.activities.chapter, "quests")
    around(3, "brd")
    equal(ui.page, "groups")
    equal(ui.groups.screen, "form")
    local view = open()
    view:choose(view.index:shortcuts(ui:searchPages())[4])
    equal(ui.page, "calendar")
end)

test("search: /vm opens it with the words, and the other commands stay", function()
    local view, ui = open()
    local run, discovered = addon.Commands.run, 0
    ui.core.discover = function()
        discovered = discovered + 1
    end
    ui.frame:Hide()
    ui:navigate("overview")
    run(ui, "ubrs")
    equal(ui.frame:IsShown(), true)
    equal(ui.page, "search")
    equal(view.field:GetText(), "ubrs")
    equal(view.first.dungeon, "upperBlackrockSpire")
    run(ui, "  cerca  sm lib ")
    equal(view.field:GetText(), "sm lib")
    run(ui, "Cerca")
    equal(view.field:GetText(), "")
    equal(view.sections.shortcuts.shown, 6)
    equal(discovered, 0)
    run(ui, "sincronizza")
    equal(discovered, 1)
    -- What is no command is only searched: no guild is authorized from chat.
    local own = ui.core.settings.guildHash
    run(ui, "autorizza " .. string.rep("b", 64))
    equal(ui.page, "search")
    equal(ui.core.settings.guildHash, own)
    run(ui, "cerca")
    run(ui, "aiuto")
    equal(view.field:GetText(), "")
    ui.core.discover = nil
end)

test("search: the words written while the addon reads the guild find its pages later", function()
    local view, ui = open()
    ui:navigate("overview")
    local core, pages = ui.core, ui.searchPages
    function core.ready()
        return false
    end
    function ui.searchPages()
        return {}
    end
    addon.Commands.run(ui, "bis")
    equal(ui.page, "search")
    equal(view.field:GetText(), "bis")
    equal(view.result.pages[1].page, nil)
    core.ready, ui.searchPages = nil, pages
    ui:refresh()
    equal(view.field:GetText(), "bis")
    equal(view.first.page, "bisRoad")
    -- The page made after the command takes the words by itself.
    ui.typedSearch = "brd"
    view.pane:GetScript("OnUpdate")(view.pane, 0.02)
    equal(view.field:GetText(), "brd")
    equal(view.first.dungeon, "blackrockDepths")
    ui:navigate("overview")
end)

test("the guide has one name for who plays: Guidami, never Seguimi", function()
    local files = 0
    for _, manifest in ipairs({ "Viperium/Viperium.toc", "ViperiumDB/ViperiumDB.toc" }) do
        for name in io.lines(manifest) do
            -- The search still knows the old name.
            local file = name:match("^[%w_]+%.lua$")
                and name ~= "SearchWords.lua"
                and manifest:match("^%w+/") .. name
            for line in io.lines(file or manifest) do
                local text = line:gsub("%-%-.*$", "")
                assert(not file or not text:find("Seguimi", 1, true), file and file .. ": " .. line)
            end
            files = files + (file and 1 or 0)
        end
    end
    assert(files > 400, files)
end)
