local _, addon = ...
local L = addon.L
local Catalogue, Catalog, World = addon.DungeonCatalogue, addon.NameCatalog, addon.WorldGear
-- One search over the whole addon: items, recipes the guild knows, members
-- and pages (with dungeons, bosses, reputations and the feasts under way).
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
            row.name, row.match = name, addon.GameNames.searchKey(name, original)
            self.items[#self.items + 1] = row
            news = news or self.query ~= nil and row.match:find(self.query, 1, true) ~= nil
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

-- Names that begin with the words first, bosses after the pages, then in order.
local function sorted(rows, query)
    for _, row in ipairs(rows) do
        row.first = Catalog.key(row.name):find(query, 1, true) == 1 and 0 or 1
    end
    table.sort(rows, function(a, b)
        if a.first ~= b.first then
            return a.first < b.first
        elseif (a.boss or false) ~= (b.boss or false) then
            return b.boss == true
        elseif a.name ~= b.name then
            return a.name < b.name
        end
        return tostring(a.id or a.spell or a.detail or "") < tostring(b.id or b.spell or b.detail or "")
    end)
    return rows
end

local function matches(query, name, original)
    return name and addon.GameNames.searchKey(name, original or name):find(query, 1, true) ~= nil
end

function Index:places(query, pages)
    local core, rows = self.core, {}
    for _, page in ipairs(pages) do
        if matches(query, page.name) then
            rows[#rows + 1] = { name = page.name, detail = page.section, page = page.key, icon = page.icon }
        end
    end
    for _, entry in ipairs(Catalogue.journal()) do
        local dungeon = Catalogue.name(core.platform, entry.key) or entry.name
        if matches(query, dungeon, entry.name) then
            rows[#rows + 1] = {
                name = dungeon,
                detail = entry.raid and L.searchRaid or L.searchDungeon:format(entry.low, entry.high),
                dungeon = entry.key,
                icon = "dungeon",
            }
        end
        for _, group in ipairs(Catalogue.lootGroups(entry.key).groups) do
            local name = group.kind == "boss" and group.name and Catalogue.sourceName(group)
            if name and matches(query, name, group.name) then
                rows[#rows + 1] = {
                    name = name,
                    detail = L.searchBoss:format(dungeon),
                    dungeon = entry.key,
                    group = group,
                    boss = true,
                    icon = "dungeon",
                }
            end
        end
    end
    for _, faction in ipairs(addon.ReputationGuide.factions) do
        if matches(query, faction.name) then
            rows[#rows + 1] = {
                name = faction.name,
                detail = L.navigationNames.reputations,
                faction = faction.id,
                icon = "administration",
            }
        end
    end
    for _, event in ipairs(addon.WorldEvents.active(core.platform:serverTime())) do
        if matches(query, event.guide.name) then
            rows[#rows + 1] = {
                name = event.guide.name,
                detail = L.searchFeast,
                feast = event.key,
                icon = "activities",
            }
        end
    end
    return rows
end

--- What carries the words, by kind; nil while they are too short. `pages` are
--- the tabs open to the player: { key, name, section, icon }.
function Index:find(text, pages)
    local query, core = Catalog.key(text), self.core
    self.query = #query >= Index.shortest and query or nil
    if not self.query then
        return nil
    end
    local result = { items = {}, recipes = {}, members = {} }
    for _, row in ipairs(self.items or {}) do
        if row.match:find(query, 1, true) then
            result.items[#result.items + 1] = row
        end
    end
    self.recipeList = self.recipeList or self:recipes()
    for _, row in ipairs(self.recipeList) do
        if matches(query, row.name, row.original) then
            result.recipes[#result.recipes + 1] = row
        end
    end
    for _, member in ipairs(core.roster.namedMembers) do
        local name = member.name or member.target
        if name and matches(query, name) then
            result.members[#result.members + 1] = { name = name, member = member }
        end
    end
    result.pages = self:places(query, pages)
    result.count = 0
    for _, kind in ipairs(Index.kinds) do
        sorted(result[kind], query)
        result.count = result.count + #result[kind]
    end
    return result
end

Index.kinds = { "items", "recipes", "members", "pages" }
