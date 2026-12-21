local _, addon = ...
local Dashboard = {}
Dashboard.__index = Dashboard
addon.Dashboard = Dashboard

local L, Theme, colors = addon.L, addon.Theme, addon.Theme.colors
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

function Dashboard.new(core, frame, heading, open)
    local pane = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -18)
    pane:SetPoint("BOTTOMRIGHT", -44, 18)
    local content = CreateFrame("Frame", nil, pane)
    content:SetSize(1, 1)
    pane:SetScrollChild(content)
    local self = setmetatable(
        { core = core, frame = frame, pane = pane, content = content, cards = {}, page = 1 },
        Dashboard
    )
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
    self.goals = {}
    local goals = {
        { "rewardEquipment", "upgrades" },
        { "rewardAccess", "dungeon" },
        { "rewardExperience", "quest" },
        { "rewardRecipeMaterials", "crafting" },
    }
    self.goalsTitle = Theme.text(content, "panel", colors.goldTitle)
    self.goalsTitle:SetText(L.navigationProgression)
    for i, goal in ipairs(goals) do
        local page, iconName = unpack(goal)
        local card = Theme.button(content, L.rewardGoalTitle[page] or L[page], 1, 96, function(button)
            local target = button.rewardGoal == "rewardAccess" and self.goalAttunement or nil
            activate(button.rewardGoal, nil, target)
        end)
        card.rewardGoal = page
        card.lip:Hide()
        card.edge:Hide()
        Theme.gradient(card.fill, colors.surface, colors.selected)
        Theme.outline(card, colors.panelEdge)
        local emblem = Theme.icon(card, iconName, 28, colors.gold)
        emblem:SetPoint("LEFT", 12, 0)
        card.label:ClearAllPoints()
        card.label:SetPoint("LEFT", 50, 0)
        card.label:SetPoint("RIGHT", -10, 0)
        card:SetText(L[page])
        Theme.buttonFont(card, "body")
        card.label:SetTextColor(unpack(colors.text))
        -- The longer goal and its one-line preview stay in the tooltip.
        card:SetScript("OnEnter", function(button)
            if GameTooltip then
                GameTooltip:SetOwner(button, "ANCHOR_TOP")
                GameTooltip:SetText(L.rewardGoalTitle[page] or L[page])
                GameTooltip:AddLine(L.rewardPreview[page], 1, 1, 1, true)
                GameTooltip:Show()
            end
        end)
        card:SetScript("OnLeave", function()
            if GameTooltip then
                GameTooltip:Hide()
            end
        end)
        self.goals[i] = card
    end
    self.goalsHost = CreateFrame("Frame", nil, content)
    self.goalsHost:SetSize(1, 1)
    self.highlightsHost = CreateFrame("Frame", nil, content)
    self.highlightsHost:SetSize(1, 1)
    self.highlightsHost:SetPoint("TOPLEFT", 0, 0)
    self.highlights = addon.DashboardHighlights.new(self.highlightsHost, activate, function()
        self:refresh(true)
    end, function()
        return core.upgrades
    end)
    self.other = Theme.text(content, "panel", colors.goldTitle)
    self.other:SetText(L.dashboardOther)
    for index = 1, #ids do
        local card = Theme.surface(content, function(card)
            local id = card.cardID
            if id then
                activate(pages[id], id)
            end
        end)
        card.lip:Hide()
        card.edge:Hide()
        Theme.outline(card, colors.panelEdge)
        local stripe = Theme.rectangle(card, colors.divider, "BORDER")
        stripe:SetPoint("TOPLEFT", 1, -1)
        stripe:SetPoint("BOTTOMLEFT", 1, 1)
        stripe:SetWidth(2)
        local title = Theme.text(card, "meta", colors.secondary)
        title:SetPoint("TOPLEFT", 12, -8)
        title:SetPoint("TOPRIGHT", -10, -8)
        title:SetWordWrap(false)
        local value = Theme.text(card, "page", colors.goldBright)
        value:SetPoint("BOTTOMLEFT", 12, 7)
        value:SetPoint("BOTTOMRIGHT", -10, 7)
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
    self.back = Theme.actionButton(content, "secondary", L.membersPrevious, 84, function()
        self.page = self.page - 1
        self:refresh(true)
    end, 24)
    self.next = Theme.actionButton(content, "secondary", L.membersNext, 76, function()
        self.page = self.page + 1
        self:refresh(true)
    end, 24)
    local pageNumber = Theme.text(content, "meta", colors.muted)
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

-- Goal shortcuts sit in a strip under the guild cards; positions are local
-- to goalsHost, which refresh places once the grid height is known.
function Dashboard:placeRewards(width)
    local columns = width >= 600 and 4 or 2
    local gap, height = 10, 48
    local cardWidth = math.floor((width - gap * (columns - 1)) / columns)
    local count = 0
    for _, card in ipairs(self.goals) do
        local page = card.rewardGoal
        local visible = addon.pageAvailable(page)
            and (page ~= "rewardAccess" or self.goalAttunement ~= nil)
            and (page ~= "rewardExperience" or self.goalLeveling == true)
        card:SetShown(visible)
        if visible then
            local x = (count % columns) * (cardWidth + gap)
            local y = 30 + math.floor(count / columns) * (height + gap)
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", self.goalsHost, "TOPLEFT", x, -y)
            card:SetSize(cardWidth, height)
            count = count + 1
        end
    end
    self.goalsHeight = count > 0 and 30 + math.ceil(count / columns) * (height + gap) - gap or 0
end

function Dashboard:refresh(force)
    local core = self.core
    local at = core.platform:serverTime()
    if not at or not core:ready() then
        return
    end
    local width, height =
        math.floor(self.frame:GetWidth() - Theme.sizes.contentLeft - 44), math.floor(self.frame:GetHeight())
    local resized = self.width ~= width or self.height ~= height
    local goalsChanged = false
    if
        self.frame:IsShown()
        and self.pane:IsShown()
        and (self.goalsDirty or self.goalOwner ~= core.character or self.goalGuild ~= core.guild)
    then
        local platform = core.platform
        local level = platform:read(platform.api.UnitLevel, "player")
        local access = addon.RewardAccess.readOnyxia(platform)
        local leveling = addon.isInteger(level, 1, 59)
        -- Only confirmed raid attunement actions belong on this card.
        local attunement
        if
            access.status == "active"
            and access.amulets == 0
            and type(access.step) == "string"
            and access.step ~= ""
        then
            attunement = "onyxia"
        end
        goalsChanged = self.goalAttunement ~= attunement or self.goalLeveling ~= leveling
        self.goalAttunement, self.goalLeveling = attunement, leveling
        self.goalOwner, self.goalGuild, self.goalsDirty = core.character, core.guild, nil
    end
    if resized then
        self.width, self.height = width, height
        self.content:SetWidth(width)
    end
    if self.rewardDebug ~= addon.debugBuild then
        self.rewardDebug, self.order, goalsChanged = addon.debugBuild, nil, true
    end
    if resized or goalsChanged then
        self:placeRewards(width)
    end
    core.announcements:touch()
    self:scanRecipes(at)
    local layout = self:layout()
    local service = core.upgrades
    local revision, bag = service and service.personalRevision, service and service.bagRevision
    local evidenceChanged = self.personalService ~= service
        or self.personalRevision ~= revision
        or self.personalBagRevision ~= bag
        or self.personalOwner ~= core.character
    self.personalService, self.personalRevision, self.personalBagRevision, self.personalOwner =
        service, revision, bag, core.character
    if
        not force
        and not resized
        and not goalsChanged
        and not evidenceChanged
        and self.order
        and at < (self.nextRead or 0)
    then
        return
    end
    if at >= (self.nextRead or 0) or not self.values then
        self.nextRead, self.values = at + 5, self:measure(at)
    end
    self.order = self.order or Dashboard.rank(layout, self.values, at)
    local signals, covered = {}, {}
    for _, signal in ipairs(self.guildHighlights or {}) do
        if visibility(layout, signal.section) ~= "hidden" then
            signals[#signals + 1] = signal
            covered[signal.section] = true
            if #signals == 2 then
                break
            end
        end
    end
    local commitment
    for page, event in pairs(self.commitments or {}) do
        if
            visibility(layout, page) ~= "hidden"
            and (
                not commitment
                or event.joined and not commitment.joined
                or event.joined == commitment.joined
                    and (event.start < commitment.start or event.start == commitment.start and event.page < commitment.page)
            )
        then
            commitment = event
        end
    end
    local highlightsHeight = self.highlights:arrange(width, commitment, {}, nil, signals, at)
    self.highlightsHost:SetHeight(math.max(1, highlightsHeight))
    local offset = highlightsHeight > 0 and highlightsHeight + Theme.sizes.gap or 0
    local visible = {}
    local artisan = core.crafting:isArtisan(core.character)
    for _, id in ipairs(Dashboard.visibleCards(self.order, layout, self.values, artisan)) do
        local summarized = commitment and commitment.page == id and self.values[id] == 1
        if layout.manual or visibility(layout, id) == "always" or not (covered[id] or summarized) then
            visible[#visible + 1] = id
        end
    end
    local columns = math.min(width >= 600 and 3 or 2, math.max(1, #visible))
    local gap = 8
    local cardWidth = math.floor((width - gap * (columns - 1)) / columns)
    local cardHeight = 58
    self.other:SetShown(#visible > 0)
    self.other:SetPoint("TOPLEFT", 0, -offset - 4)
    local gridTop = offset + 30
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
    self.back:SetPoint("TOPRIGHT", -128, -offset)
    self.next:SetPoint("TOPRIGHT", 0, -offset)
    Theme.setText(self.pageNumber, ("%d / %d"):format(self.page, page))
    local index, gridHeight = 0, 0
    for _, position in ipairs(positions) do
        if position.page == self.page then
            index = index + 1
            local card = self.cards[index]
            card.cardID = position.id
            card:ClearAllPoints()
            card:SetPoint(
                "TOPLEFT",
                position.column * (cardWidth + gap),
                -gridTop - position.row * (cardHeight + gap)
            )
            card:SetSize(position.wide and width or cardWidth, cardHeight)
            gridHeight = position.row * (cardHeight + gap) + cardHeight
            local number = self.values[position.id]
            local emphasis = number and number > 0
            Theme.setText(card.title, L.dashboardCards[position.id])
            local preview = self.signalPreviews and self.signalPreviews[position.id]
            card.signals = preview
            local upcoming = preview and (preview.upcoming or preview[1])
            if position.id == "orders" and number == 0 then
                Theme.font(card.value, "meta")
                Theme.setText(card.value, L.dashboardOrdersEmpty)
            elseif upcoming then
                Theme.font(card.value, "body")
                Theme.setText(card.value, addon.Widgets.display(upcoming.timing or upcoming.title))
            else
                Theme.font(card.value, "page")
                Theme.setText(card.value, number and tostring(number) or L.dashboardLoading)
            end
            card.stripe:SetColorTexture(unpack(emphasis and colors.gold or colors.divider))
            card.value:SetTextColor(
                unpack(emphasis and not (upcoming and upcoming.warning) and colors.goldBright or colors.muted)
            )
            card:Show()
        end
    end
    for i = index + 1, #self.cards do
        self.cards[i].cardID = nil
        self.cards[i]:Hide()
    end
    local goalsTop = #visible > 0 and gridTop + gridHeight + Theme.sizes.gap or offset
    self.goalsHost:ClearAllPoints()
    self.goalsHost:SetPoint("TOPLEFT", 0, -goalsTop)
    self.goalsTitle:ClearAllPoints()
    self.goalsTitle:SetPoint("TOPLEFT", self.goalsHost, "TOPLEFT", 0, -4)
    self.goalsTitle:SetShown(self.goalsHeight > 0)
    self.content:SetHeight(math.max(38, goalsTop + self.goalsHeight + 4))
end
