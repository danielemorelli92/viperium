local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, Parts = Theme.colors, addon.WishParts
local Window = addon.GuideWindow
-- The small windows of "Lo voglio" over the game: what happened to a piece just
-- saved, with the way back, and the choice of what rests when twelve pieces are
-- followed already. Every button that saves or follows goes through here.
local Card = {}
Card.__index = Card
addon.WishCard = Card

local toastWidth, toastHeight, seconds = 460, 66, 8
local chooserWidth, columns, cell = 372, 4, 78

function Card.new(ui)
    return setmetatable({ ui = ui, core = ui.core }, Card)
end

--- Where the player left one of the two windows, "wishToast" or "wishChooser".
function Card:saved(key, create)
    local settings = self.core.settings
    if settings and create and type(settings[key]) ~= "table" then
        settings[key] = {}
    end
    return settings and type(settings[key]) == "table" and settings[key] or nil
end

local function button(card, kind)
    local control
    control = Theme.actionButton(card, kind, "", 90, function()
        control.run()
    end, 28)
    function control.set(_, entry)
        control:SetShown(entry ~= nil)
        if entry then
            control.run = entry[2]
            Theme.setText(control, entry[1])
            control:SetWidth(math.ceil(Theme.textWidth(control.label, 7)) + 28)
        end
    end
    return control
end

local function buildToast(self)
    local function now()
        return self.core.platform:time() or 0
    end
    self.now = now
    local frame = CreateFrame("Button", nil, UIParent)
    -- Before our window, from which it opens.
    frame:SetFrameStrata("FULLSCREEN")
    Theme.solid(frame)
    frame:SetSize(toastWidth, toastHeight)
    Window.ground(frame, 0.97)
    frame.icon = Parts.icon(frame, 46, function(id)
        self.ui:navigate("upgrades", nil, { guide = id })
        self.ui:show()
    end)
    frame.icon:SetPoint("LEFT", 10, 0)
    frame.main, frame.second = button(frame, "primary"), button(frame, "secondary")
    frame.close = Theme.iconButton(frame, "close", L.wish.close, 18, function()
        frame:Hide()
    end)
    frame.close:SetPoint("TOPRIGHT", -5, -5)
    frame.name = Theme.textLine(frame, "body", colors.text)
    frame.text = Theme.textLine(frame, "meta", colors.secondary)
    frame.place = Window.movable(frame, frame, {
        saved = function(create)
            return self:saved("wishToast", create)
        end,
        x = 0,
        y = -0.2,
    })
    frame:SetScript("OnUpdate", function()
        -- It waits while the pointer is on it.
        if frame:IsMouseOver() then
            frame.til = now() + 3
        elseif now() >= (frame.til or 0) then
            frame:Hide()
        end
    end)
    frame:Hide()
    self.toast = frame
    return frame
end

--- Shows a piece, what happened and up to two buttons { caption, onClick }.
function Card:say(id, text, main, second)
    local frame = self.toast or buildToast(self)
    frame.icon:set(id)
    Theme.setText(frame.name, Parts.name(self.core, id))
    frame.name:SetTextColor(unpack(Parts.quality(id)))
    Theme.setText(frame.text, text)
    frame.main:set(main)
    frame.second:set(second)
    local right = 32
    for _, control in ipairs({ frame.main, frame.second }) do
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("RIGHT", -right, 0)
            right = right + control:GetWidth() + 8
        end
    end
    for region, y in pairs({ [frame.name] = 9, [frame.text] = -10 }) do
        region:ClearAllPoints()
        region:SetPoint("LEFT", 68, y)
        region:SetPoint("RIGHT", -right - 4, y)
    end
    frame.til = self.now() + seconds
    frame.place()
    frame:Show()
end

-- The open page, if any, shows the change at once.
local function redraw(self)
    local page = self.ui.bisRoad
    if page then
        page:wishesChanged()
    end
    if self.ui.refresh and self.ui.onScreen and self.ui:onScreen() then
        self.ui:refresh()
    end
end

function Card:toRoad()
    return {
        L.wish.toRoad,
        function()
            self:hide()
            self.ui:show()
            self.ui:navigate("bisRoad", nil, "todo")
        end,
    }
end

function Card:guideButton(id)
    if self.core.wishes:get(id).followed then
        return self:toRoad()
    end
    return {
        L.wish.guide,
        function()
            self:follow(id)
        end,
    }
end

-- How many other saved pieces come from the same dungeon.
local function near(core, id)
    local dungeon, count = addon.WishRoad.facts(core, id).dungeon, 0
    for _, row in ipairs(dungeon and core.wishes:list() or {}) do
        if row.id ~= id and #addon.DungeonCatalogue.sources(dungeon, row.id) > 0 then
            count = count + 1
        end
    end
    return count
end

--- Saves a piece and says so; `follow` begins the guide as well.
function Card:want(id, follow)
    local wishes = self.core.wishes
    local result = self.core:ready() and wishes:add(id) or "unavailable"
    if follow and (result == "saved" or result == "known") then
        self:follow(id)
        return result
    end
    local text = L.wish[result]
    if result == "saved" then
        local others = near(self.core, id)
        text = others == 1 and L.wish.savedNearOne or others > 1 and L.wish.savedNear:format(others) or text
    end
    local listed = wishes:get(id) ~= nil
    self:say(id, text, listed and self:guideButton(id) or nil, listed and {
        result == "saved" and L.wish.undo or L.wish.drop,
        function()
            self:drop(id)
        end,
    } or nil)
    redraw(self)
    return result
end

--- Takes a piece out of the list.
function Card:drop(id)
    self.core.wishes:remove(id)
    if self.toast then
        self.toast:Hide()
    end
    redraw(self)
end

function Card:pause(id)
    self.core.wishes:follow(id, false)
    redraw(self)
end

--- Follows a piece, or asks which one leaves its place.
function Card:follow(id)
    if not self.core.wishes:follow(id, true) then
        if self.toast then
            self.toast:Hide()
        end
        self:choose(id)
        return
    end
    if self.chooser then
        self.chooser:Hide()
    end
    self:say(id, L.wish.followed, self:toRoad())
    redraw(self)
end

--- Follows more pieces, as long as there are places.
function Card:followAll(ids)
    for _, id in ipairs(ids) do
        if not self.core.wishes:follow(id, true) then
            self:choose(id)
            break
        end
    end
    redraw(self)
end

--- A piece of the list was obtained.
function Card:found(id)
    self:say(id, L.wish.found, self:toRoad())
    redraw(self)
end

local function buildChooser(self)
    local frame = CreateFrame("Frame", nil, UIParent)
    -- Before our window, from which it opens.
    frame:SetFrameStrata("FULLSCREEN")
    Theme.solid(frame)
    frame:SetWidth(chooserWidth)
    Window.ground(frame, 0.98)
    local header = Window.addHeader(frame, {
        icon = "diamond",
        move = L.dungeonWalk.move,
        closeTip = L.wish.close,
        close = function()
            frame:Hide()
        end,
    })
    frame.text = Theme.text(frame, "body", colors.secondary)
    frame.text:SetWordWrap(true)
    frame.text:SetPoint("TOPLEFT", 16, -Window.header - 12)
    frame.text:SetPoint("RIGHT", -16, 0)
    Theme.setText(frame.text, L.wish.choose)
    frame.icons = {}
    for index = 1, addon.Wishes.limit do
        local icon = Parts.icon(frame, 54, function(id)
            frame.chosen = id
            self:drawChooser()
        end)
        local around = CreateFrame("Frame", nil, icon)
        around:SetPoint("TOPLEFT", -3, 3)
        around:SetPoint("BOTTOMRIGHT", 3, -3)
        icon.glow = Theme.roundGlow(around, colors.goldBright)
        icon:SetPoint(
            "TOPLEFT",
            36 + (index - 1) % columns * cell,
            -Window.header - 58 - math.floor((index - 1) / columns) * 66
        )
        frame.icons[index] = icon
    end
    frame.main = button(frame, "primary")
    frame.main:SetPoint("BOTTOM", 0, 14)
    frame.name = Theme.textLine(frame, "body", colors.text)
    frame.name:SetPoint("BOTTOMLEFT", 16, 52)
    frame.name:SetPoint("BOTTOMRIGHT", -16, 52)
    frame.name:SetJustifyH("CENTER")
    frame:SetHeight(Window.header + 58 + math.ceil(addon.Wishes.limit / columns) * 66 + 78)
    frame.place = Window.movable(frame, header, {
        saved = function(create)
            return self:saved("wishChooser", create)
        end,
        x = 0,
        y = 0.24,
    })
    frame:Hide()
    self.chooser = frame
    return frame
end

function Card:drawChooser()
    local frame = self.chooser
    for index, icon in ipairs(frame.icons) do
        local id = frame.ids[index]
        icon:SetShown(id ~= nil)
        if id then
            icon:set(id)
            Theme.showOutline(icon.glow, id == frame.chosen)
        end
    end
    Theme.setText(frame.name, frame.chosen and Parts.name(self.core, frame.chosen) or "")
    if frame.chosen then
        frame.name:SetTextColor(unpack(Parts.quality(frame.chosen)))
    end
    frame.main:set(frame.chosen and {
        L.wish.pause,
        function()
            self.core.wishes:follow(frame.chosen, false)
            self:follow(frame.wanted)
        end,
    } or nil)
end

--- Twelve pieces are followed: which one rests to make room for `id`?
function Card:choose(id)
    local frame = self.chooser or buildChooser(self)
    frame.wanted, frame.ids, frame.chosen = id, self.core.wishes:followed(), nil
    Theme.setText(frame.heading, L.wish.chooseTitle:format(#frame.ids))
    self:drawChooser()
    frame.place()
    frame:Show()
end

function Card:hide()
    for _, frame in pairs({ self.toast, self.chooser }) do
        frame:Hide()
    end
end

function Card:shown()
    return self.toast ~= nil and self.toast:IsShown() or self.chooser ~= nil and self.chooser:IsShown()
end
