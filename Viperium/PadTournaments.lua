local _, addon = ...
local L, Widgets, Model = addon.L, addon.Widgets, addon.TournamentModel
local Mouse, Parts, Pad, Look = addon.TournamentView, addon.PadParts, addon.PadForm, addon.ScaglieUI
local Theme, Words = addon.Theme, addon.CalendarWords
local display, words, ui = Widgets.display, L.padTournaments, Mouse.ui

-- Tornei with the joystick: the tournaments, the standings and the stages of one and
-- who took part in a stage are lists with their sheet (PadList.lua); the forms are
-- those of PadForm.lua. What counts and who may do what are of TournamentView.lua.
-- The days of a tournament are always all of them: fewer are for who points.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadTournaments = View

local function subject()
    return { file = addon.Art.picture("EventTrophy") }
end

local function textOf(field)
    return addon.trim(field:GetText() or "")
end

-- The list -------------------------------------------------------------------------

local function stateOf(header, at)
    return header.closed and L.tournamentClosed
        or at < header.first and L.tournamentScheduled
        or at < header.finish and L.competitionStateLive
        or L.tournamentProvisional
end

-- Who is ahead, for a sheet.
local function leaders(self, points, most)
    local rows = {}
    for index, score in ipairs(points) do
        if index <= most then
            rows[index] = {
                score.rank == 1 and "competitions" or "members",
                ("%d. %s"):format(score.rank, self:member(score.guid)),
                Look.points(score.total),
                self:memberColor(score.guid),
            }
        end
    end
    return rows[1] and { { L.tournamentStandings, rows, 2 } } or nil
end

local function facts(self, record, at)
    local header = record.header
    local all, confirmed = self.service:stages(record, header.first, header.finish), 0
    for _, stage in ipairs(all) do
        confirmed = confirmed + (stage.confirmed and 1 or 0)
    end
    return {
        { words.when, ui.period(header) },
        { words.state, stateOf(header, at) },
        {
            L.tournamentStages,
            (confirmed == 1 and L.tournamentStagesDoneOne or L.tournamentStagesDone):format(confirmed, #all),
        },
        { L.competitionPrizeCaption, Look.prizeLine(header.prizes) or L.padForm.nobody },
        header.placement and { words.points, table.concat(Model.awards, ", ") } or nil,
    }
end

function View:tournamentEntry(record, at)
    local header = record.header
    return {
        key = Model.key(header),
        name = display(header.title),
        text = ui.period(header),
        value = stateOf(header, at),
        icon = "tournaments",
        open = function()
            self:select(record)
        end,
        sheet = function()
            return {
                title = display(header.title),
                text = L.tournamentKicker,
                subject = subject(),
                facts = facts(self, record, at),
                parts = leaders(self, (self.service:standings(record)), 6),
            }
        end,
    }
end

-- One of the things that who manages can add, at the foot of a list.
local function addEntry(name, text, run)
    return {
        key = "add:" .. name,
        extra = true,
        name = name,
        text = text,
        icon = "tournaments",
        verb = name,
        open = run,
        sheet = function()
            return { title = name, note = text, subject = subject() }
        end,
    }
end

local function drawList(self, at)
    if self.needsDiscovery and self.service:discover(self.core.platform:time()) then
        self.needsDiscovery = nil
    end
    local entries = {}
    for index, record in ipairs(self.service:list()) do
        entries[index] = self:tournamentEntry(record, at)
    end
    local many = #entries
    if self.core.competitions:canCreate(true) == true then
        entries[many + 1] = addEntry(L.tournamentNew, L.tournamentEmptyHint, function()
            self:addEditor("create")
        end)
    end
    self.list:set(
        { { "all", L.tournaments, many } },
        "all",
        entries,
        not entries[1] and L.tournamentEmpty or nil
    )
end

-- A tournament ------------------------------------------------------------------------

function View:scoreEntry(record, score, stages, awards, at)
    local member, header = self.core.roster.members[score.guid] or {}, record.header
    local amount = score.total > 0 and addon.Scaglie.amount(header.prizes, score.rank) or 0
    if awards then
        amount = awards[score.guid] and awards[score.guid].amount or 0
    end
    local name = self:member(score.guid)
    return {
        key = "place:" .. score.guid,
        name = ("%d. %s"):format(score.rank, name),
        color = self:memberColor(score.guid),
        classID = member.classID,
        online = member.presence == "memberStatusOnline",
        icon = not member.classID and "members" or nil,
        text = amount > 0 and L.padRaces.prize:format(Look.amount(amount)) or nil,
        value = Look.points(score.total),
        sheet = function()
            local rows = {}
            for _, stage in ipairs(stages) do
                local points = score.stages[stage.id]
                if points then
                    rows[#rows + 1] = { "competitions", display(stage.title), Look.points(points) }
                end
            end
            if score.adjusted then
                rows[#rows + 1] = { "guild", L.adjustGivenRow, ("%+d"):format(score.adjusted) }
            end
            return {
                title = name,
                color = self:memberColor(score.guid),
                text = display(header.title),
                subject = subject(),
                facts = {
                    { L.padRaces.place, L.scagliePlace:format(score.rank) },
                    { L.competitionPoints, Look.points(score.total) },
                    amount > 0 and { L.scaglie, "+" .. Look.amount(amount) }
                        or { words.state, stateOf(header, at) },
                },
                parts = rows[1] and { { L.tournamentStages, rows, 2 } } or nil,
            }
        end,
    }
end

-- The members of a stage with their points; with points by place those of the
-- tournament, and those of the race beside them.
local function stageScores(self, record, stage)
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
    local rows = {}
    for index, score in ipairs(scores) do
        rows[index] = {
            guid = score.guid,
            rank = places and places[score.guid] or score.rank,
            total = places and (awarded[score.guid] or 0) or score.total,
            race = places
                    and (score.total == 1 and L.tournamentRacePointsOne or L.tournamentRacePoints:format(
                        addon.grouped(score.total)
                    ))
                or nil,
        }
    end
    return rows
end

function View:stageEntry(record, stage, number)
    local _, state = ui.stageState(stage)
    return {
        key = "stage:" .. stage.id,
        stage = stage.id,
        name = stage.void == "outside" and display(stage.title)
            or ("%d. %s"):format(number, display(stage.title)),
        text = ui.stageMeta(stage),
        value = state,
        icon = "competitions",
        open = function()
            self.stageID = stage.id
            self:open("stage")
        end,
        sheet = function()
            return {
                title = display(stage.title),
                text = ui.stageMeta(stage),
                subject = subject(),
                facts = { { words.state, state } },
                parts = leaders(self, stageScores(self, record, stage), 8),
            }
        end,
    }
end

local function drawBoard(self, record, at, canEdit)
    local header, entries = record.header, {}
    local stages, complete = self.service:stages(record, header.first, header.finish)
    local points = self.service:standings(record, stages)
    self.listed = self.listed or (points[1] and "standings" or "stages")
    if self.listed == "standings" then
        local awards = header.closed
                and complete
                and header.prizes
                and addon.Scaglie.raceAwards(self.core, "t:" .. Model.key(header))
            or nil
        for index, score in ipairs(points) do
            entries[index] = {
                key = "place:" .. score.guid,
                make = function()
                    return self:scoreEntry(record, score, stages, awards, at)
                end,
            }
        end
    else
        for index, stage in ipairs(stages) do
            entries[index] = self:stageEntry(record, stage, index)
        end
        if canEdit then
            entries[#entries + 1] = addEntry(L.tournamentLink, words.link, function()
                self:open("sources")
            end)
            entries[#entries + 1] = addEntry(L.tournamentManual, words.manual, function()
                self:addEditor("newStage")
            end)
        end
    end
    self.list:set(
        {
            { "standings", L.tournamentStandings, #points },
            { "stages", L.tournamentStages, #stages },
        },
        self.listed,
        entries,
        not entries[1]
                and (not complete and L.tournamentSyncing or self.listed == "stages" and words.noStages or L.competitionNoScores)
            or nil
    )
    return ui.period(header) .. " · " .. (complete and stateOf(header, at) or L.tournamentSyncing)
end

local function drawStage(self, record)
    local stage, entries = self.service:view(record, record.stages[self.stageID]), {}
    local _, state = ui.stageState(stage)
    for index, score in ipairs(stageScores(self, record, stage)) do
        local member = self.core.roster.members[score.guid] or {}
        local name, color = self:member(score.guid), self:memberColor(score.guid)
        entries[index] = {
            key = "place:" .. score.guid,
            name = ("%d. %s"):format(score.rank, name),
            color = color,
            classID = member.classID,
            online = member.presence == "memberStatusOnline",
            icon = not member.classID and "members" or nil,
            text = score.race,
            value = Look.points(score.total),
            sheet = function()
                return {
                    title = name,
                    color = color,
                    text = display(stage.title),
                    subject = subject(),
                    facts = {
                        { L.padRaces.place, L.scagliePlace:format(score.rank) },
                        { L.competitionPoints, Look.points(score.total) },
                        score.race and { L.padRaces.race, score.race } or nil,
                    },
                }
            end,
        }
    end
    self.list:set(
        { { "stage", L.competitionParticipants, #entries } },
        "stage",
        entries,
        not entries[1] and L.competitionNoScores or nil
    )
    return ui.stageMeta(stage) .. " · " .. state
end

-- The races that can become a stage.
local function drawSources(self, record, at)
    local entries = {}
    for index, row in ipairs(self.service:sources(record)) do
        entries[index] = {
            key = "race:" .. row.key,
            name = display(row.title),
            text = Words.sentence(Words.shortMoment(row.start, at)),
            value = L.competitionKinds[row.kind],
            icon = "competitions",
            verb = L.tournamentLink,
            open = function()
                local status, stage = self.service:addStage(record, nil, nil, row.key)
                self.stageID = stage or self.stageID
                self:open("board", status)
            end,
            sheet = function()
                return {
                    title = display(row.title),
                    text = L.competitionKinds[row.kind] or "",
                    subject = { file = addon.Art.competitionPicture(row.kind) },
                    note = words.link,
                }
            end,
        }
    end
    self.list:set(
        { { "sources", L.competitions, #entries } },
        "sources",
        entries,
        not entries[1] and L.tournamentNoSources or nil
    )
end

function View:refreshContent(record, at)
    local canEdit, line = record and self.service:canEdit(record, true), nil
    if self.screen == "list" then
        drawList(self, at)
    elseif self.screen == "sources" then
        drawSources(self, record, at)
    elseif self.screen == "stage" then
        line = drawStage(self, record)
    else
        line = drawBoard(self, record, at, canEdit)
    end
    -- The last step is said in the line under the list, in place of the days.
    local said = self.message and (L[self.message] or self.message)
    self.line:SetTextColor(unpack(said and Theme.colors.goldTitle or Theme.colors.secondary))
    addon.PadFacts.fit(self.line, said or line or "", (self.list.table.frame:GetWidth() or 0) - 90)
end

-- The forms ---------------------------------------------------------------------------

function View:buildEditor()
    local pane = CreateFrame("Frame", nil, self.pane)
    pane:SetAllPoints()
    self.editor = pane
    self.formPad = Pad.new(self.core, pane, self.parent, self.heading)
    local function changed()
        self.message = nil
        self:redraw()
    end
    self.titleInput = Pad.field(pane, { title = L.tournamentName, limit = 60 }, changed)
    local holder = CreateFrame("Frame", nil, pane)
    holder:Hide()
    self.startInput, self.finishInput = self.dates:field(holder, 0, 0), self.dates:field(holder, 0, 0)
    self.startInput.changed, self.finishInput.changed = changed, changed
    self.prizeInputs = Look.prizeInputs(holder)
    for place, input in ipairs(self.prizeInputs.inputs) do
        input.letterTitle, input.letterLimit, input.step = L.padRaces.prizeOf:format(place), 5, 25
        input.wrote = changed
    end
    self.scoreInputs = {}
end

--- The form or the list as it is now: once a second is enough otherwise.
function View:redraw()
    self.lastDraw = nil
    self:refresh()
end

local function dateRow(self, field, key, name, least)
    local row = Pad.dayRow(field, least or 0, self.dates)
    row.key, row.name = key, name
    row.value = Words.sentence(Words.shortDate(field.civilDay, self.core.platform:serverTime()))
    return row
end

local function wholeRows(self, rows, screen)
    rows[1] = { key = "title", name = L.tournamentName, field = self.titleInput }
    rows[2] = dateRow(
        self,
        self.startInput,
        "first",
        screen == "newStage" and L.tournamentStageDate or L.tournamentFrom
    )
    if screen ~= "newStage" then
        rows[3] = dateRow(self, self.finishInput, "last", L.tournamentThrough, self.startInput:value())
        rows[4] = { title = L.scagliePrizes }
        for place, input in ipairs(self.prizeInputs.inputs) do
            rows[#rows + 1] = {
                key = "prize:" .. place,
                name = L.padRaces.prizeOf:format(place),
                value = textOf(input) == "" and "0" or nil,
                field = input,
                about = words.prizeAbout,
            }
        end
    end
end

-- The points of a stage by hand, a row for each who has some; the first one adds
-- a member of the guild.
local function pointRows(self, rows)
    local people, members = {}, self.core.roster.members
    for guid in pairs(members) do
        if not self.scoring[guid] then
            people[#people + 1] = { guid, self:member(guid) }
        end
    end
    table.sort(people, function(a, b)
        return a[2] < b[2]
    end)
    rows[1] = {
        key = "add",
        name = words.add,
        value = L.padForm.choose,
        turn = false,
        choices = Pad.list(people, function()
            return nil
        end, function(guid)
            self:score(guid, "1")
            self:redraw()
        end),
        about = words.addAbout,
    }
    local order = {}
    for guid in pairs(self.scoring) do
        order[#order + 1] = guid
    end
    table.sort(order, function(a, b)
        return self:member(a) < self:member(b)
    end)
    for _, guid in ipairs(order) do
        rows[#rows + 1] = {
            key = "score:" .. guid,
            name = self:member(guid),
            nameColor = self:memberColor(guid),
            value = textOf(self.scoring[guid]) == "" and words.none or nil,
            field = self.scoring[guid],
            about = words.pointsAbout,
        }
    end
end

--- The field with the points of a member, in the form of a stage by hand.
function View:score(guid, text)
    local field = self.scoreInputs[guid]
    if not field then
        field = Pad.field(self.editor, { numeric = true, limit = 6, title = self:member(guid) }, function()
            self.message = nil
            self:redraw()
        end)
        self.scoreInputs[guid] = field
    end
    field:SetText(text)
    self.scoring[guid] = field
end

function View:openPoints(stage)
    self:need("editor")
    self.scoring = {}
    for guid, points in pairs(stage.scores or {}) do
        self:score(guid, tostring(points))
    end
    self:open("points")
    self.formPad:begin("add")
end

function View:savePoints()
    local record, scores = self:record(), {}
    for guid, field in pairs(self.scoring) do
        scores[guid] = tonumber(textOf(field)) or false
    end
    local status = next(scores) and self.service:setScores(record, self.stageID, scores)
        or "tournamentNoScores"
    self:open(status == "tournamentSaved" and "stage" or "points", status)
end

function View:refreshEditor()
    local screen, record, rows = self.screen, self:record(), {}
    local missing
    local summary
    if screen == "points" then
        pointRows(self, rows)
        missing = not rows[2] and words.addAbout or nil
        summary = { title = display(record.stages[self.stageID].title), text = words.stageSummary }
    else
        wholeRows(self, rows, screen)
        local title = textOf(self.titleInput)
        missing = title == "" and words.untitled or nil
        local first, finish = self.startInput:value(), self.finishInput:value(true)
        local backwards = screen ~= "newStage" and first and finish and first >= finish
        missing = missing or backwards and words.backwards or nil
        local prizes, valid = self.prizeInputs:values()
        summary = {
            title = title ~= "" and display(title) or words.untitled,
            text = screen == "newStage" and words.manual or L.tournamentEmptyHint,
            facts = screen ~= "newStage"
                    and {
                        {
                            words.when,
                            first and finish and not backwards and ui.period({
                                first = first,
                                finish = finish,
                            }) or "–",
                        },
                        { L.competitionPrizeCaption, valid and Look.prizeLine(prizes) or L.padForm.nobody },
                    }
                or nil,
        }
    end
    self.formPad:draw({
        title = L[Mouse.editorTitles[screen]],
        text = record and screen ~= "create" and display(record.header.title) or words.about,
        subject = subject(),
        rows = rows,
        summary = summary,
        answer = self.message and (L[self.message] or self.message) or nil,
        gold = {
            screen == "create" and L.tournamentCreate or L.tournamentSave,
            function()
                if screen == "points" then
                    self:savePoints()
                else
                    self:save()
                end
            end,
            missing,
        },
    })
end

-- The page ----------------------------------------------------------------------------

-- The last questions, which the mouse has on a page: before a stage or the whole
-- tournament ends.
local function askLast(self, screen)
    local record, help, allowed = self:record(), L.tournamentRemoveHelp, true
    if not record then
        return
    elseif screen == "close" then
        help, allowed = self:closingHelp(record)
    end
    self.confirm:ask({
        title = L[Mouse.editorTitles[screen]],
        text = help,
        actions = allowed and {
            {
                L.tournamentConfirm,
                "red",
                function()
                    self.screen = screen
                    self:save()
                end,
            },
        } or {},
    })
end

function View:open(screen, message)
    if screen == "remove" or screen == "close" then
        if message then
            return self:open(screen == "remove" and "stage" or "board", message)
        end
        return askLast(self, screen)
    end
    local other = screen ~= self.screen
    -- B leads back onto the tournament or the stage that was open, also to a new one.
    if self.list and screen == "list" and self.key then
        self.list:point(self.key)
    elseif self.list and screen == "board" and self.stageID then
        self.list:point("stage:" .. self.stageID)
    end
    Mouse.open(self, screen, message)
    if other and Mouse.editorTitles[self.screen] then
        self.formPad:begin()
    end
end

function View:select(record)
    if self.key ~= Model.key(record.header) then
        self.listed = nil
    end
    self.stageID = nil
    Mouse.select(self, record)
end

function View:showAllDates(header)
    self.first, self.finish = header.first, header.finish
    self.shownFirst, self.shownFinish = header.first, header.finish
end

function View:buildContent()
    local content = self.content
    self.list = addon.PadList.new(self.core, content, function(key)
        self.listed, self.message = key, nil
        self:redraw()
    end)
    self.line = Parts.line(content, "padNote", Theme.colors.secondary)
    self.line:SetPoint("TOPLEFT", self.list.table.frame, "BOTTOMLEFT", 2, -4)
    local function action(run)
        return Parts.hidden(content, function()
            local record = self:record()
            if record then
                run(record)
            else
                self:refresh()
            end
        end)
    end
    self.does = {
        create = Parts.hidden(content, function()
            self:addEditor("create")
        end),
        edit = action(function(record)
            local header = record.header
            self:need("editor")
            self.titleInput:SetText(header.title)
            self.startInput:set(header.first)
            self.finishInput:set(header.finish - 1)
            self.prizeInputs:set(header.prizes)
            self:open("edit")
        end),
        close = action(function()
            self:open("close")
        end),
        adjust = action(function()
            self:need("adjustment")
            self.adjustment:open(self.key)
            self:open("adjustment")
        end),
        delete = action(function()
            self:askRemove()
        end),
        points = action(function(record)
            self:openPoints(record.stages[self.stageID])
        end),
        confirm = action(function(record)
            self:open("stage", self.service:confirm(record, self.stageID))
        end),
        double = action(function(record)
            local stage = self.service:view(record, record.stages[self.stageID])
            self:open("stage", self.service:setDouble(record, stage.id, not stage.double))
        end),
        remove = action(function()
            self:open("remove")
        end),
    }
end

--- What «Altro» offers to who manages.
function View:more()
    local more, screen, record, does = {}, self.screen, self:record(), self.does
    local competitions = self.core.competitions
    if screen == "list" then
        return competitions:canCreate(true) == true and { { L.tournamentNew, does.create } } or more
    elseif not record then
        return more
    end
    local canEdit = self.service:canEdit(record, true)
    local function put(allowed, caption, control)
        more[#more + 1] = allowed and { caption, control } or nil
    end
    if screen == "board" then
        local at = self.core.platform:serverTime() or 0
        put(canEdit, L.tournamentEditTitle, does.edit)
        put(
            canEdit and next(record.header.stages) ~= nil and at >= record.header.first,
            L.tournamentClose,
            does.close
        )
        put(competitions.adjustments:canAdjust(), L.adjust, does.adjust)
        put(competitions.removals:canRemove("T", self.key), L.eventRemove, does.delete)
    elseif screen == "stage" and canEdit then
        local stage = self.service:view(record, record.stages[self.stageID])
        put(not stage.source and not stage.confirmed, L.tournamentEnterPoints, does.points)
        put(
            not stage.source,
            stage.confirmed and L.tournamentReopen or L.tournamentConfirmStage,
            does.confirm
        )
        put(
            record.header.placement,
            stage.double and L.tournamentCountNormal or L.tournamentCountDouble,
            does.double
        )
        put(true, L.tournamentRemoveStage, does.remove)
    end
    return more
end

-- The crumbs, each with where B goes.
function View:shellPath()
    local screen, record = self.screen, self:record()
    if not screen or screen == "list" then
        return nil
    end
    local function back(target)
        return function()
            self:open(target)
        end
    end
    local path = { { text = L.tournaments, open = back("list") } }
    if screen == "create" then
        path[2] = { text = L.tournamentNew }
        return path
    elseif not record then
        return path
    end
    path[2] = { text = display(record.header.title), open = screen ~= "board" and back("board") or nil }
    local stage = (screen == "stage" or screen == "points") and record.stages[self.stageID]
    if stage then
        path[3] = {
            text = display(self.service:view(record, stage).title),
            open = screen ~= "stage" and back("stage") or nil,
        }
    end
    local title = Mouse.editorTitles[screen]
    if screen ~= "board" and screen ~= "stage" then
        path[#path + 1] = { text = title and L[title] or words.screens[screen] }
    end
    return path
end

function View:refresh()
    -- Who gives points by hand does it on the page of the mouse, larger.
    local own = self.screen ~= "adjustment"
    addon.GamepadStage.suit(self, own)
    self.over:SetScale(own and addon.GamepadStage.zoom or 1)
    Mouse.refresh(self)
    addon.GamepadStage.suit(self, self.screen ~= "adjustment")
    if self.screen ~= "adjustment" and self.content:IsShown() or self.editor and self.editor:IsShown() then
        -- Said in the page, beside what it is about.
        self.status:SetText("")
    end
    local told = (self.screen or "") .. (self.key or "") .. (self.stageID or "")
    if self.onTab and self.told ~= told then
        self.told = told
        self.onTab()
    end
end

function View.new(core, frame, heading)
    local self = Mouse.new(core, frame, heading, View)
    self.heading, self.signed = heading, true
    self.over = Pad.over(self.pane, self.confirm)
    self.dates.host = self.over
    self.pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    self.pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -addon.GamepadStage.margin, 0)
    return self
end
