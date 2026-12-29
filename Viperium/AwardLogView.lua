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
        local query = addon.NameCatalog.key(text)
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
        label:SetText(text)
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
    self.facts = addon.Facts.new(content)
    self.facts:SetPoint("TOPLEFT")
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

-- What happened to the points of a line, when it is not a result.
local function stepFacts(self, step, race, facts)
    local labels, when = L.awardLogFacts, Date.formatRome
    if step.what ~= "award" then
        facts[#facts + 1] = {
            L.awardLogSteps[step.what],
            when(step.at),
            detail = step.by
                and (step.late and L.awardLogReceived or L.awardLogBy):format(self:named(step.by)),
        }
        if step.what == "recount" and step.cause then
            facts[#facts + 1] = L.awardLogRecount:format(display(step.cause))
        end
    end
    if step.hand then
        local amounts = decided(step.hand)
        if step.hand.op == "J" and step.hand.team > 0 then
            amounts = L.competitionTeam:format(step.hand.team) .. (amounts ~= "" and ", " .. amounts or "")
        end
        if amounts ~= "" then
            facts[#facts + 1] = { labels.amount, amounts }
        end
        facts[#facts + 1] = { labels.reason, display(step.hand.reason) }
        if step.uncounted then
            facts[#facts + 1] = race.kind == "tournament" and L.awardLogUncountedTournament
                or L.awardLogUncounted
        end
    end
end

-- Who organised the race and how it ended.
local function raceFacts(self, race, facts)
    local labels, when = L.awardLogFacts, Date.formatRome
    local tournament = race.kind == "tournament"
    facts[#facts + 1] = { title = tournament and labels.tournament or labels.race }
    if race.owner then
        facts[#facts + 1] = { labels.owner, self:named(race.owner) }
    end
    if not race.at then
        facts[#facts + 1] = tournament and L.awardLogOpenTournament or L.awardLogOpen
        return
    end
    facts[#facts + 1] = {
        labels.closed,
        when(race.at),
        detail = race.by and (race.late and L.awardLogReceived or L.awardLogBy):format(self:named(race.by))
            or L.awardLogClosedUnknown,
    }
    if race.tie then
        facts[#facts + 1] = {
            labels.tie,
            addon.isGUID(race.tie) and self:named(race.tie) or L.competitionTeam:format(race.tie),
            detail = L.awardLogTie,
        }
    end
    if race.reason then
        facts[#facts + 1] = { labels.note, display(race.reason) }
    end
end

-- Where the points come from: readings of the game, entries by hand, stages.
local function pointFacts(self, race, step, facts)
    local labels, when = L.awardLogFacts, Date.formatRome
    local found = self.log:evidence(race, self.guid)
    if race.pointless or not found then
        facts[#facts + 1] = race.pointless and L.awardLogPointless or L.awardLogNoEvidence
        return
    end
    local rows = {}
    if found.auto then
        local results = found.auto[1]
        rows[1] = {
            labels.auto,
            L.awardLogTotals:format(signed(found.auto[2])),
            detail = results == 1 and L.awardLogAutoOne or L.awardLogAuto:format(results),
        }
    end
    for index, entry in ipairs(found.entries) do
        -- The last one takes the line that would count it alone.
        if index > DETAIL_LINES and #found.entries > DETAIL_LINES + 1 then
            rows[#rows + 1] = L.awardLogMore:format(#found.entries - DETAIL_LINES)
            break
        end
        local detail = L.awardLogByAt:format(self:named(entry.actor), when(entry.at))
        if entry.opponent then
            detail = detail .. "\n" .. L.awardLogAgainst:format(self:named(entry.opponent))
        end
        if entry.reason and entry.reason ~= "" then
            detail = detail .. "\n" .. display(entry.reason)
        end
        rows[#rows + 1] = {
            entry.source == "C" and labels.correction or labels.manual,
            L.awardLogTotals:format(signed(entry.delta)),
            detail = detail,
        }
    end
    for _, hand in ipairs(step.what == "award" and found.hands or {}) do
        rows[#rows + 1] = {
            labels.manual,
            decided(hand),
            detail = L.awardLogByAt:format(self:named(hand.actor), when(hand.at)) .. "\n" .. display(
                hand.reason
            ),
        }
    end
    for _, stage in ipairs(found.stages) do
        rows[#rows + 1] = {
            L.awardLogStage:format(display(stage.title)),
            L.awardLogTournamentPoints:format(signed(stage.points)),
            detail = stage.manual and L.awardLogStageManual or nil,
        }
    end
    if rows[1] then
        facts[#facts + 1] = { title = labels.points }
    end
    for _, row in ipairs(rows) do
        facts[#facts + 1] = row
    end
end

-- What the chosen line rests on (list of Facts).
function View:explain(row)
    local facts = {}
    stepFacts(self, row.step, row.race, facts)
    if addon.Adjustments.direct(row.step.hand and row.step.hand.kind, row.race.key) then
        return facts
    end
    raceFacts(self, row.race, facts)
    if row.race.at then
        pointFacts(self, row.race, row.step, facts)
    end
    return facts
end

function View:refreshPeople(room)
    local all, list = self.log:characters(), {}
    for _, person in ipairs(all) do
        if
            self.query == ""
            or (person.name and addon.NameCatalog.key(person.name):find(self.query, 1, true) ~= nil)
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
local harmless = { award = true, given = true, enrolled = true }

--- `quiet` marks the refresh of every half second.
function View:refresh(quiet)
    if not self.log:canView() then
        -- The page is the administrator's: UI.lua closes it when the access is
        -- gone, and keeps it while the client reads the roster again.
        return
    end
    if addon.PageParts.settled(self, self.core.platform:serverTime(), quiet) then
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
                    harmless[row.step.what] and colors.muted or row == chosen and colors.text or colors.danger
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
        self.facts:setFacts(self:explain(chosen))
        local text = self.facts:arrange(inner) + 4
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
