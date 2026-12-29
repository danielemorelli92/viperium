local _, addon = ...
-- Where the leathers of the guide are skinned, by rank and level, and what raises
-- Skinning as far as they ask.
local Adapter = addon.FarmLeatherworkingSlice
local Data = addon.FarmLeatherworkingSliceData
local starterZones = Data.starterZones
local feralasZones = Data.feralasZones
local barrensAlternatives = Data.barrensAlternatives
local leatherZones = Data.leatherZones
local easierZones = Data.easierZones
local SKINNING, SCRAPS, THICK_LEATHER = 393, Adapter.leathers.scraps, Adapter.leathers.thick

function Adapter.feralasEligible(skinning, level)
    return skinning
        and skinning.id == SKINNING
        and addon.isInteger(skinning.rank, 220, 300)
        and addon.SignalModel.level(level)
        and level >= 44
        and addon.ProfessionAdvice.leatherFarmMaps(THICK_LEATHER, skinning, level) == 1444
end

local starterZonesMulgoreFirst = { starterZones[2], starterZones[1] }

function Adapter.readStarterMap(platform)
    local api = platform.api
    if platform:read(api.IsInInstance) == true or not api.C_Map then
        return nil
    end
    local maps = api.C_Map
    local types = api.Enum and api.Enum.UIMapType
    local id = platform:read(maps.GetBestMapForUnit, "player")
    for _ = 1, 6 do
        if id == starterZones[1].map or id == starterZones[2].map then
            return id
        end
        if not addon.Profile.id(id) or not types then
            return nil
        end
        local info = platform:read(maps.GetMapInfo, id)
        if type(info) ~= "table" then
            return nil
        end
        local mapType = platform:plain(info.mapType)
        if type(mapType) ~= "number" or (mapType ~= types.Micro and mapType ~= types.Zone) then
            return nil
        end
        id = platform:plain(info.parentMapID)
    end
end

function Adapter.gatheringZones(recipeID, materialID, skinning, level, localMap)
    if
        not skinning
        or skinning.id ~= SKINNING
        or not addon.isInteger(skinning.rank, 1, 300)
        or not addon.SignalModel.level(level)
    then
        return nil
    end
    if recipeID == 2881 and materialID == SCRAPS then
        return localMap == starterZones[2].map and starterZonesMulgoreFirst or starterZones
    end
    -- The Thick Armor Kit keeps the documented sources of its own guide step.
    if recipeID ~= 10487 and materialID == THICK_LEATHER and Adapter.feralasEligible(skinning, level) then
        return feralasZones
    end
    for _, row in ipairs(recipeID ~= 10487 and easierZones[materialID] or {}) do
        if skinning.rank >= row.rank and level >= row.level then
            return row.zones
        end
    end
    local entry = leatherZones[materialID]
    if not entry or skinning.rank < entry.rank or level < entry.level then
        return nil
    end
    if materialID == 2319 and skinning.rank >= 120 and level >= 24 then
        return barrensAlternatives
    end
    return entry.zones
end

-- Greater Thunderhawk (23–24) requires 115–120 Skinning. At 120–134
-- both levels are within 19 points of requirement.
-- Feral Scar Yeti (43–44) requires 215–220. At 220–249 its largest
-- margin is 34, within the documented skill-up range. Only the Ravasaur
-- Runner (49–50) is the goal for Rugged Leather, starting at rank 250.
-- https://www.foreverartisan.app/guides/skinning/#how-gathering-skill-ups-work
-- https://www.wowhead.com/forever/npc=5292/feral-scar-yeti
-- https://www.wowhead.com/forever/npc=6506/ravasaur-runner
function Adapter.leatherSkillup(materialID, skinning, faction, level)
    local source = leatherZones[materialID]
    if
        not skinning
        or skinning.id ~= SKINNING
        or not addon.isInteger(skinning.maximum, 1, 300)
        or not addon.isInteger(skinning.rank, 1, skinning.maximum)
        or not addon.SignalModel.level(level)
        or level < source.level
        or skinning.rank >= source.rank
    then
        return nil
    end
    local rugged = materialID == 8170
    if rugged and not Adapter.feralasEligible(skinning, level) then
        return nil
    end
    if skinning.rank == skinning.maximum then
        local unlock = addon.ProfessionAdvice.rankRoute(SKINNING, skinning.maximum, faction)
        if unlock and unlock.action == "trainer" and unlock.source and skinning.rank >= unlock.minimum then
            return {
                kind = "skinning_trainer",
                map = unlock.source.map,
                npc = unlock.source.npc,
                target = unlock.target,
                levelUnverified = unlock.levelUnverified,
            }
        end
        return nil
    end
    local target = math.min(skinning.maximum, source.rank)
    if rugged then
        local yeti = feralasZones[1]
        return { kind = "skinning_skillup", map = yeti.map, npc = yeti.npcName, target = target }
    end
    if materialID == 2319 then
        -- Ornery Plainstrider (16–17) requires 80–85. At 85–99 both
        -- levels remain within 19 points of requirement.
        if skinning.rank < 75 then
            return nil
        end
        if skinning.rank >= 80 and skinning.rank < 85 then
            -- Zhevra Charger (17–18): (level - 10) * 10 gives 80 at level 18.
            -- The NPC observation is from beta 70338.
            -- https://www.wowhead.com/forever/npc=3426/zhevra-charger
            -- https://www.wowhead.com/forever/guide/professions/skinning/overview-leveling
            -- https://www.wow-professions.com/forever/skinning-leveling-guide#75
            return {
                kind = "skinning_skillup",
                map = source.zones[1].map,
                npc = "Zhevra Charger",
                target = math.min(target, 85),
            }
        end
        local guidance = addon.RewardRecipeMaterials.progress(
            { professions = { values = { skinning } } },
            faction,
            level,
            SKINNING
        )
        if
            guidance.state == "gather"
            and guidance.map == 1413
            and guidance.npc == "Ornery Plainstrider"
            and guidance.minimumLevel == 16
            and guidance.maximumLevel == 17
        then
            -- The Forever guide recommends level 16–17 targets from
            -- 75 through 79. Ornery Plainstrider #3245 is catalogued in the Barrens.
            -- https://www.wow-professions.com/forever/skinning-leveling-guide#75
            -- https://wowforever.ninja/npcs/3245-ornery-plainstrider/
            return {
                kind = "skinning_skillup",
                map = guidance.map,
                npc = guidance.npc,
                target = skinning.rank < 80 and math.min(target, 80) or target,
            }
        end
        return nil
    end
    if skinning.rank < 120 then
        return nil
    end
    local guidance = addon.RewardRecipeMaterials.progress(
        { professions = { values = { skinning } } },
        faction,
        level,
        SKINNING
    )
    if
        guidance.state == "gather"
        and guidance.map == 1413
        and guidance.npc == "Greater Thunderhawk"
        and guidance.minimumLevel == 23
        and guidance.maximumLevel == 24
    then
        return { kind = "skinning_skillup", map = guidance.map, npc = guidance.npc, target = target }
    end
end
