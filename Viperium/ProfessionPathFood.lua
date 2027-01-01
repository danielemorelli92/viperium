local _, addon = ...
-- Pesca e Cucina as one path: what to fish, then what to cook.
local L, Names, Theme, View = addon.L, addon.GameNames, addon.Theme, addon.RewardRecipeMaterialsView
local addGroup, itemLabel = View.ui.addGroup, View.ui.itemLabel

-- The quest that opens the next rank of Cooking or Fishing, as one fact.
local function combinedArtisan(unlock)
    local quest = unlock and unlock.source and unlock.source.quest
    if quest ~= 6610 and quest ~= 6607 then
        return
    end
    if unlock.state == "levelUnknown" then
        return L.rewardProfessionCombinedArtisanLevelUnknown
    elseif unlock.state == "level" or unlock.state == "quest" then
        local label, value, place = unpack(L.rewardProfessionCombinedArtisan[quest])
        return {
            label,
            value,
            detail = unlock.state == "quest" and place or L.professionGuide.levelAt:format(35),
        }
    end
end

-- Fishing at the cap of its rank: the fish of the stage is caught all the same,
-- or waits for the next rank.
local function fishingCap(result)
    local unlock = result.fishingUnlock
    return combinedArtisan(unlock)
        or result.state == "fishingSkill" and unlock.trainer and {
            L.professionGuide.nextRank,
            Names.npc(unlock.trainer),
        }
        or L.rewardProfessionCombinedFishingCap
end

function View:presentCombined(result, choice, limit)
    local state, stage = result.state, result.stage
    local words = L.professionGuide
    local message, facts, craft = nil, {}, nil
    if stage then
        if state == "verifyRecipe" then
            local place, spot =
                stage.vendorLocation and L[stage.vendorLocation],
                addon.ProfessionAdvice.merchant(stage.vendor)
            place = place and spot and L.professionSpot:format(place, spot.x, spot.y) or place
            facts[1] = {
                words.missing,
                stage.vendor and Names.npc(stage.vendor) or words.findSeller,
                detail = place or nil,
            }
        elseif state == "learn" then
            message = L.rewardProfessionCombinedLearn
        elseif state == "fish" then
            local waters = result.waters or stage
            facts[1] = { words.waters, L[waters.location] }
            if waters.fishingMinimum then
                facts[2] = {
                    L.rewardProfessionCombinedFishingRank,
                    words.fishFrom:format(waters.fishingMinimum),
                    detail = words.fishSafe:format(waters.fishingNoEscape),
                }
            end
        elseif state == "fishingSkill" then
            message = L.rewardProfessionCombinedFishingSkill:format(result.fishingNeeded)
            addGroup(facts, nil, result.fishingHint and L[result.fishingHint] or {})
        elseif state == "fishingUnknown" then
            message = L.rewardProfessionCombinedFishingUnknown
        elseif state == "bridgeCook" then
            message = L.rewardProfessionCombinedBridge
        end
        if result.fishingUnlock then
            facts[#facts + 1] = fishingCap(result)
        end
        facts[#facts + 1] = { words.needs, words.fire }
        craft = result.craft
    elseif state == "cap" then
        message = L.rewardProfessionCombinedCap
        if result.fishingHint then
            addGroup(facts, nil, L[result.fishingHint])
        end
        local artisan = combinedArtisan(result.unlock)
        if artisan then
            facts[#facts + 1] = artisan
        elseif result.unlock.state == "trainer" then
            facts[#facts + 1] = { words.nextRank, Names.npc(result.unlock.trainer) }
        elseif result.unlock.book then
            local book = result.unlock.book
            local owned = addon.isInteger(result.bookCount, 1, 100000)
            facts[#facts + 1] = {
                words.book,
                itemLabel(self.core.platform, book.item),
                detail = owned and words.bookOwned or words.sells:format(Names.npc(book.npc)),
            }
        end
        facts[#facts + 1] = combinedArtisan(result.fishingUnlock)
    elseif state == "outside" then
        message = L.rewardProfessionCombinedOutside
    elseif state == "unknown" then
        message = L.rewardProfessionCombinedUnknown
    else
        message = L.rewardProfessionCombinedUnavailable
    end
    message = message or ""
    self.stepFacts:setFacts(facts)
    self:presentPrices(self.board, craft, choice)
    Theme.setText(self.body, message)
    local unlock = state == "cap" and result.unlock
    if unlock and (unlock.state == "trainer" or unlock.state == "book" or unlock.state == "quest") then
        -- The Cooking rank NPC: "Mostra sulla mappa" with its waypoint.
        self:presentEvidence({
            target = limit,
            map = unlock.map,
            source = unlock.source,
            state = unlock.state,
            trainer = unlock.trainer,
        }, result.craft)
    else
        self:presentEvidence({ target = limit, map = result.map }, result.craft)
    end
    self.evidence.combined = result
    if stage and (state == "verifyRecipe" or state == "learn") then
        local name = addon.NameCatalog.itemName(self.core.platform, stage.recipe)
            or L.rewardProfessionRecipe:format(Names.recipe(stage.batch.name))
        addon.Widgets.setItem(self.recipeRow, stage.recipe)
        Theme.setText(self.recipeRow.label, addon.Widgets.display(name))
        self.recipeRow:Show()
    end
    self:layout()
end
