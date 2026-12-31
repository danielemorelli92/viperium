local _, addon = ...
-- The windows of the loot of a raid together: which one is on the screen, and
-- the strip that asks for Master Loot. They draw at the next frame after
-- something changes, and not at all while there is nothing to see.
local L, Theme, Kit = addon.L, addon.Theme, addon.LootKit
local texts, colors = L.lootNight, Kit.colors
local Desk = {}
Desk.__index = Desk
addon.LootDesk = Desk

local rest = 10 -- seconds the list stays once everything has been given
local pause = 300 -- before the strip asks again for Master Loot

function Desk.new(ui)
    local self = setmetatable({ ui = ui, core = ui.core, night = ui.core.lootNight, fits = {} }, Desk)
    self.roll = addon.LootRollView.new(self)
    self.list = addon.LootListView.new(self)
    self.picker = addon.LootPick.new(self)
    self.night.notify = function()
        self:wake()
    end
    return self
end

--- Where the player left a window, "roll" or "list".
function Desk:saved(key, create)
    local settings = self.core.settings
    if settings and create then
        settings.lootWindows = type(settings.lootWindows) == "table" and settings.lootWindows or {}
        settings.lootWindows[key] = settings.lootWindows[key] or {}
    end
    local all = settings and settings.lootWindows
    return type(all) == "table" and type(all[key]) == "table" and all[key] or nil
end

--- What a piece is for the player, worked out once for each boss.
function Desk:fit(id)
    local fit = self.fits[id]
    if not fit then
        fit = addon.LootFit.own(self.core, id)
        self.fits[id] = fit
    end
    return fit
end

function Desk:say(code)
    self.roll:say(code)
end

function Desk:pick(id, people)
    self.picker:open(id, people)
end

--- Opens the loot of the last boss, or "record".
function Desk:open(mode)
    self.closesAt, self.popup = nil, self.night.popup
    self.list:open(mode)
end

-- Draws at the next frame: many things may change in one.
function Desk:wake()
    if self.waking then
        return
    end
    self.waking = true
    self.driver = self.driver or CreateFrame("Frame")
    self.driver:SetScript("OnUpdate", function(driver)
        driver:SetScript("OnUpdate", nil)
        self.waking = nil
        self:refresh()
    end)
end

function Desk:refresh()
    if not self.core:ready() then
        self:hide()
        return
    end
    local night, now = self.night, self.core.platform:time() or 0
    local popup, list = night.popup, self.list
    if popup and popup ~= self.popup and not self.core.platform:inCombat() then
        self.popup, self.fits, self.closesAt = popup, {}, nil
        list.mode, list.wanted = "boss", true
    end
    local rolling = self.roll:draw()
    -- One window at a time: the list comes back when the roll is over.
    local mini = rolling and self.roll.face == "strip"
    if list.wanted and (not rolling or mini) and not self.core.platform:inCombat() then
        list:draw()
        self:settle(now)
    elseif list.frame then
        list.frame:Hide()
    end
end

-- The list of who does not give the loot closes by itself when all is given.
function Desk:settle(now)
    local night, open = self.night, false
    if self.list.mode ~= "boss" or night:gives() then
        self.closesAt = nil
        return
    end
    local boss = night:lastBoss() or night:lastBoss(true)
    for _, piece in ipairs(boss and night:pieces(boss.id) or {}) do
        open = open or piece.state == "N"
    end
    self.closesAt = not open and (self.closesAt or now + rest) or nil
    if self.closesAt and now >= self.closesAt then
        self.closesAt = nil
        self.list:close()
    end
end

function Desk:hide()
    self.roll:hide()
    self.list:close()
    self.picker:close()
    self.quietUntil, self.popup = nil, self.night.popup
    if self.strip then
        self.strip:Hide()
    end
end

--- Whether one of the windows is on the screen.
function Desk:shown()
    for _, frame in pairs({ self.roll.frame, self.roll.strip, self.list.frame, self.picker.frame, self.strip }) do
        if frame:IsShown() then
            return true
        end
    end
    return false
end

-- Master Loot --------------------------------------------------------------------------------

local function buildStrip(self)
    local strip = Kit.window(480, nil, function()
        self.quietUntil = (self.core.platform:time() or 0) + pause
        self.strip:Hide()
    end)
    strip:SetHeight(76)
    strip.close:ClearAllPoints()
    strip.close:SetPoint("RIGHT", -12, 0)
    strip.medal = Kit.medal(strip.panel, 50)
    strip.medal:SetPoint("LEFT", 14, 0)
    strip.medal:set(nil)
    strip.title = Kit.text(strip.panel, 15, colors.warn, "LEFT")
    strip.title:SetPoint("TOPLEFT", 74, -16)
    strip.title:SetWordWrap(false)
    strip.note = Kit.text(strip.panel, 12, colors.soft, "LEFT")
    strip.note:SetPoint("TOPLEFT", 74, -38)
    strip.button = Kit.button(strip.panel, "primary", 34, 14, function()
        if not addon.LootGroup.askMaster(self.core.platform) then
            self.failed = true
        end
        self.askedAt = self.core.platform:time()
        self:alert()
    end)
    strip.button:SetWidth(96)
    strip.button:SetPoint("RIGHT", -44, 0)
    strip.place = addon.GuideWindow.movable(strip, strip.panel, {
        saved = function(create)
            return self:saved("alert", create)
        end,
        x = 0,
        below = 130,
    })
    strip:Hide()
    self.strip = strip
end

--- The strip for a raid with reserves whose loot the game would share by itself.
function Desk:alert()
    local platform = self.core.platform
    local now = platform:time() or 0
    local problem, lead
    if self.core:ready() and not platform:inCombat() and now >= (self.quietUntil or 0) then
        problem, lead = self.night:problem()
    end
    if not problem then
        self.failed, self.askedAt = nil, nil
        if self.strip then
            self.strip:Hide()
        end
        return
    end
    if not self.strip then
        buildStrip(self)
    end
    local strip = self.strip
    -- Asked and still off: the client did not take it from us.
    local failed = self.failed or self.askedAt and now - self.askedAt > 5
    local button = problem == "off" and lead == true and not failed
    strip.title:SetText(problem == "low" and texts.lowTitle or texts.offTitle)
    strip.note:SetText(
        problem == "low" and texts.lowText
            or failed and texts.offFailed
            or lead and texts.offText
            or texts.offAsk
    )
    strip.button:SetShown(button)
    strip.button.label:SetText(texts.on)
    strip.title:SetPoint("RIGHT", button and -148 or -44, 0)
    strip.note:SetPoint("RIGHT", button and -148 or -44, 0)
    if not strip:IsShown() then
        strip.place()
        strip:Show()
    end
end

--- At every beat of the client.
function Desk:tick()
    self:alert()
    if self.night.popup ~= self.popup or self.roll.face or self.list.wanted or self.night.roll then
        self:refresh()
    end
end
