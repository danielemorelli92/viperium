local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
-- How a piece met in the game enters the list: a key while the pointer is on
-- it, a button in the dressing room and one under an item opened from the chat.
-- The tooltip of an item says the key, unless the player hides that row, and who
-- in the guild looks for it. While the list is hidden (Wishes.enabled) only what the
-- item is worth (GainTooltip), who makes it (MakersTooltip) and the reserves of a raid
-- are written on a tooltip, and the key given before is free again.
local Capture = {}
Capture.__index = Capture
addon.WishCapture = Capture

-- Taken once, and only when nothing else uses it.
Capture.default = "ALT-V"

function Capture.new(ui)
    return setmetatable({
        ui = ui,
        core = ui.core,
        gains = addon.GainTooltip.new(ui.core),
        reserves = addon.RaidReservesTooltip.new(ui.core),
        makers = addon.MakersTooltip.new(ui.core),
    }, Capture)
end

local function idOf(link)
    local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    return addon.isInteger(id, 1, 9999999) and id or nil
end

--- Whether an item goes on the character: only those have the row and the
--- buttons.
function Capture:wearable(id)
    local facts = id and addon.DungeonCatalogue.itemFacts(self.core.platform, id)
    return facts ~= nil and facts.invType ~= nil
end

local function shownItem(self, tooltip)
    if type(tooltip) ~= "table" or not tooltip.IsShown or not tooltip:IsShown() then
        return nil
    end
    local utility, platform = _G.TooltipUtil, self.core.platform
    local read = type(utility) == "table" and utility.GetDisplayedItem or tooltip.GetItem
    if type(read) ~= "function" then
        return nil
    end
    local ok, _, link, id = pcall(read, tooltip)
    if not ok then
        return nil
    end
    id = platform:plain(id)
    return addon.isInteger(id, 1, 9999999) and id or idOf(platform:plain(link))
end

-- The whole link of the item drawn on a tooltip: a suffix has its own statistics.
local function drawnLink(self, tooltip, data)
    local platform, utility = self.core.platform, _G.TooltipUtil
    local read = type(utility) == "table" and utility.GetDisplayedItem or tooltip.GetItem
    local ok, _, link
    if type(read) == "function" then
        ok, _, link = pcall(read, tooltip)
    end
    link = ok and platform:plain(link) or platform:plain(data.hyperlink)
    return type(link) == "string" and link or nil
end

--- The key: saves the item under the pointer.
function Capture:press()
    local id = shownItem(self, _G.GameTooltip) or shownItem(self, _G.ItemRefTooltip)
    if not id or not self:wearable(id) then
        Widgets.printLine(L.wish.noItem)
        return
    end
    self.ui:wishes():want(id)
end

-- Takes back the keys of the list, now that it is hidden: a key that does
-- nothing would only be missing somewhere else. Shown again, the list gives its
-- key once more.
local function unbind(settings, owner)
    local read, action, set = _G.GetBindingKey, _G.GetBindingAction, _G.SetBinding
    if type(settings.wishKeys) ~= "table" or not settings.wishKeys[owner] then
        return
    end
    settings.wishKeys[owner] = nil
    local keys, freed = { read("VIPERIUM_WISH") }, false
    if not keys[1] and action(Capture.default) == "VIPERIUM_WISH" then
        keys[1] = Capture.default
    end
    for _, key in ipairs(keys) do
        freed = set(key) and true or freed
    end
    if freed then
        _G.SaveBindings(_G.GetCurrentBindingSet())
    end
end

--- Gives the key once to each character, when it is free.
function Capture:bind()
    local settings, owner = self.core.settings, self.core.character
    local read, action, set, save, current =
        _G.GetBindingKey, _G.GetBindingAction, _G.SetBinding, _G.SaveBindings, _G.GetCurrentBindingSet
    if
        not (settings and owner and read and action and set and save and current)
        or self.core.platform:read(_G.InCombatLockdown) ~= false
    then
        return false
    end
    if not addon.Wishes.enabled then
        unbind(settings, owner)
        return true
    end
    settings.wishKeys = type(settings.wishKeys) == "table" and settings.wishKeys or {}
    if not settings.wishKeys[owner] then
        settings.wishKeys[owner] = true
        local taken = action(Capture.default)
        if
            not read("VIPERIUM_WISH")
            and (taken == nil or taken == "")
            and set(Capture.default, "VIPERIUM_WISH")
        then
            save(current())
        end
    end
    return true
end

-- The rows on a tooltip -------------------------------------------------------

function Capture:describe(tooltip, id)
    local core = self.core
    if addon.releaseBlocked or not core:ready() or not self:wearable(id) then
        return
    end
    local wishes, gold, green = core.wishes, colors.goldTitle, colors.successText
    local text, key = colors.text, addon.WishParts.key()
    if wishes:get(id) then
        tooltip:AddLine(L.wish.inList, green[1], green[2], green[3])
    elseif key and core.settings.wishRow ~= false and not addon.ItemSteps.owned(core, id) then
        tooltip:AddDoubleLine(L.wish.want, key, gold[1], gold[2], gold[3], text[1], text[2], text[3])
    end
    local seekers = wishes:seekers(id)
    if #seekers > 0 then
        tooltip:AddDoubleLine(
            L.wish.seekers,
            addon.WishParts.names(seekers, 3),
            gold[1],
            gold[2],
            gold[3],
            text[1],
            text[2],
            text[3]
        )
    end
end

function Capture:hookTooltip()
    local processor, kinds = _G.TooltipDataProcessor, _G.Enum and _G.Enum.TooltipDataType
    if type(processor) ~= "table" or not processor.AddTooltipPostCall or not kinds or not kinds.Item then
        return
    end
    processor.AddTooltipPostCall(kinds.Item, function(tooltip, data)
        if tooltip ~= _G.GameTooltip and tooltip ~= _G.ItemRefTooltip then
            return
        end
        local id = self.core.platform:plain(type(data) == "table" and data.id or nil)
        if addon.isInteger(id, 1, 9999999) then
            local listed = addon.Wishes.enabled
            if listed then
                addon.guard(self.describe, self, tooltip, id)
            end
            addon.guard(self.gains.describe, self.gains, tooltip, drawnLink(self, tooltip, data), id)
            addon.guard(self.makers.describe, self.makers, tooltip, id)
            addon.guard(self.reserves.describe, self.reserves, tooltip, id)
            if listed and tooltip == _G.ItemRefTooltip then
                addon.guard(self.showLink, self, id)
            end
        end
    end)
end

-- The buttons -------------------------------------------------------------------

local function wantButton(self, parent, width)
    local button
    button = Theme.actionButton(parent, "primary", L.wish.want, width, function()
        if self.core.wishes:get(button.id) then
            self.ui:wishes():drop(button.id)
        else
            self.ui:wishes():want(button.id)
        end
        button.show(button.id)
    end, 26)
    function button.show(id)
        button.id = id
        local able = id ~= nil and not addon.releaseBlocked and self.core:ready() and self:wearable(id)
        button:SetShown(able)
        if able then
            local listed = self.core.wishes:get(id) ~= nil
            Theme.setText(button, listed and L.wish.drop or L.wish.want)
            Theme.styleButton(button, listed and "secondary" or "primary")
        end
    end
    return button
end

--- Under an item opened from a link of the chat.
function Capture:showLink(id)
    local tip = _G.ItemRefTooltip
    if addon.GameWindows.gamepad(self.core.platform) then
        return
    end
    if not self.link then
        self.link = wantButton(self, tip, 120)
        self.link:SetPoint("TOPLEFT", tip, "BOTTOMLEFT", 4, -2)
        self.link:SetPoint("TOPRIGHT", tip, "BOTTOMRIGHT", -4, -2)
        -- The same window shows quests and spells too.
        tip:HookScript("OnTooltipCleared", function()
            self.link:Hide()
        end)
    end
    self.link.show(id)
end

--- In the dressing room, at the feet of the character: the last piece tried.
function Capture:tried(id)
    local frame = _G.DressUpFrame
    if type(frame) ~= "table" or not frame.IsShown or not frame:IsShown() then
        return
    elseif addon.GameWindows.gamepad(self.core.platform) then
        -- Nothing of ours inside a window of the client (docs/ADDON-RULES.md).
        return
    end
    if not self.dress then
        local bar = CreateFrame("Frame", nil, frame)
        bar:SetPoint("BOTTOMLEFT", 14, 34)
        bar:SetPoint("BOTTOMRIGHT", -16, 34)
        bar:SetHeight(40)
        bar:SetFrameLevel((frame:GetFrameLevel() or 1) + 20)
        bar.icon = addon.WishParts.icon(bar, 36)
        bar.icon:SetPoint("LEFT", 2, 0)
        bar.button = wantButton(self, bar, 100)
        bar.button:SetPoint("RIGHT", -2, 0)
        bar.name = Theme.textLine(bar, "body", colors.text)
        bar.name:SetPoint("LEFT", 46, 0)
        bar.name:SetPoint("RIGHT", bar.button, "LEFT", -8, 0)
        frame:HookScript("OnHide", function()
            bar:Hide()
        end)
        self.dress = bar
    end
    local bar = self.dress
    bar.button.show(id)
    bar:SetShown(bar.button:IsShown())
    if bar:IsShown() then
        bar.icon:set(id)
        Theme.setText(bar.name, addon.WishParts.name(self.core, id))
        bar.name:SetTextColor(unpack(addon.WishParts.quality(id)))
    end
end

function Capture:hookDressUp()
    local platform = self.core.platform
    local function hook(method, find)
        if type(_G.hooksecurefunc) == "function" and type(_G[method]) == "function" then
            platform:read(_G.hooksecurefunc, method, function(value)
                local id = find(value)
                if id then
                    addon.guard(self.tried, self, id)
                end
            end)
        end
    end
    hook("DressUpItemLink", function(link)
        return idOf(platform:plain(link))
    end)
    hook("DressUpItemLocation", function(location)
        local id = _G.C_Item and _G.C_Item.GetItemID and platform:read(_G.C_Item.GetItemID, location)
        return addon.isInteger(id, 1, 9999999) and id or nil
    end)
end

--- Once for each session, when the interface is there.
function Capture:attach()
    if self.attached then
        return
    end
    self.attached = true
    self:hookTooltip()
    if addon.Wishes.enabled then
        self:hookDressUp()
    end
end

--- The key waits for the end of a fight; who makes what is read a slice at a time.
function Capture:tick()
    if self.attached and not self.bound and self.core:ready() then
        self.bound = self:bind()
    end
    addon.guard(self.makers.step, self.makers)
end

function Capture:hide()
    for _, frame in pairs({ self.link, self.dress }) do
        frame:Hide()
    end
end
