local _, addon = ...
-- Takes the game data of the ViperiumDB addon, which the client loads first.
-- The package for the app versions that install one folder only has those same
-- files in this addon: then they are already here.
local source = _G.ViperiumData
_G.ViperiumData = nil

if source and source ~= addon and source.databaseVersion == addon.version then
    source.files = source.files and source.files + addon.files -- addon.complete, in Base.lua
    for key, value in pairs(source) do
        addon[key] = value
    end
    -- One owner only: what this addon drops after use leaves the memory.
    for key in pairs(addon) do
        source[key] = nil
    end
end

if addon.databaseVersion ~= addon.version then
    -- Without its data the addon shows a notice and nothing else (Main.lua). The
    -- files that follow still have to load: any fact they ask for is empty.
    addon.databaseMissing = true
    local others = {
        ClassTalents = true,
        GatheringSpots = true,
        ItemEffectRates = true,
        ItemSetBonuses = true,
        ItemSetNames = true,
        RecipeItems = true,
        TrainerRecipes = true,
        TrainingTalents = true,
    }
    local empty = setmetatable({}, {
        __call = function(self)
            return self
        end,
    })
    getmetatable(empty).__index = function()
        return empty
    end
    setmetatable(addon, {
        __index = function(_, key)
            local data = type(key) == "string" and (key:find("Data$") or key:find("Content$") or others[key])
            return data and empty or nil
        end,
    })
end
