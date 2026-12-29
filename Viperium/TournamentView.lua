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

local PageParts = addon.PageParts
-- The header band, and its height in a low window.
local BANNER, LOW_BANNER, STAGE_ROW, FILTERS = 88, 62, 42, 460
-- Width of the Scaglie column at the right of the standings, shown when the
-- tournament has prizes.
local PRIZE_COLUMN = 64
local LIST_ROW = 44
-- Room of the page controls: the height of their line, and their width beside
-- the buttons that add a stage.
local PAGES_LINE, PAGES_WIDTH = 34, 110
local EDITOR_BAND = 66
-- Width kept for the back link when the actions share its line.
local BACK_LINK = 134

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
    return showDay(stage.start)
        .. " · "
        .. kind
        .. (stage.double and " · " .. L.tournamentStageDouble or "")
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
    local self = setmetatable({
        core = core,
        pane = pane,
        parent = parent,
        stagePage = 1,
        standingPage = 1,
    }, View)
    self.dates = addon.DatePicker.new(pane, core.platform)
    self.content = panel(pane)
    self.status = Theme.text(pane, "meta", colors.goldTitle)
    self.status:SetPoint("BOTTOMLEFT")
    self.status:SetPoint("BOTTOMRIGHT")
    self.status:SetWordWrap(false)
    self:buildContent()
    self.confirm = PageParts.confirm(pane)
    pane:HookScript("OnSizeChanged", function()
        self.lastDraw = nil
        if pane:IsVisible() then
            self:refresh()
        end
    end)
    return self
end

PageParts.lazy(View, { editor = "buildEditor", adjustment = "buildAdjustment" })

function View:buildAdjustment()
    self.adjustment = addon.AdjustmentView.new(self.core, self.pane, "T", function(status)
        self:open("board", status)
    end)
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
    self.confirm:Hide()
    if self.adjustment then
        self.adjustment:close()
    end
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
        edit = "board",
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

-- Shows the whole tournament, from its first day to its last.
function View:showAllDates(header)
    self.first, self.finish = header.first, header.finish
    self.shownFirst, self.shownFinish = header.first, header.finish
    self.filterFirst:set(self.first)
    self.filterFinish:set(self.finish - 1)
end

function View:select(record)
    self.key = Model.key(record.header)
    self.stagePage, self.standingPage = 1, 1
    self:showAllDates(record.header)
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
    self.first, self.finish, self.standingPage = first, finish, 1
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
    return Widget.display(member and member.target or L.none)
end

-- Content -------------------------------------------------------------------

-- The tournament banner: kicker, title, then chips and prizes over the
-- picture of the cup; the actions on the right.
function View:buildHeader(frame)
    self.backButton = Theme.backLink(frame, L.calendarBack, function()
        self:back()
    end)
    self.backButton:SetPoint("TOPLEFT")
    self.header = PageParts.band(frame, self.core, BANNER)
    self.header:show(addon.Art.picture("EventTrophy"))
    local banner = self.header.top
    self.kicker = Theme.text(banner, "label", colors.railText)
    self.kicker:SetPoint("TOPLEFT", 16, -10)
    self.title = Theme.text(banner, "page", colors.goldBright)
    self.title:SetWordWrap(false)
    self.chips = {}
    for index = 1, 3 do
        self.chips[index] = Theme.chip(banner, "gold", "")
    end
    self.summary = Theme.text(banner, "meta", colors.text)
    self.summary:SetWordWrap(false)
    self.new = Theme.actionButton(frame, "primary", L.tournamentNew, 150, function()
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
    self.weight = action("secondary", function()
        self.weightAction()
    end)
    self.edit = action("secondary", function()
        local record = self:record()
        if not record then
            self:refresh()
            return
        end
        local header = record.header
        self:need("editor")
        self.titleInput:SetText(header.title)
        self.startInput:set(header.first)
        self.finishInput:set(header.finish - 1)
        self.prizeInputs:set(header.prizes)
        self:open("edit")
    end)
    Theme.setText(self.edit, L.tournamentEdit)
    self.adjust = action("secondary", function()
        self:need("adjustment")
        self.adjustment:open(self.key)
        self:open("adjustment")
    end)
    Theme.setText(self.adjust, L.adjust)
    self.delete = action("red", function()
        self:askRemove()
    end)
    Theme.setText(self.delete, L.eventRemove)
    self.bannerNew = action("secondary", function()
        self:addEditor("create")
    end)
    Theme.setText(self.bannerNew, L.tournamentNew)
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

-- Page controls of a list of the board, whose page is `self[key]`.
function View:boardPages(parent, key)
    return PageParts.pager(parent, function(step)
        self[key] = self[key] + step
        self.lastDraw = nil
        self:refresh()
    end)
end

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
    self.stagePages = self:boardPages(stages.body, "stagePage")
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
    self.standingPages = self:boardPages(standings.body, "standingPage")
end

function View:buildContent()
    local frame = self.content
    self:buildHeader(frame)
    self:buildFilters(frame)
    self:buildStages(frame)
    self:buildStandings(frame)
    -- The list of tournaments, sources, one stage or one member.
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
    self.batchInput = input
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

--- Deleting is for the whole guild and final, so it is asked first.
function View:askRemove()
    local record = self:record()
    if not record then
        return
    end
    local header, key = record.header, self.key
    local text = { L.eventRemoveHelp }
    if header.closed and header.prizes then
        text[#text + 1] = L.tournamentRemoveAwards
    end
    for _, stage in pairs(record.stages) do
        if stage.source then
            text[#text + 1] = L.tournamentRemoveRaces
            break
        end
    end
    self.confirm:ask({
        title = L.eventRemoveTitle:format(Widget.display(header.title)),
        text = table.concat(text, "\n\n"),
        actions = {
            {
                L.eventRemove,
                "red",
                function()
                    local status = self.service:remove(key)
                    self:open(status == "tournamentRemoved" and "list" or "board", status)
                end,
            },
        },
    })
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
        status = self.service:close(record, true)
        if status == "tournamentClosed" then
            self:open("board", status)
            return
        end
    end
    self:open(screen, status)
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
    self.listPanel.count:SetText(#rows > 0 and tostring(#rows) or "")
    self.items = {}
    for _, control in ipairs(pictured and self.rows or self.cards) do
        control:Hide()
    end
    local width = self:size()
    for index, control in ipairs(controls) do
        local row = index <= size and rows[(self.page - 1) * size + index] or nil
        self.items[index] = row
        control:SetShown(row ~= nil)
        if row and pictured then
            control:set(row.card)
        elseif row then
            control:set(row.score, width - 2)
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
    edit = "tournamentEditTitle",
    newStage = "tournamentManual",
    points = "tournamentEnterPoints",
    remove = "tournamentRemoveStage",
    close = "tournamentClose",
}

function View:refreshEditor()
    local screen = self.screen
    -- The form of a tournament: a new one, or one to change.
    local whole = screen == "create" or screen == "edit"
    local isForm = whole or screen == "newStage"
    local warning = screen == "remove" or screen == "close"
    self.form:SetShown(isForm)
    self.endFields:SetShown(whole)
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
    local blocked = false
    local help = screen == "remove" and L.tournamentRemoveHelp or L.tournamentCloseHelp
    if screen == "close" and record then
        local waiting, ready = self.service:unready(record, self.core.platform:serverTime() or 0)
        local names = {}
        for index, stage in ipairs(waiting) do
            names[index] = Widget.display(stage.title)
        end
        if ready == 0 and #waiting > 0 then
            help = L.tournamentCloseNothing
            blocked = true
        elseif #waiting > 0 then
            help = help .. "\n\n" .. L.tournamentCloseEarly:format(table.concat(names, ", "))
        end
    end
    self.submit:SetShown(not blocked)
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
        local stage = record and screen ~= "newStage" and screen ~= "close" and record.stages[self.stageID]
        local rows = {}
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
            meta = stage and Widget.display(stage.title) or record and L.tournamentDateRange:format(
                shortDay(record.header.first),
                shortDay(record.header.finish - 1)
            ),
            caption = L.tournamentStandings,
            rows = rows,
            note = #rows == 0 and L.competitionNoScores or nil,
        })
    end
    self:refreshPrizeSummary()
    if isForm then
        Theme.setText(self.startCaption, screen == "newStage" and L.tournamentStageDate or L.tournamentFrom)
    end
end

-- Board ---------------------------------------------------------------------

--- The board: banner chips, stages on the left, standings on the right.
function View:refreshBoard(record, at, top, width, height)
    local header = record.header
    local canEdit = self.service:canEdit(record, true)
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
    Theme.setChip(
        self.chips[2],
        "green",
        (confirmed == 1 and L.tournamentStagesDoneOne or L.tournamentStagesDone):format(confirmed, #all)
    )
    Theme.setChip(self.chips[3], header.closed and "gold" or complete and "grey" or "sky", status)
    for _, chip in ipairs(self.chips) do
        chip:Show()
    end
    local narrow = width < 560
    local stagesWidth = narrow and 184 or math.max(240, math.min(340, math.floor(width * 0.36)))
    local panelHeight = height + top - 22
    self.stagesPanel:ClearAllPoints()
    self.stagesPanel:SetPoint("TOPLEFT", 0, top)
    self.stagesPanel:SetSize(stagesWidth, panelHeight)
    self.standingsPanel:ClearAllPoints()
    self.standingsPanel:SetPoint("TOPLEFT", stagesWidth + sizes.gap, top)
    self.standingsPanel:SetPoint("BOTTOMRIGHT", 0, 22)
    -- Stages.
    self.stagesPanel.count:SetText(#all > 0 and tostring(#all) or "")
    -- The two ways to add a stage share a line when it is wide enough.
    local stacked = self.linkButton:GetWidth() + self.manualButton:GetWidth() + 6
        > stagesWidth - 2 * sizes.panelPadding
    self.manualButton:ClearAllPoints()
    if stacked then
        self.manualButton:SetPoint("BOTTOMLEFT", self.linkButton, "TOPLEFT", 0, 6)
    else
        self.manualButton:SetPoint("LEFT", self.linkButton, "RIGHT", 6, 0)
    end
    self.linkButton:SetShown(canEdit == true)
    self.manualButton:SetShown(canEdit == true)
    local footer = canEdit and (stacked and 74 or 40) or 12
    local function stageSlots()
        local room = panelHeight - sizes.tableHeader - footer
        return math.max(1, math.min(#self.stageRows, math.floor(room / STAGE_ROW)))
    end
    if #all > stageSlots() then
        -- The page controls end the line of the buttons, or stand over them.
        local used = canEdit and self.linkButton:GetWidth() or 0
        if canEdit and not stacked then
            used = used + 6 + self.manualButton:GetWidth()
        end
        local over = canEdit and used + 8 + PAGES_WIDTH > stagesWidth - 2 * sizes.panelPadding
        self.stagePages.next:SetPoint("BOTTOMRIGHT", 0, over and footer - 6 or canEdit and 2 or 0)
        footer = over and footer + 30 or math.max(footer, PAGES_LINE)
    end
    local size = stageSlots()
    local page, before = self.stagePages:set(self.stagePage, #all, size)
    self.stagePage, self.stageItems = page, {}
    for index, control in ipairs(self.stageRows) do
        local stage = index <= size and all[before + index] or nil
        self.stageItems[index] = stage
        control:SetShown(stage ~= nil)
        if stage then
            -- A stage outside the period has no number in the series.
            Theme.setText(control.number, stage.void == "outside" and "–" or tostring(before + index))
            Theme.setText(control.name, Widget.display(stage.title))
            local style, caption = stageState(stage)
            Theme.setChip(control.chip, style, caption)
            -- In a narrow list the state takes the line under the name.
            Theme.setText(control.meta, narrow and caption or stageMeta(stage))
            control.chip:SetShown(not narrow)
            for _, text in ipairs({ control.name, control.meta }) do
                if narrow then
                    text:SetPoint("RIGHT", -8, 0)
                else
                    text:SetPoint("RIGHT", control.chip, "LEFT", -8, 0)
                end
            end
            control.name:SetTextColor(unpack(stage.void and colors.muted or colors.text))
            Theme.stripeRow(control, index)
        end
    end
    self.stagesEmpty:SetPoint("BOTTOMRIGHT", -16, footer - 12)
    self.stagesEmpty:say(#all == 0 and L.tournamentNoStages or nil)
    -- Standings: the last stage columns that fit, then the total.
    -- What was decided by hand is of the whole tournament, not of some days.
    local whole = self.first == header.first and self.finish == header.finish
    local points = whole and self.service:standings(record, stages)
        or Model.board(stages, function(stage)
            return (self.service:awarded(record, stage))
        end)
    local closed = header.closed and complete and whole
    local tableWidth = width - stagesWidth - sizes.gap - 2
    -- A narrow table keeps the names and leaves the prizes to the band.
    local prizes = not narrow and header.prizes or nil
    local awards = closed and prizes and addon.Scaglie.raceAwards(self.core, "t:" .. Model.key(header)) or nil
    local right = 12 + (prizes and PRIZE_COLUMN or 0)
    local columns =
        math.max(0, math.min(#self.tableHeader.stages, #stages, math.floor((tableWidth - 220 - right) / 56)))
    local firstColumn = #stages - columns
    local function lay(row)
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
        row.prize:SetShown(prizes ~= nil)
        row.prize:ClearAllPoints()
        row.prize:SetPoint("RIGHT", -12, 0)
        row.prize:SetWidth(PRIZE_COLUMN - 8)
    end
    lay(self.tableHeader)
    for column = 1, columns do
        local caption = L.tournamentStageColumn:format(firstColumn + column)
        if stages[firstColumn + column].double then
            caption = caption .. L.tournamentDoubleMark
        end
        Theme.setText(self.tableHeader.stages[column], caption)
    end
    local count = self.standingsPanel.count
    count:SetText(
        closed and L.tournamentClosed
            or header.placement and L.tournamentAwards:format(table.concat(Model.awards, ", "))
            or ""
    )
    -- The points by place leave a narrow panel to its title.
    local titleWidth = Theme.textWidth(self.standingsPanel.title, 7)
    count:SetShown(titleWidth + Theme.textWidth(count, 6) + 40 < width - stagesWidth - sizes.gap)
    local room = panelHeight - sizes.panelHeader - sizes.tableHeader
    if #points > math.min(#self.standingRows, math.floor(room / sizes.row)) then
        room = room - PAGES_LINE
    end
    size = math.max(1, math.min(#self.standingRows, math.floor(room / sizes.row)))
    page, before = self.standingPages:set(self.standingPage, #points, size)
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
    self.standingsEmpty:say(#points == 0 and L.competitionNoScores or nil)
    return Widget.display(header.title), Scaglie.prizeLine(prizes) or ""
end

function View:showStage(record, stage, rows, canEdit)
    stage = self.service:view(record, stage)
    if canEdit then
        self.tertiaryAction = function()
            self:open("remove")
        end
        showAction(self.tertiary, L.tournamentRemove, self.tertiaryAction)
        if record.header.placement then
            self.weightAction = function()
                self:open("stage", self.service:setDouble(record, stage.id, not stage.double))
            end
            showAction(
                self.weight,
                stage.double and L.tournamentCountNormal or L.tournamentCountDouble,
                self.weightAction
            )
        end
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
                    self:need("editor")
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
    for index, score in ipairs(scores) do
        local rank, meta, points = score.rank, nil, L.competitionPointsValue:format(score.total)
        if places then
            rank = places[score.guid]
            meta = score.total == 1 and L.tournamentRacePointsOne
                or L.tournamentRacePoints:format(score.total)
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
    local style, caption = stageState(stage)
    return Widget.display(stage.title), stageMeta(stage), style, caption
end

function View:showMember(record, rows)
    local stages = self.service:stages(record, self.first, self.finish)
    local _, byMember = self.service:standings(record, stages)
    local member = byMember[self.memberID]
    local best = 0
    for _, score in pairs(member and member.stages or {}) do
        best = math.max(best, score)
    end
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
                    points = L.competitionPointsValue:format(score),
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
    return self:member(self.memberID),
        not member and L.competitionNoScores
            or member.total == 1 and L.tournamentPointsOne
            or L.tournamentPoints:format(member.total)
end

--- Places one action button at the right of the banner, or more in a row under
--- it, so that the cup stays in sight; then the title and, below, the chips
--- that fit with the prizes after them. Returns the height of the row.
--- `beside` puts the row in the line of the back link instead: a low window
--- needs its height for the stages.
function View:layoutActions(width, low, beside)
    local shown, total = {}, 0
    for _, control in ipairs({
        self.bannerNew,
        self.primary,
        self.secondary,
        self.weight,
        self.tertiary,
        self.adjust,
        self.edit,
        self.delete,
    }) do
        if control:IsShown() then
            shown[#shown + 1] = control
            total = total + control:GetWidth()
        end
    end
    local used, under = 12, 0
    if #shown > 1 then
        under = beside and 0 or 30 + 8
        local gap = beside and 6 or 8
        local free = beside and width - BACK_LINK or width
        -- In a narrow window each one in proportion to its caption, so that
        -- none is cut.
        local scale = math.min(1, (free - gap * (#shown - 1)) / total)
        local x = 0
        for _, control in ipairs(shown) do
            local size = math.floor(control:GetWidth() * scale)
            control:ClearAllPoints()
            control:SetSize(size, 30)
            if beside then
                control:SetPoint("TOPRIGHT", self.backButton:GetParent(), "TOPRIGHT", -x, 0)
            else
                control:SetPoint("TOPRIGHT", self.header, "BOTTOMRIGHT", -x, -8)
            end
            x = x + size + gap
        end
    elseif shown[1] then
        shown[1]:ClearAllPoints()
        shown[1]:SetHeight(32)
        shown[1]:SetPoint("RIGHT", -used, 0)
        used = used + shown[1]:GetWidth() + 8
    end
    local room = math.max(80, width - used - 24)
    self.kicker:SetShown(not low)
    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", 16, low and -8 or -24)
    self.title:SetWidth(room)
    local x, y = 16, low and -34 or -55
    for index, chip in ipairs(self.chips) do
        if chip:IsShown() then
            -- The first chip always shows; the others leave when short.
            if index > 1 and x - 16 + chip:GetWidth() > room then
                chip:Hide()
            else
                chip:ClearAllPoints()
                chip:SetPoint("TOPLEFT", x, y)
                x = x + chip:GetWidth() + 6
            end
        end
    end
    local left = room - (x - 16) - 6
    self.summary:ClearAllPoints()
    self.summary:SetPoint("TOPLEFT", x + (x > 16 and 6 or 0), y - 4)
    self.summary:SetWidth(math.max(1, left))
    self.summary:SetShown(left >= math.min(110, math.ceil(Theme.textWidth(self.summary, 6))))
    return under
end

function View:refreshContent(record, at)
    local screen, rows = self.screen, {}
    local canEdit = record and self.service:canEdit(record, true)
    local title, summary, chipStyle, chipText = "", ""
    local width, height = self:size()
    local listed = screen == "list"
    local board = screen == "board"
    -- The date filters share the back link row when there is room.
    local inline = width >= FILTERS + 140
    local bannerTop = (board and not inline) and -76 or -38
    local low = height < 420
    local top = bannerTop - (low and LOW_BANNER or BANNER) - sizes.gap
    -- No room under the band: a new tournament then starts from the list.
    local beside = board and low and not inline
    self.header:SetHeight(low and LOW_BANNER or BANNER)
    self.backButton:SetShown(not listed)
    self.backButton.trail:SetShown(not listed and not beside)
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
    self.weight:Hide()
    self.edit:SetShown(board and canEdit == true)
    self.adjust:SetShown(board and self.core.competitions.adjustments:canAdjust())
    self.delete:SetShown(board and self.core.competitions.removals:canRemove("T", self.key))
    for _, control in ipairs({ self.adjust, self.edit, self.delete, self.bannerNew }) do
        control:SetWidth(math.max(100, math.ceil(Theme.textWidth(control.label, 7)) + 28))
    end
    self.bannerNew:SetShown(board and not beside and self.core.competitions:canCreate(true) == true)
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
            local state = header.closed and { "gold", L.tournamentClosed }
                or at < header.first and { "sky", L.tournamentScheduled }
                or at < header.finish and { "green", L.competitionStateLive }
                or { "grey", L.tournamentProvisional }
            rows[#rows + 1] = {
                action = function()
                    self:select(row)
                end,
                card = {
                    file = addon.Art.picture("EventTrophy"),
                    title = Widget.display(header.title),
                    meta = L.tournamentDateRange:format(shortDay(header.first), shortDay(header.finish - 1)),
                    extra = Scaglie.prizeLine(header.prizes),
                    chips = { state },
                },
            }
        end
        Theme.setText(self.listPanel.title, L.tournaments)
        self.listEmpty:say(#rows == 0 and L.tournamentEmpty or nil, L.tournamentEmptyHint)
    elseif board or screen == "member" then
        Theme.setTrail(self.backButton, L.tournaments)
        if board then
            -- A tournament without stages has nothing to conclude.
            if canEdit and next(record.header.stages) and at >= record.header.first then
                self.primaryAction = function()
                    self:open("close")
                end
                showAction(self.primary, L.tournamentClose, self.primaryAction)
                Theme.styleButton(self.primary, "secondary")
            end
            -- The row of actions first: the panels start under it.
            title, summary =
                self:refreshBoard(record, at, top - self:layoutActions(width, low, beside), width, height)
        else
            title, summary = self:showMember(record, rows)
            Theme.setText(self.listPanel.title, L.tournamentStages)
        end
    elseif screen == "sources" then
        title, summary = L.tournamentLink, Widget.display(record.header.title)
        Theme.setTrail(self.backButton, Widget.display(record.header.title))
        for _, row in ipairs(self.service:sources(record)) do
            rows[#rows + 1] = {
                action = function()
                    local status = self.service:addStage(record, nil, nil, row.key)
                    self:open("board", status)
                end,
                card = {
                    file = addon.Art.competitionPicture(row.kind),
                    title = Widget.display(row.title),
                    meta = Date.formatRome(row.start),
                    chips = L.competitionKinds[row.kind] and { { "grey", L.competitionKinds[row.kind] } }
                        or nil,
                },
            }
        end
        Theme.setText(self.listPanel.title, L.competitions)
        self.listEmpty:say(#rows == 0 and L.tournamentNoSources or nil)
    elseif screen == "stage" then
        Theme.setTrail(self.backButton, Widget.display(record.header.title))
        title, summary, chipStyle, chipText =
            self:showStage(record, record.stages[self.stageID], rows, canEdit)
        Theme.styleButton(self.primary, "primary")
        Theme.setText(self.listPanel.title, L.tournamentStandings)
        self.listEmpty:say(#rows == 0 and L.competitionNoScores or nil)
    end
    if screen == "member" then
        self.listEmpty:say(#rows == 0 and L.competitionNoScores or nil)
    end
    -- One chip for a stage state, then its meta line after the chips.
    if chipText then
        Theme.setChip(self.chips[1], chipStyle, chipText)
        self.chips[1]:Show()
    end
    Theme.setText(self.kicker, listed and "" or L.tournamentKicker)
    Theme.setText(self.title, title)
    Theme.setText(self.summary, summary)
    top = top - self:layoutActions(width, low, beside)
    if not board then
        self:showRows(rows, listed and -44 or top, height, listed or screen == "sources")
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
        self:showBuilt(nil)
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
        -- Whoever manages the tournament may move its dates while it is open here.
        local header = record.header
        if self.shownFirst ~= header.first or self.shownFinish ~= header.finish then
            self:showAllDates(header)
        end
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
    local adjusting = self.screen == "adjustment"
    if adjusting and not self.adjustment:refresh(self:size()) then
        self.screen, adjusting = "board", false
    end
    if self.adjustment and not adjusting then
        -- Its list of members too, which stands over the page.
        self.adjustment:close()
    end
    local editing = editorTitles[self.screen] ~= nil
    self.content:SetShown(not editing and not adjusting)
    self:showBuilt(editing and "editor" or adjusting and "adjustment" or nil)
    if editing then
        self:refreshEditor()
    elseif not adjusting then
        self:refreshContent(record, at)
    end
    Theme.setText(self.status, L[self.message] or "")
end
