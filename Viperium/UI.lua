local _, addon = ...
local L = addon.L
local button, printLine = addon.Widgets.button, addon.Widgets.printLine
local Theme, colors = addon.Theme, addon.Theme.colors
local UI = {}
UI.__index = UI
addon.UI = UI

-- Rail groups of the approved mockup. Each group is one rail item whose
-- pages are tabs at the top of the content area. The tools group has no
-- rail item: the banner gear opens it.
local navigation = {
    { key = "home", label = "navigationHome", icon = "overview", pages = { "overview" } },
    {
        key = "guild",
        label = "navigationGuild",
        icon = "guild",
        guild = true,
        pages = { "members", "announcements", "discord" },
    },
    {
        key = "progression",
        label = "navigationProgression",
        icon = "upgrades",
        guild = true,
        pages = {
            "upgrades",
            "rewardAccess",
            "rewardExperience",
            "rewardRecipeMaterials",
            "reputations",
        },
    },
    {
        key = "classGuide",
        label = "navigationClassGuide",
        icon = "classGuide",
        guild = true,
        pages = { "classGuide" },
    },
    {
        key = "crafting",
        label = "navigationCrafting",
        icon = "crafting",
        guild = true,
        pages = { "crafting", "recipeExchange" },
    },
    {
        key = "adventures",
        label = "navigationAdventures",
        icon = "dungeon",
        guild = true,
        pages = { "activities", "dungeonGuide", "dungeonLoot", "groups" },
    },
    {
        key = "discoveries",
        label = "navigationDiscoveries",
        icon = "discoveries",
        guild = true,
        pages = { "collection", "worldEvents" },
        -- The rail always opens Collezione; Home links to a running event.
        opensFirst = true,
    },
    {
        key = "events",
        label = "navigationEvents",
        icon = "calendar",
        guild = true,
        pages = { "calendar", "competitions", "tournaments" },
    },
    {
        key = "treasury",
        label = "navigationTreasury",
        icon = "treasury",
        guild = true,
        pages = { "treasury", "awardLog" },
    },
    {
        key = "tools",
        label = "navigationSettings",
        tools = true,
        pages = { "options", "notificationSettings", "diagnostics", "publicCopies", "administration" },
    },
    -- The inbox is a page of its own, opened from the bell: no rail entry.
    {
        key = "inbox",
        label = "notifications",
        hidden = true,
        pages = { "notifications" },
    },
}
local pageGroups = {}
for _, group in ipairs(navigation) do
    for _, page in ipairs(group.pages) do
        pageGroups[page] = group
    end
end

local pageViews = {
    members = addon.MembersView,
    crafting = addon.CraftingView,
    upgrades = addon.UpgradeView,
    classGuide = addon.ClassGuideView,
    recipeExchange = addon.RecipeExchangeView,
    calendar = addon.CalendarView,
    groups = addon.GroupsView,
    activities = addon.ActivitiesView,
    dungeonGuide = addon.DungeonGuideView,
    dungeonLoot = addon.DungeonLootView,
    competitions = addon.CompetitionView,
    tournaments = addon.TournamentView,
    worldEvents = addon.WorldEventView,
    treasury = addon.TreasuryView,
    awardLog = addon.AwardLogView,
    dashboard = addon.Dashboard,
    rewardAccess = addon.RewardAccessView,
    rewardExperience = addon.RewardExperienceView,
    rewardRecipeMaterials = addon.RewardRecipeMaterialsView,
    reputations = addon.ReputationView,
    collection = addon.CollectionView,
    notifications = addon.InboxView,
    notificationSettings = addon.InboxView,
    announcements = addon.AnnouncementsView,
    discord = addon.DiscordView,
    publicCopies = addon.PublicRelayView,
    options = addon.ReleaseView,
    administration = addon.AdminView,
    diagnostics = addon.DiagnosticsView,
}

local function makePage(ui, name)
    local core, frame, heading = ui.core, ui.frame, ui.contentAnchor or ui.heading
    local view = pageViews[name]
    if name == "members" then
        return view.new(core, frame, heading, function(guid)
            ui:navigate("crafting")
            if ui.page == "crafting" then
                ui.crafting:forMember(guid)
            end
        end, function(guid)
            ui:openComparison(guid)
        end)
    elseif name == "crafting" then
        local crafting = view.new(core, frame, heading, function(row)
            ui:openUpgrade(row)
        end)
        if crafting then
            -- The artisan profile is not under Ordini: the view clears its tab.
            crafting.pageTab = ui.tabs and ui.tabs.crafting
        end
        return crafting
    elseif name == "upgrades" then
        return view.new(core, frame, heading, function(row)
            ui:navigate("crafting")
            if ui.page == "crafting" then
                ui.crafting:openForm(row, true)
            end
        end, function(source, snapshot)
            local page = addon.Activities.page(source)
            if snapshot then
                ui:navigate(page, "exactRecommendation", { source = source, snapshot = snapshot })
            else
                ui:navigate(page, "recommendation", source)
            end
        end, true)
    elseif name == "calendar" then
        return view.new(core, frame, heading, function(key)
            ui:navigate("competitions")
            if ui.page == "competitions" then
                ui.competitions:open(key)
            end
        end)
    elseif name == "dashboard" then
        return view.new(core, frame, heading, function(page, card, target)
            ui:navigate(page, card, target)
        end)
    elseif name == "rewardAccess" or name == "rewardExperience" then
        local page = view.new(core, frame, heading, function()
            ui:navigate("overview")
        end, function(row, item)
            ui:navigate("upgrades", nil, { id = item.id, source = row, result = item.comparisonResult })
        end)
        if page and name == "rewardExperience" then
            page.openHelp = function(quest)
                ui:openGroupHelp(quest)
            end
        end
        return page
    elseif name == "dungeonLoot" then
        return view.new(core, frame, heading, function(id)
            ui:navigate("upgrades", nil, { id = id })
        end, function(dungeon)
            ui:navigate("groups")
            if ui.page == "groups" then
                ui.groups:begin("dungeon", dungeon)
            end
        end, function(key, group)
            ui:navigate("dungeonGuide", nil, { key = key, group = group })
        end)
    elseif name == "dungeonGuide" then
        return view.new(core, frame, heading, function(dungeon)
            ui:navigate("groups")
            if ui.page == "groups" then
                ui.groups:begin("dungeon", dungeon)
            end
        end, function(key, group)
            ui:navigate("dungeonLoot", nil, { key = key, group = group })
        end, function(key)
            ui.frame:Hide()
            ui.dungeonWalk:open(key)
        end)
    elseif name == "recipeExchange" then
        return view.new(core, frame, heading, function()
            ui:navigate("crafting")
            if ui.page == "crafting" then
                ui.crafting:show("registration")
            end
        end)
    elseif name == "rewardRecipeMaterials" then
        local professions = view.new(core, frame, heading)
        professions.guidamiChanged = function()
            ui:refreshGuidamiMinimap(professions)
            ui:refreshGuidamiObjective(professions)
        end
        professions.openGathering = function(request)
            return ui:openGathering(request)
        end
        return professions
    elseif name == "options" then
        return view.new(core, frame, heading, function()
            ui:navigate("overview")
            if ui.dashboard and ui.activeView == ui.dashboard then
                ui.dashboard:openSettings()
            end
        end, function(enabled)
            local professions = ui.rewardRecipeMaterials
            if professions then
                professions:guidamiPreferenceChanged(enabled)
            end
        end, {
            size = function()
                return ui.preferredWidth, ui.preferredHeight
            end,
            resize = function(width, height)
                ui.preferredWidth, ui.preferredHeight = width, height
                ui:applyWindowBounds()
                ui:saveBounds()
            end,
            hasMinimap = function()
                return ui.minimap ~= nil
            end,
            minimap = function(shown)
                if ui.minimap and not addon.releaseBlocked then
                    ui.minimap:SetShown(shown)
                end
            end,
        })
    elseif name == "diagnostics" then
        return view.new(core, frame, heading, function()
            ui:refresh()
        end)
    elseif name == "administration" then
        return ui.admin:attach(frame, heading, function()
            ui:refresh()
        end)
    elseif name == "notifications" then
        return view.new(
            core,
            frame,
            heading,
            function(notice)
                ui:openNotice(notice)
            end,
            "inbox",
            function()
                ui:navigate("notificationSettings")
            end
        )
    elseif name == "notificationSettings" then
        return view.new(core, frame, heading, nil, "settings")
    elseif name == "activities" then
        return view.new(core, frame, heading, function(dungeon)
            ui:navigate("groups")
            if ui.page == "groups" then
                ui.groups:begin("dungeon", dungeon)
            end
        end, function(row, item)
            ui:navigate("upgrades", nil, { id = item.id, source = row, result = item.comparisonResult })
        end, function(key)
            ui:navigate("dungeonLoot", nil, { key = key })
        end, function(key)
            ui:navigate("dungeonGuide", nil, { key = key })
        end, function()
            ui:navigate("rewardExperience")
        end)
    end
    return view.new(core, frame, heading)
end

-- `lines` is the list of Theme.showTooltip, or a function that returns it.
local function tooltip(frame, text, lines)
    frame:SetScript("OnEnter", function(self)
        Theme.showTooltip(self, text, type(lines) == "function" and lines() or lines)
    end)
    frame:SetScript("OnLeave", function()
        Theme.hideTooltip()
    end)
end

function UI.new(core)
    local self =
        setmetatable({ core = core, page = "overview", toasts = {}, admin = addon.AdminView.new(core) }, UI)
    self.pointer = addon.Pointer and addon.Pointer.new(self)
    self.dungeonWalk = addon.DungeonWalkHud and addon.DungeonWalkHud.new(self)
    core.toast = function(key, subject, points, entry, importance)
        self:notify(key, subject, points, entry, importance)
    end
    core.previewNotice = function()
        self:previewNotice()
    end
    core.openNoticeOptions = function()
        self:show()
        self:navigate("notificationSettings")
    end
    return self
end

local function styleMinimapButton(control)
    control:SetSize(31, 31)
    control:SetFrameStrata("MEDIUM")
    control:SetHighlightTexture(136477) -- Blizzard minimap highlight.

    local background = control:CreateTexture(nil, "BACKGROUND")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 7, -5)
    background:SetTexture(136467) -- Blizzard minimap button background.
    local ring = control:CreateTexture(nil, "OVERLAY")
    ring:SetSize(53, 53)
    ring:SetPoint("TOPLEFT")
    ring:SetTexture(136430) -- Blizzard minimap tracking border.
    return background
end

-- A bare button in the shape of the minimap ones.
function UI.createMinimapButton(map)
    local control = CreateFrame("Button", nil, map)
    control.background = styleMinimapButton(control)
    return control
end

function UI:attachMinimap()
    if self.minimap or not Minimap then
        return
    end
    local map, settings = Minimap, self.core.settings
    local control = CreateFrame("Button", nil, map)
    local background = styleMinimapButton(control)
    control:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    control:RegisterForDrag("LeftButton")
    local icon = control:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER", background, "CENTER")
    if not icon:SetTexture("Interface\\AddOns\\Viperium\\MinimapIcon.tga") then
        icon:SetSize(17, 17)
        icon:SetTexture("Interface\\AddOns\\Viperium\\Emblem.tga")
    end

    local savedAngle = settings and settings.minimapAngle
    local angle = type(savedAngle) == "number"
            and savedAngle >= -math.pi
            and savedAngle <= math.pi
            and savedAngle
        or 2.4
    local function position(target, offset, centerX, centerY)
        local radiusX, radiusY = map:GetWidth() / 2 + 5, map:GetHeight() / 2 + 5
        local at = angle + offset
        target:ClearAllPoints()
        target:SetPoint(
            "CENTER",
            map,
            "CENTER",
            math.cos(at) * radiusX - centerX,
            math.sin(at) * radiusY - centerY
        )
    end
    self.positionGuidamiMinimap = function(target)
        -- Keep the second target on the same rim, roughly one target apart.
        local radius = math.min(map:GetWidth(), map:GetHeight()) / 2 + 5
        -- The 20px background at (7,-5) is offset from the 31px hitbox.
        position(target, math.min(math.pi / 2, 38 / radius), 1.5, 0.5)
    end
    -- The group search takes the place on the other side.
    self.positionGroupMinimap = function(target)
        local radius = math.min(map:GetWidth(), map:GetHeight()) / 2 + 5
        position(target, -math.min(math.pi / 2, 38 / radius), 1.5, 0.5)
    end
    local function placeButtons()
        position(control, 0, 0, 0)
        if self.groupHud and self.groupHud.minimap then
            self.positionGroupMinimap(self.groupHud.minimap)
        end
        if self.guidamiMinimap then
            self.positionGuidamiMinimap(self.guidamiMinimap)
        end
    end
    placeButtons()
    map:HookScript("OnSizeChanged", placeButtons)

    local getCursorPosition = self.core.platform.api.GetCursorPosition
    local function followCursor()
        local centerX, centerY = map:GetCenter()
        if not centerX or not centerY then
            return
        end
        local x, y = getCursorPosition()
        local scale = map:GetEffectiveScale()
        angle = math.atan2(y / scale - centerY, x / scale - centerX)
        placeButtons()
        return angle
    end
    if type(getCursorPosition) == "function" then
        control:SetScript("OnDragStart", function()
            GameTooltip:Hide()
            control:SetScript("OnUpdate", followCursor)
        end)
        control:SetScript("OnDragStop", function()
            control:SetScript("OnUpdate", nil)
            local nextAngle = followCursor()
            if settings and nextAngle then
                settings.minimapAngle = nextAngle
            end
        end)
        control:SetScript("OnHide", function()
            control:SetScript("OnUpdate", nil)
        end)
    end
    control:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            self.page = "notifications"
            self:show()
        else
            self:toggle()
        end
    end)
    tooltip(control, "|TInterface\\AddOns\\Viperium\\Emblem.tga:16:16|t " .. L.minimap, L.minimapActions)
    -- The own Scaglie balance under the button (board PuntiEvento).
    self.minimapBalance = Theme.text(control, "badge", colors.goldBright)
    self.minimapBalance:SetPoint("TOP", control, "BOTTOM", 0, 5)
    self.minimapBalance:Hide()
    self.minimap = control
    control:SetShown(not (settings and settings.minimapHidden))
    self:refreshGuidamiMinimap(self.rewardRecipeMaterials)
end

function UI:refreshGuidamiMinimap(professions)
    local visible = self.minimap
        and professions
        and professions.guidamiStarted
        and professions.owner == self.core.character
        and professions.guild == self.core.guild
        and (not self.core.settings or self.core.settings.guidamiEnabled ~= false)
    if visible and not self.guidamiMinimap then
        local guide = CreateFrame("Button", nil, self.minimap:GetParent())
        local background = styleMinimapButton(guide)
        self.positionGuidamiMinimap(guide)
        local icon = Theme.icon(guide, "crafting", 18, colors.gold)
        icon:SetPoint("CENTER", background, "CENTER")
        guide:SetScript("OnClick", function()
            local view = self.rewardRecipeMaterials
            if not guide:IsShown() or not view then
                return
            end
            local enabled = not view.farmingEnabled
            local onPage = self.page == "rewardRecipeMaterials" and self.frame:IsShown()
            local refresh = onPage or enabled and (view.guidamiInputsPending or not view.farmDiagnostic)
            view:setGuidamiActive(enabled, refresh, not onPage and not enabled)
        end)
        tooltip(guide, L.guidamiMinimap, function()
            local view = self.rewardRecipeMaterials
            return L.guidamiMinimapActions[view and view.farmingEnabled and "pause" or "resume"]
        end)
        self.guidamiMinimap = guide
    end
    if self.guidamiMinimap then
        self.guidamiMinimap:SetShown(not not visible)
    end
end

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

function UI:refreshGuidamiWorldMap(professions)
    local core, layer = self.core, self.guidamiWorldMap
    local step = professions and professions.farmDiagnostic
    local vendor = step and step.vendor
    local zone = step and (step.zone or vendor and vendor.x and vendor.y and vendor)
    local build = core.build
    if layer then
        layer:Hide()
        if layer.vendorPoint then
            layer.vendorPoint:Hide()
        end
    end
    if
        addon.releaseBlocked
        or not core:ready()
        or not build
        or build.project ~= addon.project
        -- Verified on 1.60.1.71542; later builds of the same client keep it.
        or not addon.buildAtLeast(build, "1.60.1", 71542)
        or not professions
        or not professions.farmingEnabled
        or professions.owner ~= core.character
        or professions.guild ~= core.guild
        or not step
        or step.mode ~= "on"
    then
        return
    end
    if not zone or zone.areaKey or not addon.isInteger(step.left, 1, 1000000) then
        return
    end

    local platform = core.platform
    local api, map = platform.api, platform.api.WorldMapFrame
    local registry = api.EventRegistry
    if not registry or type(registry.RegisterCallback) ~= "function" then
        return
    end
    if not self.guidamiWorldMapEvents then
        registry:RegisterCallback("WorldMapOnShow", function()
            self:refreshGuidamiWorldMap(self.rewardRecipeMaterials)
        end, self)
        registry:RegisterCallback("WorldMapOnHide", function()
            local overlay = self.guidamiWorldMap
            if overlay then
                overlay:Hide()
                if overlay.vendorPoint then
                    overlay.vendorPoint:Hide()
                end
            end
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
        return
    end
    -- Forever 71542: OnMapChanged runs after the canvas adopts the new mapID.
    if self.guidamiWorldMapHook ~= map then
        local ok = pcall(api.hooksecurefunc, map, "OnMapChanged", function()
            self:refreshGuidamiWorldMap(self.rewardRecipeMaterials)
        end)
        if not ok then
            return
        end
        self.guidamiWorldMapHook = map
    end
    if platform:read(map.GetMapID, map) ~= zone.map then
        return
    end
    local container = platform:read(map.GetCanvasContainer, map)
    if not container then
        return
    end

    -- A zone-wide label on the exact zone map. No canvas parenting, pin or
    -- inferred geometry on parent maps or on named subareas.
    if not layer then
        layer = Theme.plate(UIParent)
        layer:EnableMouse(false)
        layer:SetWidth(320)
        layer.vendorPoint = false
        layer.icon = layer:CreateTexture(nil, "ARTWORK")
        layer.icon:SetSize(26, 26)
        layer.icon:SetPoint("TOPLEFT", 8, -8)
        layer.title = Theme.label(layer, "GameFontHighlightSmall", colors.gold)
        layer.title:SetPoint("TOPLEFT", 44, -7)
        layer.detail = Theme.label(layer, "GameFontHighlight", colors.text)
        layer.detail:SetPoint("TOPLEFT", layer.title, "BOTTOMLEFT", 0, -3)
        layer.detail:SetPoint("TOPRIGHT", -8, -22)
        layer.detail:SetJustifyH("LEFT")
        layer.detail:SetWordWrap(true)
        self.guidamiWorldMap = layer
    end
    layer:ClearAllPoints()
    layer:SetPoint("BOTTOM", container, "BOTTOM", 0, 16)
    layer:SetFrameStrata(map:GetFrameStrata())
    layer:SetFrameLevel(map:GetFrameLevel() + 5)
    -- The Leatherworking batch keeps icon and words in its step card.
    local action = not step.text and professions.farmingPanel.action
    local icon = step.text and step.icon or action and action.itemIcon:GetTexture()
    layer.icon:SetTexture(icon)
    Theme.setText(
        layer.title,
        vendor and L.guidamiWorldMapVendor:format(vendor.x * 100, vendor.y * 100) or L.guidamiWorldMapZone
    )
    Theme.setText(layer.detail, step.text or action.label:GetText())
    layer:SetHeight(math.max(44, 29 + layer.detail:GetStringHeight()))
    layer:Show()
    if vendor and type(map.GetCanvas) == "function" then
        if self.guidamiMerchantPointHookAttempt ~= map then
            self.guidamiMerchantPointHookAttempt = map
            local function positionPoint()
                self:positionGuidamiMerchantPoint(map)
            end
            for _, method in ipairs({ "OnCanvasPanChanged", "OnCanvasScaleChanged", "OnCanvasSizeChanged" }) do
                if
                    type(map[method]) ~= "function"
                    or not pcall(api.hooksecurefunc, map, method, positionPoint)
                then
                    return
                end
            end
            self.guidamiMerchantPointHooks = map
        end
        if self.guidamiMerchantPointHooks ~= map then
            return
        end
        if not layer.vendorPoint then
            layer.vendorPoint = layer:CreateTexture(nil, "OVERLAY")
            layer.vendorPoint:SetSize(20, 20)
        end
        layer.vendorPoint:SetTexture(icon)
        self:positionGuidamiMerchantPoint(map)
    elseif layer.vendorPoint then
        layer.vendorPoint:Hide()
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
    self.gatheringMap = self.gatheringMap or addon.GatheringMapView.new(self.core)
    addon.WorldMap.makeRoom()
    return self.gatheringMap:open(request)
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
        pointer:clear(true)
    end
end

function UI:createGuidamiObjective()
    local card = addon.GuidamiFrame.create(self, {
        stop = function()
            local view = self.rewardRecipeMaterials
            if view and view.farmingEnabled then
                view:setGuidamiActive(false, false, true)
            end
        end,
        map = function()
            local view = self.rewardRecipeMaterials
            local state = view and view.guidamiState
            local target = state and state.map
            if state and state.gather and self:openGathering(state.gather) then
                return
            elseif target and target.quest then
                addon.Navigation.openQuestPlace(
                    self.core.platform,
                    target.quest,
                    target,
                    target,
                    target.label,
                    "guidami"
                )
            elseif target then
                addon.WorldMap.open(
                    self.core.platform,
                    target.map,
                    target.x,
                    target.y,
                    target.label,
                    "guidami"
                )
            end
            self.guidamiLed = target and self.guidamiPlace(self.core.platform, target)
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
            self.page = "rewardRecipeMaterials"
            self:show()
        end,
    })
    self.guidamiObjective = card
    return card
end

function UI:refreshGuidamiObjective(professions)
    local onPage = self.frame and self.frame:IsShown() and self.page == "rewardRecipeMaterials"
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

function UI:attachMailbox()
    if not addon.pageAvailable("crafting") then
        if self.mailOrder then
            self.mailOrder:Hide()
        end
        return
    end
    local platform = self.core.platform
    local mailbox = platform.api.MailFrame
    if not mailbox or platform:inCombat() then
        return
    end
    if not self.mailOrder then
        self.mailOrder = button(mailbox, L.craftDraftMail, 145, function()
            if not addon.pageAvailable("crafting") then
                return
            end
            local order = self.core.crafting:singleMailOrder()
            if order then
                printLine(L[self.core.crafting:draftMail(order)])
            end
        end)
        self.mailOrder:SetPoint("TOPLEFT", mailbox, "TOPRIGHT", 3, -28)
    end
    self.mailOrder:SetShown(self.core.crafting:singleMailOrder() ~= nil)
end

-- Larger window minimums for pages that need them (content size plus the
-- shell around it).
local pageMinimums = { rewardRecipeMaterials = { 884, 622 } }

function UI:applyWindowBounds(useCurrentSize)
    local frame = self.frame
    local sizes = Theme.sizes
    local minimum = pageMinimums[self.page] or sizes.minimumWindow
    local scale = frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
    local parentScale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or scale
    local function limit(size, maximum)
        return size and size > 1 and math.min(maximum, math.max(1, math.floor(size * parentScale / scale)))
            or maximum
    end
    local maximumWidth = limit(UIParent:GetWidth(), sizes.maximumWindow[1])
    local maximumHeight = limit(UIParent:GetHeight(), sizes.maximumWindow[2])
    local minimumWidth = math.min(minimum[1], maximumWidth)
    local minimumHeight = math.min(minimum[2], maximumHeight)
    frame:SetResizeBounds(minimumWidth, minimumHeight, maximumWidth, maximumHeight)
    local width = useCurrentSize and frame:GetWidth() or self.preferredWidth
    local height = useCurrentSize and frame:GetHeight() or self.preferredHeight
    width = math.max(minimumWidth, math.min(maximumWidth, width))
    height = math.max(minimumHeight, math.min(maximumHeight, height))
    if frame:GetWidth() ~= width or frame:GetHeight() ~= height then
        frame:SetSize(width, height)
    end
    self.windowPage = self.page
end

function UI:saveBounds()
    local settings = self.core.settings
    if settings then
        local x, y = self.frame:GetCenter()
        local cx, cy = UIParent:GetCenter()
        if x and y and cx and cy then
            settings.window = {
                width = self.preferredWidth,
                height = self.preferredHeight,
                x = x - cx,
                y = y - cy,
                shell = 2,
            }
        end
    end
end

local clear = { 0, 0, 0, 0 }

local function railItem(parent, group, onClick)
    local item = CreateFrame("Button", nil, parent)
    item:SetHeight(Theme.sizes.railItem)
    item.fill = Theme.rectangle(item, clear)
    item.fill:SetAllPoints()
    local hover = Theme.rectangle(item, colors.railHover, "HIGHLIGHT")
    hover:SetAllPoints()
    item:SetHighlightTexture(hover, "BLEND")
    item.edges = Theme.outline(item, colors.selectedEdge)
    item.icon = Theme.icon(item, group.icon, 28)
    item.icon:SetPoint("LEFT", 9, 0)
    item.label = Theme.text(item, "rail", colors.railText)
    item.label:SetPoint("LEFT", 46, 0)
    item.label:SetPoint("RIGHT", -38, 0)
    item.label:SetWordWrap(false)
    item:SetFontString(item.label)
    item:SetText(L[group.label])
    item.badge = Theme.countBadge(item)
    item.badge:SetPoint("RIGHT", -10, 0)
    item:SetScript("OnClick", onClick)
    item:SetScript("OnEnter", function(control)
        -- A collapsed rail names the group in a tooltip.
        if control.collapsed then
            Theme.showTooltip(control, L[group.label], nil, "ANCHOR_RIGHT")
        end
    end)
    item:SetScript("OnLeave", function()
        Theme.hideTooltip()
    end)
    item.group = group
    return item
end

local function bannerButton(parent, icon, caption, onClick)
    local size = Theme.sizes.bannerButton
    local control = Theme.iconButton(parent, icon, caption, size, onClick)
    Theme.styleButton(control, "secondary", true)
    control.icon:SetSize(26, 26)
    control.iconName = icon
    return control
end

local function selectBannerButton(control, selected)
    if control.selected == selected then
        return
    end
    control.selected = selected
    local style = Theme.buttonStyles.secondary
    control.fill:SetColorTexture(unpack(selected and colors.selected or style.fill))
    Theme.setOutline(control.edges, selected and colors.selectedEdge or style.edge)
    Theme.setIcon(control.icon, control.iconName, selected and colors.goldTitle or colors.gold)
end

function UI:openGroup(group)
    local remembered = not group.opensFirst and self.groupPages[group.key]
    if remembered and self.tabs[remembered].available then
        return self:navigate(remembered)
    end
    for _, page in ipairs(group.pages) do
        if self.tabs[page].available then
            return self:navigate(page)
        end
    end
end

--- The invite of a channel, ready to copy.
function UI:openLink(channel)
    local discord = self.core.discord
    self.linkWindow = self.linkWindow
        or addon.LinkWindow.new(self.frame, function(...)
            local status = discord:setLink(...)
            self:refresh()
            return status
        end)
    self.linkWindow:open(channel, discord:link(channel), self.managesLinks)
end

function UI:railLink(rail, channel)
    local control = Theme.actionButton(rail, "secondary", "", 88, function()
        self:openLink(channel)
    end, 32)
    control.channel = channel
    control:HookScript("OnEnter", function()
        local missing = not self.core.discord:link(channel)
        local lines = { missing and L.guildLinkMissing or L.guildLinkTooltip }
        Theme.showTooltip(control, L.guildLinkTitles[channel], lines, "ANCHOR_RIGHT")
    end)
    control:HookScript("OnLeave", function()
        Theme.hideTooltip()
    end)
    return control
end

--- Discord and Telegram above the foot of the rail, on every page: side by
--- side, or one over the other when the rail is collapsed. In a low window
--- they share the line of the collapse toggle. A channel without an invite
--- shows only to the administrator, who can write it. Returns the height they
--- take above the toggle.
function UI:layoutLinks(memberAccess, bottom, room)
    local sizes, collapsed = Theme.sizes, self.railCollapsed
    local shown, inline = {}, not collapsed and room < 40
    for _, control in ipairs(self.railLinks) do
        local url = memberAccess and self.core.discord:link(control.channel)
        control:Hide()
        if url or (memberAccess and self.managesLinks) then
            shown[#shown + 1] = control
            local names = (collapsed or (inline and not url)) and L.guildLinkInitials or L.guildLinkNames
            local caption = names[control.channel]
            caption = url and caption or L.guildLinkAdd:format(caption)
            control:SetText(caption)
            Theme.setText(control.label, caption)
            Theme.buttonFont(control, (inline or not url) and "meta" or "button")
        end
    end
    inline = inline and #shown > 0
    local toggle, edge = self.railToggle, sizes.railPadding
    toggle:SetPoint("BOTTOMRIGHT", inline and edge + 34 - sizes.rail or -edge, edge)
    toggle.label:SetShown(not inline)
    toggle.glyph:ClearAllPoints()
    if collapsed or inline then
        toggle.glyph:SetPoint("CENTER")
    else
        toggle.glyph:SetPoint("RIGHT", toggle.label, "CENTER", -Theme.textWidth(toggle.label, 7) / 2 - 6, 0)
    end
    local rows = collapsed and #shown or math.min(#shown, 1)
    local height = rows * 32 + math.max(0, rows - 1) * 6
    if rows == 0 or (not inline and height + 8 > room) then
        return 0
    end
    local left = sizes.railPadding + (inline and 40 or 0)
    local width = (collapsed and sizes.railCollapsed or sizes.rail) - sizes.railPadding - left
    local each = collapsed and width or (width - (#shown - 1) * 6) / #shown
    for index, control in ipairs(shown) do
        local step = index - 1
        control:ClearAllPoints()
        control:SetWidth(each)
        control:SetPoint(
            "BOTTOMLEFT",
            left + (collapsed and 0 or step * (each + 6)),
            inline and sizes.railPadding + 1 or bottom + (collapsed and (#shown - index) * 38 or 0)
        )
        control:Show()
    end
    return inline and 0 or height + 8
end

function UI:buildNavigation(frame)
    local sizes = Theme.sizes
    local rail = CreateFrame("Frame", nil, frame)
    rail:SetPoint("TOPLEFT", sizes.frame, -(sizes.frame + sizes.banner))
    rail:SetPoint("BOTTOMLEFT", sizes.frame, sizes.frame)
    rail:SetWidth(sizes.rail)
    Theme.rectangle(rail, colors.rail):SetAllPoints()
    Theme.line(rail, "RIGHT", colors.dividerStrong)
    self.rail, self.railItems, self.groupPages = rail, {}, {}
    for _, group in ipairs(navigation) do
        if not group.tools and not group.hidden then
            self.railItems[group.key] = railItem(rail, group, function()
                self:openGroup(group)
            end)
        end
    end
    -- Rail foot: the player's card and the collapse toggle.
    local card = CreateFrame("Frame", nil, rail)
    card:SetPoint("BOTTOMLEFT", sizes.railPadding, sizes.railPadding + 34 + 8)
    card:SetPoint("BOTTOMRIGHT", -sizes.railPadding, sizes.railPadding + 34 + 8)
    card:SetHeight(96)
    Theme.rectangle(card, Theme.hex("#2B5642", 0.25)):SetAllPoints()
    Theme.outline(card, colors.dividerStrong)
    card.caption = Theme.text(card, "label", colors.muted)
    card.caption:SetPoint("TOPLEFT", 12, -11)
    card.caption:SetText(L.shellCharacter:upper())
    card.name = Theme.text(card, "body", colors.text)
    Theme.font(card.name, "button")
    card.name:SetPoint("TOPLEFT", 12, -29)
    card.detail = Theme.text(card, "meta", colors.secondary)
    card.detail:SetPoint("TOPLEFT", 12, -50)
    card.scaglie = Theme.text(card, "meta", colors.goldTitle)
    card.scaglie:SetPoint("TOPLEFT", 12, -69)
    for _, line in ipairs({ card.name, card.detail, card.scaglie }) do
        line:SetPoint("RIGHT", -10, 0)
        line:SetWordWrap(false)
    end
    self.railCard = card
    self.railLinks = {}
    for index, channel in ipairs(addon.GuildLinks.order) do
        self.railLinks[index] = self:railLink(rail, channel)
    end
    local toggle = Theme.button(rail, L.shellCollapse, 100, 34, function()
        local settings = self.core.settings
        if settings then
            settings.railCollapsed = not self.railCollapsed or nil
        end
        self:applyRail()
        self:refresh()
    end, true)
    toggle.lip:Hide()
    toggle.edge:Hide()
    toggle.fill:SetColorTexture(0, 0, 0, 0)
    toggle.edges = Theme.outline(toggle, colors.dividerStrong)
    Theme.buttonFont(toggle, "meta")
    toggle.label:SetTextColor(unpack(colors.muted))
    toggle.glyph = Theme.icon(toggle, "left", 12, colors.gold)
    toggle:SetPoint("BOTTOMLEFT", sizes.railPadding, sizes.railPadding)
    toggle:SetPoint("BOTTOMRIGHT", -sizes.railPadding, sizes.railPadding)
    toggle:SetScript("OnEnter", function(control)
        if self.railCollapsed or not control.label:IsShown() then
            local caption = self.railCollapsed and L.shellExpand or L.shellCollapse
            Theme.showTooltip(control, caption, nil, "ANCHOR_RIGHT")
        end
    end)
    toggle:SetScript("OnLeave", function()
        Theme.hideTooltip()
    end)
    self.railToggle = toggle

    -- One tab per page; only the tabs of the current group are shown.
    local tabTop = sizes.frame + sizes.banner + sizes.padTop + sizes.title + sizes.gap
    local strip = CreateFrame("Frame", nil, frame)
    strip:SetPoint("TOPLEFT", sizes.contentLeft, -tabTop)
    strip:SetPoint("TOPRIGHT", -sizes.padX, -tabTop)
    strip:SetHeight(sizes.tab)
    Theme.line(strip, "BOTTOM", colors.frame, 2)
    self.tabStrip, self.tabs = strip, {}
    for _, group in ipairs(navigation) do
        for _, page in ipairs(group.pages) do
            local caption = L.navigationTabs[page] or L[page]
            local tab = Theme.tab(strip, caption, 96, function()
                self:navigate(page)
            end, sizes.tab)
            Theme.buttonFont(tab, "tab")
            tab.marker = tab.underline
            tab:SetWidth(math.max(72, math.ceil(Theme.textWidth(tab.label, 8)) + 32))
            tab.naturalWidth = tab:GetWidth()
            self.tabs[page] = tab
        end
    end
end

-- Expanded or collapsed rail (icons only); the choice is saved. Page
-- content starts after the rail, so the shared content edge moves with it.
function UI:applyRail()
    local sizes = Theme.sizes
    local settings = self.core.settings
    local collapsed = type(settings) == "table" and settings.railCollapsed == true
    self.railCollapsed = collapsed
    local width = collapsed and sizes.railCollapsed or sizes.rail
    self.rail:SetWidth(width)
    sizes.contentLeft = sizes.frame + width + sizes.padX
    local headingTop = sizes.frame + sizes.banner + sizes.padTop
    self.heading:ClearAllPoints()
    self.heading:SetPoint("TOPLEFT", sizes.contentLeft, -headingTop)
    local tabTop = headingTop + sizes.title + sizes.gap
    self.tabStrip:ClearAllPoints()
    self.tabStrip:SetPoint("TOPLEFT", sizes.contentLeft, -tabTop)
    self.tabStrip:SetPoint("TOPRIGHT", -sizes.padX, -tabTop)
    self.anchorTop = nil
    if self.action then
        self.action:ClearAllPoints()
        self.action:SetPoint("BOTTOMLEFT", sizes.contentLeft, 18)
    end
    if self.footerSync then
        self.footerSync:ClearAllPoints()
        self.footerSync:SetPoint("BOTTOMLEFT", sizes.contentLeft, sizes.padBottom + 2)
    end
    local toggle = self.railToggle
    toggle:SetText(collapsed and "" or L.shellCollapse)
    Theme.setIcon(toggle.glyph, collapsed and "right" or "left", colors.gold)
    for _, item in pairs(self.railItems) do
        item.collapsed = collapsed
        item.label:SetShown(not collapsed)
        item.icon:ClearAllPoints()
        item.icon:SetPoint("LEFT", collapsed and 6 or 9, 0)
        item.badge:ClearAllPoints()
        if collapsed then
            item.badge:SetPoint("CENTER", item.icon, "TOPRIGHT", 2, -2)
        else
            item.badge:SetPoint("RIGHT", -10, 0)
        end
    end
end

local function pageVisible(page, group, memberAccess, adminVisible)
    return (not group.guild or memberAccess)
        and addon.pageAvailable(page)
        and (page ~= "publicCopies" or memberAccess)
        and (page ~= "administration" and page ~= "awardLog" or adminVisible)
end

-- Tabs fit the strip: the padding shrinks first, then the font, and only
-- then the captions are cut.
function UI:layoutTabs(tabs)
    local sizes = Theme.sizes
    local count = #tabs
    if count == 0 then
        return
    end
    local available = math.floor((self.frame:GetWidth() or 0) - sizes.contentLeft - sizes.padX)
    local function textSum()
        local sum = 0
        for _, tab in ipairs(tabs) do
            sum = sum + math.ceil(Theme.textWidth(tab.label, 8))
        end
        return sum
    end
    local function setStyle(style)
        for _, tab in ipairs(tabs) do
            if tab.fontStyle ~= style then
                tab.fontStyle = style
                Theme.buttonFont(tab, style)
            end
        end
    end
    local gaps = 2 * (count - 1)
    setStyle("tab")
    local sum = textSum()
    local pad = 32
    if available > 0 and sum + pad * count + gaps > available then
        pad = math.max(16, math.floor((available - sum - gaps) / count))
        if sum + pad * count + gaps > available then
            setStyle("meta")
            sum = textSum()
            pad = math.max(10, math.min(32, math.floor((available - sum - gaps) / count)))
        end
    end
    -- When even that is too much only the longest captions are cut.
    local widths, sorted = {}, {}
    for index, tab in ipairs(tabs) do
        widths[index] = math.ceil(Theme.textWidth(tab.label, 8)) + pad
        sorted[index] = widths[index]
    end
    table.sort(sorted)
    local left, cap = available > 0 and available - gaps or math.huge, math.huge
    for index, width in ipairs(sorted) do
        local share = math.floor(left / (count - index + 1))
        if width > share then
            cap = share
            break
        end
        left = left - width
    end
    local x = 0
    for index, tab in ipairs(tabs) do
        local width = math.min(widths[index], cap)
        tab:SetWidth(math.max(40, width))
        tab:ClearAllPoints()
        tab:SetPoint("BOTTOMLEFT", x, 0)
        x = x + tab:GetWidth() + 2
    end
end

-- Unread notices for the bell badge. The visibility checks run at most once
-- a second unless the stored notices or their read state change.
function UI:unreadNotices()
    local core, Notice = self.core, addon.Notifications
    if not core:ready() then
        return 0
    end
    local at = core.platform:serverTime()
    local entries = Notice.list(core.settings, core.character, at)
    local pending = {}
    for _, entry in ipairs(entries) do
        if not entry.read then
            pending[#pending + 1] = entry
        end
    end
    local key = table.concat({ tostring(at), #entries, #pending, tostring(core.character) }, ":")
    if self.unreadKey ~= key then
        local unread = 0
        for _, entry in ipairs(pending) do
            if Notice.visible(core, entry) then
                unread = unread + 1
            end
        end
        self.unreadKey, self.unreadCount = key, unread
    end
    return self.unreadCount
end

-- The painted banner of each section.
local bannerFiles = {
    home = "BannerHome",
    guild = "BannerGuild",
    progression = "BannerProgression",
    classGuide = "BannerProgression",
    crafting = "BannerCrafting",
    adventures = "BannerAdventures",
    discoveries = "BannerTreasury",
    events = "BannerEvents",
    treasury = "BannerTreasury",
    tools = "BannerHome",
    inbox = "BannerHome",
}

function UI:refreshBannerArt(group)
    local art = self.bannerArt
    local file = addon.Art.addonFile(bannerFiles[group] or "BannerHome")
    if art and art.artFile ~= file then
        art:SetTexture(file)
        art.artFile = file
    end
end

-- A long section name goes on two lines, a step smaller, instead of being cut.
local function fitLabel(label, room)
    Theme.font(label, "rail")
    local long = Theme.textWidth(label, 8) > room
    label:SetWordWrap(long)
    if long then
        Theme.font(label, "tab")
    end
end

function UI:refreshNavigation(memberAccess, adminVisible, authority)
    local sizes = Theme.sizes
    local current = pageGroups[self.page]
    if not current or not pageVisible(self.page, current, memberAccess, adminVisible) then
        self.page, current = "overview", pageGroups.overview
    end
    self.groupPages[current.key] = self.page
    self:refreshBannerArt(current.key)

    local y, shownItems = -16, 0
    local foot = sizes.railPadding + 34 + 8
    local counts = self:railCounts(memberAccess)
    for _, group in ipairs(navigation) do
        local visible = false
        for _, page in ipairs(group.pages) do
            local available = pageVisible(page, group, memberAccess, adminVisible) and true or false
            self.tabs[page].available = available
            visible = visible or available
        end
        local item = self.railItems[group.key]
        if item then
            item:SetShown(visible)
            if visible then
                shownItems = shownItems + 1
                local selected = group == current
                item.fill:SetColorTexture(unpack(selected and colors.selected or clear))
                Theme.showOutline(item.edges, selected)
                item.label:SetTextColor(unpack(selected and colors.selectedText or colors.railText))
                Theme.setIcon(item.icon, group.icon, selected and colors.goldTitle or colors.gold)
                Theme.setCountBadge(item.badge, counts[group.key])
                local edge = item.badge:IsShown() and item.badge:GetWidth() + 16 or 8
                item.label:SetPoint("RIGHT", -edge, 0)
                fitLabel(item.label, sizes.rail - 2 * sizes.railPadding - 46 - edge)
            end
        end
    end
    -- In a low window the entries shrink so that all of them stay above the
    -- foot of the rail.
    local space = (self.rail:GetHeight() or 0) + y - foot
    local step = sizes.railItem + sizes.railGap
    if space > 0 and shownItems > 0 then
        step = math.max(30, math.min(step, math.floor(space / shownItems)))
    end
    for _, group in ipairs(navigation) do
        local item = self.railItems[group.key]
        if item and item:IsShown() then
            item:SetHeight(step - sizes.railGap)
            local side = math.min(28, step - sizes.railGap)
            item.icon:SetSize(side, side)
            item:ClearAllPoints()
            item:SetPoint("TOPLEFT", sizes.railPadding, y)
            item:SetPoint("TOPRIGHT", -sizes.railPadding, y)
            y = y - step
        end
    end
    -- The links to Discord and Telegram, then the player's card when the rail
    -- is expanded and still has room for it.
    self.managesLinks = adminVisible and authority ~= nil
    local room = (self.rail:GetHeight() or 0) + y - foot
    local cardHeight = self.railCard:GetHeight() + 8
    local links = self:layoutLinks(memberAccess, foot, room)
    local card = not self.railCollapsed and room >= links + cardHeight and self:characterCard() or nil
    if card and links > 0 then
        self:layoutLinks(memberAccess, foot + cardHeight, room - cardHeight)
    end
    self.railCard:SetShown(card ~= nil)
    if card then
        Theme.setText(self.railCard.name, card.name)
        Theme.setText(self.railCard.detail, card.detail)
        Theme.setText(self.railCard.scaglie, card.scaglie)
    end

    local shownTabs = {}
    for _, group in ipairs(navigation) do
        for _, page in ipairs(group.pages) do
            local tab = self.tabs[page]
            local visible = group == current and tab.available
            tab:SetShown(visible)
            if visible then
                shownTabs[#shownTabs + 1] = tab
            end
        end
    end
    self:layoutTabs(shownTabs)
    for _, group in ipairs(navigation) do
        for _, page in ipairs(group.pages) do
            local tab = self.tabs[page]
            local selected = page == self.page
                and not (page == "crafting" and self.crafting and self.crafting.screen == "registration")
            local waiting = page == "administration" and authority == nil
            tab:SetEnabled(not selected and not waiting)
            Theme.selectTab(tab, selected)
            if waiting and not selected then
                tab.label:SetTextColor(unpack(colors.muted))
            end
        end
    end
    local count = #shownTabs
    -- Views hang below this anchor: under the tabs, or under the title of a
    -- single-page group.
    local tabbed = count > 1
    self.tabStrip:SetShown(tabbed)
    local top = sizes.frame
        + sizes.banner
        + sizes.padTop
        + sizes.title
        + (tabbed and sizes.gap + sizes.tab or 0)
    if self.anchorTop ~= top then
        self.anchorTop = top
        self.contentAnchor:ClearAllPoints()
        self.contentAnchor:SetPoint("TOPLEFT", sizes.contentLeft, -(top + 1))
        self.contentAnchor:SetPoint("TOPRIGHT", -sizes.padX, -(top + 1))
    end
    Theme.setText(self.heading, current.key == "home" and L.overview or L[current.label])

    selectBannerButton(self.settingsButton, current.tools == true)
    selectBannerButton(self.noticeButton, self.page == "notifications")
    Theme.setBadge(self.noticeBadge, self:unreadNotices())
    local online
    local roster = memberAccess and self.core.roster
    if roster then
        online = 0
        for _, member in pairs(roster.members) do
            if member.presence == "memberStatusOnline" then
                online = online + 1
            end
        end
    end
    local guild = memberAccess and self:guildName()
    local parts = {}
    if guild then
        parts[#parts + 1] = guild
    end
    if online then
        parts[#parts + 1] = L.bannerOnline:format(online)
    end
    local status = table.concat(parts, " · ")
    self.bannerCrest:SetShown(guild ~= nil)
    if self.bannerStatus:GetText() ~= status then
        self.bannerStatus:SetText(status)
        self.bannerStatus:ClearAllPoints()
        self.bannerStatus:SetPoint("TOPLEFT", self.bannerEmblem, "RIGHT", guild and 38 or 17, -4)
        -- The title sits on the emblem's center line, raised over a status.
        self.bannerTitle:ClearAllPoints()
        self.bannerTitle:SetPoint(status == "" and "LEFT" or "BOTTOMLEFT", self.bannerEmblem, "RIGHT", 16, 0)
    end
    self:refreshScaglie(memberAccess)
end

-- The guild name as the client reports it, or nil; never stored.
function UI:guildName()
    local platform = self.core.platform
    local name = platform:read(platform.api.GetGuildInfo, "player")
    return type(name) == "string" and name ~= "" and addon.Widgets.display(name) or nil
end

-- Scaglie balances and the guild ranking, recomputed at most every 5 s.
function UI:scaglieStanding()
    local core = self.core
    local at = core.platform:serverTime() or 0
    if not core:ready() or not core.guild or not addon.Scaglie then
        return nil
    end
    local cache = self.scaglieCache
    if cache and cache.guild == core.guild and cache.character == core.character and at < cache.expires then
        return cache
    end
    local _, balances = addon.Scaglie.ledger(core.guild)
    local own = balances[core.character] or 0
    local rank
    if own > 0 then
        rank = 1
        for guid, amount in pairs(balances) do
            if guid ~= core.character and amount > own then
                rank = rank + 1
            end
        end
    end
    cache = { guild = core.guild, character = core.character, expires = at + 5, balance = own, rank = rank }
    self.scaglieCache = cache
    return cache
end

function UI:refreshScaglie(memberAccess)
    local standing = memberAccess and self:scaglieStanding()
    local box = self.scaglieBox
    box:SetShown(standing ~= nil)
    if standing then
        Theme.setText(box.value, addon.ScaglieUI.amount(standing.balance))
        local width = math.max(Theme.textWidth(box.value, 9), Theme.textWidth(box.caption, 7))
        box:SetWidth(math.ceil(width) + 50)
    end
end

-- Counts on the rail items: orders I can craft, events within a day and
-- group signals that suit me. Read at most every 5 s.
function UI:railCounts(memberAccess)
    local core = self.core
    local at = core.platform:serverTime() or 0
    if not memberAccess or not core:ready() then
        return {}
    end
    local cache = self.railCountCache
    if cache and cache.expires > at and cache.character == core.character then
        return cache.values
    end
    local values = {}
    if core.crafting and addon.pageAvailable("crafting") then
        values.crafting = core.crafting:availableCount()
    end
    local events = 0
    for _, row in pairs(core.calendar and core.calendar:data() or {}) do
        local event = row.current
        if event and not event.cancelled and event.start >= at and event.start < at + 86400 then
            events = events + 1
        end
    end
    values.events = events
    if core.groups and core.groups:ready() then
        local signals = 0
        for _, entry in ipairs(core.groups:list(nil, at)) do
            if entry.dashboard and not entry.own then
                signals = signals + 1
            end
        end
        values.adventures = signals
    end
    self.railCountCache = { expires = at + 5, character = core.character, values = values }
    return values
end

-- The rail card: name, level and main profession, Scaglie and ranking.
local secondaryProfessions = { [129] = true, [185] = true, [356] = true }
function UI:characterCard()
    local core = self.core
    if not core:ready() or not core.character then
        return nil
    end
    local platform = core.platform
    local member = core.roster and core.roster.members[core.character]
    local name = platform:read(platform.api.UnitName, "player") or member and (member.target or member.name)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    local parts = {}
    local level = platform:read(platform.api.UnitLevel, "player")
    if addon.isInteger(level, 1, 255) then
        parts[#parts + 1] = L.shellLevel:format(level)
    end
    local profile = core.profiles and core.profiles:localProfile(core.character)
    local rows = profile and profile.professions and profile.professions.values
    local best
    for _, row in pairs(type(rows) == "table" and rows or {}) do
        if
            type(row) == "table"
            and not secondaryProfessions[row.id]
            and type(row.rank) == "number"
            and type(row.name) == "string"
            and (not best or row.rank > best.rank)
        then
            best = row
        end
    end
    if best then
        parts[#parts + 1] = ("%s %d"):format(addon.Widgets.display(best.name), best.rank)
    end
    local standing = self:scaglieStanding()
    local scaglie = ""
    if standing then
        scaglie = L.shellScaglie:format(addon.ScaglieUI.amount(standing.balance))
        if standing.rank then
            scaglie = scaglie .. " · " .. L.shellRank:format(standing.rank)
        end
    end
    return { name = addon.Widgets.display(name), detail = table.concat(parts, " · "), scaglie = scaglie }
end

function UI:build()
    local frame = CreateFrame("Frame", "ViperiumMainFrame", UIParent, "BackdropTemplate")
    self.frame = frame
    -- The native Escape handler closes frames listed here.
    local special = _G.UISpecialFrames
    if type(special) == "table" then
        local listed = false
        for _, entry in ipairs(special) do
            listed = listed or entry == "ViperiumMainFrame"
        end
        if not listed then
            special[#special + 1] = "ViperiumMainFrame"
        end
    end
    frame:HookScript("OnHide", function()
        if self.linkWindow then
            self.linkWindow.frame:Hide()
        end
        self:refreshGuidamiObjective(self.rewardRecipeMaterials)
    end)
    -- Every map button closes the window, or the map would open behind it.
    -- Guidami's own window stays.
    addon.WorldMap.beforeOpen = function()
        if frame:IsShown() then
            frame:Hide()
        end
    end
    frame:SetFrameStrata("DIALOG")
    Theme.solid(frame)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    local bounds = self.core.settings and self.core.settings.window
    local function dimension(key, minimum, maximum, default)
        local value = type(bounds) == "table" and bounds[key]
        return type(value) == "number" and value >= minimum and value <= maximum and value or default
    end
    -- Sizes saved without the restyled shell's marker (shell = 2) belong to
    -- the old layout: keep only the position.
    local sizes = Theme.sizes
    local current = type(bounds) == "table" and bounds.shell == 2
    local minimum, maximum = sizes.minimumWindow, sizes.maximumWindow
    self.preferredWidth = current and dimension("width", minimum[1], maximum[1], sizes.window[1])
        or sizes.window[1]
    self.preferredHeight = current and dimension("height", minimum[2], maximum[2], sizes.window[2])
        or sizes.window[2]
    self:applyWindowBounds()
    frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
    frame:RegisterEvent("UI_SCALE_CHANGED")
    frame:SetScript("OnEvent", function()
        self:applyWindowBounds()
        Theme.refreshLines()
    end)
    -- The UI scale is often applied after the window is built: size the
    -- one-pixel edges again whenever the window opens.
    frame:HookScript("OnShow", Theme.refreshLines)
    frame:SetPoint(
        "CENTER",
        UIParent,
        "CENTER",
        dimension("x", -8192, 8192, 0),
        dimension("y", -8192, 8192, 0)
    )
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    frame:SetBackdropColor(unpack(colors.window))
    -- A faint viper-scale pattern over the stone, tiled at its own size.
    local scales = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    scales:SetPoint("TOPLEFT", sizes.frame, -sizes.frame)
    scales:SetPoint("BOTTOMRIGHT", -sizes.frame, sizes.frame)
    scales:SetTexture(addon.Art.addonFile("Scales"), "REPEAT", "REPEAT")
    frame:HookScript("OnSizeChanged", function(_, width, height)
        scales:SetTexCoord(0, (width or 256) / 256, 0, (height or 256) / 256)
    end)
    -- Gold frame: an outer light line, a dark seam and the 2px frame.
    Theme.outline(frame, colors.frameOuter, 1, 0, "BORDER")
    Theme.outline(frame, colors.frameShadow, 1, 1, "BORDER")
    Theme.outline(frame, colors.frame, 2, 2, "BORDER")

    local titleBar = CreateFrame("Frame", nil, frame)
    titleBar:SetPoint("TOPLEFT", sizes.frame, -sizes.frame)
    titleBar:SetPoint("TOPRIGHT", -sizes.frame, -sizes.frame)
    titleBar:SetHeight(sizes.banner)
    self.titleBar = titleBar
    -- Each section has its own painted banner (see UI:refreshBannerArt),
    -- darkened on the left under the emblem and the title.
    local art = titleBar:CreateTexture(nil, "BACKGROUND")
    art:SetAllPoints()
    self.bannerArt = art
    local shade = titleBar:CreateTexture(nil, "BORDER")
    shade:SetAllPoints()
    Theme.gradient(shade, { 0.055, 0.078, 0.067, 0.94 }, { 0.055, 0.078, 0.067, 0.05 }, "HORIZONTAL")
    titleBar:SetScript("OnSizeChanged", function(_, width, height)
        addon.Art.cover(art, width, height, 8)
    end)
    Theme.line(titleBar, "BOTTOM", colors.frameShadow, 1, "ARTWORK")
    Theme.line(titleBar, "BOTTOM", colors.frame, 2, "ARTWORK", 1)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
    titleBar:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        self:saveBounds()
    end)
    -- Round emblem with a dark ring.
    local ring = Theme.icon(titleBar, "dot", sizes.emblem + 4, colors.frameShadow)
    ring:SetPoint("LEFT", 16, 0)
    local emblem = titleBar:CreateTexture(nil, "ARTWORK")
    emblem:SetSize(sizes.emblem, sizes.emblem)
    emblem:SetPoint("CENTER", ring, "CENTER")
    emblem:SetTexture("Interface\\AddOns\\Viperium\\Emblem.tga")
    if emblem.SetDrawLayer then
        emblem:SetDrawLayer("ARTWORK", 2)
    end
    local title = Theme.text(titleBar, "banner", colors.goldTitle)
    title:SetPoint("LEFT", emblem, "RIGHT", 16, 0)
    title:SetText(L.title)
    self.bannerTitle, self.bannerEmblem = title, emblem
    if title.SetShadowOffset then
        title:SetShadowColor(0, 0, 0, 1)
        title:SetShadowOffset(0, -2)
    end
    -- Subtitle: the guild crest, the guild name from the client and who is online.
    local crest = CreateFrame("Frame", nil, titleBar)
    crest:SetSize(14, 14)
    crest:SetPoint("TOPLEFT", emblem, "RIGHT", 17, -5)
    Theme.icon(crest, "crest", 14, colors.goldTitle):SetPoint("CENTER")
    local crestFill = Theme.icon(crest, "crest", 11, colors.badge)
    crestFill:SetPoint("CENTER", 0, 0)
    if crestFill.SetDrawLayer then
        crestFill:SetDrawLayer("ARTWORK", 1)
    end
    crest:Hide()
    self.bannerCrest = crest
    local online = Theme.text(titleBar, "body", colors.secondary)
    online:SetPoint("TOPLEFT", emblem, "RIGHT", 17, -4)
    self.bannerStatus = online
    local close = bannerButton(titleBar, "close", L.windowClose, function()
        frame:Hide()
    end)
    close:SetPoint("RIGHT", -20, 0)
    local settings = bannerButton(titleBar, "options", L.navigationSettings, function()
        self:navigate("options")
    end)
    settings:SetPoint("RIGHT", close, "LEFT", -16, 0)
    self.settingsButton = settings
    local notices = bannerButton(titleBar, "notifications", L.notifications, function()
        self:navigate("notifications")
    end)
    notices:SetPoint("RIGHT", settings, "LEFT", -16, 0)
    self.noticeButton = notices
    self.noticeBadge = Theme.badge(notices)
    self.noticeBadge:SetPoint("CENTER", notices, "TOPRIGHT", -3, -3)
    -- Scaglie counter: the leaf mark, the own balance and the caption.
    local scaglie = Theme.button(titleBar, "", 110, sizes.bannerButton, function()
        if addon.pageAvailable("treasury") and self.core.state == "authorized" then
            self:navigate("treasury")
        end
    end)
    scaglie.lip:Hide()
    scaglie.edge:Hide()
    Theme.gradient(scaglie.fill, Theme.hex("#141B18"), Theme.hex("#22301F"))
    scaglie.edges = Theme.outline(scaglie, colors.frameOuter)
    scaglie.mark = Theme.icon(scaglie, "treasury", 24, colors.goldTitle)
    scaglie.mark:SetPoint("LEFT", 8, 0)
    scaglie.value = Theme.text(scaglie, "button", colors.goldBright)
    Theme.font(scaglie.value, "panel")
    scaglie.value:SetPoint("TOPLEFT", 40, -5)
    scaglie.caption = Theme.text(scaglie, "label", colors.muted)
    scaglie.caption:SetPoint("BOTTOMLEFT", 40, 6)
    scaglie.caption:SetText(L.scaglie:upper())
    scaglie:SetPoint("RIGHT", notices, "LEFT", -16, 0)
    scaglie:Hide()
    self.scaglieBox = scaglie

    -- Diamond ornaments on the four corners of the gold frame.
    local ornaments = CreateFrame("Frame", nil, frame)
    ornaments:SetAllPoints()
    if ornaments.SetFrameLevel and frame.GetFrameLevel then
        ornaments:SetFrameLevel((frame:GetFrameLevel() or 0) + 40)
    end
    for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        local x = corner:find("LEFT") and 1 or -1
        local y = corner:find("TOP") and -1 or 1
        local shadow = Theme.icon(ornaments, "diamond", 24, colors.frameShadow)
        shadow:SetPoint("CENTER", frame, corner, x, y)
        local gem = Theme.icon(ornaments, "diamond", 20, colors.frameOuter)
        gem:SetPoint("CENTER", shadow, "CENTER")
        local core = Theme.icon(ornaments, "diamond", 10, colors.emerald)
        core:SetPoint("CENTER", shadow, "CENTER")
        if gem.SetDrawLayer then
            gem:SetDrawLayer("OVERLAY", 1)
            core:SetDrawLayer("OVERLAY", 2)
            shadow:SetDrawLayer("OVERLAY", 0)
        end
    end

    local headingTop = sizes.frame + sizes.banner + sizes.padTop
    local heading = Theme.text(frame, "page", colors.goldTitle)
    heading:SetPoint("TOPLEFT", sizes.contentLeft, -headingTop)
    heading:SetHeight(sizes.title)
    heading:SetJustifyV("MIDDLE")
    heading:SetWordWrap(false)
    self.heading = heading
    -- A muted line beside the title (the date on Home).
    local headingMeta = Theme.text(frame, "body", colors.muted)
    headingMeta:SetPoint("LEFT", heading, "RIGHT", 14, -1)
    headingMeta:SetWordWrap(false)
    self.headingMeta = headingMeta
    local rule = frame:CreateTexture(nil, "BORDER")
    rule:SetPoint("LEFT", headingMeta, "RIGHT", 14, 1)
    rule:SetPoint("RIGHT", frame, "TOPRIGHT", -sizes.padX, -(headingTop + sizes.title / 2))
    rule:SetHeight(1)
    Theme.gradient(rule, colors.frame, { colors.frame[1], colors.frame[2], colors.frame[3], 0 }, "HORIZONTAL")
    -- Home footer: last sync on the left, the version on the right.
    local footerSync = Theme.text(frame, "meta", Theme.hex("#9FAD9C"))
    footerSync:SetPoint("BOTTOMLEFT", sizes.contentLeft, sizes.padBottom + 2)
    local footerVersion = Theme.text(frame, "meta", Theme.hex("#9FAD9C"))
    footerVersion:SetPoint("BOTTOMRIGHT", -sizes.padX, sizes.padBottom + 2)
    footerVersion:SetJustifyH("RIGHT")
    self.footerSync, self.footerVersion = footerSync, footerVersion
    local anchor = CreateFrame("Frame", nil, frame)
    anchor:SetHeight(1)
    self.contentAnchor = anchor
    self:buildNavigation(frame)
    heading = anchor
    local summary = Theme.plate(frame)
    summary:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -14)
    summary:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -22, 65)
    local scroll = CreateFrame("ScrollFrame", nil, summary, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -10)
    scroll:SetPoint("BOTTOMRIGHT", -25, 10)
    local scrollBody = CreateFrame("Frame", nil, scroll)
    scrollBody:SetSize(1, 1)
    scroll:SetScrollChild(scrollBody)
    local body = Theme.label(scrollBody, "GameFontHighlight")
    body:SetPoint("TOPLEFT")
    body:SetPoint("TOPRIGHT")
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetWordWrap(true)
    body:SetSpacing(3)
    self.body, self.summary, self.summaryScroll = body, summary, scroll
    local function arrange(_, width)
        scrollBody:SetWidth(width)
        local extra = self.equipCheckButton and self.equipCheckButton:IsShown() and 34 or 0
        scrollBody:SetHeight(math.max(1, body:GetStringHeight() + 4 + extra))
    end
    self.arrangeSummary = arrange
    scroll:HookScript("OnSizeChanged", arrange)
    local equipCheck = Theme.button(frame, L.diagnosticsCollect, 180, 36, function()
        local core = self.core
        if
            not (
                addon.debugBuild == true
                and addon.LiveChecks
                and addon.DebugLog
                and type(addon.DebugLog.showReport) == "function"
            )
            or addon.releaseBlocked
            or self.page ~= "diagnostics"
            or not core:ready()
        then
            return
        end
        local version = addon.version
        if not addon.Profile.validText(version, 32) then
            version = L.diagnosticsUnknownVersion
        end

        local tree = addon.privateCollaudoTree
        if type(tree) ~= "string" or #tree ~= 40 or not tree:match("^[0-9a-f]+$") then
            tree = L.diagnosticsUnavailable
        end

        local lines = {
            L.diagnosticsExportTitle .. " | Viperium " .. version .. " | Tree: " .. tree,
        }
        addon.RewardEquipmentView.appendEquipmentChecks(core, lines)
        local profile = core.profiles:localProfile(core.character)
        local professions = profile and profile.professions
        local rows = professions and professions.values
        local removed = professions and professions.removed

        local function isRemoved(id)
            return type(removed) == "table" and removed[id] == true
        end

        local function professionStatus(id)
            if isRemoved(id) then
                return "UNLEARNED"
            end
            if type(rows) == "table" then
                for _, row in pairs(rows) do
                    if row.id == id then
                        return string.format(
                            "rank=%s maximum=%s",
                            tostring(row.rank or "UNKNOWN"),
                            tostring(row.maximum or "UNKNOWN")
                        )
                    end
                end
            end
            return "UNKNOWN"
        end

        lines[#lines + 1] = "PROF_SKILL 165 | " .. professionStatus(165)
        lines[#lines + 1] = "PROF_SKILL 393 | " .. professionStatus(393)

        local activities = core.activities
        local captures = activities
            and core.character ~= nil
            and (
                type(activities.professionCaptures) == "function" and activities:professionCaptures()
                or activities.professionOwner == core.character and activities.professionRecipes
            )
        local observed = not isRemoved(165) and type(captures) == "table" and type(captures[165]) == "table"

        lines[#lines + 1] = "PROF_RECIPES 165 | " .. (observed and "OBSERVED_TRACE" or "UNTESTED")

        local trace, observation = "not_captured", nil
        if observed then
            for _, recipe in ipairs(captures[165].recipes or {}) do
                if recipe.id == 1255081 then
                    trace, observation = "not_observed", recipe.requirementObservation
                    break
                end
            end
        end
        local counts = "list=unknown met=NA unmet=NA unknown=NA"
        if observation and observation.listKnown == true and type(observation.values) == "table" then
            local met, unmet, unknown = 0, 0, 0
            for _, requirement in ipairs(observation.values) do
                if requirement.met == true then
                    met = met + 1
                elseif requirement.met == false then
                    unmet = unmet + 1
                else
                    unknown = unknown + 1
                end
            end
            trace = "historical"
            counts = ("list=known met=%d unmet=%d unknown=%d"):format(met, unmet, unknown)
        end
        lines[#lines + 1] = "PROF-01 | trace=" .. trace .. " " .. counts .. " current=unverified"

        lines[#lines + 1] = addon.ProfileReader.dualSpecDiagnostic(core.platform)

        do
            local guild = core.guild
            local revision, cache = "unknown", "unknown"
            local limit = 32

            if type(guild) == "table" then
                local totals = guild.pointTotals

                if totals == nil then
                    cache = "absent"
                elseif type(totals) == "table" then
                    cache = "present"
                end

                local results = guild.competitionResults
                local ledger = guild.pointLedger
                local history = guild.pointRevisions

                if
                    type(results) == "table"
                    and type(ledger) == "table"
                    and (history == nil or type(history) == "table")
                then
                    local key, result
                    local seenPoints, recorded = false, false
                    local complete = true

                    for i = 1, limit + 1 do
                        key, result = next(results, key)

                        if key == nil then
                            break
                        end

                        if i > limit or type(result) ~= "table" then
                            complete = false
                            break
                        end

                        if result.hidden ~= true then
                            local entries = ledger[key]

                            if result.hidden ~= false or type(entries) ~= "table" or next(entries) == nil then
                                complete = false
                                break
                            end

                            seenPoints = true

                            local revisions = history and history[key]

                            if revisions ~= nil then
                                if type(revisions) ~= "table" then
                                    complete = false
                                    break
                                end

                                if next(revisions) ~= nil then
                                    local first = revisions[1]

                                    if
                                        type(first) ~= "table"
                                        or first.eventKey ~= key
                                        or first.revision ~= 2
                                    then
                                        complete = false
                                        break
                                    end

                                    recorded = true
                                end
                            end
                        end
                    end

                    if complete and seenPoints then
                        revision = recorded and "recorded" or "none_observed"
                    end
                end
            end

            lines[#lines + 1] = ("POINTS-01 | revision=%s cache=%s recalculation=unverified"):format(
                revision,
                cache
            )
        end

        local bg = core.bgAutoDiagnostic
        if type(bg) == "table" then
            local function hook(accepted)
                return accepted and "accepted" or "unavailable"
            end
            local function count(accepted, value)
                if not accepted then
                    return "NA"
                end
                return value == 255 and "255+" or tostring(value)
            end
            lines[#lines + 1] = string.format(
                "BG-AUTO-01 | capture=session complete_hook=%s complete_callbacks=%s "
                    .. "reward_hook=%s reward_callbacks=%s honor_callbacks=%s reward_unknown=%s attribution=unverified",
                hook(bg.completeHook),
                count(bg.completeHook, bg.complete),
                hook(bg.rewardHook),
                count(bg.rewardHook, bg.reward),
                count(bg.rewardHook, bg.honor),
                count(bg.rewardHook, bg.unknown)
            )
        else
            lines[#lines + 1] = "BG-AUTO-01 | capture=not_captured attribution=unverified"
        end

        if core.preload then
            local cache = addon.ReadCache
            lines[#lines + 1] = core.preload:diagnostic()
            lines[#lines + 1] = ("read cache | items=%d hits=%d stored=%d names=%d"):format(
                cache.itemCount(core),
                cache.stats.itemHits,
                cache.stats.itemStores,
                cache.stats.nameHits
            )
        end
        if core.platform and type(core.platform.read) == "function" and addon.UpgradeReader then
            local ok, line = pcall(addon.UpgradeReader.defenseReadout, core.platform)
            if ok and line then
                lines[#lines + 1] = line
            end
        end
        lines[#lines + 1] = "Equipaggiamento · Per me"
        if self.upgrades then
            self.upgrades:appendPersonalDiagnostic(lines, profile)
        else
            lines[#lines + 1] = "snapshot=not_captured"
            addon.UpgradeSuggestions.appendPilotDiagnostic(lines)
        end
        if addon.RewardRecipeMaterialsView and addon.RewardRecipeMaterialsView.farmingDiagnostic then
            lines[#lines + 1] =
                addon.RewardRecipeMaterialsView.farmingDiagnostic(core, profile, self.rewardRecipeMaterials)
        end
        addon.LiveChecks.appendLocalSummary(lines, _G.ViperiumTestReport)
        -- Forever probe (3.2.1): every fact the code still assumes, last.
        if addon.ForeverProbe then
            local probe = {}
            if not pcall(addon.ForeverProbe.append, core, probe) then
                probe = { "PROBE header | error" }
            end
            for _, line in ipairs(probe) do
                lines[#lines + 1] = line
            end
        end
        addon.DebugLog.showReport(table.concat(lines, "\n"), L.liveChecksCopy)
    end)
    equipCheck:SetPoint("BOTTOMLEFT", sizes.contentLeft, 18)
    Theme.styleButton(equipCheck, "secondary")
    equipCheck.label:ClearAllPoints()
    equipCheck.label:SetPoint("TOPLEFT", 5, 0)
    equipCheck.label:SetPoint("BOTTOMRIGHT", -5, 0)
    equipCheck.label:SetJustifyH("CENTER")
    equipCheck:SetEnabled(false)
    equipCheck:Hide()
    self.equipCheckButton = equipCheck
    -- The loading board covers everything under the banner (rail, title and
    -- page), like the mockup's "Caricamento", and takes the clicks.
    self.loading = addon.LoadingView.screen(frame, function()
        -- "Entra subito": the page now, with what is ready; the preload
        -- goes on in the background.
        self:leavePreloadScreen()
        self:refresh()
    end)
    local loadingPane = self.loading.pane
    loadingPane:SetPoint("TOPLEFT", frame, "TOPLEFT", sizes.frame, -(sizes.frame + sizes.banner))
    loadingPane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -sizes.frame, sizes.frame)
    loadingPane:SetFrameLevel(frame:GetFrameLevel() + 40)
    loadingPane:EnableMouse(true)
    Theme.rectangle(loadingPane, colors.window, "BACKGROUND"):SetAllPoints()
    local glow = loadingPane:CreateTexture(nil, "BORDER")
    glow:SetAllPoints()
    Theme.gradient(glow, Theme.hex("#0A0F0D", 0.6), Theme.hex("#2B5642", 0.35), "VERTICAL")
    self.members = makePage(self, "members")

    local action = Theme.primaryButton(frame, L.liveChecksStart, 207, function()
        local status
        if self.page == "diagnostics" and addon.LiveChecks then
            status = addon.LiveChecks.open(self.core, nil, nil, nil, true)
        elseif self.page == "administration" then
            status = self.core.policy:defaultRanks()
        end
        if status then
            printLine(L[status])
        end
        self:refresh()
    end)
    action:SetPoint("BOTTOMLEFT", sizes.contentLeft, 18)
    self.action = action
    local discovery = button(frame, L.discover, 152, function()
        printLine(L[self.core:discover()])
        self:refresh()
    end)
    discovery:SetPoint("BOTTOMLEFT", action, "BOTTOMRIGHT", 8, 0)
    discovery:SetHeight(34)
    Theme.styleButton(discovery, "secondary")
    self.discovery = discovery
    local adminStatus = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    adminStatus:SetPoint("BOTTOMRIGHT", -28, 27)
    adminStatus:SetText(L.adminCheckingRoster)
    self.adminStatus = adminStatus
    local resize = CreateFrame("Button", nil, frame)
    self.resizeHandle = resize
    resize:SetSize(16, 16)
    resize:SetPoint("BOTTOMRIGHT", -5, 5)
    resize:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resize:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resize:RegisterForDrag("LeftButton")
    resize:SetScript("OnDragStart", function()
        self.dragWidth, self.dragHeight = frame:GetWidth(), frame:GetHeight()
        frame:StartSizing("BOTTOMRIGHT")
    end)
    resize:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        self:applyWindowBounds(true)
        if self.dragWidth and frame:GetWidth() ~= self.dragWidth then
            self.preferredWidth = math.max(sizes.minimumWindow[1], frame:GetWidth())
        end
        if self.dragHeight and frame:GetHeight() ~= self.dragHeight then
            self.preferredHeight = math.max(sizes.minimumWindow[2], frame:GetHeight())
        end
        self.dragWidth, self.dragHeight = nil, nil
        self:saveBounds()
    end)
    tooltip(resize, L.resize)
    self:applyRail()
end

-- The windows that live outside the main one: the group search, its
-- proposals and the race.
function UI:refreshFloating()
    if addon.GroupHud then
        self.groupHud = self.groupHud or addon.GroupHud.new(self)
        self.groupHud:tick()
        if self.groupAlert then
            self.groupAlert:tick()
        end
    end
    -- The access may be confirmed only after entering the dungeon.
    if self.dungeonWalk and self.dungeonWalk.pending and self.core:ready() then
        self.dungeonWalk:look()
    elseif self.dungeonWalk then
        self.dungeonWalk:pass()
    end
    self:refreshRace()
end

-- The race window and the balance on the minimap button live outside the
-- main window, so they follow the ticker on every page.
function UI:refreshRace()
    if not addon.RaceHud then
        return
    end
    self.raceHud = self.raceHud or addon.RaceHud.new(self)
    self.raceHud:tick()
    local core = self.core
    local now = core.platform:time()
    if self.minimapBalance and now and now >= (self.minimapBalanceAt or 0) then
        self.minimapBalanceAt = now + 5
        local standing = core:ready() and self:scaglieStanding()
        local balance = standing and standing.balance or 0
        self.minimapBalance:SetShown(balance > 0)
        Theme.setText(self.minimapBalance, balance > 0 and addon.ScaglieUI.amount(balance) or "")
    end
end

-- `quiet` marks the periodic refresh: nobody has just clicked, so the
-- professions may take a few frames.
function UI:refresh(guidamiInputsChanged, quiet)
    local core = self.core
    local professions = self.rewardRecipeMaterials
    local inProfessions = self.frame and self.frame:IsShown() and self.page == "rewardRecipeMaterials"
    if professions then
        professions.quiet = quiet and core.slices ~= nil or nil
    end
    if guidamiInputsChanged and not inProfessions and professions and professions.guidamiStarted then
        if not professions.guided then
            professions.guidamiInputsPending = true
        elseif professions.quiet then
            professions.guidamiDue = true
        else
            professions:refresh()
            self:refreshGuidamiObjective(professions)
        end
    end
    if professions and professions.guidamiDue and quiet then
        if inProfessions or not professions.guided then
            professions.guidamiDue = nil
        elseif not professions:settling() then
            professions.guidamiDue = nil
            professions:refreshSoon(function()
                self:refreshGuidamiObjective(professions)
            end)
        end
    end
    for _, card in ipairs(self.toasts or {}) do
        local notice = card:IsShown() and card.notice
        if notice and (not core:ready() or not core.identity or notice.guild ~= core.identity.key) then
            card:Hide()
        end
    end
    self:refreshFloating()
    if not self.frame or not self.frame:IsShown() then
        return
    end
    local adminVisible, authority = self.admin:refreshAccess()
    if self.page == "rewardExperience" then
        local platform = core.platform
        local level = platform:read(platform.api.UnitLevel, "player")
        local questLink = self.rewardExperience and self.rewardExperience.questLink
        if addon.isInteger(level, 60, 65535) and not questLink then
            self.page = "overview"
        end
    end
    if
        (
            self.page == "rewardAccess"
            or self.page == "rewardExperience"
            or self.page == "rewardRecipeMaterials"
            or self.page == "reputations"
            or self.page == "collection"
        ) and not core:ready()
    then
        self.page = "overview"
    end
    local memberAccess = core.state == "authorized"
    if not memberAccess then
        self.members:clearSelection()
    end
    self:refreshNavigation(memberAccess, adminVisible, authority)
    local previousView = self.activeView
    -- The loading screen covers the page while the login preload runs; the
    -- page is built once it ends.
    local preloading = self:preloadScreen()
    local view
    if preloading then
        self:hideActiveView()
    else
        view = self:refreshPage()
        self:prepareReputations()
    end
    if
        previousView ~= view
        or inProfessions and self.guidamiObjective and self.guidamiObjective:IsShown()
    then
        self:refreshGuidamiObjective(self.rewardRecipeMaterials)
    end
    local waiting = preloading
        or self.page == "overview"
            and not core:ready()
            and (core.reason == "checking" or core.state == "authorized" and not core.roster)
    self.loading:set(
        waiting and L.loadingGuild or nil,
        waiting and (preloading and core.preload:screenSteps() or self:loadingSteps()) or nil,
        waiting and self:guildTitle() or nil
    )
    if self.loading.setProgress then
        if preloading then
            self.loading:setProgress(core.preload:progress())
        else
            self.loading:setProgress()
        end
    end
    if self.loading.enter then
        self.loading.enter:SetShown(preloading)
    end
    self.body:SetShown(not view and not waiting)
    self.summary:SetShown(not view and not waiting)
    local lines, label
    -- Diagnostics and Administration keep the page action under their view.
    if not preloading and (not view or self.page == "diagnostics" or self.page == "administration") then
        lines, label = self:pageText(authority)
    end
    local content = lines and table.concat(lines, "\n") or ""
    if self.body:GetText() ~= content then
        self.body:SetText(content)
        self.arrangeSummary(nil, self.summaryScroll:GetWidth() or 1)
    end
    local adminWaiting = self.page == "administration" and authority == nil
    self.adminStatus:SetShown(adminWaiting)
    self.action:SetEnabled(not adminWaiting)
    self.discovery:SetShown(self.page == "diagnostics" and core.sync ~= nil and core:ready())
    local supported = addon.debugBuild == true
        and addon.LiveChecks
        and addon.DebugLog
        and type(addon.DebugLog.showReport) == "function"
    local showEquip = supported and self.page == "diagnostics" and core:ready() or false
    self.action:SetShown(label ~= nil and not showEquip)
    self.equipCheckButton:SetEnabled(showEquip)
    if self.equipCheckButton:IsShown() ~= showEquip then
        self.equipCheckButton:SetShown(showEquip)
        self.arrangeSummary(nil, self.summaryScroll:GetWidth() or 1)
    end
    if label then
        Theme.setText(self.action, label)
    end
    self:layoutPageActions(view)
    self:refreshChrome(view)
end

-- Page actions: in the Amministrazione banner, or one row under the page
-- (Diagnostica), each button as wide as its caption.
function UI:layoutPageActions(view)
    if not self.headingMeta then
        return -- the shell is not built
    end
    local sizes = Theme.sizes
    local controls = { self.action, self.discovery, self.equipCheckButton }
    for _, control in ipairs(controls) do
        control:ClearAllPoints()
    end
    self.adminStatus:ClearAllPoints()
    local banner = self.page == "administration" and view and view.banner
    local shown = {}
    for _, control in ipairs(controls) do
        if control:IsShown() and not (banner and control == self.action) then
            shown[#shown + 1] = control
        else
            control:SetPoint("BOTTOMLEFT", sizes.contentLeft, 18)
        end
    end
    if banner then
        self.action:ClearAllPoints()
        self.action:SetHeight(30)
        self.action:SetWidth(math.ceil(Theme.textWidth(self.action.label, 8)) + 32)
        self.action:SetPoint("RIGHT", banner, "RIGHT", -10, 0)
        self.adminStatus:SetPoint("RIGHT", banner, "RIGHT", -14, 0)
        local reserve = self.action:IsShown() and self.action:GetWidth() + 24
            or self.adminStatus:IsShown() and Theme.textWidth(self.adminStatus, 7) + 28
            or 12
        view.bannerText:SetPoint("RIGHT", banner, "RIGHT", -reserve, 0)
        return
    end
    self.action:SetHeight(34)
    self.adminStatus:SetPoint("BOTTOMRIGHT", -28, 27)
    local available = (self.frame:GetWidth() or 0) - sizes.contentLeft - sizes.padX - 20
    local total = 8 * math.max(0, #shown - 1)
    for _, control in ipairs(shown) do
        total = total + math.ceil(Theme.textWidth(control.label, 8)) + 36
    end
    local pad = total > available and 20 or 36
    local x = sizes.contentLeft
    for _, control in ipairs(shown) do
        local width = math.ceil(Theme.textWidth(control.label, 8)) + pad
        control:SetWidth(width)
        control:SetPoint("BOTTOMLEFT", sizes.contentLeft + (x - sizes.contentLeft), 18)
        x = x + width + 8
    end
end

-- Home heading date and footer, and the global component styles on the
-- controls shown since the last pass (at most once a second).
function UI:refreshChrome(view)
    if not self.headingMeta then
        return -- the shell is not built
    end
    local core = self.core
    local at = core.platform:serverTime()
    local home = self.page == "overview" and view ~= nil and view == self.dashboard
    local meta = ""
    if home and at then
        local Date = addon.CalendarDate
        local _, month, day, _, _, weekday = Date.parts(Date.toRome(at))
        meta = L.dashboardDate:format(L.dashboardWeekdays[weekday], day, L.calendarMonths[month]:lower())
    end
    Theme.setText(self.headingMeta, meta)
    if home then
        Theme.setText(self.heading, L.dashboardTodayTitle)
    end
    local heardAt = home and core.sync and core.sync.heardAt
    local clock = core.platform:time()
    local synced = ""
    if type(heardAt) == "number" and type(clock) == "number" then
        local minutes = math.max(0, math.floor((clock - heardAt) / 60))
        synced = minutes < 1 and L.shellSyncedNow
            or minutes == 1 and L.shellSyncedMinute
            or minutes < 60 and L.shellSyncedMinutes:format(minutes)
            or L.shellSyncedHours:format(math.floor(minutes / 60))
    end
    Theme.setText(self.footerSync, synced)
    self.footerSync:SetShown(home)
    local version = type(addon.version) == "string" and addon.version or nil
    Theme.setText(self.footerVersion, home and version and L.shellVersion:format(version) or "")
    self.footerVersion:SetShown(home)
    local now = at or 0
    if self.skinnedPage ~= self.page or now >= (self.skinnedAt or 0) then
        self.skinnedPage, self.skinnedAt = self.page, now + 1
        Theme.skinTree(self.frame)
    end
end

-- Whether the loading screen covers the page: only while the login preload
-- runs, until it ends (its step timeouts and active-time cap bound it; no
-- separate screen cap since 3.2.4), and never again in the session once it
-- has ended. A window opened after the preload never shows it.
function UI:preloadScreen()
    local preload = self.core.preload
    if self.preloadScreenOver or not preload then
        return false
    end
    if not preload:running() then
        self.preloadScreenOver = preload.started ~= nil
        return false
    end
    return true
end

-- Ends the loading screen at once: a deep link (a notice, a comparison) or
-- "Entra subito" needs the page now. The preload goes on in the background.
function UI:leavePreloadScreen()
    if self.core.preload and self.core.preload:running() then
        self.preloadScreenOver = true
    end
end

function UI:hideActiveView()
    local view = self.activeView
    if view then
        view.pane:Hide()
        if view == self.dashboard then
            self.dashboard.order = nil
        end
        self.activeView = nil
    end
end

-- Checklist of the loading screen: what the client has confirmed so far.
function UI:loadingSteps()
    local core = self.core
    local member = core.reason ~= "checking"
    local authorized = core.state == "authorized"
    local function state(done, current)
        return done and "done" or current and "active" or "todo"
    end
    return {
        { label = L.loadingStepGuild, state = state(member, not member) },
        { label = L.loadingStepAccess, state = state(authorized, member and not authorized) },
        { label = L.loadingStepRoster, state = state(core.roster ~= nil, authorized and not core.roster) },
        { label = L.loadingStepData, state = "todo" },
    }
end

-- The guild name as the client reports it; the addon never stores it.
function UI:guildTitle()
    local platform = self.core.platform
    local name = platform:read(platform.api.GetGuildInfo, "player")
    return type(name) == "string" and name ~= "" and addon.Widgets.display(name) or L.title
end

-- Builds a page view and contains a failure: the frames the attempt created
-- are hidden so they cannot cover other pages, and the error still reaches the
-- client's error handler for the report.
local function makePageSafely(ui, name)
    local frame = ui.frame
    local before = {}
    if frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do
            before[child] = true
        end
    end
    local ok, view = pcall(makePage, ui, name)
    if ok and view then
        return true, view
    end
    if frame.GetChildren then
        for _, child in ipairs({ frame:GetChildren() }) do
            if not before[child] then
                child:Hide()
            end
        end
    end
    if not ok then
        local handler = type(_G.geterrorhandler) == "function" and _G.geterrorhandler()
        if handler then
            handler(view)
        end
    end
    return ok, nil
end

function UI:refreshPage()
    if not addon.pageAvailable(self.page) or self.brokenPages and self.brokenPages[self.page] then
        self.page = "overview"
    end
    local page = self.page
    if self.windowPage ~= page then
        self:applyWindowBounds()
    end
    local name = page == "overview" and self.core:ready() and "dashboard" or page
    local view
    if pageViews[name] then
        view = self[name]
        if not view then
            local made
            made, view = makePageSafely(self, name)
            if not made then
                -- A page that failed to build stays closed for this session:
                -- rebuilding it on every refresh would stack half-made panes.
                self.brokenPages = self.brokenPages or {}
                self.brokenPages[name] = true
                self.page = "overview"
                return self:refreshPage()
            end
        end
        self[name] = view
    end
    if self.styledPage ~= page then
        self.styledPage = page
        self.summaryScroll:SetVerticalScroll(0)
    end
    local changedView = self.activeView ~= view
    if changedView then
        if self.activeView then
            self.activeView.pane:Hide()
            if self.activeView == self.dashboard then
                self.dashboard.order = nil
            end
        end
        self.activeView = view
        self.body:SetShown(view == nil)
        if view then
            view.pane:Show()
        end
    end
    if name == "rewardAccess" or name == "rewardExperience" or name == "rewardRecipeMaterials" then
        view:refresh(changedView)
    elseif view then
        view:refresh()
    end
    if view and view.failed then
        -- Its parts are made after the page itself: closed like one that failed.
        self.brokenPages = self.brokenPages or {}
        self.brokenPages[name] = true
        self.page = "overview"
        return self:refreshPage()
    end
    if addon.LiveChecks and self.core:ready() then
        local report = self.core.platform.api.ViperiumTestReport
        local width = self.frame:GetWidth()
        if
            report
            and width
            and (self.testReport ~= report or self.testPage ~= page or self.testWide ~= (width >= 940))
        then
            addon.LiveChecks.observePage(report, page, width, self.core.platform:serverTime())
            self.testReport, self.testPage, self.testWide = report, page, width >= 940
        end
    end
    return view
end

-- Reputazioni is made in the background while another page is open, so it
-- opens already drawn. Never in combat.
function UI:prepareReputations()
    local core, name = self.core, "reputations"
    local preload = core.preload
    if self[name] or not core.slices or not preload or not core:ready() or not addon.pageAvailable(name) then
        return
    end
    if self.brokenPages and self.brokenPages[name] or preload:inCombat() then
        return
    end
    local made, view = makePageSafely(self, name)
    if made and view then
        self[name] = view
        view:prepare()
    else
        self.brokenPages = self.brokenPages or {}
        self.brokenPages[name] = true
    end
end

function UI:pageText(authority)
    local core = self.core
    if self.page == "administration" then
        return self.admin:content(authority)
    end
    local diagnostics = self.page == "diagnostics"
    local lines = diagnostics and core:report() or { L.status:format(L[core.reason]) }
    local role = core.policy:role()
    if role then
        lines[#lines + 1] = L.currentRole:format(L.rankNames[role])
    end
    if diagnostics and addon.LiveChecks then
        local report = _G.ViperiumTestReport
        if report then
            lines[#lines + 1] = addon.LiveChecks.status(report, core, core.platform:serverTime())
        end
        return lines, report and L.liveChecksExport or L.liveChecksStart
    elseif not diagnostics and core.reason == "needsHash" then
        lines[#lines + 1] = L.configHelp
    end
    return lines
end

function UI:navigate(page, card, target)
    if not addon.pageAvailable(page) then
        return
    end
    if card or target then
        self:leavePreloadScreen()
    end
    if page == "rewardEquipment" then
        page, card, target = "upgrades", "personal", nil
    end
    -- Recommendations open on their page: expeditions in Dungeon & Raid, quests
    -- and zones in Esperienza (also at the level cap for a quest link).
    if page == "activities" or page == "rewardExperience" then
        if card == "exactRecommendation" then
            if
                not self.core:ready()
                or not self.core.activities:currentRecommendation(target.snapshot, target.source)
            then
                return
            end
            local view = self[page] or makePage(self, page)
            if not view:selectExactRecommendation(target.source) then
                return
            end
            self[page] = view
            target = nil
        elseif self[page] then
            self[page].exactRecommendation = nil
        end
    end
    if page == "rewardExperience" and card ~= "exactRecommendation" then
        local view = self.rewardExperience
        if type(target) == "table" and target.kind == "quest" and self.core:ready() then
            view = view or makePage(self, page)
            self.rewardExperience, view.questLink = view, true
        elseif view then
            view.questLink = nil
        end
    end
    if page == "rewardAccess" and (target == "onyxia" or target == "dalaran") and self.core:ready() then
        local view = self.rewardAccess or makePage(self, "rewardAccess")
        self.rewardAccess = view
        if view.target ~= target then
            view.target, view.fresh = target, nil
        end
    end
    if
        page == "upgrades"
        and not target
        and self.upgrades
        and (self.upgrades.screen ~= "personal" or card)
    then
        self.upgrades:load("personal", true)
    end
    -- The artisan profile has its own button: Ordini and the rail lead back
    -- to the orders.
    if page == "crafting" and self.crafting and self.crafting.screen == "registration" then
        self.crafting:leaveProfile()
    end
    self.page = page
    self:refresh()
    if page == "groups" and self.page == page then
        self.core.groups:touch()
    end
    if (not card and not target) or self.page ~= page then
        return
    end
    if (page == "activities" or page == "rewardExperience") and target then
        self[page]:showRecommendation(target)
    elseif page == "rewardRecipeMaterials" and target then
        self.rewardRecipeMaterials:showSkill(target.id)
    elseif (page == "dungeonLoot" or page == "dungeonGuide") and target then
        self[page]:open(target.key, target.group)
    elseif page == "classGuide" and target then
        self.classGuide:openQuest(target)
    elseif page == "collection" and target then
        self.collection:showRecommendation(target)
    elseif page == "reputations" and target then
        if type(target) == "table" then
            self.reputations:selectReward(target.faction, target.reward)
        else
            self.reputations:select(target)
        end
    elseif page == "worldEvents" and target then
        self.worldEvents:open(target)
    elseif page == "calendar" and target then
        self.calendar:openEvent(target)
    elseif page == "competitions" and target then
        self.competitions:open(target)
    elseif page == "groups" and target then
        self.groups:select(target)
    elseif page == "crafting" then
        self.crafting.filter = card == "personal" and "mine" or "forMe"
        self.crafting:show("board")
        -- An order chosen on Home opens on its detail.
        if type(target) == "table" and target.owner and target.id then
            self.crafting:previewOrder(target)
        end
    elseif page == "groups" then
        self.groups.kind = card == "help" and "help" or nil
        self.groups:open()
    elseif page == "upgrades" and target then
        self.upgrades:compare(
            target.result and target.result.item.link or target.id,
            nil,
            nil,
            target.source,
            nil,
            target.result
        )
    end
end

function UI:openNotice(notice)
    self:leavePreloadScreen()
    local page = addon.Notifications.page(notice.key, notice.page)
    if not page or not addon.pageAvailable(page) or not self.tabs[page] then
        return
    end
    self:navigate(page)
    if self.page == "upgrades" and page == "upgrades" and self.upgrades then
        if notice.key == "noticeCraftOpportunity" then
            self.upgrades:load("crafts")
            return
        elseif notice.key == "noticeRecipeUpgrade" then
            local input = notice.entity
            local id, variant = addon.Order.item(input)
            local service = self.core.upgrades
            if id and variant and self.core:verified() and addon.Notifications.visible(self.core, notice) then
                local result = service:compare(input)
                local link = result and result.item and result.item.link
                local observedID, observedVariant = addon.Order.item(link)
                if
                    observedID == id
                    and observedVariant
                    and observedVariant == variant
                    and service:currentPersonalResult(result)
                then
                    self.upgrades:compare(link, nil, nil, nil, nil, result)
                    return
                end
            end
            self.upgrades:load("offers")
            return
        end
    end
    if self.page ~= page or not notice.entity then
        return
    end
    if page == "calendar" then
        self.calendar:openEvent(notice.entity)
    elseif page == "crafting" then
        local owner, id = notice.entity:match("^([^/]+)/([^/]+)$")
        local row = owner and self.core.crafting:get(owner, id)
        if row then
            self.crafting:selectOrder(row)
        end
    elseif page == "groups" then
        self.groups:select(notice.entity)
    elseif page == "recipeExchange" and notice.key == "noticeRecipeWanted" then
        local at = self.core.platform:serverTime()
        local row, owner, copy = addon.RecipeDemand.wish(self.core.recipes, notice.entity, at)
        if row then
            self.recipeExchange:open(copy.item, owner, row)
        end
    elseif page == "competitions" then
        if notice.key == "noticeCompetitionResult" then
            self.competitions:show("history")
        else
            self.competitions:open(notice.entity)
        end
    elseif page == "tournaments" then
        local record = self.core.competitions.tournaments:get(notice.entity)
        if record then
            self.tournaments:select(record)
        end
    elseif page == "announcements" then
        local at = self.core.platform:serverTime()
        local row = at and self.core.announcements:get(notice.entity, at)
        if row then
            self.announcements:select(row)
        end
    end
end

function UI:openComparison(guid)
    self:leavePreloadScreen()
    if not addon.pageAvailable("upgrades") then
        return
    end
    self.page = "upgrades"
    self:refresh()
    if self.page == "upgrades" then
        local member = guid and self.core.roster and self.core.roster.members[guid]
        local recipient = member and guid ~= self.core.character and { guid = guid, member = member.target }
            or nil
        self.upgrades:compare("", nil, recipient)
    end
end

function UI:openUpgrade(row)
    self:leavePreloadScreen()
    if not addon.pageAvailable("upgrades") then
        return
    end
    self.page = "upgrades"
    self:refresh()
    if self.page == "upgrades" then
        self.upgrades:compare(tostring(row.item), row)
    end
end

function UI:show()
    if self.core.release.blocked then
        return
    end
    if not self.frame then
        self:build()
    end
    self.frame:Show()
    if self.dashboard then
        self.dashboard.order = nil
    end
    self:refresh()
end

function UI:releaseNotices()
    local core = self.core
    local release = core.release
    if not core:ready() then
        return
    end
    local latest = release.latest
    if latest and latest.code > release.current.code and self.reportedRelease ~= latest.text then
        self.reportedRelease = latest.text
        printLine(L.releaseUpdate:format(latest.text, release.current.text))
    end
    if not self.checkedReleaseNotes and release.mode == "P" then
        self.checkedReleaseNotes = true
        local settings = core.settings
        local previous = addon.Release.parse(settings.lastOperationalVersion)
        if not previous or previous.code < release.current.code then
            if settings.hideReleaseNotes ~= true then
                self.releaseNotes = release:notesSince(previous and previous.text)
            end
            -- The window never opens on its own: the notes wait for the
            -- player to open it, in a later session if need be.
            self.releaseNotesPending = self.releaseNotes ~= nil
            if not self.releaseNotesPending then
                settings.lastOperationalVersion = release.current.text
            end
        end
    end
end

-- The player has been shown the notes of the update.
function UI:releaseNotesSeen()
    if self.releaseNotesPending then
        self.releaseNotesPending = nil
        self.core.settings.lastOperationalVersion = self.core.release.current.text
    end
end

function UI:suspendRelease(required)
    self:hideNotices()
    for _, frame in pairs({
        self.frame,
        self.minimap,
        self.guidamiMinimap,
        self.guidamiObjective,
        self.guidamiWorldMap,
        self.mailOrder,
        self.gatheringMap and self.gatheringMap.frame,
        self.linkWindow and self.linkWindow.frame,
        self.pointer and self.pointer.card,
        self.dungeonWalk and self.dungeonWalk.card,
        self.groupHud and self.groupHud.card,
        self.groupHud and self.groupHud.minimap,
        self.raceHud and self.raceHud.card,
        self.raceHud and self.raceHud.flight,
        self.raceHud and self.raceHud.overtaking,
        addon.DebugLog and addon.DebugLog.window,
    }) do
        frame:Hide()
    end
    printLine(L.releaseBlocked:format(self.core.release.current.text, required))
end

-- The administrator lowered the minimum again: the client starts afresh.
function UI.releaseRestored()
    printLine(L.releaseRestored)
end

function UI:toggle()
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
        self:refreshGuidamiObjective(self.rewardRecipeMaterials)
    else
        -- The first opening after an update is Home, with its notes on top.
        local news = self.releaseNotesPending and self.core.settings.hideReleaseNotes ~= true
        if news then
            self.page = "overview"
        end
        self:show()
        if news and self.frame and self.frame:IsShown() then
            addon.ReleaseView.showUpdate(self.frame, self.core.release, self.releaseNotes)
            self:releaseNotesSeen()
        end
    end
end

function UI:notify(key, subject, points, entry, importance)
    local core, Notice = self.core, addon.Notifications
    if not addon.pageAvailable(Notice.page(key)) then
        return
    end
    local guild = core.identity and core.identity.key
    if not core:verified() then
        return
    end
    -- The race window already tells its points as they arrive.
    if key == "noticeCompetitionPoints" and self.raceHud and self.raceHud:tells(subject) then
        return
    end
    local presentation = Notice.presentation(core.settings, key)
    if presentation ~= "popup" and presentation ~= "toast" then
        return
    end
    local notice = {
        key = key,
        subject = subject,
        guild = guild,
        points = points,
        entry = entry,
        importance = importance,
    }
    if core.platform:inCombat() or not self:showNotice(notice) then
        local pending = self.pendingNotices or {}
        self.pendingNotices = pending
        if #pending >= 5 then
            table.remove(pending, 1)
        end
        pending[#pending + 1] = notice
    end
end

--- Shows a notice now. Returns false when it has to wait for room.
function UI:showNotice(notice)
    local core, Notice, Card = self.core, addon.Notifications, addon.NoticeCard
    local key, entry, points = notice.key, notice.entry, notice.points
    local alert = self.groupAlert
    local card, updates = self:noticeSlot(notice)
    if not card then
        return false
    end
    if addon.GroupAlert and addon.GroupAlert.handles(key) then
        if alert and alert:shown() then
            return false
        end
        alert = alert or addon.GroupAlert.new(self)
        self.groupAlert = alert
        if alert:show(key, entry) then
            if key == "noticeGroupInterest" then
                addon.GroupParts.sound(core, "interest")
            elseif addon.GroupParts.soundsOn(core.settings) then
                Card.sound(core)
            end
            return true
        end
    end
    if updates and key == "noticeCompetitionPoints" then
        points = points + card.notice.points
        notice.points = points
    end
    local prefs = core.settings and Notice.preferences(core.settings) or {}
    local high = Notice.tier(key) == "high"
    local pinned = Notice.persistent[key] == true and prefs.eventPersistent ~= false
    local kicker, title, detail = Notice.parts(key, notice.subject, points, notice.importance)
    local facts = Card.facts(core, entry)
    if facts.detail then
        -- Without a name of its own the subject comes first, then what to do.
        if not detail then
            detail = facts.detail
        elseif notice.subject then
            detail = detail .. "\n" .. facts.detail
        else
            detail = facts.detail .. "\n" .. detail
        end
    end
    card.notice, card.pinned = notice, pinned
    card:present({
        kicker = kicker,
        title = title,
        detail = detail,
        accent = high and colors.goldTitle or colors.mint,
        icon = Notice.icon(key, entry and entry.page),
        itemIcon = facts.itemIcon,
        picture = facts.picture,
        hint = self:noticeTarget(entry) and L.noticeOpen or nil,
        seconds = not pinned and Notice.duration(core.settings) or nil,
    })
    if not updates then
        Card.sound(core)
    end
    return true
end

-- Notices on screen together, the group search included.
local MAX_NOTICES = 3

--- The card for a notice: the one that already tells the same thing, which is
--- then brought up to date (second result), or a free one; nil without room.
function UI:noticeSlot(notice)
    local entity = notice.entry and notice.entry.entity
    local free
    local shown = self.groupAlert and self.groupAlert:shown() and 1 or 0
    for _, card in ipairs(self.toasts) do
        local other = card:IsShown() and card.notice
        if card:IsShown() then
            shown = shown + 1
        else
            free = free or card
        end
        if other and other.key == notice.key then
            local counted = notice.key == "noticeCompetitionPoints"
            if
                counted and other.subject == notice.subject
                or not counted and entity and other.entry and other.entry.entity == entity
            then
                return card, true
            end
        end
    end
    if shown >= MAX_NOTICES then
        return nil
    end
    return free or self:newNoticeCard(), false
end

function UI:newNoticeCard()
    local card
    card = addon.NoticeCard.new(self.core, function()
        self:closeNotice(card)
    end, function()
        local entry = card.notice and card.notice.entry
        if self:noticeTarget(entry) then
            self:closeNotice(card)
            entry.read = true
            self:show()
            self:openNotice(entry)
        end
    end)
    self.toasts[#self.toasts + 1] = card
    return card
end

--- The page a notice opens with a click, or nil.
function UI.noticeTarget(_, entry)
    local page = entry and addon.Notifications.page(entry.key, entry.page)
    return page and addon.pageAvailable(page) and page or nil
end

--- Closes a notice and lets the next waiting one through.
function UI:closeNotice(card)
    card:Hide()
    card.notice, card.pinned = nil, nil
    self:combatEnded()
end

--- Hides every notice on screen, the group search included.
function UI:hideNotices()
    for _, card in ipairs(self.toasts) do
        card:Hide()
        card.notice, card.pinned = nil, nil
    end
    if self.groupAlert and self.groupAlert.card then
        self.groupAlert.card:Hide()
    end
end

function UI:noticesShown()
    for _, card in ipairs(self.toasts) do
        if card:IsShown() then
            return true
        end
    end
    return self.groupAlert ~= nil and self.groupAlert:shown()
end

--- A sample notice for the options: it shows the place, the size and the
--- sound just chosen, and can be dragged.
function UI:previewNotice()
    local sample
    for _, card in ipairs(self.toasts) do
        sample = card:IsShown() and card.sample and card or sample
    end
    addon.NoticeCard.arrange()
    sample = sample or self:noticeSlot({ key = "sample" })
    if not sample then
        return
    end
    sample.notice = nil
    sample:present({
        kicker = L.noticeSampleKicker,
        title = L.noticeSampleTitle,
        detail = L.noticeSampleDetail,
        icon = "notifications",
        seconds = 15,
    })
    sample.sample = true
    addon.NoticeCard.sound(self.core)
end

function UI:combatEnded()
    local core, Notice = self.core, addon.Notifications
    local pending = self.pendingNotices
    if not pending or core.platform:inCombat() then
        return
    end
    local guild = core.identity and core.identity.key
    local waiting = {}
    for _, notice in ipairs(pending) do
        local presentation = Notice.presentation(core.settings, notice.key)
        local entry = notice.entry
        -- Skip notices read meanwhile in the center or made obsolete.
        if
            notice.guild == guild
            and core:verified()
            and (presentation == "popup" or presentation == "toast")
            and (not entry or not entry.read and Notice.visible(core, entry))
            and not self:showNotice(notice)
        then
            waiting[#waiting + 1] = notice
        end
    end
    self.pendingNotices = waiting
end

-- Progressione › Esperienza: "Cerca aiuto in gilda" opens the help request
-- of Dungeon & Raid › Gruppi with the journal quest already chosen.
function UI:openGroupHelp(quest)
    self:leavePreloadScreen()
    if not quest or not addon.Profile.id(quest.id) or not addon.pageAvailable("groups") then
        return
    end
    self:navigate("groups")
    local groups = self.page == "groups" and self.groups
    if not groups then
        return
    end
    groups:begin("help")
    local input = groups.input
    if groups.screen == "form" and input and input.kind == "help" then
        input.quests, input.questNames = { quest.id }, { [quest.id] = quest.name }
        groups:refresh()
    end
end
