local _, addon = ...
-- Guidami outside the main window: its small window with the step to do, its
-- button on the minimap, the note on the world map and the arrow that leads to
-- the next place.
local L = addon.L
local Theme = addon.Theme
local colors = addon.Theme.colors
local UI = addon.UI

--- Whether the page of the professions is on the screen: Guidami then speaks
--- from there.
function UI:onProfessions()
    return self:onScreen() and self.page == "rewardRecipeMaterials"
end

--- Keeps Guidami going while its page is closed, at every refresh. Returns
--- whether something that the professions read has changed.
function UI:followProfessions(inputsChanged, quiet)
    local professions = self.rewardRecipeMaterials
    if not professions then
        return inputsChanged
    end
    local core, onPage = self.core, self:onProfessions()
    local ready = core:ready()
    professions.quiet = quiet and core.slices ~= nil or nil
    if professions.guidamiStarted and not onPage then
        self:refreshGuidamiMinimap(professions)
        if not ready then
            -- While the client reads the guild again after a loading screen the
            -- window of Guidami waits, and comes back with the guild.
            professions.guidamiDue = true
            self:refreshGuidamiObjective(professions)
        elseif professions:outgrown() then
            inputsChanged = true
        end
        if inputsChanged then
            if not professions.guided then
                professions.guidamiInputsPending = true
            elseif professions.quiet then
                professions.guidamiDue = true
            else
                professions:refresh()
                self:refreshGuidamiObjective(professions)
            end
        end
    end
    if ready and not onPage and professions.guided and professions:renewSpecialization() then
        self:refreshGuidamiObjective(professions)
    end
    if professions.guidamiDue and quiet then
        if onPage or not professions.guided then
            professions.guidamiDue = nil
        elseif ready and not professions:settling() then
            professions.guidamiDue = nil
            professions:refreshSoon(function()
                self:refreshGuidamiObjective(professions)
            end)
        end
    end
    return inputsChanged
end

function UI:refreshGuidamiMinimap(professions)
    local visible = self.minimap
        and professions
        and professions.guidamiStarted
        and professions.owner == self.core.character
        and professions.guild == self.core.guild
        and (not self.core.settings or self.core.settings.guidamiEnabled ~= false)
    if visible and not self.guidamiMinimap then
        local guide = UI.createMinimapButton(self.minimap:GetParent())
        self.positionGuidamiMinimap(guide)
        local icon = Theme.icon(guide, "crafting", 18, colors.gold)
        icon:SetPoint("CENTER", guide.background, "CENTER")
        guide:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        guide:SetScript("OnClick", function(_, mouse)
            local view = self.rewardRecipeMaterials
            if not guide:IsShown() or not view then
                return
            end
            Theme.hideTooltip()
            local onPage = self:onProfessions()
            if mouse == "RightButton" then
                view:stopGuidami(onPage, not onPage)
                return
            end
            local enabled = not view.farmingEnabled
            local refresh = onPage or enabled and (view.guidamiInputsPending or not view.farmDiagnostic)
            view:setGuidamiActive(enabled, refresh, not onPage and not enabled)
        end)
        Theme.hint(guide, function()
            local view = self.rewardRecipeMaterials
            local action = view and view.farmingEnabled and "pause" or "resume"
            return L.guidamiMinimap, L.guidamiMinimapActions[action]
        end)
        self.guidamiMinimap = guide
    end
    if self.guidamiMinimap then
        self.guidamiMinimap:SetShown(not not visible)
    end
end

-- Puts the point of the vendor where the map shows that place now, or hides it
-- while the place is out of sight.
function UI:positionGuidamiMerchantPoint(map)
    local layer = self.guidamiWorldMap
    local point = layer and layer.vendorPoint
    if not point then
        return
    end
    point:Hide()
    local professions = self.rewardRecipeMaterials
    local step = professions and professions.farmDiagnostic
    local vendor = step and step.vendor
    if not layer:IsShown() or not vendor or not vendor.x or not vendor.y or map:GetMapID() ~= vendor.map then
        return
    end

    local platform = self.core.platform
    local screenPoint = platform:read(function()
        local canvas, viewport = map:GetCanvas(), map:GetCanvasContainer()
        local left, bottom, width, height = canvas:GetRect()
        local vx, vy, vw, vh = viewport:GetRect()
        if not left or not bottom or not vx or not vy or width <= 0 or height <= 0 then
            return
        end
        local rootScale = UIParent:GetEffectiveScale()
        local canvasScale = canvas:GetEffectiveScale() / rootScale
        local viewScale = viewport:GetEffectiveScale() / rootScale
        local x = (left + vendor.x * width) * canvasScale
        local y = (bottom + (1 - vendor.y) * height) * canvasScale
        local inset = 10
        if
            x < vx * viewScale + inset
            or x > (vx + vw) * viewScale - inset
            or y < vy * viewScale + inset
            or y > (vy + vh) * viewScale - inset
        then
            return
        end
        return { x = x, y = y }
    end)
    if screenPoint then
        point:ClearAllPoints()
        point:SetPoint("CENTER", UIParent, "BOTTOMLEFT", screenPoint.x, screenPoint.y)
        point:Show()
    end
end

local function hideNote(note)
    if note then
        note:Hide()
        if note.vendorPoint then
            note.vendorPoint:Hide()
        end
    end
end

-- The step that the note on the map tells about, its zone and its vendor.
local function stepOnMap(core, professions)
    local build = core.build
    local step = professions and professions.farmDiagnostic
    if
        addon.releaseBlocked
        or not core:ready()
        or not build
        or build.project ~= addon.project
        -- Verified on 1.60.1.71542; later ones keep it.
        or not addon.buildAtLeast(build, "1.60.1", 71542)
        or not step
        or step.mode ~= "on"
        or not professions.farmingEnabled
        or professions.guidamiState and professions.guidamiState.special
        or professions.owner ~= core.character
        or professions.guild ~= core.guild
        or not addon.isInteger(step.left, 1, 1000000)
    then
        return nil
    end
    local vendor = step.vendor
    local zone = step.zone or vendor and vendor.x and vendor.y and vendor
    if zone and not zone.areaKey then
        return step, zone, vendor
    end
end

-- The world map while it shows this zone, and the part of it that holds the
-- drawing. The first times it also asks to hear when the map opens, closes or
-- turns to another zone.
local function openMap(self, zone)
    local platform = self.core.platform
    local api, map = platform.api, platform.api.WorldMapFrame
    local registry = api.EventRegistry
    if not registry or type(registry.RegisterCallback) ~= "function" then
        return nil
    end
    local function follow()
        self:refreshGuidamiWorldMap(self.rewardRecipeMaterials)
    end
    if not self.guidamiWorldMapEvents then
        registry:RegisterCallback("WorldMapOnShow", follow, self)
        registry:RegisterCallback("WorldMapOnHide", function()
            hideNote(self.guidamiWorldMap)
        end, self)
        self.guidamiWorldMapEvents = true
    end
    if
        not map
        or not map:IsShown()
        or type(map.OnMapChanged) ~= "function"
        or type(map.GetMapID) ~= "function"
        or type(map.GetCanvasContainer) ~= "function"
        or type(api.hooksecurefunc) ~= "function"
    then
        return nil
    end
    -- Forever 71542: OnMapChanged runs after the canvas adopts the new mapID.
    if self.guidamiWorldMapHook ~= map then
        if not pcall(api.hooksecurefunc, map, "OnMapChanged", follow) then
            return nil
        end
        self.guidamiWorldMapHook = map
    end
    if platform:read(map.GetMapID, map) ~= zone.map then
        return nil
    end
    local container = platform:read(map.GetCanvasContainer, map)
    return container and map, container
end

-- A zone-wide label on the exact zone map. No canvas parenting, pin or
-- inferred geometry on parent maps or on named subareas.
local function createNote()
    local note = Theme.plate(UIParent)
    note:EnableMouse(false)
    note:SetWidth(320)
    note.vendorPoint = false
    note.icon = note:CreateTexture(nil, "ARTWORK")
    note.icon:SetSize(26, 26)
    note.icon:SetPoint("TOPLEFT", 8, -8)
    note.title = Theme.label(note, "GameFontHighlightSmall", colors.gold)
    note.title:SetPoint("TOPLEFT", 44, -7)
    note.detail = Theme.label(note, "GameFontHighlight", colors.text)
    note.detail:SetPoint("TOPLEFT", note.title, "BOTTOMLEFT", 0, -3)
    note.detail:SetPoint("TOPRIGHT", -8, -22)
    note.detail:SetJustifyH("LEFT")
    note.detail:SetWordWrap(true)
    return note
end

-- Whether the point of the vendor can follow the map while the player drags or
-- zooms it. A client that refuses is asked once.
local function followsCanvas(self, map)
    if self.guidamiMerchantPointHookAttempt ~= map then
        self.guidamiMerchantPointHookAttempt = map
        local hook = self.core.platform.api.hooksecurefunc
        local function follow()
            self:positionGuidamiMerchantPoint(map)
        end
        for _, method in ipairs({ "OnCanvasPanChanged", "OnCanvasScaleChanged", "OnCanvasSizeChanged" }) do
            if type(map[method]) ~= "function" or not pcall(hook, map, method, follow) then
                return false
            end
        end
        self.guidamiMerchantPointHooks = map
    end
    return self.guidamiMerchantPointHooks == map
end

--- The note of the step on the world map, while it shows the zone to visit.
function UI:refreshGuidamiWorldMap(professions)
    hideNote(self.guidamiWorldMap)
    local step, zone, vendor = stepOnMap(self.core, professions)
    if not step then
        return
    end
    local map, container = openMap(self, zone)
    if not map then
        return
    end
    self.guidamiWorldMap = self.guidamiWorldMap or createNote()
    local note = self.guidamiWorldMap
    note:ClearAllPoints()
    note:SetPoint("BOTTOM", container, "BOTTOM", 0, 16)
    note:SetFrameStrata(map:GetFrameStrata())
    note:SetFrameLevel(addon.WorldMap.noteLevel)
    -- The Leatherworking batch keeps icon and words in its step card.
    local action = not step.text and professions.farmingPanel.action
    local icon = step.text and step.icon or action and action.itemIcon:GetTexture()
    note.icon:SetTexture(icon)
    Theme.setText(
        note.title,
        vendor and L.guidamiWorldMapVendor:format(vendor.x * 100, vendor.y * 100) or L.guidamiWorldMapZone
    )
    Theme.setText(note.detail, step.text or action.label:GetText())
    note:SetHeight(math.max(44, 29 + note.detail:GetStringHeight()))
    note:Show()
    if vendor and type(map.GetCanvas) == "function" and followsCanvas(self, map) then
        if not note.vendorPoint then
            note.vendorPoint = note:CreateTexture(nil, "OVERLAY")
            note.vendorPoint:SetSize(20, 20)
        end
        note.vendorPoint:SetTexture(icon)
        self:positionGuidamiMerchantPoint(map)
    end
end

-- Opens the profession window of the guided step: on the step's recipe
-- where the build supports it (ProfessionsUtil, verified on 71542), else on
-- the skill line. Nothing in combat.
function UI:openGuidamiProfession(state)
    local platform = self.core.platform
    local api = platform.api
    if not state or platform:inCombat() then
        return false
    end
    local professions, trades = api.ProfessionsUtil, api.C_TradeSkillUI
    addon.GameWindows.did(platform, "profession")
    -- The client opens its window by itself from these two; the Lua of
    -- ProfessionsUtil would run as the addon's (GameWindows.lua).
    if addon.GameWindows.gamepad(platform) then
        professions = nil
        if addon.isInteger(state.recipe, 1, 4294967295) and type(trades) == "table" then
            if type(trades.OpenRecipe) == "function" and pcall(trades.OpenRecipe, state.recipe) then
                return true
            end
        end
    end
    if addon.isInteger(state.recipe, 1, 4294967295) and type(professions) == "table" then
        local open = professions.OpenProfessionFrameToRecipe
        if type(open) == "function" and pcall(open, state.recipe) then
            return true
        end
    end
    if addon.isInteger(state.skill, 1, 100000) and type(trades) == "table" then
        local open = trades.OpenTradeSkill
        if type(open) == "function" and pcall(open, state.skill) then
            return true
        end
    end
    return false
end

function UI:canOpenGuidamiProfession()
    local api = self.core.platform.api
    local professions, trades = api.ProfessionsUtil, api.C_TradeSkillUI
    return type(professions) == "table" and type(professions.OpenProfessionFrameToRecipe) == "function"
        or type(trades) == "table" and type(trades.OpenTradeSkill) == "function"
end

--- "Dove farmare" on { skill, item, map }. It closes the main window like any
--- map button. False when no place is known: the caller opens the plain map.
function UI:openGathering(request)
    if not addon.GatheringAdvisor.available(self.core, request) then
        return false
    end
    if addon.PadMap.wanted() then
        return addon.PadMap.farm(request)
    end
    self.gatheringMap = self.gatheringMap or addon.GatheringMapView.new(self.core)
    local joystick = addon.GamepadWheel.mode == "page"
    addon.WorldMap.makeRoom()
    local opened = self.gatheringMap:open(request)
    if opened and joystick then
        -- It takes the place of the page: the joystick goes on there.
        addon.GamepadBoards.take(self, { frame = self.gatheringMap.frame, keep = true })
    end
    return opened
end

-- The place of a step of Seguimi, with coordinates; nil when it has none.
function UI.guidamiPlace(platform, target)
    local place, stage = target, nil
    if target.quest then
        place, stage = addon.Navigation.questPlace(platform, target.quest, target, target)
    end
    if place and place.map and place.x and place.y then
        return {
            map = place.map,
            x = place.x,
            y = place.y,
            label = target.quest and stage and place.npc or target.label,
        }
    end
end

-- The arrow asked for from the window of Seguimi goes on to the place of the
-- next step by itself, until it is closed or another place is chosen. In
-- combat it waits: the client's pin cannot move.
function UI:followGuidami(state)
    local pointer, platform = self.pointer, self.core.platform
    if not pointer or pointer.owner ~= "guidami" or platform:inCombat() then
        return
    end
    local place = state.map and UI.guidamiPlace(platform, state.map)
    local led = self.guidamiLed
    if place and led and place.map == led.map and place.x == led.x and place.y == led.y then
        return
    end
    self.guidamiLed = place
    if place then
        addon.WorldMap.lead(platform, place.map, place.x, place.y, place.label, "guidami")
    elseif led then
        -- The arrow of World of Tools follows the pin.
        addon.WorldMap.dropPin(platform)
        pointer:clear(true)
    end
end

function UI:createGuidamiObjective()
    local card = addon.GuidamiFrame.create(self, {
        stop = function()
            local view = self.rewardRecipeMaterials
            if view and view.farmingEnabled then
                view:stopGuidami(false, true)
            end
        end,
        map = function()
            local view = self.rewardRecipeMaterials
            local state = view and view.guidamiState
            local target = state and state.map
            local opened
            if state and state.gather and self:openGathering(state.gather) then
                return
            elseif target and target.quest then
                opened = addon.Navigation.openQuestPlace(
                    self.core.platform,
                    target.quest,
                    target,
                    target,
                    target.label,
                    "guidami"
                )
            elseif target and (target.area or target.spots) then
                opened = addon.ItemSources.show(
                    self.core,
                    { spots = target.spots or { target.area }, place = target },
                    target.map,
                    target.label,
                    "guidami"
                )
            elseif target then
                opened = addon.WorldMap.open(
                    self.core.platform,
                    target.map,
                    target.x,
                    target.y,
                    target.label,
                    "guidami"
                )
            end
            -- In a fight nothing opens and the arrow stays where it was.
            if opened then
                self.guidamiLed = self.guidamiPlace(self.core.platform, target)
            end
        end,
        canMap = function()
            return addon.WorldMap.available(self.core.platform)
        end,
        profession = function()
            local view = self.rewardRecipeMaterials
            self:openGuidamiProfession(view and view.guidamiState)
        end,
        canOpenProfession = function()
            return self:canOpenGuidamiProfession()
        end,
        page = function()
            local view = self.rewardRecipeMaterials
            self.page = "rewardRecipeMaterials"
            self:show()
            -- The step is told by the chapter it belongs to.
            local chapter = view and view.guidamiState and view.guidamiState.special and 2 or 1
            if view and (view.chapter or 1) ~= chapter then
                view:openChapter(chapter)
            end
        end,
    })
    self.guidamiObjective = card
    return card
end

function UI:refreshGuidamiObjective(professions)
    local onPage = self:onProfessions()
    if professions and professions.guided and not onPage and self.core:ready() then
        professions:followGuided()
    end
    self:refreshGuidamiWorldMap(professions)
    local farm = professions and professions.farmingPanel
    local state = professions and professions.guidamiState
    local step = professions and professions.farmDiagnostic
    local available = not addon.releaseBlocked
        and self.core:ready()
        and professions
        and professions.owner == self.core.character
        and professions.guild == self.core.guild
        and professions.farmingEnabled
        and step
        and step.mode == "on"
        and state
        and (state.path or farm and farm.action:IsShown())
        and not onPage
    local card = self.guidamiObjective
    if not available then
        if card then
            card:Hide()
        end
        return
    end
    card = card or self:createGuidamiObjective()
    self:followGuidami(state)
    if state.path then
        addon.GuidamiFrame.present(card, state)
    else
        addon.GuidamiFrame.present(card, state, farm.action)
    end
    card:Show()
end
