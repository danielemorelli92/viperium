local _, addon = ...
-- Where a recipe item comes from: the generated table of RecipeSourceData
-- first, then the leveling routes, the reputations and the dungeon journal. A
-- merchant a member of the guild saw selling it comes before all of them.
-- Nothing here reads the client while a list is drawn: everything known about
-- a recipe is put together once, on its first lookup.
local Sources = {}
addon.RecipeSources = Sources

local data = addon.RecipeSourceData
-- The most sources the page shows, and dungeons among them.
Sources.limit, Sources.dungeonLimit = 5, 2

-- Letters of the generated table.
local kinds = {
    v = "vendor",
    a = "alliance",
    q = "quest",
    d = "drop",
    n = "trash",
    w = "world",
    o = "object",
    c = "container",
    f = "fishing",
    t = "trainer",
    m = "maker",
    e = "allianceQuest",
    x = "unfound",
}

local lastResort = { alliance = true, allianceQuest = true, unfound = true }

local packed, routes, routeSpells, reputations, journal, merchants
local known = {}

local function build()
    packed, routes, routeSpells, reputations, journal = {}, {}, {}, {}, {}
    for item, codes in data.items:gmatch("(%d+);([^\n]+)") do
        packed[tonumber(item)] = codes
    end
    addon.ProfessionRoutes.recipeSources(function(source, npc, pattern, spell)
        local entry = { kind = source, name = npc.npc }
        if pattern then
            routes[pattern] = routes[pattern] or entry
        end
        if spell then
            routeSpells[spell] = routeSpells[spell] or entry
        end
    end)
    for _, faction in ipairs(addon.ReputationGuide.factions) do
        for _, reward in ipairs(faction.rewards or {}) do
            if reward.skill and reward.item then
                reputations[reward.item] = reputations[reward.item]
                    or { kind = "reputation", name = faction.name, rank = reward.rank }
            end
        end
    end
    local catalogue = addon.DungeonCatalogue
    for _, dungeon in ipairs(catalogue.journal()) do
        local list = catalogue.lootGroups(dungeon.key)
        for item, groups in pairs(list and list.sources or {}) do
            -- The first boss that drops it, else the dungeon alone.
            local boss
            for _, group in ipairs(groups) do
                if group.kind == "boss" and group.name then
                    boss = group.name
                    break
                end
            end
            journal[item] = journal[item] or {}
            local last = not boss and dungeon.raid or nil
            table.insert(journal[item], { kind = "drop", name = boss, place = dungeon.name, last = last })
        end
    end
end

-- One source of the generated table.
local function unpackSource(code)
    local letter, first, rank = code:match("^(%l)(%d*):?(%d*)")
    local number = tonumber(first)
    local entry = { kind = kinds[letter], place = data.places[tonumber(code:match("@(%d+)"))] }
    if letter == "q" or letter == "e" then
        entry.quest, entry.name = number, data.quests[number]
    elseif letter == "w" then
        entry.low, entry.high = number, tonumber(code:match("%-(%d+)"))
    elseif letter == "o" or letter == "c" or letter == "m" then
        entry.name = data.things[number]
    else
        entry.npc, entry.name, entry.rank = number, data.creatures[number], tonumber(rank)
    end
    return entry
end

-- Everything the addon ships about a recipe, the most useful first.
local function documented(recipe)
    if not packed then
        build()
    end
    local item = recipe.item
    -- Some numbers are both an item and a spell.
    local key = item or recipe.spell and -recipe.spell
    if not key then
        return {}
    end
    if known[key] then
        return known[key]
    end
    local rows, byKind, told = {}, {}, {}
    for code in (packed[item] or ""):gmatch("[^,]+") do
        local entry = unpackSource(code)
        if entry.place then
            told[entry.place] = told[entry.place] or entry.kind == "trash"
        end
        local group = byKind[entry.kind] or {}
        byKind[entry.kind] = group
        group[#group + 1] = entry
    end
    local function add(entry)
        for _, row in ipairs(rows) do
            if
                row.kind == entry.kind
                and row.name == entry.name
                and (not entry.place or row.place == entry.place)
            then
                return
            end
        end
        rows[#rows + 1] = entry
    end
    local function addKind(kind)
        for _, entry in ipairs(byKind[kind] or {}) do
            add(entry)
        end
    end
    local route = routes[item] or routeSpells[recipe.spell]
    if route then
        -- The merchant or creature the leveling guide names, with its place.
        local same
        for _, entry in ipairs(byKind[route.kind] or {}) do
            same = same or entry.name == route.name and entry
        end
        -- The table names quests, the routes who gives them.
        if route.kind ~= "quest" or not byKind.quest then
            add(same or route)
        end
    end
    addKind("vendor")
    if reputations[item] and not byKind.vendor then
        add(reputations[item])
    end
    addKind("quest")
    -- A dungeon without a boss is left out when the table names its common
    -- enemies; a raid comes last, and only when the table does not name it.
    local function addJournal(last)
        for index, entry in ipairs(journal[item] or {}) do
            local named = told[entry.place]
            if last then
                named = named ~= nil
            end
            if index <= Sources.dungeonLimit and entry.last == last and (entry.name or not named) then
                add(entry)
            end
        end
    end
    addJournal()
    for _, kind in ipairs({ "trash", "world", "drop", "object", "container", "maker", "fishing" }) do
        addKind(kind)
    end
    addJournal(true)
    local extra = #rows == 0 and addon.PieceCostData.recipes[recipe.spell]
    if extra then
        add({
            kind = extra.quest and "quest" or "vendor",
            quest = extra.quest,
            npc = extra.npc,
            name = extra.name,
            place = extra.place,
            rank = extra.rank,
            faction = extra.faction,
        })
    end
    if #rows == 0 then
        for _, kind in ipairs({ "trainer", "alliance", "allianceQuest", "unfound" }) do
            addKind(kind)
        end
    end
    for index = #rows, Sources.limit + 1, -1 do
        rows[index] = nil
    end
    known[key] = rows
    return rows
end

-- The merchant the guild saw selling it, when the table does not have it.
local function seen(recipe, core, rows)
    local field = core and core.fieldData
    local sale = field and recipe.item and field:seen("R", recipe.item)
    local npc = sale and field:npc(sale.npc)
    if not npc or not npc.name then
        return nil
    end
    for _, row in ipairs(rows) do
        if row.kind == "vendor" and row.name == npc.name then
            return row
        end
    end
    local maps = npc.map and core.platform.api.C_Map
    local info = maps and core.platform:read(maps.GetMapInfo, npc.map)
    local zone = type(info) == "table" and core.platform:plain(info.name)
    return { kind = "vendor", name = npc.name, place = addon.Profile.validText(zone, 160) and zone or nil }
end

--- Every known source of a recipe { item, spell }, the most useful first, as
--- { kind, name, place, rank, ... }. `core` adds what the guild saw.
function Sources.all(recipe, core)
    if type(recipe) ~= "table" then
        return {}
    end
    local rows = documented(recipe)
    local first = seen(recipe, core, rows)
    if not first or first == rows[1] then
        return rows
    end
    local result = { first }
    for _, row in ipairs(rows) do
        -- What only the Alliance gets, or nobody, no longer matters.
        if row ~= first and not lastResort[row.kind] and #result < Sources.limit then
            result[#result + 1] = row
        end
    end
    return result
end

--- The most useful source of a recipe, or nil when nothing is known.
function Sources.of(recipe, core)
    return Sources.all(recipe, core)[1]
end

-- Every merchant of a recipe item, as the text of their IDs.
local function merchantsOf(item)
    if not merchants then
        merchants = {}
        for recipes, creatures in addon.RecipeMerchantsData:gmatch("([%d,]+);([%d,]+)") do
            for recipe in recipes:gmatch("%d+") do
                merchants[tonumber(recipe)] = creatures
            end
        end
    end
    return merchants[item]
end

--- The merchants the addon's data has for a recipe item, Alliance ones too:
--- { ids = { [creature] = true }, names = { ... } }, with the names of the few
--- the pages show; nil for an item that is not in the data.
function Sources.sellers(item)
    if not packed then
        build()
    end
    local codes, reputation, route = packed[item], reputations[item], routes[item]
    local all = merchantsOf(item)
    if not codes and not reputation and not route and not all then
        return nil
    end
    local result, seenNames = { ids = {}, names = {} }, {}
    local function add(name)
        if name and not seenNames[name] then
            seenNames[name] = true
            table.insert(result.names, name)
        end
    end
    for code in (codes or ""):gmatch("[^,]+") do
        local entry = unpackSource(code)
        if entry.kind == "vendor" or entry.kind == "alliance" then
            result.ids[entry.npc] = true
            add(entry.name)
        end
    end
    for creature in (all or ""):gmatch("%d+") do
        result.ids[tonumber(creature)] = true
    end
    if route and route.kind == "vendor" then
        add(route.name)
    end
    for _, faction in ipairs(reputation and addon.ReputationGuide.factions or {}) do
        if faction.name == reputation.name and faction.vendor then
            add(faction.vendor.npc)
        end
    end
    return result
end

--- Whether the dungeon journal lists the recipe in the dungeon of this name.
function Sources.dropsIn(recipe, dungeon)
    if not packed then
        build()
    end
    for _, entry in ipairs(journal[recipe.item] or {}) do
        if entry.place == dungeon then
            return true
        end
    end
    return false
end

local formats = {
    vendor = "recipeSourceVendor",
    alliance = "recipeSourceAlliance",
    quest = "recipeSourceQuest",
    drop = "recipeSourceDrop",
    trash = "recipeSourceTrash",
    object = "recipeSourceObject",
    container = "recipeSourceContainer",
    fishing = "recipeSourceFishing",
    trainer = "recipeSourceTeacher",
    maker = "recipeSourceMaker",
    allianceQuest = "recipeSourceAllianceQuest",
    reputation = "recipeSourceReputation",
}

-- Names that are not of a creature.
local plainNames = { reputation = true, object = true, maker = true }

-- The text of a source for the recipe lists.
function Sources.text(source)
    local L, Names, display = addon.L, addon.GameNames, addon.Widgets.display
    if not source then
        return nil
    end
    if source.kind == "world" then
        if source.high == 0 then
            return L.recipeSourceAnywhere
        elseif source.low == source.high then
            return L.recipeSourceWorldOne:format(source.low)
        end
        return L.recipeSourceWorld:format(source.low, source.high)
    end
    local name = source.name
    if source.quest then
        name = Names.quest(source.quest, name)
    elseif source.kind == "container" then
        name = Names.item(name)
    elseif not plainNames[source.kind] and name then
        name = Names.npc(name, source.kind == "drop")
    end
    local parts = {}
    if name then
        parts[#parts + 1] = display(name)
    end
    if source.place then
        local spot = source.kind == "vendor" and addon.ProfessionAdvice.merchant(source.name)
        parts[#parts + 1] =
            display(spot and L.professionSpot:format(source.place, spot.x, spot.y) or source.place)
    end
    if source.rank then
        local standing = addon.HomeAdvice.standingName(source.rank)
        parts[#parts + 1] = source.faction and L.wish.standing:format(display(source.faction), standing)
            or standing
    end
    local season = #parts > 0 and addon.WorldEvents.ofSource(source)
    if season then
        parts[#parts + 1] = L.recipeSourceSeason:format(L.worldEventShort[season])
    end
    if source.kind == "unfound" then
        return L.recipeSourceUnfound
    elseif #parts == 0 then
        return source.kind == "trainer" and L.recipeSourceTrainer or nil
    end
    return L[formats[source.kind]]:format(table.concat(parts, ", "))
end

--- The same as a row of Facts: the texts read "Name: value", or are sentences.
function Sources.fact(source)
    local text = Sources.text(source)
    local name, value = (text or ""):match("^([^:]+): (.+)$")
    return name and { name, value } or text
end

-- The same for a narrow column: the kind and the place, without who.
function Sources.brief(source)
    local L = addon.L
    local caption = source and L.recipeSourceBrief[source.kind]
    if source and source.kind == "world" and source.high > source.low then
        return L.recipeSourceBriefWorld:format(source.low, source.high)
    elseif source and lastResort[source.kind] and caption then
        return caption
    elseif caption and source.place then
        return L.recipeSourceBriefPlace:format(caption, addon.Widgets.display(source.place))
    end
    return Sources.text(source)
end
