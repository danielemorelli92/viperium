local _, addon = ...
local L, Names = addon.L, addon.GameNames
local Step = {}
addon.ProfessionStep = Step

-- What Home says of a profession. The guide owns the step itself: Home only
-- needs to know whether it is gathering, which gets its own words and
-- picture, and whether what the profession makes now suits the character.

local COOKING, LEATHERWORKING, SKINNING = 185, 165, 393
local gatherers = { [182] = "herbs", [186] = "ore", [SKINNING] = "skins" }
local crafting = { craft = true, cookingPractice = true, firstAidStarter = true }

--- The level an item asks for: 0 when it asks for none, nil while the client
--- does not hold the item yet (its data is requested).
function Step.itemLevel(platform, item)
    local items = platform.api.C_Item
    if not items or not addon.Profile.id(item) then
        return nil
    end
    local ok, name, _, _, _, required = pcall(items.GetItemInfo, item)
    if ok and platform:plain(name) then
        required = platform:plain(required)
        return addon.isInteger(required, 0, 1000) and required or 0
    end
    platform:read(items.RequestLoadItemDataByID, item)
    return nil
end

local function zoneName(platform, map)
    local name = map and (addon.NameCatalog.zoneName(platform, map) or L.rewardProfessionZones[map])
    return name and addon.Widgets.display(name) or nil
end

-- Nil while the client loads it: Home reads the step again after a while.
local function itemName(platform, id)
    local View, name = addon.RewardRecipeMaterialsView, addon.NameCatalog.itemName(platform, id)
    if not name then
        View.ui.requestName(platform, id)
        name = View.materialName(id)
    end
    return name and addon.Widgets.display(name) or nil
end

local function at(text, zone)
    return zone and ("%s · %s"):format(text, zone) or text
end

local function gathering(text, map, item)
    return { kind = "gather", text = text, map = map, item = item }
end

-- Where a material is gathered (GatheringPlaces), as a function of the item.
local function placesOf(core, input)
    local places, skills = addon.GatheringPlaces, {}
    for _, row in ipairs(input.profile.professions.values) do
        skills[row.id] = row.rank
    end
    return function(item)
        return places
            and addon.GatheringAdvisor.material(
                core,
                item,
                places.material(item, input.level, skills, core.fieldData)
            )
    end
end

-- The guided Leatherworking batch: gathering when its current action is.
local function leatherworking(core, input)
    local platform, private = core.platform, core.private
    local Slice = addon.FarmLeatherworkingSlice
    local record = private and type(private.record) == "function" and private:record()
    if not record or not Slice then
        return nil
    end
    local skinning
    for _, row in ipairs(input.profile.professions.values) do
        if row.id == SKINNING then
            skinning = row
        end
    end
    local place = placesOf(core, input)
    local coverage = Slice.coverage(input.skill, input.faction, input.level, {
        capture = input.capture,
        record = record,
        skinning = skinning,
        withdrawal = type(private.farmWithdrawal) == "function" and private:farmWithdrawal(record) or nil,
        localMap = core.farmLocalMap,
        level = input.level,
        conversion = addon.ProfessionChoice.conversion(core.prices, input.skill.id, function(item)
            local found = input.faction == "Horde" and place(item)
            return found and { map = found.maps[1] } or nil
        end),
        route = addon.ProfessionChoice.leatherworking(
            core.prices,
            input.skill,
            input.faction,
            input.capture,
            input.stock
        ),
    })
    local action, material = addon.RewardRecipeMaterialsView.currentAction(coverage and coverage.current)
    if not action then
        return nil
    elseif action.kind == "gather" then
        local map = action.zone and action.zone.map or action.map
        local name = itemName(platform, material.id)
        return name
            and gathering(at(L.homeGatherItem:format(name), zoneName(platform, map)), map, material.id)
    elseif action.kind == "skinning_skillup" then
        return gathering(
            at(L.homeGatherSkin:format(Names.npc(action.npc, true)), zoneName(platform, action.map)),
            action.map
        )
    end
end

-- The material to gather now for a batch of another profession: the first one
-- missing that is neither in the bank, nor made, nor a merchant's.
local function batch(core, input, id, materials, crafts)
    local prices = core.prices
    if
        not addon.GatheringPlaces
        or not prices
        or not materials
        or not materials[1]
        or input.faction ~= "Horde"
    then
        return nil
    end
    local place = placesOf(core, input)
    local plan = addon.ProfessionChoice.plan(prices, id, materials, crafts, input.stock, place)
    if next(plan.bank) or next(plan.mail) then
        return nil
    end
    for _, row in ipairs(plan.missing) do
        local item = row[1]
        local name = plan.sources[item] == "gather" and itemName(core.platform, item)
        if name then
            local map = place(item).maps[1]
            return gathering(at(L.homeGatherItem:format(name), zoneName(core.platform, map)), map, item)
        end
    end
end

-- Fishing and Cooking raised together: the fish to catch, or the food to cook.
local function combined(core, input)
    local step, other = addon.ProfessionChoice.combined(
        core,
        input.profile,
        input.faction,
        input.level,
        input.capture,
        input.stock
    )
    local stage = step.stage
    if other then
        local gather = not other.learn
            and batch(core, input, COOKING, addon.ProfessionChoice.rows(other), other.craftCount or 1)
        return gather or { kind = "next" }, nil, other.recipe.item
    end
    if step.state == "unavailable" then
        return nil
    elseif step.state == "fish" then
        local zone = zoneName(core.platform, step.map)
        local fish = itemName(core.platform, stage.raw)
        if fish or zone then
            return gathering(
                fish and at(L.homeGatherFish:format(fish), zone) or L.homeGatherFishing:format(zone),
                step.map,
                fish and stage.raw
            ),
                stage
        end
    end
    if step.state == "fishingSkill" and step.fishingHint then
        return gathering(L.homeGatherWaters[step.fishingHint])
    end
    return { kind = "next" }, stage
end

local function read(core, id, level)
    local platform, model = core.platform, addon.RewardRecipeMaterials
    local profile = core.profiles and core.profiles:localProfile(core.character)
    local skill
    for _, row in ipairs(profile and model.skills(profile) or {}) do
        skill = row.id == id and row or skill
    end
    if not skill then
        return nil
    end
    local activities = core.activities
    local captures = activities and activities:professionCaptures()
    local input = {
        profile = profile,
        skill = skill,
        level = level,
        faction = platform:read(platform.api.UnitFactionGroup, "player"),
        capture = captures and captures[id],
        stock = addon.ProfessionChoice.bagStock(platform),
    }
    local function suited(result, item)
        local required = item and Step.itemLevel(platform, item)
        result.crafted, result.requiredLevel = item, required
        result.unusable = required ~= nil and required > level
        return result
    end
    if id == COOKING then
        local result, stage, food = combined(core, input)
        if result then
            for _, recipe in ipairs(stage and input.capture and input.capture.recipes or {}) do
                food = recipe.id == stage.spell and recipe.item or food
            end
            return suited(result, food)
        end
    end
    local progress = model.localProgress(
        model.progress(profile, input.faction, level, id),
        id,
        model.preferredCapital(platform)
    )
    local state, zone = progress.state, zoneName(platform, progress.map)
    if state == "complete" then
        return { kind = "complete" }
    elseif state == "gatherLevel" or state == "level" and skill.rank >= skill.maximum then
        -- The next step waits for the character, not for the profession.
        return { kind = "next", unusable = true, requiredLevel = progress.requirement }
    elseif crafting[state] then
        local craft =
            addon.ProfessionChoice.summary(core, skill, input.faction, profile, progress, input.capture)
        local farming = id == LEATHERWORKING and input.faction == "Horde" and leatherworking(core, input)
            or id ~= LEATHERWORKING
                and craft
                and not craft.learn
                and batch(core, input, id, craft.materials, craft.crafts)
        return suited(farming or { kind = "next" }, craft and craft.item)
    elseif state == "gather" and progress.npc then
        return gathering(at(L.homeGatherSkin:format(Names.npc(progress.npc, true)), zone), progress.map)
    elseif state == "fishingPractice" and zone then
        return gathering(L.homeGatherFishing:format(zone), progress.map)
    elseif progress.fishingHint then
        return gathering(L.homeGatherWaters[progress.fishingHint])
    elseif state == "trainer" or state == "book" or state == "quest" then
        return { kind = "next" }
    end
    local map = gatherers[id]
        and skill.rank < skill.maximum
        and addon.GatheringAdvisor.zone(core, id, skill.rank)
    zone = zoneName(platform, map)
    if zone then
        return gathering(L.homeGatherZone[gatherers[id]]:format(zone), map)
    end
    return { kind = "next" }
end

--- The same for a job of Slices, which cannot pause under pcall: an error is
--- the job's to report.
Step.sliced = read

--- The current step of a profession: { kind, text, map, item, unusable }.
--- `kind` is "gather" (with its words, zone and material), "next" for any
--- other step or "complete". `unusable` is true when what it crafts now, or
--- its next target, asks for a higher character level. An item without a
--- level, such as an armor kit, always suits. Nil when nothing can be read.
function Step.read(core, id, level)
    local ok, result = pcall(read, core, id, level)
    if ok then
        return result
    else
        addon.fault(result)
    end
end
