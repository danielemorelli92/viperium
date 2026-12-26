local _, addon = ...
-- Tesoro › Registro, for the addon administrator: pick a character, read
-- every credit, correction and withdrawal of points and Scaglie with the
-- balance after it, and below the chosen line who made the race, who closed
-- it and where the points come from. Drawn from AwardLog.lua.
local L, Date = addon.L, addon.CalendarDate
local Theme, Look, Parts = addon.Theme, addon.ScaglieUI, addon.PageParts
local display = addon.Widgets.display
local colors, sizes = Theme.colors, Theme.sizes
local View = {}
View.__index = View
addon.AwardLogView = View

local PERSON_ROW, MOVE_ROW, FOOT, SEARCH = 40, 44, 34, 38
local MAX_PEOPLE, MAX_MOVES, DETAIL_LINES = 18, 14, 60
local COLUMN = 74

local function signed(value)
    return (value < 0 and "-" or "+") .. Look.amount(math.abs(value))
end

local balance = Look.signed

-- Page controls in the lower right corner of a panel, for `view[field]`.
local function pager(view, parent, field)
    local controls = { field = field }
    local function step(by)
        return function()
            view[field] = view[field] + by
            if field == "movesPage" then
                view.chosen = nil
            end
            view:refresh()
        end
    end
    controls.next = Theme.actionButton(parent, "secondary", "›", 30, step(1), 26)
    controls.next:SetPoint("BOTTOMRIGHT")
    controls.prev = Theme.actionButton(parent, "secondary", "‹", 30, step(-1), 26)
    controls.prev:SetPoint("RIGHT", controls.next, "LEFT", -4, 0)
    controls.count = Theme.text(parent, "meta", colors.muted)
    controls.count:SetPoint("RIGHT", controls.prev, "LEFT", -8, 0)
    return controls
end

-- How many rows of `height` fit in `room`, and the first one to draw.
local function paginate(view, controls, total, room, height, limit)
    local size = math.floor(room / height)
    if total > size then
        size = math.floor((room - FOOT) / height)
    end
    size = math.max(1, math.min(limit, size))
    local pages = math.max(1, math.ceil(total / size))
    local page = math.max(1, math.min(view[controls.field], pages))
    view[controls.field] = page
    controls.prev:SetShown(pages > 1)
    controls.next:SetShown(pages > 1)
    controls.prev:SetEnabled(page > 1)
    controls.next:SetEnabled(page < pages)
    Theme.setText(controls.count, pages > 1 and ("%d / %d"):format(page, pages) or "")
    return (page - 1) * size, size
end

function View.new(core, parent, heading)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint(
        "BOTTOMRIGHT",
        parent,
        "BOTTOMRIGHT",
        -sizes.padX - sizes.frame,
        sizes.frame + sizes.padBottom
    )
    local self = setmetatable({
        core = core,
        log = core.awardLog,
        parent = parent,
        pane = pane,
        peoplePage = 1,
        movesPage = 1,
        query = "",
    }, View)
    self:buildPeople(pane)
    self:buildMoves(pane)
    self:buildDetail(pane)
    return self
end

function View:buildPeople(pane)
    local panel = Theme.panel(pane, L.awardLogCharacters)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMLEFT")
    self.people = panel
    local search = Theme.input(panel.body, 100, 48, 28)
    search:SetPoint("TOPLEFT")
    search:SetPoint("TOPRIGHT")
    local hint = Theme.text(search, "meta", colors.muted)
    hint:SetPoint("LEFT", 9, 0)
    hint:SetPoint("RIGHT", -6, 0)
    hint:SetWordWrap(false)
    hint:SetText(L.awardLogSearch)
    search:SetScript("OnTextChanged", function(control)
        local text = control:GetText() or ""
        hint:SetShown(text == "")
        local query = addon.asciiLower(addon.trim(text))
        if query ~= self.query then
            self.query, self.peoplePage = query, 1
            self:refresh()
        end
    end)
    self.search = search
    self.peopleRows = {}
    for index = 1, MAX_PEOPLE do
        local row
        row = Theme.tableRow(panel.body, function()
            self:choose(row.guid)
        end)
        row:SetHeight(PERSON_ROW)
        local top = -SEARCH - (index - 1) * PERSON_ROW
        row:SetPoint("TOPLEFT", -sizes.panelPadding + 1, top)
        row:SetPoint("TOPRIGHT", sizes.panelPadding - 1, top)
        row.name = Theme.text(row, "body", colors.text)
        row.name:SetPoint("TOPLEFT", sizes.panelPadding, -5)
        row.name:SetPoint("RIGHT", -8, 0)
        row.name:SetWordWrap(false)
        row.meta = Theme.text(row, "meta", colors.muted)
        row.meta:SetPoint("TOPLEFT", sizes.panelPadding, -22)
        row.meta:SetPoint("RIGHT", -8, 0)
        row.meta:SetWordWrap(false)
        self.peopleRows[index] = row
    end
    self.peopleEmpty = Parts.notice(panel.body, "treasury", SEARCH)
    self.peoplePages = pager(self, panel.body, "peoplePage")
end

function View:buildMoves(pane)
    local panel = Theme.panel(pane, "")
    panel:SetPoint("TOPRIGHT")
    panel.title:SetPoint("RIGHT", panel.count, "LEFT", -8, 0)
    panel.title:SetWordWrap(false)
    self.moves = panel
    local header = Theme.tableHeader(panel)
    header:SetPoint("TOPLEFT", panel.header, "BOTTOMLEFT")
    header:SetPoint("TOPRIGHT", panel.header, "BOTTOMRIGHT")
    self.captions = {}
    local function caption(text, right)
        local label = Theme.text(header, "label", colors.muted)
        label:SetText(text:upper())
        label:SetWordWrap(false)
        if right then
            label:SetPoint("RIGHT", -right, 0)
            label:SetJustifyH("RIGHT")
        else
            label:SetPoint("LEFT", sizes.panelPadding, 0)
        end
        return label
    end
    local edge = sizes.panelPadding
    caption(L.awardLogMovement)
    caption(L.awardLogTotal, edge)
    caption(L.awardLogScaglie, edge + COLUMN)
    self.pointsCaption = caption(L.awardLogPoints, edge + 2 * COLUMN)
    self.moveRows = {}
    for index = 1, MAX_MOVES do
        local row
        row = Theme.tableRow(panel, function()
            self.chosen = row.key
            self:refresh()
        end)
        row:SetHeight(MOVE_ROW)
        row:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -(index - 1) * MOVE_ROW)
        row:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -(index - 1) * MOVE_ROW)
        row.title = Theme.text(row, "body", colors.text)
        row.title:SetPoint("TOPLEFT", sizes.panelPadding, -7)
        row.title:SetPoint("RIGHT", -(edge + 3 * COLUMN), 0)
        row.title:SetWordWrap(false)
        row.meta = Theme.text(row, "meta", colors.muted)
        row.meta:SetPoint("TOPLEFT", sizes.panelPadding, -25)
        row.meta:SetPoint("RIGHT", -(edge + 3 * COLUMN), 0)
        row.meta:SetWordWrap(false)
        local function amount(right, y)
            local text = Theme.text(row, y and "meta" or "body", y and colors.muted or colors.text)
            text:SetPoint(y and "TOPRIGHT" or "RIGHT", -right, y or 0)
            text:SetWidth(COLUMN - 6)
            text:SetJustifyH("RIGHT")
            text:SetWordWrap(false)
            return text
        end
        row.total = amount(edge, -25)
        row.totalScaglie = amount(edge, -8)
        row.totalScaglie:SetTextColor(unpack(colors.goldBright))
        row.scaglie = amount(edge + COLUMN)
        row.points = amount(edge + 2 * COLUMN)
        self.moveRows[index] = row
    end
    self.movesEmpty = Parts.notice(panel.body, "treasury")
    self.movesPages = pager(self, panel.body, "movesPage")
end

function View:buildDetail(pane)
    local panel, content = Theme.scrollPanel(pane, "")
    panel:SetPoint("BOTTOMRIGHT")
    panel.title:SetPoint("RIGHT", -sizes.panelPadding, 0)
    panel.title:SetWordWrap(false)
    Theme.styleScrollBar(panel.scroll)
    self.detail = panel
    self.detailText = Theme.text(content, "body", colors.text)
    self.detailText:SetPoint("TOPLEFT")
    self.detailText:SetJustifyV("TOP")
    self.detailText:SetWordWrap(true)
    self.detailText:SetSpacing(5)
end

-- A narrow panel has the points under the Scaglie, as in the balance.
function View:layoutColumns(width)
    local narrow = width < 400
    if self.narrow == narrow then
        return
    end
    self.narrow = narrow
    local edge = sizes.panelPadding
    self.pointsCaption:SetShown(not narrow)
    for _, row in ipairs(self.moveRows) do
        local left = -(edge + (narrow and 2 or 3) * COLUMN)
        for _, region in ipairs({ row.title, row.meta }) do
            region:SetPoint("RIGHT", left, 0)
        end
        for _, region in ipairs({ row.scaglie, row.points }) do
            region:ClearAllPoints()
        end
        if narrow then
            row.scaglie:SetPoint("TOPRIGHT", -(edge + COLUMN), -8)
            row.points:SetPoint("TOPRIGHT", -(edge + COLUMN), -25)
        else
            row.scaglie:SetPoint("RIGHT", -(edge + COLUMN), 0)
            row.points:SetPoint("RIGHT", -(edge + 2 * COLUMN), 0)
        end
        Theme.font(row.points, narrow and "meta" or "body")
    end
end

function View:choose(guid)
    if self.guid ~= guid then
        self.guid, self.movesPage, self.chosen = guid, 1, nil
        self:refresh()
    end
end

function View:named(guid)
    local name = self.log:name(guid)
    return name and display(name) or L.awardLogUnknown
end

-- What somebody decided by hand: "+20 pt, +50 Scaglie", or nothing for an
-- enrolment.
local function decided(hand)
    local parts = {}
    if hand.points ~= 0 then
        parts[1] = (hand.kind == "T" and L.awardLogTournamentPoints or L.awardLogTotals):format(
            signed(hand.points)
        )
    end
    if hand.scaglie ~= 0 then
        parts[#parts + 1] = L.awardLogScaglieAmount:format(signed(hand.scaglie))
    end
    return table.concat(parts, ", ")
end

-- What the chosen line rests on, one sentence for each fact.
function View:explain(row)
    local race, step, lines = row.race, row.step, {}
    local function say(text, ...)
        lines[#lines + 1] = text:format(...)
    end
    local tournament = race.kind == "tournament"
    local when = Date.formatRome
    -- First what happened to the points of this line, when it is not a result.
    if step.what ~= "award" then
        local label = L.awardLogSteps[step.what]
        if step.by then
            say(
                step.late and L.awardLogStepReceived or L.awardLogStepBy,
                label,
                when(step.at),
                self:named(step.by)
            )
        else
            say(L.awardLogStep, label, when(step.at))
        end
        if step.what == "recount" and step.cause then
            say(L.awardLogRecount, display(step.cause))
        end
    end
    if step.hand then
        local amounts = decided(step.hand)
        if amounts ~= "" then
            say("%s", amounts)
        end
        if step.hand.op == "J" and step.hand.team > 0 then
            say("%s", L.competitionTeam:format(step.hand.team))
        end
        say(L.awardLogReason, display(step.hand.reason))
        if step.uncounted then
            say(tournament and L.awardLogUncountedTournament or L.awardLogUncounted)
        end
    end
    if addon.Adjustments.direct(step.hand and step.hand.kind, race.key) then
        return table.concat(lines, "\n")
    end
    if race.owner then
        say(tournament and L.awardLogOwnerTournament or L.awardLogOwner, self:named(race.owner))
    end
    if not race.at then
        say(tournament and L.awardLogOpenTournament or L.awardLogOpen)
        return table.concat(lines, "\n")
    elseif not race.by then
        say(L.awardLogClosedUnknown, when(race.at))
    elseif race.late then
        say(
            tournament and L.awardLogReceivedTournament or L.awardLogReceived,
            when(race.at),
            self:named(race.by)
        )
    else
        say(tournament and L.awardLogClosedTournament or L.awardLogClosed, self:named(race.by), when(race.at))
    end
    if race.tie then
        say(
            L.awardLogTie,
            addon.isGUID(race.tie) and self:named(race.tie) or L.competitionTeam:format(race.tie)
        )
    end
    if race.reason then
        say(L.awardLogNote, display(race.reason))
    end
    local found = self.log:evidence(race, self.guid)
    if race.pointless then
        say(L.awardLogPointless)
    elseif not found then
        say(L.awardLogNoEvidence)
    else
        if found.auto then
            local results, sum = found.auto[1], signed(found.auto[2])
            if results == 1 then
                say(L.awardLogAutoOne, sum)
            else
                say(L.awardLogAuto, results, sum)
            end
        end
        for index, entry in ipairs(found.entries) do
            if index > DETAIL_LINES then
                say(L.awardLogMore, #found.entries - DETAIL_LINES)
                break
            end
            local text = (entry.source == "C" and L.awardLogCorrection or L.awardLogManual):format(
                self:named(entry.actor),
                when(entry.at),
                signed(entry.delta)
            )
            if entry.opponent then
                text = text .. " " .. L.awardLogAgainst:format(self:named(entry.opponent))
            end
            if entry.reason and entry.reason ~= "" then
                text = text .. " · " .. display(entry.reason)
            end
            lines[#lines + 1] = text
        end
        for _, hand in ipairs(step.what == "award" and found.hands or {}) do
            say(L.awardLogHand, self:named(hand.actor), when(hand.at), decided(hand), display(hand.reason))
        end
        for _, stage in ipairs(found.stages) do
            say(
                stage.manual and L.awardLogStageManual or L.awardLogStage,
                display(stage.title),
                signed(stage.points)
            )
        end
    end
    return table.concat(lines, "\n")
end

function View:refreshPeople(room)
    local all, list = self.log:characters(), {}
    for _, person in ipairs(all) do
        if
            self.query == ""
            or (person.name and addon.asciiLower(person.name):find(self.query, 1, true) ~= nil)
        then
            list[#list + 1] = person
        end
    end
    local known = false
    for _, person in ipairs(list) do
        known = known or person.guid == self.guid
    end
    if not known then
        self.guid, self.movesPage, self.chosen = list[1] and list[1].guid, 1, nil
    end
    local first, size = paginate(self, self.peoplePages, #list, room - SEARCH, PERSON_ROW, MAX_PEOPLE)
    for index, control in ipairs(self.peopleRows) do
        local person = index <= size and list[first + index] or nil
        control:SetShown(person ~= nil)
        if person then
            control.guid = person.guid
            Theme.setText(control.name, person.name and display(person.name) or L.awardLogUnknown)
            Theme.setText(
                control.meta,
                L.awardLogHolds:format(balance(person.points), balance(person.scaglie))
            )
            Theme.stripeRow(control, index)
            Theme.selectRow(control, person.guid == self.guid)
        end
    end
    self.people.count:SetText(#all > 0 and tostring(#all) or "")
    self.peopleEmpty:say(#all > 0 and #list == 0 and L.awardLogNotFound or nil)
    return #all
end

-- `selected` lines have a green ground, where the usual red is hard to read.
local function tint(region, value, unit, selected)
    local loss = selected and colors.text or colors.danger
    region:SetTextColor(unpack(value < 0 and loss or value > 0 and colors.successText or colors.muted))
    Theme.setText(region, value == 0 and "—" or unit and unit:format(signed(value)) or signed(value))
end

-- Steps that take nothing back.
local quiet = { award = true, given = true, enrolled = true }

function View:refresh()
    if not self.log:canView() then
        -- The page is the administrator's: UI.lua closes it when the access is
        -- gone, and keeps it while the client reads the roster again.
        return
    end
    self.log:update()
    local width, height = self.pane:GetWidth(), self.pane:GetHeight()
    if type(width) ~= "number" or width <= 0 then
        width = (self.parent:GetWidth() or sizes.window[1]) - sizes.contentLeft - sizes.padX - sizes.frame
    end
    if type(height) ~= "number" or height <= 0 then
        height = (self.parent:GetHeight() or sizes.window[2]) - sizes.contentTop - 18
    end
    local side = math.max(150, math.min(250, math.floor(width * 0.3)))
    local main = width - side - sizes.gap
    local low = math.max(100, math.min(230, math.floor(height * 0.34)))
    self.people:SetWidth(side)
    self.detail:SetSize(main, low)
    self:layoutColumns(main)
    local frame = sizes.panelHeader + 2 * sizes.panelPadding
    local known = self:refreshPeople(height - frame)
    local rows = self.guid and self.log:movements(self.guid) or {}
    self.moves:SetSize(main, #rows > 0 and height - low - sizes.gap or height)
    Theme.setText(self.moves.title, self.guid and self:named(self.guid) or L.awardLogTitle)
    local last = rows[1]
    Theme.setText(
        self.moves.count,
        last and L.awardLogHolds:format(balance(last.totalPoints), balance(last.totalScaglie)) or ""
    )
    local room = height - low - sizes.gap - sizes.panelHeader - sizes.tableHeader - 6
    local first, size = paginate(self, self.movesPages, #rows, room, MOVE_ROW, MAX_MOVES)
    local chosen
    for _, row in ipairs(rows) do
        row.key = row.id .. "#" .. row.index
        chosen = chosen or (row.key == self.chosen and row or nil)
    end
    chosen = chosen or rows[first + 1]
    for index, control in ipairs(self.moveRows) do
        local row = index <= size and rows[first + index] or nil
        control:SetShown(row ~= nil)
        if row then
            control.key = row.key
            local title = display(row.race.title or "")
            if row.step.what == "award" and row.place then
                title = ("%s · %s"):format(title, L.scagliePlace:format(row.place))
            end
            Theme.setText(control.title, title)
            local meta = ("%s · %s"):format(Date.formatRome(row.at), L.awardLogSteps[row.step.what])
            if row.step.uncounted then
                -- Points that are not in the columns.
                local hand = row.step.hand
                meta = meta
                    .. " · "
                    .. (hand.kind == "T" and L.awardLogTournamentPoints or L.awardLogRacePoints):format(
                        signed(hand.points)
                    )
            end
            Theme.setText(control.meta, meta)
            control.meta:SetTextColor(
                unpack(
                    quiet[row.step.what] and colors.muted or row == chosen and colors.text or colors.danger
                )
            )
            tint(control.points, row.points, self.narrow and L.awardLogTotals or nil, row == chosen)
            tint(control.scaglie, row.scaglie, nil, row == chosen)
            Theme.setText(control.totalScaglie, balance(row.totalScaglie))
            Theme.setText(control.total, L.awardLogTotals:format(balance(row.totalPoints)))
            Theme.stripeRow(control, index)
            Theme.selectRow(control, row == chosen)
        end
    end
    self.movesEmpty:say(#rows == 0 and known == 0 and L.awardLogEmpty or nil, L.awardLogEmptyHint)
    self.detail:SetShown(chosen ~= nil)
    if chosen then
        Theme.setText(self.detail.title, display(chosen.race.title or ""))
        local inner = main - 2 * sizes.panelPadding - 24
        self.detailText:SetWidth(inner)
        Theme.setText(self.detailText, self:explain(chosen))
        local text = math.ceil(self.detailText:GetStringHeight() or 0) + 4
        self.detail.content:SetSize(inner, math.max(1, text))
        if self.detail.scroll.ScrollBar then
            self.detail.scroll.ScrollBar:SetShown(text > low - frame)
        end
        if self.shown ~= chosen.key .. self.guid then
            self.shown = chosen.key .. self.guid
            self.detail.scroll:SetVerticalScroll(0)
        end
    end
end
