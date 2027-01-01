local _, addon = ...
-- Tornei: the screens that are one list: the tournaments, the races that can
-- become a stage, one stage with its members and one member with the stages.
local L, Widget, Model = addon.L, addon.Widgets, addon.TournamentModel
local Theme, PageParts, Scaglie = addon.Theme, addon.PageParts, addon.ScaglieUI
local sizes = Theme.sizes
local View = addon.TournamentView
local ui = View.ui
local period, stageState, stageMeta, showAction = ui.period, ui.stageState, ui.stageMeta, ui.showAction

local LIST_ROW = 44

function View:buildList(frame)
    local list = Theme.panel(frame, "")
    self.listPanel = list
    -- A stage lists its members, a member the stages.
    self.rows = {}
    for i = 1, 12 do
        local row = PageParts.standing(list.body)
        local top = sizes.panelPadding - (i - 1) * LIST_ROW
        row:SetPoint("TOPLEFT", -sizes.panelPadding + 1, top)
        row:SetPoint("TOPRIGHT", sizes.panelPadding - 1, top)
        self.rows[i] = row
    end
    -- Tournaments and races are rows over their picture.
    self.cards = {}
    for i = 1, 8 do
        local card = PageParts.pictureRow(list.body, self.core, function()
            local item = self.items[i]
            if item and item.action then
                item.action()
            end
        end)
        card:SetPoint("TOPLEFT", 0, -(i - 1) * (PageParts.rowHeight + 8))
        card:SetPoint("TOPRIGHT", 0, -(i - 1) * (PageParts.rowHeight + 8))
        card:Hide()
        self.cards[i] = card
    end
    self.listEmpty = PageParts.notice(list.body, "tournaments")
    self.listPages = self:pagesOf(list.body, "page")
end

--- Fills the list with picture rows (`card`, `action`) or standings rows
--- (`score`), as many as the page holds.
function View:showRows(rows, top, height, pictured)
    local controls = pictured and self.cards or self.rows
    local rowHeight = pictured and PageParts.rowHeight + 8 or LIST_ROW
    local room = height + math.min(top, 0) - 22 - sizes.panelHeader - (pictured and 24 or 12)
    local size = math.floor((room + (pictured and 8 or 0)) / rowHeight)
    if #rows > size then
        -- The page controls take the foot of the list.
        size = math.floor((room - 34) / rowHeight)
    end
    size = math.max(1, math.min(#controls, size))
    local page, before = self.listPages:set(self.page, #rows, size)
    self.page, self.items = page, {}
    self.listPanel:ClearAllPoints()
    self.listPanel:SetPoint("TOPLEFT", 0, top)
    self.listPanel:SetPoint("BOTTOMRIGHT", 0, 22)
    self.listPanel.count:SetText(#rows > 0 and tostring(#rows) or "")
    for _, control in ipairs(pictured and self.rows or self.cards) do
        control:Hide()
    end
    local width = self:size()
    for index, control in ipairs(controls) do
        local row = index <= size and rows[before + index] or nil
        self.items[index] = row
        control:SetShown(row ~= nil)
        if row and pictured then
            control:set(row.card)
        elseif row then
            control:set(row.score, width - 2)
        end
    end
end

-- The screens. Each one gives the rows, the title of the band with the line
-- beside it and, for a stage, the chip of its state; it writes by itself the
-- way back, the title of the list and what an empty list says.

--- The tournaments. Nothing when it opened one instead: the first visit goes to
--- the one that is running, and the list stays one "Indietro" away.
function View:listTournaments(at)
    if self.needsDiscovery and self.service:discover(self.core.platform:time()) then
        self.needsDiscovery = nil
    end
    local list, running = self.service:list(), {}
    for _, row in ipairs(list) do
        if not row.header.closed and row.header.first <= at and at < row.header.finish then
            running[#running + 1] = row
        end
    end
    local seen = self.listSeen
    self.listSeen = true
    if #running == 1 and not seen then
        self:select(running[1])
        return
    end
    local rows = {}
    for index, row in ipairs(list) do
        local header = row.header
        local state = header.closed and { "gold", L.tournamentClosed }
            or at < header.first and { "sky", L.tournamentScheduled }
            or at < header.finish and { "green", L.competitionStateLive }
            or { "grey", L.tournamentProvisional }
        rows[index] = {
            action = function()
                self:select(row)
            end,
            card = {
                file = addon.Art.picture("EventTrophy"),
                title = Widget.display(header.title),
                meta = period(header),
                extra = Scaglie.prizeLine(header.prizes),
                chips = { state },
            },
        }
    end
    Theme.setText(self.listPanel.title, L.tournaments)
    self.listEmpty:say(#rows == 0 and L.tournamentEmpty or nil, L.tournamentEmptyHint)
    return { rows = rows }
end

--- The races that can become a stage of the tournament.
function View:listSources(record)
    local rows = {}
    for index, row in ipairs(self.service:sources(record)) do
        rows[index] = {
            action = function()
                local status = self.service:addStage(record, nil, nil, row.key)
                self:open("board", status)
            end,
            card = {
                file = addon.Art.competitionPicture(row.kind),
                title = Widget.display(row.title),
                meta = addon.CalendarWords.shortMoment(row.start, self.core.platform:serverTime()),
                chips = L.competitionKinds[row.kind] and { { "grey", L.competitionKinds[row.kind] } } or nil,
            },
        }
    end
    local title = Widget.display(record.header.title)
    Theme.setTrail(self.backButton, title)
    Theme.setText(self.listPanel.title, L.competitions)
    self.listEmpty:say(#rows == 0 and L.tournamentNoSources or nil)
    return { rows = rows, title = L.tournamentLink, summary = title }
end

--- What the organizer can do on the open stage. The points of a race that is
--- linked come from it; only a stage by hand is confirmed and has its own.
function View:offerStageActions(record, stage)
    self.tertiaryAction = function()
        self:open("remove")
    end
    showAction(self.tertiary, L.tournamentRemove, self.tertiaryAction)
    if record.header.placement then
        self.weightAction = function()
            self:open("stage", self.service:setDouble(record, stage.id, not stage.double))
        end
        local caption = stage.double and L.tournamentCountNormal or L.tournamentCountDouble
        showAction(self.weight, caption, self.weightAction)
    end
    if stage.source then
        return
    end
    self.secondaryAction = function()
        self:open("stage", self.service:confirm(record, stage.id))
    end
    showAction(
        self.secondary,
        stage.confirmed and L.tournamentReopen or L.tournamentConfirmStage,
        self.secondaryAction
    )
    if not stage.confirmed then
        self.primaryAction = function()
            self:need("editor")
            self.batchInput:SetText("")
            self:open("points")
            Theme.focus(self.batchInput)
        end
        showAction(self.primary, L.tournamentEnterPoints, self.primaryAction)
        Theme.styleButton(self.primary, "primary")
    end
end

--- The members of the open stage with their points in it; with points by place,
--- the points of the tournament beside those of the race.
function View:listStage(record, canEdit)
    local stage = self.service:view(record, record.stages[self.stageID])
    if canEdit then
        self:offerStageActions(record, stage)
    end
    local scores = Model.board({ stage }, function(row)
        return self.service:points(row)
    end)
    local awarded, places = self.service:awarded(record, stage)
    if places then
        -- A team's members share its place, whatever each one scored.
        table.sort(scores, function(a, b)
            local first, second = places[a.guid] or math.huge, places[b.guid] or math.huge
            if first ~= second then
                return first < second
            end
            return a.total > b.total or (a.total == b.total and a.guid < b.guid)
        end)
    end
    local best = 0
    for _, score in ipairs(scores) do
        best = math.max(best, score.total)
    end
    local rows = {}
    for index, score in ipairs(scores) do
        local rank, meta, points = score.rank, nil, addon.ScaglieUI.points(score.total)
        if places then
            rank = places[score.guid]
            meta = score.total == 1 and L.tournamentRacePointsOne
                or L.tournamentRacePoints:format(addon.grouped(score.total))
            points = ("+%d"):format(awarded[score.guid] or 0)
        end
        rows[index] = {
            score = {
                rank = rank,
                name = self:member(score.guid),
                color = self:memberColor(score.guid),
                member = self.core.roster.members[score.guid] or {},
                meta = meta,
                points = points,
                share = best > 0 and score.total / best or 0,
                own = score.guid == self.core.character,
            },
        }
    end
    Theme.setTrail(self.backButton, Widget.display(record.header.title))
    Theme.setText(self.listPanel.title, L.tournamentStandings)
    self.listEmpty:say(#rows == 0 and L.competitionNoScores or nil)
    return {
        rows = rows,
        title = Widget.display(stage.title),
        summary = stageMeta(stage),
        chip = { stageState(stage) },
    }
end

--- The stages of the open member in the chosen days, with the points of each.
function View:listMember(record)
    local stages = self.service:stages(record, self.first, self.finish)
    local _, byMember = self.service:standings(record, stages)
    local member = byMember[self.memberID]
    local best = 0
    for _, score in pairs(member and member.stages or {}) do
        best = math.max(best, score)
    end
    local rows = {}
    for index, stage in ipairs(stages) do
        local score = member and member.stages[stage.id]
        if score then
            rows[#rows + 1] = {
                score = {
                    rank = index,
                    plain = true,
                    name = Widget.display(stage.title),
                    meta = stageMeta(stage),
                    letters = 30,
                    points = addon.ScaglieUI.points(score),
                    share = best > 0 and score / best or 0,
                },
            }
        end
    end
    if member and member.adjusted then
        rows[#rows + 1] = {
            score = {
                plain = true,
                name = L.adjustGivenRow,
                points = ("%+d"):format(member.adjusted),
                share = 0,
            },
        }
    end
    Theme.setTrail(self.backButton, L.tournaments)
    Theme.setText(self.listPanel.title, L.tournamentStages)
    self.listEmpty:say(#rows == 0 and L.competitionNoScores or nil)
    return {
        rows = rows,
        title = self:member(self.memberID),
        summary = not member and L.competitionNoScores
            or member.total == 1 and L.tournamentPointsOne
            or L.tournamentPoints:format(addon.grouped(member.total)),
    }
end
