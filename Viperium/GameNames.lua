local _, addon = ...
-- Italian names of the game's items, recipes, characters and quests, read
-- live from the QuestIT addon when the player runs it. Forever has no
-- Italian client: without QuestIT, or where it has no translation, the
-- original name comes back unchanged.
--
-- Everything Viperium stores, compares or sends to the guild keeps the
-- original name; a name is translated only on its way to the screen.
--
-- QuestIT publishes no interface for other addons: these are the functions
-- its own compatibility files use, read in 1.0.5. They already follow the
-- player's QuestIT settings (language, translated areas, name level), so no
-- translation is kept here. Every call is guarded, and a missing or changed
-- function leaves the original name.
local Names = {}
addon.GameNames = Names

local function module(name)
    local root = _G.QuestIT
    local value = type(root) == "table" and root[name]
    return type(value) == "table" and value or nil
end

local function call(owner, method, ...)
    local run = owner and owner[method]
    if type(run) ~= "function" then
        return nil
    end
    local ok, value = pcall(run, ...)
    if ok then
        return value
    end
end

local function usable(name)
    return type(name) == "string" and name ~= ""
end

local function chosen(name, italian)
    return italian and addon.Profile.validText(italian, 180) and italian or name
end

function Names.item(name)
    return usable(name) and chosen(name, call(module("Viewer"), "ItemNameIT", name)) or name
end

-- A recipe usually has the name of what it makes. The others (enchants,
-- smelting) are spells.
function Names.recipe(name)
    local italian = Names.item(name)
    if usable(name) and italian == name then
        return chosen(name, call(module("Interface"), "SpellName", name))
    end
    return italian
end

-- An ability or a talent. QuestIT leaves these in English until the player asks
-- it for the official names.
function Names.spell(name)
    return usable(name) and chosen(name, call(module("Interface"), "SpellName", name)) or name
end

local professionIDs = {
    ["First Aid"] = 129,
    Blacksmithing = 164,
    Leatherworking = 165,
    Alchemy = 171,
    Herbalism = 182,
    Cooking = 185,
    Mining = 186,
    Tailoring = 197,
    Engineering = 202,
    Enchanting = 333,
    Fishing = 356,
    Skinning = 393,
}

--- A profession as the client or a member names it, in the words of our texts:
--- Italian with QuestIT, unchanged without it.
function Names.profession(name)
    local id = name and professionIDs[name]
    return id and addon.Terms.italian() and addon.L.professionNames[id] or name
end

function Names.place(name)
    return usable(name) and chosen(name, call(module("Interface"), "PlaceName", name)) or name
end

function Names.quest(id, name)
    local core = module("Core")
    if not usable(name) or call(core, "Enabled", "quests") ~= true or not addon.Profile.id(id) then
        return name
    end
    return chosen(name, call(module("Viewer"), "ItalianTitle", id, name))
end

-- One objective line of a quest, with its counter ("0/10 Shadowshard Fragment").
function Names.objective(id, text)
    if not usable(text) or call(module("Core"), "Enabled", "quests") ~= true or not addon.Profile.id(id) then
        return text
    end
    return chosen(text, call(module("Viewer"), "ObjectiveTextIT", id, text))
end

-- QuestIT looks up by name only the characters of its dictionary. The rest
-- (Hahrana Ironhide) it knows by creature ID: index those by name, leaving
-- out a name whose creatures are translated differently.
local extraSource, extraByName
local function extraForms(name)
    local root = _G.QuestIT
    local source = type(root) == "table" and root.NpcNamesByIDIT
    if type(source) ~= "table" then
        return nil
    end
    if extraSource ~= source then
        extraSource, extraByName = source, {}
        for _, names in pairs(source) do
            for english, forms in pairs(type(names) == "table" and names or {}) do
                if type(forms) == "table" then
                    local known = extraByName[english]
                    if known == nil then
                        extraByName[english] = forms
                    elseif known and (known[2] ~= forms[2] or known[3] ~= forms[3]) then
                        extraByName[english] = false
                    end
                end
            end
        end
    end
    return extraByName[name]
end

local levels = { nostra = 2, ufficiale = 3 }

-- hostile: a creature to fight, which QuestIT can show at another name level.
function Names.npc(name, hostile)
    local core = module("Core")
    if not usable(name) or call(core, "Enabled", "plates") ~= true then
        return name
    end
    local kind = hostile and "mostro" or "npc"
    local italian = call(module("Npc"), "NameByName", name, kind)
    if not italian then
        local level = levels[call(core, "NameLevel", kind)]
        local forms = level and extraForms(name)
        italian = forms and forms[level]
    end
    return chosen(name, italian)
end

-- Names inside our own sentences ------------------------------------------------

-- Said on their own these are classes, which Terms.lua translates: after a word
-- we do not know they are part of a longer name ("Gordunni Warlock").
local classWords = {}
for word in ("Druid Hunter Mage Paladin Priest Rogue Shaman Warlock Warrior"):gmatch("%a+") do
    classWords[word] = true
end
-- A name goes on after these: "Hammer of the Fallen Thane".
local joins = { ["of"] = true, ["the"] = true, ["and"] = true, ["to"] = true, ["on"] = true }
local longest = 7
local letters = "[%w'\1\195-\197\128-\191%-]+"

-- The typographic apostrophe as the plain one, keeping every byte in its place.
local function plainQuotes(text)
    return (text:gsub("’", "'\1\1"))
end

-- Whether the words before `at` are part of the same name.
local function continues(text, at)
    local before = text:sub(1, at - 1):match("(" .. letters .. ") $")
    if not before then
        return false
    end
    local start = at - 1 - #before
    local opens = start == 1 or text:sub(1, start - 1):find("[%p\n]%s*$")
    return joins[before] or not opens and before:find("^%u") ~= nil
end

-- Whether the words after `last` are part of the same name.
local function goesOn(text, last)
    local at, following = last + 1
    repeat
        following = text:match("^ (" .. letters .. ")", at)
        at = at + #(following or "") + 1
    until not joins[following or ""]
    return following ~= nil and following:find("^%u") ~= nil or text:sub(last + 1, last + 1) == "_"
end

local function known(name, quests)
    if classWords[name] then
        return nil
    end
    local id = quests and quests[name]
    for _, shown in ipairs({
        id and Names.quest(id, name) or name,
        Names.spell(name),
        Names.item(name),
        Names.place(name),
        Names.npc(name),
    }) do
        if shown ~= name then
            return shown
        end
    end
end

-- The article (alone or with its preposition) before a translated name: our
-- sentence has the one of the English name ("lo Stealth", "la Furtività").
local articles = { un = "un", uno = "un", una = "un", ["un'"] = "un" }
local feminine = { una = true }
for stem in ("- de da ne su a co"):gmatch("%S+") do
    local base = stem == "-" and "" or stem
    local double = base == "" and "l" or base .. "ll"
    local short = base == "" and "il" or base .. "l"
    for _, form in ipairs({ short, double .. "o", double .. "a", double .. "'" }) do
        articles[form] = { short = short, double = double }
    end
    feminine[double .. "a"] = true
end
local feminineWords, masculineWords = {}, {}
for word in
    ("Mano Eco Luce Morte Croce Torre Notte Fonte Mente Legge Pelle Nube Voce Febbre Carne Neve Arte Fede Folgore"):gmatch(
        "%S+"
    )
do
    feminineWords[word] = true
end
for word in ("Anatema Enigma Fantasma Stemma Emblema Diadema"):gmatch("%S+") do
    masculineWords[word] = true
end

-- Whether an Italian name is feminine; nil when its ending does not say.
local function isFeminine(name)
    local word = name:match("^[^%s'’]+") or name
    if feminineWords[word] then
        return true
    elseif masculineWords[word] or word:find("o$") or word:find("ore$") then
        return false
    elseif
        word:find("a$")
        or word:find("si$")
        or word:find("à$")
        or word:find("ù$")
        or word:find("[zsg]ione$")
    then
        return true
    end
end

-- The words before a name, with their last article made right for `name`.
local function withArticle(before, name)
    local start, word, gap = before:match("()(%a+)([ '’]+)$")
    local quoted = word and gap ~= " "
    local form = word and articles[word:lower() .. (quoted and "'" or "")]
    if
        not form
        or name:find("^%S*[^s]i%f[^%w\128-\255]")
        or start > 1 and before:find("^[%w\128-\255]", start - 1)
    then
        return before
    end
    local female = isFeminine(name)
    if female == nil then
        if quoted then
            return before
        end
        female = feminine[word:lower()] == true
    end
    local initial = name:lower()
    local vowel = initial:find("^[aeiou]") or initial:find("^\195[\128-\188]")
    local heavy = initial:find("^s[^aeiou]") or initial:find("^[zxy]") or initial:find("^[gp][ns]")
    local shown
    if form == "un" then
        shown = female and (vowel and "un’" or "una ") or heavy and "uno " or "un "
    elseif vowel then
        shown = form.double .. "’"
    else
        shown = female and form.double .. "a " or heavy and form.double .. "o " or form.short .. " "
    end
    if word:find("^%u") then
        shown = shown:sub(1, 1):upper() .. shown:sub(2)
    end
    return before:sub(1, start - 1) .. shown
end

--- A sentence of ours with the names of abilities, items, places and characters
--- as QuestIT shows them. The same sentence without QuestIT. `quests` gives the
--- quest of a title.
function Names.prose(text, quests)
    if not usable(text) or call(module("Core"), "Italian") ~= true then
        return text
    end
    local plain, pieces, copied, at = plainQuotes(text), {}, 1, 1
    while true do
        local first = plain:find("%f[%w]%u", at)
        if not first then
            break
        end
        local ends, from = {}, first
        for _ = 1, longest do
            local _, last = plain:find("^" .. letters, from)
            if not last then
                break
            end
            if plain:find("^[%u%d]", from) then
                ends[#ends + 1] = last
            end
            local _, gap = plain:find("^:? ", last + 1)
            if not gap then
                break
            end
            from = gap + 1
        end
        at = (ends[1] or first) + 1
        if not continues(plain, first) then
            for index = #ends, 1, -1 do
                local last = ends[index]
                local shown = not goesOn(plain, last) and known(plain:sub(first, last):gsub("\1", ""), quests)
                if shown then
                    pieces[#pieces + 1] = withArticle(text:sub(copied, first - 1), shown)
                    pieces[#pieces + 1] = shown
                    copied, at = last + 1, last + 1
                    break
                end
            end
        end
    end
    pieces[#pieces + 1] = text:sub(copied)
    return table.concat(pieces)
end

--- The same for every text of a table, in place; the keys in `skip` stay.
function Names.translate(values, skip, quests)
    if call(module("Core"), "Italian") ~= true then
        return
    end
    for key, value in pairs(values) do
        if type(value) == "string" then
            values[key] = skip[key] and value or Names.prose(value, quests)
        elseif type(value) == "table" and not skip[key] then
            Names.translate(value, skip, quests)
        end
    end
end

-- The name of where a piece of equipment comes from: a quest or a character.
-- Bosses and quests of the activity plan arrive already translated.
function Names.source(data)
    if data.kind == "quest" then
        return Names.quest(data.questID, data.name)
    elseif
        data.kind == "event"
        or data.kind == "vendor"
        or data.kind == "world"
        or data.kind == "reputation"
    then
        return Names.npc(data.name)
    end
    return data.name
end

-- Normalized text to search in: the shown name and, when it is a
-- translation, the original one, so both find the row.
function Names.searchKey(shown, original)
    local key = addon.NameCatalog.key(shown)
    if original and original ~= shown then
        return key .. "\n" .. addon.NameCatalog.key(original)
    end
    return key
end

--- The search key of a recipe name, for one search: each name is translated and
--- normalized once, because the artisans of the guild know the same recipes.
--- Not kept for the next search: QuestIT can be switched on or off meanwhile.
function Names.recipeKeys()
    local keys = {}
    return function(name)
        local key = keys[name]
        if not key then
            key = Names.searchKey(Names.recipe(name), name)
            keys[name] = key
        end
        return key
    end
end

-- The original name of the item with this full Italian name, nil otherwise.
function Names.originalItem(text)
    local find = module("Search")
    if not usable(text) or call(module("Core"), "Italian") ~= true then
        return nil
    end
    if not find or type(find.Find) ~= "function" then
        return nil
    end
    local ok, english, found = pcall(find.Find, text:lower(), true)
    local entry = ok and not english and type(found) == "table" and found[1]
    return type(entry) == "table" and usable(entry.en) and entry.en or nil
end
