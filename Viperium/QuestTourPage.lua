local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, texts = Theme.colors, L.tours
-- The chapter "Giro" of the page Missioni: the stops of a zone on the left, the
-- zone with the same numbers on the right and the stop that was pressed under
-- it. "Cambia zona" puts the other zones in place of the stops.
local Page = {}
Page.__index = Page
addon.QuestTourPage = Page

local Words, Stops = addon.QuestTourWords, addon.QuestTourStops
local display = Widgets.display
local GAP, LINE, LEFT = 24, 18, 46
local MAXIMUM_DOTS = 400

-- What the page is made of ------------------------------------------------------

local function scrolled(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll.content = CreateFrame("Frame", nil, scroll)
    scroll.content:SetSize(1, 1)
    scroll:SetScrollChild(scroll.content)
    return scroll
end

local function button(parent, kind, caption, action, tip)
    local control = Theme.actionButton(parent, kind, caption, 110, action, Theme.sizes.compactButton)
    if tip then
        Theme.hint(control, caption, { tip })
    end
    return control
end

local function fit(control)
    control:SetWidth(math.max(84, math.ceil(Theme.textWidth(control.label, 7)) + 28))
end

function Page.new(view, parent)
    local core = view.core
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    local self = setmetatable({
        view = view,
        core = core,
        frame = frame,
        rows = {},
        marks = {},
        dots = {},
        lines = {},
        zoneRows = {},
    }, Page)
    self.title = Theme.text(frame, "bar", colors.goldTitle)
    self.title:SetPoint("TOPLEFT", 0, -2)
    self.title:SetWordWrap(false)
    self.why = Theme.text(frame, "body", colors.muted)
    self.why:SetPoint("TOPLEFT", 0, -28)
    self.why:SetWordWrap(false)
    self.change = button(frame, "secondary", texts.change, function()
        self.picking = not self.picking
        self:draw()
    end, texts.changeTip)
    self.scroll = scrolled(frame)
    -- With the joystick LT and RT go from one stop to the next.
    Theme.turning(self.scroll, function()
        return self.rows
    end, function(row)
        return row.selected == true
    end, true)
    self.scroll.far = true
    self.message = Theme.text(frame, "body", colors.muted)
    self.message:SetPoint("TOPLEFT", 0, -70)
    self.message:SetWordWrap(true)
    -- What is done on the way, under the stops.
    self.meanwhile = Theme.plate(frame)
    self.meanwhile.lead = Theme.text(self.meanwhile, "body", colors.goldTitle)
    self.meanwhile.lead:SetPoint("LEFT", 12, 0)
    self.meanwhile.lead:SetText(texts.meanwhile)
    self.meanwhile.text = Theme.text(self.meanwhile, "body", colors.text)
    self.meanwhile.text:SetPoint("LEFT", self.meanwhile.lead, "RIGHT", 8, 0)
    self.meanwhile.text:SetPoint("RIGHT", -10, 0)
    self.meanwhile.text:SetWordWrap(false)

    self.map = CreateFrame("Frame", nil, frame)
    self.canvas = CreateFrame("Frame", nil, self.map)
    self.canvas:SetAllPoints()
    self.tiles = {}
    self.over = CreateFrame("Frame", nil, self.map)
    self.over:SetAllPoints()
    self.over:SetFrameLevel((self.canvas:GetFrameLevel() or 1) + 2)
    Theme.roundMap(self.canvas, self.over)

    self.detail = scrolled(frame)
    local content = self.detail.content
    self.stopTitle = Theme.text(content, "bar", colors.goldTitle)
    self.stopTitle:SetWordWrap(false)
    self.piece = CreateFrame("Frame", nil, content)
    self.piece:SetHeight(46)
    self.piece.slot = Theme.itemSlot(self.piece, 36)
    self.piece.slot:SetPoint("LEFT", 0, 0)
    self.piece.name = Theme.text(self.piece, "body", colors.text)
    self.piece.name:SetPoint("TOPLEFT", 46, -5)
    self.piece.name:SetPoint("RIGHT")
    self.piece.name:SetWordWrap(false)
    self.piece.text = Theme.text(self.piece, "meta", colors.muted)
    self.piece.text:SetPoint("TOPLEFT", 46, -25)
    self.piece.text:SetPoint("RIGHT")
    self.piece.text:SetWordWrap(false)

    self.worth = Theme.text(frame, "meta", colors.muted)
    self.worth:SetWordWrap(false)
    self.bar = Theme.progress(frame, 8, colors.shaman)
    self.gain = Theme.rectangle(self.bar, colors.success, "ARTWORK")
    self.skip = button(frame, "secondary", texts.skip, function()
        core.tours:skip(true)
    end, texts.skipTip)
    self.guide = button(frame, "primary", texts.guide, function()
        self:follow()
    end, texts.guideTip)
    return self
end

-- The zone of the round on show: the one chosen, the one followed, the best.
function Page:current()
    local tours = self.core.tours
    local under, zones = tours:under(), tours:zones() or {}
    if self.zone and (tours:row(self.zone) or under and under.zone == self.zone) then
        self.asked = nil
        return self.zone
    end
    if self.asked and not tours:zones() then
        return nil
    elseif self.asked and zones[1] then
        -- The zone somebody asked for has no round: the others, and why.
        self.picking, self.without = true, self.zone
    end
    self.zone, self.asked = nil, nil
    return under and under.zone or zones[1] and zones[1].id
end

function Page:open(zone)
    self.zone, self.picking, self.selected = zone, zone == nil, nil
    self.asked, self.without = zone ~= nil, nil
end

function Page:follow()
    local tours, zone = self.core.tours, self:current()
    local under = tours:under()
    if under and under.zone == zone then
        tours:stop()
    elseif zone then
        self.zone = nil
        tours:start(zone)
    end
    self:draw()
end

-- Words -------------------------------------------------------------------------

-- Why this zone: how much it gives, then what else it serves.
function Page:reason(row, place)
    local first = place == 1 and texts.best or place <= 3 and texts.good or texts.fits
    local reason
    if row.dungeon then
        local name = display(addon.DungeonCatalogue.name(self.core.platform, row.dungeon))
        reason = texts.reasons.dungeon:format(name)
    elseif row.gather and L.professionNames[row.gather] then
        reason = texts.reasons.gather:format(L.professionNames[row.gather])
    elseif row.piece and self.core.groups:level() >= addon.QuestTourPlan.settled then
        reason = texts.reasons.piece
    elseif row.skins then
        reason = texts.reasons.skins
    end
    return reason and texts.follows:format(first, reason) or first
end

--- "un quinto": the share of a level in words, because the round changes.
function Page.share(fraction, short)
    for _, step in ipairs(texts.shares) do
        if fraction < step[1] then
            return step[2] == "un" and texts.worthOne
                or (short and texts.worthShort or texts.worth):format(step[2])
        end
    end
    return texts.worthMore:format(("%.1f"):format(fraction):gsub("%.0$", ""):gsub("%.", ","))
end

local function tagText(platform, tag)
    if tag.kind == "skins" then
        return texts.skins
    elseif tag.kind == "dungeon" then
        return display(addon.DungeonCatalogue.name(platform, tag.value))
    end
    return display(tag.name)
end

-- The stops -----------------------------------------------------------------------

local function rowOf(self, index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = Theme.tableRow(self.scroll.content, function(control)
        if control.action then
            control.action()
        end
    end)
    row.disc = Theme.disc(row, 28, colors.gold, "ARTWORK", 1)
    row.disc:SetPoint("LEFT", 8, 0)
    row.number = Theme.text(row, "body", colors.backdrop, "OVERLAY")
    row.number:SetPoint("CENTER", row.disc, "CENTER")
    row.title = Theme.text(row, "body", colors.goldBright)
    row.title:SetWordWrap(false)
    row.tag = Theme.text(row, "meta", colors.successText)
    row.tag:SetWordWrap(false)
    row.tag:SetJustifyH("RIGHT")
    row.dot = Theme.disc(row, 7, colors.success, "ARTWORK", 1)
    row.dot:SetPoint("RIGHT", row.tag, "LEFT", -5, 0)
    row.words = {}
    self.rows[index] = row
    return row
end

-- The words of a stop under a parent, one line for each quest; returns the y
-- under them.
local function writeWords(pool, parent, words, x, y, width)
    for index = 1, math.max(#words, #pool) do
        local data, line = words[index], pool[index]
        if data and not line then
            line = {
                sign = parent:CreateTexture(nil, "ARTWORK"),
                lead = Theme.text(parent, "body", colors.muted),
                text = Theme.text(parent, "body", colors.text),
                count = Theme.text(parent, "body", colors.successText),
            }
            line.sign:SetSize(15, 15)
            line.text:SetWordWrap(false)
            line.point = Theme.disc(parent, 4, colors.muted, "ARTWORK", 1)
            pool[index] = line
        end
        for _, region in pairs(line) do
            region:SetShown(data ~= nil)
            region:ClearAllPoints()
        end
        if data then
            local left = x + 20
            line.sign:SetShown(data.sign ~= nil)
            line.point:SetShown(data.sign == nil)
            line.sign:SetTexture(data.sign)
            line.sign:SetPoint("TOPLEFT", x, -y)
            line.point:SetPoint("TOPLEFT", x + 6, -y - 6)
            line.lead:SetShown(data.lead ~= nil)
            Theme.setText(line.lead, data.lead or "")
            if data.lead then
                line.lead:SetPoint("TOPLEFT", left, -y)
                left = left + math.ceil(Theme.textWidth(line.lead, 7)) + 6
            end
            Theme.setText(line.count, data.count or "")
            local room = width - left - math.ceil(Theme.textWidth(line.count, 7)) - 6
            line.text:SetTextColor(unpack(data.color or colors.text))
            line.text:SetPoint("TOPLEFT", left, -y)
            line.text:SetWidth(0)
            Theme.fitText(line.text, data.text, "body", math.max(30, room))
            line.text:SetWidth(math.min(math.max(30, room), math.ceil(Theme.textWidth(line.text, 7)) + 2))
            line.count:SetPoint("LEFT", line.text, "RIGHT", 5, 0)
            y = y + LINE
        end
    end
    return y
end

-- A collapsed line: how many stops are done, or a quest to put back.
local function plainRow(self, index, y, width, data)
    local row = rowOf(self, index)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -y)
    row:SetSize(width, 38)
    row.disc:SetVertexColor(unpack(data.done and colors.success or colors.dividerStrong))
    Theme.setText(row.number, data.sign)
    row.number:SetTextColor(unpack(data.done and colors.backdrop or colors.text))
    row.title:ClearAllPoints()
    row.title:SetPoint("LEFT", LEFT, 0)
    row.title:SetPoint("RIGHT", row.tag, "LEFT", -8, 0)
    row.title:SetTextColor(unpack(colors.secondary))
    Theme.setText(row.title, data.text)
    row.tag:ClearAllPoints()
    row.tag:SetPoint("RIGHT", -10, 0)
    row.tag:SetTextColor(unpack(colors.goldTitle))
    Theme.setText(row.tag, data.side or "")
    row.dot:Hide()
    writeWords(row.words, row, {}, LEFT, 0, width)
    row.action = data.action
    row:EnableMouse(data.action ~= nil)
    Theme.selectRow(row, false)
    row:Show()
    return y + 38
end

local function stopRow(self, index, y, width, stop)
    local row = rowOf(self, index)
    local chosen = stop == self.shown
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -y)
    row.disc:SetVertexColor(unpack(chosen and colors.success or colors.gold))
    Theme.setText(row.number, tostring(stop.number))
    row.number:SetTextColor(unpack(colors.backdrop))
    local tag = stop.tags[1]
    row.dot:SetShown(tag ~= nil)
    row.tag:ClearAllPoints()
    row.tag:SetPoint("TOPRIGHT", -10, -11)
    row.tag:SetTextColor(unpack(colors.successText))
    row.tag:SetWidth(0)
    Theme.setText(row.tag, tag and tagText(self.core.platform, tag) or "")
    row.tag:SetWidth(math.min(width * 0.36, math.ceil(Theme.textWidth(row.tag, 6)) + 2))
    row.title:ClearAllPoints()
    row.title:SetPoint("TOPLEFT", LEFT, -9)
    row.title:SetPoint("RIGHT", row.tag, "LEFT", -18, 0)
    row.title:SetTextColor(unpack(colors.goldBright))
    Theme.setText(row.title, display(stop.title))
    local bottom = writeWords(row.words, row, Words.words(stop, 3), LEFT - 2, 28, width - 8)
    row:SetSize(width, bottom + 7)
    row.action = function()
        self.selected = stop.number
        self:draw()
    end
    row:EnableMouse(true)
    Theme.selectRow(row, chosen)
    row:Show()
    return y + bottom + 7
end

-- Before the first stop, for who is in another zone: how to get there.
local function wayRow(self, index, y, width, round, way)
    local row = rowOf(self, index)
    plainRow(self, index, y, width, { sign = "›", text = texts.reach:format(display(round.name)) })
    row.title:ClearAllPoints()
    row.title:SetPoint("TOPLEFT", LEFT, -9)
    row.title:SetPoint("RIGHT", -10, 0)
    row.title:SetTextColor(unpack(colors.goldBright))
    local rows = Words.way(self.core.platform, way)
    for _, line in ipairs(rows) do
        line.color = line.muted and colors.muted or nil
    end
    local bottom = writeWords(row.words, row, rows, LEFT - 2, 28, width - 8)
    row:SetSize(width, bottom + 7)
    return y + bottom + 7
end

function Page:drawStops(round, width)
    local tours, index, y = self.core.tours, 0, 0
    local under = tours:under()
    local finished = under and under.zone == round.zone and under.finished or {}
    if round.done > 0 then
        index = index + 1
        y = plainRow(self, index, y, width, {
            done = true,
            sign = "",
            text = round.done == 1 and texts.doneOne or texts.done:format(round.done),
            action = #finished > 0 and function()
                self.opened = not self.opened
                self:draw()
            end or nil,
        })
        for _, id in ipairs(self.opened and finished or {}) do
            local name = addon.NameCatalog.questName(self.core.platform, id)
            if name then
                index = index + 1
                y = plainRow(self, index, y, width, { done = true, sign = "", text = display(name) })
            end
        end
    end
    local way = tours:approach(round)
    if way then
        index = index + 1
        y = wayRow(self, index, y, width, round, way)
    end
    for _, stop in ipairs(round.stops) do
        index = index + 1
        y = stopRow(self, index, y, width, stop)
    end
    for _, mission in ipairs(round.out or {}) do
        index = index + 1
        y = plainRow(self, index, y, width, {
            sign = "",
            text = display(mission.name),
            side = texts.restore,
            action = function()
                tours:restore(mission.id)
            end,
        })
    end
    for rest = index + 1, #self.rows do
        self.rows[rest]:Hide()
    end
    return y
end

-- The zone -------------------------------------------------------------------------

local function markOf(self, index)
    local mark = self.marks[index]
    if not mark then
        mark = CreateFrame("Button", nil, self.over)
        mark:SetSize(26, 26)
        mark.ring = Theme.disc(mark, 26, colors.backdrop, "ARTWORK", 3)
        mark.ring:SetPoint("CENTER")
        mark.fill = Theme.disc(mark, 22, colors.gold, "ARTWORK", 4)
        mark.fill:SetPoint("CENTER")
        mark.number = Theme.text(mark, "body", colors.backdrop, "OVERLAY")
        mark.number:SetPoint("CENTER")
        mark:SetScript("OnClick", function(control)
            self.selected = control.stop.number
            self:draw()
        end)
        Theme.hint(mark, function(control)
            return display(control.stop.title), { addon.QuestTours.says(control.stop) }
        end)
        self.marks[index] = mark
    end
    return mark
end

-- Dotted, because it skips hills and walls: a direction, not a path.
function Page:drawWay(round, width, height)
    local used = 0
    for index = 2, #round.stops do
        local from, to = round.stops[index - 1], round.stops[index]
        local x, y = (to.x - from.x) / 100 * width, (to.y - from.y) / 100 * height
        local count = math.floor(math.sqrt(x * x + y * y) / 8)
        for part = 1, count - 1 do
            if used < MAXIMUM_DOTS then
                used = used + 1
                local dot = self.dots[used]
                if not dot then
                    dot = Theme.disc(self.over, 4, colors.goldBright, "BORDER", 1)
                    self.dots[used] = dot
                end
                dot:ClearAllPoints()
                dot:SetPoint(
                    "CENTER",
                    self.over,
                    "TOPLEFT",
                    from.x / 100 * width + x * part / count,
                    -(from.y / 100 * height + y * part / count)
                )
                dot:Show()
            end
        end
    end
    for index = used + 1, #self.dots do
        self.dots[index]:Hide()
    end
end

-- The places to try for a number, in numbers to the side and down.
local AROUND = {
    { 0, 0 },
    { 1, 0 },
    { -1, 0 },
    { 0, 1 },
    { 0, -1 },
    { 1, 1 },
    { -1, 1 },
    { 1, -1 },
    { -1, -1 },
    { 2, 0 },
    { -2, 0 },
    { 0, 2 },
    { 0, -2 },
}

-- The nearest place to a point that no other number covers.
local function freePlace(placed, atX, atY, width, height)
    local firstX, firstY
    for _, step in ipairs(AROUND) do
        local x = math.max(14, math.min(width - 14, atX + step[1] * 25))
        local y = math.max(14, math.min(height - 14, atY + step[2] * 25))
        firstX, firstY = firstX or x, firstY or y
        local free = true
        for _, other in ipairs(placed) do
            free = free and (math.abs(other[1] - x) >= 24 or math.abs(other[2] - y) >= 24)
        end
        if free then
            return x, y
        end
    end
    return firstX, firstY
end

function Page:drawMap(round, width, height)
    self.map:SetSize(width, height)
    addon.MapArt.paint(self.core.platform, round.zone, self.canvas, self.tiles, width, height, "BACKGROUND")
    self:drawWay(round, width, height)
    local placed = {}
    for index = 1, math.max(#round.stops, #self.marks) do
        local stop = round.stops[index]
        local mark = stop and markOf(self, index) or self.marks[index]
        mark:SetShown(stop ~= nil)
        if stop then
            mark.stop = stop
            -- Two stops at the same people stand side by side.
            local x, y = freePlace(placed, stop.x / 100 * width, stop.y / 100 * height, width, height)
            placed[#placed + 1] = { x, y }
            mark:ClearAllPoints()
            mark:SetPoint("CENTER", self.over, "TOPLEFT", x, -y)
            mark.fill:SetVertexColor(unpack(stop == self.shown and colors.success or colors.gold))
            Theme.setText(mark.number, tostring(stop.number))
            mark:SetFrameLevel((self.over:GetFrameLevel() or 1) + (stop == self.shown and 30 or 5))
        end
    end
end

-- The stop -------------------------------------------------------------------------

-- At most two: why it is worth it.
function Page:reasons(stop)
    local rows, seen = {}, {}
    local function add(text)
        if #rows < 2 and not seen[text] then
            seen[text] = true
            rows[#rows + 1] = { text = text, color = colors.successText }
        end
    end
    for _, line in ipairs(stop.lines) do
        local mission = line.mission
        if mission.followed then
            local name = display(addon.DungeonCatalogue.name(self.core.platform, mission.dungeon))
            add(texts.opens:format(name))
        end
        if mission.unlock then
            add(texts.gives)
        end
    end
    for _, tag in ipairs(stop.tags) do
        if tag.kind == "skins" then
            add(texts.skinsHere)
        end
    end
    for _, line in ipairs(stop.lines) do
        if line.kind == "take" and line.mission.before and line.mission.before[1] then
            add(texts.chain)
        end
    end
    return rows
end

function Page:drawDetail(round, width)
    local stop, content = self.shown, self.detail.content
    content:SetWidth(width)
    self.stopTitle:ClearAllPoints()
    self.stopTitle:SetPoint("TOPLEFT", 0, 0)
    self.stopTitle:SetWidth(width)
    Theme.setText(self.stopTitle, display(stop.title))
    local words = Words.words(stop, 6)
    for _, reason in ipairs(self:reasons(stop)) do
        words[#words + 1] = reason
    end
    local refused = Words.refusedAt(round, stop)
    for index, mission in ipairs(refused) do
        if index > 3 then
            words[#words + 1] = { text = texts.others:format(#refused - 3), color = colors.muted }
            break
        end
        words[#words + 1] = {
            lead = texts.notTake,
            text = ("%s, %s"):format(display(mission.name), Words.reason(self.core.platform, mission) or ""),
            color = colors.dangerText,
        }
    end
    local y = writeWords(self.lines, content, words, 0, 28, width)
    local piece, number = Words.prize(round, stop)
    self.piece:SetShown(piece ~= nil)
    if piece then
        self.piece:ClearAllPoints()
        self.piece:SetPoint("TOPLEFT", 0, -y - 6)
        self.piece:SetWidth(width)
        local color = Theme.setItemSlot(self.piece.slot, piece.id)
        Theme.setText(self.piece.name, display(piece.name))
        self.piece.name:SetTextColor(unpack(color))
        local slot = L.equipmentSlots[piece.slot] or ""
        Theme.setText(self.piece.text, texts.improves:format(slot, number))
        y = y + 54
    end
    return y
end

function Page:drawWorth(round, width)
    local platform = self.core.platform
    local now = platform:read(platform.api.UnitXP, "player")
    local maximum = platform:read(platform.api.UnitXPMax, "player")
    local known = addon.isInteger(maximum, 1, 100000000) and round.xp > 0
    self.worth:SetShown(known)
    self.bar:SetShown(known)
    if not known then
        return
    end
    now = addon.isInteger(now, 0, maximum) and now or 0
    self.worth:SetWidth(0)
    Theme.setText(self.worth, Page.share(round.xp / maximum))
    if Theme.textWidth(self.worth, 6) > width then
        Theme.setText(self.worth, Page.share(round.xp / maximum, true))
    end
    self.worth:SetWidth(width)
    self.bar:SetWidth(width)
    Theme.setProgress(self.bar, now / maximum, width)
    local from = (width - 2) * now / maximum
    self.gain:ClearAllPoints()
    self.gain:SetPoint("TOPLEFT", 1 + from, -1)
    self.gain:SetPoint("BOTTOMLEFT", 1 + from, 1)
    self.gain:SetWidth(math.max(1, math.min(width - 2 - from, (width - 2) * round.xp / maximum)))
    self.gain:SetShown(now < maximum)
end

-- The zones -------------------------------------------------------------------------

local function zoneRow(self, index)
    local row = self.zoneRows[index]
    if row then
        return row
    end
    row = Theme.plate(self.scroll.content)
    row:SetHeight(84)
    row.name = Theme.text(row, "panel", colors.goldTitle)
    row.name:SetPoint("TOPLEFT", 14, -11)
    row.name:SetWordWrap(false)
    row.why = Theme.text(row, "body", colors.text)
    row.why:SetPoint("TOPLEFT", 14, -33)
    row.why:SetWordWrap(false)
    row.counts = Theme.text(row, "meta", colors.muted)
    row.counts:SetPoint("TOPLEFT", 14, -56)
    row.counts:SetWordWrap(false)
    row.choose = button(row, "primary", texts.choose, function()
        self.zone, self.picking, self.selected = row.zone, false, nil
        self:draw()
    end)
    row.choose:SetPoint("TOPRIGHT", -12, -9)
    row.later = button(row, "secondary", texts.later, function()
        self.zone = nil
        self.core.tours:later(row.zone)
    end, texts.laterTip)
    row.later:SetPoint("BOTTOMRIGHT", -12, 9)
    self.zoneRows[index] = row
    return row
end

function Page:drawZones(width)
    local zones = self.core.tours:zones() or {}
    for index = 1, math.max(#zones, #self.zoneRows) do
        local zone = zones[index]
        local row = zone and zoneRow(self, index) or self.zoneRows[index]
        row:SetShown(zone ~= nil)
        if zone then
            row.zone = zone.id
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(index - 1) * 92)
            row:SetWidth(width)
            for _, text in ipairs({ row.name, row.why, row.counts }) do
                text:SetWidth(width - 150)
            end
            Theme.setText(row.name, display(zone.name))
            Theme.setText(row.why, self:reason(zone, index))
            Theme.setText(row.counts, Words.counts(zone))
        end
    end
    return #zones * 92
end

-- Drawing ---------------------------------------------------------------------------

local function place(region, parent, x, y, width, height)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    region:SetSize(math.max(1, width), math.max(1, height))
end

-- What there is without a round: the zones to choose, or why there is none.
local function drawWithout(self, width, height, message)
    for _, region in ipairs({ self.meanwhile, self.map, self.detail, self.worth, self.bar }) do
        region:Hide()
    end
    self.skip:Hide()
    self.guide:Hide()
    for _, row in ipairs(self.rows) do
        row:Hide()
    end
    self.why:SetWidth(width)
    local bottom = 0
    if self.picking then
        bottom = self:drawZones(width - 20)
    else
        for _, row in ipairs(self.zoneRows) do
            row:Hide()
        end
    end
    place(self.scroll, self.frame, 0, 56, width - 18, height - 56)
    self.scroll:SetShown(self.picking == true)
    self.scroll.content:SetWidth(width - 20)
    Widgets.fitScroll(self.scroll, bottom)
    self.message:SetShown(message ~= nil)
    self.message:SetWidth(width)
    Theme.setText(self.message, message or "")
end

function Page:draw()
    self.core.tours:look()
    local width, height = self.frame:GetWidth() or 0, self.frame:GetHeight() or 0
    if width < 2 then
        width, height = 900, 560
    end
    local tours = self.core.tours
    local zones, zone = tours:zones(), self:current()
    self.change:SetShown(zones ~= nil and #zones > 0 and (zone ~= nil or self.picking == true))
    Theme.setText(self.change, self.picking and texts.back or texts.change)
    fit(self.change)
    self.change:ClearAllPoints()
    if self.picking and zones and #zones > 0 then
        self.change:SetPoint("TOPRIGHT", 0, 0)
        Theme.setText(self.title, texts.zones)
        local without = self.without and addon.NameCatalog.zoneName(self.core.platform, self.without)
        Theme.setText(self.why, without and texts.noTour:format(display(without)) or texts.changeTip)
        drawWithout(self, width, height)
        return
    end
    self.picking, self.without = false, nil
    local round
    if zone then
        round = tours:read(zone)
    end
    if not round or #round.stops == 0 and round.done == 0 then
        local row = zone and tours:row(zone)
        Theme.setText(self.title, row and display(row.name) or texts.zones)
        Theme.setText(self.why, "")
        self.change:SetPoint("TOPRIGHT", 0, 0)
        drawWithout(self, width, height, (not zones or zone and not round) and texts.reading or texts.empty)
        return
    end
    self.message:Hide()
    for _, row in ipairs(self.zoneRows) do
        row:Hide()
    end
    local left = math.floor((width - GAP) * 0.47)
    local right = width - left - GAP
    local position = 2
    for index, row in ipairs(zones or {}) do
        position = row.id == zone and index or position
    end
    self.change:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", left, 0)
    self.title:SetWidth(left - self.change:GetWidth() - 10)
    Theme.fitText(self.title, display(round.name), "bar", left - self.change:GetWidth() - 10)
    self.why:SetWidth(left)
    Theme.setText(self.why, self:reason(round.row, position))

    -- The stop pressed, else the first one.
    self.shown = round.stops[1]
    for _, stop in ipairs(round.stops) do
        if stop.number == self.selected then
            self.shown = stop
        end
    end
    if self.shown ~= nil and self.shown.number ~= self.selected then
        self.selected = nil
    end

    local foot = 0
    local row = round.meanwhile[1]
    self.meanwhile:SetShown(row ~= nil)
    if row then
        foot = 46
        place(self.meanwhile, self.frame, 0, height - 38, left, 38)
        local count = Stops.progress(row.objective)
        local target = row.target and addon.GameNames.npc(row.target, true)
        Theme.setText(
            self.meanwhile.text,
            table.concat({
                display(target or row.mission.name),
                count and Theme.colored(count, colors.successText) or "",
                target and Theme.colored(display(row.mission.name), colors.muted) or "",
            }, "  ")
        )
    end
    self.scroll:Show()
    place(self.scroll, self.frame, 0, 56, left - 14, height - 56 - foot)
    self.scroll.content:SetWidth(left - 18)
    Widgets.fitScroll(self.scroll, self:drawStops(round, left - 18))

    local mapHeight = math.floor(math.min(right * 2 / 3, height - 190))
    local mapWidth = math.floor(mapHeight * 1.5)
    self.map:Show()
    place(self.map, self.frame, width - right, 0, mapWidth, mapHeight)
    self:drawMap(round, mapWidth, mapHeight)
    self.detail:SetShown(self.shown ~= nil)
    local top = mapHeight + 12
    if self.shown then
        place(self.detail, self.frame, width - right, top, right - 18, height - top - 48)
        Widgets.fitScroll(self.detail, self:drawDetail(round, right - 20))
    end

    local under = tours:under()
    local guided = under ~= nil and under.zone == zone
    Theme.setText(self.guide, guided and texts.stop or texts.guide)
    Theme.styleButton(self.guide, guided and "secondary" or "primary")
    fit(self.guide)
    self.guide:ClearAllPoints()
    self.guide:SetPoint("BOTTOMRIGHT", 0, 0)
    self.guide:Show()
    fit(self.skip)
    self.skip:SetShown(
        guided and self.shown == round.stops[1] and addon.QuestTours.skippable(self.shown) or false
    )
    self.skip:ClearAllPoints()
    self.skip:SetPoint("RIGHT", self.guide, "LEFT", -8, 0)
    local free = right - self.guide:GetWidth() - (self.skip:IsShown() and self.skip:GetWidth() + 8 or 0) - 20
    self.worth:ClearAllPoints()
    self.worth:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", width - right, 16)
    self.worth:SetWidth(free)
    self.bar:ClearAllPoints()
    self.bar:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", width - right, 2)
    self:drawWorth(round, math.max(60, free))
end
