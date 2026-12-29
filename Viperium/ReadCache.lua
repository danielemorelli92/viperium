local _, addon = ...
-- Reads of the game client kept across sessions, so a login or a page open
-- does not ask the client (and through it the server) again for data it
-- already gave. Two stores live in the SavedVariables:
--
-- * item reads of the active character (`record.itemReads` in the private
--   record): the parsed item of `UpgradeReader.item` for a plain item ID.
--   A read depends on the character (tooltip requirement lines are "met" or
--   not for them, and the level line for the level), so it is kept per
--   character and keyed by addon version, upgrade engine, client build and
--   level. Bounded to `itemLimit` entries (what Equipaggiamento looks for with
--   two builds, about 1,200 items at level 60, and the reputation rewards Home
--   compares), least recently used first out, and entries unused for `maxAge`
--   are dropped. The text of a read is written at logout (`save`).
-- * recipe reads (`settings.recipeReads`, account-wide): the parsed recipe
--   item of `RecipeItemReader.read` (taught spell, profession, skill rank,
--   name, bind). Nothing in it depends on the character, so it is keyed by
--   addon version, client build and locale only. Bounded to `recipeLimit`
--   entries, least recently used first out (3.2.4).
-- * names (`settings.readNames`, account-wide): quest titles and item names
--   the client had to load from the server. Keyed by addon version, client
--   build and locale, bounded to `nameLimit` entries each.
--
-- Everything stored is plain data (strings, numbers, booleans and tables of
-- them); a stored value that does not validate is ignored and dropped.
local ReadCache = {
    schema = 1,
    -- Raised when the fields of an item read change.
    itemSchema = 2,
    itemLimit = 1500,
    nameLimit = 800,
    recipeLimit = 2000,
    maxAge = 14 * 86400,
}
addon.ReadCache = ReadCache

-- The core of this session (its settings, client build and private record)
-- and its open name store (locale and build do not change in a session).
local active, openNames, openRecipes

-- The items behind the entries of an item store in this session. A read of the
-- client waits here for the logout: as text it costs as much as reading it, and
-- nobody needs the text before the next login. A read back from the text is
-- shared as long as somebody holds it.
local unwritten = setmetatable({}, { __mode = "k" })
local readBack = setmetatable({}, { __mode = "kv" })

function ReadCache.attach(core)
    active, openNames, openRecipes = core, nil, nil
    ReadCache.prune(core)
end

local function now()
    local platform = active and active.platform
    return platform and platform:serverTime() or 0
end

function ReadCache.buildKey(core)
    local build = core and core.build or {}
    return ("%s|%s"):format(tostring(addon.version), tostring(build.build or "?"))
end

-- An item read is stored as one compact string: SavedVariables write every
-- table key on its own indented line, which would make a read several
-- kilobytes. Keys and short values (stats, states, slot names) repeat in
-- every read and are stored once per store as numbers.
--   n<number>;  s<length>:<bytes>  r<string index>;  T  F  { key value ... }
local internLimit = 64

-- `field` is the key the value is under: a name and an item link belong to one
-- read only, so they are written in place and the shared table stays short.
local function serialize(value, strings, index, out, depth, field)
    local kind = type(value)
    if kind == "number" then
        local text = ("%.17g"):format(value)
        if tonumber(text) ~= value then
            return false
        end
        out[#out + 1] = "n" .. text .. ";"
    elseif kind == "boolean" then
        out[#out + 1] = value and "T" or "F"
    elseif kind == "string" then
        if #value <= internLimit and field ~= "name" and not value:find("item:", 1, true) then
            local number = index[value]
            if not number then
                number = #strings + 1
                strings[number], index[value] = value, number
            end
            out[#out + 1] = "r" .. number .. ";"
        else
            out[#out + 1] = "s" .. #value .. ":" .. value
        end
    elseif kind == "table" and depth > 0 then
        out[#out + 1] = "{"
        for key, child in pairs(value) do
            local keyKind = type(key)
            if keyKind ~= "string" and keyKind ~= "number" then
                return false
            end
            if
                not serialize(key, strings, index, out, depth)
                or not serialize(child, strings, index, out, depth - 1, key)
            then
                return false
            end
        end
        out[#out + 1] = "}"
    else
        return false
    end
    return true
end

-- Reads one value at `at`; returns the value and the next position, or nil.
local function deserialize(text, at, strings, depth)
    local kind = text:sub(at, at)
    if kind == "n" then
        local finish = text:find(";", at, true)
        local number = finish and tonumber(text:sub(at + 1, finish - 1))
        if number == nil then
            return nil
        end
        return number, finish + 1
    elseif kind == "r" then
        local finish = text:find(";", at, true)
        local value = finish and strings[tonumber(text:sub(at + 1, finish - 1))]
        if type(value) ~= "string" then
            return nil
        end
        return value, finish + 1
    elseif kind == "s" then
        local colon = text:find(":", at, true)
        local length = colon and tonumber(text:sub(at + 1, colon - 1))
        if not length or colon + length > #text then
            return nil
        end
        return text:sub(colon + 1, colon + length), colon + length + 1
    elseif kind == "T" then
        return true, at + 1
    elseif kind == "F" then
        return false, at + 1
    elseif kind == "{" and depth > 0 then
        local result = {}
        at = at + 1
        while text:sub(at, at) ~= "}" do
            if at > #text then
                return nil
            end
            local key, value
            key, at = deserialize(text, at, strings, depth)
            if key == nil or type(key) == "table" or type(key) == "boolean" then
                return nil
            end
            value, at = deserialize(text, at, strings, depth - 1)
            if value == nil then
                return nil
            end
            result[key] = value
        end
        return result, at + 1
    end
    return nil
end

local function encode(value, strings, index)
    local out = {}
    if not serialize(value, strings, index, out, 8) then
        return nil
    end
    return table.concat(out)
end

local function decode(text, strings)
    if type(text) ~= "string" then
        return nil
    end
    local value, finish = deserialize(text, 1, strings, 8)
    if finish ~= #text + 1 or type(value) ~= "table" then
        return nil
    end
    return value
end

-- Item reads ------------------------------------------------------------------------

-- The private record of the active character, without creating one.
local function existingRecord(core)
    local platform = core.platform
    local guid = platform and platform:read(platform.api.UnitGUID, "player")
    return core.private and guid and core.private:record(guid)
end

-- The level the comparisons use (the roster's, like the scans), else the
-- client's.
local function level(core)
    local member = core.roster and core.character and core.roster.members[core.character]
    local value = member and member.level
    if not addon.isInteger(value, 1, 255) then
        local platform = core.platform
        value = platform:read(platform.api.UnitLevel, "player")
    end
    return addon.isInteger(value, 1, 255) and value or nil
end

local function locale(core)
    local platform = core.platform
    local value = platform:read(platform.api.GetLocale)
    return type(value) == "string" and value or "?"
end

local function itemKey(core)
    local current = level(core)
    return current
        and ("%s|%d|%d|%s"):format(ReadCache.buildKey(core), addon.Upgrade.version, current, locale(core))
end

-- The item store of the active character, opened (and reset when its key
-- changed) on first use. nil without a private record or a level.
local function itemStore(core)
    local record = core.private and core.private:record()
    local key = record and itemKey(core)
    if not key then
        return nil
    end
    local store = record.itemReads
    if
        type(store) ~= "table"
        or store.schema ~= ReadCache.itemSchema
        or store.key ~= key
        or type(store.items) ~= "table"
        or type(store.strings) ~= "table"
        or #store.strings > 2000
    then
        store = { schema = ReadCache.itemSchema, key = key, items = {}, count = 0, strings = {} }
        record.itemReads = store
    end
    if not store.index then
        -- The reverse index lives only in this session.
        local index = {}
        for number, text in ipairs(store.strings) do
            index[text] = number
        end
        setmetatable(store, { __index = { index = index } })
    end
    return store
end

local function validItem(id, item)
    return type(item) == "table"
        and item.id == id
        and type(item.link) == "string"
        and type(item.name) == "string"
        and type(item.invType) == "string"
        and type(item.stats) == "table"
end

-- Session statistics, shown by the diagnostics and the login test.
ReadCache.stats = { itemHits = 0, itemStores = 0, nameHits = 0, recipeHits = 0, recipeStores = 0 }

local function drop(store, id)
    store.items[id], store.count = nil, math.max(0, (store.count or 1) - 1)
end

--- The kept read of a plain item ID, or nil. Who changes it works on a copy.
function ReadCache.item(core, id)
    local store = addon.Profile.id(id) and itemStore(core)
    local entry = store and store.items[id]
    if type(entry) ~= "table" then
        return nil
    end
    local item = unwritten[entry] or readBack[entry]
    if not item then
        item = decode(entry.item, store.strings)
        if not validItem(id, item) then
            drop(store, id)
            return nil
        end
        -- Marks the read as restored: its CanUseItem answer may come from the
        -- save too (the client may not have loaded the item this session).
        item.savedRead = true
        readBack[entry] = item
    end
    local at = now()
    if at > 0 then
        entry.at = at
    end
    ReadCache.stats.itemHits = ReadCache.stats.itemHits + 1
    return item
end

local function trimItems(store, limit)
    if (store.count or 0) <= limit then
        return
    end
    local order = {}
    for id, entry in pairs(store.items) do
        order[#order + 1] = { id = id, at = type(entry) == "table" and tonumber(entry.at) or 0 }
    end
    table.sort(order, function(a, b)
        if a.at ~= b.at then
            return a.at < b.at
        end
        return a.id < b.id
    end)
    for index = 1, #order - limit do
        store.items[order[index].id] = nil
    end
    store.count = math.min(#order, limit)
end

-- Whether the client gave the whole tooltip, the text of its effects included.
local function completeItem(item)
    if not item.tooltipComplete then
        return false
    end
    for _, effect in ipairs(item.effects or {}) do
        if effect.text == "?" then
            return false
        end
    end
    return true
end

--- Keeps the read of a plain item ID (a complete, valid read only).
function ReadCache.rememberItem(core, id, item)
    if not addon.Profile.id(id) or not validItem(id, item) or not completeItem(item) then
        return
    end
    local store = itemStore(core)
    if not store then
        return
    end
    if store.items[id] == nil then
        store.count = (store.count or 0) + 1
    end
    local entry = { at = now() }
    store.items[id], unwritten[entry] = entry, item
    ReadCache.stats.itemStores = ReadCache.stats.itemStores + 1
    -- Trim in batches: a tenth over the bound, back to the bound.
    if store.count > ReadCache.itemLimit + math.floor(ReadCache.itemLimit / 10) then
        trimItems(store, ReadCache.itemLimit)
    end
end

--- At logout: writes the item reads of the session in the saved variables.
function ReadCache.save(core)
    local record = existingRecord(core)
    local store = record and record.itemReads
    if type(store) ~= "table" or type(store.items) ~= "table" then
        return
    end
    for id, entry in pairs(store.items) do
        local item = unwritten[entry]
        if item then
            entry.item, unwritten[entry] = encode(item, store.strings, store.index), nil
            if not entry.item then
                drop(store, id)
            end
        end
    end
end

--- Drops saved reads: one ID, or every entry `predicate(entry)` accepts.
function ReadCache.forgetItems(core, id, predicate)
    local record = existingRecord(core)
    local store = record and record.itemReads
    if type(store) ~= "table" or type(store.items) ~= "table" then
        return
    end
    for key, entry in pairs(store.items) do
        if key == id or predicate and type(entry) == "table" and predicate(entry) then
            drop(store, key)
        end
    end
end

--- The saved C_PlayerInfo.CanUseItem answer for a saved item, or nil.
function ReadCache.usable(core, id)
    local store = addon.Profile.id(id) and itemStore(core)
    local entry = store and store.items[id]
    if type(entry) == "table" and entry.usable == true then
        return true
    end
end

function ReadCache.rememberUsable(core, id, usable)
    local store = addon.Profile.id(id) and type(usable) == "boolean" and itemStore(core)
    local entry = store and store.items[id]
    if type(entry) == "table" then
        entry.usable = usable
    end
end

function ReadCache.itemCount(core)
    local record = existingRecord(core)
    local store = record and record.itemReads
    return type(store) == "table" and store.count or 0
end

-- Names ------------------------------------------------------------------------------

local function nameKey(core)
    return ("%s|%s"):format(ReadCache.buildKey(core), locale(core))
end

local function nameStore(core)
    local settings = core and core.settings
    if type(settings) ~= "table" then
        return nil
    end
    if openNames and settings.readNames == openNames then
        return openNames
    end
    local key = nameKey(core)
    local store = settings.readNames
    if type(store) ~= "table" or store.schema ~= ReadCache.schema or store.key ~= key then
        store = { schema = ReadCache.schema, key = key, quest = {}, item = {}, count = {} }
        settings.readNames = store
    end
    for _, kind in ipairs({ "quest", "item" }) do
        if type(store[kind]) ~= "table" then
            store[kind] = {}
        end
    end
    if type(store.count) ~= "table" then
        store.count = {}
    end
    openNames = store
    return store
end

--- A name kept for a quest or item ID ("quest" or "item"), or nil.
function ReadCache.name(kind, id)
    local store = active and addon.Profile.id(id) and nameStore(active)
    local name = store and store[kind] and store[kind][id]
    if name ~= nil and not addon.Profile.validText(name, 180) then
        store[kind][id] = nil
        return nil
    end
    if name then
        ReadCache.stats.nameHits = ReadCache.stats.nameHits + 1
    end
    return name
end

--- Keeps a name the client returned. A full store is not grown: names are
--- small, the bound only stops a runaway caller.
function ReadCache.rememberName(kind, id, name)
    local store = active and addon.Profile.id(id) and addon.Profile.validText(name, 180) and nameStore(active)
    if not store or store[kind][id] == name then
        return
    end
    local count = store.count[kind] or 0
    if store[kind][id] == nil then
        if count >= ReadCache.nameLimit then
            return
        end
        store.count[kind] = count + 1
    end
    store[kind][id] = name
end

-- Recipe reads -------------------------------------------------------------------------

-- The recipe store, opened (and reset when its key changed) on first use.
-- The string table and its reverse index work like the item store's.
local function recipeStore(core)
    local settings = core and core.settings
    if type(settings) ~= "table" then
        return nil
    end
    if openRecipes and settings.recipeReads == openRecipes then
        return openRecipes
    end
    local key = nameKey(core)
    local store = settings.recipeReads
    if
        type(store) ~= "table"
        or store.schema ~= ReadCache.schema
        or store.key ~= key
        or type(store.items) ~= "table"
        or type(store.strings) ~= "table"
        or #store.strings > 4000
    then
        store = { schema = ReadCache.schema, key = key, items = {}, count = 0, strings = {} }
        settings.recipeReads = store
    end
    local index = {}
    for number, text in ipairs(store.strings) do
        index[text] = number
    end
    setmetatable(store, { __index = { index = index } })
    openRecipes = store
    return store
end

local function validRecipe(id, recipe)
    return type(recipe) == "table"
        and recipe.item == id
        and addon.Profile.id(recipe.spell) ~= nil
        and addon.Profile.id(recipe.profession) ~= nil
        and addon.Profile.validText(recipe.name, 160)
        and (recipe.rank == nil or addon.isInteger(recipe.rank, 1, 65535))
        and (recipe.level == nil or addon.isInteger(recipe.level, 1, 255))
        and (recipe.professionName == nil or addon.Profile.validText(recipe.professionName, 128))
        and (recipe.transferable == nil or type(recipe.transferable) == "boolean")
        and type(recipe.restricted) == "boolean"
        and (recipe.specialization == nil or addon.Profile.id(recipe.specialization) ~= nil)
end

--- The saved read of a recipe item, as a fresh copy, or nil.
function ReadCache.recipe(core, id)
    local store = addon.Profile.id(id) and recipeStore(core)
    local entry = store and store.items[id]
    if type(entry) ~= "table" then
        return nil
    end
    local recipe = decode(entry.recipe, store.strings)
    if not validRecipe(id, recipe) then
        drop(store, id)
        return nil
    end
    local at = now()
    if at > 0 then
        entry.at = at
    end
    ReadCache.stats.recipeHits = ReadCache.stats.recipeHits + 1
    return recipe
end

--- Keeps a complete recipe read (a taught spell, a profession and a name).
function ReadCache.rememberRecipe(core, id, recipe)
    if not addon.Profile.id(id) or not validRecipe(id, recipe) then
        return
    end
    local store = recipeStore(core)
    if not store or type(store.items[id]) == "table" then
        return
    end
    local copy = encode(recipe, store.strings, store.index)
    if not copy then
        return
    end
    store.count = (store.count or 0) + 1
    store.items[id] = { at = now(), recipe = copy }
    ReadCache.stats.recipeStores = ReadCache.stats.recipeStores + 1
    if store.count > ReadCache.recipeLimit + math.floor(ReadCache.recipeLimit / 10) then
        trimItems(store, ReadCache.recipeLimit)
    end
end

function ReadCache.recipeCount(core)
    local store = core and core.settings and core.settings.recipeReads
    return type(store) == "table" and store.count or 0
end

-- Pruning ----------------------------------------------------------------------------

--- At login: drops item stores of every character saved for another addon
--- version or client build, or unused for `maxAge`; the names of another
--- version, build or locale; and the item levels of another engine or build.
function ReadCache.prune(core)
    local settings = core and core.settings
    if type(settings) ~= "table" then
        return
    end
    local build, at = ReadCache.buildKey(core), now()
    local records = settings.privateCharacters
    for _, record in pairs(type(records) == "table" and records or {}) do
        if type(record) == "table" then
            local store = record.itemReads
            if type(store) == "table" then
                local key = type(store.key) == "string" and store.key or ""
                local stale = store.schema ~= ReadCache.itemSchema or key:sub(1, #build + 1) ~= build .. "|"
                if not stale and at > 0 and type(store.items) == "table" then
                    for id, entry in pairs(store.items) do
                        local used = type(entry) == "table" and tonumber(entry.at) or 0
                        if at - used > ReadCache.maxAge then
                            drop(store, id)
                        end
                    end
                    trimItems(store, ReadCache.itemLimit)
                end
                if stale or type(store.items) ~= "table" or next(store.items) == nil then
                    record.itemReads = nil
                end
            elseif store ~= nil then
                record.itemReads = nil
            end
            local levels = record.upgradeItemLevels
            if type(levels) == "table" and levels.build ~= build then
                record.upgradeItemLevels = nil
            end
        end
    end
    local names = settings.readNames
    if type(names) == "table" and names.key ~= nameKey(core) then
        settings.readNames = nil
    end
    local recipes = settings.recipeReads
    if type(recipes) == "table" and (recipes.key ~= nameKey(core) or recipes.schema ~= ReadCache.schema) then
        settings.recipeReads = nil
    elseif type(recipes) == "table" and type(recipes.items) == "table" then
        trimItems(recipes, ReadCache.recipeLimit)
    elseif recipes ~= nil then
        settings.recipeReads = nil
    end
end
