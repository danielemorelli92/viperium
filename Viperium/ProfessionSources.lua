local _, addon = ...
-- Where the materials of a step come from: the place to gather them, what the
-- auction house asks for them, and the source that the player chose for each.
local L, Names, Choice = addon.L, addon.GameNames, addon.ProfessionChoice
local Board, View = addon.ProfessionBoard, addon.RewardRecipeMaterialsView
local ui = View.ui
local destinationName, itemLabel, requestName = ui.destinationName, ui.itemLabel, ui.requestName

-- How and where to gather a material, as { text, map, zone }; nil when nothing
-- documents a place for the Horde.
function View:materialPlace(item)
    local places, core = addon.GatheringPlaces, self.core
    local platform = core.platform
    if not places or platform:read(platform.api.UnitFactionGroup, "player") ~= "Horde" then
        return nil
    end
    local profile = core.profiles and core.profiles:localProfile(core.character)
    local professions = profile and profile.professions
    local skills = {}
    for _, row in ipairs(professions and professions.values or {}) do
        skills[row.id] = row.rank
    end
    local member = core.roster and core.roster.members[core.character]
    local place = places.material(item, member and member.level, skills, core.fieldData)
    place = addon.GatheringAdvisor.material(core, item, place)
    local zones, first = {}, nil
    for _, map in ipairs(place and place.maps or {}) do
        local zone = destinationName(platform, map)
        if zone then
            zones[#zones + 1], first = addon.Widgets.display(zone), first or map
        end
    end
    if not zones[1] then
        return nil
    end
    local how
    if place.kind == "kill" or place.kind == "skin" then
        how = L.gatherHow[place.kind]:format(Names.npc(place.name, true), place.low, place.high)
    elseif place.kind == "ore" then
        how = L.gatherHow.ore:format(addon.Widgets.display(place.name))
    else
        how = L.gatherHow[place.kind]
    end
    return {
        text = L.gatherWhere:format(itemLabel(platform, item), how, table.concat(zones, L.gatherOr)),
        how = how,
        zones = table.concat(zones, L.gatherOr),
        map = first,
        zone = zones[1],
    }
end

-- What "Dove farmare" opens on for a material; nil when no place on the map
-- gives it.
local function gatherRequest(item, map)
    local skill, from = addon.GatheringAdvisor.source(item)
    return skill and { skill = skill, item = from, map = map } or nil
end

-- The button of the page: for a gathering profession its best zones, for the
-- others those of the first missing material that has places on the map.
function View:presentGather(selected, result, gathers)
    local advisor, request = addon.GatheringAdvisor, nil
    if advisor.skills[selected.id] then
        request = { skill = selected.id }
    end
    local plan = not request and result and result.plan
    for _, row in ipairs(plan and plan.missing or {}) do
        local place = result.places[row[1]]
        request = request or place and gatherRequest(row[1], place.map)
    end
    if not request and selected.gathering then
        request = { skill = selected.gathering.id }
    end
    self.gatherTarget = request and advisor.available(self.core, request) and request or nil
    self.gather:SetShown(self.openGathering ~= nil and self.gatherTarget ~= nil)
    -- "Dove farmare" has its own way to the map of the zone.
    if self.gather:IsShown() and gathers then
        self.openMap:Hide()
    end
end

-- What is left to do for the batch of a page (ProfessionChoice.plan), kept in
-- the result. Nil without prices to compare.
function View:batchPlan(result, skillID)
    local prices, platform = self.core.prices, self.core.platform
    if not prices or not result or not result.reagents or not result.reagents[1] then
        return nil
    end
    result.places = {}
    local stock, crafts = Choice.bagStock(platform), result.craftCount or 1
    result.plan = Choice.plan(prices, skillID, Choice.rows(result), crafts, stock, function(id)
        result.places[id] = self:materialPlace(id)
        return result.places[id]
    end, function(id)
        return self.farmSource[id] == "auction"
    end)
    return result.plan
end

--- What units of an item cost in the auction house, or how to read it.
function View:auctionText(id, units)
    local prices = self.core.prices
    local unit = prices and prices:unit(id)
    return unit and prices:money(unit.price * units) or L.guidamiFacts.auctionUnread
end

--- The finished materials of a batch that the character makes from what it
--- digs, with their price: { "Oppure all'asta", "60 × Copper Bar · 33a" }.
function View:finishedFacts(result)
    local facts, wanted, prices = {}, {}, self.core.prices
    for _, reagent in ipairs(result and result.reagents or {}) do
        wanted[reagent.id] = true
    end
    for _, row in ipairs(result and result.plan and result.plan.made or {}) do
        local unit = row.make.own and wanted[row.item] and prices:unit(row.item)
        if unit then
            facts[#facts + 1] = {
                L.guidamiFacts.orAuction,
                ("%d × %s · %s"):format(
                    row.quantity,
                    itemLabel(self.core.platform, row.item),
                    prices:money(unit.price * row.quantity)
                ),
            }
        end
    end
    return facts
end

-- Raccogli/Asta beside each missing material that can be gathered, by this
-- character or by the profession joined to the one on show, or made of what is
-- dug, Raccogli first; "Venditore" beside what a merchant sells.
function View:presentSources(selected, result)
    local plan, short, own, board = result and result.plan, {}, {}, self.board
    for _, entry in ipairs(plan and plan.missing or {}) do
        short[entry[1]] = entry[2]
    end
    for _, entry in ipairs(plan and plan.made or {}) do
        short[entry.item], own[entry.item] = entry.quantity, entry.make.own
    end
    local rows = {}
    for index, row in ipairs(self.reagentRows) do
        local reagent = plan and result.reagents[index]
        local id, can = reagent and reagent.id, false
        local only = id and short[id] and plan.sources[id] or nil
        if id and short[id] and only ~= "vendor" then
            local skill = addon.GatheringPlaces and addon.GatheringPlaces.requirement(id)
            can = selected.gathering ~= nil and skill == selected.gathering.id
                or own[id] == true
                -- Bought by choice: it can be made again.
                or self.farmSource[id] ~= nil
                or self:materialPlace(id) ~= nil
        end
        if can then
            row.materialID = id
            rows[#rows + 1] = { id, short[id] }
        end
        Board.setSource(
            row,
            can and (self.farmSource[id] or "gather") or nil,
            only ~= "gather" and only or nil
        )
    end
    board.switchable = rows
    Board.presentBuyAll(board.buyAll, self.core.prices, rows, self.farmSource)
end

-- Names of materials never seen by the client load on request.
function View:requestRouteItem(item)
    local platform = self.core.platform
    if not addon.NameCatalog.itemName(platform, item) then
        requestName(platform, item)
    end
end

ui.gatherRequest = gatherRequest
