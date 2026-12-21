local _, addon = ...
local L, Widget, Date, Model = addon.L, addon.Widgets, addon.CalendarDate, addon.TournamentModel
local View = {}
View.__index = View
addon.TournamentView = View

local function panel(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    return frame
end

local function label(parent, text, x, y, color)
    local control = addon.Theme.label(parent, "GameFontHighlight", color)
    control:SetPoint("TOPLEFT", x, y)
    control:SetPoint("TOPRIGHT", 0, y)
    control:SetText(text)
    return control
end

local function button(parent, text, width, x, y, onClick)
    local control = Widget.button(parent, text, width, onClick)
    control:SetPoint("TOPLEFT", x, y)
    return control
end

local function field(parent, text, width, x, y, limit)
    local caption = label(parent, text, x, y)
    local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    input:SetPoint("TOPLEFT", x + 5, y - 18)
    if width then
        input:SetSize(width - 5, 23)
    else
        input:SetHeight(23)
        input:SetPoint("TOPRIGHT", -4, y - 18)
    end
    input:SetAutoFocus(false)
    input:SetMaxLetters(limit)
    input:SetScript("OnEnterPressed", input.ClearFocus)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    input.caption = caption
    return input
end

local function showDay(at)
    return Date.formatRome(at):sub(1, 10)
end

local function pageText(index, pages)
    return pages > 1 and ("%d / %d"):format(index, pages) or ""
end

function View.new(core, parent, heading)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    pane:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -21, 11)
    local self = setmetatable({ core = core, pane = pane }, View)
    self.dates = addon.DatePicker.new(pane, core.platform)
    self.content = panel(pane)
    self.editor = panel(pane)
    self.status = label(pane, "", 0, -306, addon.Theme.colors.gold)
    self:buildContent()
    self:buildEditor()
    return self
end

function View:open(screen, message)
    self.dates:close()
    self.screen, self.message, self.page = screen, message, 1
    self.lastDraw = nil
    if screen == "list" then
        self.needsDiscovery = true
    end
    self:refresh()
end

function View:back()
    local routes = {
        create = "list",
        board = "list",
        stages = "board",
        member = "board",
        close = "board",
        newStage = "stages",
        sources = "stages",
        stage = "stages",
        points = "stage",
        remove = "stage",
    }
    self:open(routes[self.screen])
end

function View:record()
    return self.key and self.service:get(self.key)
end

function View:select(record)
    self.key = Model.key(record.header)
    self.first, self.finish = record.header.first, record.header.finish
    self.filterFirst:set(self.first)
    self.filterFinish:set(self.finish - 1)
    self:open("board")
end

function View:applyDates(clear)
    local record = self:record()
    if not record then
        self:open("list")
        return
    end
    local header = record.header
    local first = clear and header.first or self.filterFirst:value()
    local finish = clear and header.finish or self.filterFinish:value(true)
    if not first or not finish or first >= finish or first < header.first or finish > header.finish then
        self:open("board", "tournamentInvalidFilter")
        return
    end
    self.first, self.finish = first, finish
    self.filterFirst:set(first)
    self.filterFinish:set(finish - 1)
    self:open("board")
end

function View:member(guid)
    local member = self.core.roster.members[guid]
    return Widget.display(member and member.target or guid)
end

function View:buildContent()
    local frame = self.content
    self.backButton = button(frame, L.calendarBack, 82, 0, 0, function()
        self:back()
    end)
    self.new = button(frame, L.tournamentNew, 146, 0, 0, function()
        self:addEditor("create")
    end)
    self.primary = button(frame, "", 146, 90, 0, function()
        self.primaryAction()
    end)
    self.secondary = button(frame, "", 120, 242, 0, function()
        self.secondaryAction()
    end)
    self.tertiary = button(frame, "", 98, 367, 0, function()
        self.tertiaryAction()
    end)
    self.title = label(frame, "", 0, -37, addon.Theme.colors.gold)
    self.summary = label(frame, "", 0, -58, addon.Theme.colors.muted)
    self.filters = panel(frame)
    label(self.filters, L.tournamentFrom, 0, -82)
    label(self.filters, L.tournamentThrough, 145, -82)
    self.filterFirst = self.dates:field(self.filters, 0, -100)
    self.filterFinish = self.dates:field(self.filters, 145, -100)
    button(self.filters, L.tournamentFilter, 75, 287, -100, function()
        self:applyDates(false)
    end)
    button(self.filters, L.tournamentAllDates, 98, 367, -100, function()
        self:applyDates(true)
    end)
    self.rows = {}
    for i = 1, 6 do
        self.rows[i] = button(frame, "", 465, 0, -124 - (i - 1) * 25, function()
            local row = self.items[i]
            if row and row.action then
                row.action()
            end
        end)
    end
    self.previous = button(frame, L.membersPrevious, 90, 0, -276, function()
        self.page = self.page - 1
        self.lastDraw = nil
        self:refresh()
    end)
    self.next = button(frame, L.membersNext, 90, 172, -276, function()
        self.page = self.page + 1
        self.lastDraw = nil
        self:refresh()
    end)
    self.pageNumber = label(frame, "", 107, -281)
end

function View:buildEditor()
    local frame = self.editor
    button(frame, L.calendarBack, 82, 0, 0, function()
        self:back()
    end)
    self.editorTitle = label(frame, "", 0, -39, addon.Theme.colors.gold)
    self.form = panel(frame)
    self.titleInput = field(self.form, L.calendarTitle, nil, 0, -65, 60)
    self.startCaption = label(self.form, L.tournamentFrom, 0, -117)
    self.startInput = self.dates:field(self.form, 0, -135)
    self.endFields = panel(self.form)
    label(self.endFields, L.tournamentThrough, 181, -117)
    self.finishInput = self.dates:field(self.endFields, 181, -135)
    self.batch = panel(frame)
    label(self.batch, L.tournamentBatchHelp, 0, -66)
    local scroll = CreateFrame("ScrollFrame", nil, self.batch, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 5, -103)
    scroll:SetPoint("TOPRIGHT", -27, -103)
    scroll:SetHeight(137)
    local input = CreateFrame("EditBox", nil, scroll)
    input:SetWidth(405)
    input:SetMultiLine(true)
    input:SetAutoFocus(false)
    input:SetFontObject("ChatFontNormal")
    input:SetMaxLetters(6400)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    scroll:SetScrollChild(input)
    scroll:SetScript("OnSizeChanged", function(_, width)
        if width > 0 then
            input:SetWidth(width)
        end
    end)
    self.batchInput = input
    self.warning = label(frame, "", 0, -75)
    self.submit = button(frame, "", 167, 0, -257, function()
        self:save()
    end)
end

function View:addEditor(screen)
    local now = self.core.platform:serverTime()
    self.titleInput:SetText("")
    if not now then
        return
    end
    self.startInput:set(now)
    self.finishInput:set(now)
    self:open(screen)
end

function View:scoreInput()
    local scores = {}
    local roster = self.core.roster
    for line in (self.batchInput:GetText() or ""):gmatch("[^\r\n]+") do
        if addon.trim(line) ~= "" then
            local name, value = line:match("^%s*([^=]+)%s*=%s*(%S+)%s*$")
            local member = name and addon.RosterReader.resolve(roster, addon.trim(name))
            local points = value and tonumber(value:match("^[+-]?%d+$") or "")
            if not member or scores[member.guid] ~= nil or (not points and value ~= "-") then
                return nil
            end
            scores[member.guid] = points or false
        end
    end
    return next(scores) and scores or nil
end

function View:save()
    local screen, record = self.screen, self:record()
    local status, key
    if screen == "create" then
        status, key = self.service:create(
            addon.trim(self.titleInput:GetText()),
            self.startInput:value(),
            self.finishInput:value(true)
        )
        if key then
            self:select(self.service:get(key))
            return
        end
    elseif screen == "newStage" then
        status, key =
            self.service:addStage(record, addon.trim(self.titleInput:GetText()), self.startInput:value())
        if key then
            self.stageID = key
            self:open("stage")
            return
        end
    elseif screen == "points" then
        local scores = self:scoreInput()
        status = scores and self.service:setScores(record, self.stageID, scores) or "tournamentInvalidScore"
        if status == "tournamentSaved" then
            self.batchInput:SetText("")
            self:open("stage", status)
            return
        end
    elseif screen == "remove" then
        status = self.service:removeStage(record, self.stageID)
        if status == "tournamentSaved" then
            self:open("stages", status)
            return
        end
    elseif screen == "close" then
        status = self.service:close(record)
        if status == "tournamentClosed" then
            self:open("board", status)
            return
        end
    end
    self:open(screen, status)
end

local function item(rows, text, action)
    rows[#rows + 1] = { text = text, action = action }
end

function View:showRows(rows)
    local size = #self.rows
    local pages = math.max(1, math.ceil(#rows / size))
    self.page = math.max(1, math.min(self.page, pages))
    self.previous:SetShown(pages > 1)
    self.next:SetShown(pages > 1)
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    addon.Theme.setText(self.pageNumber, pageText(self.page, pages))
    self.items = {}
    local top = self.screen == "list" and -42 or -124
    for index, control in ipairs(self.rows) do
        if self.rowTop ~= top then
            Widget.span(control, self.content, 0, top - (index - 1) * 25, 4)
        end
        local row = rows[(self.page - 1) * size + index]
        self.items[index] = row
        control:SetShown(row ~= nil)
        if row then
            addon.Theme.setText(control, row.text)
            control:SetEnabled(row.action ~= nil)
            control.label:SetTextColor(unpack(addon.Theme.colors.text))
        end
    end
    self.rowTop = top
end

local function showAction(control, text, action)
    control:SetShown(action ~= nil)
    if text then
        addon.Theme.setText(control, text)
    end
end

local editorTitles = {
    create = "tournamentNew",
    newStage = "tournamentManual",
    points = "tournamentEnterPoints",
    remove = "tournamentRemoveStage",
    close = "tournamentClose",
}

function View:refreshEditor()
    local screen = self.screen
    local isForm = screen == "create" or screen == "newStage"
    self.form:SetShown(isForm)
    self.endFields:SetShown(screen == "create")
    self.batch:SetShown(screen == "points")
    self.warning:SetShown(screen == "remove" or screen == "close")
    addon.Theme.setText(self.editorTitle, L[editorTitles[screen]])
    addon.Theme.setText(
        self.submit,
        (screen == "remove" or screen == "close") and L.tournamentConfirm or L.tournamentSave
    )
    addon.Theme.setText(self.warning, screen == "remove" and L.tournamentRemoveHelp or L.tournamentCloseHelp)
    if isForm then
        addon.Theme.setText(
            self.startCaption,
            screen == "newStage" and L.tournamentStageDate or L.tournamentFrom
        )
    end
end

local function statusFor(stage)
    if stage.confirmed then
        return L.tournamentConfirmed
    elseif stage.void == "cancelled" then
        return L.tournamentStageCancelled
    elseif stage.void == "outside" then
        return L.tournamentStageOutside
    elseif stage.hidden then
        return L.tournamentHiddenAwaiting
    end
    return stage.source and L.tournamentAwaiting or L.tournamentProvisional
end

function View:showStage(record, stage, rows, canEdit)
    stage = self.service:view(record, stage)
    if canEdit then
        self.tertiaryAction = function()
            self:open("remove")
        end
        showAction(self.tertiary, L.tournamentRemove, self.tertiaryAction)
        if not stage.source then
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
                    self.batchInput:SetText("")
                    self:open("points")
                    self.batchInput:SetFocus()
                end
                showAction(self.primary, L.tournamentEnterPoints, self.primaryAction)
            end
        end
    end
    local scores = Model.board({ stage }, function(row)
        return self.service:points(row)
    end)
    for _, score in ipairs(scores) do
        item(rows, L.tournamentStagePoints:format(self:member(score.guid), score.total))
    end
    return Widget.display(stage.title), showDay(stage.start) .. " · " .. statusFor(stage)
end

function View:showRankings(record, rows, at)
    local header = record.header
    local stages, complete = self.service:stages(record, self.first, self.finish)
    local points, byMember = Model.board(stages, function(stage)
        return self.service:points(stage)
    end)
    local closed = header.closed and complete and self.first == header.first and self.finish == header.finish
    if self.screen == "board" then
        for _, score in ipairs(points) do
            local winner = closed and score.rank == 1 and L.competitionWinner or ""
            item(
                rows,
                L.tournamentResultRow:format(score.rank, self:member(score.guid), score.total, winner),
                function()
                    self.memberID = score.guid
                    self:open("member")
                end
            )
        end
    else
        local member = byMember[self.memberID]
        for _, stage in ipairs(stages) do
            local score = member and member.stages[stage.id]
            if score then
                item(rows, L.tournamentStagePoints:format(Widget.display(stage.title), score))
            end
        end
        return self:member(self.memberID),
            member and L.tournamentPoints:format(member.total) or L.competitionNoScores
    end
    local status = not complete and L.tournamentSyncing
        or (
            header.closed and L.tournamentClosed
            or (at < header.first and L.tournamentScheduled or L.tournamentProvisional)
        )
    if #points == 0 then
        status = status .. " · " .. L.competitionNoScores
    end
    return Widget.display(header.title),
        L.tournamentRange:format(showDay(header.first), showDay(header.finish - 1), status)
end

function View:refreshContent(record, at)
    local screen, rows = self.screen, {}
    local canEdit = self.service:canEdit(record)
    local title, summary = "", ""
    self.backButton:SetShown(screen ~= "list")
    self.new:SetShown(screen == "list" and self.core.competitions:canCreate(true) == true)
    self.primary:Hide()
    self.secondary:Hide()
    self.tertiary:Hide()
    self.filters:SetShown(screen == "board")
    if screen == "list" then
        if self.needsDiscovery and self.service:discover(self.core.platform:time()) then
            self.needsDiscovery = nil
        end
        for _, row in ipairs(self.service:list()) do
            local header = row.header
            item(
                rows,
                L.tournamentRange:format(
                    showDay(header.first),
                    showDay(header.finish - 1),
                    Widget.display(header.title)
                ),
                function()
                    self:select(row)
                end
            )
        end
        summary = #rows == 0 and L.tournamentEmpty or ""
    elseif screen == "board" or screen == "member" then
        title, summary = self:showRankings(record, rows, at)
        self.primaryAction = function()
            self:open("stages")
        end
        showAction(self.primary, L.tournamentStages, self.primaryAction)
        if canEdit and screen == "board" then
            self.secondaryAction = function()
                self:open("close")
            end
            showAction(self.secondary, L.tournamentClose, self.secondaryAction)
        end
    elseif screen == "stages" then
        title, summary = L.tournamentStages, Widget.display(record.header.title)
        if canEdit then
            self.primaryAction = function()
                self:open("sources")
            end
            self.secondaryAction = function()
                self:addEditor("newStage")
            end
            showAction(self.primary, L.tournamentLink, self.primaryAction)
            showAction(self.secondary, L.tournamentManual, self.secondaryAction)
        end
        for _, stage in ipairs(self.service:stages(record, record.header.first, record.header.finish)) do
            item(
                rows,
                ("%s · %s · %s"):format(showDay(stage.start), Widget.display(stage.title), statusFor(stage)),
                function()
                    self.stageID = stage.id
                    self:open("stage")
                end
            )
        end
        if #rows == 0 then
            summary = L.tournamentNoStages
        end
    elseif screen == "sources" then
        title, summary = L.tournamentLink, L.tournamentLinkHelp
        for _, row in ipairs(self.service:sources(record)) do
            item(
                rows,
                L.competitionRow:format(Date.formatRome(row.start), Widget.display(row.title)),
                function()
                    local status = self.service:addStage(record, nil, nil, row.key)
                    self:open("stages", status)
                end
            )
        end
        if #rows == 0 then
            summary = L.tournamentNoSources
        end
    elseif screen == "stage" then
        title, summary = self:showStage(record, record.stages[self.stageID], rows, canEdit)
    end
    addon.Theme.setText(self.title, title)
    addon.Theme.setText(self.summary, summary)
    self:showRows(rows)
end

function View:refresh()
    local competitions = self.core.competitions
    local service = competitions.tournaments
    if self.service ~= service then
        self.service, self.screen, self.key, self.page = service, "list", nil, 1
        self.lastDraw = nil
        self.needsDiscovery = true
    end
    local at = self.core.platform:serverTime()
    if not at or not competitions:ready() then
        self.content:Hide()
        self.editor:Hide()
        self.lastDraw = nil
        addon.Theme.setText(self.status, L.unavailable)
        return
    end
    if self.lastDraw == at then
        return
    end
    self.lastDraw = at
    local record = self:record()
    if self.screen ~= "list" and self.screen ~= "create" and not record then
        self.screen, self.page = "list", 1
    elseif record then
        local _, complete = Model.stages(record, record.header.first, record.header.finish)
        if not complete then
            service:request(record, self.core.platform:time())
        end
        if self.screen == "stage" or self.screen == "points" or self.screen == "remove" then
            local stage = record.stages[self.stageID]
            if not stage or record.header.stages[self.stageID] ~= stage.revision then
                self.screen, self.page = "stages", 1
            end
        end
    end
    local editing = editorTitles[self.screen] ~= nil
    self.content:SetShown(not editing)
    self.editor:SetShown(editing)
    if editing then
        self:refreshEditor()
    else
        self:refreshContent(record, at)
    end
    addon.Theme.setText(self.status, L[self.message] or "")
end
