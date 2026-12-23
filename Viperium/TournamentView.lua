local _, addon = ...
local L, Widget, Date, Model = addon.L, addon.Widgets, addon.CalendarDate, addon.TournamentModel
local Theme, Scaglie = addon.Theme, addon.ScaglieUI
local colors, sizes = Theme.colors, Theme.sizes
local View = {}
View.__index = View
addon.TournamentView = View

local function panel(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    return frame
end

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

local BANNER, STAGE_ROW, FILTERS = 60, 42, 460
-- Width of the Scaglie column at the right of the standings, shown when the
-- tournament has prizes.
local PRIZE_COLUMN = 64

-- Standard class colors by class ID, with the readable Shaman blue. A
-- shared Theme.classColor takes over when the theme provides one.
local classColors = {
    "#C69B6D",
    "#F48CBA",
    "#AAD372",
    "#FFF468",
    "#FFFFFF",
    "#C41E3A",
    "#5AA9FF",
    "#3FC7EB",
    "#8788EE",
    "#00FF98",
    "#FF7C0A",
    "#A330C9",
    "#33937F",
}
for index, color in ipairs(classColors) do
    classColors[index] = Theme.hex(color)
end
function View.classColor(classID)
    if Theme.classColor then
        return Theme.classColor(classID)
    end
    return classColors[classID] or colors.text
end
local rankColors = { colors.goldTitle, colors.secondary, Theme.hex("#C08A5A") }
local totalColor = Theme.hex("#F1DDA8")

local function showDay(at)
    return addon.DatePicker.label(Date.midnight(Date.toRome(at)))
end

-- "1 dic": the short day of the banner range.
local function shortDay(at)
    local _, month, day = Date.parts(Date.midnight(Date.toRome(at)))
    return ("%d %s"):format(day, L.calendarMonths[month]:sub(1, 3):lower())
end

local function pageText(index, pages)
    return pages > 1 and ("%d / %d"):format(index, pages) or ""
end

-- Stage state as a chip, and the short meta words of the stage line.
local function stageState(stage)
    if stage.confirmed then
        return "green", L.tournamentChipConfirmed
    elseif stage.void == "cancelled" then
        return "red", L.tournamentChipZero
    elseif stage.void == "outside" then
        return "grey", L.tournamentChipExcluded
    elseif stage.hidden then
        return "grey", L.tournamentChipHidden
    end
    return "gold", stage.source and L.tournamentChipAwaiting or L.tournamentChipProvisional
end

local function stageMeta(stage)
    local kind = stage.void == "cancelled" and L.tournamentStageCancelledShort
        or stage.void == "outside" and L.tournamentStageOutsideShort
        or stage.source and L.tournamentStageLinked
        or L.tournamentStageManual
    return showDay(stage.start) .. " · " .. kind
end

function View.new(core, parent, heading)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    pane:SetPoint(
        "BOTTOMRIGHT",
        parent,
        "BOTTOMRIGHT",
        -(sizes.padX + sizes.frame),
        sizes.padBottom + sizes.frame
    )
    local self = setmetatable({ core = core, pane = pane, parent = parent }, View)
    self.dates = addon.DatePicker.new(pane, core.platform)
    self.content = panel(pane)
    self.editor = panel(pane)
    self.status = Theme.text(pane, "meta", colors.goldTitle)
    self.status:SetPoint("BOTTOMLEFT")
    self.status:SetPoint("BOTTOMRIGHT")
    self.status:SetWordWrap(false)
    self:buildContent()
    self:buildEditor()
    pane:HookScript("OnSizeChanged", function()
        self.lastDraw = nil
        if pane:IsVisible() then
            self:refresh()
        end
    end)
    return self
end

function View:size()
    local width, height = self.pane:GetWidth(), self.pane:GetHeight()
    if type(width) ~= "number" or width <= 0 then
        width = (self.parent:GetWidth() or sizes.window[1]) - sizes.contentLeft - sizes.padX - sizes.frame
    end
    if type(height) ~= "number" or height <= 0 then
        height = (self.parent:GetHeight() or sizes.window[2])
            - sizes.contentTop
            - sizes.padBottom
            - sizes.frame
    end
    return math.floor(width), math.floor(height)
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
        member = "board",
        close = "board",
        newStage = "board",
        sources = "board",
        stage = "board",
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

function View:memberColor(guid)
    local member = self.core.roster.members[guid]
    return View.classColor(member and member.classID)
end

function View:member(guid)
    local member = self.core.roster.members[guid]
    return Widget.display(member and member.target or guid)
end

-- Content -------------------------------------------------------------------

-- The tournament banner: kicker, title and chips on a gold-edged strip,
-- the actions on the right. Room is left between chips and actions.
function View:buildHeader(frame)
    self.backButton = Theme.backLink(frame, L.calendarBack, function()
        self:back()
    end)
    self.backButton:SetPoint("TOPLEFT")
    local banner = CreateFrame("Frame", nil, frame)
    banner:SetHeight(BANNER)
    Theme.gradient(
        Theme.rectangle(banner, colors.surface),
        Theme.hex("#3A3018", 0.6),
        colors.surface,
        "HORIZONTAL"
    )
    Theme.outline(banner, colors.frame)
    self.header = banner
    self.trophy = addon.Art.iconTile(banner, 40)
    self.trophy:SetPoint("LEFT", 12, 0)
    addon.Art.setIconTile(self.trophy, addon.Art.kindIcons.tournaments)
    local textLeft = self.trophy:IsShown() and 64 or 14
    self.kicker = Theme.text(banner, "label", colors.muted)
    self.kicker:SetPoint("TOPLEFT", textLeft, -9)
    self.title = Theme.text(banner, "page", colors.goldBright)
    if self.title.SetFont then
        self.title:SetFont(Theme.fonts.serif, 22, "")
    end
    self.title:SetPoint("TOPLEFT", textLeft, -24)
    self.title:SetWordWrap(false)
    self.chips = {}
    for index = 1, 3 do
        local chip = Theme.chip(banner, "gold", "")
        if index == 1 then
            chip:SetPoint("LEFT", self.title, "RIGHT", 16, 0)
        else
            chip:SetPoint("LEFT", self.chips[index - 1], "RIGHT", 6, 0)
        end
        self.chips[index] = chip
    end
    self.summary = Theme.text(banner, "meta", colors.secondary)
    self.summary:SetPoint("LEFT", self.title, "RIGHT", 16, 0)
    self.summary:SetWordWrap(false)
    self.new = Theme.actionButton(frame, "secondary", L.tournamentNew, 150, function()
        self:addEditor("create")
    end, 32)
    local function action(kind, onClick)
        return Theme.actionButton(banner, kind, "", 140, onClick, 32)
    end
    self.primary = action("primary", function()
        self.primaryAction()
    end)
    self.secondary = action("secondary", function()
        self.secondaryAction()
    end)
    self.tertiary = action("red", function()
        self.tertiaryAction()
    end)
    self.bannerNew = action("secondary", function()
        self:addEditor("create")
    end)
    Theme.setText(self.bannerNew, L.tournamentNew)
    self.primary:SetPoint("RIGHT", -12, 0)
end

function View:buildFilters(frame)
    local filters = CreateFrame("Frame", nil, frame)
    filters:SetSize(FILTERS, 30)
    self.filters = filters
    local from = Theme.text(filters, "meta", colors.muted)
    from:SetPoint("LEFT")
    from:SetText(L.tournamentFrom)
    self.filterFirst = self.dates:field(filters, 26, 0)
    local through = Theme.text(filters, "meta", colors.muted)
    through:SetPoint("LEFT", 140, 0)
    through:SetText(L.tournamentThrough)
    self.filterFinish = self.dates:field(filters, 160, 0)
    local apply = Theme.actionButton(filters, "secondary", L.tournamentFilter, 70, function()
        self:applyDates(false)
    end, 30)
    apply:SetPoint("LEFT", 274, 0)
    local all = Theme.actionButton(filters, "secondary", L.tournamentAllDates, 110, function()
        self:applyDates(true)
    end, 30)
    all:SetPoint("LEFT", apply, "RIGHT", 6, 0)
end

function View:buildStages(frame)
    local stages = Theme.panel(frame, L.tournamentStages:upper())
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
        Theme.outline(row.badge, colors.frame)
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
    self.stagesEmpty = Theme.text(stages.body, "body", colors.muted)
    self.stagesEmpty:SetPoint("TOPLEFT", 0, -6)
    self.stagesEmpty:SetPoint("RIGHT")
    self.linkButton = Theme.actionButton(stages.body, "secondary", L.tournamentLink, 112, function()
        self:open("sources")
    end, 28)
    self.linkButton:SetPoint("BOTTOMLEFT")
    self.linkButton:SetWidth(math.ceil(Theme.textWidth(self.linkButton.label, 7)) + 24)
    self.manualButton = Theme.actionButton(stages.body, "secondary", L.tournamentManual, 118, function()
        self:addEditor("newStage")
    end, 28)
    self.manualButton:SetPoint("LEFT", self.linkButton, "RIGHT", 6, 0)
    self.manualButton:SetWidth(math.ceil(Theme.textWidth(self.manualButton.label, 7)) + 24)
    self.stagesMore = Theme.text(stages.body, "meta", colors.muted)
    self.stagesMore:SetPoint("BOTTOMRIGHT", 0, 8)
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
    header.name:SetText(L.tournamentMemberColumn:upper())
    header.total:SetText(L.tournamentTotalColumn:upper())
    header.prize:SetText(L.scaglie:upper())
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
    self.standingsEmpty = Theme.text(standings.body, "body", colors.muted)
    self.standingsEmpty:SetPoint("TOPLEFT", 0, -26)
    self.standingsEmpty:SetPoint("RIGHT")
end

function View:buildContent()
    local frame = self.content
    self:buildHeader(frame)
    self:buildFilters(frame)
    self:buildStages(frame)
    self:buildStandings(frame)
    -- A plain list for tournaments, sources, one stage or one member.
    local list = Theme.panel(frame, "")
    self.listPanel = list
    self.rows = {}
    for i = 1, 10 do
        local row = Theme.button(list.body, "", 400, sizes.row, function()
            local item = self.items[i]
            if item and item.action then
                item.action()
            end
        end)
        row.lip:Hide()
        row.edge:SetColorTexture(unpack(colors.divider))
        row.fill:SetColorTexture(unpack(i % 2 == 0 and colors.stripe or { 0, 0, 0, 0 }))
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", 10, 0)
        row.label:SetJustifyH("LEFT")
        Theme.buttonFont(row, "body")
        -- An optional meta line on the right: dates, prizes.
        row.meta = Theme.text(row, "meta", colors.muted)
        row.meta:SetPoint("RIGHT", -10, 0)
        row.meta:SetJustifyH("RIGHT")
        row.meta:SetWordWrap(false)
        row.label:SetPoint("RIGHT", row.meta, "LEFT", -10, 0)
        row:SetPoint("TOPLEFT", -sizes.panelPadding + 1, -(i - 1) * sizes.row)
        row:SetPoint("TOPRIGHT", sizes.panelPadding - 1, -(i - 1) * sizes.row)
        self.rows[i] = row
    end
    self.listEmpty = Theme.text(list.body, "body", colors.muted)
    self.listEmpty:SetPoint("TOPLEFT", 0, -6)
    self.listEmpty:SetPoint("RIGHT")
    self.next = Widget.button(list.body, "›", 30, function()
        self.page = self.page + 1
        self.lastDraw = nil
        self:refresh()
    end)
    self.next:SetPoint("BOTTOMRIGHT")
    self.previous = Widget.button(list.body, "‹", 30, function()
        self.page = self.page - 1
        self.lastDraw = nil
        self:refresh()
    end)
    self.previous:SetPoint("RIGHT", self.next, "LEFT", -4, 0)
    self.pageNumber = Theme.text(list.body, "meta", colors.muted)
    self.pageNumber:SetPoint("RIGHT", self.previous, "LEFT", -8, 0)
end

-- Editor --------------------------------------------------------------------

function View:buildEditor()
    local frame = self.editor
    self.editorBack = Theme.backLink(frame, L.calendarBack, function()
        self:back()
    end)
    self.editorBack:SetPoint("TOPLEFT")
    local card = Theme.panel(frame, "")
    card:SetPoint("TOPLEFT", 0, -34)
    card:SetPoint("BOTTOMLEFT", 0, 22)
    card:SetWidth(460)
    self.editorCard = card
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
    self.batchInput = input
    self.warning = label(body, "", 0, 0, colors.secondary)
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
    self.titleInput:SetText("")
    if not now then
        return
    end
    self.startInput:set(now)
    self.finishInput:set(now)
    self.prizeInputs:set(nil)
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
            self:open("board", status)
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

local function item(rows, text, action, meta)
    rows[#rows + 1] = { text = text, action = action, meta = meta }
end

function View:showRows(rows, top, height)
    local size = math.max(1, math.min(#self.rows, math.floor((height - 34 - 24 - 34) / sizes.row)))
    local pages = math.max(1, math.ceil(#rows / size))
    self.page = math.max(1, math.min(self.page, pages))
    self.previous:SetShown(pages > 1)
    self.next:SetShown(pages > 1)
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    Theme.setText(self.pageNumber, pageText(self.page, pages))
    self.listPanel:ClearAllPoints()
    self.listPanel:SetPoint("TOPLEFT", 0, top)
    self.listPanel:SetPoint("BOTTOMRIGHT", 0, 22)
    self.items = {}
    for index, control in ipairs(self.rows) do
        local row = index <= size and rows[(self.page - 1) * size + index] or nil
        self.items[index] = row
        control:SetShown(row ~= nil)
        if row then
            Theme.setText(control, row.text)
            Theme.setText(control.meta, row.meta or "")
            control.meta:SetWidth(
                row.meta and math.min(320, math.ceil(Theme.textWidth(control.meta, 6)) + 2) or 1
            )
            control:SetEnabled(row.action ~= nil)
            control.label:SetTextColor(unpack(colors.text))
        end
    end
end

local function showAction(control, text, action)
    control:SetShown(action ~= nil)
    if text then
        Theme.setText(control, text)
        control:SetWidth(math.max(100, math.ceil(Theme.textWidth(control.label, 7)) + 28))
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
    local warning = screen == "remove" or screen == "close"
    self.form:SetShown(isForm)
    self.endFields:SetShown(screen == "create")
    self.batch:SetShown(screen == "points")
    self.warning:SetShown(warning)
    Theme.setText(self.editorTitle, L[editorTitles[screen]])
    local record = self:record()
    Theme.setTrail(
        self.editorBack,
        record and screen ~= "create" and Widget.display(record.header.title) or L[editorTitles[screen]]
    )
    Theme.setText(
        self.submit,
        warning and L.tournamentConfirm or screen == "create" and L.tournamentCreate or L.tournamentSave
    )
    Theme.styleButton(self.submit, warning and "red" or "primary")
    Theme.setText(self.warning, screen == "remove" and L.tournamentRemoveHelp or L.tournamentCloseHelp)
    local width = self:size()
    -- The new tournament form leaves a 260 column on its right for the
    -- prize summary when the window is wide enough.
    local beside = width - 260 - sizes.gap >= 360
    local cardWidth = screen == "create" and (beside and width - 260 - sizes.gap or width)
        or screen == "points" and 560
        or 460
    cardWidth = math.min(width, cardWidth)
    self.editorCard:SetWidth(cardWidth)
    self.prizeInputs:arrange(cardWidth - 2 * sizes.panelPadding)
    local prizePanel = self.prizePanel
    prizePanel:SetShown(screen == "create" and beside)
    prizePanel:ClearAllPoints()
    prizePanel:SetPoint("TOPLEFT", self.editorCard, "TOPRIGHT", sizes.gap, 0)
    prizePanel:SetPoint("BOTTOMLEFT", self.editorCard, "BOTTOMRIGHT", sizes.gap, 0)
    prizePanel:SetWidth(260)
    self:refreshPrizeSummary()
    if isForm then
        Theme.setText(self.startCaption, screen == "newStage" and L.tournamentStageDate or L.tournamentFrom)
    end
end

-- Board ---------------------------------------------------------------------

--- The board: banner chips, stages on the left, standings on the right.
function View:refreshBoard(record, at, top, width, height)
    local header = record.header
    local canEdit = self.service:canEdit(record)
    local all, complete = self.service:stages(record, header.first, header.finish)
    local stages = self.service:stages(record, self.first, self.finish)
    local confirmed = 0
    for _, stage in ipairs(all) do
        confirmed = confirmed + (stage.confirmed and 1 or 0)
    end
    local status = not complete and L.tournamentSyncing
        or (
            header.closed and L.tournamentClosed
            or (at < header.first and L.tournamentScheduled or L.tournamentProvisional)
        )
    Theme.setChip(
        self.chips[1],
        "gold",
        L.tournamentDateRange:format(shortDay(header.first), shortDay(header.finish - 1))
    )
    Theme.setChip(self.chips[2], "green", L.tournamentStagesDone:format(confirmed, #all))
    Theme.setChip(self.chips[3], header.closed and "gold" or complete and "grey" or "sky", status)
    for _, chip in ipairs(self.chips) do
        chip:Show()
    end
    local stagesWidth = math.max(240, math.min(340, math.floor(width * 0.36)))
    local panelHeight = height + top - 22
    self.stagesPanel:ClearAllPoints()
    self.stagesPanel:SetPoint("TOPLEFT", 0, top)
    self.stagesPanel:SetSize(stagesWidth, panelHeight)
    self.standingsPanel:ClearAllPoints()
    self.standingsPanel:SetPoint("TOPLEFT", stagesWidth + sizes.gap, top)
    self.standingsPanel:SetPoint("BOTTOMRIGHT", 0, 22)
    -- Stages.
    self.stagesPanel.count:SetText(#all > 0 and tostring(#all) or "")
    self.linkButton:SetShown(canEdit == true)
    self.manualButton:SetShown(canEdit == true)
    local stageSlots = math.max(
        1,
        math.min(
            #self.stageRows,
            math.floor((panelHeight - sizes.tableHeader - (canEdit and 40 or 12)) / STAGE_ROW)
        )
    )
    self.stageItems = {}
    for index, control in ipairs(self.stageRows) do
        local stage = index <= stageSlots and all[index] or nil
        self.stageItems[index] = stage
        control:SetShown(stage ~= nil)
        if stage then
            -- A stage outside the period has no number in the series.
            Theme.setText(control.number, stage.void == "outside" and "–" or tostring(index))
            Theme.setText(control.name, Widget.display(stage.title))
            Theme.setText(control.meta, stageMeta(stage))
            local style, caption = stageState(stage)
            Theme.setChip(control.chip, style, caption)
            control.name:SetTextColor(unpack(stage.void and colors.muted or colors.text))
            Theme.stripeRow(control, index)
        end
    end
    Theme.setText(self.stagesMore, #all > stageSlots and ("+%d"):format(#all - stageSlots) or "")
    Theme.setText(self.stagesEmpty, #all == 0 and L.tournamentNoStages or "")
    -- Standings: the last stage columns that fit, then the total.
    local points = Model.board(stages, function(stage)
        return self.service:points(stage)
    end)
    local closed = header.closed and complete and self.first == header.first and self.finish == header.finish
    local tableWidth = width - stagesWidth - sizes.gap - 2
    local prizes = header.prizes
    local awards = closed and prizes and addon.Scaglie.raceAwards(self.core, "t:" .. Model.key(header)) or nil
    local right = 12 + (prizes and PRIZE_COLUMN or 0)
    local columns =
        math.max(0, math.min(#self.tableHeader.stages, #stages, math.floor((tableWidth - 220 - right) / 56)))
    local firstColumn = #stages - columns
    local function lay(row)
        row.rank:ClearAllPoints()
        row.rank:SetPoint("LEFT", 12, 0)
        row.rank:SetWidth(28)
        row.total:ClearAllPoints()
        row.total:SetPoint("RIGHT", -right, 0)
        row.total:SetWidth(60)
        for column, cell in ipairs(row.stages) do
            cell:SetShown(column <= columns)
            cell:ClearAllPoints()
            cell:SetPoint("RIGHT", -right - 70 - (columns - column) * 56, 0)
            cell:SetWidth(46)
        end
        row.name:ClearAllPoints()
        row.name:SetPoint("LEFT", 50, 0)
        row.name:SetPoint("RIGHT", -right - 74 - columns * 56, 0)
        row.prize:SetShown(prizes ~= nil)
        row.prize:ClearAllPoints()
        row.prize:SetPoint("RIGHT", -12, 0)
        row.prize:SetWidth(PRIZE_COLUMN - 8)
    end
    lay(self.tableHeader)
    for column = 1, columns do
        Theme.setText(self.tableHeader.stages[column], L.tournamentStageColumn:format(firstColumn + column))
    end
    self.standingsPanel.count:SetText(closed and L.tournamentClosed or "")
    local slots = math.max(
        1,
        math.min(
            #self.standingRows,
            math.floor((panelHeight - sizes.panelHeader - sizes.tableHeader) / sizes.row)
        )
    )
    self.standingItems = {}
    for index, control in ipairs(self.standingRows) do
        local score = index <= slots and points[index] or nil
        self.standingItems[index] = score
        control:SetShown(score ~= nil)
        if score then
            local y = sizes.panelPadding - sizes.tableHeader - (index - 1) * sizes.row
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", -sizes.panelPadding + 1, y)
            control:SetPoint("TOPRIGHT", sizes.panelPadding - 1, y)
            lay(control)
            Theme.stripeRow(control, index)
            Theme.selectRow(control, score.guid == self.core.character)
            Theme.setText(control.rank, tostring(score.rank))
            control.rank:SetTextColor(unpack(rankColors[score.rank] or colors.muted))
            local name = self:member(score.guid)
            if closed and score.rank == 1 then
                name = name .. L.competitionWinner
            end
            Theme.setText(control.name, name)
            control.name:SetTextColor(unpack(self:memberColor(score.guid)))
            for column = 1, columns do
                local stage = stages[firstColumn + column]
                local value = stage and score.stages[stage.id]
                Theme.setText(control.stages[column], value and ("%.0f"):format(value) or "–")
            end
            Theme.setText(control.total, ("%.0f"):format(score.total))
            -- The Scaglie of the current place; once closed, the credited
            -- ones (ties broken by the Scaglie held before the tournament).
            local amount = score.total > 0 and addon.Scaglie.amount(prizes, score.rank) or 0
            if awards then
                amount = awards[score.guid] and awards[score.guid].amount or 0
            end
            Theme.setText(control.prize, amount > 0 and ("+" .. Scaglie.amount(amount)) or "0")
            control.prize:SetTextColor(
                unpack(amount <= 0 and colors.muted or closed and colors.successText or colors.goldBright)
            )
        end
    end
    Theme.setText(self.standingsEmpty, #points == 0 and L.competitionNoScores or "")
    return Widget.display(header.title), Scaglie.prizeLine(prizes) or ""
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
    local style, caption = stageState(stage)
    return Widget.display(stage.title), stageMeta(stage), style, caption
end

function View:showMember(record, rows)
    local stages = self.service:stages(record, self.first, self.finish)
    local _, byMember = Model.board(stages, function(stage)
        return self.service:points(stage)
    end)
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

--- Places the action buttons right to left in the banner and fits the
--- title to the room left of them.
function View:layoutActions(width)
    local previous, used = nil, 12
    for _, control in ipairs({ self.bannerNew, self.primary, self.secondary, self.tertiary }) do
        if control:IsShown() then
            control:ClearAllPoints()
            if previous then
                control:SetPoint("RIGHT", previous, "LEFT", -8, 0)
            else
                control:SetPoint("RIGHT", -12, 0)
            end
            used = used + control:GetWidth() + 8
            previous = control
        end
    end
    -- The title keeps its natural width when there is room; chips beyond
    -- the first two drop first, then the title shrinks to 100 before more
    -- chips go. The Scaglie prize line takes the rest of the row.
    local room = math.max(80, width - used - 28)
    local natural = math.ceil(Theme.textWidth(self.title, 12)) + 4
    local shown = {}
    for _, chip in ipairs(self.chips) do
        if chip:IsShown() then
            shown[#shown + 1] = chip
        end
    end
    local function chipsWidth()
        local total = 0
        for _, chip in ipairs(shown) do
            total = total + chip:GetWidth() + 6
        end
        return total
    end
    local summary = self.summary:GetText() or ""
    local prizeRoom = summary ~= "" and 120 or 0
    while #shown > 2 and natural + 16 + chipsWidth() + prizeRoom > room do
        table.remove(shown):Hide()
    end
    while #shown > 0 and math.min(natural, 100) + 16 + chipsWidth() > room do
        table.remove(shown):Hide()
    end
    self.chipsWidth = chipsWidth()
    local titleWidth = math.max(80, math.min(natural, room - 16 - self.chipsWidth - prizeRoom))
    self.title:SetWidth(titleWidth)
    self.summary:SetWidth(math.max(1, room - titleWidth - 16 - self.chipsWidth - 10))
end

function View:refreshContent(record, at)
    local screen, rows = self.screen, {}
    local canEdit = record and self.service:canEdit(record)
    local title, summary, chipStyle, chipText = "", ""
    local width, height = self:size()
    local listed = screen == "list"
    local board = screen == "board"
    -- The date filters share the back link row when there is room.
    local inline = width >= FILTERS + 140
    local bannerTop = (board and not inline) and -76 or -38
    local top = bannerTop - BANNER - sizes.gap
    self.backButton:SetShown(not listed)
    self.new:SetShown(listed and self.core.competitions:canCreate(true) == true)
    self.new:ClearAllPoints()
    self.new:SetPoint("TOPRIGHT")
    self.header:ClearAllPoints()
    self.header:SetPoint("TOPLEFT", 0, bannerTop)
    self.header:SetPoint("TOPRIGHT", 0, bannerTop)
    self.header:SetShown(not listed)
    self.primary:Hide()
    self.secondary:Hide()
    self.tertiary:Hide()
    self.bannerNew:SetShown(board and self.core.competitions:canCreate(true) == true)
    for _, chip in ipairs(self.chips) do
        chip:Hide()
    end
    self.filters:SetShown(board)
    self.filters:ClearAllPoints()
    if inline then
        self.filters:SetPoint("TOPRIGHT")
    else
        self.filters:SetPoint("TOPLEFT", 0, -38)
    end
    self.stagesPanel:SetShown(board)
    self.standingsPanel:SetShown(board)
    self.listPanel:SetShown(not board)
    if listed then
        if self.needsDiscovery and self.service:discover(self.core.platform:time()) then
            self.needsDiscovery = nil
        end
        local list = self.service:list()
        -- The first visit opens the one running tournament directly; the
        -- list stays one "Indietro" away.
        local running = {}
        for _, row in ipairs(list) do
            if not row.header.closed and row.header.first <= at and at < row.header.finish then
                running[#running + 1] = row
            end
        end
        if #running == 1 and not self.listSeen then
            self.listSeen = true
            self:select(running[1])
            return
        end
        self.listSeen = true
        for _, row in ipairs(list) do
            local header = row.header
            local meta = { L.tournamentDateRange:format(shortDay(header.first), shortDay(header.finish - 1)) }
            meta[#meta + 1] = addon.ScaglieUI.prizeLine(header.prizes)
            item(rows, Widget.display(header.title), function()
                self:select(row)
            end, table.concat(meta, " · "))
        end
        Theme.setText(self.listPanel.title, L.tournaments)
        Theme.setText(self.listEmpty, #rows == 0 and L.tournamentEmpty or "")
    elseif board or screen == "member" then
        Theme.setTrail(self.backButton, L.tournaments)
        if board then
            title, summary = self:refreshBoard(record, at, top, width, height)
            if canEdit then
                self.primaryAction = function()
                    self:open("close")
                end
                showAction(self.primary, L.tournamentClose, self.primaryAction)
                Theme.styleButton(self.primary, "secondary")
            end
        else
            title, summary = self:showMember(record, rows)
            Theme.setText(self.listPanel.title, L.tournamentStages)
        end
    elseif screen == "sources" then
        title, summary = L.tournamentLink, Widget.display(record.header.title)
        Theme.setTrail(self.backButton, Widget.display(record.header.title))
        for _, row in ipairs(self.service:sources(record)) do
            item(
                rows,
                L.competitionRow:format(Date.formatRome(row.start), Widget.display(row.title)),
                function()
                    local status = self.service:addStage(record, nil, nil, row.key)
                    self:open("board", status)
                end
            )
        end
        Theme.setText(self.listPanel.title, L.competitions)
        Theme.setText(self.listEmpty, #rows == 0 and L.tournamentNoSources or "")
    elseif screen == "stage" then
        Theme.setTrail(self.backButton, Widget.display(record.header.title))
        title, summary, chipStyle, chipText =
            self:showStage(record, record.stages[self.stageID], rows, canEdit)
        Theme.styleButton(self.primary, "primary")
        Theme.setText(self.listPanel.title, L.tournamentStandings)
        Theme.setText(self.listEmpty, #rows == 0 and L.competitionNoScores or "")
    end
    if screen == "member" then
        Theme.setText(self.listEmpty, #rows == 0 and L.competitionNoScores or "")
    end
    -- One chip for a stage state, then its meta line after the chips.
    if chipText then
        Theme.setChip(self.chips[1], chipStyle, chipText)
        self.chips[1]:Show()
    end
    self.summary:ClearAllPoints()
    if chipText then
        self.summary:SetPoint("LEFT", self.chips[1], "RIGHT", 10, 0)
    else
        self.summary:SetPoint("LEFT", self.title, "RIGHT", 16, 0)
    end
    Theme.setText(self.kicker, listed and "" or L.tournamentKicker)
    Theme.setText(self.title, title)
    Theme.setText(self.summary, summary)
    self:layoutActions(width)
    -- On the board the prizes follow the chips that fit.
    if board then
        local last
        for _, chip in ipairs(self.chips) do
            if chip:IsShown() then
                last = chip
            end
        end
        if last then
            self.summary:ClearAllPoints()
            self.summary:SetPoint("LEFT", last, "RIGHT", 12, 0)
        end
    end
    if not board then
        self:showRows(rows, listed and -44 or top, height)
    end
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
        Theme.setText(self.status, L.unavailable)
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
                self.screen, self.page = "board", 1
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
    Theme.setText(self.status, L[self.message] or "")
end
