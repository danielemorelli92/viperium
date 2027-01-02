local _, addon = ...
-- Gare: the open race under the cards, with its state and its timer, the facts,
-- the notes and the actions on the right and the standings on the left.
local L, Widget, Model = addon.L, addon.Widgets, addon.CompetitionModel
local Theme, PageParts = addon.Theme, addon.PageParts
local colors, sizes = Theme.colors, Theme.sizes
local View = addon.CompetitionView
local ui = View.ui
local panel, enrolled, boardHeight = ui.panel, ui.enrolled, ui.boardHeight

-- The line with the title of the race, its state and its timer.
local detailHead = 46

--- Hours, minutes and seconds.
function ui.clock(seconds)
    seconds = math.max(0, math.floor(seconds))
    return ("%d:%02d:%02d"):format(math.floor(seconds / 3600), math.floor(seconds % 3600 / 60), seconds % 60)
end

-- How the battlegrounds of a race make the score.
local function scoringText(row)
    return row.matches == 1 and L.competitionScoringOne
        or L.competitionScoringFacts[row.scoring]:format(row.matches)
end

function View:buildDetail()
    local frame = panel(self.pane)
    self.detail = frame
    -- Its title, state and kind on the left, the timer on the right.
    local hero = CreateFrame("Frame", nil, frame)
    hero:SetPoint("TOPLEFT")
    hero:SetPoint("TOPRIGHT")
    hero:SetHeight(detailHead)
    hero.top = hero
    self.hero = hero
    self.heroTitle = Theme.text(hero, "page", colors.goldBright)
    self.heroTitle:SetPoint("LEFT")
    self.heroTitle:SetWordWrap(false)
    self.cardChips = {}
    for index = 1, 4 do
        self.cardChips[index] = Theme.chip(hero, "grey", "")
    end
    self.timer = Theme.text(hero, "page", colors.goldBright)
    self.timer:SetPoint("RIGHT")
    self.timer:SetJustifyH("RIGHT")
    self.timerCaption = Theme.text(hero, "body", colors.muted)
    self.timerCaption:SetPoint("RIGHT", self.timer, "LEFT", -10, 0)
    self.timerCaption:SetJustifyH("RIGHT")
    local standings = Theme.panel(frame, L.competitionLive)
    standings:SetPoint("TOPLEFT", hero, "BOTTOMLEFT", 0, -4)
    standings:SetPoint("BOTTOMLEFT", 0, 22)
    self.standings = standings
    standings.title:SetPoint("RIGHT", standings.count, "LEFT", -8, 0)
    standings.title:SetWordWrap(false)
    self.standingRows = {}
    for index = 1, 10 do
        local row = PageParts.standing(standings.body)
        local top = sizes.panelPadding - (index - 1) * 44
        row:SetPoint("TOPLEFT", -sizes.panelPadding + 1, top)
        row:SetPoint("TOPRIGHT", sizes.panelPadding - 1, top)
        self.standingRows[index] = row
    end
    self.standingsEmpty = PageParts.notice(standings.body, "competitions")
    self.resultsButton = Theme.actionButton(standings.body, "secondary", L.competitionResults, 120, function()
        self.audit = false
        self:show("results")
    end, 28)
    self.resultsButton:SetPoint("BOTTOMLEFT")
    -- The competition card: rules, prize, organizer, zone and the actions.
    local card = Theme.panel(frame, L.competitionDetails)
    card:SetPoint("TOPRIGHT", hero, "BOTTOMRIGHT", 0, -4)
    card:SetPoint("BOTTOMRIGHT", 0, 22)
    standings:SetPoint("RIGHT", card, "LEFT", -28, 0)
    self.card = card
    -- The facts scroll above the action buttons when short.
    local scroll = CreateFrame("ScrollFrame", nil, card.body, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT")
    local body = CreateFrame("Frame", nil, scroll)
    body:SetSize(240, 300)
    scroll:SetScrollChild(body)
    self.cardScroll, self.cardInfo = scroll, body
    self.cardFacts = {}
    for index = 1, 6 do
        local key = Theme.text(body, "body", colors.muted)
        local value = Theme.text(body, "body", colors.text)
        value:SetJustifyV("TOP")
        value:SetJustifyH("RIGHT")
        self.cardFacts[index] = { key = key, value = value }
    end
    self.detailText = Theme.text(body, "meta", colors.secondary)
    self.detailText:SetJustifyV("TOP")
    self.detailText:SetWordWrap(true)
    self:buildActions(card.body)
end

-- What an organizer does on a race, always in this order: caption, whether
-- the player can do it now, what it does and whether it deletes.
local management = {
    {
        L.competitionEdit,
        function(view, record)
            return view.service:canEdit(record, true) == true
        end,
        function(view, record)
            view:openForm(record.event, view.key)
        end,
    },
    {
        L.adjust,
        function(view, record)
            return not record.cancelled and view.service.adjustments:canAdjust()
        end,
        function(view)
            view.historyEntry = nil
            view:openAdjustment(view.key)
        end,
    },
    {
        L.eventEndNow,
        function(view, record, at)
            return view.service:canEndNow(record, at, true) == true
        end,
        function(view, record)
            view:askEnd(record)
        end,
    },
    {
        L.competitionDuplicate,
        function(view)
            return view.service:canCreate(true) == true
        end,
        function(view, record)
            view:openForm(record.event)
        end,
    },
    {
        L.eventRemove,
        function(view)
            return view.service.removals:canRemove("C", view.key)
        end,
        function(view)
            view:askRemove(view.key)
        end,
        true,
    },
}

--- The entries of "Gestisci la gara" that the player can use on this race now.
function View:managed(record, at)
    local entries = {}
    for _, entry in ipairs(management) do
        if entry[2](self, record, at) then
            entries[#entries + 1] = entry
        end
    end
    return entries
end

-- The game's own menu, so that it closes with a click elsewhere.
function View:buildManagement(body)
    local menu = addon.ChoiceList.dropdown(body)
    menu:SetSize(130, 30)
    menu:SetDefaultText(L.competitionManage)
    menu:SetupMenu(function(_, root)
        local key, at = self.key, self.core.platform:serverTime()
        local record = self.service:get(key)
        for _, entry in ipairs(record and at and self:managed(record, at) or {}) do
            local caption = entry[4] and Theme.colored(entry[1], colors.dangerText) or entry[1]
            root:CreateButton(caption, function()
                -- With the menu open the page may have moved to another race.
                local current = self.key == key and self.service:get(key)
                if current then
                    entry[3](self, current)
                end
            end)
        end
    end)
    Theme.styleDropdown(menu)
    self.manage = menu
end

--- What a member can do on the race, from the top (layoutActions).
function View:buildActions(body)
    local function action(kind, caption, onClick)
        return Theme.actionButton(body, kind, caption, 130, self:onRecord(onClick), 30)
    end
    self.joinTeam = action("secondary", "", function(record)
        self.team = self.team % record.event.teams + 1
        self:refresh()
    end)
    self.join = action("primary", L.competitionJoin, function(record)
        self:show("detail", self.service:join(record, record.event.teams > 0 and self.team or 0))
    end)
    self.manual = action("secondary", L.competitionRecord, function(record)
        self:openScore(record)
    end)
    self.seal = action("primary", L.competitionSeal, function(record)
        self:beginClosing(record)
    end)
    self.leave = action("secondary", L.competitionLeave, function(record)
        local at = self.core.platform:serverTime()
        if at and at >= record.event.start and self.confirmLeave ~= self.key then
            self.confirmLeave = self.key
            self:show("detail", "competitionLeaveLateHelp")
            return
        end
        self.confirmLeave = nil
        self:show("detail", self.service:leave(record))
    end)
    self:buildManagement(body)
    -- The team and its button share a line.
    self.detailActions =
        { { self.joinTeam, self.join }, { self.manual }, { self.seal }, { self.leave }, { self.manage } }
end

function View:beginClosing(record)
    self:need("final")
    self.finalFields.winner:SetText("")
    self.finalFields.reason:SetText("")
    -- Who still has battlegrounds to play is shown before closing.
    self:show(#Model.unfinished(record) > 0 and "unfinished" or "final")
end

function View:askEnd(record)
    local key = self.key
    self.confirm:ask({
        title = L.eventEndTitle:format(Widget.display(record.event.title)),
        text = L.competitionEndHelp,
        actions = {
            {
                L.eventEndNow,
                "primary",
                function()
                    local status = self.service:endNow(self.service:get(key))
                    self:show("detail", status)
                end,
            },
        },
    })
end

--- Deleting is for the whole guild and final, so it is asked first with what
--- it takes away. The race may be only in the history.
function View:askRemove(key)
    local record = self.service:get(key)
    local result = (self.core.guild.competitionResults or {})[key]
    if not record and not result then
        return
    end
    local text = { L.eventRemoveHelp }
    if result or (record and record.seal) then
        text[2] = L.competitionRemoveAwards
    elseif record and next(record.ledger) then
        text[2] = L.competitionRemoveScores
    end
    if self.service.tournaments:links(key) then
        text[#text + 1] = L.competitionRemoveStage
    end
    local title = record and record.event.title or result.title
    self.confirm:ask({
        title = L.eventRemoveTitle:format(title and Widget.display(title) or L.competitionHistoricTitle),
        text = table.concat(text, "\n\n"),
        actions = {
            {
                L.eventRemove,
                "red",
                function()
                    local screen = self.screen
                    local status = self.service:remove(key)
                    if status == "competitionRemoved" then
                        self.historyEntry = nil
                        screen = screen == "history" and screen or "board"
                    end
                    self:show(screen, status)
                end,
            },
        },
    })
end

--- Lays out the actions from the bottom of the card, each on its line.
--- Returns the height they take.
function View:layoutActions(width)
    local y = 0
    for index = #self.detailActions, 1, -1 do
        local row = {}
        for _, control in ipairs(self.detailActions[index]) do
            if control:IsShown() then
                row[#row + 1] = control
            end
        end
        local size = #row > 1 and math.floor((width - 8) / 2) or width
        for column, control in ipairs(row) do
            control:ClearAllPoints()
            control:SetPoint("BOTTOMLEFT", (column - 1) * (size + 8), y)
            control:SetWidth(size)
        end
        y = y + (#row > 0 and 38 or 0)
    end
    return y
end

-- The width of the card on the right, with the facts and the actions.
local function sideWidth(width)
    return math.max(240, math.min(320, math.floor(width * 0.38)))
end

--- What the parts of the page look at, read once for each drawing.
function View:raceState(record, at)
    local row, me = record.event, self.core.character
    local active = not record.cancelled and not record.seal
    local scores = self.service:canSeeScores(record)
    -- After its time a race with a number of battlegrounds shows how many
    -- members it is waiting for; hidden scores tell only the organizer.
    local waitingFor = active
            and row.matches
            and at >= Model.finish(row)
            and scores
            and Model.unfinished(record)
        or {}
    return {
        record = record,
        event = row,
        at = at,
        active = active,
        joined = record.players[me],
        departed = record.departed and record.departed[me],
        scores = scores,
        waitingFor = waitingFor,
    }
end

--- The time left or, after the end, the members still awaited. Returns the
--- width it takes.
function View:drawTimer(race)
    local row, at, waitingFor = race.event, race.at, race.waitingFor
    local live = race.active and (at < Model.finish(row) or #waitingFor > 0)
    self.timerCaption:SetShown(live)
    self.timer:SetShown(live)
    if #waitingFor > 0 then
        local players = 0
        for _ in pairs(race.record.players) do
            players = players + 1
        end
        Theme.setText(self.timerCaption, L.competitionWaitingFor)
        Theme.setText(self.timer, L.competitionWaitingCount:format(#waitingFor, players))
    elseif live then
        local starting = at < row.start
        Theme.setText(self.timerCaption, starting and L.competitionStartsIn or L.competitionTimeLeft)
        Theme.setText(self.timer, ui.clock((starting and row.start or Model.finish(row)) - at))
    end
    return live and Theme.textWidth(self.timer, 9) + Theme.textWidth(self.timerCaption, 7) + 34 or 0
end

--- The title of the race, then its chips (state, hidden scores, mode and kind)
--- and the timer on the right.
function View:drawTitle(race, width)
    local row, chips = race.event, self.cardChips
    Theme.setText(self.heroTitle, Widget.display(row.title))
    local style, state = self:stage(race.record, race.at)
    Theme.setChip(chips[1], style, state)
    -- Hidden scores stay concealed until the seal reveals the standings.
    local concealed = row.hidden and race.active
    chips[1]:Show()
    chips[2]:SetShown(concealed == true)
    Theme.setChip(chips[2], "grey", L.competitionHidden)
    local mode = row.teams > 0 and L.competitionTeams:format(row.teams) or L.competitionSolo
    Theme.setChip(chips[3], "grey", mode)
    chips[3]:Show()
    Theme.setChip(chips[4], "grey", L.competitionKinds[row.kind])
    chips[4]:Show()
    local timer = self:drawTimer(race)
    -- The state, and that the scores are hidden, always show, and a long title
    -- is cut for them; the other chips leave when they do not fit.
    local kept = chips[1]:GetWidth() + (concealed and chips[2]:GetWidth() + 6 or 0) + 14
    self.heroTitle:SetWidth(0)
    local titleWidth = math.min(math.ceil(Theme.textWidth(self.heroTitle, 10)) + 2, width - timer - kept)
    self.heroTitle:SetWidth(math.max(60, titleWidth))
    local x, room = titleWidth + 14, width - timer
    for index, chip in ipairs(chips) do
        if chip:IsShown() and index > 2 and x + chip:GetWidth() > room then
            chip:Hide()
        end
        if chip:IsShown() then
            chip:ClearAllPoints()
            chip:SetPoint("LEFT", self.hero, "LEFT", x, 0)
            x = x + chip:GetWidth() + 6
        end
    end
end

--- The facts of a race: { name, text, lines of the text }.
function View:raceFacts(row)
    local rules = {}
    for index, rule in ipairs(row.rules) do
        -- A fifth rule takes the line that would say "+1".
        if index > 4 and #row.rules > 5 then
            rules[#rules + 1] = L.competitionMoreRules:format(#row.rules - 4)
            break
        end
        rules[#rules + 1] =
            L.lootItemScore:format(Widget.display(self.rules:name(row.kind, rule.id, index)), rule.points)
    end
    local facts = { { L.competitionRulesCaption, table.concat(rules, "\n"), #rules } }
    if row.matches then
        facts[#facts + 1] = { L.competitionScoring, scoringText(row), 1 }
    end
    local prizes = { addon.ScaglieUI.prizeLine(row.prizes) }
    if row.prize ~= "" then
        prizes[#prizes + 1] = (#prizes > 0 and L.scaglieOtherPrize or "%s"):format(Widget.display(row.prize))
    end
    if #prizes > 0 then
        facts[#facts + 1] = { L.competitionPrizeCaption, table.concat(prizes, "\n"), #prizes }
    end
    facts[#facts + 1] = { L.competitionOrganizerCaption, self:member(row.owner), 1 }
    facts[#facts + 1] = { L.competitionZoneCaption, Widget.display(self:zoneName(row.zone, row.kind)), 1 }
    if row.minimum > 0 or row.maximum > 0 then
        facts[#facts + 1] = {
            L.calendarFactLevel,
            ("%s–%s"):format(
                row.minimum > 0 and row.minimum or "1",
                row.maximum > 0 and row.maximum or "—"
            ),
            1,
        }
    end
    return facts
end

--- What matters to the member, one short line each.
function View:raceNotes(race)
    local record, row, at, lines = race.record, race.event, race.at, {}
    local joined, departed = race.joined, race.departed
    if departed and departed.forced and race.active then
        lines[#lines + 1] = L.competitionExpelledNote
    elseif joined then
        lines[#lines + 1] = joined.team > 0 and L.competitionTeam:format(joined.team) or L.competitionJoined
    elseif departed and departed.at >= row.start then
        lines[#lines + 1] = L.competitionLeftLate
    end
    if row.kind == 4 and joined and race.scores and not record.seal then
        local opponent = Model.nextOpponent(record, self.core.character)
        if opponent then
            lines[#lines + 1] = L.competitionPairing:format(self:member(opponent))
        end
    end
    if row.matches and joined then
        lines[#lines + 1] = L.competitionMatchesPlayed:format(self.service:matchesPlayed(record), row.matches)
    end
    if row.matches and race.active and race.scores and at >= Model.finish(row) and #race.waitingFor == 0 then
        lines[#lines + 1] = L.competitionAllFinished
    end
    if race.active and at >= Model.limit(row) then
        lines[#lines + 1] = self:sealable(record, at) and L.competitionCloseIt or L.competitionAwaitsClosing
    end
    if row.creatureDrops then
        lines[#lines + 1] = L.competitionDropsEnabled
    end
    if record.seal and record.seal.actor and record.seal.actor ~= row.owner then
        lines[#lines + 1] = L.competitionAdminSeal
    end
    if row.description ~= "" then
        lines[#lines + 1] = Widget.display(row.description)
    end
    local pending, accepted, rejected, legacy = self.service:submissionStatus(record)
    if pending + accepted + rejected > 0 then
        lines[#lines + 1] = L.competitionReceiptCounts:format(pending, accepted, rejected)
    end
    if legacy > 0 then
        lines[#lines + 1] = L.competitionLegacyEntries
    end
    local hint = self.service.hints and self.service.hints[self.key]
    if hint and at - hint < 120 then
        lines[#lines + 1] = L.competitionNativeHint
    end
    return lines
end

--- The facts of the card and the notes under them. Returns their height.
function View:drawFacts(race, inner)
    self.cardInfo:SetWidth(inner)
    local facts, y = self:raceFacts(race.event), 0
    for index, fact in ipairs(self.cardFacts) do
        local value = facts[index]
        fact.key:SetShown(value ~= nil)
        fact.value:SetShown(value ~= nil)
        if value then
            fact.key:ClearAllPoints()
            fact.key:SetPoint("TOPLEFT", 0, y)
            Theme.setText(fact.key, value[1])
            fact.value:ClearAllPoints()
            fact.value:SetPoint("TOPRIGHT", self.cardInfo, "TOPLEFT", inner, y)
            fact.value:SetWidth(inner - math.ceil(Theme.textWidth(fact.key, 7)) - 12)
            Theme.setText(fact.value, value[2])
            local lines = math.max(value[3], math.ceil((fact.value:GetStringHeight() or 0) / 18))
            y = y - 18 * math.max(1, lines) - 8
        end
    end
    local notes = self:raceNotes(race)
    self.detailText:ClearAllPoints()
    self.detailText:SetPoint("TOPLEFT", 0, y)
    self.detailText:SetWidth(inner)
    self.detailText:SetText(table.concat(notes, "\n"))
    return -y + (#notes > 0 and (self.detailText:GetStringHeight() or 14 * #notes) or 0) + 8
end

--- What the member can do on the race now, and why not.
function View:answersOf(race)
    local record, row, at, joined, departed = race.record, race.event, race.at, race.joined, race.departed
    local lateLeaver = departed and (departed.forced or departed.at >= row.start)
    local member = self.core.roster.members[self.core.character]
    local levels = addon.CalendarWords.levels(row)
    local refused
    if Model.eligible(row, member) ~= true then
        refused = levels and member and member.level and L.why.level:format(levels, member.level)
            or L.why.levelUnknown
    end
    local ended = race.active and at >= Model.finish(row) and self:sealable(record, at)
    local waiting = ended and not Model.settled(record, at)
    return {
        join = race.active
            and at < Model.finish(row)
            and not lateLeaver
            and (not joined or (row.teams > 0 and at < row.start)),
        refused = refused,
        leave = joined ~= nil and race.active and at < Model.limit(row),
        -- Before the start every result is refused.
        record = race.active and at >= row.start and self.service:canRecord(record, true),
        close = ended,
        waiting = waiting,
        closing = waiting and L.competitionReconciling
            or row.matches and L.competitionTerminate
            or L.competitionSeal,
    }
end

--- The actions that the member can take on the race now.
function View:drawActions(race)
    local answers = self:answersOf(race)
    self.joinTeam:SetShown(answers.join and race.event.teams > 0)
    self.joinTeam:SetText(L.competitionTeam:format(self.team))
    self.join:SetShown(answers.join)
    Theme.allow(self.join, answers.refused == nil, answers.refused)
    self.leave:SetShown(answers.leave)
    -- Red only for the step that cannot be undone.
    local final = self.confirmLeave == self.key
    self.leave:SetText(final and L.competitionLeaveConfirm or L.competitionLeave)
    Theme.styleButton(self.leave, final and "red" or "secondary")
    self.manage:SetShown(#self:managed(race.record, race.at) > 0)
    self.manual:SetShown(answers.record)
    self.seal:SetShown(answers.close)
    Theme.allow(self.seal, not answers.waiting, L.why.results)
    self.seal:SetText(answers.closing)
end

function View:refreshDetail(record, at)
    local race = self:raceState(record, at)
    local width, height = self:size()
    self.detail:SetPoint("TOPLEFT", 0, -boardHeight(height))
    self:drawTitle(race, width)
    local cardWidth = sideWidth(width)
    local factsHeight = self:drawFacts(race, cardWidth - 2 * sizes.panelPadding - 12)
    self:drawActions(race)
    self.card:SetWidth(cardWidth)
    -- The facts scroll above the actions when they do not fit.
    local actions = self:layoutActions(cardWidth - 2 * sizes.panelPadding)
    local scroll = self.cardScroll
    scroll:SetPoint("BOTTOMRIGHT", 0, actions + 4)
    self.cardInfo:SetHeight(math.max(1, factsHeight))
    local room, bar = scroll:GetHeight() or 0, scroll.ScrollBar
    if type(bar) == "table" and type(bar.SetShown) == "function" then
        bar:SetShown(room > 0 and factsHeight > room)
    end
    self:refreshStandings(record)
end

--- The standings panel: rank, name, a short meta line and the points.
function View:refreshStandings(record)
    local visible = self.service:canSeeScores(record)
    local final = self:outcome(record)
    Theme.setText(
        self.standings.title,
        record.seal and (final and L.competitionResults or L.competitionWaiting) or L.competitionLive
    )
    local board = visible and self.service:standings(record) or {}
    local players = 0
    for _ in pairs(record.players) do
        players = players + 1
    end
    self.standings.count:SetText(enrolled(players))
    local width, height = self:size()
    local rest = height - boardHeight(height) - detailHead - 4 - 22 - 34 - 12 - 44
    local size = math.max(1, math.min(#self.standingRows, math.floor(rest / 44)))
    self:drawStandings(self.standingRows, record, board, 0, size, width - sideWidth(width) - 28)
    -- In a low panel the notice stays above the button.
    self.standingsEmpty:SetPoint("BOTTOMRIGHT", -16, rest < 180 and 36 or 0)
    self.standingsEmpty:say(
        not visible and self:concealedText(record) or (#board == 0 and L.competitionNoScores or nil)
    )
end
