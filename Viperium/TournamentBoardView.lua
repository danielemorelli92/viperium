local _, addon = ...
-- Tornei: the board of a tournament, with its stages on the left and the
-- standings on the right.
local L, Widget, Model = addon.L, addon.Widgets, addon.TournamentModel
local Theme, PageParts, Scaglie = addon.Theme, addon.PageParts, addon.ScaglieUI
local colors, sizes = Theme.colors, Theme.sizes
local View = addon.TournamentView
local ui = View.ui
local period, stageState, stageMeta, showAction = ui.period, ui.stageState, ui.stageMeta, ui.showAction

local STAGE_ROW = 42
-- Width of the Scaglie column at the right of the standings, shown when the
-- tournament has prizes.
local PRIZE_COLUMN = 64
-- Room of the page controls: the height of their line, and their width beside
-- the buttons that add a stage.
local PAGES_LINE, PAGES_WIDTH = 34, 110

local rankColors = { colors.goldTitle, colors.secondary, Theme.hex("#C08A5A") }
local totalColor = Theme.hex("#F1DDA8")

function View:buildStages(frame)
    local stages = Theme.panel(frame, L.tournamentStages)
    Theme.font(stages.title, "label")
    stages.title:SetTextColor(unpack(colors.muted))
    stages.header:SetHeight(sizes.tableHeader)
    self.stagesPanel = stages
    self.stageRows = {}
    for index = 1, 8 do
        local row = Theme.tableRow(stages.body, function()
            local stage = self.stageItems and self.stageItems[index]
            if stage then
                self.stageID = stage.id
                self:open("stage")
            end
        end)
        row:SetHeight(STAGE_ROW)
        row:SetPoint("TOPLEFT", -sizes.panelPadding + 1, sizes.panelPadding - (index - 1) * STAGE_ROW)
        row:SetPoint("TOPRIGHT", sizes.panelPadding - 1, sizes.panelPadding - (index - 1) * STAGE_ROW)
        row.badge = CreateFrame("Frame", nil, row)
        row.badge:SetSize(28, 28)
        row.badge:SetPoint("LEFT", 12, 0)
        Theme.roundLine(row.badge, colors.frame)
        row.number = Theme.text(row.badge, "body", colors.goldTitle)
        row.number:SetPoint("CENTER")
        row.name = Theme.text(row, "body", colors.text)
        row.name:SetPoint("TOPLEFT", 50, -6)
        row.name:SetWordWrap(false)
        row.meta = Theme.text(row, "meta", colors.muted)
        row.meta:SetPoint("TOPLEFT", 50, -23)
        row.meta:SetWordWrap(false)
        row.chip = Theme.chip(row, "green", "")
        row.chip:SetPoint("RIGHT", -12, 0)
        row.name:SetPoint("RIGHT", row.chip, "LEFT", -8, 0)
        row.meta:SetPoint("RIGHT", row.chip, "LEFT", -8, 0)
        self.stageRows[index] = row
    end
    self.stagesEmpty = PageParts.notice(stages.body, "calendar")
    self.linkButton = Theme.actionButton(stages.body, "secondary", L.tournamentLink, 112, function()
        self:open("sources")
    end, 28)
    self.linkButton:SetPoint("BOTTOMLEFT")
    self.linkButton:SetWidth(math.ceil(Theme.textWidth(self.linkButton.label, 7)) + 24)
    self.manualButton = Theme.actionButton(stages.body, "secondary", L.tournamentManual, 118, function()
        self:addEditor("newStage")
    end, 28)
    self.manualButton:SetWidth(math.ceil(Theme.textWidth(self.manualButton.label, 7)) + 24)
    self.stagePages = self:pagesOf(stages.body, "stagePage")
end

function View:buildStandings(frame)
    local standings = Theme.panel(frame, L.tournamentStandings)
    self.standingsPanel = standings
    local header = Theme.tableHeader(standings.body)
    header:SetPoint("TOPLEFT", -sizes.panelPadding + 1, sizes.panelPadding)
    header:SetPoint("TOPRIGHT", sizes.panelPadding - 1, sizes.panelPadding)
    self.tableHeader = header
    local function cell(parent, style, color, justify)
        local text = Theme.text(parent, style, color)
        text:SetJustifyH(justify or "LEFT")
        text:SetWordWrap(false)
        return text
    end
    header.rank = cell(header, "label", colors.muted, "CENTER")
    header.name = cell(header, "label", colors.muted)
    header.total = cell(header, "label", colors.muted, "RIGHT")
    header.prize = cell(header, "label", colors.muted, "RIGHT")
    header.rank:SetText("#")
    header.name:SetText(L.tournamentMemberColumn)
    header.total:SetText(L.tournamentTotalColumn)
    header.prize:SetText(L.scaglie)
    header.stages = {}
    for column = 1, 6 do
        header.stages[column] = cell(header, "label", colors.muted, "CENTER")
    end
    self.standingRows = {}
    for index = 1, 12 do
        local row = Theme.tableRow(standings.body, function()
            local score = self.standingItems and self.standingItems[index]
            if score then
                self.memberID = score.guid
                self:open("member")
            end
        end)
        row.rank = cell(row, "body", colors.text, "CENTER")
        row.name = cell(row, "body", colors.text)
        row.total = cell(row, "body", totalColor, "RIGHT")
        row.prize = cell(row, "body", colors.muted, "RIGHT")
        row.stages = {}
        for column = 1, 6 do
            row.stages[column] = cell(row, "body", colors.secondary, "CENTER")
        end
        self.standingRows[index] = row
    end
    self.standingsEmpty = PageParts.notice(standings.body, "tournaments", 18)
    self.standingPages = self:pagesOf(standings.body, "standingPage")
end

--- The chips of the banner: the period, the stages confirmed and the state.
function View:drawBoardChips(header, at, all, complete)
    local confirmed = 0
    for _, stage in ipairs(all) do
        confirmed = confirmed + (stage.confirmed and 1 or 0)
    end
    local status = not complete and L.tournamentSyncing
        or (
            header.closed and L.tournamentClosed
            or (at < header.first and L.tournamentScheduled or L.tournamentProvisional)
        )
    Theme.setChip(self.chips[1], "gold", period(header))
    Theme.setChip(
        self.chips[2],
        "green",
        (confirmed == 1 and L.tournamentStagesDoneOne or L.tournamentStagesDone):format(confirmed, #all)
    )
    Theme.setChip(self.chips[3], header.closed and "gold" or complete and "grey" or "sky", status)
    for _, chip in ipairs(self.chips) do
        chip:Show()
    end
end

--- Places the buttons that add a stage and the page controls under `total`
--- stages. Returns how many stages have room and the height of the foot.
function View:placeStagesFoot(total, canEdit, width, height)
    local inner = width - 2 * sizes.panelPadding
    -- The two ways to add a stage share a line when it is wide enough.
    local stacked = self.linkButton:GetWidth() + self.manualButton:GetWidth() + 6 > inner
    self.manualButton:ClearAllPoints()
    if stacked then
        self.manualButton:SetPoint("BOTTOMLEFT", self.linkButton, "TOPLEFT", 0, 6)
    else
        self.manualButton:SetPoint("LEFT", self.linkButton, "RIGHT", 6, 0)
    end
    self.linkButton:SetShown(canEdit == true)
    self.manualButton:SetShown(canEdit == true)
    local footer = canEdit and (stacked and 74 or 40) or 12
    local function slots()
        local room = height - sizes.tableHeader - footer
        return math.max(1, math.min(#self.stageRows, math.floor(room / STAGE_ROW)))
    end
    if total > slots() then
        -- The page controls end the line of the buttons, or stand over them.
        local used = canEdit and self.linkButton:GetWidth() or 0
        if canEdit and not stacked then
            used = used + 6 + self.manualButton:GetWidth()
        end
        local over = canEdit and used + 8 + PAGES_WIDTH > inner
        self.stagePages.next:SetPoint("BOTTOMRIGHT", 0, over and footer - 6 or canEdit and 2 or 0)
        footer = over and footer + 30 or math.max(footer, PAGES_LINE)
    end
    return slots(), footer
end

--- The panel of the stages: `narrow` rows have the state under the name.
function View:drawStages(all, canEdit, narrow, width, height)
    self.stagesPanel.count:SetText(#all > 0 and tostring(#all) or "")
    local size, footer = self:placeStagesFoot(#all, canEdit, width, height)
    local page, before = self.stagePages:set(self.stagePage, #all, size)
    self.stagePage, self.stageItems = page, {}
    for index, control in ipairs(self.stageRows) do
        local stage = index <= size and all[before + index] or nil
        self.stageItems[index] = stage
        control:SetShown(stage ~= nil)
        if stage then
            -- A stage outside the period has no number in the series.
            Theme.setText(control.number, stage.void == "outside" and "–" or tostring(before + index))
            local style, caption = stageState(stage)
            Theme.setChip(control.chip, style, caption)
            control.chip:SetShown(not narrow)
            for _, text in ipairs({ control.name, control.meta }) do
                if narrow then
                    text:SetPoint("RIGHT", -8, 0)
                else
                    text:SetPoint("RIGHT", control.chip, "LEFT", -8, 0)
                end
            end
            Theme.fitText(control.name, Widget.display(stage.title), "body")
            Theme.fitText(control.meta, narrow and caption or stageMeta(stage), "meta")
            control.name:SetTextColor(unpack(stage.void and colors.muted or colors.text))
            Theme.stripeRow(control, index)
        end
    end
    self.stagesEmpty:SetPoint("BOTTOMRIGHT", -16, footer - 12)
    self.stagesEmpty:say(#all == 0 and L.tournamentNoStages or nil)
end

--- What the standings show of the stages of the chosen days: the points of
--- each member, the last stages that fit as columns and the Scaglie.
function View:standingsPlan(record, stages, complete, narrow, width)
    local header = record.header
    -- What was decided by hand is of the whole tournament, not of some days.
    local whole = self.first == header.first and self.finish == header.finish
    local points = whole and self.service:standings(record, stages)
        or Model.board(stages, function(stage)
            return (self.service:awarded(record, stage))
        end)
    local closed = header.closed and complete and whole
    -- A narrow table keeps the names and leaves the prizes to the band.
    local prizes = not narrow and header.prizes or nil
    local right = 12 + (prizes and PRIZE_COLUMN or 0)
    local columns =
        math.max(0, math.min(#self.tableHeader.stages, #stages, math.floor((width - 220 - right) / 56)))
    return {
        points = points,
        closed = closed,
        narrow = narrow,
        prizes = prizes,
        awards = closed and prizes and addon.Scaglie.raceAwards(self.core, "t:" .. Model.key(header)) or nil,
        right = right,
        columns = columns,
        stages = stages,
        firstColumn = #stages - columns,
    }
end

-- The cells of a row of the standings, or of the line with their names.
local function placeCells(row, plan)
    local narrow, right, columns = plan.narrow, plan.right, plan.columns
    row.rank:ClearAllPoints()
    row.rank:SetPoint("LEFT", narrow and 4 or 12, 0)
    row.rank:SetWidth(narrow and 24 or 28)
    row.total:ClearAllPoints()
    row.total:SetPoint("RIGHT", -right, 0)
    row.total:SetWidth(narrow and 50 or 60)
    for column, cell in ipairs(row.stages) do
        cell:SetShown(column <= columns)
        cell:ClearAllPoints()
        cell:SetPoint("RIGHT", -right - 70 - (columns - column) * 56, 0)
        cell:SetWidth(46)
    end
    row.name:ClearAllPoints()
    row.name:SetPoint("LEFT", narrow and 32 or 50, 0)
    row.name:SetPoint("RIGHT", -right - (narrow and 54 or 74) - columns * 56, 0)
    row.prize:SetShown(plan.prizes ~= nil)
    row.prize:ClearAllPoints()
    row.prize:SetPoint("RIGHT", -12, 0)
    row.prize:SetWidth(PRIZE_COLUMN - 8)
end

--- The names of the columns and, beside the title, how the points are given.
function View:drawStandingsHead(header, plan, width)
    placeCells(self.tableHeader, plan)
    for column = 1, plan.columns do
        local caption = L.tournamentStageColumn:format(plan.firstColumn + column)
        if plan.stages[plan.firstColumn + column].double then
            caption = caption .. L.tournamentDoubleMark
        end
        Theme.setText(self.tableHeader.stages[column], caption)
    end
    local count = self.standingsPanel.count
    count:SetText(
        plan.closed and L.tournamentClosed
            or header.placement and L.tournamentAwards:format(table.concat(Model.awards, ", "))
            or ""
    )
    -- The points by place leave a narrow panel to its title.
    local titleWidth = Theme.textWidth(self.standingsPanel.title, 7)
    count:SetShown(titleWidth + Theme.textWidth(count, 6) + 40 < width)
end

--- One member of the standings: place, name, points of the stages, total and
--- Scaglie.
function View:drawStanding(control, score, plan)
    Theme.selectRow(control, score.guid == self.core.character)
    Theme.setText(control.rank, tostring(score.rank))
    control.rank:SetTextColor(unpack(rankColors[score.rank] or colors.muted))
    local name = self:member(score.guid)
    if plan.closed and score.rank == 1 then
        name = name .. L.competitionWinner
    end
    Theme.fitText(control.name, name, "body")
    control.name:SetTextColor(unpack(self:memberColor(score.guid)))
    for column = 1, plan.columns do
        local stage = plan.stages[plan.firstColumn + column]
        local value = stage and score.stages[stage.id]
        Theme.setText(control.stages[column], value and addon.ScaglieUI.signed(value) or "–")
    end
    Theme.setText(control.total, addon.ScaglieUI.signed(score.total))
    -- The Scaglie of the current place; once closed, the credited ones (ties
    -- broken by the Scaglie held before the tournament).
    local amount = score.total > 0 and addon.Scaglie.amount(plan.prizes, score.rank) or 0
    if plan.awards then
        amount = plan.awards[score.guid] and plan.awards[score.guid].amount or 0
    end
    Theme.setText(control.prize, amount > 0 and ("+" .. Scaglie.amount(amount)) or "0")
    control.prize:SetTextColor(
        unpack(amount <= 0 and colors.muted or plan.closed and colors.successText or colors.goldBright)
    )
end

--- The rows of the standings, as many as the panel holds.
function View:drawBoardStandings(plan, height)
    local points = plan.points
    local room = height - sizes.panelHeader - sizes.tableHeader
    if #points > math.min(#self.standingRows, math.floor(room / sizes.row)) then
        room = room - PAGES_LINE
    end
    local size = math.max(1, math.min(#self.standingRows, math.floor(room / sizes.row)))
    local page, before = self.standingPages:set(self.standingPage, #points, size)
    self.standingPage, self.standingItems = page, {}
    for index, control in ipairs(self.standingRows) do
        local score = index <= size and points[before + index] or nil
        self.standingItems[index] = score
        control:SetShown(score ~= nil)
        if score then
            local y = sizes.panelPadding - sizes.tableHeader - (index - 1) * sizes.row
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", -sizes.panelPadding + 1, y)
            control:SetPoint("TOPRIGHT", sizes.panelPadding - 1, y)
            placeCells(control, plan)
            Theme.stripeRow(control, index)
            self:drawStanding(control, score, plan)
        end
    end
    self.standingsEmpty:say(#points == 0 and L.competitionNoScores or nil)
end

--- Draws the board in the room that placeBand has left. Returns what the band
--- says of the tournament.
function View:refreshBoard(record, at, canEdit, room)
    local header = record.header
    Theme.setTrail(self.backButton, L.tournaments)
    -- A tournament without stages has nothing to conclude.
    if canEdit and next(header.stages) and at >= header.first then
        self.primaryAction = function()
            self:open("close")
        end
        showAction(self.primary, L.tournamentClose, self.primaryAction)
        Theme.styleButton(self.primary, "secondary")
    end
    -- The row of actions first: the panels start under it.
    local top = room.top - self:layoutActions(room)
    local all, complete = self.service:stages(record, header.first, header.finish)
    self:drawBoardChips(header, at, all, complete)
    local narrow = room.width < 560
    local stagesWidth = narrow and 184 or math.max(240, math.min(340, math.floor(room.width * 0.42)))
    local standingsWidth = room.width - stagesWidth - sizes.gap
    local panelHeight = room.height + top - 22
    self.stagesPanel:ClearAllPoints()
    self.stagesPanel:SetPoint("TOPLEFT", 0, top)
    self.stagesPanel:SetSize(stagesWidth, panelHeight)
    self.standingsPanel:ClearAllPoints()
    self.standingsPanel:SetPoint("TOPLEFT", stagesWidth + sizes.gap, top)
    self.standingsPanel:SetPoint("BOTTOMRIGHT", 0, 22)
    self:drawStages(all, canEdit, narrow, stagesWidth, panelHeight)
    local stages = self.service:stages(record, self.first, self.finish)
    local plan = self:standingsPlan(record, stages, complete, narrow, standingsWidth - 2)
    self:drawStandingsHead(header, plan, standingsWidth)
    self:drawBoardStandings(plan, panelHeight)
    return { title = Widget.display(header.title), summary = Scaglie.prizeLine(header.prizes) }
end
