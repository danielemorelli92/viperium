local _, addon = ...
-- The drawer under the loot: the item chosen beside the one worn, what it changes
-- and the way to the full comparison.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Catalogue, Loot = addon.DungeonCatalogue, addon.DungeonLoot
local View = addon.DungeonLootView
local ui = View.ui

local function drawerItem(drawer, caption)
    local side = CreateFrame("Button", nil, drawer)
    side:SetHeight(54)
    side.back = Theme.rectangle(side, colors.frame, "BORDER")
    side.back:SetSize(46, 46)
    side.back:SetPoint("LEFT", 0, 0)
    Widgets.itemIcon(side, 42, 2)
    side.caption = Theme.text(side, "meta", colors.muted)
    side.name = Theme.text(side, "body", colors.text)
    side.slot = Theme.text(side, "meta", colors.muted)
    for index, line in ipairs({ side.caption, side.name, side.slot }) do
        line:SetPoint("TOPLEFT", 56, -2 - (index - 1) * 17)
        line:SetPoint("RIGHT", 0, 0)
        line:SetWordWrap(false)
    end
    Theme.setText(side.caption, caption or "")
    return side
end

function View:buildDrawer()
    local drawer = CreateFrame("Frame", nil, self.loot)
    drawer:SetPoint("BOTTOMLEFT", 1, 1)
    drawer:SetPoint("BOTTOMRIGHT", -1, 1)
    drawer:SetHeight(ui.drawerHeight)
    drawer:SetFrameLevel((self.loot:GetFrameLevel() or 1) + 6)
    drawer:EnableMouse(true)
    Theme.rectangle(drawer, Theme.hex("#101815")):SetAllPoints()
    Theme.outline(drawer, colors.frame)
    drawer.item = drawerItem(drawer)
    drawer.worn = drawerItem(drawer, L.dungeonLootWorn)
    drawer.divider = Theme.line(drawer.worn, "LEFT", colors.divider, 1, "ARTWORK", -12)
    drawer.close = Theme.iconButton(drawer, "close", L.upgradeDetailClose, 26, function()
        self:select(nil)
    end)
    drawer.close:SetPoint("TOPRIGHT", -8, -8)
    drawer.compare = Theme.actionButton(drawer, "secondary", L.dungeonLootCompare, 164, function()
        if self.selected then
            self.go.upgrade(self.selected.id)
        end
    end, 30)
    drawer.compare:SetPoint("BOTTOMRIGHT", -12, 9)
    drawer.wish = Theme.actionButton(drawer, "primary", L.wish.want, 92, function()
        local wishes, id = self.core.wishes, self.selected and self.selected.id
        if id then
            self.go.wish(id)
            drawer.wish:SetShown(wishes:get(id) == nil)
        end
    end, 26)
    drawer.wish:SetPoint("TOPRIGHT", -42, -8)
    drawer.gain = Theme.text(drawer, "body", colors.successText)
    drawer.gain:SetJustifyH("RIGHT")
    drawer.gain:SetWordWrap(false)
    drawer.stats = {}
    drawer:Hide()
    self.drawer = drawer
end

-- The largest differences of a comparison, as many as asked.
local function statChanges(result, limit)
    local rows = {}
    for key, change in pairs(result.changes or {}) do
        if L.upgradeStats[key] and type(change.delta) == "number" and change.delta ~= 0 then
            rows[#rows + 1] = { label = L.upgradeStats[key], value = change.delta }
        end
    end
    table.sort(rows, function(a, b)
        if math.abs(a.value) ~= math.abs(b.value) then
            return math.abs(a.value) > math.abs(b.value)
        end
        return a.label < b.label
    end)
    for index = #rows, limit + 1, -1 do
        rows[index] = nil
    end
    return rows
end

-- The comparison behind the drawer: the one that made the item an upgrade,
-- or a new one for the active build.
function View:comparison(id)
    local value = self.upgrades.values[id]
    if value then
        return value.comparisonResult
    end
    local service, member = self.core.upgrades, self.upgrades:member()
    if not service or not member then
        return nil, "upgradeNoEquipment"
    end
    local loadout = self.upgrades:currentBuilds(service, member)
    loadout = loadout and (loadout.loadout or loadout.active)
    if not loadout then
        return nil, "upgradeNoEquipment"
    end
    return service:measure(id, loadout)
end

function View:layoutDrawer()
    local drawer, item = self.drawer, self.selected
    drawer:SetShown(item ~= nil)
    if not item or not self.lootWidth then
        return
    end
    local wearable = item.facts and item.facts.invType ~= nil
    local core, wishes = self.core, self.core.wishes
    local wanted = wearable
        and addon.Wishes.enabled
        and self.go.wish ~= nil
        and wishes ~= nil
        and not wishes:get(item.id)
        and not addon.ItemSteps.owned(core, item.id)
    drawer.wish:SetShown(wanted and true or false)
    local side = math.floor((self.lootWidth - 70 - (wanted and 92 or 0)) / 2)
    drawer.item:ClearAllPoints()
    drawer.item:SetPoint("TOPLEFT", 12, -10)
    drawer.item:SetWidth(side)
    drawer.worn:ClearAllPoints()
    drawer.worn:SetPoint("TOPLEFT", 12 + side + 24, -10)
    drawer.worn:SetWidth(side - 24)
    Widgets.setItem(drawer.item, item.id)
    drawer.item.back:SetColorTexture(unpack(self:showName(drawer.item.name, item.id)))
    Theme.setText(
        drawer.item.caption,
        L.dungeonLootFrom:format(Widgets.display(Catalogue.sourceName(item.group)))
    )
    Theme.setText(drawer.item.slot, View.detail(item))
    local result, problem
    if wearable then
        result, problem = self:comparison(item.id)
    end
    self.drawerPending = problem == "upgradeLoading" or problem == "upgradeNoEquipment"
    self:showWorn(result)
    if not result then
        drawer.item:SetWidth(self.lootWidth - 58 - (wanted and 92 or 0))
    end
    local value, x = self.upgrades.values[item.id], 14
    -- Without a result a small drawer spends the line on the reason.
    local compare = wearable
        and addon.pageAvailable("upgrades")
        and (result ~= nil or value ~= nil or self.drawerPending or not self.compact)
    drawer.compare:SetShown(compare and true or false)
    local gain, color
    if value then
        local P = addon.ComparisonPresentation
        gain = self.compact and P.brief(value) or P.worth(value)
        gain = gain and (self.compact and gain or L.dungeonLootForYou:format(gain))
        local note = Loot.note(value, self.upgrades.builds and self.upgrades.builds.second ~= nil)
        if value.kind == "role" then
            gain = note
        elseif note then
            gain = gain and gain .. " · " .. note or note
        end
        color = Loot.soft(value) and colors.goldTitle or colors.successText
    elseif not wearable then
        gain = L.dungeonLootNotWorn
    else
        gain = result and L.dungeonLootNoGain or L[problem] or L.upgradeLoading
    end
    Theme.setText(drawer.gain, gain or "")
    drawer.gain:SetTextColor(unpack(color or colors.muted))
    drawer.gain:ClearAllPoints()
    if compare then
        drawer.gain:SetPoint("RIGHT", drawer.compare, "LEFT", -12, 0)
    else
        drawer.gain:SetPoint("BOTTOMRIGHT", -14, 16)
    end
    -- A long reason is cut inside the drawer, not drawn over the list.
    drawer.gain:SetWidth(math.max(1, self.lootWidth - (compare and drawer.compare:GetWidth() + 40 or 28)))
    -- Differences fill the line up to the verdict.
    local limit = self.lootWidth - (compare and 190 or 14) - math.ceil(Theme.textWidth(drawer.gain, 7)) - 14
    local used = 0
    for _, change in ipairs(result and not self.compact and statChanges(result, 4) or {}) do
        local label = drawer.stats[used + 1]
        if not label then
            label = Theme.text(drawer, "meta", colors.text)
            label:SetWordWrap(false)
            drawer.stats[used + 1] = label
        end
        local number = addon.ComparisonPresentation.number(change.value, 1, true)
        Theme.setText(label, number .. " " .. change.label)
        local width = math.ceil(Theme.textWidth(label, 6))
        if x + width > limit then
            break
        end
        label:SetTextColor(unpack(change.value > 0 and colors.successText or Theme.hex("#E79A86")))
        label:ClearAllPoints()
        label:SetPoint("BOTTOMLEFT", x, 18)
        label:Show()
        used, x = used + 1, x + width + 14
    end
    for index = used + 1, #drawer.stats do
        drawer.stats[index]:Hide()
    end
end

-- The item the comparison replaces, or the free slot.
function View:showWorn(result)
    local worn = self.drawer.worn
    worn:SetShown(result ~= nil)
    if not result then
        return
    end
    local slot = (result.replacementSlots or {})[1]
    local item = slot and result.equipped and result.equipped[slot]
        or result.bag and result.bag.id and result.bag
    Widgets.setItem(worn, item and item.id, item and item.link)
    local color = item and item.id and Theme.qualityColor(Theme.itemQuality(item.id)) or colors.muted
    worn.back:SetColorTexture(unpack(item and color or colors.divider))
    local name = addon.ComparisonPresentation.replaced(result)
    Theme.setText(worn.name, name == L.upgradeEmptySlot and L.equipmentNone or name)
    worn.name:SetTextColor(unpack(color))
    Theme.setText(worn.slot, slot and L.equipmentSlots[slot] or "")
end
