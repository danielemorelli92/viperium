local _, addon = ...
-- Where the character goes for a profession: its capital, the merchants near it
-- and the places of the leathers.
local RecipeMaterials = addon.RewardRecipeMaterials
local profession = RecipeMaterials.profession
local Data = addon.RewardRecipeMaterialsData
local merchantCatalog = Data.merchantCatalog
local capitals = Data.capitals
local silkenThreadVendors = Data.silkenThreadVendors
local capitalDistricts = Data.capitalDistricts
local documentedLeatherSources150 = Data.documentedLeatherSources150

local function capitalOnMap(platform)
    local api = platform.api
    if platform:read(api.IsInInstance) == true then
        return nil
    end
    local maps = api.C_Map
    local types = api.Enum and api.Enum.UIMapType
    local id = maps and platform:read(maps.GetBestMapForUnit, "player")
    for _ = 1, 6 do
        if capitals[id] then
            return id
        end
        local info = addon.Profile.id(id) and platform:read(maps.GetMapInfo, id)
        -- Only a micro-map can inherit a capital; dungeon maps never do.
        if
            not types
            or type(types.Micro) ~= "number"
            or type(info) ~= "table"
            or platform:plain(info.mapType) ~= types.Micro
        then
            break
        end
        id = platform:plain(info.parentMapID)
    end
end

local function localizedCapital(platform, id)
    return addon.NameCatalog.zoneName(platform, id)
end

local function capitalAtBind(platform)
    -- Forever exposes the localized bind text, with no bind map ID.
    -- Match a localized capital exactly, then an English district name; other
    -- inn names are unresolved.
    local bind = platform:read(platform.api.GetBindLocation)
    if type(bind) ~= "string" or bind == "" then
        return nil
    end
    local matched
    for id in pairs(capitals) do
        if localizedCapital(platform, id) == bind then
            if matched then
                return nil
            end
            matched = id
        end
    end
    return matched or capitalDistricts[bind]
end

-- The city whose trainers are advised: the capital the hearthstone returns
-- to, or nil (callers fall back to the documented trainer). The player's
-- position is not read: pages refresh too often for a map query.
function RecipeMaterials.preferredCapital(platform)
    return capitalAtBind(platform)
end

-- Sends a progress() result to the trainer of the player's city.
function RecipeMaterials.localProgress(progress, id, capital)
    if progress and progress.source and not progress.book then
        local source = addon.ProfessionAdvice.localTrainer(id, progress.source, progress.target, capital)
        progress.source, progress.map, progress.trainer = source, source.map, source.npc
    end
    return progress
end

function RecipeMaterials.silkenThreadSource(platform)
    local current = capitalOnMap(platform)
    local bound = not current and capitalAtBind(platform)
    local preferred = current or bound or 1454
    local vendor = merchantCatalog[silkenThreadVendors[preferred] or silkenThreadVendors[1454]]
    return {
        city = localizedCapital(platform, preferred) or capitals[preferred],
        context = current and "rewardGuardianCityCurrent"
            or bound and "rewardGuardianCityBind"
            or "rewardGuardianCityFallback",
        vendor = vendor.name,
        vendorCity = localizedCapital(platform, vendor.map) or capitals[vendor.map],
        alternative = vendor.map ~= preferred,
        price = vendor.prices and vendor.prices[4291],
        observedInGame = vendor.observedInGame,
    }
end

local function sellsMaterial(vendor, item)
    return (vendor.items and vendor.items[item]) or (vendor.prices and vendor.prices[item] ~= nil)
end

local function catalogVendor(item, map)
    local selected
    for id, vendor in pairs(merchantCatalog) do
        if
            (not map or vendor.map == map)
            and sellsMaterial(vendor, item)
            and (not selected or id < selected)
        then
            selected = id
        end
    end
    return selected and merchantCatalog[selected]
end

local function normalizedPosition(x, y)
    return type(x) == "number"
        and type(y) == "number"
        and x >= 0
        and x <= 1
        and y >= 0
        and y <= 1
        and (x ~= 0 or y ~= 0)
end

local function nearestVendor(platform, item)
    local positioned = 0
    for _, vendor in pairs(merchantCatalog) do
        if sellsMaterial(vendor, item) and normalizedPosition(vendor.x, vendor.y) then
            positioned = positioned + 1
        end
    end
    if positioned < 2 then
        return nil
    end
    local api = platform.api
    local maps = api.C_Map
    if not maps or platform:read(api.IsInInstance) == true then
        return nil
    end
    local map = platform:read(maps.GetBestMapForUnit, "player")
    if not addon.Profile.id(map) then
        return nil
    end
    local position = platform:read(maps.GetPlayerMapPosition, map, "player")
    local point = platform:read(function()
        if position then
            local x, y = position:GetXY()
            return { x = x, y = y }
        end
    end)
    -- The client can change maps while delivering the position sample.
    if platform:read(maps.GetBestMapForUnit, "player") ~= map then
        return nil, true
    end
    local x, y = point and platform:plain(point.x), point and platform:plain(point.y)
    if not normalizedPosition(x, y) then
        return nil
    end
    local scale = platform:read(function()
        if type(maps.GetMapWorldSize) == "function" then
            local width, height = maps.GetMapWorldSize(map)
            return { width = width, height = height }
        end
    end)
    local width, height = scale and platform:plain(scale.width), scale and platform:plain(scale.height)
    if
        type(width) ~= "number"
        or type(height) ~= "number"
        or not (width > 0 and width < math.huge and height > 0 and height < math.huge)
    then
        width, height = 1, 1
    end
    local best, bestDistance, count = nil, nil, 0
    for id, vendor in pairs(merchantCatalog) do
        if vendor.map == map and sellsMaterial(vendor, item) and normalizedPosition(vendor.x, vendor.y) then
            local distance = ((vendor.x - x) * width) ^ 2 + ((vendor.y - y) * height) ^ 2
            count = count + 1
            if not bestDistance or distance < bestDistance or (distance == bestDistance and id < best) then
                best, bestDistance = id, distance
            end
        end
    end
    return count >= 2 and merchantCatalog[best] or nil
end

function RecipeMaterials.guidamiMerchantSource(platform, item)
    if not catalogVendor(item) then
        return nil
    end
    local vendor, mapChanged = nearestVendor(platform, item)
    if not vendor then
        local current = capitalOnMap(platform)
        vendor = current and catalogVendor(item, current)
    end
    if not vendor then
        local bound = capitalAtBind(platform)
        vendor = (bound and catalogVendor(item, bound)) or catalogVendor(item, 1454)
    end
    if not vendor then
        return nil
    end
    local hasPoint = not mapChanged and normalizedPosition(vendor.x, vendor.y)
    return {
        name = vendor.name,
        map = vendor.map,
        price = vendor.prices and vendor.prices[item],
        observedInGame = vendor.observedInGame,
        city = localizedCapital(platform, vendor.map) or capitals[vendor.map],
        x = hasPoint and vendor.x or nil,
        y = hasPoint and vendor.y or nil,
    }
end

function RecipeMaterials.thickLeatherFeralas(profile, faction, level)
    if faction == "Horde" then
        local skinning = profession(profile and profile.professions, 393)
        return addon.ProfessionAdvice.leatherFarmMaps(4304, skinning, level) == 1444
    end
    return false
end

local function documentedLeatherShortages(result, profile, faction, level)
    local recipe = result and result.recipe
    local entry = recipe and documentedLeatherSources150[recipe.id]
    if faction ~= "Horde" or not entry or recipe.item ~= entry.item or result.state ~= "short" then
        return nil
    end
    local shortages = result.shortages or {}
    local skinning = profession(profile and profile.professions, 393)
    local materials = {}
    for _, id in ipairs(entry.ids) do
        local quantity = shortages[id]
        if addon.isInteger(quantity, 1, 10000000) then
            local evidence = {}
            if id == 2321 or id == 4291 or id == 2325 or id == 14341 then
                evidence.vendor = true
            elseif
                (id == 4234 or id == 4304 or id == 8170)
                and skinning
                and addon.isInteger(skinning.rank, 1, 300)
                and addon.SignalModel.level(level)
            then
                local map = addon.ProfessionAdvice.leatherFarmMaps(id, skinning, level)
                if
                    (id == 4234 and map == 1434)
                    or (id == 4304 and map == 1444)
                    or (id == 8170 and map == 1449)
                then
                    evidence.farming = true
                end
            end
            materials[#materials + 1] = { id = id, quantity = quantity, evidence = evidence }
        end
    end
    if #materials > 0 then
        return materials
    end
end

function RecipeMaterials.mediumKitSources(result, profile, faction, level)
    local documented = documentedLeatherShortages(result, profile, faction, level)
    if documented then
        return nil, nil, documented
    end
    local recipe = result and result.recipe
    if
        faction ~= "Horde"
        or not recipe
        or result.state ~= "short"
        or recipe.id ~= 2165
        or recipe.item ~= 2313
    then
        return nil
    end
    local shortages = result.shortages or {}
    local skinning = profession(profile and profile.professions, 393)
    local farming = skinning
        and type(skinning.rank) == "number"
        and type(level) == "number"
        and addon.ProfessionAdvice.leatherFarmMaps(2319, skinning, level) == 1413
    local materials = {}
    local function add(id, evidence)
        local quantity = shortages[id]
        if type(quantity) == "number" and quantity > 0 then
            materials[#materials + 1] = {
                id = id,
                quantity = quantity,
                evidence = evidence,
            }
        end
    end
    add(2319, { farming = farming and true or nil, tradeable = true })
    add(2320, { vendor = true, tradeable = true })
    return farming and shortages[2319] or nil, shortages[2320], materials
end

function RecipeMaterials.chooseMaterialSource(evidence, preferences)
    if evidence.farming == true and preferences.farming == true then
        return "farming", "preferred"
    end
    if evidence.vendor == true and preferences.vendor == true then
        return "vendor", "preferred"
    end
    if evidence.tradeable == true then
        if evidence.vendor == false and evidence.farming == false then
            return "auction", "required"
        end
        if preferences.auction == true then
            return "auction", "optional"
        end
    end
    for _, key in ipairs({ "vendor", "farming", "tradeable" }) do
        if evidence[key] ~= true and evidence[key] ~= false then
            return nil, "unknown"
        end
    end
    if evidence.vendor or evidence.farming or evidence.tradeable then
        return nil, "preferences_conflict"
    end
    return nil, "unavailable"
end
