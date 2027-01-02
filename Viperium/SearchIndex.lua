local _, addon = ...
local L = addon.L
local Catalogue, Catalog, World = addon.DungeonCatalogue, addon.NameCatalog, addon.WorldGear
local Words, Moments = addon.SearchWords, addon.CalendarWords
-- One search over the whole addon: items, recipes the guild knows, members
-- and pages (with dungeons, bosses, reputations and the feasts under way), by
-- their name or by the words players use for them (SearchWords).
-- The client gives the name of an item only after loading it, so the names
-- are read a batch at a time while the page is open.
local Index = {
    shortest = 2,
    -- Names read at each step, the seconds after one that asked the server for
    -- some and how often a name is tried. What was just asked needs a moment to
    -- arrive, so a round over the missing names waits for a longer pause.
    batch = 100,
    pause = 0.1,
    round = 1,
    tries = 10,
    -- Pieces of the world are looked for near the level of the character.
    levelsBelow = 8,
    levelsAbove = 10,
}
Index.__index = Index
addon.SearchIndex = Index

local keyOf, rankOf

function Index.new(core)
    return setmetatable({ core = core }, Index)
end

local worldSlots = {
    "Head",
    "Neck",
    "Shoulder",
    "Back",
    "Chest",
    "Wrist",
    "Hands",
    "Waist",
    "Legs",
    "Feet",
    "Finger",
    "Trinket",
    "Weapon",
    "OffHand",
    "Ranged",
}

--- The items worth finding: the special ones, the loot of the dungeons, what
--- the guild crafts and the pieces of the world near the character's level.
function Index:seeds()
    local core, seen, queue = self.core, {}, {}
    -- Thousands of rows: each is made at once, with all it will hold.
    local function add(id, kind, key, group, recipe)
        if not seen[id] and addon.Profile.id(id) then
            seen[id] = true
            queue[#queue + 1] = { id = id, tries = 0, kind = kind, key = key, group = group, recipe = recipe }
        end
    end
    local snapshot = core.activities and core.activities:snapshot()
    for _, row in ipairs(snapshot and snapshot.collection or {}) do
        if row.special and row.special.item then
            add(row.special.item, "special", row.special.key)
        end
    end
    for _, entry in ipairs(Catalogue.journal()) do
        local loot = Catalogue.lootGroups(entry.key)
        for _, id in ipairs(loot.items) do
            add(id, "dungeon", entry.key, loot.sources[id][1])
        end
    end
    for _, recipe in ipairs(self:recipes()) do
        if recipe.item then
            add(recipe.item, "craft", nil, nil, recipe)
        end
    end
    local member = core.roster.members[core.character]
    local level = member and member.level or 1
    for _, slot in ipairs(worldSlots) do
        for _, row in ipairs(addon.WorldGearData.items[slot] and World.list(slot) or {}) do
            if row.needs >= level - Index.levelsBelow and row.needs <= level + Index.levelsAbove then
                add(row.id, "world")
            end
        end
    end
    return queue
end

--- Every recipe somebody in the guild shared, with who knows it.
function Index:recipes()
    local core, bySpell, list = self.core, {}, {}
    for _, member in ipairs(core.roster.namedMembers) do
        local profile = core.profiles:memberProfile(member.guid)
        for profession, group in pairs(profile and profile.recipes or {}) do
            for id, recipe in pairs(group.values) do
                local row = bySpell[id]
                if not row then
                    row = {
                        spell = id,
                        profession = profession,
                        name = addon.GameNames.recipe(recipe.name),
                        original = recipe.name,
                        item = recipe.output and recipe.output.item,
                        output = recipe.output,
                        service = not (recipe.output and recipe.output.item)
                                and addon.Order.serviceRecipe(recipe, profession)
                            or nil,
                        professionName = L.professionNames[profession] or group.name,
                        members = {},
                    }
                    bySpell[id], list[#list + 1] = row, row
                end
                if member.guid == core.character then
                    row.own = true
                else
                    row.members[#row.members + 1] = member
                    if core.crafting:registered(member.guid, profession) then
                        row.artisan = row.artisan or member
                    end
                end
            end
        end
    end
    return list
end

--- Starts over: the page was opened again.
function Index:reset()
    self.queue, self.position, self.recipeList = nil, 1, nil
    self.pages, self.expeditions = nil, nil
end

--- Reads the next batch of item names. True when one of them carries the words
--- of the last search.
function Index:advance()
    local platform = self.core.platform
    if not self.queue then
        self.queue, self.position, self.items = self:seeds(), 1, {}
        self.roundEnd = #self.queue
    elseif self.position > self.roundEnd then
        self.roundEnd = #self.queue
    end
    local queue, api = self.queue, platform.api.C_Item
    local last, news = math.min(self.roundEnd, self.position + Index.batch - 1), false
    self.asked = false
    for index = self.position, last do
        local row = queue[index]
        queue[index] = false
        local name, original = Catalog.itemName(platform, row.id)
        if name then
            row.name, row.match = name, keyOf(name, original)
            self.items[#self.items + 1] = row
            news = news or self.query ~= nil and rankOf(self.query, row.match) ~= nil
        else
            row.tries = row.tries + 1
            if row.tries == 1 then
                platform:read(api and api.RequestLoadItemDataByID, row.id)
                self.asked = true
            end
            if row.tries < Index.tries then
                queue[#queue + 1] = row
            end
        end
    end
    self.position = last + 1
    return news
end

function Index:pending()
    return not self.queue or self.position <= #self.queue
end

--- The seconds to let pass before the next step: none while the client knows
--- the names by itself.
function Index:wait()
    return self.position > self.roundEnd and Index.round or self.asked and Index.pause or 0
end

-- How names are compared: no capitals, no accents, "pre-raid" as "pre raid".
local function plain(text)
    return (Catalog.key(text):gsub("%-", " "))
end

function keyOf(name, original)
    return (addon.GameNames.searchKey(name, original or name):gsub("%-", " "))
end

--- The words of a search, ready to be compared; nil while they are too short.
local function queryOf(text)
    text = plain(text)
    if #text < Index.shortest then
        return nil
    end
    return {
        text = text,
        line = "\n" .. text,
        -- Where a word begins with them.
        start = "%f[%w]" .. text:gsub("%p", "%%%0"),
        -- Two letters are inside half of the names.
        short = #text == Index.shortest,
    }
end

-- How well a name answers: 1 begins with the words, 2 one of its words does,
-- 3 has them inside; nil not at all.
function rankOf(query, match)
    local at = match:find(query.text, 1, true)
    if not at then
        return nil
    elseif at == 1 or match:find(query.line, 1, true) then
        return 1
    elseif match:find(query.start) then
        return 2
    end
    return not query.short and 3 or nil
end

-- The same for a place: 0 when it is one of its words in SearchWords.
local function placeRank(query, row)
    local rank = rankOf(query, row.match)
    for _, word in ipairs(row.words or {}) do
        if word == query.text then
            return 0
        elseif word:find(query.start) then
            rank = math.min(rank or 2, 2)
        end
    end
    return rank
end

-- The best answer first; at the same point the pages before the bosses, then in
-- order of name.
local function sorted(rows)
    table.sort(rows, function(a, b)
        if a.rank ~= b.rank then
            return a.rank < b.rank
        elseif (a.boss or false) ~= (b.boss or false) then
            return b.boss == true
        elseif a.name ~= b.name then
            return a.name < b.name
        end
        return tostring(a.id or a.spell or a.detail or "") < tostring(b.id or b.spell or b.detail or "")
    end)
    return rows
end

-- The places -------------------------------------------------------------------

local function addWords(row, words)
    row.words = row.words or {}
    for _, word in ipairs(words or {}) do
        row.words[#row.words + 1] = plain(word)
    end
end

-- The chapter "Specializzazione" of a profession, and each of its paths by name.
local function addSpecializations(rows, core, id, name)
    local Spec, Data = addon.Specializations, addon.SpecializationData
    local title = L.searchSpecialization:format(name)
    local function add(text, detail, key)
        local target = { id = id, specialization = key }
        rows[#rows + 1] =
            { name = text, detail = detail, go = "specialization", target = target, icon = "upgrades" }
        return rows[#rows]
    end
    -- Nothing to open until the rank is the one the game asks for.
    if not Spec.any(core, { id }) then
        return
    end
    addWords(add(title, L.navigationTabs.rewardRecipeMaterials, true), Words.specialization)
    for _, key in ipairs(Data.order[id]) do
        if Spec.shown(core, key) then
            add(Spec.name(Data.paths[key]), title, key)
        end
    end
end

--- The professions the player has, the page of each and its chapter of the
--- specialization.
function Index:professions()
    local core, rows, known = self.core, {}, {}
    local profile = core.profiles:localProfile(core.character)
    for _, skill in ipairs(profile and profile.professions and profile.professions.values or {}) do
        local name = L.professionNames[skill.id]
        if name then
            known[skill.id] = true
            rows[#rows + 1] = {
                name = name,
                detail = L.navigationTabs.rewardRecipeMaterials,
                go = "profession",
                target = skill.id,
                icon = "upgrades",
                words = {},
            }
            addWords(rows[#rows], Words.professions[skill.id])
            addSpecializations(rows, core, skill.id, name)
        end
    end
    return rows, known
end

-- The spot of a page that a word asks for, when there is one now.
local spots = {}

function spots.reserves(index, page)
    local core = index.core
    local raid = core.calendar and addon.RaidReserves.next(core, core.platform:serverTime())
    return raid
        and {
            name = L.searchReserves,
            detail = raid.record.current.title,
            go = "reserves",
            target = raid.key,
            icon = page.icon,
        }
end

function spots.lootRecord(index, page)
    local last = index.core.lootNight and index.core.lootNight:evenings()[1]
    return last
        and {
            name = L.searchLootRecord,
            detail = addon.CalendarWords.day(last.id),
            go = "lootRecord",
            icon = page.icon,
        }
end

function spots.news(index)
    return addon.ReleaseNews.current(index.core.release)
        and { name = L.searchNews, detail = L.navigationNames.tools, go = "news", icon = "announcements" }
end

-- The pages with their words, and the places inside them that the words name.
local function wordedPages(self, pages)
    local rows, byKey = {}, {}
    for _, page in ipairs(pages) do
        local row = { name = page.name, detail = page.section, page = page.key, icon = page.icon }
        if page.key == "options" then
            -- "Generali" says nothing outside Opzioni.
            row.match = keyOf(page.name .. "\n" .. L.navigationNames.tools)
            row.name, row.detail = L.navigationNames.tools, L.searchOptions
        end
        rows[#rows + 1], byKey[page.key] = row, row
    end
    for _, place in ipairs(Words.places) do
        local page
        for _, key in ipairs(place.pages) do
            page = page or byKey[key]
        end
        local row = page and place.place and spots[place.place](self, page)
        if page and place.section then
            row = {
                name = L.classGuideSections[place.section][1],
                detail = page.name,
                go = "chapter",
                target = place.section,
                icon = page.icon,
            }
        end
        if row then
            rows[#rows + 1] = row
        end
        if page then
            addWords(row or page, place.words)
        end
    end
    local member = self.core.roster.members[self.core.character]
    if byKey.classGuide then
        addWords(byKey.classGuide, member and Words.classes[member.classID])
    end
    local page = byKey.rewardRecipeMaterials
    if page then
        local professions, known = self:professions()
        for _, row in ipairs(professions) do
            rows[#rows + 1] = row
        end
        for id, words in pairs(Words.professions) do
            if not known[id] then
                addWords(page, words)
            end
        end
    end
    return rows, byKey
end

local function dungeonRow(core, entry)
    return {
        name = Catalogue.name(core.platform, entry.key) or entry.name,
        detail = entry.raid and L.searchRaid or L.searchDungeon:format(entry.low, entry.high),
        dungeon = entry.key,
        icon = "dungeon",
    }
end

--- Everything that has a place of its own, with the words that lead there. Read
--- once, when the search opens: nothing of it is made again at each letter.
function Index:prepare(pages)
    local core = self.core
    local rows, byKey = wordedPages(self, pages)
    for _, entry in ipairs(Catalogue.journal()) do
        local dungeon = dungeonRow(core, entry)
        -- "The Deadmines" begins with Deadmines too. Its other names are words:
        -- the page does not show them, so they do not go before those it shows.
        dungeon.match = keyOf(dungeon.name .. "\n" .. dungeon.name:gsub("^The ", ""), entry.name)
        addWords(dungeon, Catalogue.names(entry.key))
        addWords(dungeon, Words.dungeons[entry.key])
        rows[#rows + 1] = dungeon
        for _, group in ipairs(Catalogue.lootGroups(entry.key).groups) do
            local name = group.kind == "boss" and group.name and Catalogue.sourceName(group)
            if name then
                rows[#rows + 1] = {
                    name = name,
                    match = keyOf(name, group.name),
                    detail = L.searchBoss:format(dungeon.name),
                    dungeon = entry.key,
                    group = group,
                    boss = true,
                    icon = "dungeon",
                }
            end
        end
    end
    for _, faction in ipairs(addon.ReputationGuide.factions) do
        rows[#rows + 1] = {
            name = faction.name,
            detail = L.navigationNames.reputations,
            faction = faction.id,
            icon = "administration",
        }
    end
    for _, event in ipairs(addon.WorldEvents.active(core.platform:serverTime())) do
        rows[#rows + 1] = {
            name = event.guide.name,
            detail = L.searchFeast,
            feast = event.key,
            icon = "activities",
        }
    end
    for _, row in ipairs(rows) do
        row.match = row.match or keyOf(row.name)
    end
    self.pages, self.placeList, self.byPage = pages, rows, byKey
end

-- The expedition of a dungeon, as the form of "Cerca compagni" lists it: those
-- the character may enter, whatever the level they are advised for.
function Index:expedition(key)
    if not self.expeditions then
        local platform = self.core.platform
        local member = self.core.roster.members[self.core.character]
        local rows = addon.SignalReader.dungeons(platform, member and member.level, true)
        self.expeditions = rows and select(2, Catalogue.forActivities(platform, rows))
    end
    return self.expeditions and self.expeditions[key]
end

--- What is usually wanted of a dungeon besides its page: the access, when it
--- has one, its quests and who to go with.
function Index:around(dungeon)
    local key, rows = dungeon.dungeon, {}
    local function add(text, detail, icon, go, target)
        rows[#rows + 1] =
            { name = text:format(dungeon.name), detail = detail, icon = icon, go = go, target = target }
    end
    local section = L.searchPath
    for access, instance in pairs(addon.Guides.accessInstances) do
        if instance == key and self.byPage.rewardAccess then
            local detail = section:format(L.navigationNames.dungeons, L.navigationTabs.rewardAccess)
            add(L.searchAccess, detail, "quest", "access", access)
        end
    end
    local quests = section:format(L.navigationNames.dungeons, L.navigationNames.quests)
    add(L.searchQuests, quests, "quest", "quests", key)
    local activity = self.byPage.groups and self:expedition(key)
    if activity then
        add(L.searchGroup, L.navigationNames.help, "groups", "group", activity)
    end
    return rows
end

--- The places that answer, the best first. One dungeon alone at the top brings
--- what is around it.
function Index:places(query)
    local rows, dungeon, several = {}, nil, false
    for _, row in ipairs(self.placeList) do
        row.rank = placeRank(query, row)
        if row.rank then
            rows[#rows + 1] = row
        end
    end
    sorted(rows)
    local best = rows[1] and rows[1].rank
    for index, row in ipairs(rows) do
        if row.rank == best and row.dungeon and not row.boss then
            dungeon, several = dungeon or index, dungeon ~= nil
        end
    end
    if dungeon and not several and best <= 1 then
        for offset, row in ipairs(self:around(rows[dungeon])) do
            table.insert(rows, dungeon + offset, row)
        end
    end
    return rows
end

--- What carries the words, by kind, and the order of the kinds; nil while the
--- words are too short. `pages` are the tabs open to the player, { key, name,
--- section, icon }: the same table means the same pages.
function Index:find(text, pages)
    local query, core = queryOf(text), self.core
    self.query = query
    if not query then
        return nil
    end
    if self.pages ~= pages then
        self:prepare(pages)
    end
    local result = { items = {}, recipes = {}, members = {} }
    local function look(kind, row, match)
        row.rank = rankOf(query, match)
        if row.rank then
            result[kind][#result[kind] + 1] = row
        end
    end
    for _, row in ipairs(self.items or {}) do
        look("items", row, row.match)
    end
    if not self.recipeList then
        self.recipeList = self:recipes()
        for _, row in ipairs(self.recipeList) do
            row.match = keyOf(row.name or "", row.original)
        end
    end
    for _, row in ipairs(self.recipeList) do
        look("recipes", row, row.match)
    end
    for _, member in ipairs(core.roster.namedMembers) do
        if member.target then
            look("members", { name = member.target, member = member }, keyOf(member.target))
        end
    end
    result.count = 0
    for _, kind in ipairs({ "items", "recipes", "members" }) do
        sorted(result[kind])
        result.count = result.count + #result[kind]
    end
    result.pages = self:places(query)
    result.count = result.count + #result.pages
    -- A place called by its word or its first letters goes before the items. It
    -- does not depend on them: their names arrive later, and nothing moves.
    local first = result.pages[1]
    result.order = first and first.rank <= 1 and not first.boss and Index.pagesFirst or Index.kinds
    return result
end

--- The same as Index:continues for the names of a list; nil with nothing written
--- yet, when all of the letters may be useful.
function Index.following(text, names)
    text = plain(text)
    if text == "" then
        return nil
    end
    local lit, start = {}, "%f[%w]" .. text:gsub("%p", "%%%0") .. "([%w ])"
    for _, name in ipairs(names) do
        for letter in plain(name):gmatch(start) do
            lit[letter] = true
        end
    end
    return lit
end

--- The letters with which a name or one of its words goes on after `text`, as a
--- set, with " " where a word ends there: what the board of the letters lights
--- (Letters.lua). Before the first letter all of them are good.
function Index:continues(text, pages)
    text = plain(text)
    if text == "" then
        return nil
    elseif self.pages ~= pages then
        self:prepare(pages)
    end
    local lit, start = {}, "%f[%w]" .. text:gsub("%p", "%%%0") .. "([%w ])"
    local function look(match)
        for letter in match:gmatch(start) do
            lit[letter] = true
        end
    end
    for _, row in ipairs(self.placeList) do
        look(row.match)
        for _, word in ipairs(row.words or {}) do
            look(word)
        end
    end
    for _, list in ipairs({ self.items or {}, self.recipeList or {} }) do
        for _, row in ipairs(list) do
            look(row.match)
        end
    end
    for _, member in ipairs(self.core.roster.namedMembers) do
        if member.target then
            look(keyOf(member.target))
        end
    end
    return lit
end

Index.kinds = { "items", "recipes", "members", "pages" }
Index.pagesFirst = { "pages", "items", "recipes", "members" }

-- Before typing ----------------------------------------------------------------

-- The next appointment of the guild: its key and the event.
local function nextEvent(core, at)
    local best, first
    for key, record in pairs(core.calendar and core.calendar:data() or {}) do
        local event = record.current
        if
            addon.CalendarEvent.live(event, at)
            and core.roster.members[event.owner]
            and (not first or event.start < first.start)
        then
            best, first = key, event
        end
    end
    return best, first
end

--- Six ways in for who has not typed yet: the dungeon of the level, the guide of
--- the class, the road to the pieces, the next event, the groups and Opzioni.
function Index:shortcuts(pages)
    if self.pages ~= pages then
        self:prepare(pages)
    end
    local core, byPage, rows = self.core, self.byPage, {}
    local member, at = core.roster.members[core.character], core.platform:serverTime()
    local function page(key, detail)
        local row = byPage[key]
        if row then
            rows[#rows + 1] = { name = row.name, detail = detail or row.detail, page = key, icon = row.icon }
        end
        return row
    end
    local level = member and member.level
    local key = level and byPage.dungeonLoot and Catalogue.forLevel(level)
    for _, entry in ipairs(key and Catalogue.journal() or {}) do
        if entry.key == key then
            local row = dungeonRow(core, entry)
            if entry.low <= level then
                row.detail = L.searchForLevel:format(entry.low, entry.high)
            end
            rows[#rows + 1] = row
        end
    end
    page("classGuide", member and L.classGuideClassNames[member.classID])
    page("bisRoad", L.searchBis)
    local event, details = nextEvent(core, at)
    if event and byPage.calendar then
        rows[#rows + 1] = {
            name = details.title,
            detail = Moments.sentence(Moments.shortMoment(details.start, at)),
            go = "event",
            target = event,
            icon = "calendar",
        }
    else
        page("calendar", L.homeNoEvents)
    end
    page("groups")
    page("options")
    return rows
end
