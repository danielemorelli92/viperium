local _, addon = ...
-- The page Tornei, one class in several files that load in the order of
-- Viperium.toc: the page itself with the band on top, its actions and its dates
-- (this one), the board, the screens that are one list, and the form.
-- `View.ui` holds the helpers that they share.
local L, Widget, Model = addon.L, addon.Widgets, addon.TournamentModel
local Theme, PageParts, DatePicker = addon.Theme, addon.PageParts, addon.DatePicker
local Words = addon.CalendarWords
local colors, sizes = Theme.colors, Theme.sizes
local View = {}
View.__index = View
addon.TournamentView = View

-- The header band, and its height in a low window; the width of the dates.
local BANNER, LOW_BANNER, FILTERS = 88, 62, 492
-- Width kept for the back link when the actions share its line.
local BACK_LINK = 134

local function panel(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    return frame
end

-- "1 dic – 7 dic": the days of a tournament.
local function period(header)
    return L.tournamentDateRange:format(Words.dayMonth(header.first), Words.dayMonth(header.finish - 1))
end

-- The state of a stage as a chip: its style and its text.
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

-- The line of a stage: its day, where its points come from, whether it counts
-- double.
local function stageMeta(stage)
    local kind = stage.void == "cancelled" and L.tournamentStageCancelledShort
        or stage.void == "outside" and L.tournamentStageOutsideShort
        or stage.source and L.tournamentStageLinked
        or L.tournamentStageManual
    return Words.shortDay(stage.start)
        .. " · "
        .. kind
        .. (stage.double and " · " .. L.tournamentStageDouble or "")
end

-- Shows an action of the band, as wide as its caption, or hides it.
local function showAction(control, text, action)
    control:SetShown(action ~= nil)
    if text then
        Theme.setText(control, text)
        control:SetWidth(math.max(100, math.ceil(Theme.textWidth(control.label, 7)) + 28))
    end
end

View.ui = {
    panel = panel,
    period = period,
    stageState = stageState,
    stageMeta = stageMeta,
    showAction = showAction,
}

--- `class` is the page of who plays with the joystick, made on this one.
function View.new(core, parent, heading, class)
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
    }, class or View)
    self.dates = DatePicker.new(pane, core.platform)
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

--- The room of the page, in whole units.
function View:size()
    local width, height = PageParts.size(self)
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
    return Theme.classColor(member and member.classID)
end

function View:member(guid)
    local member = self.core.roster.members[guid]
    return Widget.memberName(member)
end

-- The tournament banner: kicker, title, then chips and prizes over the
-- picture of the cup; the actions on the right.
function View:buildHeader(frame)
    self.backButton = Theme.pageBack(frame, L.calendarBack, function()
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
    through:SetPoint("LEFT", 156, 0)
    through:SetText(L.tournamentThrough)
    self.filterFinish = self.dates:field(filters, 176, 0)
    local apply = Theme.actionButton(filters, "secondary", L.tournamentFilter, 70, function()
        self:applyDates(false)
    end, 30)
    apply:SetPoint("LEFT", 306, 0)
    local all = Theme.actionButton(filters, "secondary", L.tournamentAllDates, 110, function()
        self:applyDates(true)
    end, 30)
    all:SetPoint("LEFT", apply, "RIGHT", 6, 0)
end

-- Page controls of a list, whose page is `self[key]`.
function View:pagesOf(parent, key)
    return PageParts.pager(parent, function(step)
        self[key] = self[key] + step
        self.lastDraw = nil
        self:refresh()
    end)
end

function View:buildContent()
    local frame = self.content
    self:buildHeader(frame)
    self:buildFilters(frame)
    self:buildStages(frame)
    self:buildStandings(frame)
    self:buildList(frame)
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

--- Places one action button at the right of the banner, or more in a row under
--- it, so that the cup stays in sight; then the title and, below, the chips
--- that fit with the prizes after them. Returns the height of the row.
--- `room` is that of placeBand; with `beside` the row stands in the line of the
--- back link instead: a low window needs its height for the stages.
function View:layoutActions(room)
    local width, low, beside = room.width, room.low, room.beside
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
    local free = math.max(80, width - used - 24)
    self.kicker:SetShown(not low)
    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", 16, low and -8 or -24)
    self.title:SetWidth(free)
    local x, y = 16, low and -34 or -55
    for index, chip in ipairs(self.chips) do
        if chip:IsShown() then
            -- The first chip always shows; the others leave when short.
            if index > 1 and x - 16 + chip:GetWidth() > free then
                chip:Hide()
            else
                chip:ClearAllPoints()
                chip:SetPoint("TOPLEFT", x, y)
                x = x + chip:GetWidth() + 6
            end
        end
    end
    local left = free - (x - 16) - 6
    self.summary:ClearAllPoints()
    self.summary:SetPoint("TOPLEFT", x + (x > 16 and 6 or 0), y - 4)
    self.summary:SetWidth(math.max(1, left))
    self.summary:SetShown(left >= math.min(110, math.ceil(Theme.textWidth(self.summary, 6))))
    return under
end

--- Places what stands over the content of the open screen: the way back, the
--- band of the tournament and the dates. Returns the room of the page: its size,
--- where the content begins (`top`), whether the window is `low` and whether the
--- actions share the line of the way back (`beside`).
function View:placeBand()
    local listed, board = self.screen == "list", self.screen == "board"
    local width, height = self:size()
    -- The date filters share the back link row when there is room.
    local inline = width >= FILTERS + 140
    local bannerTop = (board and not inline) and -76 or -38
    local low = height < 420
    -- No room under the band: a new tournament then starts from the list.
    local beside = board and low and not inline
    self.header:SetHeight(low and LOW_BANNER or BANNER)
    self.header:ClearAllPoints()
    self.header:SetPoint("TOPLEFT", 0, bannerTop)
    self.header:SetPoint("TOPRIGHT", 0, bannerTop)
    self.header:SetShown(not listed)
    Theme.showBack(self.backButton, not listed)
    self.backButton.trail:SetShown(not listed and not beside)
    self.filters:SetShown(board)
    self.filters:ClearAllPoints()
    if inline then
        self.filters:SetPoint("TOPRIGHT")
    else
        self.filters:SetPoint("TOPLEFT", 0, -38)
    end
    return {
        width = width,
        height = height,
        top = bannerTop - (low and LOW_BANNER or BANNER) - sizes.gap,
        low = low,
        beside = beside,
    }
end

--- The actions of the list and of the board. Those of a stage, and the closing,
--- are offered by their screens.
function View:offerActions(canEdit, beside)
    local listed, board = self.screen == "list", self.screen == "board"
    local competitions = self.core.competitions
    local creates = competitions:canCreate(true) == true
    self.new:SetShown(listed and creates)
    self.new:ClearAllPoints()
    self.new:SetPoint("TOPRIGHT")
    for _, control in ipairs({ self.primary, self.secondary, self.tertiary, self.weight }) do
        control:Hide()
    end
    self.edit:SetShown(board and canEdit == true)
    self.adjust:SetShown(board and competitions.adjustments:canAdjust())
    self.delete:SetShown(board and competitions.removals:canRemove("T", self.key))
    for _, control in ipairs({ self.adjust, self.edit, self.delete, self.bannerNew }) do
        control:SetWidth(math.max(100, math.ceil(Theme.textWidth(control.label, 7)) + 28))
    end
    self.bannerNew:SetShown(board and not beside and creates)
end

function View:refreshContent(record, at)
    local screen = self.screen
    local listed, board = screen == "list", screen == "board"
    local canEdit = record and self.service:canEdit(record, true)
    local room = self:placeBand()
    self:offerActions(canEdit, room.beside)
    for _, chip in ipairs(self.chips) do
        chip:Hide()
    end
    self.stagesPanel:SetShown(board)
    self.standingsPanel:SetShown(board)
    self.listPanel:SetShown(not board)
    local content
    if listed then
        content = self:listTournaments(at)
        if not content then
            -- A tournament has been opened instead.
            return
        end
    elseif board then
        content = self:refreshBoard(record, at, canEdit, room)
    elseif screen == "member" then
        content = self:listMember(record)
    elseif screen == "sources" then
        content = self:listSources(record)
    else
        content = self:listStage(record, canEdit)
    end
    if content.chip then
        Theme.setChip(self.chips[1], content.chip[1], content.chip[2])
        self.chips[1]:Show()
    end
    Theme.setText(self.kicker, listed and "" or L.tournamentKicker)
    Theme.setText(self.title, content.title or "")
    Theme.setText(self.summary, content.summary or "")
    -- Once the texts are in: the title and the line under it take what is left.
    local top = room.top - self:layoutActions(room)
    if not board then
        self:showRows(content.rows, listed and -44 or top, room.height, listed or screen == "sources")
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
    local editing = self.editorTitles[self.screen] ~= nil
    self.content:SetShown(not editing and not adjusting)
    self:showBuilt(editing and "editor" or adjusting and "adjustment" or nil)
    if editing then
        self:refreshEditor()
    elseif not adjusting then
        self:refreshContent(record, at)
    end
    -- A key of the texts, or a sentence of its own.
    Theme.setText(self.status, L[self.message] or self.message or "")
end
