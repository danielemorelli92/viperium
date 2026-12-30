-- Recipe items for the simulated clients of tests/login_preload.lua and
-- tests/page_loading.lua (3.2.4): every catalogue item of one profession
-- (addon.RecipeItems) answers as a recipe that teaches its own spell, with a
-- skill rank that grows along the list; one recipe in three is known. An
-- item the client has not loaded answers nothing but schedules its arrival
-- (`request`), like the item world of those tests.
--
--   local RecipeWorld = assert(loadfile("tests/recipe_world.lua"))()
--   local stats = RecipeWorld.install(env, addon, {
--       profession = 165, name = "Conciatura",
--       cached = function(id) ... end,   -- whether the client has the item
--       request = function(id) ... end,  -- ask the server for it
--       exclude = function(id) ... end,  -- ids that stay ordinary items
--   })
--   stats.requests -- recipe items asked for the first time
local RecipeWorld = {}

local spellBase = 2000000

function RecipeWorld.install(env, addon, options)
    local profession = options.profession or 165
    local professionName = options.name or "Conciatura"
    local cached = options.cached or function()
        return true
    end
    local request = options.request or function() end
    local exclude = options.exclude or function()
        return false
    end
    local recipes, bySpell = {}, {}
    local list = addon.RecipeItems[profession] or {}
    for index, id in ipairs(list) do
        if not exclude(id) and not recipes[id] then
            local recipe = {
                id = id,
                index = index,
                spell = spellBase + id,
                rank = math.floor((index - 1) * 300 / math.max(1, #list)) + 1,
                name = ("Pattern: Test %d"):format(id),
                known = index % 3 == 0,
            }
            recipes[id], bySpell[recipe.spell] = recipe, recipe
        end
    end
    local stats = { requests = 0, recipes = recipes }
    local asked = {}
    local function plainID(query)
        local id = type(query) == "number" and query or tonumber((addon.Order.item(query)))
        return id and recipes[id] and id or nil
    end
    -- The recipe if the client has it, else nil after asking for it once.
    local function loaded(id)
        if cached(id) then
            return recipes[id]
        end
        if not asked[id] then
            asked[id] = true
            stats.requests = stats.requests + 1
        end
        request(id)
        return nil
    end

    env.Enum.ItemClass = env.Enum.ItemClass or {}
    env.Enum.ItemClass.Recipe = env.Enum.ItemClass.Recipe or 9
    env.Enum.ItemRecipeSubclass = env.Enum.ItemRecipeSubclass or {}
    env.Enum.ItemRecipeSubclass.Leatherworking = env.Enum.ItemRecipeSubclass.Leatherworking or 1
    env.Enum.ItemBind = env.Enum.ItemBind or { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3 }
    env.Enum.TooltipDataLineType = env.Enum.TooltipDataLineType or {}
    env.Enum.TooltipDataLineType.ItemSpellTriggerLearn = 38
    env.Enum.TooltipDataLineType.UsageRequirement = env.Enum.TooltipDataLineType.UsageRequirement or 43
    env.ITEM_MIN_SKILL = env.ITEM_MIN_SKILL or "Richiede %s (%d)"

    local items = env.C_Item
    local instant, info, name = items.GetItemInfoInstant, items.GetItemInfo, items.GetItemNameByID
    local isCached, load = items.IsItemDataCachedByID, items.RequestLoadItemDataByID
    items.GetItemInfoInstant = function(query)
        local id = plainID(query)
        if id then
            return id, "Recipe", "Leatherworking", "", 134939, 9, 1
        end
        return instant(query)
    end
    items.GetItemInfo = function(query, ...)
        local id = plainID(query)
        if id then
            local recipe = loaded(id)
            if recipe then
                local link = ("|cff1eff00|Hitem:%d::::::::60:::::::::|h[%s]|h|r"):format(id, recipe.name)
                return recipe.name, link, 2, 30, 1, nil, nil, 1, "", 134939, 500, 9, 1, 2
            end
            return nil
        end
        return info(query, ...)
    end
    env.GetItemInfo = items.GetItemInfo
    items.GetItemNameByID = function(query)
        local id = plainID(query)
        if id then
            local recipe = loaded(id)
            return recipe and recipe.name
        end
        return name and name(query)
    end
    items.IsItemDataCachedByID = function(id)
        if recipes[id] then
            return cached(id) == true
        end
        return isCached and isCached(id)
    end
    items.RequestLoadItemDataByID = function(id)
        if recipes[id] then
            loaded(id)
            return
        end
        if load then
            load(id)
        end
    end

    env.C_TooltipInfo = env.C_TooltipInfo or {}
    local tooltip = env.C_TooltipInfo.GetItemByID
    env.C_TooltipInfo.GetItemByID = function(query)
        local id = plainID(query)
        if not id then
            return tooltip and tooltip(query)
        end
        local recipe = loaded(id)
        if not recipe then
            return { lines = {} }
        end
        return {
            lines = {
                { type = 0, leftText = recipe.name },
                {
                    type = 43,
                    requirementType = 2,
                    leftText = ("Richiede %s (%d)"):format(professionName, recipe.rank),
                },
                { type = 38, args = { { field = "spellID", intVal = recipe.spell } } },
            },
        }
    end

    env.C_TradeSkillUI = env.C_TradeSkillUI or {}
    local skills = env.C_TradeSkillUI
    local owner, recipeInfo = skills.GetProfessionInfoByRecipeID, skills.GetRecipeInfo
    skills.GetProfessionInfoByRecipeID = function(spell)
        if bySpell[spell] then
            return { parentProfessionID = profession, parentProfessionName = professionName }
        end
        return owner and owner(spell)
    end
    skills.GetRecipeInfo = function(spell)
        local recipe = bySpell[spell]
        if recipe then
            return { learned = recipe.known }
        end
        if recipeInfo then
            local ok, result = pcall(recipeInfo, spell)
            return ok and result or nil
        end
    end
    return stats
end

return RecipeWorld
