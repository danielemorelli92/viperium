local _, addon = ...
local Dashboard = {}
Dashboard.__index = Dashboard
addon.Dashboard = Dashboard

local L, Theme, colors, Order = addon.L, addon.Theme, addon.Theme.colors, addon.Order
local Settings = addon.HomeSettings
-- Cards of the guild agenda, the page each opens and its Home section.
local ids = {
    "orders",
    "calendar",
    "competitions",
    "groups",
    "help",
    "announcements",
    "personal",
    "working",
    "upgrades",
}
local pages = {
    orders = "crafting",
    personal = "crafting",
    working = "crafting",
    upgrades = "upgrades",
    calendar = "calendar",
    groups = "groups",
    help = "groups",
    competitions = "competitions",
    announcements = "announcements",
}
local sections = {
    orders = "orders",
    personal = "orders",
    working = "orders",
    upgrades = "orders",
    calendar = "events",
    competitions = "events",
    groups = "groups",
    help = "groups",
    announcements = "announcements",
}
-- Automatic order weights from the specification (S11).
local weights = { action = 0.30, frequency = 0.25, recent = 0.20, relevance = 0.15, urgency = 0.10 }
Dashboard.weights = weights

--- The visible agenda cards, the most useful first. Orders this character
--- can craft always lead.
function Dashboard.rank(layout, values, now)
    local usage = layout.usage or {}
    local position, scores, visible = {}, {}, {}
    for index, id in ipairs(ids) do
        position[id] = index
        local number, use = values[id] or 0, usage[id] or {}
        local action = number > 0 and 1 or 0
        local last = use.at or 0
        scores[id] = weights.action * action
            + weights.frequency * math.min((use.count or 0) / 20, 1)
            + weights.recent * math.max(0, 1 - math.max(0, now - last) / 604800)
            + weights.relevance * math.min(number / 5, 1)
            + weights.urgency * (id == "calendar" and action or 0)
        if addon.pageAvailable(pages[id]) and Settings.shown(layout, sections[id]) then
            visible[#visible + 1] = id
        end
    end
    table.sort(visible, function(a, b)
        if (values.orders or 0) > 0 and ((a == "orders") ~= (b == "orders")) then
            return a == "orders"
        elseif scores[a] ~= scores[b] then
            return scores[a] > scores[b]
        end
        return position[a] < position[b]
    end)
    return visible
end

function Dashboard:layout()
    local settings, guid = self.core.settings, self.core.character
    if type(settings.dashboard) ~= "table" then
        settings.dashboard = {}
    end
    local root = settings.dashboard
    if type(root.shared) ~= "table" then
        root.shared = {}
    end
    if type(root.characters) ~= "table" then
        root.characters = {}
    end
    if root.perCharacter and guid then
        if type(root.characters[guid]) ~= "table" then
            root.characters[guid] = {}
        end
        return root.characters[guid], root
    end
    return root.shared, root
end

function Dashboard:measure(at)
    local core = self.core
    local values = {
        orders = core.crafting:availableCount(),
        personal = 0,
        working = 0,
        upgrades = #core.upgrades.crafted,
        calendar = 0,
        groups = 0,
        help = 0,
        competitions = 0,
        announcements = #core.announcements:list(at),
    }
    for _, row in ipairs(core.crafting:list()) do
        if addon.Order.open(row, at) then
            if row.owner == core.character then
                values.personal = values.personal + 1
            end
            if row.assignee == core.character then
                values.working = values.working + 1
            end
        end
    end
    for _, row in pairs(core.calendar:data() or {}) do
        local event = row.current
        if
            not event.cancelled
            and event.start >= at
            and event.start < at + 86400
            and core.roster.members[event.owner]
        then
            values.calendar = values.calendar + 1
        end
    end
    for _, entry in ipairs(core.groups:ready() and core.groups:list(nil, at) or {}) do
        if entry.dashboard then
            local id = entry.row.kind == "help" and "help" or "groups"
            values[id] = values[id] + 1
        end
    end
    for _, row in pairs(core.competitions:data() or {}) do
        if
            not row.seal
            and not row.cancelled
            and addon.CompetitionModel.limit(row.event) > at
            and core.roster.members[row.event.owner]
        then
            values.competitions = values.competitions + 1
        end
    end
    return values
end

-- Home (mockup board Home): the shell titles the page "Da fare oggi" with
-- the date. First the guild's items for today, then the suggestions for the
-- character's level (HomeAdvice), which are never empty, then the Ordini
-- aperti, Prossimi eventi and Gruppi in cerca panels.
local rowHeight, stripHeight, panelRows, maxActions = 50, 28, 5, 9
local leadHeight = 104
-- The line of items under an expedition, and the rows of missing readings.
local itemsHeight, maxItems, dataHeight = 26, 3, 28
-- Rows the suggestions always keep, one for each kind, whatever the guild
-- has for today, and the lines a busy panel keeps.
local adviceRows, panelLines = 4, 3
-- The caption over the suggestions of one kind.
local groupHeight = 22
local Date = addon.CalendarDate
local display = addon.Widgets.display

local function iconTile(parent)
    local tile = CreateFrame("Button", nil, parent)
    tile:SetSize(44, 44)
    tile:SetPoint("LEFT", 14, 0)
    local fill = Theme.rectangle(tile, colors.content)
    fill:SetAllPoints()
    Theme.gradient(fill, Theme.hex("#0E1411"), Theme.hex("#2B3A2F"))
    tile.edges = Theme.outline(tile, colors.gold, 2, 0, "BORDER")
    tile.icon = Theme.icon(tile, "crafting", 26, colors.gold)
    tile.icon:SetPoint("CENTER")
    addon.Widgets.itemIcon(tile, 40, 2)
    tile.itemIcon:Hide()
    -- Picture tile: a client icon, the instance art or the zone map, clipped
    -- inside the frame.
    tile.clip = CreateFrame("Frame", nil, tile)
    tile.clip:SetPoint("TOPLEFT", 2, -2)
    tile.clip:SetPoint("BOTTOMRIGHT", -2, 2)
    if tile.clip.SetClipsChildren then
        tile.clip:SetClipsChildren(true)
    end
    tile.canvas = CreateFrame("Frame", nil, tile.clip)
    tile.canvas:SetAllPoints()
    tile.picture = tile.canvas:CreateTexture(nil, "ARTWORK")
    tile.picture:SetAllPoints()
    tile.mapTiles = {}
    tile.clip:Hide()
    -- Date tile: a red month strip and the day.
    tile.month = Theme.rectangle(tile, Theme.hex("#7E2219"), "ARTWORK")
    tile.month:SetPoint("TOPLEFT", 2, -2)
    tile.month:SetPoint("TOPRIGHT", -2, -2)
    tile.month:SetHeight(12)
    tile.monthText = Theme.text(tile, "label", { 1, 1, 1, 1 })
    tile.monthText:SetPoint("TOP", 0, -3)
    tile.day = Theme.text(tile, "panel", colors.goldBright)
    tile.day:SetPoint("CENTER", 0, -6)
    return tile
end

local function setArt(tile, value, platform)
    local Art = addon.Art
    local size = 40
    for _, texture in ipairs(tile.mapTiles) do
        texture:Hide()
    end
    if value.files and Art.setFirst(tile.picture, value.files) then
        tile.picture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        tile.picture:Show()
        return true
    end
    tile.picture:Hide()
    return value.map ~= nil and Art.drawMap(tile.canvas, platform, value.map, size, size, tile.mapTiles)
        or false
end

local function setTile(tile, kind, value, edge, platform)
    if kind == "art" then
        if setArt(tile, value, platform) then
            tile.clip:Show()
        else
            kind, value = "icon", value.glyph or "quest"
            tile.clip:Hide()
        end
    else
        tile.clip:Hide()
    end
    local date, item = kind == "date", kind == "item"
    tile.icon:SetShown(kind == "icon")
    tile.month:SetShown(date)
    tile.monthText:SetShown(date)
    tile.day:SetShown(date)
    if kind == "icon" then
        Theme.setIcon(tile.icon, value, colors.gold)
    elseif date then
        Theme.setText(tile.monthText, value.month)
        Theme.setText(tile.day, value.day)
    end
    if item then
        addon.Widgets.setItem(tile, value)
    else
        addon.Widgets.setItem(tile, nil)
    end
    Theme.setOutline(tile.edges, edge or colors.gold)
end

local function actionRow(parent, onAction, platform)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(rowHeight)
    row.divider = Theme.line(row, "BOTTOM", colors.divider)
    local level = row:GetFrameLevel() or 1
    -- The lead suggestion lies on a picture of its dungeon or zone, under the
    -- text layer.
    row.banner = addon.Art.banner(row, platform, colors.surface, true)
    row.banner:SetPoint("TOPLEFT", row, "TOP", -60, -1)
    row.banner:SetPoint("BOTTOMRIGHT", -1, 1)
    row.banner:SetFrameLevel(level + 1)
    row.banner:Hide()
    local front = CreateFrame("Frame", nil, row)
    front:SetAllPoints()
    front:SetFrameLevel(level + 2)
    row.front = front
    row.tile = iconTile(row)
    row.tile:SetFrameLevel(level + 3)
    row.title = Theme.text(front, "body", colors.text)
    Theme.font(row.title, "button")
    row.title:SetPoint("TOPLEFT", 72, -7)
    row.title:SetWordWrap(false)
    row.chip = Theme.chip(front, "gold", "")
    row.meta = Theme.text(front, "meta", colors.muted)
    row.meta:SetPoint("TOPLEFT", 72, -28)
    row.meta:SetWordWrap(false)
    row.action = Theme.actionButton(row, "secondary", "", 110, function()
        onAction(row)
    end)
    row.action:SetPoint("RIGHT", -14, 0)
    row.action:SetFrameLevel(level + 3)
    return row
end

-- An item an expedition offers: icon with its tooltip, name and the build it
-- is for.
local function itemPill(row)
    local pill = CreateFrame("Button", nil, row)
    pill:SetHeight(20)
    pill:SetFrameLevel((row:GetFrameLevel() or 1) + 3)
    addon.Widgets.itemIcon(pill, 18, 0)
    pill.name = Theme.text(pill, "meta", colors.text)
    pill.name:SetPoint("LEFT", 24, 0)
    pill.name:SetWordWrap(false)
    pill.build = Theme.text(pill, "meta", colors.goldTitle)
    pill.build:SetPoint("LEFT", pill.name, "RIGHT", 6, 0)
    pill.build:SetWordWrap(false)
    return pill
end

local function setItems(row, items)
    row.pills = row.pills or {}
    for index = 1, math.max(#row.pills, math.min(maxItems, #(items or {}))) do
        local item = items and items[index]
        local pill = row.pills[index] or itemPill(row)
        row.pills[index] = pill
        pill:SetShown(item ~= nil)
        addon.Widgets.setItem(pill, item and item.id)
        if item then
            Theme.setText(pill.name, display(item.name))
            pill.name:SetTextColor(unpack(Theme.qualityColor(Theme.itemQuality(item.id)) or colors.text))
            Theme.setText(pill.build, item.build and display(item.build) or "")
        end
    end
    row.itemsMore = row.itemsMore or Theme.text(row.front, "meta", colors.muted)
end

-- As many items as fit on the line; the others are counted.
local function layoutItems(row, room, top)
    local items = row.entry.items
    local x, shown = 0, 0
    for index, pill in ipairs(row.pills) do
        if items and items[index] then
            local build = items[index].build and Theme.textWidth(pill.build, 8) + 8 or 0
            local name = math.min(Theme.textWidth(pill.name, 8) + 2, math.max(40, room - 24 - build))
            local width = 24 + name + build
            local fits = x == 0 or x + width + 60 <= room
            pill:SetShown(fits)
            if fits then
                pill.name:SetWidth(name)
                pill:SetWidth(width)
                pill:ClearAllPoints()
                pill:SetPoint("TOPLEFT", 72 + x, -top)
                x, shown = x + width + 16, shown + 1
            else
                items = nil
            end
        else
            pill:Hide()
        end
    end
    local more = #(row.entry.items or {}) - shown
    Theme.setText(
        row.itemsMore,
        more == 1 and L.homeDungeonItemsMoreOne or more > 1 and L.homeDungeonItemsMore:format(more) or ""
    )
    row.itemsMore:ClearAllPoints()
    row.itemsMore:SetPoint("TOPLEFT", 72 + x, -top - 3)
end

local function entryHeight(entry)
    return entry.lead and leadHeight or rowHeight + (entry.items and itemsHeight or 0)
end

-- The lead row is taller and shows its picture.
local function setLead(row, subject)
    row.banner:SetShown(subject ~= nil)
    local content = rowHeight + (row.entry.items and itemsHeight or 0)
    local offset = subject and (leadHeight - content) / 2 or 0
    row.itemsTop = 49 + offset
    row.title:SetPoint("TOPLEFT", 72, -7 - offset)
    row.meta:SetPoint("TOPLEFT", 72, -28 - offset)
    if subject then
        row.banner:set(subject)
    end
end

local function fillRow(row, entry)
    row.entry = entry
    setTile(row.tile, entry.tileKind, entry.tileValue, entry.tileEdge, row.platform)
    Theme.setText(row.title, entry.title)
    row.title:SetTextColor(unpack(entry.titleColor or colors.text))
    Theme.setText(row.meta, entry.meta or "")
    setItems(row, entry.items)
    row.chip:SetShown(entry.chip ~= nil)
    if entry.chip then
        Theme.setChip(row.chip, entry.chipStyle or "gold", entry.chip)
    end
    Theme.styleButton(row.action, entry.primary and "primary" or "secondary")
    row.action:SetText(entry.action)
    Theme.setText(row.action.label, entry.action)
    row.action:SetWidth(math.max(92, math.ceil(Theme.textWidth(row.action.label, 8)) + 36))
end

local function layoutRow(row, width)
    local right = (row.action:GetWidth() or 110) + 30
    local room = math.max(40, width - 72 - right)
    local chipWidth = row.chip:IsShown() and row.chip:GetWidth() + 8 or 0
    local titleWidth = math.min(Theme.textWidth(row.title, 8) + 2, room - chipWidth)
    row.title:SetWidth(math.max(20, titleWidth))
    row.chip:ClearAllPoints()
    row.chip:SetPoint("LEFT", row.title, "RIGHT", 8, 0)
    row.meta:SetWidth(room)
    layoutItems(row, room, row.itemsTop)
end

-- One reading still missing: what to open and what it is for.
local function dataRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(dataHeight)
    row.icon = Theme.icon(row, "ring", 16, colors.gold)
    row.icon:SetPoint("LEFT", 14, 0)
    row.title = Theme.text(row, "body", colors.text)
    row.title:SetPoint("LEFT", 42, 0)
    row.title:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("LEFT", row.title, "RIGHT", 10, 0)
    row.meta:SetWordWrap(false)
    return row
end

-- "Dove fare missioni", "Professioni da alzare": one caption for each kind.
local function groupCaption(parent)
    local caption = CreateFrame("Frame", nil, parent)
    caption:SetHeight(groupHeight)
    Theme.rectangle(caption, Theme.hex("#FFFFFF", 0.03)):SetAllPoints()
    Theme.line(caption, "TOP", colors.dividerStrong)
    caption.label = Theme.text(caption, "label", colors.goldTitle)
    caption.label:SetPoint("LEFT", 14, 0)
    return caption
end

local function listPanel(parent, title, linkCaption, onLink)
    local panel = Theme.panel(parent, title)
    panel.lines = {}
    for index = 1, panelRows do
        local line = CreateFrame("Frame", nil, panel.body)
        line:SetHeight(22)
        line:SetPoint("TOPLEFT", 0, -(index - 1) * 25)
        line:SetPoint("TOPRIGHT", 0, -(index - 1) * 25)
        line.left = Theme.text(line, "body", colors.text)
        line.left:SetPoint("LEFT")
        line.left:SetWordWrap(false)
        line.right = Theme.text(line, "body", colors.muted)
        line.right:SetPoint("RIGHT")
        line.right:SetJustifyH("RIGHT")
        line.right:SetWordWrap(false)
        line.left:SetPoint("RIGHT", line.right, "LEFT", -8, 0)
        panel.lines[index] = line
    end
    panel.empty = Theme.text(panel.body, "body", colors.muted)
    panel.empty:SetPoint("TOPLEFT")
    panel.empty:SetPoint("TOPRIGHT")
    panel.link = Theme.link(panel, linkCaption, onLink)
    panel.link:SetPoint("BOTTOMLEFT", Theme.sizes.panelPadding, 8)
    return panel
end

local function fillPanel(panel, rows, count, empty)
    Theme.setText(panel.count, count > 0 and tostring(count) or "")
    for index, line in ipairs(panel.lines) do
        local row = rows[index]
        line:SetShown(row ~= nil)
        if row then
            Theme.setText(line.left, row[1])
            Theme.setText(line.right, row[2] or "")
            line.left:SetTextColor(unpack(row.color or colors.text))
        end
    end
    panel.empty:SetShown(#rows == 0)
    Theme.setText(panel.empty, empty)
end

function Dashboard.new(core, frame, heading, open)
    local sizes = Theme.sizes
    local pane = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -sizes.padX - 16, sizes.padBottom + 26)
    Theme.styleScrollBar(pane)
    local content = CreateFrame("Frame", nil, pane)
    content:SetSize(1, 1)
    pane:SetScrollChild(content)
    local self =
        setmetatable({ core = core, frame = frame, pane = pane, content = content, rows = {} }, Dashboard)
    -- The session's comparison of reputation rewards: the login preload ran
    -- it, Core:tick keeps it current; Home only reads it.
    self.reputationGains = core and core.reputationGains or addon.ReputationGains.new(core)
    local function activate(page, id, key)
        if not addon.pageAvailable(page) then
            return
        end
        if id then
            local layout = self:layout()
            layout.usage = layout.usage or {}
            local before = layout.usage[id] or {}
            layout.usage[id] =
                { at = core.platform:serverTime(), count = math.min(100, (before.count or 0) + 1) }
        end
        open(page, id, key)
    end
    self.activate = activate
    self.todo = Theme.plate(content)
    self.todo:SetPoint("TOPLEFT")
    for index = 1, maxActions do
        local row = actionRow(self.todo, function(control)
            local entry = control.entry
            if entry then
                activate(entry.page, entry.id, entry.target)
            end
        end, core and core.platform)
        row.platform = core and core.platform
        self.rows[index] = row
    end
    -- Reading, or every suggestion switched off in Personalizza.
    self.todoEmpty = Theme.text(self.todo, "body", colors.muted)
    self.agendaStrip = Theme.section(self.todo, L.homeAgenda)
    self.adviceStrip = Theme.section(self.todo, L.homeAdvice)
    for _, strip in ipairs({ self.agendaStrip, self.adviceStrip }) do
        strip:SetHeight(stripHeight)
    end
    self.captions = {}
    -- "Completa i dati di Viperium": shown only while a reading is missing.
    self.dataBox = Theme.plate(content)
    self.dataBox.strip = Theme.section(self.dataBox, L.homeDataTitle)
    self.dataBox.strip:SetHeight(stripHeight)
    self.dataBox.strip:SetPoint("TOPLEFT", 1, -1)
    self.dataBox.strip:SetPoint("TOPRIGHT", -1, -1)
    Theme.setText(self.dataBox.strip.meta, L.homeDataMeta)
    self.dataBox.rows = {}
    self.dataBox:Hide()
    self.customize = Theme.link(self.todo, L.homeCustomize, function()
        self:openSettings()
    end)
    self.ordersPanel = listPanel(content, L.homeOpenOrders, L.homeSeeAll, function()
        activate("crafting", "orders")
    end)
    self.eventsPanel = listPanel(content, L.homeUpcomingEvents, L.homeOpenCalendar, function()
        activate("calendar", "calendar")
    end)
    self.groupsPanel = listPanel(content, L.homeGroups, L.homeSeeGroups, function()
        activate("groups", "groups")
    end)
    return self
end

--- Opens "Personalizza la Home" over the page.
function Dashboard:openSettings()
    self.settings = self.settings
        or Settings.new(self.pane, self.frame, function()
            return self:layout()
        end, function()
            self:refresh(true)
        end)
    self.settings:open()
end

-- Comparing every recipe of a profession is most of the work of this page. The
-- answer is kept for a while; what changes it (bags, quests, equipment, a new
-- reading, the skill or the level) clears it at once. Only prices may wait.
local stepKept = 30

function Dashboard:professionStep(id, context)
    local rank = context.skills and context.skills[id]
    local at = self.core.platform:serverTime()
    local kept = self.professionSteps[id]
    if not kept or kept.rank ~= rank or kept.level ~= context.level or at >= kept.til then
        local step = addon.ProfessionStep.read(self.core, id, context.level)
        -- The level of what it crafts may still be on its way from the server.
        local waiting = step and step.crafted and not step.requiredLevel
        kept = {
            til = at + (waiting and 5 or stepKept),
            rank = rank,
            level = context.level,
            step = step,
        }
        self.professionSteps[id] = kept
    end
    return kept.step
end

-- The suggestions for this character, as action rows.
function Dashboard:suggestions(layout, snapshot, loading, limit)
    local core = self.core
    local reputations, context = addon.ReputationGuide.read(core)
    if not context then
        return {}
    end
    local members = core.roster and core.roster.members
    local member = members and members[core.character]
    local hidden = {}
    for _, id in ipairs(Settings.advice) do
        hidden[id] = not Settings.shown(layout, id)
    end
    local rows = addon.HomeAdvice.list({
        platform = core.platform,
        level = context.level,
        classID = member and member.classID,
        raceID = member and member.raceID,
        snapshot = snapshot,
        loading = loading,
        skills = context.skills,
        reputations = reputations,
        context = context,
        gains = self.gains,
        nextStep = function(id)
            return self:professionStep(id, context)
        end,
        focus = Settings.lead(layout),
        hidden = hidden,
    }, limit)
    for _, row in ipairs(rows) do
        local art = addon.Art.adviceTile(core.platform, row)
        row.tileKind = art and "art" or row.item and "item" or "icon"
        row.tileValue = art or row.item or row.icon
        row.tileEdge = not art and row.item and Theme.qualityColor(Theme.itemQuality(row.item)) or nil
        row.chipStyle = row.chipStyle or "grey"
        row.action = L.homeSectionActions[row.section]
    end
    return rows, context.level
end

-- The readings still missing, one row each; returns the height of the box,
-- 0 when nothing is missing.
function Dashboard:presentData(missing, width, top)
    local box = self.dataBox
    box:SetShown(#missing > 0)
    for index = 1, math.max(#box.rows, #missing) do
        local entry, row = missing[index], box.rows[index] or dataRow(box)
        box.rows[index] = row
        row:SetShown(entry ~= nil)
        if entry then
            Theme.setText(row.title, entry.title)
            Theme.setText(row.meta, entry.meta)
            local title = math.min(Theme.textWidth(row.title, 8) + 2, width - 60)
            row.title:SetWidth(title)
            row.meta:SetWidth(math.max(1, width - 66 - title))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 1, -1 - stripHeight - (index - 1) * dataHeight)
            row:SetPoint("TOPRIGHT", -1, -1 - stripHeight - (index - 1) * dataHeight)
        end
    end
    if #missing == 0 then
        return 0
    end
    local height = stripHeight + #missing * dataHeight + 2
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", 0, -top)
    box:SetSize(width, height)
    return height
end

-- Name of a profession id from the profiles the client holds.
function Dashboard:professionName(id)
    self.professionNames = self.professionNames or {}
    local cached = self.professionNames[id]
    if cached then
        return cached
    end
    local core = self.core
    local data = core.crafting:data(false)
    local guids = { core.character }
    for guid in pairs(data and data.artisans or {}) do
        guids[#guids + 1] = guid
    end
    for _, guid in ipairs(guids) do
        local profile = core.profiles:memberProfile(guid)
        for _, skill in ipairs(profile and profile.professions and profile.professions.values or {}) do
            if skill.id == id and addon.Profile.validText(skill.name, 64) then
                self.professionNames[id] = skill.name
                return skill.name
            end
        end
    end
    return nil
end

function Dashboard:orderTitle(order)
    local core = self.core
    if order.service then
        local name = addon.GameNames.recipe(core.crafting:recipeName(order))
        return L.craftServiceName:format(name or L.craftServiceUnknown:format(order.recipe))
    end
    return addon.GameNames.item((addon.DeliveryReader.itemInfo(core.platform, order.item)))
        or L.pickerUnknownItem
end

function Dashboard:memberName(guid)
    local member = guid and self.core.roster.members[guid]
    return member and display(member.target or member.name) or L.none
end

-- Open orders on the board I can see, and those I can craft.
function Dashboard:orders(at)
    local core = self.core
    local crafting = core.crafting
    local own = core.character
    local profile = core.profiles:localProfile(own)
    local open, available = {}, {}
    for _, order in ipairs(crafting:list()) do
        if Order.boardVisible(order, own, at) and Order.state(order, at) == "open" then
            open[#open + 1] = order
            if
                profile
                and order.owner ~= own
                and not crafting:publicClaim(order, at)
                and crafting:eligible(own, order, profile)
            then
                available[#available + 1] = order
            end
        end
    end
    return open, available
end

local function shortWhen(start, at)
    local now, moment = Date.toRome(at), Date.toRome(start)
    local _, _, _, hour, minute, weekday = Date.parts(moment)
    if start <= at then
        return L.dashboardEventRunning
    elseif Date.midnight(now) == Date.midnight(moment) then
        return L.homeTodayAt:format(hour, minute)
    end
    return L.homeDayAt:format(L.homeWeekdaysShort[weekday], hour, minute)
end

-- Upcoming calendar events and competitions, soonest first.
function Dashboard:events(at)
    local core = self.core
    local list = {}
    for key, row in pairs(core.calendar:data() or {}) do
        local event = row.current
        if
            not event.cancelled
            and event.start + event.duration * 60 > at
            and core.roster.members[event.owner]
        then
            local response = row.responses[core.character]
            list[#list + 1] = {
                page = "calendar",
                key = key,
                title = event.title,
                start = event.start,
                joined = response ~= nil and response.status == "C",
                open = event.cutoff == nil or event.cutoff > at,
            }
        end
    end
    for key, row in pairs(core.competitions:data() or {}) do
        local event = row.event
        if
            not row.seal
            and not row.cancelled
            and addon.CompetitionModel.limit(event) > at
            and core.roster.members[event.owner]
            and (not event.hidden or row.players[core.character] or event.owner == core.character)
        then
            list[#list + 1] = {
                page = "competitions",
                key = key,
                title = event.title,
                start = event.start,
                joined = row.players[core.character] ~= nil,
            }
        end
    end
    table.sort(list, function(a, b)
        return a.start < b.start or (a.start == b.start and a.key < b.key)
    end)
    return list
end

local function groupNeed(groups, entry, at)
    local row = entry.row
    if row.start > at then
        return groups:timing(row, at)
    end
    if row.kind == "dungeon" and row.roles and row.roles > 0 then
        local names = {}
        for _, role in ipairs(addon.SignalModel.roles) do
            if row.roles % (role.bit * 2) >= role.bit then
                names[#names + 1] = L.homeRoles[role.name]
            end
        end
        return L.homeSeeks:format(table.concat(names, ", "))
    end
    return L.signalKinds[row.kind]
end

-- One action row for a card id, or nil when the card has nothing today.
function Dashboard:actionEntry(id, data, at)
    local core = self.core
    if id == "orders" then
        local order = data.available[1]
        if not order then
            return nil
        end
        local title = L.homeOrderOf:format(self:memberName(order.owner))
        local item = order.service and L.homeService or L.craftOrderQuantity:format("", order.quantity)
        local meta = { L.homeYouCanCraft }
        if #data.available > 1 then
            meta[#meta + 1] = L.homeMoreOrders:format(#data.available - 1)
        end
        meta[#meta + 1] = display(self:orderTitle(order))
        return {
            tileKind = order.item ~= 0 and "item" or "icon",
            tileValue = order.item ~= 0 and order.item or "crafting",
            title = title,
            chip = (item:gsub("^%s+", "")),
            chipStyle = "grey",
            meta = table.concat(meta, " · "),
            action = L.homeAccept,
            primary = true,
            page = "crafting",
            target = order,
        }
    elseif id == "calendar" or id == "competitions" then
        local event = data.today[id]
        if not event then
            return nil
        end
        local moment = Date.toRome(event.start)
        local _, month, day = Date.parts(moment)
        local today = Date.midnight(Date.toRome(at)) == Date.midnight(moment)
        local chip, style
        if event.joined then
            chip, style = L.dashboardChipJoined, "green"
        elseif event.start <= at then
            chip, style = L.dashboardEventRunning, "green"
        elseif today then
            local _, _, _, hour = Date.parts(moment)
            chip, style = hour >= 18 and L.homeTonight or L.dashboardChipToday, "red"
        end
        local signUp = not event.joined and event.open ~= false and event.start > at
        return {
            tileKind = id == "calendar" and "date" or "icon",
            tileValue = id == "calendar"
                    and { month = L.calendarMonths[month]:sub(1, 3):upper(), day = tostring(day) }
                or "competitions",
            title = display(event.title),
            chip = chip,
            chipStyle = style,
            meta = shortWhen(event.start, at),
            action = signUp and id == "calendar" and L.homeSignUp or L.dashboardOpenEvent,
            primary = signUp,
            page = id,
            target = event.key,
        }
    elseif id == "groups" or id == "help" then
        local entry = data.signals[id]
        if not entry then
            return nil
        end
        local row = entry.row
        local kind = row.kind == "pvp" and "tournaments" or row.kind == "questing" and "groups" or row.kind
        return {
            tileKind = "icon",
            tileValue = kind == "help" and "help" or kind == "dungeon" and "dungeon" or "groups",
            title = display(core.groups:label(row) or L.dashboardCards[id]),
            meta = L.homeBy:format(self:memberName(row.owner), groupNeed(core.groups, entry, at) or ""),
            action = L.dashboardOpenSignal,
            page = "groups",
            target = entry.key,
        }
    elseif id == "upgrades" then
        local craft = core.upgrades.crafted[#core.upgrades.crafted]
        local item = craft and addon.Order.item(craft.link)
        if not craft then
            return nil
        end
        local name = craft.link and craft.link:match("%[(.-)%]")
        return {
            tileKind = item and "item" or "icon",
            tileValue = item or "upgrades",
            tileEdge = item and Theme.qualityColor(Theme.itemQuality(item)) or nil,
            title = L.homeUpgradeOf:format(display(addon.GameNames.item(name) or L.pickerUnknownItem)),
            meta = L.homeCrafted:format(#core.upgrades.crafted),
            action = L.homeAssign,
            page = "upgrades",
        }
    elseif id == "announcements" then
        local row = data.announcement
        if not row then
            return nil
        end
        local text = display((row.text or ""):match("^[^\n]*") or "")
        return {
            tileKind = "icon",
            tileValue = "announcements",
            title = L.homeAnnouncementOf:format(self:memberName(row.owner)),
            meta = text,
            action = L.homeRead,
            page = "announcements",
        }
    elseif id == "personal" or id == "working" then
        local count = self.values[id] or 0
        if count == 0 then
            return nil
        end
        return {
            tileKind = "icon",
            tileValue = "crafting",
            title = L.dashboardCards[id],
            chip = tostring(count),
            chipStyle = "gold",
            meta = id == "personal" and L.homeMyOrdersMeta or L.homeWorkingMeta,
            action = L.dashboardOpenEvent,
            page = "crafting",
        }
    end
    return nil
end

--- The game event running now that still has something for this character.
function Dashboard:worldEvent(at)
    local core, Events = self.core, addon.WorldEvents
    local member = core.roster.members[core.character]
    for _, event in ipairs(Events.active(at)) do
        local left, total = Events.remaining(core.platform, event, member and member.level, at)
        if left > 0 or total == 0 then
            local guide = event.guide
            local _, month, day = Date.parts(Date.toRome(event.finish))
            return {
                tileKind = "icon",
                tileValue = "calendar",
                title = guide.name,
                chip = L.homeWorldEventUntil:format(day, month),
                chipStyle = "gold",
                meta = total > 1 and (left == 1 and L.homeWorldEventOne or L.homeWorldEventLeft:format(left))
                    or guide.summary,
                action = L.homeWorldEventGuide,
                page = "worldEvents",
                target = event.key,
            }
        end
    end
    return nil
end

function Dashboard:gather(at)
    local core = self.core
    local open, available = self:orders(at)
    local events = self:events(at)
    local today = {}
    for _, event in ipairs(events) do
        if event.start < at + 86400 and not today[event.page] then
            today[event.page] = event
        end
    end
    local signals, groups = {}, {}
    for _, entry in ipairs(core.groups:ready() and core.groups:list(nil, at) or {}) do
        groups[#groups + 1] = entry
        local id = entry.row.kind == "help" and "help" or "groups"
        if entry.dashboard and not entry.own and entry.reason ~= "signalXpMismatch" and not signals[id] then
            signals[id] = entry
        end
    end
    local announcement
    for _, row in ipairs(core.announcements:list(at)) do
        if row.state == "A" and row.changed >= at - 3 * 86400 then
            announcement = row
            break
        end
    end
    return {
        open = open,
        available = available,
        events = events,
        today = today,
        signals = signals,
        groups = groups,
        announcement = announcement,
    }
end

function Dashboard:refresh(force)
    local core = self.core
    local at = core.platform:serverTime()
    if not at or not core:ready() then
        return
    end
    local sizes = Theme.sizes
    local width = math.floor(self.pane:GetWidth() or 0)
    if width <= 1 then
        width = math.floor(self.frame:GetWidth() - sizes.contentLeft - sizes.padX - 16)
    end
    local resized = self.width ~= width or self.paneHeight ~= self.pane:GetHeight()
    core.announcements:touch()
    local snapshot, loading = core.activities:snapshot()
    -- A new comparison result or new standings (UPDATE_FACTION) redraw the
    -- reputation items at once, with no loading state.
    local gained
    if Settings.shown(self:layout(), "reputations") then
        local gains = self.reputationGains
        local rows = addon.ReputationGuide.read(core)
        local revision = gains.revision
        self.gains = gains:current()
        gained = rows ~= self.reputationRows or revision ~= self.gainsRevision
        self.reputationRows, self.gainsRevision = rows, revision
    end
    -- A reading just made takes its row away at once.
    local missing, keys = addon.HomeData.missing(core), {}
    for index, entry in ipairs(missing) do
        keys[index] = entry.title
    end
    local missingKey = table.concat(keys, "\n")
    if
        not force
        and not gained
        and self.missingKey == missingKey
        and not resized
        and not self.goalsDirty
        and self.order
        and self.snapshot == snapshot
        and self.loading == loading
        and at < (self.nextRead or 0)
    then
        return
    end
    if
        force
        or gained
        or self.goalsDirty
        or loading
        or self.missingKey ~= missingKey
        or self.snapshot ~= snapshot
        or self.goalOwner ~= core.character
        or self.goalGuild ~= core.guild
        or not self.professionSteps
    then
        self.professionSteps = {}
    end
    self.snapshot, self.loading, self.missingKey = snapshot, loading, missingKey
    self.width, self.paneHeight = width, self.pane:GetHeight()
    self.content:SetWidth(width)
    self.nextRead, self.values = at + 5, self:measure(at)
    local layout = self:layout()
    self.order = Dashboard.rank(layout, self.values, at)
    local data = self:gather(at)
    self.data = data

    -- A confirmed Onyxia attunement step leads the list (read on quest and
    -- bag events, which mark goalsDirty).
    if self.goalsDirty or self.goalOwner ~= core.character or self.goalGuild ~= core.guild then
        local access = addon.RewardAccess.readOnyxia(core.platform)
        local step
        if
            access.status == "active"
            and access.amulets == 0
            and type(access.step) == "string"
            and access.step ~= ""
        then
            step = access.step
        end
        self.attunementStep = step
        self.goalOwner, self.goalGuild, self.goalsDirty = core.character, core.guild, nil
    end
    local paneHeight = self.pane:GetHeight() or 0
    if paneHeight <= 1 then
        paneHeight = (self.frame:GetHeight() or 0)
            - (sizes.frame + sizes.banner + sizes.padTop + sizes.title + sizes.gap)
            - (sizes.padBottom + 26)
    end
    -- Panels with nothing to list shrink to one line and leave their room to
    -- the suggestions.
    local quiet = #data.open == 0 and #data.events == 0 and #data.groups == 0
    local panelMinimum = sizes.panelHeader + 2 * sizes.panelPadding + (quiet and 24 or panelLines * 25) + 26
    -- Counted with the panels: the suggestions give up the room of the box.
    local reserved = panelMinimum
    if #missing > 0 then
        reserved = reserved + stripHeight + #missing * dataHeight + 2 + sizes.gap
    end
    local suggested, captions = false, 0
    for _, id in ipairs(Settings.advice) do
        if Settings.shown(layout, id) then
            suggested, captions = true, captions + groupHeight
        end
    end
    local fit = math.floor(
        (paneHeight - reserved - sizes.gap - 2 - 2 * stripHeight - captions - (leadHeight - rowHeight))
            / rowHeight
    )
    local limit = math.max(adviceRows + 1, math.min(maxActions - 1, fit))
    local agenda = {}
    if self.attunementStep and addon.pageAvailable("rewardAccess") then
        agenda[1] = {
            goal = "rewardAccess",
            tileKind = "icon",
            tileValue = "dungeon",
            title = L.homeAttunement,
            meta = display(self.attunementStep),
            action = L.dashboardOpenEvent,
            primary = true,
            page = "rewardAccess",
            target = "onyxia",
        }
    end
    -- An event of the game lasts days or hours: it has a row of its own.
    local feast = Settings.shown(layout, "events") and self:worldEvent(at)
    if feast then
        agenda[#agenda + 1], limit = feast, limit + 1
    end
    local agendaLimit = suggested and limit - adviceRows or limit
    for _, id in ipairs(self.order) do
        local entry = #agenda < agendaLimit and self:actionEntry(id, data, at)
        if entry then
            entry.id = id
            agenda[#agenda + 1] = entry
        end
    end
    local advice, level = {}, nil
    if suggested then
        advice, level = self:suggestions(layout, snapshot, loading, limit - #agenda)
    end
    -- The first suggestion with a dungeon or zone leads on its picture.
    -- It takes the room only when the panels keep theirs.
    local first = advice[1]
    local spare = paneHeight
        - reserved
        - sizes.gap
        - 2
        - 2 * stripHeight
        - captions
        - (#agenda + #advice) * rowHeight
    for _, entry in ipairs(advice) do
        spare = spare - (entry.items and itemsHeight or 0)
    end
    if first and spare >= leadHeight - rowHeight then
        first.lead = addon.Art.leadSubject(first)
    end
    self.advice = advice

    local y, used = 1, 0
    local function place(region, height)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", 1, -y)
        region:SetPoint("TOPRIGHT", -1, -y)
        y = y + height
    end
    for _, caption in pairs(self.captions) do
        caption:Hide()
    end
    local function list(strip, entries)
        place(strip, stripHeight)
        for index, entry in ipairs(entries) do
            local following = entries[index + 1]
            local previous = entries[index - 1]
            if entry.section and (not previous or previous.section ~= entry.section) then
                local caption = self.captions[entry.section] or groupCaption(self.todo)
                self.captions[entry.section] = caption
                Theme.setText(caption.label, L.homeSections[entry.section])
                caption:Show()
                place(caption, groupHeight)
            end
            used = used + 1
            local row = self.rows[used]
            local lead = entry.lead
            row:SetHeight(entryHeight(entry))
            place(row, entryHeight(entry))
            row.cardID, row.rewardGoal, row.section = entry.id, entry.goal, entry.section
            row:Show()
            fillRow(row, entry)
            setLead(row, lead)
            row.divider:SetShown(following ~= nil and following.section == entry.section)
            layoutRow(row, width - 2)
        end
    end
    self.agendaStrip:SetShown(#agenda > 0)
    if #agenda > 0 then
        list(self.agendaStrip, agenda)
    end
    -- With no agenda and every suggestion off, the strip still carries the
    -- link that turns them back on.
    local empty = #advice == 0 and (suggested or #agenda == 0)
    self.adviceStrip:SetShown(suggested or #agenda == 0)
    if suggested or #agenda == 0 then
        list(self.adviceStrip, advice)
        Theme.setText(self.adviceStrip.meta, level and L.homeAdviceLevel:format(level) or "")
    end
    self.todoEmpty:SetShown(empty)
    if empty then
        self.todoEmpty:ClearAllPoints()
        self.todoEmpty:SetPoint("TOPLEFT", 16, -y - 17)
        Theme.setText(self.todoEmpty, suggested and L.activityReading or L.homeAllHidden)
        y = y + 50
    end
    for index = used + 1, #self.rows do
        local row = self.rows[index]
        row:Hide()
        row.entry, row.cardID, row.rewardGoal, row.section = nil, nil, nil, nil
    end
    self.customize:ClearAllPoints()
    self.customize:SetPoint("TOPRIGHT", -12, -3)
    self.todo:SetSize(width, y + 1)

    -- Panels: three columns, or one under the other in a narrow window.
    local top = y + 1 + sizes.gap
    local dataBox = self:presentData(missing, width, top)
    if dataBox > 0 then
        top = top + dataBox + sizes.gap
    end
    local columns = width >= 600 and 3 or 1
    local gap = sizes.gap
    local panelWidth = math.floor((width - gap * (columns - 1)) / columns)
    local visibleHeight = paneHeight - top
    local panelHeight = (columns == 1 or quiet) and panelMinimum or math.max(panelMinimum, visibleHeight)
    local panels = { self.ordersPanel, self.eventsPanel, self.groupsPanel }
    local hidden = {
        not Settings.shown(layout, "orders"),
        not Settings.shown(layout, "events"),
        not Settings.shown(layout, "groups"),
    }
    local placed = 0
    for index, panel in ipairs(panels) do
        panel:SetShown(not hidden[index])
        if not hidden[index] then
            local column = columns == 3 and placed or 0
            local offset = top + (columns == 1 and placed * (panelHeight + gap) or 0)
            panel:ClearAllPoints()
            panel:SetPoint("TOPLEFT", column * (panelWidth + gap), -offset)
            panel:SetSize(columns == 3 and panelWidth or width, panelHeight)
            placed = placed + 1
        end
    end
    local orderRows = {}
    for _, order in ipairs(data.open) do
        if #orderRows < panelRows then
            local name = self:professionName(order.profession)
            local color = not order.service
                    and order.item ~= 0
                    and Theme.qualityColor(Theme.itemQuality(order.item))
                or nil
            orderRows[#orderRows + 1] =
                { display(self:orderTitle(order)), name and display(name), color = color }
        end
    end
    fillPanel(self.ordersPanel, orderRows, #data.open, L.homeNoOrders)
    local eventRows = {}
    for _, event in ipairs(data.events) do
        if #eventRows < panelRows then
            eventRows[#eventRows + 1] = { display(event.title), shortWhen(event.start, at) }
        end
    end
    fillPanel(self.eventsPanel, eventRows, #data.events, L.homeNoEvents)
    local groupRows = {}
    for _, entry in ipairs(data.groups) do
        if #groupRows < panelRows then
            groupRows[#groupRows + 1] = {
                display(core.groups:label(entry.row) or L.signalKinds[entry.row.kind] or ""),
                groupNeed(core.groups, entry, at),
            }
        end
    end
    fillPanel(self.groupsPanel, groupRows, #data.groups, L.homeNoGroups)
    local rowsShown =
        math.max(1, math.floor((panelHeight - sizes.panelHeader - 2 * sizes.panelPadding - 26) / 25))
    for _, panel in ipairs(panels) do
        for index, line in ipairs(panel.lines) do
            if index > rowsShown then
                line:Hide()
            end
        end
    end
    local bottom = top + (columns == 1 and placed * (panelHeight + gap) - gap or panelHeight)
    self.content:SetHeight(math.max(1, bottom))
    local bar = self.pane.ScrollBar
    if bar and bar.SetShown then
        bar:SetShown(bottom > (self.pane:GetHeight() or 0) + 1)
    end
end
