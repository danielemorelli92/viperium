local _, addon = ...
-- Where a recipe item comes from, when the addon's own data knows it: the
-- vendors, creatures and quest givers of the leveling routes and the drops of
-- the dungeon journal. Built once, on the first lookup.
local Sources = {}
addon.RecipeSources = Sources

local byItem, bySpell

local function build()
    byItem, bySpell = {}, {}
    addon.ProfessionRoutes.recipeSources(function(source, npc, pattern, spell)
        local entry = { kind = source == "drop" and "drop" or source, name = npc.npc }
        if pattern then
            byItem[pattern] = byItem[pattern] or entry
        end
        if spell then
            bySpell[spell] = bySpell[spell] or entry
        end
    end)
    local catalogue = addon.DungeonCatalogue
    for _, dungeon in ipairs(catalogue.journal()) do
        local list = catalogue.lootGroups(dungeon.key)
        for item, groups in pairs(list and list.sources or {}) do
            if not byItem[item] then
                -- The first boss that drops it, else the dungeon alone.
                local boss
                for _, group in ipairs(groups) do
                    if group.kind == "boss" and group.name then
                        boss = group.name
                        break
                    end
                end
                byItem[item] = { kind = "drop", name = boss, place = dungeon.name }
            end
        end
    end
end

-- { kind = "vendor" | "drop" | "quest", name = creature or nil, place =
-- dungeon or nil } for the recipe, or nil when nothing is known.
function Sources.of(recipe)
    if type(recipe) ~= "table" then
        return nil
    end
    if not byItem then
        build()
    end
    return byItem[recipe.item] or (recipe.spell and bySpell[recipe.spell]) or nil
end

-- The text of a source for the recipe lists.
function Sources.text(source)
    local L, display = addon.L, addon.Widgets.display
    if not source then
        return nil
    elseif source.kind == "drop" and source.place then
        return source.name and L.recipeSourceBoss:format(display(source.name), display(source.place))
            or L.recipeSourceDungeon:format(display(source.place))
    elseif source.kind == "drop" then
        return L.recipeSourceDrop:format(display(source.name))
    elseif source.kind == "quest" then
        return L.recipeSourceQuest:format(display(source.name))
    end
    return L.recipeSourceVendor:format(display(source.name))
end
