local _, addon = ...
-- Where the character goes for a profession: its capital, the merchants near it
-- and the places of the leathers.
local RecipeMaterials = addon.RewardRecipeMaterials
local profession = RecipeMaterials.profession
local Data = addon.RewardRecipeMaterialsData
local capitals = Data.capitals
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

local merchants, sellers, stocks

-- The merchants of SupplyMerchantsData by name, and by what they sell.
local function readMerchants()
    merchants, sellers, stocks = {}, {}, {}
    for id, name, map, x, y, stock in
        addon.SupplyMerchantsData.merchants:gmatch("(%d+);([^;]+);(%d+);([%d.]+);([%d.]+);(%d+)")
    do
        local supplies = addon.SupplyMerchantsData.stocks[tonumber(stock)] or {}
        local merchant = {
            id = tonumber(id),
            name = name,
            map = tonumber(map),
            x = tonumber(x) / 100,
            y = tonumber(y) / 100,
            supplies = #supplies,
        }
        merchants[name], stocks[merchant.id] = merchant, supplies
        for _, item in ipairs(supplies) do
            sellers[item] = sellers[item] or {}
            table.insert(sellers[item], merchant)
        end
    end
end

--- A merchant of the profession supplies or of the recipes by its name:
--- { id, name, map, x, y }, the spot from 0 to 1; nil when it is not known.
function RecipeMaterials.merchantNamed(name)
    if not merchants then
        readMerchants()
    end
    return merchants[name]
end

--- The supplies that the data gives to a merchant (creature ID).
function RecipeMaterials.merchantStock(npc)
    if not stocks then
        readMerchants()
    end
    return stocks[npc] or {}
end

-- Who the guild saw selling an item of no published list, where it stood.
local function observedSellers(core, item)
    local field, result = core.fieldData, {}
    for _, row in ipairs(field and field:prices("P", item) or {}) do
        local npc = field:npc(row.npc)
        if npc and npc.name and addon.isInteger(npc.map, 1, 1000000) and (npc.x or 0) + (npc.y or 0) > 0 then
            result[#result + 1] = {
                id = row.npc,
                name = npc.name,
                map = npc.map,
                x = npc.x / 100,
                y = npc.y / 100,
                supplies = 0,
            }
        end
    end
    return result[1] and result or nil
end

-- Without those this character saw without the item, unless nobody is left.
local function sellersOf(item, prices)
    if not sellers then
        readMerchants()
    end
    local absent = prices and prices:absentSupplies() or {}
    local all, left = sellers[item], {}
    for _, vendor in ipairs(all or {}) do
        if not (absent[vendor.id] and absent[vendor.id][item]) then
            left[#left + 1] = vendor
        end
    end
    return left[1] and left or all
end

-- The seller of an item in a city: the one with the most supplies, as the
-- other materials are then bought from it too.
local function catalogVendor(known, map)
    local best
    for _, vendor in ipairs(known) do
        if
            (not map or vendor.map == map)
            and (
                not best
                or vendor.supplies > best.supplies
                or vendor.supplies == best.supplies and vendor.id < best.id
            )
        then
            best = vendor
        end
    end
    return best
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

local function nearestVendor(platform, known)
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
    local best, bestDistance
    for _, vendor in ipairs(known) do
        if vendor.map == map then
            local distance = ((vendor.x - x) * width) ^ 2 + ((vendor.y - y) * height) ^ 2
            if not best or distance < bestDistance or distance == bestDistance and vendor.id < best.id then
                best, bestDistance = vendor, distance
            end
        end
    end
    return best
end

--- Who sells a supply: the nearest on the player's map, else in the city of the
--- hearthstone, else in Orgrimmar. { name, map, city, place, x, y }: `place` is
--- the zone with the coordinates. Nil for what no merchant is known to sell.
function RecipeMaterials.guidamiMerchantSource(core, item)
    local platform, known = core.platform, sellersOf(item, core.prices) or observedSellers(core, item)
    if not known then
        return nil
    end
    local vendor, mapChanged = nearestVendor(platform, known)
    if not vendor then
        local current = capitalOnMap(platform)
        vendor = current and catalogVendor(known, current)
    end
    if not vendor then
        local bound = capitalAtBind(platform)
        vendor = (bound and catalogVendor(known, bound)) or catalogVendor(known, 1454) or catalogVendor(known)
    end
    local city = localizedCapital(platform, vendor.map)
        or capitals[vendor.map]
        or addon.L.rewardProfessionZones[vendor.map]
    return {
        name = vendor.name,
        map = vendor.map,
        city = city,
        place = city
                and not mapChanged
                and addon.L.professionSpot:format(city, vendor.x * 100, vendor.y * 100)
            or city,
        x = not mapChanged and vendor.x or nil,
        y = not mapChanged and vendor.y or nil,
    }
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

--- Where the guide says to find what is missing (`result.shortages`) for a
--- Leatherworking recipe: { id, quantity, evidence = { vendor, farming } } for
--- each material, nil when it says nothing.
function RecipeMaterials.documentedSources(result, profile, faction, level)
    local documented = documentedLeatherShortages(result, profile, faction, level)
    if documented then
        return documented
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
            materials[#materials + 1] = { id = id, quantity = quantity, evidence = evidence }
        end
    end
    add(2319, { farming = farming and true or nil })
    add(2320, { vendor = true })
    return materials
end
