local _, addon = ...
-- Guidami: the follow-along window of a profession path, shown while the guide
-- runs and the Professioni page is closed. One step at a time, like the step
-- window of a guide addon; GuidamiFrameContent draws what is inside. The player
-- moves it by its header, resizes it from the corner and collapses it to one
-- line; placement, size and state are saved per character (private record). The
-- window only presents RewardRecipeMaterialsView's plan (guidamiState and the
-- step card), it never plans or acts on its own.
local L, Theme, Window = addon.L, addon.Theme, addon.GuideWindow
local Guide = {}
addon.GuidamiFrame = Guide

Guide.bounds = { minWidth = 240, maxWidth = 460, minHeight = 96, maxHeight = 480 }
Guide.defaultWidth, Guide.defaultHeight = 290, 420
-- The colour of the kind of step; gold for the ones not listed.
local tones = { gather = "successText", skinning_skillup = "successText", purchase = "sky" }

local function number(value, low, high)
    return type(value) == "number" and value >= low and value <= high and value or nil
end

-- The saved state of the current character: { x, y, width, height, collapsed }.
-- x is the window center and y its top, as fractions of the screen from its
-- center, so the place survives resolution and UI scale changes.
function Guide.saved(ui)
    local private = ui.core.private
    local record = private and type(private.record) == "function" and private:record()
    if not record then
        return nil
    end
    if type(record.guidami) ~= "table" then
        record.guidami = {}
    end
    return record.guidami
end

local function sizeOf(saved)
    local bounds = Guide.bounds
    local width = number(saved and saved.width, bounds.minWidth, bounds.maxWidth) or Guide.defaultWidth
    local height = number(saved and saved.height, bounds.minHeight, bounds.maxHeight) or Guide.defaultHeight
    return width, height
end

--- Whether the window is one line: as saved, or for this session alone while
--- nothing can be saved.
function Guide.collapsed(card)
    local saved = Guide.saved(card.ui)
    if saved then
        return saved.collapsed == true
    end
    return card.collapsedSession == true
end

function Guide.toggleCollapsed(card)
    local saved = Guide.saved(card.ui)
    if saved then
        saved.collapsed = not saved.collapsed or nil
    end
    card.collapsedSession = not card.collapsedSession
    Guide.layout(card)
end

local function offset(value, extent, size, fallback)
    local limit = math.max(0, (extent - size) / 2)
    local result = number(value, -0.5, 0.5) and value * extent or fallback
    return math.max(-limit, math.min(limit, result))
end

-- Places the window: the saved place, or the default one at the right of
-- the screen, left of the minimap and objective tracker column and below
-- the buffs, where the default interface leaves room.
function Guide.place(card, width, height)
    if card.dragging or card.sizing then
        return
    end
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    width = math.min(width, math.max(1, screenWidth - 16))
    local saved = Guide.saved(card.ui)
    local x = offset(saved and saved.x, screenWidth, width, (screenWidth - width) / 2 - 250)
    local limitTop = screenHeight / 2
    local top = number(saved and saved.y, -0.5, 0.5) and saved.y * screenHeight or limitTop - 230
    top = math.max(-limitTop + height, math.min(limitTop, top))
    card.anchorX, card.anchorY = x, top
    card:ClearAllPoints()
    card:SetPoint("TOP", UIParent, "CENTER", x, top)
end

-- The current step: its kind, place, icon and title, then what the bags hold of
-- its item.
local function createStep(card)
    card.kind = Theme.text(card, "label", Theme.colors.success)
    card.place = Theme.text(card, "meta", Theme.colors.muted)
    card.place:SetJustifyH("RIGHT")
    card.place:SetWordWrap(false)
    card.iconFrame = CreateFrame("Frame", nil, card)
    Theme.roundLine(card.iconFrame, Theme.colors.frame, nil, "OVERLAY")
    addon.Widgets.itemIcon(card.iconFrame, 1, 1)
    card.icon = card.iconFrame.itemIcon
    card.icon:ClearAllPoints()
    card.icon:SetPoint("TOPLEFT", 1.5, -1.5)
    card.icon:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    card.title = Theme.text(card, "panel", Theme.colors.goldBright)
    card.title:SetJustifyH("LEFT")
    card.title:SetWordWrap(true)

    card.goal = CreateFrame("Frame", nil, card)
    card.goal:SetHeight(22)
    card.goal.name = Theme.text(card.goal, "meta", Theme.colors.muted)
    card.goal.name:SetPoint("TOPLEFT", 0, 0)
    Theme.setText(card.goal.name, L.guidamiBags)
    card.goal.count = Theme.text(card.goal, "meta", Theme.colors.text)
    card.goal.count:SetPoint("TOPRIGHT", 0, 0)
    card.goal.count:SetJustifyH("RIGHT")
    card.goal.bar = Theme.progress(card.goal, 6, Theme.colors.gold)
    card.goal.bar:SetPoint("BOTTOMLEFT", 0, 0)
    card.goal.bar:SetPoint("BOTTOMRIGHT", 0, 0)
end

-- The title of the materials and the step after.
local function createLists(card)
    card.linesTitle = Theme.text(card, "label", Theme.colors.gold)
    card.linesMore = Theme.text(card, "label", Theme.colors.muted)
    card.linesMore:SetJustifyH("RIGHT")
    card.divider = Theme.rectangle(card, Theme.colors.divider, "ARTWORK")
    card.divider:SetHeight(1)
    card.nextTag = Theme.text(card, "label", Theme.colors.gold)
    Theme.setText(card.nextTag, L.guidamiNext)
    card.nextIcon = CreateFrame("Frame", nil, card)
    card.nextIcon:SetSize(16, 16)
    addon.Widgets.itemIcon(card.nextIcon, 16, 0)
    card.nextTitle = Theme.text(card, "meta", Theme.colors.secondary)
    card.nextTitle:SetJustifyH("LEFT")
    card.nextTitle:SetWordWrap(true)
end

local function actionButton(card, text, act)
    local button = Theme.button(card, text, 80, 22, function()
        card.actions[act]()
    end, true)
    if type(Theme.buttonFont) == "function" then
        Theme.buttonFont(button, "meta")
    end
    Theme.styleButton(button, "secondary", true)
    if type(button.label) == "table" and button.label.SetJustifyH then
        button.label:SetJustifyH("CENTER")
    end
    return button
end

local function createButtons(card)
    card.mapButton = actionButton(card, L.guidamiMap, "map")
    card.professionButton = actionButton(card, L.guidamiProfession, "profession")
    card.pageButton = actionButton(card, L.guidamiOpenPage, "page")
    card.buttons = { card.mapButton, card.professionButton, card.pageButton }
    Theme.hint(card.mapButton, function()
        return card.exact and L.guidamiGoTip or L.guidamiMapTip
    end)
    Theme.hint(card.professionButton, L.guidamiProfessionTip)
    Theme.hint(card.pageButton, L.guidamiOpenPageTip)
end

-- The grip in the lower right corner that resizes the window.
local function createGrip(card)
    local grip = CreateFrame("Button", nil, card)
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -1, 1)
    grip:EnableMouse(true)
    local mark = Theme.rectangle(grip, Theme.colors.gold, "OVERLAY")
    mark:SetSize(6, 2)
    mark:SetPoint("BOTTOMRIGHT", -2, 3)
    local markSide = Theme.rectangle(grip, Theme.colors.gold, "OVERLAY")
    markSide:SetSize(2, 6)
    markSide:SetPoint("BOTTOMRIGHT", -3, 2)
    Theme.hint(grip, L.guidamiResize)
    card.grip = grip
end

local function savePlace(card)
    local saved = Guide.saved(card.ui)
    local x, centerY = card:GetCenter()
    local cx, cy = UIParent:GetCenter()
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    if not saved or not x or not centerY or not cx or not cy or width <= 0 or height <= 0 then
        return
    end
    local top = card.GetTop and card:GetTop()
    if type(top) ~= "number" then
        top = centerY + (card.shownHeight or 0) / 2
    end
    saved.x = math.max(-0.5, math.min(0.5, (x - cx) / width))
    saved.y = math.max(-0.5, math.min(0.5, (top - cy) / height))
end

local function finishDrag(card)
    if card.dragging then
        card:StopMovingOrSizing()
        card.dragging = false
        savePlace(card)
        Guide.layout(card)
    end
end

local function finishSizing(card)
    if card.sizing then
        card:StopMovingOrSizing()
        card.sizing = false
        local saved, bounds = Guide.saved(card.ui), Guide.bounds
        local width, height = card:GetWidth(), card:GetHeight()
        if saved and type(width) == "number" and type(height) == "number" then
            saved.width = math.floor(math.max(bounds.minWidth, math.min(bounds.maxWidth, width)) + 0.5)
            saved.height = math.floor(math.max(bounds.minHeight, math.min(bounds.maxHeight, height)) + 0.5)
        end
        savePlace(card)
        Guide.layout(card)
    end
end

-- Moved by the header, resized by the grip.
local function followMouse(card, header)
    header:SetScript("OnDragStart", function()
        Theme.hideTooltip()
        card.dragging = true
        card:StartMoving()
    end)
    header:SetScript("OnDragStop", function()
        finishDrag(card)
    end)
    card.grip:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" or button == nil then
            Theme.hideTooltip()
            card.sizing = true
            card:StartSizing("BOTTOMRIGHT")
        end
    end)
    card.grip:SetScript("OnMouseUp", function()
        finishSizing(card)
    end)
    card:SetScript("OnSizeChanged", function()
        if card.sizing then
            Guide.arrange(card)
        end
    end)
    card:SetScript("OnHide", function()
        finishDrag(card)
        finishSizing(card)
    end)
end

local function followScreen(card)
    card:RegisterEvent("DISPLAY_SIZE_CHANGED")
    card:RegisterEvent("UI_SCALE_CHANGED")
    card:RegisterEvent("PLAYER_REGEN_DISABLED")
    card:RegisterEvent("PLAYER_REGEN_ENABLED")
    card:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            -- Fights while farming are constant: fade instead of hiding.
            card:SetAlpha(0.45)
        elseif event == "PLAYER_REGEN_ENABLED" then
            card:SetAlpha(1)
        else
            Guide.layout(card)
        end
    end)
end

-- Builds the window once. `actions` = { stop, map, profession, page }.
function Guide.create(ui, actions)
    local card = CreateFrame("Frame", nil, UIParent)
    card.ui, card.actions, card.lines, card.facts = ui, actions, {}, {}
    card.dragging, card.sizing = false, false
    card:SetFrameStrata("MEDIUM")
    card:SetClampedToScreen(true)
    card:SetMovable(true)
    card:SetResizable(true)
    local bounds = Guide.bounds
    if type(card.SetResizeBounds) == "function" then
        card:SetResizeBounds(bounds.minWidth, bounds.minHeight, bounds.maxWidth, bounds.maxHeight)
    elseif type(card.SetMinResize) == "function" then
        card:SetMinResize(bounds.minWidth, bounds.minHeight)
        card:SetMaxResize(bounds.maxWidth, bounds.maxHeight)
    end
    card:EnableMouse(true)
    Window.ground(card)
    -- The drag handle, with the profession, its rank and the controls.
    local header = Window.addHeader(card, {
        icon = "crafting",
        move = L.guidamiMove,
        closeTip = L.guidamiStop,
        close = function()
            actions.stop()
        end,
        collapseTip = L.guidamiCollapse,
        collapse = function()
            Guide.toggleCollapsed(card)
        end,
    })
    card.rank = card.count
    Window.addStep(card)
    Window.addMap(card)
    createStep(card)
    createLists(card)
    createButtons(card)
    createGrip(card)
    followMouse(card, header)
    followScreen(card)
    card:Hide()
    return card
end

-- Size, place and content together.
function Guide.layout(card)
    if card.sizing then
        return
    end
    local saved = Guide.saved(card.ui)
    local width, height = sizeOf(saved)
    local screenWidth = UIParent:GetWidth()
    if type(screenWidth) == "number" and screenWidth > 0 then
        width = math.min(width, math.max(Guide.bounds.minWidth, screenWidth - 16))
    end
    card:SetWidth(width)
    local arrow = rawget(card.collapse, "icon")
    if type(arrow) == "table" and type(arrow.SetRotation) == "function" then
        arrow:SetRotation(Guide.collapsed(card) and 0 or math.pi)
    end
    card.collapse.tooltip = Guide.collapsed(card) and L.guidamiExpand or L.guidamiCollapse
    local used = Guide.arrange(card, height)
    card.shownHeight = used
    card:SetHeight(used)
    Guide.place(card, width, used)
end

-- Fills the window from the page's plan and, for the guided Leatherworking
-- batch, its step card (`action`). `state` has the `kind` of step and its `action`,
-- `title`, `place`, `goal` { have, need }, `lines` { id, name, have, need,
-- detail } under `linesTitle`, `facts` ({ name, value } or sentences) and
-- `next` { title, item }.
function Guide.present(card, state, action)
    card.state = state
    local rank, maximum = state.rank, state.maximum
    Theme.setText(card.heading, state.profession or L.guidamiTitle)
    local hasRank = addon.isInteger(rank, 0, 1000) and addon.isInteger(maximum, 1, 1000)
    Theme.setText(card.rank, hasRank and ("%d/%d"):format(rank, maximum) or "")
    card.rankFraction = hasRank and rank / maximum or 0
    Theme.setText(card.kind, state.kind or "")
    card.tone = tones[state.action]
    card.kind:SetTextColor(unpack(Theme.colors[card.tone] or Theme.colors.goldTitle))
    card.icon:SetTexture(state.icon or action and action.itemIcon:GetTexture())
    card.iconFrame.itemLink = state.item and "item:" .. state.item
        or not state.icon and action and action.itemLink
    local title = state.title or action and action.label:GetText() or ""
    card.fullTitle = title
    Theme.setText(card.title, title)
    -- The place is written once: beside the kind only when nothing else says it.
    local place = state.place or ""
    local told = place == "" or title:find(place, 1, true)
    for _, fact in ipairs(state.facts or {}) do
        told = told or (type(fact) == "table" and fact[2] or fact):find(place, 1, true)
    end
    card.placeWanted = not told
    Theme.setText(card.place, place)
    Theme.setText(card.linesTitle, state.linesTitle or L.guidamiMaterials)
    local after = state.next
    addon.Widgets.setItem(card.nextIcon, after and after.item)
    Theme.setText(card.nextTitle, after and after.title or "")
    card.mapButton.available = state.map ~= nil and card.actions.canMap()
    -- An exact place gets the arrow too, a zone only its map.
    card.exact = state.map ~= nil and (state.map.x ~= nil or state.map.quest ~= nil)
    card.mapButton:SetText(card.exact and L.guidamiGo or L.guidamiMap)
    card.professionButton.available = state.openProfession == true and card.actions.canOpenProfession()
    card.pageButton.available = true
    Guide.layout(card)
end
