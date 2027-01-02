local _, addon = ...
local L, Widgets, Model = addon.L, addon.Widgets, addon.CompetitionModel
local View, Pad, Look, Catalog = addon.PadRaces, addon.PadForm, addon.ScaglieUI, addon.NameCatalog
local Mouse = addon.CompetitionView
local Theme, Words, Parts = addon.Theme, addon.CalendarWords, addon.PadParts
local display, words = Widgets.display, L.padRaces

-- What who manages a race fills in, with the joystick (PadForm.lua): a new race and
-- its points, a result written by hand, the closing and the points of a rule changed
-- later. The fields of CompetitionView.lua stay out of sight and keep the values, so
-- that what is asked and how it is saved is the same: here each of them is a row.
local Forms = {}
Forms.__index = Forms

local durations = { 15, 30, 45, 60, 90, 120, 180, 240, 1440 }
local teamCounts = { 0, 2, 3, 4 }
local pointsGiven = { 1, 2, 3, 5, 10, 15, 20, 25, 50, 100 }
local quarter = 15

local function subject(kind)
    return { file = addon.Art.competitionPicture(kind) }
end

local function textOf(field)
    return addon.trim(field:GetText() or "")
end

-- One form for each screen, all drawn the same way.
local function formOf(self, name)
    local forms = self.raceForms or setmetatable({}, Forms)
    self.raceForms = forms
    local pane = CreateFrame("Frame", nil, self.pane)
    pane:SetAllPoints()
    forms[name] = Pad.new(self.core, pane, self.parent, self.heading)
    self[name] = pane
    return pane
end

function Forms:begin(screen, key)
    if self[screen] then
        self[screen]:begin(key)
    end
end

local function redraws(self)
    return function()
        self:refresh()
    end
end

local function hidden(self, pane, title, limit, numeric, step)
    return Pad.field(pane, { title = title, limit = limit, numeric = numeric, step = step }, redraws(self))
end

-- What the golden button said, which stays beside it until a choice changes.
local function answer(self)
    return self.message and L[self.message] or nil
end

-- A race --------------------------------------------------------------------------

function View:buildForm()
    local pane = formOf(self, "form")
    self.formMain = { scroll = self.raceForms.form.sheet.scroll }
    self.formFields = {
        title = hidden(self, pane, L.calendarTitle, 60),
        duration = hidden(self, pane, L.competitionDuration, 4, true, quarter),
        matches = hidden(self, pane, L.competitionMatches, 2, true),
        prize = hidden(self, pane, L.competitionPrize, 80),
        description = hidden(self, pane, L.competitionRules, 200),
        minimum = hidden(self, pane, L.calendarMinimum, 3, true),
        maximum = hidden(self, pane, L.calendarMaximum, 3, true),
    }
    local holder = CreateFrame("Frame", nil, pane)
    holder:Hide()
    self.start = self.dates:field(holder, 0, 0, true)
    self.start.changed = redraws(self)
    self.prizeInputs = Look.prizeInputs(holder)
    for place, input in ipairs(self.prizeInputs.inputs) do
        input.letterTitle, input.letterLimit, input.step = words.prizeOf:format(place), 5, 25
        input.wrote = redraws(self)
    end
end

local function change(self, name, pick)
    return function(value)
        self[name] = value
        self.message = nil
        if pick then
            pick(value)
        end
        self:refresh()
    end
end

local function kindRow(self)
    local values = {}
    for index, caption in ipairs(L.competitionKinds) do
        values[index] = { index, caption }
    end
    return {
        key = "kind",
        name = L.calendarActivity,
        value = L.competitionKinds[self.kind],
        choices = Pad.list(values, function()
            return self.kind
        end, function(kind)
            self:suggestDuration(kind)
            self.kind, self.message = kind, nil
            self.lootPick, self.lootOnlySelected = nil, false
            self:refresh()
        end),
        about = words.kindAbout,
    }
end

local function placeRow(self, battleground)
    if battleground then
        local values = { { Model.anyBattleground, L.competitionAnyBattleground } }
        for _, id in ipairs(Model.battlegroundMaps) do
            values[#values + 1] = { id, L.competitionBattlegrounds[id] }
        end
        return {
            key = "place",
            name = L.competitionBattlegroundScope,
            value = self:zoneName(self.formBattleground, Model.battleground),
            choices = Pad.list(values, function()
                return self.formBattleground
            end, change(self, "formBattleground")),
        }
    end
    local here = self.service:zone()
    return {
        key = "place",
        name = L.competitionZone,
        value = self.formZone and display(self:zoneName(self.formZone)) or L.padForm.choose,
        verb = L.gamepadPage.choose,
        press = function()
            local zones, issue = Catalog.zones(self.core.platform, here)
            self.picker:open(L.pickerZone, function(query)
                return zones and Catalog.results(zones, query), issue
            end, function(row)
                change(self, "formZone")(row.id)
            end)
        end,
        about = words.zoneAbout,
    }
end

local function durationRow(self)
    local field, values = self.formFields.duration, {}
    local minutes = tonumber(field:GetText()) or 0
    for index, value in ipairs(durations) do
        values[index] = { value, Words.lasting(value) }
    end
    local function set(value)
        field:SetText(tostring(value))
        self:refresh()
    end
    return {
        key = "duration",
        name = L.calendarFactDuration,
        value = Words.lasting(minutes),
        turn = function(step)
            set(math.max(Model.minimumDuration, math.min(1440, minutes + step * quarter)))
        end,
        choices = Pad.list(values, function()
            return minutes
        end, set),
    }
end

-- How many battlegrounds count, and how they make the score.
local function matchRows(self, rows)
    local number = tonumber(textOf(self.formFields.matches))
    rows[#rows + 1] = {
        key = "matches",
        name = L.competitionMatches,
        value = number and tostring(number) or words.allMatches,
        turn = function(step)
            local wanted = math.max(0, math.min(10, (number or 0) + step))
            self.formFields.matches:SetText(wanted > 0 and tostring(wanted) or "")
            self:refresh()
        end,
        about = L.competitionMatchesHint,
    }
    if number and number > 1 then
        local values = {}
        for index, caption in ipairs(L.competitionScoringModes) do
            values[index] = { index, caption }
        end
        rows[#rows + 1] = {
            key = "scoring",
            name = L.competitionScoring,
            value = L.competitionScoringModes[self.scoring],
            choices = Pad.list(values, function()
                return self.scoring
            end, change(self, "scoring")),
        }
    end
end

local function playerRows(self, rows)
    local modes = {}
    for index, count in ipairs(teamCounts) do
        modes[index] = { count, count > 0 and L.competitionTeams:format(count) or L.competitionSolo }
    end
    rows[#rows + 1] = {
        key = "teams",
        name = L.competitionMode,
        value = self.teamCount > 0 and L.competitionTeams:format(self.teamCount) or L.competitionSolo,
        choices = Pad.list(modes, function()
            return self.teamCount
        end, change(self, "teamCount")),
    }
    rows[#rows + 1] = {
        key = "hidden",
        name = L.competitionVisibility,
        value = self.hidden and L.competitionHidden or L.competitionPublic,
        choices = Pad.list({ { false, L.competitionPublic }, { true, L.competitionHidden } }, function()
            return self.hidden
        end, change(self, "hidden")),
        about = self.hidden and L.competitionHiddenHint or words.publicAbout,
    }
    for _, level in ipairs({ { "minimum", L.calendarMinimum }, { "maximum", L.calendarMaximum } }) do
        rows[#rows + 1] = Pad.levelRow(self.formFields[level[1]], level[1], level[2], redraws(self))
    end
end

-- The points of a rule: left and right change them, A has those most used and the
-- way to take the rule off.
local function ruleRow(self, kind, rule, index, leaves)
    local function set(points)
        if points == false then
            self.rules:change(kind, rule.id, nil, true)
        else
            self.message = self.rules:change(kind, rule.id, points)
        end
        self:refresh()
    end
    local values = {}
    for at, points in ipairs(pointsGiven) do
        values[at] = { points, Look.points(points) }
    end
    if leaves then
        values[#values + 1] = { false, L.lootRemove }
    end
    return {
        key = "rule:" .. rule.id,
        name = display(self.rules:name(kind, rule.id, index)),
        item = kind <= 2 and rule.id or nil,
        nameColor = Theme.colors.text,
        value = Look.points(rule.points),
        turn = function(step)
            local points = math.max(1, math.min(Model.maximumRulePoints, rule.points + step))
            if points ~= rule.points then
                set(points)
            end
        end,
        choices = Pad.list(values, function()
            return rule.points
        end, set),
        about = leaves and words.ruleAbout or nil,
    }
end

local function pointRows(self, rows, battleground)
    local kind = self.kind
    rows[#rows + 1] = { title = L.competitionPoints }
    if battleground then
        for id, caption in ipairs(L.competitionBattlegroundRules) do
            local at, points = self.rules:find(kind, id)
            if at then
                rows[#rows + 1] = ruleRow(self, kind, { id = id, points = points }, id, true)
            else
                rows[#rows + 1] = {
                    key = "rule:" .. id,
                    name = caption,
                    value = L.gamepadPage.off,
                    color = Theme.colors.muted,
                    verb = L.gamepadPage.change,
                    turn = function()
                        self.message = self.rules:change(kind, id, 1)
                        self:refresh()
                    end,
                    press = function()
                        self.message = self.rules:change(kind, id, 1)
                        self:refresh()
                    end,
                    about = words.offAbout,
                }
            end
        end
        return
    end
    local rules = self.rules.drafts[kind]
    rows[#rows + 1] = {
        key = "loot",
        name = L.lootRules,
        value = #rules > 0 and ("%d / %d"):format(#rules, Model.maximumRules) or L.padForm.choose,
        verb = L.gamepadPage.open,
        press = function()
            self:chooseLoot()
        end,
        about = #rules == 0 and L.competitionNoRules or words.lootAbout,
    }
    if kind == 2 then
        rows[#rows + 1] = {
            key = "drops",
            name = words.drops,
            value = self.creatureDrops == true,
            set = change(self, "creatureDrops"),
            about = words.dropsAbout,
        }
    end
    for index, rule in ipairs(rules) do
        rows[#rows + 1] = ruleRow(self, kind, rule, index, true)
    end
end

local function prizeRows(self, rows, over)
    rows[#rows + 1] = { title = L.competitionFormSections.prizes }
    for place, input in ipairs(over and {} or self.prizeInputs.inputs) do
        rows[#rows + 1] = {
            key = "prize:" .. place,
            name = words.prizeOf:format(place),
            value = textOf(input) == "" and "0" or nil,
            field = input,
            about = place == 1 and words.prizeAbout or nil,
        }
    end
    rows[#rows + 1] = { key = "prize", name = words.otherPrize, field = self.formFields.prize }
    rows[#rows + 1] = { key = "note", name = L.padForm.note, field = self.formFields.description }
end

-- What the race says, as its page will.
local function formSummary(self, form)
    local start, rules = self.start:value(), self.rules.drafts[self.kind]
    local minutes = tonumber(self.formFields.duration:GetText()) or 0
    local prizes, valid = self.prizeInputs:values()
    return {
        title = textOf(self.formFields.title) ~= "" and display(textOf(self.formFields.title))
            or words.untitled,
        text = L.competitionKinds[self.kind] .. " · " .. display(
            self:zoneName(self:formZoneFor(self.kind), self.kind)
        ),
        facts = {
            {
                L.calendarFactWhen,
                start and Words.sentence(Words.shortMoment(start, self.core.platform:serverTime())) or "–",
            },
            { L.calendarFactDuration, Words.lasting(minutes) },
            { L.competitionPoints, #rules == 1 and words.oneRule or words.manyRules:format(#rules) },
            { L.competitionPrizeCaption, valid and Look.prizeLine(prizes) or L.padForm.nobody },
            form.locked and { words.locked, words.lockedAbout } or nil,
        },
    }
end

local written = { "title", "description", "prize" }

function View:openForm(template, editing)
    self:need("form")
    local fields = {}
    for _, name in ipairs(written) do
        fields[name] = self.formFields[name]
    end
    local kept = Pad.unsent(self, fields, template == nil)
    Mouse.openForm(self, template, editing)
    if next(kept) and self.screen == "form" then
        Pad.bringBack(fields, kept)
        self:refresh()
    end
end

function View:publish()
    Mouse.publish(self)
    if self.screen ~= "form" then
        Pad.sent(self)
    end
end

function View:refreshForm()
    local record = self.editing and self.service:get(self.editing)
    if self.editing and not record then
        -- Deleted for the whole guild while its form was open.
        self.editing = nil
        self:show("board", "competitionRemoved")
        return
    end
    local form, rows = self:formState(record), {}
    local at = self.core.platform:serverTime()
    if not form.fixed then
        rows[1] = kindRow(self)
    end
    rows[#rows + 1] = { key = "title", name = L.calendarTitle, field = self.formFields.title }
    if form.open then
        rows[#rows + 1] = placeRow(self, form.battleground)
        rows[#rows + 1] = Pad.dayRow(self.start, at, self.dates)
        rows[#rows + 1] = Pad.hourRow(self.start, redraws(self))
    end
    if not form.over then
        rows[#rows + 1] = durationRow(self)
    end
    if form.open then
        rows[#rows + 1] = { title = L.competitionFormSections.play }
        if form.battleground then
            matchRows(self, rows)
        end
        playerRows(self, rows)
        pointRows(self, rows, form.battleground)
    end
    prizeRows(self, rows, form.over)
    self.raceForms.form:draw({
        title = form.title or L.competitionNew,
        text = form.fixed and L.competitionEditing or L.competitionEmptyHint,
        subject = subject(self.kind),
        rows = rows,
        summary = formSummary(self, form),
        answer = answer(self),
        gold = {
            form.fixed and L.competitionSaveEdit or L.competitionPublish,
            function()
                self:publish()
            end,
            textOf(self.formFields.title) == "" and words.untitled
                or form.open and #self.rules.drafts[self.kind] == 0 and L.competitionNoRules
                or nil,
        },
    })
end

-- What gives points: X puts a piece in the race, «Altro» takes it off ---------------------

function View:buildLootRules()
    local page = CreateFrame("Frame", nil, self.pane)
    page:SetAllPoints()
    self.lootRules, self.lootDirty = page, true
    self.lootSearch = Pad.field(page, { title = L.lootSearch, limit = 60 }, function()
        self.lootDirty = true
        self:refresh()
    end)
    self.lootPoints = Pad.field(page, { numeric = true })
    page.list = addon.PadList.new(self.core, page, function(key)
        self.lootOnlySelected, self.lootDirty = key == "chosen", true
        self:refresh()
    end)
    page.find = Parts.hidden(page, function()
        addon.GamepadPage.write(self.lootSearch)
    end)
    page.other = Parts.hidden(page, function()
        self:chooseRule()
    end)
    page.drop = Parts.hidden(page, function()
        local entry = page.list.shown
        if entry and entry.rule then
            self:changeRule(entry.rule, true)
        end
    end)
end

function View:changeRule(id, remove)
    self.message = self.rules:change(self.kind, id, 1, remove)
    self.lootDirty = true
    self:refresh()
end

--- A piece or a creature found by name enters the race at once.
function View:selectLootItem(id)
    if not self.rules:find(self.kind, id) then
        self.message = self.rules:change(self.kind, id, 1)
    end
    self.lootDirty = true
    self:refresh()
end

function View:lootChoices()
    local more, page = {}, self.lootRules
    if page.list.shown and page.list.shown.rule then
        more[1] = { L.lootRemove, page.drop }
    end
    more[#more + 1] = { L.lootSearch, page.find }
    if self.kind < 4 then
        more[#more + 1] = { self.kind == 3 and L.competitionUseCreature or L.pickerItem, page.other }
    end
    return more
end

local function lootEntry(self, row)
    local kind = self.kind
    local chosen = row.points ~= nil
    return {
        key = "loot:" .. row.id,
        name = display(row.name),
        item = kind <= 2 and row.id or nil,
        icon = kind > 2 and "check" or nil,
        value = chosen and Look.points(row.points) or nil,
        text = not row.localLoot and not chosen and words.suggested or nil,
        primary = not chosen and {
            words.add,
            function()
                self:changeRule(row.id)
            end,
        } or nil,
        rule = chosen and row.id or nil,
        sheet = function()
            return {
                title = display(row.name),
                text = chosen and Look.points(row.points) or words.outOfRace,
                subject = subject(kind),
                note = chosen and words.turnInForm or nil,
            }
        end,
    }
end

function View:refreshLootRules()
    if self.rules:requestNames() then
        self.lootDirty = true
    end
    local query = Catalog.key(self.lootSearch:GetText() or "")
    local rows =
        self.rules:catalogue(self.kind, self.lootZone, self.creatureDrops, self.lootOnlySelected, query)
    local entries = {}
    for index, row in ipairs(rows) do
        entries[index] = {
            key = "loot:" .. row.id,
            make = function()
                return lootEntry(self, row)
            end,
        }
    end
    local empty = self.kind == 3 and L.competitionPickCreature
        or self.rules:loading() and L.lootLoadingNames
        or L.lootNoResults
    self.lootRules.list:set({
        { "all", query ~= "" and ("«%s»"):format(textOf(self.lootSearch)) or L.lootAll },
        { "chosen", words.chosen, #self.rules.drafts[self.kind] },
    }, self.lootOnlySelected and "chosen" or "all", entries, not entries[1] and empty or nil)
end

-- A result by hand --------------------------------------------------------------------

function View:buildScore()
    local pane = formOf(self, "score")
    self.scoreFields = {
        target = hidden(self, pane, L.competitionMember, 80),
        amount = hidden(self, pane, L.competitionAmount, 4, true),
        reason = hidden(self, pane, words.reason, 120),
    }
    self.opponent = hidden(self, pane, L.competitionOpponent, 80)
    local holder = CreateFrame("Frame", nil, pane)
    holder:Hide()
    self.observed = self.dates:field(holder, 0, 0, true)
    self.observed.changed = redraws(self)
end

-- The enrolled members; their name goes in the field that is read when saving.
local function playerRow(self, record, key, field, name, without)
    local values = {}
    for _, row in ipairs(Model.board(record, true)) do
        local member = self:member(row.key)
        if member ~= without then
            values[#values + 1] = { member, member }
        end
    end
    return {
        key = key,
        name = name,
        value = textOf(field) ~= "" and display(textOf(field)) or L.padForm.choose,
        choices = Pad.list(values, function()
            return field:GetText()
        end, function(member)
            field:SetText(member)
            self.message = nil
            self:refresh()
        end),
        off = not values[1] and words.nobodyIn or nil,
    }
end

function View:refreshScore(record)
    local row, fields, at = record.event, self.scoreFields, self.core.platform:serverTime()
    local rows = { playerRow(self, record, "target", fields.target, words.who) }
    if row.kind == 4 then
        rows[2] = playerRow(self, record, "opponent", self.opponent, words.against, fields.target:GetText())
    end
    local rules = {}
    for index, rule in ipairs(row.rules) do
        rules[index] = {
            rule.id,
            L.lootItemScore:format(display(self.rules:name(row.kind, rule.id, index)), rule.points),
        }
    end
    rows[#rows + 1] = {
        key = "rule",
        name = L.competitionRuleCaption,
        value = self.scoreRule and display(self.rules:name(row.kind, self.scoreRule)) or L.padForm.choose,
        choices = Pad.list(rules, function()
            return self.scoreRule
        end, change(self, "scoreRule")),
    }
    if row.kind ~= 4 then
        rows[#rows + 1] = { key = "amount", name = L.competitionAmount, field = fields.amount }
    end
    if row.matches and row.matches > 1 then
        local matches = {}
        for index = 1, row.matches do
            matches[index] = { index, L.competitionMatch:format(index, row.matches) }
        end
        rows[#rows + 1] = {
            key = "match",
            name = words.match,
            value = L.competitionMatch:format(self.matchPick, row.matches),
            choices = Pad.list(matches, function()
                return self.matchPick
            end, change(self, "matchPick")),
        }
    end
    rows[#rows + 1] = {
        key = "now",
        name = words.now,
        value = self.useNow == true,
        set = change(self, "useNow"),
        about = words.nowAbout,
    }
    if not self.useNow then
        -- A result is of before: the days go back to the start of the race.
        rows[#rows + 1] = Pad.dayRow(self.observed, math.min(at, row.start), self.dates)
        rows[#rows + 1] = Pad.hourRow(self.observed, redraws(self))
    end
    rows[#rows + 1] = { key = "reason", name = words.why, field = fields.reason, about = words.reasonAbout }
    local observed = self.useNow and at or self.observed:value()
    local outside = not observed or observed > at or observed < row.start or observed >= Model.limit(row)
    local missing = textOf(fields.target) == "" and words.whoFirst
        or not self.scoreRule and L.competitionChooseRule
        or outside and words.outside
        or textOf(fields.reason) == "" and words.reasonAbout
        or nil
    self.raceForms.score:draw({
        title = L.competitionRecord,
        text = L.competitionScoreHelp,
        subject = subject(row.kind),
        rows = rows,
        summary = {
            title = display(row.title),
            text = textOf(fields.target) ~= "" and display(textOf(fields.target)) or "",
            facts = self.scoreRule
                    and {
                        { L.competitionRuleCaption, display(self.rules:name(row.kind, self.scoreRule)) },
                        { L.competitionAmount, textOf(fields.amount) },
                    }
                or nil,
        },
        answer = answer(self),
        gold = {
            L.competitionScoreSave,
            function()
                local current = self.service:get(self.key)
                if current then
                    self:saveScore(current)
                else
                    self:refresh()
                end
            end,
            missing,
        },
    })
end

-- The closing ---------------------------------------------------------------------------

function View:buildUnfinished()
    local card = addon.PadCard.new(self.core, self.pane, self.parent, self.heading)
    self.waitingCard, self.unfinished = card, card.pane
end

function View:refreshUnfinished(record)
    local waiting, rows = Model.unfinished(record), {}
    if #waiting == 0 then
        -- The last results arrived while the warning was open.
        return self:show("final")
    end
    for index, row in ipairs(waiting) do
        rows[index] = {
            "members",
            self:member(row.guid),
            L.competitionMatchesPlayed:format(row.played, record.event.matches),
        }
    end
    self.waitingCard:draw({
        title = L.competitionUnfinished,
        text = display(record.event.title),
        subject = subject(record.event.kind),
        parts = { { L.competitionWaitingFor, rows, 2 } },
        actions = {
            { title = L.competitionTerminate },
            { text = L.competitionUnfinishedHelp },
            {
                L.competitionWait,
                function()
                    self:show("detail")
                end,
                gold = true,
            },
            {
                L.competitionSealAnyway,
                function()
                    self:show("final")
                end,
            },
        },
    })
end

function View:buildFinal()
    local pane = formOf(self, "final")
    self.finalFields = {
        winner = hidden(self, pane, L.competitionTieWinner, 80),
        reason = hidden(self, pane, words.reason, 120),
    }
end

-- Nothing opens a closed race again, and X is also what led here: asked once more.
local function askSeal(self)
    self.confirm:ask({
        title = L.competitionSeal,
        text = words.sealHelp,
        actions = {
            {
                L.competitionSeal,
                "red",
                function()
                    local current = self.service:get(self.key)
                    if current then
                        self:closeRace(current)
                    else
                        self:refresh()
                    end
                end,
            },
        },
    })
end

function View:refreshFinal(record)
    local board, rows, team = self.service:standings(record), {}, record.event.teams > 0
    local values, tied = { { "", words.shared } }, 0
    local first = board[1] and board[1].rank
    for index, entry in ipairs(board) do
        local name = team and L.competitionTeam:format(entry.key) or self:member(entry.key)
        if index <= 8 then
            rows[index] = { "members", ("%d. %s"):format(entry.rank, name), Look.points(entry.total) }
        end
        if entry.rank == first then
            tied = tied + 1
            values[#values + 1] = { team and tostring(entry.key) or name, name }
        end
    end
    local winner = self.finalFields.winner
    local shown = words.shared
    for _, value in ipairs(values) do
        shown = value[1] == winner:GetText() and value[2] or shown
    end
    local choices = {}
    if tied > 1 then
        choices[1] = {
            key = "winner",
            name = L.competitionTie,
            value = shown,
            choices = Pad.list(values, function()
                return winner:GetText() or ""
            end, function(value)
                winner:SetText(value)
                self:refresh()
            end),
            about = words.tieAbout,
        }
    end
    local decided = textOf(winner) ~= ""
    choices[#choices + 1] = {
        key = "reason",
        name = words.why,
        field = self.finalFields.reason,
        about = decided and words.reasonAbout or words.reasonFree,
    }
    self.raceForms.final:draw({
        title = L.competitionSeal,
        text = display(record.event.title),
        subject = subject(record.event.kind),
        rows = choices,
        summary = {
            title = L.competitionResults,
            text = L.competitionFinalReview,
            parts = rows[1] and { { words.ahead, rows } } or nil,
        },
        answer = answer(self),
        gold = {
            L.competitionSeal,
            function()
                askSeal(self)
            end,
            decided and textOf(self.finalFields.reason) == "" and words.reasonAbout or nil,
        },
    })
end

-- The points of a rule of a closed race ---------------------------------------------------

function View:buildHistoryReprice()
    local pane = formOf(self, "historyReprice")
    self.repriceInput = hidden(self, pane, L.competitionRepriceValue, 4, true)
end

function View:refreshHistoryReprice()
    local draft, selected = self:currentHistoryReprice()
    if not draft then
        self.repriceDraft = nil
        return self:show("history", "competitionRepriceStale")
    end
    local kind, values = self.historyEntry.competitionKind, {}
    for index, option in ipairs(draft.options) do
        values[index] = { index, display(self.rules:name(kind, option.rule, index)) }
    end
    local rule = values[draft.index][2]
    local points = tonumber(self.repriceInput:GetText())
    local changed = points and points > 0 and points ~= selected.points
    self.raceForms.historyReprice:draw({
        title = L.competitionReprice,
        text = self.historyEntry.title and display(self.historyEntry.title) or L.competitionHistoricTitle,
        subject = subject(kind),
        rows = {
            {
                key = "rule",
                name = L.competitionRuleCaption,
                value = rule,
                choices = Pad.list(values, function()
                    return draft.index
                end, function(index)
                    draft.index = index
                    self.repriceInput:SetText(tostring(draft.options[index].points))
                    self:refresh()
                end),
            },
            { key = "points", name = L.competitionRepriceValue, field = self.repriceInput },
        },
        summary = {
            title = rule,
            text = changed and L.competitionRepriceSummary:format(rule, selected.points, points)
                or L.competitionRepriceRule:format(rule, selected.points),
        },
        answer = answer(self),
        gold = {
            L.competitionRepriceConfirm,
            function()
                draft.newPoints = points
                self:saveHistoryReprice()
            end,
            not changed and words.samePoints or nil,
        },
    })
end
