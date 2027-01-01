local _, addon = ...
local L, Widgets, Model = addon.L, addon.Widgets, addon.CompetitionModel
local Mouse, Parts, Words, Look = addon.CompetitionView, addon.PadParts, addon.CalendarWords, addon.ScaglieUI
local Theme = addon.Theme
local colors, display = Theme.colors, Widgets.display
local words, ui = L.padRaces, Mouse.ui

-- Gare with the joystick: the races to come and the closed ones in two lists, the
-- open race with its answers on the right (PadCard.lua), its standings and the
-- register of its points in lists of their own. What counts, who may do what and
-- every step are of CompetitionView.lua. Who manages a race has PadRaceForm.lua.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadRaces = View

-- What is still a page of the mouse, larger.
local ofMouse = { fishingLoot = true, adjustment = true }
-- The pages that are a list: what was just done is said in the line under it. The
-- others say it beside what it is about.
local lists = { board = true, results = true, history = true, lootRules = true }

local function subject(kind)
    return { file = addon.Art.competitionPicture(kind) }
end

local function titleOf(row)
    return row.title and display(row.title) or L.competitionHistoricTitle
end

-- The list -------------------------------------------------------------------------

-- The facts of CompetitionDetailView.lua on one line each, without the rules,
-- which have a part of their own.
local function factsOf(self, race)
    local facts, row, at = {}, race.event, race.at
    if race.active and at < Model.finish(row) then
        local coming = at < row.start
        facts[1] = coming
                and {
                    L.calendarFactWhen,
                    Words.sentence(Words.shortMoment(row.start, at)) .. " · " .. Words.lasting(row.duration),
                }
            or { L.competitionTimeLeft, ui.clock(Model.finish(row) - at) }
    end
    for index, fact in ipairs(self:raceFacts(row)) do
        if index > 1 then
            facts[#facts + 1] = { fact[1], (fact[2]:gsub("\n", " · ")) }
        end
    end
    return facts
end

local function rulesPart(self, row, most)
    local rows = {}
    for index, rule in ipairs(row.rules) do
        if index <= (most or math.huge) then
            rows[index] = {
                row.kind <= 2 and rule.id or "check",
                display(self.rules:name(row.kind, rule.id, index)),
                Look.points(rule.points),
            }
        end
    end
    return { words.rules, rows, 2 }
end

local function leadersPart(self, record, most)
    if not self.service:canSeeScores(record) then
        return nil
    end
    local rows, team = {}, record.event.teams > 0
    for index, entry in ipairs(self.service:standings(record)) do
        if index <= most then
            local member = not team and self.core.roster.members[entry.key]
            rows[index] = {
                entry.rank == 1 and "competitions" or "members",
                ("%d. %s"):format(
                    entry.rank,
                    team and L.competitionTeam:format(entry.key) or self:member(entry.key)
                ),
                Look.points(entry.total),
                member and Theme.classColor(member.classID) or nil,
            }
        end
    end
    return rows[1] and { record.seal and L.competitionResults or L.competitionLive, rows, 2 } or nil
end

local function partsOf(...)
    local parts = {}
    for index = 1, select("#", ...) do
        parts[#parts + 1] = select(index, ...)
    end
    return parts
end

function View:raceEntry(entry, at)
    local record = entry.record
    local row, players = record.event, 0
    for _ in pairs(record.players) do
        players = players + 1
    end
    local race = self:raceState(record, at)
    local answers = self:answersOf(race)
    return {
        key = entry.key,
        name = display(row.title),
        text = Words.sentence(Words.shortMoment(row.start, at)) .. " · " .. ui.enrolled(players),
        value = race.joined and words.joined or entry.caption,
        icon = "competitions",
        open = function()
            self:open(entry.key)
        end,
        primary = answers.join and not answers.refused and row.teams == 0 and {
            L.competitionJoin,
            function()
                self.message = self.service:join(record, 0)
                self:refresh()
            end,
        } or nil,
        sheet = function()
            return {
                title = display(row.title),
                text = L.competitionKinds[row.kind] .. " · " .. entry.caption,
                subject = subject(row.kind),
                facts = factsOf(self, race),
                parts = partsOf(
                    at >= row.start and leadersPart(self, record, 4) or nil,
                    rulesPart(self, row, 6)
                ),
            }
        end,
    }
end

function View:closedEntry(row, at)
    local count, winners = self:raceOutcome(row.result)
    local own = row.result.participants[self.core.character]
    return {
        key = row.key,
        name = titleOf(row),
        text = Words.sentence(Words.shortMoment(row.result.at, at)) .. " · " .. ui.enrolled(count),
        value = own and own.won and words.won or own and words.took or nil,
        icon = "competitions",
        open = function()
            self.historyEntry = row
            self:show("history")
        end,
        sheet = function()
            return {
                title = titleOf(row),
                text = L.competitionKinds[row.competitionKind] or "",
                subject = subject(row.competitionKind),
                facts = {
                    { words.closed, Words.sentence(Words.shortMoment(row.result.at, at)) },
                    { words.winner, #winners > 0 and Words.list(winners) or words.nobody },
                    { L.competitionParticipants, tostring(count) },
                },
            }
        end,
    }
end

function View:buildBoard()
    local board = CreateFrame("Frame", nil, self.pane)
    board:SetAllPoints()
    self.board, self.listed = board, "next"
    self.list = addon.PadList.new(self.core, board, function(key)
        self.listed = key
        if key == "past" then
            self.service:touchArchive()
        end
        self:refresh()
    end)
    self.create = Parts.hidden(board, function()
        self:openForm()
    end)
    self.search = Parts.hidden(board, function()
        self.service:touchArchive()
    end)
end

function View:refreshBoard(at)
    if self.screen ~= "board" then
        return
    end
    local active, closed = self:boardEntries(at), self.service:archives()
    local entries, creates = {}, self.service:canCreate(true) == true
    if self.listed == "past" then
        for index, row in ipairs(closed) do
            entries[index] = {
                key = row.key,
                make = function()
                    return self:closedEntry(row, at)
                end,
            }
        end
    else
        for index, entry in ipairs(active) do
            entries[index] = self:raceEntry(entry, at)
        end
        if creates then
            entries[#entries + 1] = {
                key = "new",
                extra = true,
                name = L.competitionNew,
                text = words.new,
                icon = "competitions",
                verb = L.competitionNew,
                open = function()
                    self:openForm()
                end,
                sheet = function()
                    return {
                        title = L.competitionNew,
                        note = not active[1] and L.competitionEmpty or L.competitionEmptyHint,
                        subject = subject(1),
                    }
                end,
            }
        end
    end
    self.list:set(
        { { "next", words.next, #active }, { "past", words.past, #closed } },
        self.listed,
        entries,
        not entries[1] and (self.listed == "past" and L.competitionHistoryEmpty or L.competitionEmpty) or nil
    )
end

-- The open race --------------------------------------------------------------------

function View:buildDetail()
    self.raceCard = addon.PadCard.new(self.core, self.pane, self.parent, self.heading, function(chapter)
        self:show(chapter)
    end)
    self.detail = self.raceCard.pane
    self.quit = Parts.hidden(self.detail, function()
        self:askLeave()
    end)
end

-- The chapters of a race: what it is and who is ahead.
local chapters = { { "detail", words.race }, { "results", L.competitionResults } }

function View:askLeave()
    local record, at = self.service:get(self.key), self.core.platform:serverTime()
    if not record or not at then
        return self:refresh()
    elseif at < record.event.start then
        return self:show("detail", self.service:leave(record))
    end
    self.confirm:ask({
        title = L.competitionLeave,
        text = L.competitionLeaveLateHelp,
        actions = {
            {
                L.competitionLeaveConfirm,
                "red",
                function()
                    local current = self.service:get(self.key)
                    self:show("detail", current and self.service:leave(current))
                end,
            },
        },
    })
end

--- What the player can do on the race, the golden one being the next thing to do.
function View:raceActions(race)
    local record, answers, row = race.record, self:answersOf(race), race.event
    local _, state = self:stage(record, race.at)
    local actions = { { title = state } }
    local function put(action)
        actions[#actions + 1] = action
    end
    local notes = self:raceNotes(race)
    if row.description ~= "" then
        -- It is on the left, with what the race is.
        for index = #notes, 1, -1 do
            if notes[index] == display(row.description) then
                table.remove(notes, index)
            end
        end
    end
    if notes[1] then
        put({ text = table.concat(notes, "\n") })
    end
    if answers.join and row.teams > 0 then
        for team = 1, row.teams do
            put({
                L.competitionTeam:format(team),
                function()
                    self.team = team
                    self:refresh()
                end,
                share = 0.5,
                chosen = self.team == team,
                key = "team:" .. team,
            })
        end
    end
    if answers.join then
        put({
            race.joined and words.change or L.competitionJoin,
            function()
                self:show("detail", self.service:join(record, row.teams > 0 and self.team or 0))
            end,
            gold = true,
            off = answers.refused,
            key = "join",
        })
    end
    if answers.close then
        put({
            answers.closing,
            function()
                self:beginClosing(record)
            end,
            gold = true,
            off = answers.waiting and L.why.results or nil,
        })
    end
    if answers.record then
        put({
            L.competitionRecord,
            function()
                self:openScore(record)
            end,
        })
    end
    if race.at >= row.start then
        put({
            words.standings,
            function()
                self.looked = true
                self:show("results")
            end,
        })
    end
    if self.message and L[self.message] then
        put({ text = L[self.message] })
    end
    return actions
end

function View:refreshDetail(record, at)
    local race = self:raceState(record, at)
    local row = race.event
    self.raceCard:draw({
        title = display(row.title),
        text = L.competitionKinds[row.kind] .. " · " .. (row.teams > 0 and L.competitionTeams:format(
            row.teams
        ) or L.competitionSolo),
        subject = subject(row.kind),
        chapters = chapters,
        chapter = "detail",
        note = row.description ~= "" and display(row.description) or nil,
        facts = factsOf(self, race),
        parts = partsOf(at >= row.start and leadersPart(self, record, 6) or nil, rulesPart(self, row)),
        actions = self:raceActions(race),
    })
end

-- The standings and the register ---------------------------------------------------

-- A list on a page of its own, under the chapters of the race.
local function listPage(self, onList)
    local page = CreateFrame("Frame", nil, self.pane)
    page:SetAllPoints()
    page.chapters = Parts.chapters(page, self.core.platform, function(chapter)
        self:show(chapter)
    end)
    page.list = addon.PadList.new(self.core, page, onList)
    return page
end

function View:buildResults()
    self.results = listPage(self, function(key)
        self.audit = key == "audit"
        self:refresh()
    end)
end

local function standingEntry(self, record, score, winners)
    local row, guid = record.event, score.key
    local team = row.teams > 0
    local member = not team and self.core.roster.members[guid] or nil
    local name = team and L.competitionTeam:format(guid) or self:member(guid)
    local amount = score.total > 0 and addon.Scaglie.amount(row.prizes, score.rank) or 0
    if self:outcome(record) and row.prizes then
        amount = self:credited(record)[guid] or 0
    end
    local played = not team and row.matches and ui.matchesText(record, guid) or nil
    return {
        key = "place:" .. guid,
        name = ("%d. %s"):format(score.rank, name),
        color = member and Theme.classColor(member.classID) or nil,
        text = winners and winners[guid] and L.competitionWinnerShort
            or played
            or amount > 0 and words.prize:format(Look.amount(amount))
            or nil,
        value = Look.points(score.total),
        classID = member and member.classID,
        online = member and member.presence == "memberStatusOnline",
        icon = not (member and member.classID) and "members" or nil,
        sheet = function()
            local facts = { { words.place, L.scagliePlace:format(score.rank) } }
            facts[2] = { L.competitionPoints, Look.points(score.total) }
            facts[#facts + 1] = played and { words.played, played } or nil
            facts[#facts + 1] = amount > 0 and { L.scaglie, "+" .. Look.amount(amount) } or nil
            local people = {}
            for other, player in pairs(team and record.players or {}) do
                if player.team == guid then
                    local known = self.core.roster.members[other]
                    people[#people + 1] =
                        { "members", self:member(other), "", known and Theme.classColor(known.classID) }
                end
            end
            return {
                title = name,
                color = member and Theme.classColor(member.classID) or nil,
                text = display(row.title),
                subject = subject(row.kind),
                facts = facts,
                parts = people[1] and { { L.competitionParticipants, people, 2 } } or nil,
            }
        end,
    }
end

-- A line of the register, which has the newest first: a new one moves the others.
local function lineKey(row, left)
    return "line:" .. (row.sequence or ("%s:%d:%d"):format(row.target, row.at or 0, left))
end

local function registerEntry(self, record, row, key, at)
    local member = self.core.roster.members[row.target]
    local source = L.competitionSources[row.source] or ""
    return {
        key = key,
        name = self:member(row.target),
        color = member and Theme.classColor(member.classID) or nil,
        text = row.reason ~= "" and display(row.reason) or source,
        value = ("%+d"):format(row.delta),
        classID = member and member.classID,
        online = member and member.presence == "memberStatusOnline",
        icon = not (member and member.classID) and "members" or nil,
        sheet = function()
            return {
                title = ("%+d"):format(row.delta),
                color = row.delta < 0 and colors.danger or colors.successText,
                text = self:member(row.target),
                subject = subject(record.event.kind),
                note = row.reason ~= "" and display(row.reason) or nil,
                facts = {
                    { words.how, source },
                    row.at and { L.calendarFactWhen, Words.sentence(Words.shortMoment(row.at, at)) } or nil,
                },
            }
        end,
    }
end

function View:refreshResults(record, at)
    local page, visible = self.results, self.service:canSeeScores(record)
    local entries, outcome = {}, self:outcome(record)
    page.chapters:set(chapters, "results")
    if visible and self.audit then
        local register = self:pointsRegister(record)
        for index, row in ipairs(register) do
            local key = lineKey(row, #register - index)
            entries[index] = {
                key = key,
                make = function()
                    return registerEntry(self, record, row, key, at)
                end,
            }
        end
    elseif visible then
        local winners = outcome and Model.winners(record, record.seal.winner)
        for index, score in ipairs(self.service:standings(record)) do
            entries[index] = standingEntry(self, record, score, winners)
        end
    end
    local names = { { "board", L.competitionResults } }
    names[2] = visible and { "audit", words.register } or nil
    page.list:set(
        names,
        self.audit and visible and "audit" or "board",
        entries,
        not visible and self:concealedText(record) or not entries[1] and L.competitionNoScores or nil
    )
end

-- A closed race ----------------------------------------------------------------------

function View:buildHistory()
    self.history = listPage(self, function() end)
    self.reprice = Parts.hidden(self.history, function()
        self:openHistoryReprice()
    end)
    self.correct = Parts.hidden(self.history, function()
        self:openAdjustment(self.historyEntry.key)
    end)
    self.remove = Parts.hidden(self.history, function()
        self:askRemove(self.historyEntry.key)
    end)
end

local function participantEntry(self, race, guid, row, at)
    local member = self.core.roster.members[guid]
    local state = row.attended and L.competitionAttendedShort or L.competitionEnrolledShort
    return {
        key = "taken:" .. guid,
        name = self:member(guid),
        color = member and Theme.classColor(member.classID) or nil,
        classID = member and member.classID,
        online = member and member.presence == "memberStatusOnline",
        icon = not (member and member.classID) and "members" or nil,
        text = row.team > 0 and L.competitionTeam:format(row.team) .. " · " .. state or state,
        value = row.won and L.competitionWinnerShort or nil,
        sheet = function()
            return {
                title = self:member(guid),
                color = member and Theme.classColor(member.classID) or nil,
                text = row.won and L.competitionWinnerShort or state,
                subject = subject(race.competitionKind),
                facts = {
                    { words.race, titleOf(race) },
                    { words.closed, Words.sentence(Words.shortMoment(race.result.at, at)) },
                },
            }
        end,
    }
end

function View:refreshHistory()
    local race, at = self.historyEntry, self.core.platform:serverTime()
    if not race or (self.core.guild.competitionResults or {})[race.key] ~= race.result then
        -- Deleted for the whole guild while it was open.
        self.historyEntry = nil
        return self:show("history", self.message)
    end
    local people, entries = {}, {}
    for guid, row in pairs(race.result.participants) do
        people[#people + 1] = { guid, row }
    end
    table.sort(people, function(a, b)
        if a[2].won ~= b[2].won then
            return a[2].won
        end
        return a[1] < b[1]
    end)
    for index, person in ipairs(people) do
        entries[index] = participantEntry(self, race, person[1], person[2], at)
    end
    self.history.chapters:set({}, nil)
    self.history.list:set({ { "all", L.competitionParticipants, #entries } }, "all", entries)
end

-- The page ---------------------------------------------------------------------------

--- The closed races are a list beside the others, not a screen.
function View:show(screen, message)
    local from = self.screen
    if screen == "history" and not self.historyEntry then
        screen, self.listed = "board", "past"
    elseif screen == "board" then
        self.key, self.historyEntry = nil, nil
    end
    if screen ~= "results" then
        self.looked = nil
    end
    Mouse.show(self, screen, message)
    if self.screen == from then
        return
    elseif self.screen == "detail" then
        self.raceCard:begin()
    elseif self.raceForms then
        self.raceForms:begin(self.screen, (from == "lootRules" or from == "fishingLoot") and "loot" or nil)
    end
end

--- B leads back to the race in its list, also to one that was just published.
function View:open(key)
    self.listed = "next"
    self.list:point(key)
    Mouse.open(self, key)
end

function View:openResult(key)
    self.listed = "past"
    self.list:point(key)
    Mouse.openResult(self, key)
end

-- The crumbs, each with where B goes.
function View:shellPath()
    local screen = self.screen
    if screen == "board" then
        return nil
    end
    local function back(target)
        return function()
            self:show(target)
        end
    end
    local path = { { text = L.competitions, open = back("board") } }
    local function put(text, target)
        path[#path + 1] = { text = text, open = target and back(target) }
    end
    local record = self.key and self.service:get(self.key)
    if self.historyEntry then
        put(titleOf(self.historyEntry), screen ~= "history" and "history" or nil)
    elseif
        record and screen ~= "form" and screen ~= "lootRules" and screen ~= "fishingLoot" or self.editing
    then
        local open = record or self.service:get(self.editing)
        -- The standings are a chapter of the race, or what its button opened.
        local beside = screen == "detail" or screen == "results" and not self.looked
        put(open and display(open.event.title) or "", not beside and "detail")
    end
    if screen == "form" then
        put(self.editing and L.competitionEdit or L.competitionNew)
    elseif screen == "lootRules" or screen == "fishingLoot" then
        put(self.editing and L.competitionEdit or L.competitionNew, "form")
        put(L.lootRules)
    elseif words.screens[screen] or self.looked then
        put(words.screens[screen] or L.competitionResults)
    end
    return path
end

--- What «Altro» offers: what takes something back, and the rest of who manages.
function View:more()
    local more, screen = {}, self.screen
    local record, at = self.key and self.service:get(self.key), self.core.platform:serverTime()
    if screen == "board" then
        if self.service:canCreate(true) == true then
            more[1] = { L.competitionNew, self.create }
        end
        if self.listed == "past" then
            more[#more + 1] = { L.competitionRefreshHistory, self.search }
        end
    elseif screen == "history" and self.historyEntry then
        local key, service = self.historyEntry.key, self.service
        if service.prices:canAdjust() and service:pointRepriceOptions(key) then
            more[1] = { L.competitionReprice, self.reprice }
        end
        if service.adjustments:canAdjust() and service.adjustments:subject("C", key) then
            more[#more + 1] = { L.adjust, self.correct }
        end
        if service.removals:canRemove("C", key) then
            more[#more + 1] = { L.eventRemove, self.remove }
        end
    elseif (screen == "detail" or screen == "results") and record and at then
        self:need("detail")
        self.managing = self.managing or {}
        for _, entry in ipairs(self:managed(record, at)) do
            self.managing[entry[1]] = self.managing[entry[1]]
                or Parts.hidden(
                    self.detail,
                    self:onRecord(function(current)
                        entry[3](self, current)
                    end)
                )
            more[#more + 1] = { entry[1], self.managing[entry[1]] }
        end
        if self:answersOf(self:raceState(record, at)).leave then
            more[#more + 1] = { L.competitionLeave, self.quit }
        end
    elseif screen == "lootRules" then
        return self:lootChoices()
    end
    return more
end

function View:refresh(quiet)
    local own = not ofMouse[self.screen]
    addon.GamepadStage.suit(self, own)
    -- What opens over the page is not enlarged twice.
    self.over:SetScale(own and addon.GamepadStage.zoom or 1)
    Mouse.refresh(self, quiet)
    addon.GamepadStage.suit(self, not ofMouse[self.screen])
    self.board:SetShown(self.screen == "board" and self.service:ready() and true or false)
    if not lists[self.screen] and not ofMouse[self.screen] then
        self.status:SetText("")
    end
    local told = self.screen .. (self.key or "")
    if self.onTab and self.told ~= told then
        self.told = told
        self.onTab()
    end
end

function View.new(core, frame, heading)
    local self = Mouse.new(core, frame, heading, View)
    self.heading, self.signed = heading, true
    local over = addon.PadForm.over(self.pane, self.confirm)
    addon.PadForm.over(self.pane, self.picker.pane)
    self.dates.host, self.over = over, over
    self.pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    self.pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -addon.GamepadStage.margin, 0)
    Theme.font(self.status, "padNote")
    self.status:SetPoint("BOTTOMRIGHT", self.pane, "BOTTOM", -120, 4)
    self.status:SetPoint("BOTTOMLEFT", 0, 4)
    return self
end
