local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Parts, display = Theme.colors, addon.WishParts, addon.Widgets.display
-- Percorso BIS › Cosa fare. On top the goals, each with how far it is; a
-- click chooses the one to follow. Below, where to go now and why it is worth
-- it, the places after it and what goes on meanwhile.
local View = {}
View.__index = View
addon.WishRoadView = View

local picked = Theme.hex("#16271F")
local goalHeight, goalShort = 76, 68
local bandHeight, pieceHeight, reasonHeight = 76, 58, 26
-- A piece of the first set has a line more: what to take there.
local handInHeight = 72
local rowHeight, runHeight, runShort = 58, 86, 58
local gap, title = 8, 30
-- Lists that can grow show this many and say how many are left.
local mostPieces, mostIcons, mostRows, mostRuns, mostSkipped = 6, 4, 4, 6, 3

local function fit(button)
    button:SetWidth(math.ceil(Theme.textWidth(button.label, 7)) + 32)
end

local function buildGoal(self, mode)
    local card = CreateFrame("Button", nil, self.scroll.content)
    card.mode = mode
    card.fill, card.edges = Theme.roundBox(card, Parts.ground, colors.panelEdge)
    card.glow = Theme.roundGlow(card, colors.success)
    Theme.roundHover(card)
    card.name = Theme.textLine(card, "bar", colors.goldTitle)
    card.name:SetPoint("TOPLEFT", 14, -11)
    card.count = Theme.textLine(card, "body", colors.text)
    card.about = Theme.textLine(card, "meta", colors.secondary)
    card.about:SetPoint("TOPLEFT", 14, -34)
    card.about:SetPoint("RIGHT", -14, 0)
    card.bar = Theme.progress(card, 6, colors.gold)
    card.bar:SetPoint("BOTTOMLEFT", 14, 12)
    card:SetScript("OnClick", function()
        self.scroll:SetVerticalScroll(0)
        self.go.mode(mode)
    end)
    Theme.hint(card, L.bis.modes[mode], { L.bis.about[mode] })
    return card
end

local function buildReason(card)
    local row = CreateFrame("Frame", nil, card)
    row:SetHeight(reasonHeight)
    row.icon = Theme.icon(row, "activities", 20, colors.gold)
    row.icon:SetPoint("LEFT")
    row.text = Theme.textLine(row, "body", colors.text)
    row.text:SetPoint("LEFT", 29, 0)
    row.text:SetPoint("RIGHT")
    return row
end

local function buildNext(self)
    local card = CreateFrame("Button", nil, self.scroll.content)
    Theme.roundGround(card, Parts.ground)
    card:SetScript("OnClick", function()
        self:openStep(card.step)
    end)
    card:SetScript("OnEnter", function()
        card.more:SetTextColor(unpack(colors.goldBright))
    end)
    card:SetScript("OnLeave", function()
        card.more:SetTextColor(unpack(colors.gold))
    end)
    card.band = addon.PageParts.band(card, self.core, bandHeight, 0.4)
    card.band:SetPoint("TOPLEFT")
    card.band:SetPoint("TOPRIGHT")
    local top = card.band.top
    card.frame = CreateFrame("Frame", nil, card)
    card.frame:SetAllPoints()
    card.frame:SetFrameLevel((top:GetFrameLevel() or 1) + 2)
    Theme.roundGlow(card.frame, colors.success)
    Theme.showOutline(card.band.edges, false)
    card.name = Theme.textLine(top, "bar", colors.goldBright)
    card.name:SetPoint("LEFT", 16, 11)
    card.name:SetPoint("RIGHT", -12, 11)
    card.meta = Theme.textLine(top, "body", colors.railText)
    card.meta:SetPoint("LEFT", 16, -13)
    card.meta:SetPoint("RIGHT", -12, -13)
    card.more = Theme.textLine(top, "meta", colors.gold)
    card.more:SetPoint("TOPRIGHT", -14, -12)
    Theme.setText(card.more, L.bis.detail.open)
    card.pieces, card.reasons = {}, {}
    card.rule = Theme.rectangle(card, colors.divider)
    card.rule:SetHeight(1)
    card.enter = Theme.actionButton(card, "primary", "", 120, function()
        card.enter.run()
    end, 30)
    card.enter:SetPoint("BOTTOMRIGHT", -14, 12)
    card.group = Theme.actionButton(card, "secondary", L.wish.group, 120, function()
        self.go.group(card.step.dungeon)
    end, 30)
    card.group:SetPoint("RIGHT", card.enter, "LEFT", -10, 0)
    -- Who else looks for something there.
    card.seek = CreateFrame("Frame", nil, card)
    card.seek:SetHeight(reasonHeight)
    card.seek:EnableMouse(true)
    Theme.icon(card.seek, "dot", 12, colors.successText):SetPoint("LEFT")
    card.seek.text = Theme.textLine(card.seek, "body", colors.text)
    card.seek.text:SetPoint("LEFT", 18, 0)
    Theme.hint(card.seek, function()
        return L.wish.seekers, Parts.seekerLines(self.core, card.seekers)
    end)
    return card
end

local function buildPiece(self, parent)
    local piece = CreateFrame("Frame", nil, parent)
    piece:SetHeight(pieceHeight)
    piece.icon = Parts.icon(piece, 42, self.go.piece)
    piece.icon:SetPoint("LEFT", 0, 0)
    piece.name = Theme.textLine(piece, "body", colors.text)
    piece.name:SetPoint("LEFT", 52, 9)
    piece.name:SetPoint("RIGHT", -4, 9)
    piece.text = Theme.textLine(piece, "meta", colors.secondary)
    piece.text:SetPoint("LEFT", 52, -10)
    piece.text:SetPoint("RIGHT", -4, -10)
    piece.take = Theme.textLine(piece, "meta", colors.text)
    piece.take:SetPoint("LEFT", 52, -1)
    piece.take:SetPoint("RIGHT", -4, -1)
    -- What the build wears in the end comes first; what is only handed in for
    -- it is the way there.
    function piece.set(_, fact)
        local id = Parts.final(fact)
        piece.icon:set(id)
        piece.words = Parts.name(self.core, id)
        piece.name:SetTextColor(unpack(Parts.quality(id)))
        piece.first = fact.target and L.bis.take:format(Parts.colored(self.core, fact.id)) or nil
        piece.take:SetShown(piece.first ~= nil)
        Theme.setText(piece.text, Parts.source(self.core, fact))
    end
    function piece.fit(_, width)
        Theme.fitText(piece.name, piece.words, "body", width)
        local up, down = piece.first and 18 or 9, piece.first and -19 or -10
        for text, y in pairs({ [piece.name] = up, [piece.text] = down }) do
            text:ClearAllPoints()
            text:SetPoint("LEFT", 52, y)
            text:SetPoint("RIGHT", -4, y)
        end
        if piece.first then
            Theme.fitText(piece.take, piece.first, "meta", width)
        end
    end
    return piece
end

local function buildRow(self)
    local row = CreateFrame("Button", nil, self.scroll.content)
    row:SetHeight(rowHeight)
    Theme.roundGround(row, Parts.ground)
    row.band = addon.PageParts.band(row, self.core, rowHeight)
    row.band:SetPoint("TOPLEFT")
    row.over = CreateFrame("Frame", nil, row)
    row.over:SetAllPoints()
    row.over:SetFrameLevel((row.band.top:GetFrameLevel() or 1) + 2)
    row.edges = Theme.roundLine(row.over, colors.panelEdge)
    Theme.showOutline(row.band.edges, false)
    row.badge = Parts.badge(row.over, 26)
    row.badge:SetPoint("LEFT", 13, 0)
    row.name = Theme.textLine(row.over, "body", colors.text)
    row.meta = Theme.textLine(row.over, "meta", colors.secondary)
    row.more = Theme.textLine(row.over, "meta", colors.muted)
    Theme.icon(row.over, "right", 14, colors.gold):SetPoint("RIGHT", -10, 0)
    row.icons = {}
    for index = 1, mostIcons do
        row.icons[index] = Parts.icon(row.over, 36, self.go.piece)
    end
    row:SetScript("OnClick", function()
        self:openStep(row.step)
    end)
    row:SetScript("OnEnter", function()
        Theme.setOutline(row.edges, colors.gold)
    end)
    row:SetScript("OnLeave", function()
        Theme.setOutline(row.edges, colors.panelEdge)
    end)
    return row
end

-- What goes on meanwhile: an errand, with its bar when it can be measured.
local function buildRun(self)
    local run = CreateFrame("Button", nil, self.scroll.content)
    run.edges = select(2, Theme.roundBox(run, Parts.ground, colors.panelEdge))
    run.sign = Theme.icon(run, "treasury", 34, colors.goldTitle)
    run.sign:SetPoint("TOPLEFT", 13, -13)
    run.icons = {}
    for index = 1, 3 do
        run.icons[index] = Parts.icon(run, 36, self.go.piece)
        run.icons[index]:SetPoint("TOPLEFT", 11 + (index - 1) * 46, -11)
    end
    run.name = Theme.textLine(run, "body", colors.goldTitle)
    run.right = Theme.textLine(run, "meta", colors.text)
    run.right:SetJustifyH("RIGHT")
    run.text = Theme.text(run, "meta", colors.secondary)
    run.text:SetWordWrap(true)
    run.text:SetJustifyV("TOP")
    run.bar = Theme.progress(run, 6, colors.gold)
    run.arrow = Theme.icon(run, "right", 14, colors.gold)
    run.arrow:SetPoint("RIGHT", -10, 0)
    run:SetScript("OnClick", function()
        run.data.open()
    end)
    run:SetScript("OnEnter", function()
        Theme.setOutline(run.edges, colors.gold)
    end)
    run:SetScript("OnLeave", function()
        Theme.setOutline(run.edges, colors.panelEdge)
    end)
    return run
end

-- A piece before the raids that is not worth it, beside the one that comes.
local function buildSkipped(self)
    local card = CreateFrame("Frame", nil, self.scroll.content)
    card:SetHeight(addon.Wishes.enabled and 118 or 82)
    Theme.roundBox(card, Parts.ground, colors.panelEdge)
    card.first = Parts.icon(card, 36, self.go.piece)
    card.first:SetPoint("TOPLEFT", 10, -10)
    if card.first.itemIcon.SetDesaturated then
        card.first.itemIcon:SetDesaturated(true)
    end
    card.first.itemIcon:SetAlpha(0.45)
    Theme.icon(card, "right", 14, colors.gold):SetPoint("TOPLEFT", 51, -21)
    card.second = Parts.icon(card, 36, self.go.piece)
    card.second:SetPoint("TOPLEFT", 70, -10)
    card.name = Theme.textLine(card, "body", colors.text)
    card.name:SetPoint("TOPLEFT", 116, -11)
    card.name:SetPoint("RIGHT", -8, 0)
    card.place = Theme.textLine(card, "meta", colors.secondary)
    card.place:SetPoint("TOPLEFT", 116, -30)
    card.place:SetPoint("RIGHT", -8, 0)
    card.why = Theme.textLine(card, "meta", colors.secondary)
    card.why:SetPoint("TOPLEFT", 10, -56)
    card.why:SetPoint("RIGHT", -8, 0)
    card.want = Theme.actionButton(card, "secondary", L.wish.anyway, 150, function()
        self.go.want(card.id, true)
    end, 28)
    card.want:SetPoint("BOTTOMRIGHT", -10, 10)
    card.want:SetShown(addon.Wishes.enabled)
    function card.set(_, row)
        card.id = row.id
        card.first:set(row.id)
        card.second:set(row.instead)
        Theme.fitText(card.name, Parts.name(self.core, row.instead), "body")
        card.name:SetTextColor(unpack(Parts.quality(row.instead)))
        Theme.setText(card.place, Parts.place(self.core, self.facts(row.instead)))
        Theme.setText(card.why, L.wish.skippedWhy)
    end
    return card
end

--- `top` is the height of the row of the tabs.
function View.new(core, parent, top, go)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    local self = setmetatable({ core = core, pane = pane, top = top }, View)
    self.go = setmetatable({
        detail = function(key)
            self:showDetail(key)
        end,
    }, { __index = go })
    self.scroll = Widgets.scrollFrame(pane)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -top - 12)
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    self.goals = {}
    for index, mode in ipairs(addon.BisRoad.modes()) do
        self.goals[index] = buildGoal(self, mode)
    end
    self.arrow = Theme.icon(content, "right", 16, colors.gold)
    self.note = Theme.text(content, "body", colors.secondary)
    self.note:SetWordWrap(true)
    self.lead = Theme.actionButton(content, "secondary", "", 170, function()
        self.lead.run()
    end, 30)
    self.nextTitle, self.laterTitle =
        Theme.blockTitle(content, L.bis.now), Theme.blockTitle(content, L.bis.next)
    self.rest = Theme.link(content, "", function()
        self.all = true
        self:draw()
    end)
    self.runTitle = Theme.blockTitle(content, L.bis.meanwhile)
    self.runMore = Theme.textLine(content, "meta", colors.muted)
    self.skippedTitle = Theme.blockTitle(content, L.wish.skipped)
    self.next = buildNext(self)
    self.rows, self.runs, self.skips = {}, {}, {}
    self.scroll:HookScript("OnSizeChanged", function()
        if pane:IsVisible() then
            self:arrange()
        end
    end)
    return self
end

-- The detail of a card takes the place of the page until it is closed.
function View:showDetail(key)
    self.detail = self.detail
        or addon.BisDetailView.new(self.core, self.pane, self.top, self.go, function()
            self:closeDetail()
        end)
    self.scroll:SetShown(not self.detail:open(key, self.road, self.facts))
end

function View:closeDetail()
    if self.detail then
        self.detail:close()
    end
    self.scroll:Show()
end

function View:SetShown(shown)
    self:closeDetail()
    self.pane:SetShown(shown)
    self.all = shown and self.all or nil
end

--- `road` is the last reading of `bis` (BisRoad).
function View:refresh(road, bis)
    self.road = road
    self.facts = function(id)
        return bis:facts(id)
    end
    self:draw()
end

function View:openStep(step)
    -- Of a single piece outside the dungeons, its guide says it all.
    if step.climb or step.dungeon or #step.pieces > 1 then
        self:showDetail(addon.BisDetail.key(step))
    else
        self.go.piece(Parts.final(step.pieces[1]))
    end
end

-- What a row of "Poi" says under the name, and whether it is good news.
local function about(core, step)
    if step.climb then
        return Parts.climbFor(core, step)
    elseif step.opens then
        return L.wish.opens:format(Parts.place(core, { dungeon = step.opens })), true
    end
    local gate = step.gate
    local parts = { Parts.gives(step) }
    if step.raid then
        parts[#parts + 1] = L.wish.raid
    elseif step.effort then
        parts[#parts + 1] = L.equipmentEffortShort[step.effort]
    end
    if gate.need then
        parts[#parts + 1] = (gate.need.own and L.wish.needOwn or L.wish.needGroup):format(gate.need.title)
    end
    if step.reals then
        parts[#parts + 1] = L.bis.shortReals:format(step.reals)
    end
    return table.concat(parts, " · ")
end

View.about = about

local function picture(band, step)
    if band.subject ~= step.key then
        band.subject, band.file = step.key, nil
        band.art:set(Parts.subject(step))
    end
end

-- Why it is worth going there: { icon, text }.
function View:reasons(step)
    local core, W, rows, become = self.core, L.bis, {}, 0
    local function add(icon, text)
        rows[#rows + 1] = { icon, text }
    end
    for index, open in ipairs(step.unlocks or {}) do
        if index <= 3 then
            local text = W.climbThen:format(Parts.place(core, open), Parts.gives(open, true))
            add(open.raid and "goals" or "dungeon", text)
        end
    end
    if step.gate.need then
        add(
            "dungeon",
            (step.gate.need.own and L.wish.needOwn or L.wish.needGroup):format(step.gate.need.title)
        )
    elseif step.gate.access then
        add("dungeon", W.needAccess)
    end
    if step.opens then
        add("dungeon", W.opens:format(Parts.place(core, { dungeon = step.opens })))
    end
    for _, fact in ipairs(step.pieces) do
        become = become + (fact.target and 1 or 0)
    end
    if become > 0 then
        add("members", become > 1 and W.become or W.becomeOne)
    end
    if step.quest then
        local state = self.chain and self.chain.cost.state
        local name = addon.GameNames.quest(state and state.id, step.quest.name)
        add("quest", W.chainHere:format(display(name)))
    end
    if step.reals then
        add("treasury", W.realsHere:format(step.reals, self.reals.missing))
    end
    if step.raises then
        local names = {}
        for index, name in ipairs(step.raises) do
            names[index] = display(name)
        end
        add("administration", W.raises:format(Parts.listed(names)))
    end
    return rows
end

--- What the golden button of a step says and does.
function View:way(step)
    local go = self.go
    if step.climb then
        return L.bis.toQuests, go.experience
    elseif step.raid then
        return L.wish.raidGuide, function()
            go.guide(step.dungeon)
        end
    elseif step.dungeon and addon.DungeonEntrance.data(step.dungeon) then
        return L.wish.enter, function()
            go.enter(step.dungeon)
        end
    end
    return L.wish.open, function()
        self:openStep(step)
    end
end

--- Whether a group can be looked for, for the place of a step.
function View:joins(step)
    local can = self.go.can
    return step.dungeon ~= nil and not step.raid and can ~= nil and can("group", step.dungeon) == true
end

function View:drawNext(step)
    local card = self.next
    card.step = step
    picture(card.band, step)
    Theme.setText(card.name, Parts.place(self.core, step))
    local meta = { step.climb and L.itemStepLevelNow:format(step.from) or Parts.gives(step, true) }
    if step.raid then
        meta[2] = L.wish.raid
    elseif step.effort then
        meta[2] = L.equipmentEffortShort[step.effort]
    end
    Theme.setText(card.meta, table.concat(meta, " · "))
    card.shown = math.min(#step.pieces, mostPieces)
    Parts.pool(card.pieces, card.shown, function()
        return buildPiece(self, card)
    end)
    card.pieceHeight = pieceHeight
    for index = 1, card.shown do
        card.pieces[index]:set(step.pieces[index])
        card.pieceHeight = step.pieces[index].target and handInHeight or card.pieceHeight
    end
    local reasons = self:reasons(step)
    card.why = #reasons
    Parts.pool(card.reasons, #reasons, function()
        return buildReason(card)
    end)
    for index, reason in ipairs(reasons) do
        Theme.setIcon(card.reasons[index].icon, reason[1], colors.gold)
        card.reasons[index].words = reason[2]
    end
    local caption, run = self:way(step)
    Theme.setText(card.enter, caption)
    fit(card.enter)
    card.enter.run = run
    card.group:SetShown(self:joins(step))
    fit(card.group)
    card.seekers = step.dungeon and self.core.wishes:seekersIn(step.dungeon) or {}
    card.seek:SetShown(#card.seekers > 0)
    Theme.setText(card.seek.text, Parts.seeking(#card.seekers))
    card.seek:SetWidth(math.ceil(Theme.textWidth(card.seek.text, 7)) + 20)
end

function View:drawRow(row, step, number)
    row.step = step
    picture(row.band, step)
    row.badge:set(number)
    Theme.setText(row.name, Parts.place(self.core, step))
    local text, good = about(self.core, step)
    Theme.setText(row.meta, text)
    row.meta:SetTextColor(unpack(good and colors.successText or colors.secondary))
end

-- What an errand is for: the piece alone, or how many.
local function purpose(core, pieces)
    if #pieces == 1 then
        return L.bis.forPiece:format(Parts.colored(core, pieces[1].id))
    end
    return L.bis.forMany:format(#pieces)
end

-- A row of "Nel frattempo": { sign or pieces, name, right, text, fraction,
-- open }.
function View:errand(row)
    local core, go, W = self.core, self.go, L.bis
    local id = row.id
    local data = {
        open = function()
            go.piece(id)
        end,
    }
    -- What is more than one piece with its own guide has a detail.
    if row.group and (#row.pieces > 1 or row.group ~= "craft" and row.group ~= "market") then
        data.open = function()
            self:showDetail(addon.BisDetail.key(row))
        end
    end
    if row.group == "chain" then
        local state, parts = row.cost.state, 4
        data.pieces, data.name = { row }, W.set
        data.right = W.setPart:format(math.min(parts, state.part + 1), parts)
        data.text = state.quest
            and W.setNext:format(display(addon.GameNames.quest(state.id, state.quest.name)))
        data.fraction = (state.index - 1) / state.total
    elseif row.group == "reals" then
        data.sign, data.name = "treasury", W.reals
        data.right = W.of:format(row.have, row.need)
        data.text = purpose(core, row.pieces)
            .. "\n"
            .. (row.missing > 0 and W.lack:format(row.missing) or W.enough)
        data.fraction = row.need > 0 and row.have / row.need or 0
    elseif row.group == "standing" then
        local standing, Advice = row.standing, addon.HomeAdvice
        data.sign, data.name = "administration", display(standing.name or "")
        data.right = not standing.unknown and Advice.standingName(standing.now) or ""
        local what = row.chain and W.forSet
            or #row.pieces == 1 and Parts.colored(core, id)
            or L.wish.pieces:format(#row.pieces)
        data.text = W.rankFor:format(Advice.standingName(standing.rank) or "", what)
            .. "\n"
            .. W.points:format(Advice.number(standing.missing))
        data.fraction = standing.fraction
    elseif row.group and #row.pieces > 1 then
        data.pieces, data.name = row.pieces, W[row.group]
        data.text = L.wish.pieces:format(#row.pieces)
    else
        data.pieces, data.item, data.name = { row }, id, Parts.name(core, id)
        data.text = row.group == "market" and W.market or Parts.source(core, row)
    end
    return data
end

function View:drawRun(run, row)
    local data = self:errand(row)
    run.data = data
    run.sign:SetShown(data.sign ~= nil)
    if data.sign then
        Theme.setIcon(run.sign, data.sign, colors.goldTitle)
    end
    run.shown = 0
    for index, icon in ipairs(run.icons) do
        local fact = data.pieces and data.pieces[index]
        icon:SetShown(fact and true or false)
        if fact then
            icon:set(fact.id)
            run.shown = index
        end
    end
    run.name:SetTextColor(unpack(data.item and Parts.quality(data.item) or colors.goldTitle))
    Theme.setText(run.right, data.right or "")
    Theme.setText(run.text, data.text or "")
    run.bar:SetShown(data.fraction ~= nil)
    run:SetHeight(data.fraction and runHeight or runShort)
end

function View:drawSide(road)
    local count = math.min(#road.meanwhile, mostRuns)
    Parts.pool(self.runs, count, function()
        return buildRun(self)
    end)
    for index = 1, count do
        self:drawRun(self.runs[index], road.meanwhile[index])
    end
    self.runTitle:SetShown(count > 0)
    local left = #road.meanwhile - count
    self.runMore:SetShown(left > 0)
    Theme.setText(self.runMore, "+" .. (left == 1 and L.wish.pieceOne or L.wish.pieces:format(left)))
    local skipped = math.min(#road.skipped, mostSkipped)
    Parts.pool(self.skips, skipped, function()
        return buildSkipped(self)
    end)
    self.skippedTitle:SetShown(skipped > 0)
    for index = 1, skipped do
        self.skips[index]:set(road.skipped[index])
    end
end

function View:drawGoals(road)
    for index, mode in ipairs(addon.BisRoad.modes()) do
        local card, goal = self.goals[index], road.goals[mode]
        local known, chosen = goal and goal.total > 0, mode == road.mode
        card.fraction = known and goal.done / goal.total or 0
        Theme.showOutline(card.glow, chosen)
        card.fill:SetColorTexture(unpack(chosen and picked or Parts.ground))
        Theme.setText(card.name, L.bis.modes[mode])
        Theme.setText(card.count, known and Parts.progress(goal) or "")
        Theme.setText(card.about, L.bis.about[mode])
    end
end

-- What to say when there is no place to go, and the button that helps.
function View:say(road)
    local first, W, go = road.steps[1], L.bis, self.go
    if road.unread then
        local waits = road.state ~= "level" and road.state ~= "build"
        return L.goalsOwnState[road.state or "reading"], not waits and W.toGear or nil, go.equipment
    elseif first then
        return nil
    elseif #road.meanwhile > 0 then
        return L.wish.noTravel
    elseif road.mode == "own" then
        return L.wish.noPlace, W.toWishes, go.list
    end
    return L.wish.doneAll, road.mode == "pre" and W.toRaid or nil, function()
        go.mode("raid")
    end
end

--- What the reasons of a step ask the road: the chain and the coins.
function View:know(road)
    self.chain, self.reals = nil, nil
    for _, row in ipairs(road.meanwhile) do
        self.chain = row.group == "chain" and row or self.chain
        self.reals = row.group == "reals" and row or self.reals
    end
end

function View:draw()
    local road = self.road
    if not road then
        return
    end
    if self.detail and self.detail.key and not self.detail:open(self.detail.key, road, self.facts) then
        self:closeDetail()
    end
    self:drawGoals(road)
    self:know(road)
    local note, caption, run = self:say(road)
    self.note:SetShown(note ~= nil)
    Theme.setText(self.note, note or "")
    self.lead:SetShown(caption ~= nil)
    if caption then
        Theme.setText(self.lead, caption)
        fit(self.lead)
        self.lead.run = run
    end
    local first = road.steps[1]
    self.next:SetShown(first ~= nil)
    self.nextTitle:SetShown(first ~= nil)
    if first then
        self:drawNext(first)
    end
    local later = math.max(0, #road.steps - 1)
    -- One more is a row, not a line that promises it.
    local shown = (self.all or later <= mostRows + 1) and later or mostRows
    self.laterTitle:SetShown(later > 0)
    Parts.pool(self.rows, shown, function()
        return buildRow(self)
    end)
    for index = 1, shown do
        self:drawRow(self.rows[index], road.steps[index + 1], index + 1)
    end
    self.rest:SetShown(later > shown)
    if later > shown then
        -- The places are named and counted, not the levels between them.
        local name, count = nil, -1
        for index = shown + 2, #road.steps do
            local step = road.steps[index]
            if not step.climb then
                name, count = name or Parts.place(self.core, step), count + 1
            end
        end
        Theme.setLink(
            self.rest,
            count > 0 and L.bis.thenMany:format(name, count) or L.bis.thenOne:format(name)
        )
    end
    self:drawSide(road)
    self:arrange()
end

function View:arrangeGoals(width)
    local wide = width >= 760
    local space = wide and 22 or 8
    local count = #self.goals
    local each = math.floor((width - (count - 1) * space) / count)
    local height = wide and goalHeight or goalShort
    for index, card in ipairs(self.goals) do
        card:SetSize(each, height)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", (index - 1) * (each + space), 0)
        card.about:SetShown(wide)
        card.count:ClearAllPoints()
        if wide then
            card.count:SetPoint("TOPRIGHT", -14, -12)
        else
            card.count:SetPoint("TOPLEFT", 14, -30)
        end
        local taken = wide and math.ceil(Theme.textWidth(card.count, 7)) + 8 or 0
        Theme.fitText(card.name, card.name:GetText(), "bar", each - 28 - taken)
        if wide then
            Theme.fitText(card.about, card.about:GetText(), "meta", each - 28)
        end
        card.bar:SetWidth(each - 28)
        Theme.setProgress(
            card.bar,
            card.fraction,
            each - 28,
            self.road.mode == card.mode and colors.success or colors.gold
        )
    end
    self.arrow:SetShown(wide)
    self.arrow:ClearAllPoints()
    self.arrow:SetPoint("CENTER", self.scroll.content, "TOPLEFT", each + space / 2, -height / 2)
    return height
end

function View:arrangeNext(width)
    local card = self.next
    local columns = width >= 540 and 3 or width >= 360 and 2 or 1
    if card.pieceHeight == handInHeight and width < 720 then
        -- Three lines of names want more room.
        columns = math.min(columns, 2)
    end
    columns = math.min(columns, math.max(1, card.shown))
    local each = math.floor((width - 28) / columns)
    for index = 1, card.shown do
        local piece = card.pieces[index]
        piece:ClearAllPoints()
        piece:SetHeight(card.pieceHeight)
        piece:SetPoint(
            "TOPLEFT",
            14 + (index - 1) % columns * each,
            -bandHeight - 8 - math.floor((index - 1) / columns) * card.pieceHeight
        )
        piece:SetWidth(each)
        piece:fit(each - 56)
    end
    local y = bandHeight + 8 + math.ceil(card.shown / columns) * card.pieceHeight + 2
    card.rule:SetShown(card.shown > 0)
    card.rule:ClearAllPoints()
    card.rule:SetPoint("TOPLEFT", 14, -y)
    card.rule:SetPoint("RIGHT", -14, 0)
    y = y + 6
    -- The reasons on the left; who else goes there and the buttons beside them,
    -- or under them in a narrow window.
    local buttons = card.enter:GetWidth() + (card.group:IsShown() and card.group:GetWidth() + 10 or 0)
    local seek = card.seek:IsShown() and card.seek:GetWidth() or 0
    local room = width - 28 - math.max(buttons, seek) - 18
    local beside = room >= 250
    for index = 1, card.why do
        local row = card.reasons[index]
        local wide = beside and room or width - 28
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 14, -y - (index - 1) * reasonHeight)
        row:SetWidth(wide)
        Theme.fitText(row.text, row.words, "body", wide - 29)
    end
    local reasons = card.why * reasonHeight
    local together = seek > 0 and seek + buttons + 40 > width
    card.seek:ClearAllPoints()
    local footer = 30 + 6
    if beside and seek > 0 and (card.why > 1 or together) then
        card.seek:SetPoint("TOPRIGHT", -14, -y)
        footer = footer + reasonHeight + 4
    elseif seek > 0 and together then
        card.seek:SetPoint("TOPLEFT", 14, -y - reasons)
        reasons = reasons + reasonHeight
    elseif seek > 0 then
        card.seek:SetPoint("BOTTOMLEFT", 14, 14)
        beside = beside and card.why == 0
    end
    local height = y + (beside and math.max(reasons, footer) or reasons + footer) + 10
    card:SetSize(width, height)
    return height
end

function View.arrangeRow(_, row, width)
    local step = row.step
    local band = width >= 560 and 190 or 110
    row.band:SetWidth(band)
    local most = width >= 560 and mostIcons or width >= 420 and 2 or 1
    local count = math.min(#step.pieces, most)
    local left = #step.pieces - count
    Theme.setText(row.more, left > 0 and "+" .. left or "")
    row.more:ClearAllPoints()
    row.more:SetPoint("RIGHT", -34, 0)
    local x = left > 0 and 60 or 34
    for index, icon in ipairs(row.icons) do
        icon:SetShown(index <= count)
        if index <= count then
            icon:set(Parts.final(step.pieces[index]))
            icon:ClearAllPoints()
            icon:SetPoint("RIGHT", -(x + (count - index) * 44), 0)
        end
    end
    local taken = x + count * 44 + 4
    for text, y in pairs({ [row.name] = 9, [row.meta] = -10 }) do
        text:ClearAllPoints()
        text:SetPoint("LEFT", band + 13, y)
        Theme.fitText(text, text:GetText(), text == row.name and "body" or "meta", width - band - 13 - taken)
        text:SetPoint("RIGHT", -taken, y)
    end
    row:SetWidth(width)
end

local function arrangeRun(run, width)
    local data = run.data
    local left = data.sign and 58 or 12 + run.shown * 46
    local edge = 30
    local room = width - left - edge
    run.right:ClearAllPoints()
    run.right:SetPoint("TOPRIGHT", -edge, -12)
    local taken = data.right and data.right ~= "" and math.ceil(Theme.textWidth(run.right, 7)) + 8 or 0
    run.name:ClearAllPoints()
    run.name:SetPoint("TOPLEFT", left, -11)
    Theme.fitText(run.name, data.name, "body", room - taken)
    run.name:SetWidth(room - taken)
    run.text:ClearAllPoints()
    run.text:SetPoint("TOPLEFT", left, -31)
    run.text:SetSize(room, data.fraction and 32 or 18)
    if data.fraction then
        run.bar:ClearAllPoints()
        run.bar:SetPoint("BOTTOMLEFT", left, 9)
        run.bar:SetWidth(room)
        Theme.setProgress(run.bar, data.fraction, room)
    end
    run:SetWidth(width)
end

function View:arrange()
    local width, put = Widgets.layScroll(self.scroll)
    if not width or not self.road then
        return
    end
    local start = self:arrangeGoals(width) + 16
    -- Two columns, or everything in one in a narrow window.
    local wide = width >= 800
    local main = wide and math.floor((width - 20) * 0.665) or width
    local side = wide and width - main - 20 or width
    local y = start
    if self.note:IsShown() then
        put(self.note, 0, y, main)
        y = y + math.ceil(self.note:GetStringHeight() or 18) + 12
        if self.lead:IsShown() then
            put(self.lead, 0, y)
            y = y + 42
        end
    end
    if self.next:IsShown() then
        put(self.nextTitle, 0, y)
        put(self.next, 0, y + title)
        y = y + title + self:arrangeNext(main) + 14
    end
    if self.laterTitle:IsShown() then
        put(self.laterTitle, 0, y)
        y = y + title
        for _, row in ipairs(self.rows) do
            if row:IsShown() then
                put(row, 0, y)
                self:arrangeRow(row, main)
                y = y + rowHeight + gap
            end
        end
        if self.rest:IsShown() then
            put(self.rest, 0, y)
            y = y + 28
        end
    end
    local bottom = y
    local x = wide and main + 20 or 0
    y = wide and start or y + 8
    for _, block in ipairs({
        { self.runTitle, self.runs, self.runMore },
        { self.skippedTitle, self.skips },
    }) do
        if block[1]:IsShown() then
            put(block[1], x, y)
            y = y + title
            for _, card in ipairs(block[2]) do
                if card:IsShown() then
                    put(card, x, y, side)
                    if card.data then
                        arrangeRun(card, side)
                    end
                    y = y + card:GetHeight() + gap
                end
            end
            if block[3] and block[3]:IsShown() then
                put(block[3], x, y)
                y = y + 22
            end
            y = y + 8
        end
    end
    Widgets.fitScroll(self.scroll, math.max(bottom, y))
end
