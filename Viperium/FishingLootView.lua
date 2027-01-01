local _, addon = ...
local L, Widget, Model = addon.L, addon.Widgets, addon.CompetitionModel
local Theme, colors, sizes = addon.Theme, addon.Theme.colors, addon.Theme.sizes
local Catalog, Loot, Parts = addon.NameCatalog, addon.FishingLoot, addon.PageParts

-- The loot of a fishing race: every catch of the zone with how often it comes
-- up and its points, edited in place. It belongs to the competition form
-- (`owner`, a CompetitionView), whose zone, duration and rules it edits.
local View = {}
View.__index = View
addon.FishingLootView = View

local KIND = 1
local ROW, GROUP_ROW, BAND = 34, 30, 70
local groups = { "fish", "rare", "junk", "outside" }

function View.new(owner, pane)
    local frame = CreateFrame("Frame", nil, pane)
    frame:SetAllPoints()
    local self = setmetatable({
        owner = owner,
        core = owner.core,
        frame = frame,
        closed = { junk = true },
        rows = {},
        headers = {},
        dirty = true,
    }, View)
    self:build()
    return self
end

function View:build()
    local owner, frame = self.owner, self.frame
    self.back = owner:back(frame, "form")
    Theme.setTrail(self.back, L.fishingTitle)

    local band = Parts.band(frame, self.core, BAND)
    band:SetPoint("TOPLEFT", 0, -32)
    band:SetPoint("TOPRIGHT", 0, -32)
    band:show(addon.Art.picture("ProfFishing"))
    self.band = band
    self.zone = Theme.text(band.top, "page", colors.goldBright)
    self.zone:SetPoint("TOPLEFT", 16, -12)
    self.zone:SetWordWrap(false)
    self.source = Theme.text(band.top, "meta", colors.railText)
    self.source:SetPoint("BOTTOMLEFT", 16, 12)
    self.source:SetWordWrap(false)
    self.changeZone = Theme.actionButton(band.top, "secondary", L.fishingChangeZone, 130, function()
        self:chooseZone()
    end, 30)
    self.changeZone:SetPoint("RIGHT", -16, 0)
    self.zone:SetPoint("RIGHT", self.changeZone, "LEFT", -12, 0)
    self.source:SetPoint("RIGHT", self.changeZone, "LEFT", -12, 0)

    self.search = Theme.textField(frame, 200, L.fishingSearch, 60)
    self.search:SetHeight(30)
    self.search:SetPoint("TOPLEFT", band, "BOTTOMLEFT", 0, -10)
    self.search:HookScript("OnTextChanged", function()
        self.dirty = true
    end)
    self.add = Theme.actionButton(frame, "secondary", L.fishingAdd, 140, function()
        self:addItem()
    end, 30)
    self.add:SetPoint("LEFT", self.search, "RIGHT", 8, 0)
    self.suggest = Theme.actionButton(frame, "primary", L.fishingSuggest, 180, function()
        self:useSuggested()
    end, 30)
    self.suggest:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT", 0, -10)

    -- The preview of the race, always in sight under the table.
    local footer = Theme.area(frame)
    footer:SetPoint("BOTTOMLEFT", 0, 22)
    footer:SetPoint("BOTTOMRIGHT", 0, 22)
    footer:SetHeight(44)
    self.footer = footer
    self.done = Theme.actionButton(footer, "secondary", L.fishingDone, 90, function()
        owner:show("form")
    end, 28)
    self.done:SetPoint("RIGHT", -8, 0)
    self.preview = Theme.text(footer, "body", colors.text)
    self.preview:SetPoint("TOPLEFT", 12, -6)
    self.preview:SetPoint("RIGHT", self.done, "LEFT", -12, 0)
    self.preview:SetWordWrap(false)
    self.note = Theme.text(footer, "label", colors.muted)
    self.note:SetPoint("BOTTOMLEFT", 12, 6)
    self.note:SetPoint("RIGHT", self.done, "LEFT", -12, 0)
    self.note:SetWordWrap(false)

    local plate = Theme.area(frame)
    plate:SetPoint("TOPLEFT", self.search, "BOTTOMLEFT", 0, -10)
    plate:SetPoint("RIGHT")
    plate:SetPoint("BOTTOM", footer, "TOP", 0, 10)
    self.plate = plate
    local header = Theme.tableHeader(plate)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -21, -1)
    self.columns = {}
    for index, caption in ipairs({ L.fishingItem, L.fishingRate, L.fishingEach, L.fishingPoints }) do
        self.columns[index] = Theme.caption(header, caption)
    end
    self.header = header
    local scroll = CreateFrame("ScrollFrame", nil, plate, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", header, "BOTTOMLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -21, 1)
    self.content = CreateFrame("Frame", nil, scroll)
    self.content:SetSize(300, 100)
    scroll:SetScrollChild(self.content)
    self.scroll = scroll
    self.empty = Parts.notice(plate, "search", sizes.tableHeader)
end

-- Column positions for a table `width` wide.
local function measure(width)
    local points = width - 86
    if width < 560 then
        return { name = 48, rate = points - 150, points = points }
    end
    local each = points - 128
    local rate = each - 176
    return { name = 48, rate = rate, each = each, points = points }
end

function View:row(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, self.content)
    row:SetHeight(ROW)
    row.stripe = Theme.rectangle(row, colors.stripe)
    row.stripe:SetAllPoints()
    Theme.line(row, "BOTTOM", colors.divider)
    row.slot = Theme.itemSlot(row, 26)
    row.slot:SetPoint("LEFT", 12, 0)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetWordWrap(false)
    row.special = Theme.chip(row, "gold", L.fishingSpecial)
    row.bar = Theme.progress(row, 6, colors.success)
    row.rate = Theme.text(row, "meta", colors.text)
    row.rate:SetWordWrap(false)
    row.place = Theme.text(row, "label", colors.muted)
    row.place:SetWordWrap(false)
    row.each = Theme.text(row, "meta", colors.secondary)
    row.each:SetWordWrap(false)
    row.points = Theme.input(row, 64, 4, 24)
    row.points:SetNumeric(true)
    if row.points.SetJustifyH then
        row.points:SetJustifyH("CENTER")
    end
    row.points:SetScript("OnTextChanged", function(input, typed)
        if Theme.typed(input, typed) and row.id then
            self:setPoints(row.id, tonumber(input:GetText()))
        end
    end)
    self.rows[index] = row
    return row
end

function View:groupHeader(name)
    local header = self.headers[name]
    if header then
        return header
    end
    header = Theme.button(self.content, "", 100, GROUP_ROW, function()
        self.closed[name] = not self.closed[name]
        self.dirty = true
        self:refresh()
    end)
    header.lip:Hide()
    header.fill:SetColorTexture(unpack(colors.header))
    header.edge:SetColorTexture(unpack(colors.dividerStrong))
    header.label:ClearAllPoints()
    header.label:SetPoint("LEFT", 34, 0)
    Theme.buttonFont(header, "body")
    header.label:SetTextColor(unpack(colors.goldTitle))
    header.glyph = Theme.icon(header, "down", 12, colors.goldTitle)
    header.glyph:SetPoint("LEFT", 14, 0)
    self.headers[name] = header
    return header
end

-- The duration in the form, or half an hour while it is not a valid one.
function View:minutes()
    local minutes = tonumber(self.owner.formFields.duration:GetText())
    return addon.isInteger(minutes, Model.minimumDuration, 1440) and minutes or 30
end

local function percentText(value)
    if value >= 10 then
        return L.fishingPercent:format(("%d"):format(math.floor(value + 0.5)))
    end
    return L.fishingPercent:format((("%.1f"):format(value):gsub("%.0$", ""):gsub("%.", ",")))
end

--- The points an item gives, or none when nil or 0.
function View:setPoints(id, points)
    local rules = self.owner.rules
    local issue
    if not points or points == 0 then
        rules:change(KIND, id, nil, true)
    else
        issue = rules:change(KIND, id, points)
    end
    self.owner.message = issue
    self.owner.status:SetText(issue and L[issue] or "")
    self:refreshPreview()
end

function View:useSuggested()
    local owner = self.owner
    local rules = Loot.rules(self.entries, self:minutes())
    -- Items chosen by hand from outside the zone's list stay.
    for _, rule in ipairs(owner.rules.drafts[KIND]) do
        if not self.known[rule.id] and #rules < Model.maximumRules then
            rules[#rules + 1] = { id = rule.id, points = rule.points }
        end
    end
    owner.rules.drafts[KIND] = rules
    owner.message, self.dirty = nil, true
    owner:refresh()
end

function View:chooseZone()
    local owner = self.owner
    local zones, issue = Catalog.zones(self.core.platform, owner.service:zone())
    owner.picker:open(L.pickerZone, function(query)
        return zones and Catalog.results(zones, query), issue
    end, function(row)
        self:setZone(row.id)
    end)
end

local function sameRules(first, second)
    if #first ~= #second then
        return false
    end
    local points = {}
    for _, rule in ipairs(first) do
        points[rule.id] = rule.points
    end
    for _, rule in ipairs(second) do
        if points[rule.id] ~= rule.points then
            return false
        end
    end
    return true
end

--- Moves the race to another zone. Suggested points left untouched follow the
--- zone; points chosen by hand stay as they are.
function View:setZone(zone)
    local owner, settings = self.owner, self.core.settings
    local drafts, minutes = owner.rules.drafts, self:minutes()
    if #drafts[KIND] > 0 and sameRules(drafts[KIND], Loot.rules(self.entries, minutes)) then
        drafts[KIND] = Loot.rules(Loot.entries(settings, zone, self.core.fieldData:fishing(zone)), minutes)
    end
    owner.formZone, owner.message, self.dirty = zone, nil, true
    self.scroll:SetVerticalScroll(0)
    owner:refresh()
end

function View:addItem()
    local owner = self.owner
    owner.picker:open(L.pickerItem, function(query)
        return Catalog.items(self.core, query)
    end, function(row)
        owner.rules.names[row.id] = row.original or row.name
        if not owner.rules:find(KIND, row.id) then
            owner.message = owner.rules:change(KIND, row.id, 1)
        end
        self.closed.outside, self.dirty = nil, true
        owner:refresh()
    end, self.search:GetText(), L.pickerItemsEmpty)
end

--- Reads the zone again and sorts its catches: the most common first, the
--- trophies by size.
function View:load()
    local owner = self.owner
    local entries =
        Loot.entries(self.core.settings, owner.formZone, self.core.fieldData:fishing(owner.formZone))
    local points, special = Loot.suggest(entries, self:minutes())
    self.entries, self.suggested, self.special, self.known = entries, points, special, {}
    local query, lists = addon.GameNames.searchKey(self.search:GetText() or ""), {}
    for _, name in ipairs(groups) do
        lists[name] = {}
    end
    local function place(entry, name)
        local title = owner.rules:itemName(entry.id)
        local key = addon.GameNames.searchKey(title, owner.rules.names[entry.id] or nil)
        if key:find(query, 1, true) then
            table.insert(lists[name], { entry = entry, title = title, key = key })
        end
    end
    for _, entry in ipairs(entries) do
        self.known[entry.id] = true
        place(entry, entry.group)
    end
    for _, rule in ipairs(owner.rules.drafts[KIND]) do
        if not self.known[rule.id] then
            place({ id = rule.id, group = "outside" }, "outside")
        end
    end
    for _, rows in pairs(lists) do
        table.sort(rows, function(a, b)
            local left, right = Loot.share(a.entry) or -1, Loot.share(b.entry) or -1
            if left ~= right then
                return left > right
            end
            local first, second = points[a.entry.id] or 0, points[b.entry.id] or 0
            if first ~= second then
                return first < second
            end
            return a.key < b.key or (a.key == b.key and a.entry.id < b.entry.id)
        end)
    end
    self.lists, self.searching = lists, query ~= ""
end

function View:present(row, data, minutes)
    local entry, id = data.entry, data.entry.id
    row.id = id
    local quality = Theme.setItemSlot(row.slot, id)
    Theme.setText(row.name, Widget.display(data.title))
    row.name:SetTextColor(unpack(entry.group == "junk" and colors.muted or quality))
    row.special:SetShown(self.special[id] == true)
    local share = Loot.share(entry)
    local main = entry.percent or entry.placePercent
    row.bar:SetShown(main ~= nil)
    if main then
        Theme.setProgress(row.bar, main / 100, 56, self.special[id] and colors.gold or colors.success)
        Theme.setText(row.rate, percentText(main))
    else
        Theme.setText(row.rate, entry.pool and L.fishingPool or "")
    end
    row.rate:SetTextColor(unpack(main and colors.text or colors.muted))
    local place = entry.place and L.fishingPlaces[entry.place]
    Theme.setText(
        row.place,
        place
                and (entry.percent and L.fishingPlaceRate:format(percentText(entry.placePercent), place) or place)
            or ""
    )
    local each = share and Loot.catches(minutes) * share / 100
    Theme.setText(
        row.each,
        not each and L.fishingNoValue
            or each >= 1 and L.fishingTimes:format(math.floor(each + 0.5))
            or L.fishingLessThanOne
    )
    self:presentPoints(row)
end

function View:presentPoints(row)
    local _, points = self.owner.rules:find(KIND, row.id)
    if not (row.points.HasFocus and row.points:HasFocus()) then
        Theme.setText(row.points, points and tostring(points) or "")
    end
    row.points:SetTextColor(
        unpack(not points and colors.muted or self.special[row.id] and colors.goldBright or colors.text)
    )
end

function View:layout()
    local width = self.owner:size() - 23
    local at, minutes = measure(width), self:minutes()
    self.content:SetWidth(width)
    -- A small window gives the room to the list: a shorter search and band,
    -- and no catches column.
    self.search:SetWidth(math.min(200, width + 23 - self.add:GetWidth() - self.suggest:GetWidth() - 16))
    self.band:SetHeight(at.each and BAND or 50)
    self.zone:SetPoint("TOPLEFT", 16, at.each and -12 or -6)
    self.source:SetPoint("BOTTOMLEFT", 16, at.each and 12 or 6)
    for index, column in ipairs({ "name", "rate", "each", "points" }) do
        self.columns[index]:SetShown(at[column] ~= nil)
        self.columns[index]:ClearAllPoints()
        self.columns[index]:SetPoint("LEFT", at[column] or 0, 0)
    end
    local y, used, any = 0, 0, false
    for _, name in ipairs(groups) do
        local list, header = self.lists[name], self:groupHeader(name)
        header:SetShown(#list > 0)
        if #list > 0 then
            any = true
            local open = self.searching or not self.closed[name]
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", 0, -y)
            header:SetWidth(width)
            header:SetText(L.fishingGroups[name]:format(#list))
            Theme.setIcon(header.glyph, open and "down" or "right", colors.goldTitle)
            y = y + GROUP_ROW
            for index, data in ipairs(open and list or {}) do
                used = used + 1
                local row = self:row(used)
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                row:SetWidth(width)
                row.stripe:SetShown(index % 2 == 0)
                self:present(row, data, minutes)
                local chip = row.special:IsShown() and row.special:GetWidth() + 8 or 0
                local room = at.rate - at.name - 12 - chip
                row.name:ClearAllPoints()
                row.name:SetPoint("LEFT", at.name, 0)
                row.name:SetWidth(math.min(room, math.ceil(Theme.textWidth(row.name, 8)) + 2))
                row.special:ClearAllPoints()
                row.special:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
                local placed = row.place:GetText() ~= nil and row.place:GetText() ~= ""
                local lift = placed and 7 or 0
                row.bar:ClearAllPoints()
                row.bar:SetPoint("LEFT", at.rate, lift)
                row.bar:SetWidth(56)
                row.rate:ClearAllPoints()
                row.rate:SetPoint("LEFT", at.rate + (row.bar:IsShown() and 64 or 0), lift)
                row.place:ClearAllPoints()
                row.place:SetPoint("LEFT", at.rate, -8)
                row.place:SetWidth((at.each or at.points) - at.rate - 8)
                row.each:SetShown(at.each ~= nil)
                row.each:ClearAllPoints()
                row.each:SetPoint("LEFT", at.each or 0, 0)
                row.points:ClearAllPoints()
                row.points:SetPoint("LEFT", at.points, 0)
                row:Show()
                y = y + ROW
            end
        end
    end
    for index = used + 1, #self.rows do
        self.rows[index].id = nil
        self.rows[index]:Hide()
    end
    self.content:SetHeight(math.max(1, y))
    self.empty:say(
        not any and (self.searching and L.lootNoResults or L.fishingEmpty) or nil,
        not self.searching and L.fishingEmptyHint or nil
    )
end

function View:refreshPreview()
    local rules, minutes = self.owner.rules.drafts[KIND], self:minutes()
    local catches, points = Loot.preview(self.entries, rules, minutes)
    local specials = 0
    for _, rule in ipairs(rules) do
        specials = specials + (self.special[rule.id] and 1 or 0)
    end
    if #rules == 0 then
        Theme.setText(self.preview, L.fishingPreviewEmpty:format(minutes, catches))
    else
        Theme.setText(self.preview, L.fishingPreview:format(minutes, catches, points))
    end
    Theme.setText(
        self.note,
        L.fishingPreviewNote:format(#rules, Model.maximumRules)
            .. (
                specials > 0
                    and (specials == 1 and L.fishingPreviewSpecialOne or L.fishingPreviewSpecial):format(
                        specials
                    )
                or ""
            )
    )
    for _, row in ipairs(self.rows) do
        if row.id then
            self:presentPoints(row)
        end
    end
end

function View:sourceText(zone)
    local source, catches = Loot.source(self.core.settings, zone, self.core.fieldData:fishing(zone))
    local data = addon.FishingData.zones[zone]
    local text = L.fishingSources[source]
    if source == "forever" and not catches then
        text = data.limited and L.fishingSources.limited or L.fishingSources.shares
    elseif source == "forever" and catches < Loot.fewCatches then
        text = L.fishingSources.few
    end
    if data and data.skill then
        text = text .. " · " .. L.fishingSkill:format(data.skill)
    end
    local count = tostring(catches or 0):gsub("(%d)(%d%d%d)$", "%1.%2")
    return (text:gsub("{catches}", count))
end

-- Whether the points of a catch are being typed.
function View:typing()
    for _, row in ipairs(self.rows) do
        if row.id and row.points.HasFocus and row.points:HasFocus() then
            return true
        end
    end
    return false
end

function View:refresh()
    local owner = self.owner
    local width = owner:size()
    if
        self.zoneID ~= owner.formZone
        or self.width ~= width
        or self.duration ~= self:minutes()
        or self.drafts ~= owner.rules.drafts
    then
        self.zoneID, self.width, self.duration, self.drafts =
            owner.formZone, width, self:minutes(), owner.rules.drafts
        self.dirty = true
    end
    if self.dirty and not self:typing() then
        self.dirty = false
        Theme.setText(
            self.zone,
            Widget.display(Catalog.zoneName(self.core.platform, owner.formZone) or L.pickerUnknownZone)
        )
        Theme.setText(self.source, self:sourceText(owner.formZone))
        self:load()
        self:layout()
        self:refreshPreview()
    end
    if owner.rules:requestNames() then
        self.dirty = true
    end
end
