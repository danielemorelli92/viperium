local _, addon = ...
local Dashboard = {}
Dashboard.__index = Dashboard
addon.Dashboard = Dashboard

local L, Theme, colors = addon.L, addon.Theme, addon.Theme.colors
local ids = {
    "orders",
    "personal",
    "working",
    "activities",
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
    activities = "activities",
    upgrades = "upgrades",
    recipes = "recipeExchange",
    calendar = "calendar",
    groups = "groups",
    help = "groups",
    competitions = "competitions",
    online = "members",
    announcements = "announcements",
}
local weights = { action = 0.30, frequency = 0.20, recent = 0.20, relevance = 0.15, urgency = 0.15 }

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
        if pages[id] and not seen[id] then
            result[#result + 1], seen[id] = id, true
        end
    end
    for _, id in ipairs(ids) do
        if not seen[id] then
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

function Dashboard.visibleCards(order, layout, values)
    local visible = {}
    for _, id in ipairs(order) do
        if visibility(layout, id) == "always" or (values[id] or 0) > 0 then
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

function Dashboard:measure(at)
    local core = self.core
    local values = {
        orders = core.crafting:availableCount(),
        personal = 0,
        working = 0,
        recipes = self.recipeCount,
        upgrades = #core.upgrades.crafted,
        activities = self.suggestions and #self.suggestions.all or 0,
        calendar = 0,
        groups = 0,
        help = 0,
        competitions = 0,
        online = 0,
        announcements = #core.announcements:list(at),
    }
    for _, row in ipairs(core.crafting:list()) do
        if addon.Order.open(row, at) then
            if row.target and (row.owner == core.character or row.target == core.character) then
                values.personal = values.personal + 1
            end
            if row.assignee and (row.owner == core.character or row.assignee == core.character) then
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
    local previews = {}
    local atGroup = core.groups:ready() and core.groups:list(nil, at) or {}
    for _, entry in ipairs(atGroup) do
        if entry.dashboard then
            local row = entry.row
            local id = row.kind == "help" and "help" or "groups"
            values[id] = values[id] + 1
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
    self.signalPreviews = previews
    for _, row in pairs(core.competitions:data() or {}) do
        if
            not row.seal
            and not row.cancelled
            and addon.CompetitionModel.finish(row.event) > at
            and core.roster.members[row.event.owner]
        then
            values.competitions = values.competitions + 1
        end
    end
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
    for _, id in ipairs(ids) do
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

function Dashboard.new(core, frame, heading, open)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -12)
    local self = setmetatable({ core = core, frame = frame, pane = pane, cards = {}, page = 1 }, Dashboard)

    local menu = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
    menu:SetPoint("TOPLEFT")
    menu:SetSize(182, 24)
    menu:SetDefaultText(L.dashboardLayout)
    menu:SetSelectionText(function()
        return L.dashboardLayout
    end)
    menu:SetupMenu(function(_, root)
        self:menu(root)
    end)
    local empty = Theme.label(pane, "GameFontHighlight", colors.muted)
    empty:SetPoint("TOPLEFT", 4, -41)
    self.empty = empty
    for index = 1, #ids do
        local card = Theme.surface(pane, function(card)
            local id = card.cardID
            if not id then
                return
            end
            local layout = self:layout()
            layout.usage = layout.usage or {}
            local before = layout.usage[id] or {}
            layout.usage[id] =
                { at = core.platform:serverTime(), count = math.min(100, (before.count or 0) + 1) }
            open(pages[id], id)
        end)
        local stripe = Theme.rectangle(card, colors.divider, "BORDER")
        stripe:SetPoint("TOPLEFT", 0, -3)
        stripe:SetPoint("BOTTOMLEFT", 0, 3)
        stripe:SetWidth(2)
        local title = Theme.label(card, "GameFontHighlight", colors.text)
        title:SetPoint("TOPLEFT", 12, -6)
        title:SetPoint("TOPRIGHT", -10, -6)
        title:SetWordWrap(false)
        local value = Theme.label(card, "GameFontNormalLarge", colors.mint)
        value:SetPoint("BOTTOMLEFT", 12, 6)
        value:SetPoint("BOTTOMRIGHT", -10, 6)
        value:SetWordWrap(false)
        card.title, card.value, card.stripe = title, value, stripe
        card:RegisterForDrag("LeftButton")
        card:SetScript("OnEnter", function()
            self.over = card.cardID
            local preview = card.signals
            if preview and GameTooltip then
                GameTooltip:SetOwner(card, "ANCHOR_RIGHT")
                GameTooltip:SetText(L.dashboardCards[card.cardID])
                for _, entry in ipairs(preview) do
                    local text = entry.timing and L.signalListRow:format(entry.timing, entry.title)
                        or entry.title
                    GameTooltip:AddLine(addon.Widgets.display(text), 1, 1, 1, true)
                    if entry.warning then
                        GameTooltip:AddLine(entry.warning, 0.72, 0.73, 0.72, true)
                    end
                end
                GameTooltip:Show()
            end
        end)
        card:SetScript("OnLeave", function()
            self.over = nil
            if card.signals and GameTooltip then
                GameTooltip:Hide()
            end
        end)
        card:SetScript("OnDragStart", function()
            self.dragged = card.cardID
        end)
        card:SetScript("OnDragStop", function()
            local from = self.dragged
            self.dragged = nil
            self:move(from, self.over)
        end)
        self.cards[index] = card
    end
    self.back = Theme.button(pane, L.membersPrevious, 76, 24, function()
        self.page = self.page - 1
        self:refresh(true)
    end)
    self.next = Theme.button(pane, L.membersNext, 68, 24, function()
        self.page = self.page + 1
        self:refresh(true)
    end)
    self.back:SetPoint("TOPRIGHT", -125, 0)
    self.next:SetPoint("TOPRIGHT")
    local pageNumber = Theme.label(pane, "GameFontHighlightSmall", colors.muted)
    pageNumber:SetPoint("RIGHT", self.next, "LEFT", -10, 0)
    self.pageNumber = pageNumber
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

function Dashboard:refresh(force)
    local core = self.core
    local at = core.platform:serverTime()
    if not at or not core:ready() then
        return
    end
    local width, height = math.floor(self.frame:GetWidth() - 214), math.floor(self.frame:GetHeight())
    local resized = self.width ~= width or self.height ~= height
    if resized then
        self.width, self.height = width, height
        self.pane:SetSize(width, height - 112)
    end
    core.announcements:touch()
    self:scanRecipes(at)
    local layout = self:layout()
    local suggestions = visibility(layout, "activities") ~= "hidden" and core.activities:snapshot() or nil
    local changed = suggestions ~= self.suggestions
    if changed then
        self.suggestions, self.suggestionPreview = suggestions, nil
        if suggestions and #suggestions.all > 0 then
            local preview = {}
            for index = 1, math.min(3, #suggestions.all) do
                preview[index] = { title = suggestions.all[index].name }
            end
            self.suggestionPreview = preview
        end
    end
    if not force and not resized and not changed and self.order and at < (self.nextRead or 0) then
        return
    end
    if at >= (self.nextRead or 0) or not self.values then
        self.nextRead, self.values = at + 5, self:measure(at)
    elseif changed then
        self.values.activities = suggestions and #suggestions.all or 0
    end
    self.order = self.order or Dashboard.rank(layout, self.values, at)
    local visible = Dashboard.visibleCards(self.order, layout, self.values)
    self.empty:SetShown(#visible == 0)
    Theme.setText(
        self.empty,
        self.values.recipes == nil and visibility(layout, "recipes") == "activity" and L.dashboardRefreshing
            or L.dashboardEmpty
    )
    local columns = math.min(width >= 600 and 3 or 2, math.max(1, #visible))
    local gap = 8
    local cardWidth = math.min(320, math.floor((width - gap * (columns - 1)) / columns))
    local cardHeight = math.min(60, math.floor((height - 165) / 4) - gap)
    local positions, column, row, page = {}, 0, 0, 1
    for _, id in ipairs(visible) do
        local wide = layout.manual and (layout.wide or {})[id]
        if wide and column > 0 then
            column, row = 0, row + 1
        end
        if row == 4 then
            row, page = 0, page + 1
        end
        positions[#positions + 1] = { id = id, page = page, row = row, column = column, wide = wide }
        if wide or column + 1 == columns then
            column, row = 0, row + 1
        else
            column = column + 1
        end
    end
    self.page = math.max(1, math.min(self.page, page))
    self.back:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < page)
    self.back:SetShown(page > 1)
    self.next:SetShown(page > 1)
    self.pageNumber:SetShown(page > 1)
    Theme.setText(self.pageNumber, ("%d / %d"):format(self.page, page))
    local index = 0
    for _, position in ipairs(positions) do
        if position.page == self.page then
            index = index + 1
            local card = self.cards[index]
            card.cardID = position.id
            card:ClearAllPoints()
            card:SetPoint(
                "TOPLEFT",
                position.column * (cardWidth + gap),
                -34 - position.row * (cardHeight + gap)
            )
            card:SetSize(position.wide and width or cardWidth, cardHeight)
            local number = self.values[position.id]
            local emphasis = number and number > 0
            Theme.setText(card.title, L.dashboardCards[position.id])
            local preview = position.id == "activities" and self.suggestionPreview
                or self.signalPreviews and self.signalPreviews[position.id]
            card.signals = preview
            local upcoming = preview and (preview.upcoming or preview[1])
            if upcoming then
                card.value:SetFontObject("GameFontHighlightSmall")
                Theme.setText(card.value, addon.Widgets.display(upcoming.timing or upcoming.title))
            else
                card.value:SetFontObject("GameFontNormalLarge")
                Theme.setText(card.value, number and tostring(number) or L.dashboardLoading)
            end
            card.stripe:SetColorTexture(unpack(emphasis and colors.mint or colors.divider))
            card.value:SetTextColor(
                unpack(emphasis and not (upcoming and upcoming.warning) and colors.mint or colors.muted)
            )
            card:Show()
        end
    end
    for i = index + 1, #self.cards do
        self.cards[i].cardID = nil
        self.cards[i]:Hide()
    end
end
