local _, addon = ...
local L, Widgets = addon.L, addon.Widgets
local View = {}
View.__index = View
addon.UpgradeView = View

local pageSize = 7

local function button(parent, label, width, x, y, handler)
    local control = Widgets.button(parent, label, width, handler)
    control:SetPoint("TOPLEFT", x, y)
    return control
end

local function label(parent, y)
    local output = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    output:SetPoint("TOPLEFT", 0, y)
    output:SetPoint("TOPRIGHT", -8, y)
    output:SetJustifyH("LEFT")
    output:SetJustifyV("TOP")
    return output
end

function View.new(core, parent, heading, order)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -9)
    pane:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -22, 16)
    local self =
        setmetatable({ core = core, pane = pane, screen = "compare", page = 1, openOrder = order }, View)
    button(pane, L.upgradeCompare, 125, 0, 0, function()
        self:compare(self.query or "")
    end)
    button(pane, L.upgradeArtisans, 143, 132, 0, function()
        self:load("offers")
    end)
    button(pane, L.upgradeRecent, 145, 282, 0, function()
        self:load("crafts")
    end)

    self.tip = label(pane, -35)
    self.input = CreateFrame("EditBox", nil, pane, "InputBoxTemplate")
    self.input:SetPoint("TOPLEFT", 5, -59)
    self.input:SetSize(275, 22)
    self.input:SetAutoFocus(false)
    self.input:SetMaxLetters(220)
    self.input:SetScript("OnEnterPressed", function(field)
        field:ClearFocus()
        self:compare(field:GetText(), nil, self.recipient)
    end)
    self.compareButton = button(pane, L.upgradeCompare, 112, 288, -57, function()
        self:compare(self.input:GetText(), nil, self.recipient)
    end)
    self.compareButton:ClearAllPoints()
    self.compareButton:SetPoint("TOPRIGHT", -4, -57)
    self.input:SetPoint("TOPRIGHT", self.compareButton, "TOPLEFT", -9, -2)
    self.body = label(pane, -88)
    self.orderButton = button(pane, L.craftPersonalWith, 155, 0, -296, function()
        if self.offer and self.core.upgrades:canOrder(self.offer) then
            self.openOrder(self.offer)
        end
    end)

    self.effectButton = button(pane, L.upgradeEffects, 147, 166, -296, function()
        self.effectPage = ((self.effectPage or 0) + 1) % (self.effectPages + 1)
        self:refresh()
    end)

    self.rows = {}
    for index = 1, pageSize do
        self.rows[index] = button(pane, "", 414, 0, -62 - (index - 1) * 31, function()
            local entry = self.visible[index]
            if not entry then
                return
            end
            if self.screen == "offers" then
                self:compare(tostring(entry.item), entry)
            elseif self.screen == "crafts" then
                self.recipientItem = entry
                self:load("recipients")
            elseif self.screen == "recipients" then
                self:compare(self.recipientItem.link, nil, entry)
            end
        end)
        addon.Widgets.span(self.rows[index], pane, 0, -62 - (index - 1) * 31, 4)
    end
    self.previous = button(pane, L.membersPrevious, 91, 0, -284, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.next = button(pane, L.membersNext, 91, 185, -284, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.count = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.count:SetPoint("TOPLEFT", 111, -289)
    return self
end

function View:switch(screen)
    if screen ~= self.screen then
        self.entries, self.offerScan, self.pending = nil, nil, nil
    end
    self.screen, self.page = screen, 1
    self:refresh()
end

function View:load(screen)
    self.lastRevision, self.nextRefresh = nil, nil
    self:switch(screen)
end

function View:compare(input, offer, recipient)
    self.query, self.offer, self.recipient = addon.trim(input or ""), offer, recipient
    self.effectPage = 0
    self.input:SetText(self.query)
    self.lastRevision, self.nextRefresh = nil, nil
    self:switch("compare")
end

local function points(result)
    if result.delta > 0 then
        return L.upgradePositive
    end
    if result.delta < 0 then
        return L.upgradeNegative
    end
    return L.upgradeEqual
end

local function bagDetails(result)
    local bag = result.bag
    local slot = result.item.bagKind == "reagent" and L.upgradeReagentBag
        or L.upgradeNormalBag:format(bag.ordinal)
    local name = bag.name and Widgets.display(bag.name) or bag.id and L.craftUnknown:format(bag.id) or L.none
    local lines = {
        Widgets.display(result.item.name),
        L.upgradeSlot:format(slot),
        L.upgradeBagSummary:format(result.delta, result.baseline, result.value),
        L.upgradeReplaces:format(name),
    }
    if bag.used then
        lines[#lines + 1] = L.upgradeBagUsed:format(bag.used)
        if bag.used > result.value then
            lines[#lines + 1] = L.upgradeBagOccupied
        end
    end
    if result.partial then
        lines[#lines + 1] = L.upgradeBagIncomplete
    end
    return table.concat(lines, "\n")
end

function View:details()
    self.result, self.effectLines, self.effectPages = nil, nil, nil
    if not self.query or self.query == "" then
        if self.recipient then
            return L.upgradeMember:format(Widgets.display(self.recipient.member)) .. "\n" .. L.upgradeInput
        end
        return L.upgradeInstructions
    end
    local result, issue = self.core.upgrades:compare(self.query, self.recipient and self.recipient.guid)
    self.result = result
    if not result then
        return L[issue or "upgradeNotComparable"]
    end
    if result.metric == "capacity" then
        return bagDetails(result)
    end
    self.effectLines = self:effects(result)
    self.effectPages = math.ceil(#self.effectLines / 8)
    local lines = {
        Widgets.display(result.item.name),
        self.recipient and L.upgradeMember:format(Widgets.display(self.recipient.member))
            or L.upgradeSlot:format(L.equipmentSlots[result.slot] or result.slot),
        L.upgradeSummary:format(points(result), result.delta, result.baseline, result.value),
    }
    local replacements = {}
    for _, slot in ipairs(result.replace) do
        local item = result.equipped[slot]
        if item then
            replacements[#replacements + 1] = Widgets.display(item.name)
        end
    end
    lines[#lines + 1] =
        L.upgradeReplaces:format(#replacements > 0 and table.concat(replacements, " + ") or L.none)
    if result.item.speed then
        local old = result.equipped[result.slot]
        lines[#lines + 1] = L.upgradeSpeed:format(
            result.item.speed,
            old and old.speed and ("%.2f"):format(old.speed) or L.none
        )
    end
    local stats = {}
    for stat, change in pairs(result.changes) do
        if math.abs(change.points) > 0.005 then
            stats[#stats + 1] = { stat = stat, change = change }
        end
    end
    table.sort(stats, function(a, b)
        if math.abs(a.change.points) ~= math.abs(b.change.points) then
            return math.abs(a.change.points) > math.abs(b.change.points)
        end
        return a.stat < b.stat
    end)
    for i = 1, math.min(#stats, 6) do
        local row = stats[i]
        lines[#lines + 1] =
            L.upgradeStat:format(L.upgradeStats[row.stat], row.change.delta, row.change.points)
    end
    if #stats > 6 then
        lines[#lines + 1] = L.upgradeAdditionalStats:format(#stats - 6)
    end
    if result.observedAt then
        lines[#lines + 1] = L.profileObserved:format(date(L.profileDateFormat, result.observedAt))
    end
    lines[#lines + 1] = L.upgradeModel:format(addon.Upgrade.version)
    if result.partial then
        lines[#lines + 1] = L.upgradePartial
    end
    return table.concat(lines, "\n")
end

function View:effects(result)
    local lines = {}
    local function append(item, equipped)
        local block = {}
        if item.upgradeRank then
            block[#block + 1] = L.upgradeRank:format(item.upgradeRank.current, item.upgradeRank.maximum)
        end
        for _, effect in ipairs(item.effects or {}) do
            block[#block + 1] = L.upgradeEffectKind[effect.kind]:format(Widgets.display(effect.text))
        end
        local keys = {}
        for key in pairs(item.enchantStats or {}) do
            keys[#keys + 1] = key
        end
        table.sort(keys)
        for _, key in ipairs(keys) do
            block[#block + 1] = L.upgradeEnchantStat:format(L.upgradeStats[key], item.enchantStats[key])
        end
        if #block > 0 then
            local heading = equipped and L.upgradeEffectEquipped or L.upgradeEffectCandidate
            lines[#lines + 1] = heading:format(Widgets.display(item.name))
            for _, value in ipairs(block) do
                lines[#lines + 1] = value
            end
        end
    end
    append(result.item, false)
    for _, slot in ipairs(result.replace) do
        local old = result.equipped[slot]
        if old then
            append(old, true)
        end
        if result.temporary[slot] then
            lines[#lines + 1] = L.upgradeTemporary:format(L.equipmentSlots[slot])
        end
    end
    local platform = self.core.platform
    local items = platform.api.C_Item
    for _, set in ipairs(result.sets) do
        local name = items and platform:read(items.GetItemSetInfo, set.id)
        name = addon.Profile.validText(name, 160) and Widgets.display(name)
            or L.upgradeNamedSet:format(set.id)
        local format = set.complete and L.upgradeSetComplete or L.upgradeSetPartial
        lines[#lines + 1] = format:format(name, set.before, set.after)
    end
    return lines
end

function View:read()
    if self.source ~= self.core.upgrades or self.screen ~= "offers" then
        self.offerScan = nil
    end
    self.source = self.core.upgrades
    self.lastRevision, self.lastBagRevision = self.source.revision, self.source.bagRevision
    local now = self.core.platform:time() or 0
    self.nextRefresh = now + 4
    if self.screen == "compare" then
        self.text = self:details()
        self.orderable = self.offer and self.result and self.source:canOrder(self.offer)
        self.effectPage = math.min(self.effectPage or 0, self.effectPages or 0)
        return
    elseif self.screen == "offers" then
        local rows, pending
        self.offerScan, rows, pending = self.source:offersChunk(self.offerScan)
        if rows then
            self.entries, self.pending = rows, pending
        else
            self.pending = 1
            self.nextRefresh = now + 0.5
        end
    elseif self.screen == "recipients" then
        local pending
        self.entries, pending = self.source:recipientStatus(self.recipientItem.link)
        self.pending = pending and 1 or 0
        self.nextRefresh = now + 0.5
    else
        self.entries = self.source.crafted
    end
end

function View:refreshList()
    local entries = self.entries or {}
    local pages = math.max(1, math.ceil(#entries / pageSize))
    self.page = math.max(1, math.min(self.page, pages))
    self.visible = {}
    local prompt = L.upgradeListTitles[self.screen]
    if #entries == 0 then
        prompt = (self.screen == "offers" or self.screen == "recipients")
                and self.pending
                and self.pending > 0
                and L.upgradeLoading
            or L.upgradeEmpty
    end
    self.tip:SetText(prompt)
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    self.count:SetText(L.membersPage:format(self.page, pages))
    for index, control in ipairs(self.rows) do
        local entry = entries[(self.page - 1) * pageSize + index]
        self.visible[index] = entry
        if entry then
            local comparison = entry.comparison
            if self.screen == "offers" then
                local format = comparison.metric == "capacity" and L.upgradeBagOfferRow or L.upgradeOfferRow
                control:SetText(
                    format:format(
                        Widgets.display(comparison.item.name),
                        Widgets.display(entry.member),
                        comparison.delta
                    )
                )
            elseif self.screen == "recipients" then
                control:SetText(
                    L.upgradeRecipientRow:format(
                        Widgets.display(entry.member),
                        comparison.gearLevel and ("%.0f"):format(comparison.gearLevel) or L.none,
                        comparison.delta
                    )
                )
            else
                local item = self.source:resolve(entry.link, false)
                control:SetText(Widgets.display(item and item.name or L.craftUnknown:format(entry.id)))
            end
        end
        control:SetShown(entry ~= nil)
    end
end

function View:refresh()
    local ready, service = self.core:verified(), self.core.upgrades
    local now = self.core.platform:time() or 0
    local compare = ready and self.screen == "compare"
    self.input:SetShown(compare)
    self.compareButton:SetShown(compare)
    self.body:SetShown(compare)
    local bagChanged = self.lastBagRevision ~= service.bagRevision
    local comparingBag = self.text == L.upgradeBagUnknown
        or self.text == L.upgradeBagFamily
        or (self.result and self.result.metric == "capacity")
    local bagPage = self.screen == "offers" or (compare and comparingBag)
    local weaponPage = compare and self.result and self.result.item.weapon
    if not ready then
        self.tip:SetText(L.craftWaitingRoster)
    elseif
        self.source ~= service
        or self.lastRevision ~= service.revision
        or (bagChanged and bagPage)
        or (
            now >= (self.nextRefresh or 0)
            and (
                (self.screen == "offers" or self.screen == "recipients") and (self.pending or 0) > 0
                or self.screen == "compare" and self.text == L.upgradeLoading
                or weaponPage
            )
        )
    then
        self:read()
    end
    self.orderButton:SetShown(compare and self.orderable == true)
    self.effectButton:SetShown(compare and (self.effectPages or 0) > 0)
    self.previous:SetShown(ready and not compare)
    self.next:SetShown(ready and not compare)
    self.count:SetShown(ready and not compare)
    if compare then
        self.tip:SetText(L.upgradeInput)
        if (self.effectPage or 0) > 0 then
            local from = 1 + (self.effectPage - 1) * 8
            local lines = table.concat(self.effectLines, "\n", from, math.min(#self.effectLines, from + 7))
            self.tip:SetText(L.upgradeEffectPage:format(self.effectPage, self.effectPages))
            self.body:SetText(lines)
            self.effectButton:SetText(
                self.effectPage == self.effectPages and L.upgradeCompare or L.craftMoreDetails
            )
        else
            self.body:SetText(self.text or "")
            self.effectButton:SetText(L.upgradeEffects)
        end
    elseif ready then
        self:refreshList()
    end
    if not ready or compare then
        for _, row in ipairs(self.rows) do
            row:Hide()
        end
    end
end
