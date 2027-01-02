local _, addon = ...
-- The buttons that Viperium adds to the windows of the client: the one on the
-- minimap, with the places of the others beside it, and the one of the mailbox.
local L = addon.L
local button = addon.Widgets.button
local printLine = addon.Widgets.printLine
local colors = addon.Theme.colors
local Theme = addon.Theme
local UI = addon.UI

--- A bare button in the shape of the minimap ones; its picture goes at the
--- centre of `background`.
function UI.createMinimapButton(map)
    local control = CreateFrame("Button", nil, map)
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
    control.background = background
    return control
end

-- Where the buttons stand on the rim of the minimap: Viperium's at the angle
-- that the player chose, Guidami's after it, the group search and the guide of
-- the dungeon on the other side. Returns what puts them all in their place, and
-- the angle and its change.
local function placeOnRim(self, map, control)
    local settings = self.core.settings
    local saved = settings and settings.minimapAngle
    local angle = type(saved) == "number" and saved >= -math.pi and saved <= math.pi and saved or 2.4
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
    -- One button further along the rim. The 20px background at (7,-5) is
    -- offset from the 31px hitbox.
    local function beside(target, steps)
        local radius = math.min(map:GetWidth(), map:GetHeight()) / 2 + 5
        position(target, steps * math.min(math.pi / 2, 38 / radius), 1.5, 0.5)
    end
    self.positionGuidamiMinimap = function(target, steps)
        beside(target, steps or 1)
    end
    -- The guide of the dungeon takes the place after the group search, or its
    -- own while there is no search.
    self.positionGroupMinimap = function(target, steps)
        beside(target, -(steps or 1))
    end
    local function place()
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
        if self.recruitHud and self.recruitHud.minimap then
            self.recruitHud:besideMinimap()
        end
    end
    place()
    map:HookScript("OnSizeChanged", place)
    return function(changed)
        angle = changed
        place()
    end
end

-- The player drags the button along the rim, and the others follow.
local function dragOnRim(self, map, control, turnTo)
    local settings = self.core.settings
    local getCursorPosition = self.core.platform.api.GetCursorPosition
    if type(getCursorPosition) ~= "function" then
        return
    end
    local function followCursor()
        local centerX, centerY = map:GetCenter()
        if not centerX or not centerY then
            return
        end
        local x, y = getCursorPosition()
        local scale = map:GetEffectiveScale()
        local angle = math.atan2(y / scale - centerY, x / scale - centerX)
        turnTo(angle)
        return angle
    end
    control:SetScript("OnDragStart", function()
        Theme.hideTooltip()
        control:SetScript("OnUpdate", followCursor)
    end)
    control:SetScript("OnDragStop", function()
        control:SetScript("OnUpdate", nil)
        local angle = followCursor()
        if settings and angle then
            settings.minimapAngle = angle
        end
    end)
    control:SetScript("OnHide", function()
        control:SetScript("OnUpdate", nil)
    end)
end

function UI:attachMinimap()
    local map, settings = Minimap, self.core.settings
    if self.minimap or not map then
        return
    end
    local control = UI.createMinimapButton(map)
    control:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    control:RegisterForDrag("LeftButton")
    local icon = control:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER", control.background, "CENTER")
    if not icon:SetTexture("Interface\\AddOns\\Viperium\\MinimapIcon.tga") then
        icon:SetSize(17, 17)
        icon:SetTexture("Interface\\AddOns\\Viperium\\Emblem.tga")
    end
    dragOnRim(self, map, control, placeOnRim(self, map, control))
    control:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            self.page = "notifications"
            self:show()
        else
            self:toggle()
            addon.GamepadWheel.clicked(self)
        end
    end)
    Theme.hint(control, "|TInterface\\AddOns\\Viperium\\Emblem.tga:16:16|t " .. L.minimap, L.minimapActions)
    -- The own Scaglie balance under the button (board PuntiEvento).
    self.minimapBalance = Theme.text(control, "badge", colors.goldBright)
    self.minimapBalance:SetPoint("TOP", control, "BOTTOM", 0, 5)
    self.minimapBalance:Hide()
    self.minimap = control
    control:SetShown(not (settings and settings.minimapHidden))
    self:refreshGuidamiMinimap(self.rewardRecipeMaterials)
end

--- "Prepara la posta" beside the open mailbox, while one order waits for it.
function UI:attachMailbox()
    if not addon.pageAvailable("crafting") then
        if self.mailOrder then
            self.mailOrder:Hide()
        end
        return
    end
    local platform = self.core.platform
    local mailbox = platform.api.MailFrame
    if not mailbox or platform:inCombat() or addon.GameWindows.gamepad(platform) then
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
