local _, addon = ...
local L = addon.L
local button, printLine = addon.Widgets.button, addon.Widgets.printLine
local Theme, colors = addon.Theme, addon.Theme.colors
local UI = {}
UI.__index = UI
addon.UI = UI

local pageViews = {
    members = addon.MembersView,
    crafting = addon.CraftingView,
    upgrades = addon.UpgradeView,
    classGuide = addon.ClassGuideView,
    recipeExchange = addon.RecipeExchangeView,
    calendar = addon.CalendarView,
    groups = addon.GroupsView,
    goals = addon.GoalsView,
    guildBoard = addon.GuildBoardView,
    search = addon.SearchView,
    activities = addon.ActivitiesView,
    dungeonGuide = addon.DungeonGuideView,
    dungeonLoot = addon.DungeonLootView,
    dungeonQuests = addon.DungeonQuestsView,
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

-- The way between the list of dungeons, a dungeon and its encounters.
local function dungeonPages(ui)
    return {
        list = function()
            ui:navigate("dungeonLoot")
        end,
        dungeon = function(key)
            ui:navigate("activities", nil, { dungeonKey = key })
        end,
        guide = function(key, group)
            ui:navigate("dungeonGuide", nil, { key = key, group = group })
        end,
        loot = function(key, group, item)
            ui:navigate("dungeonLoot", nil, { key = key, group = group, item = item })
        end,
        quests = function(key, quest)
            ui:navigate("dungeonQuests", nil, { key = key, quest = quest })
        end,
        group = function(activity)
            ui:navigate("groups")
            if ui.page == "groups" then
                ui.groups:begin("dungeon", activity)
            end
        end,
        upgrade = function(id)
            ui:navigate("upgrades", nil, { id = id })
        end,
        enter = function(key, door)
            return ui.entrance:lead(key, door)
        end,
        walk = function(key)
            ui.frame:Hide()
            ui.dungeonWalk:open(key)
        end,
    }
end

-- Where the steps of a piece of equipment lead (ItemGuideView, EquipmentBoard).
local function guidePages(ui)
    local core = ui.core
    local function expedition(key)
        local snapshot = core.activities:snapshot()
        for _, row in ipairs(snapshot and snapshot.dungeons or {}) do
            if row.dungeonKey == key then
                return row.activity
            end
        end
    end
    local function place(quest)
        local start = addon.QuestPlaces.start(quest)
        return start and start.map and start or nil
    end
    return {
        -- Whether an action has somewhere to lead now.
        can = function(name, target)
            if name == "group" then
                return addon.pageAvailable("groups") and expedition(target) ~= nil
            elseif name == "quest" then
                return place(target) ~= nil
            elseif name == "source" then
                return target.zone ~= nil or target.letter ~= nil
            end
            return true
        end,
        group = function(key)
            local activity = expedition(key)
            ui:navigate("groups")
            if activity and ui.page == "groups" then
                ui.groups:begin("dungeon", activity)
            end
        end,
        dungeon = function(key)
            ui:navigate("activities", nil, { dungeonKey = key })
        end,
        access = function(key)
            ui:navigate("rewardAccess", nil, key)
        end,
        reputation = function(faction)
            ui:navigate("reputations", nil, faction)
        end,
        profession = function(id)
            ui:navigate("rewardRecipeMaterials", nil, { id = id })
        end,
        order = function()
            ui:navigate("crafting")
        end,
        quest = function(id)
            local start = place(id)
            if start then
                addon.Navigation.openQuestPlace(core.platform, id, start, nil, start.npc)
            end
        end,
        map = function(target)
            addon.WorldMap.open(core.platform, target.map, target.x, target.y, target.label)
        end,
        source = function(data, id)
            local how = addon.ItemSources.describe(core, id, data)
            if how then
                local places = addon.ItemSources.places(how)
                addon.ItemSources.open(core, how, not how.place and places[1] and places[1].map or nil)
            end
        end,
    }
end

local function buildPage(ui, name)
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
        return view.new(core, frame, heading, function(row)
            ui:openUpgrade(row)
        end)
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
        end, true, guidePages(ui))
    elseif name == "search" then
        local function member(guid)
            ui:navigate("members")
            if ui.page == "members" then
                ui.members:openMember(guid)
            end
        end
        return view.new(core, frame, heading, {
            pages = function()
                return ui:searchPages()
            end,
            page = function(key)
                ui:openTab(key)
            end,
            dungeon = function(key, group, item)
                if group then
                    ui:navigate("dungeonLoot", nil, { key = key, group = group, item = item })
                else
                    ui:navigate("activities", nil, { dungeonKey = key })
                end
            end,
            faction = function(id)
                ui:navigate("reputations", nil, id)
            end,
            feast = function(key)
                ui:navigate("worldEvents", nil, key)
            end,
            special = function(key)
                ui:navigate("collection", nil, { special = { key = key } })
            end,
            item = function(id)
                ui:navigate("upgrades", nil, { guide = id })
            end,
            recipe = function(recipe)
                ui:openRecipe(recipe, member)
            end,
            member = member,
        })
    elseif name == "guildBoard" then
        return view.new(core, frame, heading, {
            member = function(guid)
                ui:navigate("members")
                if ui.page == "members" then
                    ui.members:openMember(guid)
                end
            end,
            members = function()
                ui:navigate("members")
            end,
            crafting = function()
                ui:navigate("crafting")
            end,
            goals = function(raid)
                ui:navigate("goals", nil, raid)
            end,
        })
    elseif name == "goals" then
        return view.new(core, frame, heading, {
            guide = function(key)
                ui:navigate("dungeonGuide", nil, { key = key })
            end,
            equipment = function()
                ui:navigate("upgrades")
            end,
            piece = function(id)
                ui:navigate("upgrades", nil, { guide = id })
            end,
            enter = function(key)
                return ui.entrance:lead(key)
            end,
            members = function()
                ui:navigate("members")
            end,
            event = function(key)
                ui:navigate("calendar", nil, key)
            end,
            plan = function(key)
                ui:navigate("calendar")
                if ui.page == "calendar" then
                    ui.calendar:planRaid(key)
                end
            end,
        })
    elseif name == "groups" then
        return view.new(core, frame, heading, {
            guide = function(key)
                ui:navigate("dungeonGuide", nil, { key = key })
            end,
            upgrades = function(id)
                ui:navigate("upgrades", nil, id and { guide = id })
            end,
            recipe = function(row)
                ui:navigate("recipeExchange")
                if ui.page == "recipeExchange" then
                    ui.recipeExchange:open(row.item, row.guid, row.wish)
                end
            end,
            order = function(row)
                ui:navigate("crafting")
                if ui.page == "crafting" then
                    ui.crafting:openForm(row, true)
                end
            end,
            professions = function()
                ui:navigate("rewardRecipeMaterials")
            end,
        })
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
    elseif
        name == "activities"
        or name == "dungeonLoot"
        or name == "dungeonGuide"
        or name == "dungeonQuests"
    then
        return view.new(core, frame, heading, dungeonPages(ui))
    elseif name == "recipeExchange" then
        return view.new(core, frame, heading)
    elseif name == "rewardRecipeMaterials" then
        local professions = view.new(core, frame, heading)
        professions.guidamiChanged = function()
            ui:refreshGuidamiMinimap(professions)
            ui:refreshGuidamiObjective(professions)
        end
        professions.openCrafting = function(registered)
            ui:navigate("crafting")
            if not registered and ui.page == "crafting" then
                ui.crafting:openShellTab("registration")
            end
        end
        professions.openProfession = function(state)
            return ui:openGuidamiProfession(state)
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
            menu = function()
                ui:applyRail()
                ui:refresh()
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
    elseif name == "discord" then
        return view.new(core, frame, heading, function(channel)
            ui:openLink(channel)
        end, function()
            return ui.managesLinks
        end)
    end
    return view.new(core, frame, heading)
end

local function makePage(ui, name)
    local view = buildPage(ui, name)
    if view and (view.shellTab or view.shellPath) then
        view.onTab = function()
            if ui.tabs and ui.activeView == view then
                ui:refreshBar()
            end
        end
    end
    return view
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
    self.entrance = addon.DungeonEntrance and addon.DungeonEntrance.new(self)
    self.dungeonShare = addon.DungeonShare and addon.DungeonShare.new(self)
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
    -- The group search takes the place on the other side, and the guide of the
    -- dungeon the one after it, or the same while there is no search.
    self.positionGroupMinimap = function(target, steps)
        local radius = math.min(map:GetWidth(), map:GetHeight()) / 2 + 5
        position(target, -(steps or 1) * math.min(math.pi / 2, 38 / radius), 1.5, 0.5)
    end
    local function placeButtons()
        position(control, 0, 0, 0)
        if self.groupHud and self.groupHud.minimap then
            self.positionGroupMinimap(self.groupHud.minimap)
        end
        if self.dungeonWalk and self.dungeonWalk.minimap then
            self.positionGroupMinimap(self.dungeonWalk.minimap, self.dungeonWalk.minimapStep)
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
            Theme.hideTooltip()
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
        guide:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        guide:SetScript("OnClick", function(_, mouse)
            local view = self.rewardRecipeMaterials
            if not guide:IsShown() or not view then
                return
            end
            Theme.hideTooltip()
            local onPage = self.page == "rewardRecipeMaterials" and self.frame:IsShown()
            if mouse == "RightButton" then
                view:stopGuidami(onPage, not onPage)
                return
            end
            local enabled = not view.farmingEnabled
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

--- The player moves the window, or changes its size by the corner.
function UI:startDrag(sizing)
    local frame = self.frame
    if sizing then
        self.dragged = { width = frame:GetWidth(), height = frame:GetHeight() }
        frame:StartSizing("BOTTOMRIGHT")
    else
        self.dragged = {}
        frame:StartMoving()
    end
end

--- Ends it and saves where the window stands. The window can also close while
--- the button is held (Escape, a map button): without this it would come back
--- stuck to the pointer.
function UI:finishDrag()
    local frame, from = self.frame, self.dragged
    if not from then
        return
    end
    self.dragged = nil
    frame:StopMovingOrSizing()
    if from.width then
        local minimum = Theme.sizes.minimumWindow
        self:applyWindowBounds(true)
        if frame:GetWidth() ~= from.width then
            self.preferredWidth = math.max(minimum[1], frame:GetWidth())
        end
        if frame:GetHeight() ~= from.height then
            self.preferredHeight = math.max(minimum[2], frame:GetHeight())
        end
    end
    self:saveBounds()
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
        self:finishDrag()
        self:closeMenus()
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
    local heading = anchor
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
    -- The loading board covers everything under the bar and takes the clicks;
    -- the menu leaves meanwhile.
    self.loading = addon.LoadingView.screen(frame, function()
        -- "Entra subito": the page now, with what is ready; the preload
        -- goes on in the background.
        self:leavePreloadScreen()
        self:refresh()
    end)
    local loadingPane = self.loading.pane
    loadingPane:SetPoint("TOPLEFT", frame, "TOPLEFT", sizes.frame, -(sizes.frame + sizes.bar))
    loadingPane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -sizes.frame, sizes.frame)
    loadingPane:SetFrameLevel(frame:GetFrameLevel() + 40)
    loadingPane:EnableMouse(true)
    Theme.rectangle(loadingPane, colors.window, "BACKGROUND"):SetAllPoints()
    local glow = loadingPane:CreateTexture(nil, "BORDER")
    glow:SetAllPoints()
    Theme.gradient(glow, Theme.hex("#0A0F0D", 0.6), Theme.hex("#2B5642", 0.35), "VERTICAL")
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
        self:startDrag(true)
    end)
    resize:SetScript("OnDragStop", function()
        self:finishDrag()
    end)
    tooltip(resize, L.resize)
    self:applyRail()
end

-- The windows that live outside the main one: the group search, its
-- proposals and the race.
function UI:refreshFloating()
    if addon.GroupHud then
        self.groupHud = self.groupHud or addon.GroupHud.new(self)
        local at = self.core:ready() and self.core.platform:serverTime()
        if at and self.core.groups:ready() and self.core.outside:tick(at) then
            self:refreshSearch()
        end
        self.groupHud:tick()
        if self.groupAlert then
            self.groupAlert:tick()
        end
    end
    if self.entrance then
        self.entrance:tick()
    end
    if self.dungeonShare then
        self.dungeonShare:tick()
    end
    if self.dungeonWalk then
        self.dungeonWalk:pass()
        self.dungeonWalk:besideMinimap()
    end
    self:refreshRace()
end

--- Redraws the page of the player's own search, when it is the one open.
function UI:refreshSearch()
    if self.page == "groups" and self.groups and self.groups.screen == "outside" and self:onScreen() then
        self.groups:refresh()
    end
end

--- A client event of the search outside the guild.
function UI:outsideEvent(event, ...)
    local changed, wrote = self.core.outside:observe(event, ...)
    if wrote then
        addon.GroupParts.sound(self.core, "interest")
    end
    if changed then
        self:refreshSearch()
        if self.groupHud then
            self.groupHud:tick()
        end
    end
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
    local ready = core:ready()
    if professions then
        professions.quiet = quiet and core.slices ~= nil or nil
    end
    if professions and professions.guidamiStarted and not inProfessions then
        self:refreshGuidamiMinimap(professions)
        if not ready then
            -- While the client reads the guild again after a loading screen the
            -- window of Guidami waits, and comes back with the guild.
            professions.guidamiDue = true
            self:refreshGuidamiObjective(professions)
        elseif professions:outgrown() then
            guidamiInputsChanged = true
        end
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
        elseif ready and not professions:settling() then
            professions.guidamiDue = nil
            professions:refreshSoon(function()
                self:refreshGuidamiObjective(professions)
            end)
        end
    end
    -- Home shows the next step of the professions from the same sources.
    if guidamiInputsChanged and self.dashboard then
        self.dashboard.stepsDirty = true
    end
    self:refreshNotices()
    self:refreshFloating()
    if not self.frame or not self.frame:IsShown() then
        return
    end
    -- While the client reads the guild again after a loading screen, the page
    -- waits behind the loading notice and comes back with the guild.
    if core:ready() then
        if self.waitingPage and self.page == "overview" then
            self.page = self.waitingPage
        end
        self.waitingPage = nil
    elseif core.state ~= "denied" and self.page ~= "overview" then
        self.waitingPage = self.page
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
    if not memberAccess and self.members then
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
        view = self:refreshPage(quiet)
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
    if self.rail then
        self:showMenu(not waiting)
    end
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

-- Home date and footer, and the global component styles on the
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
    local heardAt = home and core.sync and core.sync.heardAt
    local clock = core.platform:time()
    local synced = ""
    if type(heardAt) == "number" and type(clock) == "number" then
        local minutes = math.max(0, math.floor((clock - heardAt) / 60))
        synced = minutes < 1 and L.shellSyncedNow
            or minutes == 1 and L.shellSyncedMinute
            or minutes < 60 and L.shellSyncedMinutes:format(minutes)
            or minutes < 120 and L.shellSyncedHour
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
            self.dashboard.drawn = nil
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
        return view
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
    return nil
end

--- Keeps a page closed for this session.
function UI:breakPage(name)
    self.brokenPages = self.brokenPages or {}
    self.brokenPages[name] = true
end

--- The view of a page, made on first use; nil when it cannot be made. A page
--- that failed stays closed for this session: making it again on every refresh
--- would stack half-made panes.
function UI:pageView(name)
    if self.brokenPages and self.brokenPages[name] then
        return nil
    end
    if not self.frame then
        -- The link of a floating card, before the window was ever opened.
        self:build()
    end
    if not self[name] then
        self[name] = makePageSafely(self, name)
        if not self[name] then
            self:breakPage(name)
        end
    end
    return self[name]
end

function UI:refreshPage(quiet)
    if not addon.pageAvailable(self.page) or self.brokenPages and self.brokenPages[self.page] then
        self.page = "overview"
    end
    local page = self.page
    if self.windowPage ~= page then
        self:applyWindowBounds()
    end
    -- Without its page Home is the plain text of the window.
    local home = self.core:ready() and not (self.brokenPages and self.brokenPages.dashboard)
    local name = page == "overview" and home and "dashboard" or page
    local view
    if pageViews[name] then
        view = self:pageView(name)
        if not view then
            self.page = "overview"
            return self:refreshPage()
        end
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
                self.dashboard.drawn = nil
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
    elseif name == "groups" or name == "competitions" or name == "treasury" or name == "awardLog" then
        view:refresh(quiet and not changedView)
    elseif view then
        view:refresh()
    end
    if view and view.failed then
        -- Its parts are made after the page itself: closed like one that failed.
        self:breakPage(name)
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
    local view = not preload:inCombat() and self:pageView(name)
    if view then
        view:prepare()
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

function UI:onScreen()
    return self.frame ~= nil and self.frame:IsShown()
end

--- Opens a page from a control that lives outside the main window, which may
--- be closed or never opened in this session.
function UI:openFromOutside(page, target)
    self:navigate(page, nil, target)
    if not self:onScreen() then
        self:show()
    end
end

function UI:navigate(page, card, target)
    if not addon.pageAvailable(page) then
        return
    end
    self.waitingPage = nil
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
            local view = self:pageView(page)
            if not view or not view:selectExactRecommendation(target.source) then
                return
            end
            target = nil
        elseif self[page] then
            self[page].exactRecommendation = nil
        end
    end
    if page == "rewardExperience" and card ~= "exactRecommendation" then
        local view = self.rewardExperience
        if type(target) == "table" and target.kind == "quest" and self.core:ready() then
            view = self:pageView(page)
            if view then
                view.questLink = true
            end
        elseif view then
            view.questLink = nil
        end
    end
    if page == "rewardAccess" and type(target) == "string" and self.core:ready() then
        local view = self:pageView(page)
        if view and view.target ~= target then
            view.target, view.fresh = target, nil
        end
    end
    if page == "upgrades" and not target and self.upgrades then
        self.upgrades:toStart(card)
    end
    -- Without a dungeon the page is the list of them.
    if page == "dungeonLoot" and self.dungeonLoot and not target and not self.dungeonLoot.picking then
        self.dungeonLoot:openList()
    end
    -- The menu and any link lead to the orders, not to the tab last open.
    if page == "crafting" and self.crafting and self.crafting:shellTab() then
        self.crafting:leaveTab()
    end
    if page == "groups" and self.groups and self.groups:shellTab() then
        self.groups:open()
    end
    self.page = page
    if (card or target) and not self:onScreen() then
        -- A hidden window draws nothing: a link from outside it needs the
        -- page made now.
        self:show()
        if not self:onScreen() then
            return
        end
    else
        self:refresh()
    end
    if page == "groups" and self.page == page then
        self.core.groups:touch()
    end
    if (not card and not target) or self.page ~= page then
        if page == "goals" and self.page == page and self.goals then
            self.goals:choose(nil)
        elseif page == "search" and self.page == page and self.search then
            self.search:start()
        end
        return
    end
    if (page == "activities" or page == "rewardExperience") and target then
        self[page]:showRecommendation(target)
    elseif page == "rewardRecipeMaterials" and target then
        self.rewardRecipeMaterials:showSkill(target.id)
    elseif (page == "dungeonLoot" or page == "dungeonGuide") and target then
        self[page]:open(target.key, target.group, target.item)
    elseif page == "dungeonQuests" and target then
        self.dungeonQuests:open(target.key, target.quest)
    elseif page == "classGuide" and target then
        self.classGuide:openQuest(target)
    elseif page == "collection" then
        self.collection:showRecommendation(target)
    elseif page == "reputations" then
        if type(target) == "table" then
            self.reputations:selectReward(target.faction, target.reward)
        else
            self.reputations:select(target)
        end
    elseif page == "worldEvents" and target then
        self.worldEvents:open(target)
    elseif page == "goals" then
        self.goals:choose(target)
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
    elseif page == "upgrades" and target and target.guide then
        self.upgrades:openGuide(target.guide)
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

--- A recipe the guild knows: its page among what can be ordered, or the
--- member who knows it when nobody took orders for it.
function UI:openRecipe(recipe, member)
    if recipe.artisan and (recipe.item or recipe.service) and addon.pageAvailable("crafting") then
        self:openTab("crafting#catalog")
        if self.page == "crafting" then
            self.crafting:selectListing({
                guid = recipe.artisan.guid,
                member = recipe.artisan.target,
                profession = recipe.profession,
                professionName = recipe.professionName,
                recipe = recipe.spell,
                item = recipe.item,
                output = recipe.output,
                name = recipe.original,
                registered = true,
                service = recipe.service,
                count = 1,
            })
        end
    elseif recipe.members[1] then
        member(recipe.members[1].guid)
    else
        self:navigate("rewardRecipeMaterials", nil, { id = recipe.profession })
    end
end

function UI:openNotice(notice)
    self:leavePreloadScreen()
    local page = addon.Notifications.page(notice.key, notice.page)
    if not page or not addon.pageAvailable(page) or not self:hasPage(page) then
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
            self.competitions:openResult(notice.entity)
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
        self.dashboard.drawn = nil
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
        self.entrance and self.entrance.card and self.entrance.card.frame,
        self.dungeonShare and self.dungeonShare.card and self.dungeonShare.card.frame,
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
        local drop
        for index, other in ipairs(pending) do
            if key == "noticeCompetitionPoints" and other.key == key and other.subject == subject then
                -- As on the card: the points of a race add up.
                other.points, other.entry = other.points + points, entry
                return
            end
            drop = drop or Notice.tier(other.key) ~= "high" and index
        end
        if #pending >= 5 then
            if not drop and Notice.tier(key) ~= "high" then
                return -- the ones that wait all matter more: the center has it
            end
            table.remove(pending, drop or 1)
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

--- Takes away the notices of another guild. While the client names none, after
--- a loading screen, those on screen wait and come back with it.
function UI:refreshNotices()
    local core = self.core
    local guild = core:ready() and core.identity and core.identity.key
    for index = #self.toasts, 1, -1 do
        local card = self.toasts[index]
        local notice = card:IsShown() and card.notice
        if notice and notice.guild ~= guild then
            card:Hide()
            card.notice, card.pinned = nil, nil
            if not guild then
                self.pendingNotices = self.pendingNotices or {}
                table.insert(self.pendingNotices, 1, notice)
            end
        end
    end
    if guild and self.pendingNotices and self.pendingNotices[1] then
        self:combatEnded()
    end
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

--- Shows the notices that waited for room, for the end of a fight or for the
--- guild, as many as there is place for.
function UI:combatEnded()
    local core, Notice = self.core, addon.Notifications
    local pending = self.pendingNotices
    if not pending or core.platform:inCombat() or not core:verified() then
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
