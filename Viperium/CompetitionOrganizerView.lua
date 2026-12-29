local _, addon = ...
-- Gare: the screens of who manages a race, with the race beside them: a result
-- written by hand, who has not finished yet and the closing.
local L, Widget, Model = addon.L, addon.Widgets, addon.CompetitionModel
local Theme, PageParts, Picker = addon.Theme, addon.PageParts, addon.NamePicker
local colors, sizes = Theme.colors, Theme.sizes
local View = addon.CompetitionView
local ui = View.ui
local panel, field, place, values = ui.panel, ui.field, ui.place, ui.values

-- The page of a form with its actions at the foot and the race beside it.
function View:formPage(title, back)
    local frame = panel(self.pane)
    frame.back = self:back(frame, back)
    frame.card = Theme.panel(frame, title)
    frame.aside = PageParts.aside(frame, self.core)
    return frame, frame.card.body
end

--- The race in the panel beside a form, with its rules or its standings.
function View:showAside(frame, record, standings, note)
    local width = self:size()
    local inner = PageParts.beside(frame.card, frame.aside, width, 34, 22) - 2 * sizes.panelPadding
    local row, rows = record.event, {}
    Theme.setTrail(frame.back, Widget.display(row.title))
    if standings then
        for _, entry in ipairs(self.service:standings(record)) do
            rows[#rows + 1] = {
                ("%d. %s"):format(
                    entry.rank,
                    row.teams > 0 and L.competitionTeam:format(entry.key) or self:member(entry.key)
                ),
                L.competitionPointsValue:format(entry.total),
            }
        end
    else
        for index, rule in ipairs(row.rules) do
            rows[index] = {
                Widget.display(self.rules:name(row.kind, rule.id, index)),
                L.competitionPointsValue:format(rule.points),
            }
        end
    end
    frame.aside:set({
        file = addon.Art.competitionPicture(row.kind),
        title = Widget.display(row.title),
        meta = Widget.display(self:zoneName(row.zone, row.kind)),
        caption = standings and L.competitionResults or L.competitionRulesCaption,
        rows = rows,
        note = note,
    })
    return inner
end

function View:buildScore()
    local frame, body = self:formPage(L.competitionRecord, "detail")
    self.score = frame
    self.scoreFields = {
        target = field(body, L.competitionMember, 0, 0, 200, 80),
        amount = field(body, L.competitionAmount, 0, 0, 120, 8),
        reason = field(body, L.competitionReason, 0, 0, 200, 120),
    }
    -- The enrolled members, so that nobody has to type a full name.
    self.scorePlayers = Picker.dropdown(body, L.competitionChoosePlayer, 150, 0, 0, function(_, menu)
        local record = self.service:get(self.key)
        for _, row in ipairs(record and Model.board(record, true) or {}) do
            local name = self:member(row.key)
            menu:CreateRadio(name, function()
                return self.scoreFields.target:GetText() == name
            end, function()
                self.scoreFields.target:SetText(name)
                self:refresh()
            end, row.key)
        end
    end)
    self.scoreWhen = Theme.caption(body, L.competitionWhen)
    self.observed = self.dates:field(body, 0, 0, true)
    self.observedNow = Theme.actionButton(body, "secondary", L.competitionUseNow, 194, function()
        self.useNow = false
        self:refresh()
    end, 30)
    self.resetObserved = Theme.actionButton(body, "secondary", L.dateNow, 85, function()
        self.useNow = true
        self:refresh()
    end, 30)
    self.scoreRuleCaption = Theme.caption(body, L.competitionRuleCaption)
    self.scoreChoice = Picker.dropdown(body, L.competitionChooseRule, 209, 0, 0, function(_, menu)
        local record = self.service:get(self.key)
        if record then
            for index, rule in ipairs(record.event.rules) do
                menu:CreateRadio(
                    Widget.display(self.rules:name(record.event.kind, rule.id, index)),
                    function(value)
                        return value == self.scoreRule
                    end,
                    function(value)
                        self.scoreRule = value
                        self:refresh()
                    end,
                    rule.id
                )
            end
        end
    end)
    for _, control in ipairs({ self.scorePlayers, self.scoreChoice }) do
        control:SetHeight(30)
        Theme.styleDropdown(control)
    end
    self.scoreMatch = Theme.actionButton(
        body,
        "secondary",
        "",
        165,
        self:onRecord(function(record)
            self.matchPick = self.matchPick % record.event.matches + 1
            self:refresh()
        end),
        30
    )
    self.opponent = field(body, L.competitionOpponent, 0, 0, 200, 80)
    self.scoreHelp = Theme.text(body, "meta", colors.secondary)
    self.scoreHelp:SetWordWrap(true)
    self.scoreSave = Theme.actionButton(
        body,
        "primary",
        L.competitionScoreSave,
        140,
        self:onRecord(function(record)
            self:saveScore(record)
        end),
        34
    )
    self.scoreSave:SetPoint("BOTTOMRIGHT")
    self.scoreHelp:SetPoint("BOTTOMLEFT")
    self.scoreHelp:SetPoint("BOTTOMRIGHT", self.scoreSave, "BOTTOMLEFT", -12, 0)
end

function View:refreshScore(record)
    local inner = self:showAside(self.score, record, false)
    local row = record.event
    local duel = row.kind == 4
    local function pin(control, x, y, width)
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", x, y)
        if width then
            control:SetWidth(width)
        end
    end
    local gap = 12
    local half = math.floor((inner - gap) / 2)
    local _, height = self:size()
    -- A low window has its rows closer together.
    local step = height < 420 and 48 or 60
    local y = 0
    local players = next(record.players) ~= nil
    local pick = math.min(170, math.floor(inner * 0.4))
    self.scorePlayers:SetShown(players)
    place(self.scoreFields.target, 0, y, inner - (players and pick + gap or 0))
    pin(self.scorePlayers, inner - pick, y - 18, pick)
    y = y - step
    if duel then
        place(self.opponent, 0, y, inner)
        y = y - step
    end
    self.opponent:SetShown(duel)
    self.opponent.viperiumCaption:SetShown(duel)
    pin(self.scoreRuleCaption, 0, y)
    pin(self.scoreChoice, 0, y - 18, half)
    Picker.caption(
        self.scoreChoice,
        self.scoreRule and Widget.display(self.rules:name(row.kind, self.scoreRule))
            or L.competitionChooseRule
    )
    place(self.scoreFields.amount, half + gap, y, math.min(120, half))
    y = y - step
    pin(self.scoreWhen, 0, y)
    pin(self.observed.frame, 0, y - 18)
    pin(self.observedNow, 0, y - 18, math.ceil(Theme.textWidth(self.observedNow.label, 7)) + 26)
    self.observed.frame:SetShown(not self.useNow)
    self.observedNow:SetShown(self.useNow)
    self.resetObserved:SetShown(not self.useNow)
    pin(self.resetObserved, 230, y - 18)
    local matches = row.matches
    self.scoreMatch:SetShown(matches and matches > 1 or false)
    if matches then
        self.scoreMatch:SetText(L.competitionMatch:format(self.matchPick, matches))
        pin(self.scoreMatch, math.max(half + gap, self.useNow and 0 or 323), y - 18, 130)
    end
    y = y - step
    -- The save button shares the line in a low window.
    place(self.scoreFields.reason, 0, y, height < 420 and inner - 152 or inner)
    self.scoreHelp:SetText(L.competitionScoreHelp)
    self.scoreHelp:SetShown(height >= 420 and not duel)
end

function View:openScore(record)
    local at = self.core.platform:serverTime()
    if not at then
        return
    end
    self:need("score")
    self.useNow, self.matchPick = true, 1
    self.observed:set(at)
    self.opponent:SetText("")
    for key, control in pairs(self.scoreFields) do
        control:SetText(key == "amount" and "1" or "")
    end
    local rules = record.event.rules
    self.scoreRule = #rules == 1 and rules[1].id or nil
    self:show("score")
end

function View:saveScore(record)
    local f = values(self.scoreFields)
    local target = addon.RosterReader.resolve(self.core.roster, f.target)
    local opponent
    if record.event.kind == 4 then
        local member = addon.RosterReader.resolve(self.core.roster, addon.trim(self.opponent:GetText() or ""))
        opponent = member and member.guid
    end
    local at = self.core.platform:serverTime()
    local observed = self.useNow and at or self.observed:value()
    if not observed then
        self:show("score", "calendarInvalidDate")
        return
    end
    local result = target
            and self.service:score(
                record,
                target.guid,
                self.scoreRule,
                tonumber(f.amount),
                f.reason,
                observed,
                record.event.zone,
                opponent,
                self.matchPick
            )
        or "competitionInvalidScore"
    self:show(
        (result == "competitionSaved" or result == "competitionSubmitted") and "detail" or "score",
        result
    )
end

-- Who has not played every battleground yet, before the race is ended.
function View:buildUnfinished()
    local frame, body = self:formPage(L.competitionUnfinished, "detail")
    self.unfinished = frame
    self.unfinishedPanel = frame.card
    self.unfinishedRows = {}
    for index = 1, 10 do
        local row = Theme.text(body, "body", colors.text)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 30 - 6)
        row:SetPoint("TOPRIGHT", 0, -(index - 1) * 30 - 6)
        row:SetWordWrap(false)
        row.rule = Theme.rectangle(body, colors.divider, "BORDER")
        row.rule:SetHeight(1)
        row.rule:SetPoint("TOPLEFT", 0, -index * 30)
        row.rule:SetPoint("TOPRIGHT", 0, -index * 30)
        self.unfinishedRows[index] = row
    end
    local help = Theme.text(body, "meta", colors.secondary)
    help:SetPoint("BOTTOMLEFT", 0, 46)
    help:SetPoint("BOTTOMRIGHT", 0, 46)
    help:SetWordWrap(true)
    help:SetText(L.competitionUnfinishedHelp)
    self.waitAction = Theme.actionButton(body, "primary", L.competitionWait, 130, function()
        self:show("detail")
    end, 34)
    self.waitAction:SetPoint("BOTTOMRIGHT")
    self.sealAnyway = Theme.actionButton(body, "red", L.competitionSealAnyway, 170, function()
        self:show("final")
    end, 34)
    self.sealAnyway:SetPoint("RIGHT", self.waitAction, "LEFT", -8, 0)
end

function View:refreshUnfinished(record)
    local waiting = Model.unfinished(record)
    if #waiting == 0 then
        -- The last results arrived while the warning was open.
        self:show("final")
        return
    end
    self:showAside(self.unfinished, record, true)
    local _, height = self:size()
    local size =
        math.max(1, math.min(#self.unfinishedRows, math.floor((height - 34 - 22 - 34 - 24 - 90) / 30)))
    self.unfinishedPanel.count:SetText(tostring(#waiting))
    -- The last line says how many do not fit.
    local shown = #waiting > size and size - 1 or #waiting
    for index, control in ipairs(self.unfinishedRows) do
        local row = index <= shown and waiting[index] or nil
        local text
        if row then
            text = L.competitionUnfinishedRow:format(
                self:member(row.guid),
                row.played,
                record.event.matches,
                row.left == 1 and L.competitionMissingOne or L.competitionMissingMany:format(row.left)
            )
        elseif index == shown + 1 and shown < #waiting then
            text = L.competitionUnfinishedMore:format(#waiting - shown)
        end
        control:SetShown(text ~= nil)
        control.rule:SetShown(text ~= nil)
        control:SetText(text or "")
    end
end

function View:buildFinal()
    local frame, body = self:formPage(L.competitionSeal, "detail")
    self.final = frame
    self.finalReview = Theme.text(body, "body", colors.text)
    self.finalReview:SetWordWrap(true)
    self.finalReview:SetText(L.competitionFinalReview)
    self.finalHeading = PageParts.heading(body, L.competitionTie)
    self.finalHelp = Theme.text(body, "meta", colors.secondary)
    self.finalHelp:SetWordWrap(true)
    self.finalHelp:SetText(L.competitionTieHelp)
    self.finalFields = {
        winner = field(body, L.competitionTieWinner, 0, 0, 200, 80),
        reason = field(body, L.competitionReason, 0, 0, 200, 120),
    }
    self.finalSave = Theme.actionButton(
        body,
        "primary",
        L.competitionSeal,
        158,
        self:onRecord(function(record)
            local f = values(self.finalFields)
            local winner
            if f.winner ~= "" then
                if record.event.teams > 0 then
                    winner = f.winner:match("^[1-4]$")
                else
                    local member = addon.RosterReader.resolve(self.core.roster, f.winner)
                    winner = member and member.guid
                end
                if not winner then
                    self:show("final", "competitionInvalidTie")
                    return
                end
            end
            local result = self.service:finalize(record, winner, f.reason)
            self:show(result == "competitionFinalized" and "detail" or "final", result)
        end),
        34
    )
    self.finalSave:SetPoint("BOTTOMRIGHT")
end

function View:refreshFinal(record)
    local inner = self:showAside(self.final, record, true)
    local y = 0
    local _, height = self:size()
    -- A low window keeps the warning and the fields.
    local low = height < 420
    self.finalHeading:SetShown(not low)
    self.finalHelp:SetShown(not low)
    for _, control in
        ipairs(low and { self.finalReview } or {
            self.finalReview,
            self.finalHeading,
            self.finalHelp,
        })
    do
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", 0, y)
        control:SetWidth(inner)
        local tall = control == self.finalHeading and 20
            or math.max(16, math.ceil(control:GetStringHeight() or 16))
        y = y - tall - (low and 8 or 12)
    end
    place(self.finalFields.winner, 0, y, inner)
    place(self.finalFields.reason, 0, y - (low and 50 or 60), inner)
end
