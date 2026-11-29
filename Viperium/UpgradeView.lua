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
        self:switch("compare")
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
        self:compare(field:GetText())
    end)
    self.compareButton = button(pane, L.upgradeCompare, 112, 288, -57, function()
        self:compare(self.input:GetText())
    end)
    self.body = label(pane, -88)
    self.orderButton = button(pane, L.craftPersonalWith, 155, 0, -296, function()
        if self.offer and self.core.upgrades:canOrder(self.offer) then
            self.openOrder(self.offer)
        end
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
    self.screen, self.page = screen, 1
    self:refresh()
end

function View:load(screen)
    self.lastRevision, self.nextRefresh = nil, nil
    self:switch(screen)
end

function View:compare(input, offer, recipient)
    self.query, self.offer, self.recipient = addon.trim(input or ""), offer, recipient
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

function View:details()
    if not self.query or self.query == "" then
        return L.upgradeInstructions
    end
    local result, issue
    if self.recipient then
        local member = self.core.roster.members[self.recipient.guid]
        if member then
            result, issue = self.core.upgrades:measure(self.query, self.core.upgrades:loadout(member))
        end
    else
        result, issue = self.core.upgrades:compare(self.query)
    end
    self.result = result
    if not result then
        return L[issue or "upgradeNotComparable"]
    end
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

function View:read()
    self.source = self.core.upgrades
    self.lastRevision = self.source.revision
    local now = self.core.platform:time() or 0
    self.nextRefresh = now + 4
    if self.screen == "compare" then
        self.text = self:details()
        self.orderable = self.offer and self.result and self.source:canOrder(self.offer)
        return
    elseif self.screen == "offers" then
        self.entries, self.pending = self.source:offers()
    elseif self.screen == "recipients" then
        self.entries = self.source:recipients(self.recipientItem.link)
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
        prompt = self.screen == "offers" and self.pending and self.pending > 0 and L.upgradeLoading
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
                control:SetText(
                    L.upgradeOfferRow:format(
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
    if not ready then
        self.tip:SetText(L.craftWaitingRoster)
    elseif
        self.source ~= service
        or self.lastRevision ~= service.revision
        or (
            now >= (self.nextRefresh or 0)
            and (
                self.screen == "offers" and (self.pending or 0) > 0
                or self.screen == "compare" and self.text == L.upgradeLoading
            )
        )
    then
        self:read()
    end
    self.orderButton:SetShown(compare and self.orderable == true)
    self.previous:SetShown(ready and not compare)
    self.next:SetShown(ready and not compare)
    self.count:SetShown(ready and not compare)
    if compare then
        self.tip:SetText(L.upgradeInput)
        self.body:SetText(self.text or "")
    elseif ready then
        self:refreshList()
    end
    if not ready or compare then
        for _, row in ipairs(self.rows) do
            row:Hide()
        end
    end
end
