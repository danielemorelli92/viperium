local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, display = Theme.colors, addon.Widgets.display

-- The equipment on the Quadro (GuildBoardView): who is at the last level
-- against the pre-raid list, who is below it, and where the missing pieces
-- come from. A name at the last level opens in place: for each place its best
-- owned piece beside the one of the list.
local View = {}
View.__index = View
addon.GuildGearView = View

local rowHeight, underHeight, gapHeight, placeHeight = 30, 30, 36, 46
local fewGear, fewUnder, squares = 8, 5, 12

local function line(parent, style, color, right)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    text:SetJustifyH(right and "RIGHT" or "LEFT")
    return text
end

local function heading(parent, text)
    local label = line(parent, "bar", colors.goldTitle)
    label:SetText(text)
    return label
end

local function memberName(member)
    return display(member.name or member.target or L.none)
end

local function hoverRow(parent, height, onClick)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(height)
    Theme.line(row, "BOTTOM", colors.divider)
    Theme.rectangle(row, colors.hover, "HIGHLIGHT"):SetAllPoints()
    row:SetScript("OnClick", function()
        onClick(row.entry)
    end)
    return row
end

-- Text in a row from `x`, `width` wide.
local function cell(row, text, x, width)
    text:ClearAllPoints()
    text:SetPoint("LEFT", row, "LEFT", x, 0)
    text:SetWidth(width)
end

local function put(region, content, x, y, width)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
    if width then
        region:SetWidth(width)
    end
    region:Show()
end

local function showOnly(list, count)
    for index, region in ipairs(list) do
        region:SetShown(index <= count)
    end
end

--- go = { member(guid), crafting(), dungeon(key) }; `redraw` draws the board
--- again from what it read last.
function View.new(core, content, go, redraw)
    local self = setmetatable({
        core = core,
        content = content,
        go = go,
        redraw = redraw,
        rows = {},
        gaps = {},
        unders = {},
        places = {},
        asked = {},
    }, View)
    self.title = heading(content, L.boardGear)
    self.hint = line(content, "meta", colors.muted)
    self.heads = {}
    for index, caption in ipairs(L.boardGearHeads) do
        self.heads[index] = line(content, "meta", colors.muted, index > 3)
        self.heads[index]:SetText(caption)
    end
    self.unknown = Theme.text(content, "meta", colors.muted)
    self.unknown:SetWordWrap(true)
    self.all = Theme.actionButton(content, "secondary", "", 150, function()
        self.allGear = not self.allGear
        redraw()
    end, 28)
    self.gapHeads = { line(content, "meta", colors.muted), line(content, "meta", colors.muted) }
    self.gapHeads[1]:SetText(L.boardGapOwn)
    self.gapHeads[2]:SetText(L.boardGapBest)
    self.profile = Theme.actionButton(content, "secondary", L.boardProfile, 150, function()
        if self.open then
            go.member(self.open)
        end
    end, 26)
    self.underTitle = heading(content, L.boardUnder)
    self.underHint = line(content, "meta", colors.muted)
    self.underHint:SetText(L.boardUnderHint)
    self.underHeads = {}
    for index, caption in ipairs(L.boardUnderHeads) do
        self.underHeads[index] = line(content, "meta", colors.muted, index > 1)
        self.underHeads[index]:SetText(caption)
    end
    self.underAll = Theme.actionButton(content, "secondary", "", 150, function()
        self.allUnder = not self.allUnder
        redraw()
    end, 28)
    self.helpTitle = heading(content, L.boardHelp)
    self.helpHint = line(content, "meta", colors.muted)
    self.helpHint:SetText(L.boardHelpHint)
    return self
end

-- The name of an item, colored by its quality; what the client has not loaded
-- is asked for once and comes with a later look.
function View:item(text, id)
    local name = addon.NameCatalog.itemName(self.core.platform, id)
    if not name then
        self.waiting = true
        local items = self.core.platform.api.C_Item
        if items and not self.asked[id] then
            self.asked[id] = true
            self.core.platform:read(items.RequestLoadItemDataByID, id)
        end
    end
    Theme.setText(text, name and display(name) or "…")
    text:SetTextColor(unpack(Theme.qualityColor(Theme.itemQuality(id))))
    return name and display(name) or nil
end

function View:row(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = hoverRow(self.content, rowHeight, function(entry)
        local guid = entry.member.guid
        self.open = self.open ~= guid and guid or nil
        self.redraw()
    end)
    row.fill = Theme.rectangle(row, colors.surface)
    row.fill:SetAllPoints()
    row.name = line(row, "body", colors.text)
    row.role = line(row, "meta", colors.secondary)
    row.count = line(row, "body", colors.text, true)
    row.squares = {}
    for square = 1, squares do
        row.squares[square] = Theme.rectangle(row, colors.goldTitle, "ARTWORK")
        row.squares[square]:SetSize(8, 8)
    end
    row.percent = line(row, "meta", colors.muted, true)
    row.seen = line(row, "meta", colors.muted, true)
    self.rows[index] = row
    return row
end

function View:gapRow(index)
    local row = self.gaps[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, self.content)
    row:SetHeight(gapHeight)
    row.slot = line(row, "meta", colors.muted)
    row.own, row.held = line(row, "meta", colors.text), line(row, "meta", colors.muted)
    row.arrow = line(row, "body", colors.goldTitle)
    row.arrow:SetText("›")
    row.best, row.from = line(row, "meta", colors.text), line(row, "meta", colors.muted)
    self.gaps[index] = row
    return row
end

-- The best owned piece of a place and the one of the list, for the open member.
function View:drawGaps(entry)
    for index, gap in ipairs(entry.gaps) do
        local row = self:gapRow(index)
        Theme.setText(row.slot, L.goalsSlots[gap.slot] or L.equipmentSlots[gap.slot])
        if gap.own then
            self:item(row.own, gap.own)
        else
            Theme.setText(row.own, L.goalsEmpty)
            row.own:SetTextColor(unpack(colors.dangerText))
        end
        Theme.setText(row.held, gap.own and L.boardHeld[gap.held] or "")
        local best = self:item(row.best, gap.id)
        if gap.second and best then
            local second = addon.NameCatalog.itemName(self.core.platform, gap.second)
            if second then
                Theme.setText(row.best, best .. " + " .. display(second))
            end
        end
        local where = addon.GearRoad.where(self.core, gap.id)
        where.id = gap.id
        -- For who organizes the dungeon says more than the boss.
        Theme.setText(
            row.from,
            where.dungeon and addon.WishParts.place(self.core, where)
                or addon.WishParts.source(self.core, where)
                or ""
        )
    end
    self.gapCount = #entry.gaps
end

-- Who is not measured, by reason, in one sentence.
local function unknownText(list)
    local byReason, order = {}, {}
    for _, row in ipairs(list) do
        if row.reason ~= "reading" then
            if not byReason[row.reason] then
                byReason[row.reason], order[#order + 1] = {}, row.reason
            end
            table.insert(byReason[row.reason], memberName(row.member))
        end
    end
    local parts = {}
    for _, reason in ipairs(order) do
        local names = byReason[reason]
        local more = #names - 3
        local text = table.concat(names, ", ", 1, math.min(3, #names))
        if more > 0 then
            text = text .. " " .. L.boardMore:format(more)
        end
        parts[#parts + 1] = L.boardUnknown[reason]:format(text)
    end
    return #parts > 0 and L.boardUnknownTitle:format(table.concat(parts, "; ")) or ""
end

function View:drawGear(data)
    local gear, now = data.gear, self.core.platform:serverTime()
    Theme.setText(
        self.hint,
        gear.total == 0 and L.boardGearNone or L.boardGearHint:format(#gear.rows, gear.total)
    )
    local count = self.allGear and #gear.rows or math.min(fewGear, #gear.rows)
    self.gearCount, self.gapCount, self.openAt = count, 0, nil
    for index = 1, count do
        local entry, row = gear.rows[index], self:row(index)
        row.entry = entry
        Theme.setText(row.name, memberName(entry.member))
        row.name:SetTextColor(unpack(Theme.classColor(entry.member.classID)))
        Theme.setText(row.role, L.combatRoles[entry.role] or "")
        Theme.setText(row.count, tostring(entry.need))
        row.count:SetTextColor(unpack(entry.need > 0 and colors.text or colors.muted))
        Theme.setText(row.percent, L.goalsShare:format(entry.percent))
        Theme.setText(row.seen, addon.RecruitView.ago(entry.at, now or entry.at))
        local open = self.open == entry.member.guid
        row.fill:SetShown(open)
        if open then
            self.openAt = index
            self:drawGaps(entry)
        end
    end
    showOnly(self.rows, count)
    showOnly(self.gaps, self.gapCount)
    Theme.setText(self.unknown, unknownText(gear.unknown))
    self.allShown = #gear.rows > fewGear
    Theme.setText(self.all, self.allGear and L.boardGearFew or L.boardGearAll:format(#gear.rows))
end

function View:drawUnder(data)
    local list = data.under
    local count = self.allUnder and #list or math.min(fewUnder, #list)
    self.underCount, self.underShown = count, #list > fewUnder
    for index = 1, count do
        local entry, row = list[index], self.unders[index]
        if not row then
            row = hoverRow(self.content, underHeight, function(chosen)
                self.go.member(chosen.member.guid)
            end)
            row.cells = {}
            for place = 1, 5 do
                row.cells[place] = line(row, place == 2 and "meta" or "body", colors.text, place > 1)
            end
            self.unders[index] = row
        end
        row.entry = entry
        local cells = row.cells
        Theme.setText(cells[1], memberName(entry.member))
        cells[1]:SetTextColor(unpack(Theme.classColor(entry.member.classID)))
        Theme.setText(cells[2], tostring(entry.level))
        cells[2]:SetTextColor(unpack(colors.secondary))
        Theme.setText(cells[3], tostring(entry.empty))
        cells[3]:SetTextColor(unpack(entry.empty > 0 and colors.dangerText or colors.muted))
        Theme.setText(cells[4], tostring(entry.old))
        cells[4]:SetTextColor(
            unpack(entry.old > 3 and colors.dangerText or entry.old > 0 and colors.text or colors.muted)
        )
        Theme.setText(cells[5], entry.taken and tostring(entry.taken) or "–")
        cells[5]:SetTextColor(unpack(entry.taken and colors.text or colors.muted))
    end
    showOnly(self.unders, count)
    Theme.setText(self.underAll, self.allUnder and L.boardGearFew or L.boardGearAll:format(#list))
end

function View:placeRow(index)
    local row = self.places[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, self.content)
    row:SetHeight(placeHeight)
    Theme.line(row, "BOTTOM", colors.divider)
    row.back = Theme.rectangle(row, colors.surface)
    row.back:SetSize(56, 34)
    row.back:SetPoint("LEFT", 0, 0)
    row.art = row:CreateTexture(nil, "ARTWORK")
    row.art:SetPoint("CENTER", row.back)
    row.name = line(row, "body", colors.text)
    row.note = line(row, "meta", colors.secondary)
    row.button = Theme.actionButton(row, "secondary", "", 112, function()
        if row.entry.kind == "dungeon" then
            self.go.dungeon(row.entry.key)
        else
            self.go.crafting()
        end
    end, 28)
    row.button:SetPoint("RIGHT", 0, 0)
    -- Whom each piece is for.
    row:EnableMouse(true)
    row:SetScript("OnEnter", function()
        local lines = {}
        for _, piece in ipairs(row.entry.pieces) do
            local name = addon.NameCatalog.itemName(self.core.platform, piece.id)
            lines[#lines + 1] = { memberName(piece.member), name and display(name) or "…" }
        end
        Theme.showTooltip(row, row.name:GetText(), lines)
    end)
    row:SetScript("OnLeave", Theme.hideTooltip)
    self.places[index] = row
    return row
end

function View:drawHelp(data)
    local plan = self.core.calendar:canCreate("dungeon", self.core.character, true)
    for index, entry in ipairs(data.help) do
        local row = self:placeRow(index)
        row.entry = entry
        local pieces = L.boardPieces[#entry.pieces == 1 and 1 or 2]:format(#entry.pieces)
        Theme.setText(
            row.note,
            pieces .. " " .. L.boardFor[entry.members == 1 and 1 or 2]:format(entry.members)
        )
        if entry.kind == "dungeon" then
            local platform = self.core.platform
            Theme.setText(row.name, display(addon.DungeonCatalogue.name(platform, entry.key) or ""))
            row.art:SetSize(56, 34)
            local file = addon.Art.setFirst(row.art, addon.Art.dungeonFiles(platform, entry.key, nil, "wide"))
            if file then
                addon.Art.coverFile(row.art, file, 56, 34)
            end
            Theme.setText(row.button, L.boardPlan)
            row.button:SetShown(plan)
        else
            Theme.setText(row.name, L.worldGearProfessions[entry.key] or L.professionNames[entry.key] or "")
            row.art:SetSize(30, 30)
            row.art:SetTexture(addon.Art.professionIcons[entry.key])
            row.art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            Theme.setText(row.button, L.boardArtisans)
            row.button:Show()
        end
    end
    self.helpCount = #data.help
    showOnly(self.places, self.helpCount)
end

--- Fills the three blocks. True when the client is still loading a name.
function View:draw(data)
    self.waiting = false
    self:drawGear(data)
    self:drawUnder(data)
    self:drawHelp(data)
    return self.waiting
end

function View:arrangeGaps(x, y, width)
    local slot = math.min(84, math.floor(width * 0.18))
    local half = math.floor((width - slot - 26) / 2)
    local second = slot + half + 20
    put(self.gapHeads[1], self.content, x + slot, y + 5, half)
    put(self.gapHeads[2], self.content, x + second, y + 5, half)
    y = y + 22
    for index = 1, self.gapCount do
        local row = self.gaps[index]
        put(row, self.content, x, y, width)
        for text, place in pairs({
            [row.slot] = { 12, -5, slot - 16 },
            [row.own] = { slot, -5, half },
            [row.held] = { slot, -20, half },
            [row.arrow] = { slot + half + 6, -4, 12 },
            [row.best] = { second, -5, half },
            [row.from] = { second, -20, half },
        }) do
            text:ClearAllPoints()
            text:SetPoint("TOPLEFT", place[1], place[2])
            text:SetWidth(place[3])
        end
        y = y + gapHeight
    end
    put(self.profile, self.content, x + slot, y + 2)
    return y + 38
end

--- Places the last level and the levels below it in a column; returns its end.
function View:arrange(x, y, width)
    local content = self.content
    put(self.title, content, x, y)
    put(self.hint, content, x, y + 24, width)
    y = y + 44
    local shown = self.gearCount > 0
    local name = math.min(130, math.floor(width * 0.26))
    local seen, percent = 84, 44
    local role = 72
    local count = name + role + 12
    local room = width - count - 28 - percent - seen - 8
    local columns = {
        { 4, name - 4 },
        { name + 4, role },
        { count, width - count - percent - seen - 8 },
        { width - seen - percent - 4, percent },
        { width - seen, seen - 4 },
    }
    for index, head in ipairs(self.heads) do
        put(head, content, x + columns[index][1], y, columns[index][2])
        head:SetShown(shown)
    end
    y = y + (shown and 18 or 0)
    self.profile:Hide()
    for _, head in ipairs(self.gapHeads) do
        head:Hide()
    end
    for index = 1, self.gearCount do
        local row = self.rows[index]
        put(row, content, x, y, width)
        cell(row, row.name, unpack(columns[1]))
        cell(row, row.role, unpack(columns[2]))
        cell(row, row.count, count, 18)
        cell(row, row.percent, unpack(columns[4]))
        cell(row, row.seen, unpack(columns[5]))
        for square, mark in ipairs(row.squares) do
            mark:ClearAllPoints()
            mark:SetPoint("LEFT", count + 26 + (square - 1) * 12, 0)
            mark:SetShown(square <= row.entry.need and square * 12 <= room)
        end
        y = y + rowHeight
        if index == self.openAt then
            y = self:arrangeGaps(x, y, width)
        end
    end
    if self.allShown then
        put(self.all, content, x, y + 10)
        y = y + 44
    else
        self.all:Hide()
    end
    if (self.unknown:GetText() or "") ~= "" then
        put(self.unknown, content, x + 4, y + 8, width - 8)
        y = y + 12 + math.ceil(self.unknown:GetStringHeight() or 14)
    else
        self.unknown:Hide()
    end
    return self:arrangeUnder(x, y + 20, width)
end

function View:arrangeUnder(x, y, width)
    local content, shown = self.content, self.underCount > 0
    put(self.underTitle, content, x, y)
    put(self.underHint, content, x, y + 24, width)
    Theme.setText(self.underHint, shown and L.boardUnderHint or L.boardUnderNone)
    y = y + 44
    -- Where each column ends, as a share of the width.
    local ends, from = { 0.3, 0.42, 0.56, 0.74, 1 }, 4
    local places = {}
    for index, share in ipairs(ends) do
        local last = math.floor(width * share) - 4
        places[index] = { from, last - from }
        from = last + 6
    end
    for index, head in ipairs(self.underHeads) do
        put(head, content, x + places[index][1], y, places[index][2])
        head:SetShown(shown)
    end
    y = y + (shown and 18 or 0)
    for index = 1, self.underCount do
        local row = self.unders[index]
        put(row, content, x, y, width)
        for place, text in ipairs(row.cells) do
            cell(row, text, unpack(places[place]))
        end
        y = y + underHeight
    end
    if self.underShown then
        put(self.underAll, content, x, y + 10)
        return y + 44
    end
    self.underAll:Hide()
    return y
end

--- Places where the missing pieces come from; nothing without any.
function View:arrangeHelp(x, y, width)
    local shown = self.helpCount > 0
    self.helpTitle:SetShown(shown)
    self.helpHint:SetShown(shown)
    if not shown then
        return y
    end
    put(self.helpTitle, self.content, x, y)
    put(self.helpHint, self.content, x, y + 24, width)
    y = y + 42
    for index = 1, self.helpCount do
        local row = self.places[index]
        put(row, self.content, x, y, width)
        for text, top in pairs({ [row.name] = -7, [row.note] = -26 }) do
            text:ClearAllPoints()
            text:SetPoint("TOPLEFT", 68, top)
            text:SetWidth(math.max(40, width - 68 - 120))
        end
        y = y + placeHeight
    end
    return y + 20
end
