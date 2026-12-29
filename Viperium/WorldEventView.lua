local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Date, Events = Theme.colors, addon.CalendarDate, addon.WorldEvents
-- Scoperte › Feste del gioco: the guide of the game event running now. It
-- opens on what the event is, what this character can get and which events come
-- next. The page exists
-- only while at least one runs (Base.lua, pageAvailable).
local View = {}
View.__index = View
addon.WorldEventView = View

local stripHeight, barHeight, gap = 112, 32, 14
local mapWidth = 76
local overview = 0
local tileHeight, tileWidth, tileGap = 66, 270, 8
-- The dates to come, beside the rewards or under them on a narrow page.
local sideWidth, sideGap, sideRow, twoColumns = 250, 28, 34, 760

function View.new(core, frame, heading)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane, section = overview }, View)
    local strip = CreateFrame("Frame", nil, pane)
    strip:SetPoint("TOPLEFT")
    strip:SetPoint("TOPRIGHT")
    strip:SetHeight(stripHeight)
    self.cover = addon.Art.banner(strip, core.platform, Theme.hex("#0A0F0D"), true)
    self.cover:SetPoint("TOPLEFT", 1, -1)
    self.cover:SetPoint("BOTTOMRIGHT", -1, 1)
    local top = CreateFrame("Frame", nil, strip)
    top:SetAllPoints()
    top:SetFrameLevel((strip:GetFrameLevel() or 1) + 4)
    Theme.outline(top, colors.divider)
    self.meta = Theme.text(top, "meta", colors.successText)
    self.meta:SetPoint("BOTTOMLEFT", 18, 70)
    self.name = Theme.text(top, "banner", colors.goldBright)
    self.name:SetPoint("BOTTOMLEFT", 18, 34)
    self.left = Theme.text(top, "body", colors.railText)
    self.left:SetPoint("BOTTOMLEFT", 18, 14)
    for _, line in ipairs({ self.meta, self.name, self.left }) do
        line:SetPoint("RIGHT", -150, 0)
        line:SetWordWrap(false)
    end
    self.follow = addon.FollowButton.new(top, core)
    self.follow:SetPoint("BOTTOMRIGHT", -14, 14)
    -- With two events at once, the first bar chooses between them.
    self.events = Theme.segmentedBar(pane, barHeight, function(key)
        self:open(key)
    end)
    self.sections = Theme.segmentedBar(pane, barHeight, function(index)
        self:show(index)
    end)
    self.panel = CreateFrame("Frame", nil, pane)
    self.scroll = Widgets.scrollFrame(self.panel)
    self.blocks = addon.GuideBlocks.new(core, self.scroll.content)
    self.next = CreateFrame("Frame", nil, self.scroll.content)
    self.next.title = Theme.text(self.next, "panel", colors.goldTitle)
    self.next.title:SetPoint("TOPLEFT")
    self.next.title:SetText(L.worldEventNext)
    self.next.rows = {}
    pane:HookScript("OnSizeChanged", function()
        self:refresh()
    end)
    return self
end

--- Shows an event running now, from its first page.
function View:open(key)
    self.key = key
    self:show(overview)
end

function View:show(section)
    self.section = section
    self.scroll:SetVerticalScroll(0)
    self:refresh(true)
end

local function newItem(parent)
    local pill = CreateFrame("Button", nil, parent)
    pill:SetHeight(22)
    Widgets.itemIcon(pill, 20, 0)
    pill.name = Theme.text(pill, "meta", colors.text)
    pill.name:SetPoint("LEFT", 26, 0)
    pill.name:SetWordWrap(false)
    return pill
end

local function newCard(parent)
    local card = CreateFrame("Frame", nil, parent)
    Theme.rectangle(card, colors.surface):SetAllPoints()
    Theme.outline(card, colors.divider)
    card.chip = Theme.chip(card, "grey")
    card.chip:SetPoint("TOPRIGHT", -10, -9)
    card.name = Theme.text(card, "body", colors.goldTitle)
    card.name:SetPoint("TOPLEFT", 12, -11)
    card.name:SetWordWrap(false)
    card.meta = Theme.text(card, "meta", colors.muted)
    card.meta:SetPoint("TOPLEFT", 12, -30)
    card.meta:SetWordWrap(false)
    card.text = Theme.text(card, "body", colors.text)
    card.text:SetWordWrap(true)
    card.map = Theme.actionButton(card, "secondary", L.dungeonLootMap, mapWidth, function()
        local place = Events.place(card.platform, card.block)
        if place then
            addon.WorldMap.open(card.platform, place.map, place.x, place.y, card.label)
        end
    end, 26)
    card.map:SetPoint("BOTTOMRIGHT", -10, 9)
    card.items = {}
    return card
end

local chips = { done = "green", active = "gold", ready = "gold", todo = "sky", soon = "grey", level = "grey" }

local function dayMonth(at)
    local _, month, day = Date.parts(Date.toRome(at))
    return ("%d/%d"):format(day, month)
end

-- The chip of a card: how the quest stands, or the level it asks for.
function View:chip(event, block)
    local level = block.level
    if not block.quest then
        if level and self.level and self.level < level then
            return "grey", L.worldEventFrom:format(level)
        end
        return nil
    end
    local status = self.states[block.quest]
    if status == "level" then
        return chips.level, L.worldEventFrom:format(level)
    elseif status == "soon" then
        return chips.soon, L.worldEventOpens:format(dayMonth(Events.opens(event, block)))
    elseif status == "todo" and block.skill then
        return chips.todo, ("%s %d"):format(block.skill[1], block.skill[2])
    end
    if status == "active" and addon.Navigation.questStage(self.core.platform, block.quest) == "ready" then
        status = "ready"
    end
    return chips[status], L.worldEventStates[status]
end

function View:addCard(event, block)
    local blocks, platform = self.blocks, self.core.platform
    local card = blocks:block("event", newCard)
    local width, place = blocks.width, Events.place(platform, block)
    card:SetWidth(width)
    local style, caption = self:chip(event, block)
    card.chip:SetShown(style ~= nil)
    if style then
        Theme.setChip(card.chip, style, caption)
    end
    local name = block.quest and addon.GameNames.quest(block.quest, block.card) or block.card
    Theme.setText(card.name, Widgets.display(name))
    card.name:SetWidth(math.max(40, width - 34 - (style and card.chip:GetWidth() or 0)))
    local parts = {}
    local zone = place and addon.NameCatalog.zoneName(platform, place.map)
    if zone then
        parts[1] = place.x and L.worldEventPlace:format(Widgets.display(zone), place.x, place.y)
            or Widgets.display(zone)
    end
    if block.quest and block.level then
        parts[#parts + 1] = L.worldEventLevel:format(block.level)
    end
    if block.xp then
        parts[#parts + 1] = L.activityXP:format(addon.grouped(block.xp))
    end
    local meta = table.concat(parts, " · ")
    Theme.setText(card.meta, meta)
    card.meta:SetWidth(width - 24)
    local y = meta ~= "" and 48 or 32
    local mapped = place ~= nil and addon.WorldMap.available(platform)
    card.platform, card.block, card.label = platform, block, block.card
    card.map:SetShown(mapped)
    local room = width - 24 - (mapped and mapWidth + 12 or 0)
    card.text:ClearAllPoints()
    card.text:SetPoint("TOPLEFT", 12, -y)
    card.text:SetWidth(room)
    Theme.setText(card.text, block.text)
    y = y + addon.GuideBlocks.height(card.text, 16) + 6
    local x = 0
    for index = 1, math.max(#card.items, #(block.items or {})) do
        local item = block.items and block.items[index]
        local pill = card.items[index] or newItem(card)
        card.items[index] = pill
        pill:SetShown(item ~= nil)
        Widgets.setItem(pill, item and item[1])
        if item then
            Theme.setText(pill.name, Widgets.display(addon.GameNames.item(item[2])))
            pill.name:SetTextColor(unpack(Theme.qualityColor(Theme.itemQuality(item[1]))))
            local wide = math.min(room, math.ceil(Theme.textWidth(pill.name, 7)) + 30)
            if x > 0 and x + wide > room then
                x, y = 0, y + 24
            end
            pill.name:SetWidth(wide - 26)
            pill:SetWidth(wide)
            pill:ClearAllPoints()
            pill:SetPoint("TOPLEFT", 12 + x, -y)
            x = x + wide + 16
        end
    end
    local height = math.max(mapped and 66 or 0, y + (x > 0 and 24 or 0) + 6)
    card:SetHeight(height)
    blocks.y = blocks.y + height + 6
end

local function newTile(parent)
    local tile = Theme.surface(parent, function(control)
        control.view:show(control.section)
    end)
    tile:SetHeight(tileHeight)
    Theme.outline(tile, colors.divider)
    Widgets.itemIcon(tile, 40, 10)
    tile.chip = Theme.chip(tile, "grey")
    tile.chip:SetPoint("TOPRIGHT", -8, -8)
    tile.name = Theme.text(tile, "body", colors.text)
    tile.name:SetPoint("TOPLEFT", 60, -10)
    tile.name:SetPoint("RIGHT", tile.chip, "LEFT", -8, 0)
    tile.name:SetWordWrap(false)
    tile.note = Theme.text(tile, "meta", colors.secondary)
    tile.note:SetPoint("TOPLEFT", 60, -31)
    tile.note:SetWordWrap(true)
    return tile
end

local function tileChip(event, row)
    if row.state == "done" then
        return "green", L.worldEventOwned
    elseif row.state == "soon" then
        local quest = event.guide.quests[row.item.quest]
        return "sky", L.worldEventOpens:format(dayMonth(Events.opens(event, quest)))
    end
    return "grey", L.worldEventKinds[row.item.kind]
end

-- What the event is, then the rewards side by side.
function View:addOverview(event)
    local blocks = self.blocks
    blocks:text(event.guide.intro)
    if #self.rewards > 0 then
        blocks:title(L.worldEventRewards)
    end
    local columns = math.max(1, math.floor((blocks.width + tileGap) / (tileWidth + tileGap)))
    local wide = math.floor((blocks.width - (columns - 1) * tileGap) / columns)
    local top = blocks.y
    for index, row in ipairs(self.rewards) do
        local column, line = (index - 1) % columns, math.floor((index - 1) / columns)
        blocks.y = top + line * (tileHeight + tileGap)
        local tile, item = blocks:block("tile", newTile), row.item
        tile:ClearAllPoints()
        tile:SetPoint("TOPLEFT", 12 + column * (wide + tileGap), -blocks.y)
        tile:SetWidth(wide)
        tile.view, tile.section = self, item.section
        Widgets.setItem(tile, item[1])
        tile.itemIcon:SetAlpha(row.state == "done" and 0.5 or 1)
        Theme.setChip(tile.chip, tileChip(event, row))
        Theme.setText(tile.name, Widgets.display(addon.GameNames.item(item[2])))
        tile.name:SetTextColor(unpack(Theme.qualityColor(Theme.itemQuality(item[1]))))
        tile.note:SetWidth(wide - 70)
        Theme.setText(tile.note, item.note)
    end
    blocks.y = top + math.ceil(#self.rewards / columns) * (tileHeight + tileGap)
    if #self.later > 0 then
        blocks:title(L.worldEventLater)
        local names = {}
        for index, row in ipairs(self.later) do
            local name = Widgets.display(addon.GameNames.item(row.item[2]))
            names[index] = L.worldEventLaterItem:format(name, row.level)
        end
        blocks:text(table.concat(names, " · "), true)
    end
end

-- The events to come with their first day.
function View:drawNext(at, width)
    local rows = Events.upcoming(at)
    for index = 1, math.max(#rows, #self.next.rows) do
        local entry, row = rows[index], self.next.rows[index]
        if not row then
            row = CreateFrame("Frame", nil, self.next)
            row:SetHeight(sideRow)
            Theme.line(row, "BOTTOM", colors.divider)
            row.date = Theme.text(row, "meta", colors.muted)
            row.date:SetPoint("RIGHT")
            row.date:SetWordWrap(false)
            row.name = Theme.text(row, "body", colors.text)
            row.name:SetPoint("LEFT")
            row.name:SetPoint("RIGHT", row.date, "LEFT", -8, 0)
            row.name:SetWordWrap(false)
            row:SetPoint("TOPLEFT", 0, -24 - (index - 1) * sideRow)
            self.next.rows[index] = row
        end
        row:SetShown(entry ~= nil)
        if entry then
            local _, month, day = Date.parts(Date.toRome(entry.start))
            row:SetWidth(width)
            Theme.setText(row.name, L.worldEventShort[entry.key])
            Theme.setText(row.date, L.worldEventStarts:format(day, L.calendarMonths[month]:lower()))
        end
    end
    self.next:SetSize(width, 24 + #rows * sideRow)
    return #rows > 0
end

function View:addSection(event)
    for _, block in ipairs(event.guide.sections[self.section].blocks) do
        if not (block.away and not event.away or block.home and event.away) then
            if block.card then
                self:addCard(event, block)
            elseif block.step then
                self.blocks:step(block.step, block.number)
            elseif block.title then
                self.blocks:title(block.title)
            else
                self.blocks:text(block.text)
            end
        end
    end
end

function View:layout(event, width, at)
    local top = stripHeight + gap
    self.events:SetShown(#self.running > 1)
    if #self.running > 1 then
        local items = {}
        for index, row in ipairs(self.running) do
            items[index] = { row.key, L.worldEventShort[row.key] }
        end
        self.events:set(items)
        self.events:select(event.key)
    end
    local items = { { overview, L.worldEventOverview } }
    for index, section in ipairs(event.guide.sections) do
        items[index + 1] = { index, section.name }
    end
    self.sections:set(items)
    self.sections:select(self.section)
    self.sections:ClearAllPoints()
    self.sections:SetPoint("TOPLEFT", 0, -top)
    if self.events:IsShown() then
        -- On the same line when both fit, else under it.
        local together = self.sections:GetWidth() + self.events:GetWidth() + 20 <= width
        top = top + (together and 0 or barHeight + 8)
        self.events:ClearAllPoints()
        self.events:SetPoint(together and "TOPRIGHT" or "TOPLEFT", 0, -top)
    end
    self.panel:ClearAllPoints()
    self.panel:SetPoint("TOPLEFT", 0, -top - barHeight - gap)
    self.panel:SetPoint("BOTTOMRIGHT")
    local across = self.section == overview and width >= twoColumns
    self.blocks:begin(width - 48 - (across and sideWidth + sideGap or 0))
    self.next:SetShown(false)
    if self.section == overview then
        self:addOverview(event)
        local shown = self:drawNext(at, across and sideWidth or width - 48)
        self.next:SetShown(shown)
        self.next:ClearAllPoints()
        self.next:SetPoint(
            "TOPLEFT",
            across and width - 24 - sideWidth or 12,
            across and -10 or -self.blocks.y - 12
        )
        local bottom = self.next:GetHeight() + (across and 10 or self.blocks.y + 12)
        self.blocks.y = shown and math.max(self.blocks.y, bottom) or self.blocks.y
    else
        self:addSection(event)
    end
    self.blocks:finish()
end

--- "sabato 2 gennaio alle 06:00", in realm time.
local function ending(at)
    local _, month, day, hour, minute, weekday = Date.parts(Date.toRome(at))
    return L.worldEventUntil:format(
        L.dashboardWeekdays[weekday],
        day,
        L.calendarMonths[month]:lower(),
        hour,
        minute
    )
end

-- The rewards for this character, noted in the mark with what the client
-- learns later: the quality that colors a name.
function View:readRewards(event, member, at, mark)
    local platform, ranks = self.core.platform, {}
    local known = addon.ProfileReader.professions(platform, at)
    for _, row in ipairs(known and known.values or {}) do
        ranks[row.id] = row.rank
    end
    self.rewards, self.later = Events.rewards(platform, event, member, ranks, at)
    for _, row in ipairs(self.rewards) do
        mark[#mark + 1] = row.item[1] .. row.state .. tostring(Theme.itemQuality(row.item[1]))
    end
    for _, row in ipairs(self.later) do
        mark[#mark + 1] = row.item[1] .. "@" .. row.level
    end
end

function View:refresh(force)
    local core = self.core
    local platform, at = core.platform, core.platform:serverTime()
    local width = math.floor(self.pane:GetWidth() or 0)
    -- A rehearsal shows the guides of events that are not running.
    local running = self.rehearsal and Events.sample(at) or Events.active(at)
    if #running == 0 or width <= 1 then
        return
    end
    local event = running[1]
    for _, row in ipairs(running) do
        if row.key == self.key then
            event = row
        end
    end
    if self.key ~= event.key then
        self.key, self.section = event.key, overview
        self.scroll:SetVerticalScroll(0)
    end
    self.running = running
    local member = core.roster and core.roster.members and core.roster.members[core.character]
    self.level = member and member.level
    -- Drawn again only when something shown changed.
    local mark = { event.key, self.section, width, self.level or 0, #running, tostring(event.away) }
    self.states = {}
    for _, section in ipairs(event.guide.sections) do
        for _, block in ipairs(section.blocks) do
            if block.quest then
                local status = Events.status(platform, event, block, self.level, at)
                self.states[block.quest] = status
                mark[#mark + 1] = status == "active" and addon.Navigation.questStage(platform, block.quest)
                    or status
            end
        end
    end
    if self.section == overview then
        self:readRewards(event, member, at, mark)
    end
    mark = table.concat(mark, ":")
    if not force and self.mark == mark then
        return
    end
    self.mark = mark
    local guide = event.guide
    self.cover:set({ file = addon.Art.picture(guide.cover) })
    Theme.setText(self.name, guide.name)
    Theme.setText(self.meta, guide.native .. " · " .. ending(event.finish))
    addon.FollowButton.set(self.follow, addon.Guides.id("holiday", event.key))
    Theme.setText(self.left, guide.summary)
    self:layout(event, width, at)
end
