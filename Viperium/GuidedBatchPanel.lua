local _, addon = ...
-- The widgets of the guided Leatherworking batch: the boxes, the card of the
-- step, the materials and the buttons that open a map.
local L, Theme, Board = addon.L, addon.Theme, addon.ProfessionBoard
local View = addon.RewardRecipeMaterialsView
local ui = View.ui
local farmingArea, farmingMapButtons, showTrainer, wrapped =
    ui.farmingArea, ui.farmingMapButtons, ui.showTrainer, ui.wrapped

-- The zone of a gathering step: the gathering window, or the map of the world.
local function openPlace(view, farm)
    if not farm.frame:IsShown() then
        return
    elseif farm.placeGather and view.openGathering and view.openGathering(farm.placeGather) then
        return
    elseif farm.placeMap and addon.Navigation then
        addon.Navigation.openMap(view.core.platform, farm.placeMap)
    end
end

-- Opens the map of the zone `slot` on the page, or closes the open one.
local function toggleZone(view, farm, slot)
    local zone = farm.zoneCandidates and farm.zoneCandidates[slot]
    if
        not zone
        or not view.farmingEnabled
        or not farm.frame:IsShown()
        or not farm.mapButtons[slot]:IsShown()
    then
        return
    end
    local platform = view.core.platform
    if not farm.zone then
        farm.zone = addon.FarmZoneMap.new(farm.frame, platform, function()
            if view.farmDiagnostic then
                view.farmDiagnostic.map = farm.zone.artStatus
            end
            view:layout()
        end)
    end
    if farm.zone.frame:IsShown() and farm.zone.zone == zone then
        farm.zone:close()
    else
        farm.zone:open(zone, farmingArea(platform, zone))
        farm.zone:setRemaining(farm.zoneRemaining)
    end
    if view.farmDiagnostic then
        view.farmDiagnostic.map = farm.zone.frame:IsShown() and farm.zone.artStatus or "zone-only"
    end
    farmingMapButtons(farm, platform)
    view:layout()
end

local function createButtons(view, farm)
    local frame = farm.frame
    farm.routeToggle = Theme.button(frame, L.farmRouteExpand, 234, 28, function()
        farm.routeExpanded = not farm.routeExpanded
        view:refresh(true)
    end)
    Board.button(farm.routeToggle, "secondary")
    farm.placeMapButton = Board.button(
        Theme.button(frame, L.experienceZoneMap, 180, 30, function()
            openPlace(view, farm)
        end),
        "primary"
    )
    farm.placeMapButton:Hide()
    -- One button buys every material that can also be gathered.
    farm.buyAll = Board.buyAll(frame, function()
        view:buyAll(farm.switchable)
    end)
    -- The Skinning or Leatherworking rank NPC of the current action.
    farm.trainerMap = Board.button(
        Theme.button(frame, L.experienceZoneMap, 210, 28, function()
            if farm.frame:IsShown() then
                showTrainer(view.core, farm.trainerSource)
            end
        end),
        "primary"
    )
    farm.trainerMap:Hide()
    farm.readProfession = view:openerButton(frame)
    farm.buttons = { farm.placeMapButton, farm.trainerMap, farm.readProfession }
    for slot = 1, 2 do
        local button = Theme.button(frame, "", 234, 28, function()
            toggleZone(view, farm, slot)
        end)
        Board.button(button, "secondary")
        button:Hide()
        farm.mapButtons[slot] = button
        farm.buttons[#farm.buttons + 1] = button
    end
end

--- Builds the panel, the first time the page shows the guided batch.
function View:createFarmingPanel()
    local frame = CreateFrame("Frame", nil, self.guide)
    frame:SetAllPoints(self.guide)
    -- Panel backgrounds first, below the path and material widgets.
    local pathBox = Board.box(frame, L.professionPathTitle)
    local materialsBox = Board.box(frame, L.farmMaterials)
    local action = Board.currentCard(frame)
    local farm = {
        frame = frame,
        pathBox = pathBox,
        materialsBox = materialsBox,
        action = action,
        steps = {},
        routeRows = {},
        materialRows = {},
        mapButtons = {},
        complete = wrapped(pathBox, "GameFontHighlight", Theme.colors.gold, 4),
        lastReading = addon.Facts.new(pathBox),
        priceNote = addon.Facts.new(materialsBox),
        toggle = self.guideToggle,
    }
    createButtons(self, farm)
    farm.extras = {
        {
            widget = farm.complete,
            height = function(text)
                return text:GetStringHeight() + 12
            end,
        },
        {
            widget = farm.lastReading,
            height = function(facts, width)
                return facts:arrange(width) + 8
            end,
        },
    }
    self.farmingPanel = farm
    return farm
end
