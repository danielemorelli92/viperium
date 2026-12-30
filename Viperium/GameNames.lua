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
