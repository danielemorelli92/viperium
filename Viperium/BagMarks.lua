local _, addon = ...
-- An arrow on the pieces of the bags to put on now: one for each place of the
-- character, the same as Equipaggiamento, in the bags of the game. The client's
-- buttons are only read: the arrows are frames of ours, made outside and put on the
-- buttons, and nothing is written on those. Not with the joystick, whose navigation
-- follows what is in the client's windows.
local Theme = addon.Theme
local Marks = {}
Marks.__index = Marks
addon.BagMarks = Marks

local SIZE, PERIOD = 18, 0.5

-- The windows of the bags: the one that holds them all and those of each.
local function windows(api)
    local list = {}
    local all, each = api.ContainerFrameCombinedBags, api.ContainerFrameContainer
    for _, window in
        ipairs(type(each) == "table" and type(each.ContainerFrames) == "table" and each.ContainerFrames or {})
    do
        list[#list + 1] = window
    end
    if type(all) == "table" then
        list[#list + 1] = all
    end
    return list
end

function Marks:wanted()
    local core = self.core
    return core.settings.bagMarks ~= false
        and not addon.releaseBlocked
        and core:ready()
        and not addon.GameWindows.gamepad(core.platform)
end

-- What the arrows depend on.
function Marks:stamp()
    local service = self.core.upgrades
    return ("%d:%d:%d:%s"):format(
        service.personalRevision or 0,
        service.bagRevision or 0,
        service.arrivalRevision or 0,
        tostring(service.chosenProfile)
    )
end

--- The pieces to put on, { id, link }. To be run in slices.
function Marks:read()
    local builds, list = addon.GearBeside.builds(self.core), {}
    if builds then
        addon.breathe()
        for _, row in ipairs((addon.OwnedGear.toWear(self.core, builds.selection))) do
            list[#list + 1] = row.item
        end
    end
    return list
end

-- The buttons of a window that hold an item: button, bag, slot.
local function buttons(platform, window)
    local list = {}
    if type(window.EnumerateValidItems) ~= "function" then
        return list
    end
    pcall(function()
        for _, button in window:EnumerateValidItems() do
            local bag, slot = platform:plain(button:GetBagID()), platform:plain(button:GetID())
            if type(bag) == "number" and type(slot) == "number" then
                list[#list + 1] = { button = button, bag = bag, slot = slot }
            end
        end
    end)
    return list
end

--- Puts an arrow on each piece, where it is now: on one alone of two equal ones.
function Marks:paint()
    local platform = self.core.platform
    local container = platform.api.C_Container
    local used, left = 0, {}
    for index, item in ipairs(self:wanted() and self.list or {}) do
        left[index] = item
    end
    for _, window in ipairs(#left > 0 and self.windows or {}) do
        if window:IsShown() then
            for _, place in ipairs(buttons(platform, window)) do
                local held = container
                    and platform:read(container.GetContainerItemInfo, place.bag, place.slot)
                local id = type(held) == "table" and platform:plain(held.itemID)
                local link = id and platform:plain(held.hyperlink)
                for index, item in ipairs(id and left or {}) do
                    if addon.EquipmentChoices.same(item, { id = id, link = link }) then
                        table.remove(left, index)
                        used = used + 1
                        local mark = self.marks[used] or Theme.betterMark(UIParent, SIZE)
                        self.marks[used] = mark
                        mark:SetParent(place.button)
                        mark:ClearAllPoints()
                        mark:SetPoint("BOTTOMRIGHT", place.button, "BOTTOMRIGHT", 2, -1)
                        mark:SetFrameLevel((place.button:GetFrameLevel() or 1) + 5)
                        mark:Show()
                        break
                    end
                end
            end
        end
    end
    for index = used + 1, #self.marks do
        self.marks[index]:Hide()
    end
end

-- While a bag is open: what is to be put on is read again when something changed,
-- never in a fight, where the arrows only follow their pieces.
function Marks:look()
    local open = false
    for _, window in ipairs(self.windows) do
        open = open or window:IsShown()
    end
    if not open then
        self.clock:Hide()
        return
    end
    if self:wanted() then
        local stamp = self:stamp()
        if
            self.at ~= stamp
            and not self.core.platform:inCombat()
            and not self.core.slices:busy("bagMarks")
        then
            self.core.slices:run("bagMarks", function()
                return self:read()
            end, function(list)
                self.list, self.at = list, stamp
                self:paint()
            end)
        end
    end
    if self.moved then
        self.moved = false
        self:paint()
    end
end

--- Follows the windows of the bags, once; `before` is what an earlier call gave.
function Marks.attach(ui, before)
    if before and before.attached then
        return before
    end
    local core = ui.core
    local platform = core.platform
    local api = platform.api
    local self = setmetatable({ core = core, marks = {}, list = {}, windows = {} }, Marks)
    if addon.GameWindows.gamepad(platform) or type(api.hooksecurefunc) ~= "function" then
        return self
    end
    local function moved()
        self.moved = true
        self.clock:Show()
    end
    for _, window in ipairs(windows(api)) do
        if type(window) == "table" and type(window.UpdateItems) == "function" then
            self.windows[#self.windows + 1] = window
            platform:read(api.hooksecurefunc, window, "UpdateItems", moved)
            self.attached = true
        end
    end
    if self.attached then
        self.clock = CreateFrame("Frame", nil, UIParent)
        self.clock:Hide()
        self.clock.since = 0
        self.clock:SetScript("OnUpdate", function(clock, elapsed)
            clock.since = clock.since + elapsed
            if self.moved or clock.since >= PERIOD then
                clock.since = 0
                self:look()
            end
        end)
    end
    return self
end
