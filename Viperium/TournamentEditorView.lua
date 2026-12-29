local _, addon = ...
-- Tornei: the form over the page, for a new tournament or its changes, a stage
-- by hand, its points, and the questions before a stage or the tournament ends.
local L, Widget, Model = addon.L, addon.Widgets, addon.TournamentModel
local Theme, PageParts = addon.Theme, addon.PageParts
local colors, sizes = Theme.colors, Theme.sizes
local View = addon.TournamentView
local ui = View.ui
local panel, period = ui.panel, ui.period

-- Height of the cup over a new tournament.
local EDITOR_BAND = 66

-- The screens of the form, each with its title.
View.editorTitles = {
    create = "tournamentNew",
    edit = "tournamentEditTitle",
    newStage = "tournamentManual",
    points = "tournamentEnterPoints",
    remove = "tournamentRemoveStage",
    close = "tournamentClose",
}

local function label(parent, text, x, y, color, style)
    local control = Theme.text(parent, style or "body", color)
    control:SetPoint("TOPLEFT", x, y)
    control:SetPoint("TOPRIGHT", 0, y)
    control:SetText(text)
    return control
end

local function field(parent, text, width, x, y, limit)
    local caption = Theme.caption(parent, text)
    caption:SetPoint("TOPLEFT", x, y)
    local input = Theme.input(parent, width or 200, limit, 30)
    input:SetPoint("TOPLEFT", x, y - 18)
    if not width then
        input:SetPoint("TOPRIGHT", 0, y - 18)
    end
    input.caption = caption
    return input
end

function View:buildEditor()
    local frame = panel(self.pane)
    self.editor = frame
    self.editorBack = Theme.backLink(frame, L.calendarBack, function()
        self:back()
    end)
    self.editorBack:SetPoint("TOPLEFT")
    local card = Theme.panel(frame, "")
    self.editorCard = card
    -- The cup over a new tournament; the other forms have it beside them.
    local hero = PageParts.band(frame, self.core, EDITOR_BAND)
    hero:SetPoint("TOPLEFT", 0, -34)
    hero:SetPoint("TOPRIGHT", 0, -34)
    hero:show(addon.Art.picture("EventTrophy"))
    hero.title = Theme.text(hero.top, "page", colors.goldBright)
    hero.title:SetPoint("TOPLEFT", 16, -11)
    hero.title:SetPoint("RIGHT", -16, 0)
    hero.title:SetWordWrap(false)
    hero.meta = Theme.text(hero.top, "meta", colors.railText)
    hero.meta:SetPoint("TOPLEFT", 16, -40)
    hero.meta:SetPoint("RIGHT", -16, 0)
    hero.meta:SetWordWrap(false)
    self.editorHero = hero
    self.editorAside = PageParts.aside(frame, self.core)
    self.editorTitle = card.title
    local body = card.body
    self.form = panel(body)
    self.titleInput = field(self.form, L.tournamentName, nil, 0, 0, 60)
    self.startCaption = Theme.caption(self.form, L.tournamentFrom)
    self.startCaption:SetPoint("TOPLEFT", 0, -62)
    self.startInput = self.dates:field(self.form, 0, -80)
    self.endFields = panel(self.form)
    Theme.caption(self.endFields, L.tournamentThrough):SetPoint("TOPLEFT", 150, -62)
    self.finishInput = self.dates:field(self.endFields, 150, -80)
    -- The Scaglie of the first places: inputs in the form under the dates,
    -- and on a wide window their summary in a column right of the form.
    self.prizeCaption = Theme.caption(self.endFields, L.scagliePrizes)
    self.prizeCaption:SetPoint("TOPLEFT", 0, -120)
    self.prizeInputs = addon.ScaglieUI.prizeInputs(self.endFields)
    self.prizeInputs:SetPoint("TOPLEFT", 0, -138)
    self.prizePanel = Theme.panel(frame, L.scagliePrizePanel)
    self.prizeSummary = {}
    for place = 1, addon.Scaglie.places do
        local row = CreateFrame("Frame", nil, self.prizePanel.body)
        row:SetHeight(44)
        row:SetPoint("TOPLEFT", 0, -(place - 1) * 44)
        row:SetPoint("TOPRIGHT", 0, -(place - 1) * 44)
        Theme.line(row, "BOTTOM", colors.divider)
        local caption = Theme.text(row, "panel", addon.ScaglieUI.placeColors[place])
        caption:SetPoint("LEFT", 0, 0)
        caption:SetText(L.scagliePlace:format(place))
        local mark = addon.ScaglieUI.mark(row, 18)
        mark:SetPoint("LEFT", 38, 0)
        row.value = Theme.text(row, "body", colors.goldBright)
        row.value:SetPoint("LEFT", mark, "RIGHT", 8, 0)
        self.prizeSummary[place] = row
    end
    for _, input in ipairs(self.prizeInputs.inputs) do
        input:HookScript("OnTextChanged", function()
            self:refreshPrizeSummary()
        end)
    end
    self.batch = panel(body)
    local help = label(self.batch, L.tournamentBatchHelp, 0, 0, colors.muted, "meta")
    help:SetJustifyV("TOP")
    local well = CreateFrame("Frame", nil, self.batch)
    well:SetPoint("TOPLEFT", 0, -36)
    well:SetPoint("BOTTOMRIGHT", 0, 46)
    Theme.rectangle(well, colors.well):SetAllPoints()
    Theme.outline(well, colors.wellEdge)
    local scroll = CreateFrame("ScrollFrame", nil, well, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -6)
    scroll:SetPoint("BOTTOMRIGHT", -26, 6)
    local input = CreateFrame("EditBox", nil, scroll)
    input:SetWidth(380)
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
    self.batchInput, self.batchScroll = input, scroll
    self.warning = label(body, "", 0, 0, colors.text)
    self.warning:SetJustifyV("TOP")
    self.submit = Theme.actionButton(body, "primary", "", 140, function()
        self:save()
    end, 34)
    self.submit:SetPoint("BOTTOMRIGHT")
    self.discard = Theme.actionButton(body, "secondary", L.calendarDiscard, 100, function()
        self:back()
    end, 34)
    self.discard:SetPoint("RIGHT", self.submit, "LEFT", -8, 0)
end

function View:refreshPrizeSummary()
    for place, row in ipairs(self.prizeSummary) do
        local text = addon.trim(self.prizeInputs.inputs[place]:GetText() or "")
        local amount = tonumber(text) or 0
        Theme.setText(row.value, addon.ScaglieUI.amount(amount))
        row.value:SetTextColor(unpack(amount > 0 and colors.goldBright or colors.muted))
    end
end

function View:addEditor(screen)
    local now = self.core.platform:serverTime()
    self:need("editor")
    self.titleInput:SetText("")
    if not now then
        return
    end
    self.startInput:set(now)
    self.finishInput:set(now)
    self.prizeInputs:set(nil)
    self:open(screen)
end

-- "Nome = 24" adds the points of a member to `scores`. Returns what is wrong
-- with the line, or nil.
local function readScore(line, roster, scores)
    local name, value = line:match("^%s*([^=]+)%s*=%s*(%S+)%s*$")
    if not name then
        return L.tournamentRowShape
    end
    name = addon.trim(name)
    local member = addon.RosterReader.resolve(roster, name)
    if not member then
        return L.tournamentRowUnknown:format(Widget.display(name))
    elseif scores[member.guid] ~= nil then
        return L.tournamentRowTwice:format(Widget.display(name))
    end
    local points = tonumber(value:match("^[+-]?%d+$") or "")
    if value ~= "-" and not addon.isInteger(points, -Model.maximumPoints, Model.maximumPoints) then
        return L.tournamentRowPoints
    end
    scores[member.guid] = points or false
end

--- The points written for a stage. With a line that cannot be read returns nil
--- and the line: what is wrong, its number and where it begins and ends.
function View:scoreInput()
    local scores, text = {}, self.batchInput:GetText() or ""
    local first, number = 1, 0
    while first <= #text do
        local last = text:find("\n", first, true) or #text + 1
        local line = text:sub(first, last - 1)
        number = number + 1
        local problem = addon.trim(line) ~= "" and readScore(line, self.core.roster, scores)
        if problem then
            return nil, { problem = problem, number = number, first = first - 1, last = last - 1 }
        end
        first = last + 1
    end
    if next(scores) then
        return scores
    end
end

--- Selects the line to correct, in sight and ready to be written again.
function View:showWrongLine(wrong)
    local input, scroll = self.batchInput, self.batchScroll
    local _, breaks = (input:GetText() or ""):gsub("\n", "\n")
    local line = (input:GetHeight() or 0) / (breaks + 1)
    local range = scroll:GetVerticalScrollRange() or 0
    scroll:SetVerticalScroll(math.max(0, math.min(range, (wrong.number - 2) * line)))
    input:SetFocus()
    input:SetCursorPosition(wrong.last)
    input:HighlightText(wrong.first, wrong.last)
end

function View:save()
    local screen, record = self.screen, self:record()
    local status, key
    if screen == "create" then
        local prizes, valid = self.prizeInputs:values()
        status, key = "scagliePrizeInvalid", nil
        if valid then
            status, key = self.service:create(
                addon.trim(self.titleInput:GetText()),
                self.startInput:value(),
                self.finishInput:value(true),
                prizes
            )
        end
        if key then
            self:select(self.service:get(key))
            return
        end
    elseif screen == "edit" then
        local prizes, valid = self.prizeInputs:values()
        status = "scagliePrizeInvalid"
        if valid then
            status = self.service:edit(
                record,
                addon.trim(self.titleInput:GetText()),
                self.startInput:value(),
                self.finishInput:value(true),
                prizes
            )
        end
        if status == "tournamentSaved" then
            self:select(self:record())
            self:open("board", status)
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
        local scores, wrong = self:scoreInput()
        if wrong then
            self:open(screen, L.tournamentRowWrong:format(wrong.number, wrong.problem))
            self:showWrongLine(wrong)
            return
        end
        status = scores and self.service:setScores(record, self.stageID, scores) or "tournamentNoScores"
        if status == "tournamentSaved" then
            self.batchInput:SetText("")
            self:open("stage", status)
            return
        end
    elseif screen == "remove" then
        status = self.service:removeStage(record, self.stageID)
        if status == "tournamentSaved" then
            self:open("board", status)
            return
        end
    elseif screen == "close" then
        status = self.service:close(record, true)
        if status == "tournamentClosed" then
            self:open("board", status)
            return
        end
    end
    self:open(screen, status)
end

--- What to know before a tournament is concluded, and whether it can be: with no
--- stage ready there is nothing to conclude.
function View:closingHelp(record)
    local help = L.tournamentCloseHelp
    local waiting, ready = self.service:unready(record, self.core.platform:serverTime() or 0)
    if #waiting == 0 then
        return help, true
    elseif ready == 0 then
        return L.tournamentCloseNothing, false
    end
    local names = {}
    for index, stage in ipairs(waiting) do
        names[index] = Widget.display(stage.title)
    end
    return help .. "\n\n" .. L.tournamentCloseEarly:format(table.concat(names, ", ")), true
end

--- The panel beside the form of a stage: its standings, or those of the whole
--- tournament.
function View:drawEditorAside(record)
    local screen, rows = self.screen, {}
    local stage = record and screen ~= "newStage" and screen ~= "close" and record.stages[self.stageID]
    if record then
        local stages = self.service:stages(record, record.header.first, record.header.finish)
        local points = stage
                and Model.board({ stage }, function(row)
                    return self.service:points(row)
                end)
            or self.service:standings(record, stages)
        for index, score in ipairs(points) do
            rows[index] = {
                ("%d. %s"):format(score.rank, self:member(score.guid)),
                L.competitionPointsValue:format(score.total),
                self:memberColor(score.guid),
            }
        end
    end
    self.editorAside:set({
        file = addon.Art.picture("EventTrophy"),
        title = record and Widget.display(record.header.title) or "",
        meta = stage and Widget.display(stage.title) or record and period(record.header),
        caption = L.tournamentStandings,
        rows = rows,
        note = #rows == 0 and L.competitionNoScores or nil,
    })
end

function View:refreshEditor()
    local screen, title = self.screen, L[View.editorTitles[self.screen]]
    -- The form of a tournament: a new one, or one to change.
    local whole = screen == "create" or screen == "edit"
    local isForm = whole or screen == "newStage"
    local warning = screen == "remove" or screen == "close"
    self.form:SetShown(isForm)
    self.endFields:SetShown(whole)
    self.batch:SetShown(screen == "points")
    self.warning:SetShown(warning)
    Theme.setText(self.editorTitle, title)
    local record = self:record()
    Theme.setTrail(
        self.editorBack,
        record and screen ~= "create" and Widget.display(record.header.title) or title
    )
    Theme.setText(
        self.submit,
        warning and L.tournamentConfirm or screen == "create" and L.tournamentCreate or L.tournamentSave
    )
    Theme.styleButton(self.submit, warning and "red" or "primary")
    local help, allowed = screen == "remove" and L.tournamentRemoveHelp or L.tournamentCloseHelp, true
    if screen == "close" and record then
        help, allowed = self:closingHelp(record)
    end
    self.submit:SetShown(allowed)
    Theme.setText(self.warning, help)
    local width, height = self:size()
    local hero = whole and height >= 430
    local top = 34 + (hero and EDITOR_BAND + sizes.gap or 0)
    self.editorHero:SetShown(hero)
    self.editorAside:Hide()
    self.prizePanel:SetShown(whole and width >= 620)
    if whole then
        Theme.setText(
            self.editorHero.title,
            screen == "edit" and record and Widget.display(record.header.title) or L.tournamentNew
        )
        Theme.setText(self.editorHero.meta, L.tournamentEmptyHint)
        -- The prizes of the first places beside the form.
        local inner = PageParts.beside(self.editorCard, self.prizePanel, width, top, 22)
        self.prizeInputs:arrange(inner - 2 * sizes.panelPadding)
    else
        PageParts.beside(self.editorCard, self.editorAside, width, top, 22)
        self:drawEditorAside(record)
    end
    self:refreshPrizeSummary()
    if isForm then
        Theme.setText(self.startCaption, screen == "newStage" and L.tournamentStageDate or L.tournamentFrom)
    end
end
