local _, addon = ...
local Dashboard = {}
Dashboard.__index = Dashboard
addon.Dashboard = Dashboard

local L, Theme, colors, Order = addon.L, addon.Theme, addon.Theme.colors, addon.Order
local ids = {
    "orders",
    "personal",
    "working",
    "upgrades",
    "recipes",
    "calendar",
    "groups",
    "help",
    "competitions",
    "online",
    "announcements",
}
local pages = {
    orders = "crafting",
    personal = "crafting",
    working = "crafting",
    upgrades = "upgrades",
    recipes = "recipeExchange",
    calendar = "calendar",
    groups = "groups",
    help = "groups",
    competitions = "competitions",
    online = "members",
    announcements = "announcements",
}
-- Automatic layout weights from the specification (S11).
local weights = { action = 0.30, frequency = 0.25, recent = 0.20, relevance = 0.15, urgency = 0.10 }
Dashboard.weights = weights

local function visibility(layout, id)
    local setting = layout.visibility and layout.visibility[id]
    if setting then
        return setting
    end
    return layout.hidden and layout.hidden[id] and "hidden" or "activity"
end

local function ordered(layout)
    local result, seen = {}, {}
    for _, id in ipairs(type(layout.order) == "table" and layout.order or {}) do
        if pages[id] and addon.pageAvailable(pages[id]) and not seen[id] then
            result[#result + 1], seen[id] = id, true
        end
    end
    for _, id in ipairs(ids) do
        if addon.pageAvailable(pages[id]) and not seen[id] then
            result[#result + 1] = id
        end
    end
    return result
end

function Dashboard.rank(layout, values, now)
    local order = ordered(layout)
    local pinned, usage = layout.pinned or {}, layout.usage or {}
    local position, scores, visible = {}, {}, {}
    for index, id in ipairs(order) do
        position[id] = index
        local number, use = values[id] or 0, usage[id] or {}
        local action = number > 0 and 1 or 0
        local last = use.at or 0
        scores[id] = weights.action * action
            + weights.frequency * math.min((use.count or 0) / 20, 1)
            + weights.recent * math.max(0, 1 - math.max(0, now - last) / 604800)
            + weights.relevance * math.min(number / 5, 1)
            + weights.urgency * (id == "calendar" and action or 0)
        if visibility(layout, id) ~= "hidden" then
            visible[#visible + 1] = id
        end
    end
    table.sort(visible, function(a, b)
        if layout.manual ~= true and (values.orders or 0) > 0 and ((a == "orders") ~= (b == "orders")) then
            return a == "orders"
        end
        local firstPinned, secondPinned = pinned[a] == true, pinned[b] == true
        if firstPinned ~= secondPinned then
            return firstPinned
        end
        if layout.manual ~= true and scores[a] ~= scores[b] then
            return scores[a] > scores[b]
        end
        return position[a] < position[b]
    end)
    return visible
end

-- A registered artisan always sees available orders in automatic mode, even
-- with none, until the card's visibility is chosen explicitly.
function Dashboard.artisanOrders(layout, artisan)
    return artisan == true
        and layout.manual ~= true
        and not (layout.visibility and layout.visibility.orders)
        and not (layout.hidden and layout.hidden.orders)
end

function Dashboard.visibleCards(order, layout, values, artisan)
    local visible = {}
    local orders = Dashboard.artisanOrders(layout, artisan)
    for _, id in ipairs(order) do
        if
            addon.pageAvailable(pages[id])
            and (visibility(layout, id) == "always" or (values[id] or 0) > 0 or (id == "orders" and orders))
        then
            visible[#visible + 1] = id
        end
    end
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

local function offerCommitment(events, page, key, event, joined)
    local previous = events[page]
    if
        not previous
        or (joined and not previous.joined)
        or (
            joined == previous.joined
            and (event.start < previous.start or (event.start == previous.start and key < previous.key))
        )
    then
        events[page] = { page = page, key = key, start = event.start, title = event.title, joined = joined }
    end
end

function Dashboard:measure(at)
    local core = self.core
    local values = {
        orders = core.crafting:availableCount(),
        personal = 0,
        working = 0,
        recipes = self.recipeCount,
        upgrades = #core.upgrades.crafted,
        calendar = 0,
        groups = 0,
        help = 0,
        competitions = 0,
        online = 0,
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
    local commitments = {}
    for key, row in pairs(core.calendar:data() or {}) do
        local event = row.current
        if
            not event.cancelled
            and event.start < at + 86400
            and event.start + event.duration * 60 > at
            and core.roster.members[event.owner]
        then
            if event.start >= at then
                values.calendar = values.calendar + 1
            end
            local response = row.responses[core.character]
            local joined = response ~= nil and response.status == "C" and response.at <= event.cutoff
            offerCommitment(commitments, "calendar", key, event, joined)
        end
    end
    local previews, highlights, amount = {}, {}, { groups = 0, help = 0 }
    local atGroup = core.groups:ready() and core.groups:list(nil, at) or {}
    for _, entry in ipairs(atGroup) do
        if entry.dashboard then
            local row = entry.row
            local id = row.kind == "help" and "help" or "groups"
            values[id] = values[id] + 1
            if not entry.own and amount[id] < 2 and entry.reason ~= "signalXpMismatch" then
                local subtitle = row.start > at and core.groups:timing(row, at) or nil
                if not subtitle and entry.reason == "signalSharedQuest" then
                    local total, context = 0, core.groups:questContext(at)
                    for _, quest in ipairs(row.quests) do
                        if context.quests[quest] then
                            total = total + 1
                        end
                    end
                    subtitle = total == 1 and L.dashboardOneSharedQuest
                        or L.dashboardSharedQuests:format(total)
                end
                local member = core.roster.members[row.owner]
                local name = member and (member.name or member.target)
                local kind = row.kind == "pvp" and "tournaments"
                    or row.kind == "questing" and "groups"
                    or row.kind
                highlights[#highlights + 1] = {
                    section = id,
                    key = entry.key,
                    icon = kind,
                    title = core.groups:label(row) or L.dashboardCards[id],
                    subtitle = subtitle or name and addon.Widgets.display(name) or L.dashboardCards[id],
                }
                amount[id] = amount[id] + 1
            end
            previews[id] = previews[id] or {}
            local preview = previews[id]
            if #preview < 8 or (row.start > at and not preview.upcoming) then
                local label = core.groups:label(row)
                local timing = row.start > 0 and core.groups:timing(row, at)
                local item = {
                    title = label,
                    timing = timing,
                    warning = entry.reason == "signalXpMismatch" and L.signalXpMismatch or nil,
                }
                if row.start > at and not preview.upcoming then
                    preview.upcoming = item
                end
                preview[#preview + 1] = item
            end
        end
    end
    self.signalPreviews, self.guildHighlights = previews, highlights
    for key, row in pairs(core.competitions:data() or {}) do
        if
            not row.seal
            and not row.cancelled
            and addon.CompetitionModel.finish(row.event) > at
            and core.roster.members[row.event.owner]
        then
            values.competitions = values.competitions + 1
            if
                row.event.start < at + 86400
                and (not row.event.hidden or row.players[core.character] or row.event.owner == core.character)
            then
                offerCommitment(
                    commitments,
                    "competitions",
                    key,
                    row.event,
                    row.players[core.character] ~= nil
                )
            end
        end
    end
    self.commitments = commitments
    for _, member in pairs(core.roster.members) do
        if member.presence == "memberStatusOnline" then
            values.online = values.online + 1
        end
    end
    return values
end

function Dashboard:move(from, to)
    local layout = self:layout()
    if not layout.manual or from == to or not from or not to then
        return
    end
    local order, first, last = ordered(layout)
    for index, id in ipairs(order) do
        if id == from then
            first = index
        end
        if id == to then
            last = index
        end
    end
    local pinned = layout.pinned or {}
    if first and last and (pinned[from] == true) == (pinned[to] == true) then
        table.remove(order, first)
        table.insert(order, last, from)
        layout.order = order
        self.order = nil
        self:refresh(true)
    end
end

function Dashboard:moveAdjacent(id, direction)
    for index, card in ipairs(self.order or {}) do
        if id == card then
            self:move(id, self.order[index + direction])
            return
        end
    end
end

function Dashboard:menu(menu)
    local layout, root = self:layout()
    local order = menu:CreateButton(L.dashboardOrder)
    local function chooseOrder(manual)
        if manual and not layout.order then
            layout.order = self.order
        end
        layout.manual = manual
        self.order, self.page = nil, 1
        self:refresh(true)
    end
    local function isOrder(manual)
        return (layout.manual == true) == manual
    end
    order:CreateRadio(L.dashboardAutomatic, isOrder, chooseOrder, false)
    order:CreateRadio(L.dashboardManual, isOrder, chooseOrder, true)

    local scope = menu:CreateButton(L.dashboardScope)
    local function chooseScope(perCharacter)
        root.perCharacter = perCharacter
        self.order, self.page = nil, 1
        self:refresh(true)
    end
    local function isScope(perCharacter)
        return (root.perCharacter == true) == perCharacter
    end
    scope:CreateRadio(L.dashboardShared, isScope, chooseScope, false)
    scope:CreateRadio(L.dashboardCharacter, isScope, chooseScope, true)

    menu:CreateDivider()
    local cards = menu:CreateButton(L.dashboardCardsMenu)
    for _, id in ipairs(ordered({})) do
        local entry = cards:CreateButton(L.dashboardCards[id])
        local function setVisibility(setting)
            layout.visibility = layout.visibility or {}
            layout.visibility[id] = setting
            self.order, self.page = nil, 1
            self:refresh(true)
        end
        local function isVisibleAs(setting)
            return visibility(layout, id) == setting
        end
        entry:CreateRadio(L.dashboardWhenActive, isVisibleAs, setVisibility, "activity")
        entry:CreateRadio(L.dashboardAlways, isVisibleAs, setVisibility, "always")
        entry:CreateRadio(L.dashboardHide, isVisibleAs, setVisibility, "hidden")
        if layout.manual then
            entry:CreateDivider()
            entry:CreateButton((layout.pinned or {})[id] and L.dashboardUnpin or L.dashboardPin, function()
                layout.pinned = layout.pinned or {}
                layout.pinned[id] = not layout.pinned[id]
                self.order = nil
                self:refresh(true)
            end)
            entry:CreateButton(L.dashboardEarlier, function()
                self:moveAdjacent(id, -1)
            end)
            entry:CreateButton(L.dashboardLater, function()
                self:moveAdjacent(id, 1)
            end)
            entry:CreateButton((layout.wide or {})[id] and L.dashboardNarrow or L.dashboardWide, function()
                layout.wide = layout.wide or {}
                layout.wide[id] = not layout.wide[id]
                self:refresh(true)
            end)
        end
    end
    menu:CreateButton(L.dashboardReset, function()
        layout.manual, layout.order, layout.hidden, layout.visibility = nil, nil, nil, nil
        layout.pinned, layout.wide = nil, nil
        self.order, self.page = nil, 1
        self:refresh(true)
    end)
end

-- Home (mockup board Home): the shell titles the page "Da fare oggi" with
-- the date; below it the action list of today's items, one row per card in
-- the layout's order, then the Ordini aperti, Prossimi eventi and Gruppi in
-- cerca panels.
local rowHeight, panelRows, maxActions = 60, 5, 6
local todoCards = {
    orders = true,
    calendar = true,
    competitions = true,
    groups = true,
    help = true,
    upgrades = true,
    announcements = true,
    personal = true,
    working = true,
}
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

local function setTile(tile, kind, value, edge)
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

local function actionRow(parent, onAction)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(rowHeight)
    row.divider = Theme.line(row, "BOTTOM", colors.divider)
    row.tile = iconTile(row)
    row.title = Theme.text(row, "body", colors.text)
    Theme.font(row.title, "button")
    row.title:SetPoint("TOPLEFT", 72, -12)
    row.title:SetWordWrap(false)
    row.chip = Theme.chip(row, "gold", "")
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("TOPLEFT", 72, -33)
    row.meta:SetWordWrap(false)
    row.action = Theme.actionButton(row, "secondary", "", 110, function()
        onAction(row)
    end)
    row.action:SetPoint("RIGHT", -14, 0)
    return row
end

local function fillRow(row, entry)
    row.entry, row.cardID = entry, not entry.goal and entry.id or nil
    setTile(row.tile, entry.tileKind, entry.tileValue, entry.tileEdge)
    Theme.setText(row.title, entry.title)
    row.title:SetTextColor(unpack(entry.titleColor or colors.text))
    Theme.setText(row.meta, entry.meta or "")
    row.chip:SetShown(entry.chip ~= nil)
    if entry.chip then
        Theme.setChip(row.chip, entry.chipStyle or "gold", entry.chip)
    end
    Theme.styleButton(row.action, entry.primary and "primary" or "secondary")
    row.action:SetText(entry.action)
    Theme.setText(row.action.label, entry.action)
    row.action:SetWidth(math.max(92, math.ceil(Theme.textWidth(row.action.label, 8)) + 36))
end

local function layoutRow(row)
    local width = row:GetWidth() or 0
    local right = (row.action:GetWidth() or 110) + 30
    local room = math.max(40, width - 72 - right)
    local chipWidth = row.chip:IsShown() and row.chip:GetWidth() + 8 or 0
    local titleWidth = math.min(Theme.textWidth(row.title, 8) + 2, room - chipWidth)
    row.title:SetWidth(math.max(20, titleWidth))
    row.chip:ClearAllPoints()
    row.chip:SetPoint("LEFT", row.title, "RIGHT", 8, 0)
    row.meta:SetWidth(room)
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
        end)
        row:SetPoint("TOPLEFT", 1, -1 - (index - 1) * rowHeight)
        row:SetPoint("TOPRIGHT", -1, -1 - (index - 1) * rowHeight)
        self.rows[index] = row
    end
    self.todoEmpty = Theme.text(self.todo, "body", colors.muted)
    self.todoEmpty:SetPoint("LEFT", 16, 0)
    self.todoEmpty:SetText(L.homeNothingToday)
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

function Dashboard:scanRecipes(at)
    local core = self.core
    if self.recipeRoster ~= core.roster then
        self.recipeRoster, self.recipeIndex, self.recipeCount, self.nextRecipeScan =
            core.roster, nil, nil, nil
        self.nextRead = nil
    end
    if not self.recipeIndex then
        if at < (self.nextRecipeScan or 0) then
            return
        end
        self.recipeIndex, self.recipeTotal = 1, 0
    end
    -- Keep opening the dashboard cheap even when every member has a full catalog.
    local roster = core.roster.namedMembers
    local last = math.min(self.recipeIndex + 4, #roster)
    for index = self.recipeIndex, last do
        for _, row in pairs(core.recipes:rows(roster[index].guid) or {}) do
            if addon.RecipeExchangeModel.active(row, at) then
                self.recipeTotal = self.recipeTotal + 1
            end
        end
    end
    self.recipeIndex = last + 1
    if self.recipeIndex > #roster then
        self.recipeCount, self.recipeIndex, self.nextRecipeScan = self.recipeTotal, nil, at + 15
        self.nextRead = nil
    end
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
        local name = core.crafting:recipeName(order)
        return L.craftServiceName:format(name or L.craftServiceUnknown:format(order.recipe))
    end
    return addon.DeliveryReader.itemInfo(core.platform, order.item) or L.pickerUnknownItem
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
            and addon.CompetitionModel.finish(event) > at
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
            title = L.homeUpgradeOf:format(display(name or L.pickerUnknownItem)),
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
    self:scanRecipes(at)
    if not force and not resized and not self.goalsDirty and self.order and at < (self.nextRead or 0) then
        return
    end
    self.width, self.paneHeight = width, self.pane:GetHeight()
    self.content:SetWidth(width)
    self.nextRead, self.values = at + 5, self:measure(at)
    local layout = self:layout()
    self.order = Dashboard.rank(layout, self.values, at)
    local data = self:gather(at)
    self.data = data

    -- Action list: the cards with something to do today, in layout order.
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
    -- As many rows as leave the panels their four lines.
    local panelMinimum = sizes.panelHeader + 2 * sizes.panelPadding + 4 * 25 + 26
    local paneHeight = self.pane:GetHeight() or 0
    if paneHeight <= 1 then
        paneHeight = (self.frame:GetHeight() or 0)
            - (sizes.frame + sizes.banner + sizes.padTop + sizes.title + sizes.gap)
            - (sizes.padBottom + 26)
    end
    local fit = math.floor((paneHeight - panelMinimum - sizes.gap - 2) / rowHeight)
    local limit = math.max(2, math.min(maxActions, fit))
    local entries = {}
    if self.attunementStep and addon.pageAvailable("rewardAccess") then
        entries[1] = {
            id = "attunement",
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
    for _, id in ipairs(self.order) do
        if todoCards[id] and #entries < limit then
            local entry = self:actionEntry(id, data, at)
            if not entry and visibility(layout, id) == "always" then
                entry = {
                    tileKind = "icon",
                    tileValue = pages[id] == "calendar" and "calendar" or pages[id],
                    title = L.dashboardCards[id],
                    meta = id == "orders" and L.dashboardOrdersEmpty or L.homeNothingNew,
                    titleColor = colors.muted,
                    action = L.dashboardOpenEvent,
                    page = pages[id],
                }
            end
            if entry then
                entry.id = id
                entries[#entries + 1] = entry
            end
        end
    end
    local count = #entries
    self.todo:SetSize(width, count > 0 and count * rowHeight + 2 or 52)
    self.todoEmpty:SetShown(count == 0)
    for index, row in ipairs(self.rows) do
        local entry = entries[index]
        row:SetShown(entry ~= nil)
        row.cardID, row.rewardGoal = nil, entry and entry.goal
        if entry then
            fillRow(row, entry)
            row.divider:SetShown(index < count)
            row:SetWidth(width - 2)
            layoutRow(row)
        end
    end

    -- Panels: three columns, or one under the other in a narrow window.
    local top = (count > 0 and count * rowHeight + 2 or 52) + sizes.gap
    local columns = width >= 600 and 3 or 1
    local gap = sizes.gap
    local panelWidth = math.floor((width - gap * (columns - 1)) / columns)
    local visibleHeight = paneHeight - top
    local panelHeight = math.max(sizes.panelHeader + 2 * sizes.panelPadding + 4 * 25 + 26, visibleHeight)
    if columns == 1 then
        panelHeight = sizes.panelHeader + 2 * sizes.panelPadding + 4 * 25 + 26
    end
    local panels = { self.ordersPanel, self.eventsPanel, self.groupsPanel }
    local hidden = {
        visibility(layout, "orders") == "hidden",
        visibility(layout, "calendar") == "hidden",
        visibility(layout, "groups") == "hidden" and visibility(layout, "help") == "hidden",
    }
    local placed = 0
    for index, panel in ipairs(panels) do
        panel:SetShown(not hidden[index])
        if not hidden[index] then
            local column = columns == 3 and placed or 0
            local y = top + (columns == 1 and placed * (panelHeight + gap) or 0)
            panel:ClearAllPoints()
            panel:SetPoint("TOPLEFT", column * (panelWidth + gap), -y)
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
