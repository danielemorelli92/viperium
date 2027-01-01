local _, addon = ...
-- Gare: the form of a race, new, copied or to change: kind, place, time, how
-- it is played and prizes. Its points are in CompetitionPointsView.
local L, Widget, Model = addon.L, addon.Widgets, addon.CompetitionModel
local Theme, PageParts, Catalog = addon.Theme, addon.PageParts, addon.NameCatalog
local colors, sizes = Theme.colors, Theme.sizes
local View = addon.CompetitionView
local ui = View.ui
local panel, field, place, values = ui.panel, ui.field, ui.place, ui.values

local teamCounts = { 0, 2, 3, 4 }

function View:buildForm()
    local frame = panel(self.pane)
    self.form = frame
    self.formBack = Theme.backLink(frame, L.calendarBack, function()
        self:show(self.editing and "detail" or "board")
    end)
    self.formBack:SetPoint("TOPLEFT")
    local main, content = Theme.scrollPanel(frame, L.competitionNew)
    main:SetPoint("TOPLEFT", 0, -34)
    main:SetPoint("BOTTOMLEFT", 0, 22)
    self.formMain, self.formContent = main, content
    local points = Theme.panel(frame, L.competitionPoints)
    points:SetPoint("TOPRIGHT", 0, -34)
    points:SetPoint("BOTTOMRIGHT", 0, 22)
    main:SetPoint("RIGHT", points, "LEFT", -sizes.gap, 0)
    self.formPoints = points
    self.kindCaption = Theme.caption(content, L.calendarActivity)
    local function chooseKind(index)
        self:suggestDuration(index)
        self.kind = index
        self.lootPick, self.lootOnlySelected = nil, false
        self:clearLootSearch()
        self:refresh()
    end
    self.kindControl = Theme.choices(content, L.competitionKinds, chooseKind)
    -- The same choice as pictures, over the panels of a roomy window.
    local pictures = {}
    for index, caption in ipairs(L.competitionKinds) do
        pictures[index] = { addon.Art.competitionPicture(index), caption }
    end
    self.kindTiles = PageParts.tiles(frame, self.core, pictures, chooseKind)
    self.kindTiles:SetPoint("TOPLEFT", 0, -34)
    local hero = PageParts.band(frame, self.core, 66)
    hero:SetPoint("TOPLEFT", 0, -34)
    hero:SetPoint("TOPRIGHT", 0, -34)
    hero.title = Theme.text(hero.top, "page", colors.goldBright)
    hero.title:SetPoint("TOPLEFT", 16, -11)
    hero.title:SetPoint("RIGHT", -16, 0)
    hero.title:SetWordWrap(false)
    hero.meta = Theme.text(hero.top, "meta", colors.railText)
    hero.meta:SetPoint("TOPLEFT", 16, -40)
    self.formHero = hero
    self.formHeadings = {}
    for name, caption in pairs(L.competitionFormSections) do
        self.formHeadings[name] = PageParts.heading(content, caption)
    end
    self.zoneCaption = Theme.caption(content, L.competitionZone)
    local scopes = { L.competitionAnyBattleground }
    for index, id in ipairs(Model.battlegroundMaps) do
        scopes[index + 1] = L.competitionBattlegrounds[id]
    end
    self.battlegroundControl = Theme.choices(content, scopes, function(index)
        self.formBattleground = index == 1 and Model.anyBattleground or Model.battlegroundMaps[index - 1]
        self:refresh()
    end)
    self.zoneChoice = Theme.actionButton(content, "secondary", L.pickerZone, 200, function()
        local zones, issue = Catalog.zones(self.core.platform, self.service:zone())
        self.picker:open(L.pickerZone, function(query)
            return zones and Catalog.results(zones, query), issue
        end, function(row)
            self.formZone = row.id
            self:refresh()
        end)
    end, 30)
    self.currentZone = Theme.actionButton(content, "secondary", L.competitionCurrentZone, 150, function()
        local zone = self.service:zone()
        if zone then
            self.formZone = zone
            self:refresh()
        end
    end, 30)
    self.formFields = {
        title = field(content, L.calendarTitle, 0, 0, 200, 60),
    }
    self.startCaption = Theme.caption(content, L.calendarStartForm)
    self.start = self.dates:field(content, 0, 0, true)
    self.formFields.duration = field(content, L.competitionDuration, 0, 0, 90, 4)
    self.formFields.duration:SetNumeric(true)
    self.formFields.matches = field(content, L.competitionMatches, 0, 0, 90, 2)
    self.formFields.matches:SetNumeric(true)
    self.formFields.matches:SetScript("OnTextChanged", function(input, typed)
        if Theme.typed(input, typed) then
            self:refresh()
        end
    end)
    self.scoringCaption = Theme.caption(content, L.competitionScoring)
    self.scoringControl = Theme.choices(content, L.competitionScoringModes, function(index)
        self.scoring = index
        self:refresh()
    end, true)
    self.matchesHint = Theme.text(content, "label", colors.muted)
    self.matchesHint:SetText(L.competitionMatchesHint)
    self.matchesHint:SetWordWrap(true)
    self.teamCaption = Theme.caption(content, L.competitionMode)
    local modes = { L.competitionSolo }
    for index = 2, #teamCounts do
        modes[index] = L.competitionTeams:format(teamCounts[index])
    end
    self.teamControl = Theme.choices(content, modes, function(index)
        self.teamCount = teamCounts[index]
        self:refresh()
    end, true)
    self.hiddenCaption = Theme.caption(content, L.competitionVisibility)
    self.hiddenControl = Theme.choices(content, { L.competitionPublic, L.competitionHidden }, function(index)
        self.hidden = index == 2
        self:refresh()
    end, true)
    self.hiddenHint = Theme.text(content, "label", colors.muted)
    self.hiddenHint:SetText(L.competitionHiddenHint)
    self.prizesCaption = Theme.caption(content, L.scagliePrizes)
    self.prizeInputs = addon.ScaglieUI.prizeInputs(content)
    self.formFields.prize = field(content, L.competitionPrize, 0, 0, 200, 80)
    self.formFields.description = field(content, L.competitionRules, 0, 0, 200, 200)
    self.formFields.minimum = field(content, L.calendarMinimum, 0, 0, 90, 3)
    self.formFields.maximum = field(content, L.calendarMaximum, 0, 0, 90, 3)
    self.formFields.minimum:SetNumeric(true)
    self.formFields.maximum:SetNumeric(true)
    self:buildPoints(points.body)
end

-- Annulla beside the publish button, right-aligned; stacked in a narrow
-- points column.
function View:placeFormActions(inner)
    local discard, publish = self.discard, self.publishControl
    discard:Show()
    discard:SetWidth(math.max(90, math.ceil(Theme.textWidth(discard.label, 7)) + 28))
    publish:SetWidth(math.max(140, math.ceil(Theme.textWidth(publish.label, 7)) + 28))
    discard:ClearAllPoints()
    publish:ClearAllPoints()
    self.formFooter = 44
    if discard:GetWidth() + publish:GetWidth() + 8 <= inner then
        publish:SetPoint("BOTTOMRIGHT")
        discard:SetPoint("RIGHT", publish, "LEFT", -8, 0)
    else
        -- The link over the form goes back as well.
        discard:Hide()
        publish:SetPoint("BOTTOMLEFT")
        publish:SetPoint("BOTTOMRIGHT")
    end
end

-- Minutes proposed for a new competition: a fishing race of the guild lasts
-- half an hour. A duration typed by the organizer is never replaced.
local defaultMinutes = { [1] = 30 }

local function proposedMinutes(kind)
    return defaultMinutes[kind] or 60
end

function View:suggestDuration(kind)
    local input = self.formFields.duration
    if not self.editing and tonumber(input:GetText()) == proposedMinutes(self.kind) then
        input:SetText(tostring(proposedMinutes(kind)))
    end
end

-- Opens the creation form, optionally seeded from a template. With `editing`
-- the form edits the template's competition instead of creating a new one.
function View:openForm(template, editing)
    self.editing = editing
    self.kind, self.teamCount, self.hidden =
        template and template.kind or 1,
        template and template.teams or 0,
        template and template.hidden or false
    self.creatureDrops = template and template.creatureDrops == true or false
    local at = self.core.platform:serverTime()
    if not at then
        return
    end
    self:need("form")
    self.start:set(editing and template.start or addon.DatePicker.upcoming(at))
    self.rules:reset(self.kind, template and template.rules)
    local battleground = template and template.kind == Model.battleground
    self.formZone = not battleground and template and template.zone or self.service:zone()
    self.formBattleground = battleground and template.zone or Model.anyBattleground
    self.lootPick, self.lootOnlySelected = nil, false
    self:clearLootSearch()
    -- The guild's own rule: the best of three battlegrounds.
    self.scoring = battleground and template.scoring or Model.scoring.best
    local matches = 3
    if battleground then
        matches = template.matches or ""
    end
    local texts = {
        matches = matches,
        title = template and template.title or "",
        description = template and template.description or "",
        prize = template and template.prize or "",
        duration = template and template.duration or proposedMinutes(self.kind),
        minimum = template and template.minimum or 0,
        maximum = template and template.maximum or 0,
    }
    self.prizeInputs:set(template and template.prizes)
    for name, control in pairs(self.formFields) do
        local value = texts[name]
        control:SetText((value == 0 and (name == "minimum" or name == "maximum")) and "" or tostring(value))
    end
    self.formMain.scroll:SetVerticalScroll(0)
    self:show("form")
end

function View:formZoneFor(kind)
    return kind == Model.battleground and self.formBattleground or self.formZone
end

-- The number of battlegrounds and their scoring from the form: nil for every
-- battleground inside the time. The third value is false for a wrong number.
function View:formSeries(text)
    if self.kind ~= Model.battleground or text == "" then
        return nil, nil, true
    end
    local matches = tonumber(text)
    return matches, self.scoring, Model.validSeries(matches, self.scoring, self.kind) and matches ~= nil
end

--- The race as the form says it, or nil and what is wrong.
function View:formValues()
    local f = values(self.formFields)
    local rules = self.rules.drafts[self.kind]
    if not Model.validRules(rules, self.kind) then
        return nil, self.kind <= 2 and "lootMissingRules" or "competitionInvalid"
    end
    local start = self.start:value()
    if not start then
        return nil, "calendarInvalidDate"
    end
    local prizes, prizesValid = self.prizeInputs:values()
    if not prizesValid then
        return nil, "scagliePrizeInvalid"
    end
    local matches, scoring, seriesValid = self:formSeries(f.matches)
    if not seriesValid then
        return nil, "competitionMatchesInvalid"
    end
    return {
        title = f.title,
        description = f.description,
        prize = f.prize,
        prizes = prizes,
        matches = matches,
        scoring = scoring,
        start = start,
        duration = tonumber(f.duration),
        zone = self:formZoneFor(self.kind),
        hidden = self.hidden,
        creatureDrops = (self.kind == 2 and self.creatureDrops) or nil,
        rules = rules,
        teams = self.teamCount,
        minimum = tonumber(f.minimum == "" and "0" or f.minimum),
        maximum = tonumber(f.maximum == "" and "0" or f.maximum),
    }
end

--- Publishes the new race or its changes, then opens it.
function View:publish()
    local row, issue = self:formValues()
    if not row then
        self:show("form", issue)
        return
    end
    local status, key
    if self.editing then
        status = self.service:edit(self.service:get(self.editing), row)
        key = status == "competitionEdited" and self.editing or nil
    else
        row.kind = self.kind
        status, key = self.service:create(row)
    end
    if key then
        self:open(key)
        self.message = status
        self:refresh()
    else
        self:show("form", status)
    end
end

--- What of the form can still change, and the line where the next field goes.
--- The kind is fixed once published; from the start also what makes the points
--- (Model.locked), and once the time is over the end and the Scaglie.
function View:formState(record)
    local at = self.core.platform:serverTime()
    local fixed = record ~= nil
    local locked = fixed and at ~= nil and at >= record.event.start
    return {
        title = fixed and Widget.display(record.event.title) or nil,
        fixed = fixed,
        locked = locked,
        open = not locked,
        over = locked and at >= Model.finish(record.event),
        battleground = self.kind == Model.battleground,
        y = 0,
    }
end

--- The captions of the form and the choices made so far.
function View:writeForm(form)
    Theme.setText(self.formMain.title, form.fixed and L.competitionEdit or L.competitionNew)
    Theme.setTrail(self.formBack, form.title or L.competitionNew)
    self.publishControl:SetText(form.fixed and L.competitionSaveEdit or L.competitionPublish)
    if form.fixed and not self.message then
        self.message = form.locked and "competitionEditLocked" or "competitionEditing"
    end
    Theme.selectChoice(self.kindControl, self.kind)
    self.kindTiles:select(self.kind)
    for index, count in ipairs(teamCounts) do
        if count == self.teamCount then
            Theme.selectChoice(self.teamControl, index)
        end
    end
    Theme.selectChoice(self.hiddenControl, self.hidden and 2 or 1)
    local scope = 1
    for index, id in ipairs(Model.battlegroundMaps) do
        if id == self.formBattleground then
            scope = index + 1
        end
    end
    Theme.selectChoice(self.battlegroundControl, scope)
    self.zoneChoice:SetText(self.formZone and Widget.display(self:zoneName(self.formZone)) or L.pickerZone)
    Theme.setText(self.zoneCaption, form.battleground and L.competitionBattlegroundScope or L.competitionZone)
end

--- Places the two panels and what stands over them. Returns the height of the
--- points panel.
function View:frameForm(form)
    local width, height = self:size()
    -- The kinds are pictures over the whole page; a small window has them as
    -- plain choices inside the form. An edited race shows its own picture.
    local roomy = width >= 640 and height >= 430
    self.kindTiles:SetShown(roomy and not form.fixed)
    self.formHero:SetShown(roomy and form.fixed)
    local top = 34
    if roomy then
        self.kindTiles:arrange(width, #L.competitionKinds, 66)
        self.formHero:show(addon.Art.competitionPicture(self.kind))
        Theme.setText(self.formHero.title, form.title or "")
        Theme.setText(self.formHero.meta, L.competitionKinds[self.kind])
        top = top + 66 + sizes.gap
    end
    self.formMain:SetPoint("TOPLEFT", 0, -top)
    self.formPoints:SetPoint("TOPRIGHT", 0, -top)
    local pointsWidth = math.max(220, math.min(320, math.floor(width * 0.36)))
    self.formPoints:SetWidth(pointsWidth)
    self:placeFormActions(pointsWidth - 2 * sizes.panelPadding)
    form.roomy = roomy
    form.inner = width - pointsWidth - sizes.gap - 2 * sizes.panelPadding - 22
    return height - top - 22 - sizes.panelHeader - 2 * sizes.panelPadding
end

-- Shows or hides a control with its caption.
local function show(control, visible)
    control:SetShown(visible)
    if control.viperiumCaption then
        control.viperiumCaption:SetShown(visible)
    end
    return visible
end

local function pin(control, x, y)
    control:ClearAllPoints()
    control:SetPoint("TOPLEFT", x, y)
end

-- A title over the next fields, or none.
function View:formHeading(form, name, visible)
    local control = self.formHeadings[name]
    control:SetShown(visible)
    if visible then
        form.y = form.y - (form.y < 0 and 6 or 0)
        pin(control, 0, form.y)
        control:SetWidth(form.inner)
        form.y = form.y - 28
    end
end

-- The steps below lay the fields out from the top down, skipping what the state
-- of the form hides: `form.y` is where the next one goes.

function View:layoutKind(form)
    local chips = show(self.kindControl, not form.fixed and not form.roomy)
    self.kindCaption:SetShown(chips)
    if chips then
        pin(self.kindCaption, 0, form.y)
        pin(self.kindControl, 0, form.y - 18)
        form.y = form.y - 18 - Theme.layoutChoices(self.kindControl, form.inner) - 14
    end
end

--- The title and where: one battleground or all of them, else a zone.
function View:layoutPlace(form)
    local open, battleground, inner = form.open, form.battleground, form.inner
    self:formHeading(form, "race", true)
    show(self.formFields.title, true)
    place(self.formFields.title, 0, form.y, inner)
    form.y = form.y - 60
    self.zoneCaption:SetShown(open)
    show(self.battlegroundControl, open and battleground)
    show(self.zoneChoice, open and not battleground)
    show(self.currentZone, open and not battleground)
    if not open then
        return
    end
    pin(self.zoneCaption, 0, form.y)
    if battleground then
        pin(self.battlegroundControl, 0, form.y - 18)
        form.y = form.y - 18 - Theme.layoutChoices(self.battlegroundControl, inner) - 14
        return
    end
    pin(self.zoneChoice, 0, form.y - 18)
    local current = math.ceil(Theme.textWidth(self.currentZone.label, 7)) + 26
    self.currentZone:SetWidth(math.min(current, inner))
    self.currentZone:ClearAllPoints()
    -- The current-zone button follows the zone, or goes under it.
    if inner - current - 8 >= 140 then
        self.zoneChoice:SetWidth(inner - current - 8)
        self.currentZone:SetPoint("LEFT", self.zoneChoice, "RIGHT", 8, 0)
        form.y = form.y - 62
    else
        self.zoneChoice:SetWidth(inner)
        self.currentZone:SetPoint("TOPLEFT", self.zoneChoice, "BOTTOMLEFT", 0, -6)
        form.y = form.y - 98
    end
end

--- The start and the duration; only the duration once the race has begun.
function View:layoutTime(form)
    local duration = self.formFields.duration
    self:formHeading(form, "time", not form.over)
    self.startCaption:SetShown(form.open)
    show(self.start.frame, form.open)
    show(duration, not form.over)
    if form.locked and not form.over then
        place(duration, 0, form.y, 90)
        form.y = form.y - 62
    end
    if form.open then
        pin(self.startCaption, 0, form.y)
        pin(self.start.frame, 0, form.y - 18)
        -- The duration follows the start, or goes under it.
        local beside = form.inner >= 252 + 70
        form.y = beside and form.y or form.y - 60
        place(duration, beside and 252 or 0, form.y, 90)
        form.y = form.y - 62
    end
end

--- How many battlegrounds count and how they make the score.
function View:layoutMatches(form)
    self:formHeading(form, "play", form.open)
    local matches, series = self.formFields.matches, form.battleground and form.open
    show(matches, series)
    self.scoringCaption:SetShown(series)
    show(self.scoringControl, series)
    self.matchesHint:SetShown(series)
    if not series then
        return
    end
    place(matches, 0, form.y, 60)
    local x = math.max(100, math.ceil(Theme.textWidth(matches.viperiumCaption, 7)) + 14)
    pin(self.scoringCaption, x, form.y)
    pin(self.scoringControl, x, form.y - 18)
    Theme.layoutChoices(self.scoringControl, form.inner - x)
    form.y = form.y - 54
    pin(self.matchesHint, 0, form.y)
    self.matchesHint:SetWidth(form.inner)
    form.y = form.y - math.max(14, math.ceil(self.matchesHint:GetStringHeight() or 0)) - 12
    -- One battleground, or no number, needs no way to combine them.
    Theme.selectChoice(self.scoringControl, self.scoring)
    local number = tonumber(matches:GetText() or "")
    self.scoringControl:SetAlpha(number and number > 1 and 1 or 0.45)
end

--- Alone or in teams, who sees the standings, and the levels.
function View:layoutPlayers(form)
    local open, inner = form.open, form.inner
    self.teamCaption:SetShown(open)
    show(self.teamControl, open)
    self.hiddenCaption:SetShown(open)
    show(self.hiddenControl, open)
    self.hiddenHint:SetShown(open and self.hidden == true)
    show(self.formFields.minimum, open)
    show(self.formFields.maximum, open)
    if not open then
        return
    end
    pin(self.teamCaption, 0, form.y)
    pin(self.teamControl, 0, form.y - 18)
    Theme.layoutChoices(self.teamControl, inner)
    form.y = form.y - 62
    pin(self.hiddenCaption, 0, form.y)
    pin(self.hiddenControl, 0, form.y - 18)
    Theme.layoutChoices(self.hiddenControl, inner)
    -- The levels share the line of the visibility when it is wide enough.
    local levels = {}
    local x = self.hiddenControl:GetWidth() + 24
    local total = 0
    for index, name in ipairs({ "minimum", "maximum" }) do
        local caption = self.formFields[name].viperiumCaption
        levels[index] = math.max(70, math.ceil(Theme.textWidth(caption, 7))) + 14
        total = total + levels[index]
    end
    local under = x + total > inner
    if self.hidden then
        -- Hidden standings are revealed at the seal.
        pin(self.hiddenHint, 0, form.y - 53)
    end
    if under then
        x, form.y = 0, form.y - 62 - (self.hidden and 10 or 0)
    end
    place(self.formFields.minimum, x, form.y, 60)
    place(self.formFields.maximum, x + levels[1], form.y, 60)
    form.y = form.y - 62 - (self.hidden and not under and 10 or 0)
end

--- The Scaglie of the first places, the other prize and the description.
function View:layoutPrizes(form)
    self:formHeading(form, "prizes", true)
    self.prizesCaption:SetShown(not form.over)
    self.prizeInputs:SetShown(not form.over)
    if not form.over then
        pin(self.prizesCaption, 0, form.y)
        pin(self.prizeInputs, 0, form.y - 18)
        form.y = form.y - 32 - self.prizeInputs:arrange(form.inner)
    end
    place(self.formFields.prize, 0, form.y, form.inner)
    form.y = form.y - 60
    place(self.formFields.description, 0, form.y, form.inner)
    form.y = form.y - 56
end

function View:refreshForm()
    local record = self.editing and self.service:get(self.editing)
    if self.editing and not record then
        -- Deleted for the whole guild while its form was open.
        self.editing = nil
        self:show("board", "competitionRemoved")
        return
    end
    local form = self:formState(record)
    self:writeForm(form)
    local pointsHeight = self:frameForm(form)
    self:layoutKind(form)
    self:layoutPlace(form)
    self:layoutTime(form)
    self:layoutMatches(form)
    self:layoutPlayers(form)
    self:layoutPrizes(form)
    self.formContent:SetSize(form.inner, -form.y)
    self:refreshRules(form.battleground, form.locked, pointsHeight)
end
