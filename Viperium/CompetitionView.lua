local _, addon = ...
local L, Widget, Date, Model = addon.L, addon.Widgets, addon.CalendarDate, addon.CompetitionModel
local Catalog, Picker = addon.NameCatalog, addon.NamePicker
local Theme, colors, sizes = addon.Theme, addon.Theme.colors, addon.Theme.sizes
local View = {}
View.__index = View
addon.CompetitionView = View

local function button(parent, title, width, x, y, action)
    local control = Widget.button(parent, title, width, action)
    control:SetPoint("TOPLEFT", x, y)
    return control
end

local function label(parent, x, y)
    local output = Theme.text(parent, "body", colors.text)
    output:SetPoint("TOPLEFT", x, y)
    output:SetPoint("TOPRIGHT", -3, y)
    output:SetJustifyV("TOP")
    return output
end

-- A caption and its input; the input is created right after its caption.
local function field(parent, text, x, y, width, limit)
    local caption = Theme.caption(parent, text)
    caption:SetPoint("TOPLEFT", x, y)
    local input = Theme.input(parent, width or 120, limit, 26)
    input:SetPoint("TOPLEFT", x, y - 17)
    if not width then
        input:SetPoint("TOPRIGHT", -4, y - 17)
    end
    input.viperiumCaption = caption
    return input
end

-- Moves a captioned input; the form lays its fields out on every refresh.
local function place(input, x, y, width)
    input.viperiumCaption:ClearAllPoints()
    input.viperiumCaption:SetPoint("TOPLEFT", x, y)
    input:ClearAllPoints()
    input:SetPoint("TOPLEFT", x, y - 18)
    input:SetSize(width, 30)
end

local function panel(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    return frame
end

local function clock(seconds)
    seconds = math.max(0, math.floor(seconds))
    return ("%d:%02d:%02d"):format(math.floor(seconds / 3600), math.floor(seconds % 3600 / 60), seconds % 60)
end

-- How the battlegrounds of a race make the score.
local function scoringText(row)
    return row.matches == 1 and L.competitionScoringOne
        or L.competitionScoringFacts[row.scoring]:format(row.matches)
end

local function enrolled(count)
    return count == 1 and L.competitionPlayersOne or L.competitionPlayers:format(count)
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
        service = core.competitions,
        parent = parent,
        pane = pane,
        screen = "board",
        page = 1,
        team = 1,
    }, View)
    self.picker = Picker.new(pane)
    self.rules = addon.CompetitionRuleDraft.new(core)
    self.dates = addon.DatePicker.new(pane, core.platform)
    self:buildBoard()
    self.confirm = addon.PageParts.confirm(pane)
    self.status = Theme.text(pane, "meta", colors.goldTitle)
    self.status:SetPoint("BOTTOMLEFT")
    self.status:SetPoint("BOTTOMRIGHT")
    self.status:SetWordWrap(false)
    pane:HookScript("OnSizeChanged", function()
        if pane:IsVisible() then
            self:refresh()
        end
    end)
    return self
end

--- The pane size, with a fallback from the window before the first layout.
addon.PageParts.lazy(View, {
    form = "buildForm",
    lootRules = "buildLootRules",
    detail = "buildDetail",
    score = "buildScore",
    results = "buildResults",
    unfinished = "buildUnfinished",
    final = "buildFinal",
    history = "buildHistory",
    historyReprice = "buildHistoryReprice",
    fishingLoot = "buildFishingLoot",
    adjustment = "buildAdjustment",
})

function View:buildFishingLoot()
    self.fishingLoot = addon.FishingLootView.new(self, self.pane)
end

function View:buildAdjustment()
    self.adjustment = addon.AdjustmentView.new(self.core, self.pane, "C", function(status)
        self.adjustment:close()
        self:show(self.historyEntry and "history" or "detail", status)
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

function View:show(screen, message)
    self.picker:close()
    self.dates:close()
    self.confirm:Hide()
    if self.adjustment then
        self.adjustment:close()
    end
    self.screen, self.message, self.page = screen, message, 1
    self:refresh()
end

--- A click on the open competition: `run` gets its record. Somebody may delete
--- it for the whole guild before the page is drawn again.
function View:onRecord(run)
    return function()
        local record = self.service:get(self.key)
        if record then
            run(record)
        else
            self:refresh()
        end
    end
end

function View:open(key)
    self.key, self.team = key, 1
    self:show("detail")
end

function View:back(parent, screen)
    local link = Theme.backLink(parent, L.calendarBack, function()
        self:show(screen)
    end)
    link:SetPoint("TOPLEFT")
    return link
end

-- Puts the page controls in the lower right corner of their panel.
local function pagesAtFoot(controls)
    controls.next:ClearAllPoints()
    controls.next:SetPoint("BOTTOMRIGHT")
    controls.prev:ClearAllPoints()
    controls.prev:SetPoint("RIGHT", controls.next, "LEFT", -4, 0)
    controls.count:ClearAllPoints()
    controls.count:SetPoint("RIGHT", controls.prev, "LEFT", -8, 0)
end

function View:pages(parent, y)
    local previous = button(parent, "‹", 30, 0, y, function()
        self.page = self.page - 1
        self:refresh()
    end)
    local more = button(parent, "›", 30, 34, y, function()
        self.page = self.page + 1
        self:refresh()
    end)
    local count = Theme.text(parent, "meta", colors.muted)
    count:SetPoint("LEFT", more, "RIGHT", 8, 0)
    return { prev = previous, next = more, count = count }
end

function View:paginate(rows, size, controls)
    local pages = math.max(1, math.ceil(#rows / size))
    self.page = math.max(1, math.min(self.page, pages))
    controls.prev:SetShown(pages > 1)
    controls.next:SetShown(pages > 1)
    controls.prev:SetEnabled(self.page > 1)
    controls.next:SetEnabled(self.page < pages)
    controls.count:SetText(pages > 1 and ("%d / %d"):format(self.page, pages) or "")
    return (self.page - 1) * size
end

local PageParts = addon.PageParts
-- The top of the page: the title with its buttons, then a card for each race.
-- The chosen race stands below them, with its own title line.
local boardHead, cardGap, detailHead = 46, 12, 46
local historyRowHeight = PageParts.rowHeight + 8

local function cardHeight(height)
    return height < 480 and 92 or 116
end

function View:buildBoard()
    local frame = panel(self.pane)
    self.board = frame
    self.boardTitle = Theme.text(frame, "bar", colors.goldTitle)
    self.boardTitle:SetPoint("LEFT", frame, "TOPLEFT", 0, -17)
    self.boardCount = Theme.text(frame, "body", colors.muted)
    self.boardCount:SetPoint("LEFT", self.boardTitle, "RIGHT", 12, -1)
    self.new = Theme.actionButton(frame, "primary", L.competitionNew, 180, function()
        self:openForm()
    end, 32)
    self.historyButton = Theme.actionButton(frame, "secondary", L.competitionHistory, 130, function()
        self.historyEntry = nil
        self.service:touchArchive()
        self:show("history")
    end, 32)
    self.boardFilter = Theme.actionButton(frame, "secondary", L.competitionPending, 140, function()
        self.showPending = not self.showPending
        self:show("board")
    end, 32)
    local function turn(step)
        return function()
            self.cardPage = self.cardPage + step
            self:refresh()
        end
    end
    self.cardsNext = Theme.iconButton(frame, "right", L.membersNext, 28, turn(1))
    self.cardsBack = Theme.iconButton(frame, "left", L.membersPrevious, 28, turn(-1))
    self.cards = {}
    for index = 1, 4 do
        self.cards[index] = addon.PictureCard.new(frame, self.core.platform, function(card)
            self:open(card.key)
        end)
    end
    self.cardPage = 1
    self.noRows = PageParts.notice(frame, "competitions", boardHead)
end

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
    self.formFields.matches:SetScript("OnTextChanged", function(_, typed)
        if typed then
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

-- Points: the battleground rules as switches with their points, or the
-- loot and creature rules behind their own screen.
function View:buildPoints(body)
    self.battlegroundRows = {}
    for id = 1, #L.competitionBattlegroundRules do
        local row = CreateFrame("Frame", nil, body)
        row:SetHeight(46)
        row:SetPoint("TOPLEFT", 0, -(id - 1) * 46)
        row:SetPoint("TOPRIGHT", 0, -(id - 1) * 46)
        Theme.line(row, "BOTTOM", colors.divider)
        row.switch = Theme.button(row, "", 40, 22, function()
            local _, points = self.rules:find(Model.battleground, id)
            if points then
                self.rules:change(Model.battleground, id, nil, true)
            else
                self.message = self.rules:change(Model.battleground, id, tonumber(row.points:GetText()) or 1)
            end
            self:refresh()
        end, true)
        row.switch.lip:Hide()
        row.switch.edge:Hide()
        row.switch.edges = Theme.outline(row.switch, colors.success)
        row.switch.knob = Theme.rectangle(row.switch, colors.successText, "ARTWORK")
        row.switch.knob:SetSize(16, 16)
        row.switch:SetPoint("LEFT")
        row.name = Theme.text(row, "body", colors.text)
        row.name:SetPoint("LEFT", 50, 0)
        row.name:SetText(L.competitionBattlegroundRules[id])
        row.name:SetWordWrap(true)
        row.unit = Theme.text(row, "meta", colors.muted)
        row.unit:SetPoint("RIGHT")
        row.unit:SetText(L.competitionPointsUnit)
        row.points = Theme.input(row, 60, 4, 30)
        row.points:SetNumeric(true)
        row.points:SetPoint("RIGHT", -26, 0)
        if row.points.SetJustifyH then
            row.points:SetJustifyH("CENTER")
        end
        row.points:SetScript("OnTextChanged", function(input, typed)
            local value = tonumber(input:GetText())
            if typed and value and self.rules:find(Model.battleground, id) then
                self.message = self.rules:change(Model.battleground, id, value)
                self.status:SetText(self.message and L[self.message] or "")
            end
        end)
        row.name:SetPoint("RIGHT", row.points, "LEFT", -8, 0)
        self.battlegroundRows[id] = row
    end
    self.lootChooser = Theme.actionButton(body, "secondary", L.lootRules, 200, function()
        if self.kind == 1 then
            self:show("fishingLoot")
            return
        end
        self.lootZone = self.formZone
        self.lootZoneName = Catalog.zoneName(self.core.platform, self.lootZone)
        self.lootDirty = true
        self:show("lootRules")
    end, 30)
    self.lootChooser:SetPoint("TOPLEFT")
    self.lootChooser:SetPoint("RIGHT")
    self.creatureDropsControl = Theme.actionButton(body, "secondary", "", 200, function()
        self.creatureDrops = not self.creatureDrops
        self:refresh()
    end, 30)
    self.creatureDropsControl:SetPoint("TOPLEFT", 0, -38)
    self.creatureDropsControl:SetPoint("RIGHT")
    -- The chosen rules, so that the points can be checked without leaving.
    self.formRules = {}
    for index = 1, 12 do
        local row = CreateFrame("Frame", nil, body)
        row:SetHeight(30)
        Theme.line(row, "BOTTOM", colors.divider)
        Widget.itemIcon(row, 22, 0)
        row.points = Theme.text(row, "body", colors.goldBright)
        row.points:SetPoint("RIGHT")
        row.name = Theme.text(row, "body", colors.text)
        row.name:SetWordWrap(false)
        self.formRules[index] = row
    end
    self.formNoRules = PageParts.notice(body, "competitions", 40)
    self.discard = Theme.actionButton(body, "secondary", L.calendarDiscard, 100, function()
        self:show(self.editing and "detail" or "board")
    end, 34)
    self.publishControl = Theme.actionButton(body, "primary", L.competitionPublish, 170, function()
        self:publish()
    end, 34)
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
    local values = {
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
        local value = values[name]
        control:SetText((value == 0 and (name == "minimum" or name == "maximum")) and "" or tostring(value))
    end
    self.formMain.scroll:SetVerticalScroll(0)
    self:show("form")
end

function View:formZoneFor(kind)
    return kind == Model.battleground and self.formBattleground or self.formZone
end

local function values(fields)
    local result = {}
    for key, control in pairs(fields) do
        result[key] = addon.trim(control:GetText() or "")
    end
    return result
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

function View:publish()
    local f = values(self.formFields)
    local rules = self.rules.drafts[self.kind]
    if not Model.validRules(rules, self.kind) then
        self:show("form", self.kind <= 2 and "lootMissingRules" or "competitionInvalid")
        return
    end
    local start = self.start:value()
    if not start then
        self:show("form", "calendarInvalidDate")
        return
    end
    local prizes, prizesValid = self.prizeInputs:values()
    if not prizesValid then
        self:show("form", "scagliePrizeInvalid")
        return
    end
    local matches, scoring, seriesValid = self:formSeries(f.matches)
    if not seriesValid then
        self:show("form", "competitionMatchesInvalid")
        return
    end
    if self.editing then
        local record = self.service:get(self.editing)
        local status = self.service:edit(record, {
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
        })
        if status == "competitionEdited" then
            self:open(self.editing)
            self.message = status
            self:refresh()
        else
            self:show("form", status)
        end
        return
    end
    local status, key = self.service:create({
        title = f.title,
        description = f.description,
        prize = f.prize,
        prizes = prizes,
        matches = matches,
        scoring = scoring,
        start = start,
        duration = tonumber(f.duration),
        zone = self:formZoneFor(self.kind),
        kind = self.kind,
        teams = self.teamCount,
        hidden = self.hidden,
        creatureDrops = (self.kind == 2 and self.creatureDrops) or nil,
        minimum = tonumber(f.minimum == "" and "0" or f.minimum),
        maximum = tonumber(f.maximum == "" and "0" or f.maximum),
        rules = rules,
    })
    if key then
        self:open(key)
        self.message = status
        self:refresh()
    else
        self:show("form", status)
    end
end

function View:itemInfoUpdated(id)
    if self.rules:itemInfoUpdated(id) then
        self.lootDirty = true
        if self.fishingLoot then
            self.fishingLoot.dirty = true
        end
    end
end

function View:clearLootSearch()
    if self.lootSearch then
        self.lootSearch:SetText("")
    end
end

function View:selectLootItem(id)
    self:need("lootRules")
    self.lootPick = id
    local _, points = self.rules:find(self.kind, id)
    self.lootPoints:SetText(tostring(points or 1))
    self.lootDirty, self.message = true, nil
    self:refresh()
end

function View:saveLootPoints(remove)
    local id = self.lootPick
    if not id then
        return
    end
    local issue = self.rules:change(self.kind, id, tonumber(self.lootPoints:GetText()), remove)
    if issue then
        self.message = issue
    else
        if remove then
            self.lootPick = nil
        end
        self.lootDirty, self.message = true, nil
    end
    self:refresh()
end

function View:chooseRule()
    if self.kind == 3 then
        local platform = self.core.platform
        local api = platform.api
        local guid = platform:read(api.UnitGUID, "target")
        local id = type(guid) == "string"
            and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-[%x]+$"))
        local name = platform:read(api.UnitName, "target")
        if not addon.Profile.id(id) or not addon.Profile.validText(name, 128) then
            self.message = "competitionPickCreature"
            self:refresh()
            return
        end
        self.rules.creatures[id] = name
        if not self.core.fieldData:npc(id) then
            -- The race carries only the number: the guild learns the name here.
            self.core.fieldData:write("N", { id, 0, 0, 0, name })
        end
        self:selectLootItem(id)
    elseif self.kind <= 2 then
        self.picker:open(L.pickerItem, function(query)
            return Catalog.items(self.core, query)
        end, function(row)
            self.rules.names[row.id] = row.original or row.name
            self:selectLootItem(row.id)
        end, self.lootSearch and self.lootSearch:GetText() or "", L.pickerItemsEmpty)
    end
end

function View:buildLootRules()
    local frame = panel(self.pane)
    self.lootRules, self.lootDirty = frame, true
    self:back(frame, "form")
    self.lootFilter = button(frame, L.lootOnlySelected, 154, 277, 0, function()
        self.lootOnlySelected = not self.lootOnlySelected
        self.page, self.lootDirty = 1, true
        self:refresh()
    end)
    self.lootSearch = field(frame, L.lootSearch, 0, -32, 294, 240)
    self.lootSearch:SetScript("OnTextChanged", function()
        self.page, self.lootDirty = 1, true
    end)
    self.moreLoot = button(frame, L.pickerItem, 132, 301, -51, function()
        self:chooseRule()
    end)
    self.lootScope = label(frame, 0, -77)
    self.lootRows, self.lootShown = {}, {}
    for index = 1, 5 do
        self.lootRows[index] = button(frame, "", 433, 0, -98 - (index - 1) * 24, function()
            local row = self.lootShown[index]
            if row then
                self:selectLootItem(row.id)
            end
        end)
        Widget.itemIcon(self.lootRows[index], 18, 5)
    end
    self.lootPages = self:pages(frame, -222)
    self.lootSelected = label(frame, 0, -251)
    self.lootPoints = field(frame, L.lootPoints, 0, -268, 115, 4)
    self.lootPoints:SetNumeric(true)
    self.lootSave = button(frame, L.lootApply, 124, 129, -286, function()
        self:saveLootPoints(false)
    end)
    self.lootRemove = button(frame, L.lootRemove, 121, 260, -286, function()
        self:saveLootPoints(true)
    end)
end

function View:refreshLootRules()
    local repaint = self.lootDirty or self.lootPage ~= self.page
    if self.lootDirty then
        self.lootDirty = false
        self.lootValues = self.rules:catalogue(
            self.kind,
            self.lootZone,
            self.creatureDrops,
            self.lootOnlySelected,
            Catalog.key(self.lootSearch:GetText())
        )
    end
    if repaint then
        self:layoutLootRules()
        self.lootPage = self.page
    end
    if self.rules:requestNames() then
        self.lootPage = nil
    end
end

function View:layoutLootRules()
    local rows = self.lootValues
    local offset = self:paginate(rows, #self.lootRows, self.lootPages)
    self.lootFilter:SetText(self.lootOnlySelected and L.lootAll or L.lootOnlySelected)
    self.moreLoot:SetShown(self.kind < 4)
    self.moreLoot:SetText(self.kind == 3 and L.competitionUseCreature or L.pickerItem)
    local zone = self.lootZoneName or L.pickerUnknownZone
    if self.kind == Model.battleground then
        zone = self:zoneName(self.formBattleground, Model.battleground)
    end
    local missing = self.rules:loading()
    local items = self.core.platform.api.C_Item
    local empty = self.kind <= 2 and not items and L.pickerItemsUnavailable
        or self.kind == 3 and L.competitionPickCreature
        or (missing and L.lootLoadingNames or L.lootNoResults)
    self.lootScope:SetText(#rows == 0 and empty or L.lootScope:format(Widget.display(zone)))
    for index, control in ipairs(self.lootRows) do
        local row = rows[offset + index]
        self.lootShown[index] = row
        control:SetShown(row ~= nil)
        if row then
            local item = self.kind <= 2
            Widget.setItem(control, item and row.id)
            control.label:SetJustifyH("LEFT")
            control.label:SetPoint("TOPLEFT", item and 29 or 9, 0)
            local name = Widget.display(row.name)
            local title = row.points and L.lootItemScore:format(name, row.points)
                or (row.localLoot and name or L.lootSuggestion:format(name))
            control:SetText(title)
            control:SetEnabled(row.id ~= self.lootPick)
        end
    end
    local id = self.lootPick
    self.lootSelected:SetText(id and Widget.display(self.rules:name(self.kind, id)) or "")
    self.lootPoints:SetShown(id ~= nil)
    self.lootPoints.viperiumCaption:SetShown(id ~= nil)
    self.lootSave:SetShown(id ~= nil)
    self.lootRemove:SetShown(id ~= nil and self.rules:find(self.kind, id) ~= nil)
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
    body = card.body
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
        self:need("final")
        self.finalFields.winner:SetText("")
        self.finalFields.reason:SetText("")
        -- Who still has battlegrounds to play is shown before closing.
        self:show(#Model.unfinished(record) > 0 and "unfinished" or "final")
    end)
    self.adjust = action("secondary", L.adjust, function()
        self.historyEntry = nil
        self:openAdjustment(self.key)
    end)
    self.edit = action("secondary", L.competitionEdit, function(record)
        self:openForm(record.event, self.key)
    end)
    self.duplicate = action("secondary", L.competitionDuplicate, function(record)
        self:openForm(record.event)
    end)
    self.endNow = action("secondary", L.eventEndNow, function(record)
        self:askEnd(record)
    end)
    self.cancel = action("red", L.eventRemove, function()
        self:askRemove(self.key)
    end)
    self.leave = action("red", L.competitionLeave, function(record)
        local at = self.core.platform:serverTime()
        if at and at >= record.event.start and self.confirmLeave ~= self.key then
            self.confirmLeave = self.key
            self:show("detail", "competitionLeaveLateHelp")
            return
        end
        self.confirmLeave = nil
        self:show("detail", self.service:leave(record))
    end)
    self.detailActions = {
        { self.joinTeam, self.join },
        { self.manual, self.seal },
        { self.edit, self.endNow },
        { self.duplicate, self.cancel },
        { self.adjust, self.leave },
    }
end

function View:openAdjustment(key)
    self:need("adjustment")
    self.adjustment:open(key)
    self:show("adjustment")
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

function View:buildResults()
    local frame = panel(self.pane)
    self.results = frame
    self.resultsBack = self:back(frame, "detail")
    self.toggleAudit = Theme.actionButton(frame, "secondary", L.competitionAudit, 150, function()
        self.audit, self.page = not self.audit, 1
        self:refresh()
    end, 28)
    self.toggleAudit:SetPoint("TOPRIGHT")
    local card = Theme.panel(frame, L.competitionResults)
    card:SetPoint("TOPLEFT", 0, -34)
    card:SetPoint("BOTTOMRIGHT", 0, 22)
    self.resultsPanel = card
    self.resultHeading = Theme.text(card.body, "meta", colors.secondary)
    self.resultHeading:SetPoint("TOPLEFT")
    self.resultHeading:SetPoint("TOPRIGHT")
    self.resultHeading:SetWordWrap(true)
    self.resultRows, self.auditRows = {}, {}
    for index = 1, 12 do
        local row = PageParts.standing(card.body)
        row:Hide()
        self.resultRows[index] = row
        -- The register: the points given or taken, to whom, why and how.
        local entry = CreateFrame("Frame", nil, card.body)
        entry:SetHeight(44)
        Theme.line(entry, "BOTTOM", colors.divider)
        entry.delta = Theme.text(entry, "body", colors.successText)
        entry.delta:SetPoint("LEFT", 12, 0)
        entry.delta:SetWidth(60)
        entry.delta:SetJustifyH("RIGHT")
        entry.source = Theme.chip(entry, "grey", "")
        entry.source:SetPoint("RIGHT", -12, 0)
        entry.name = Theme.text(entry, "body", colors.text)
        entry.name:SetWordWrap(false)
        entry.reason = Theme.text(entry, "meta", colors.muted)
        entry.reason:SetPoint("TOPLEFT", 88, -25)
        entry.reason:SetPoint("RIGHT", entry.source, "LEFT", -8, 0)
        entry.reason:SetWordWrap(false)
        entry:Hide()
        self.auditRows[index] = entry
    end
    self.resultsEmpty = PageParts.notice(card.body, "competitions", 24)
    self.resultPages = self:pages(card.body, 0)
    pagesAtFoot(self.resultPages)
end

-- Rows of `height` between `top` and the foot of a panel; with more entries
-- than that the page controls take the foot.
function View:rowsThatFit(entries, limit, top, height)
    local _, page = self:size()
    local room = page - 34 - 22 - sizes.panelHeader - 2 * sizes.panelPadding - top
    local size = math.floor(room / height)
    if entries > size then
        size = math.floor((room - 34) / height)
    end
    return math.max(1, math.min(limit, size))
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

function View:buildHistory()
    local frame = panel(self.pane)
    self.history = frame
    self.historyBack = Theme.backLink(frame, L.calendarBack, function()
        if self.historyEntry then
            self.historyEntry = nil
            self:show("history")
        else
            self:show("board")
        end
    end)
    self.historyBack:SetPoint("TOPLEFT")
    local refresh = Theme.actionButton(frame, "secondary", L.competitionRefreshHistory, 200, function()
        self.service:touchArchive()
    end, 28)
    refresh:SetWidth(math.ceil(Theme.textWidth(refresh.label, 7)) + 26)
    refresh:SetPoint("TOPRIGHT")
    self.historyRefresh = refresh
    self.historyRepriceAction = Theme.actionButton(frame, "secondary", L.competitionReprice, 140, function()
        self:openHistoryReprice()
    end, 28)
    self.historyRepriceAction:Hide()
    self.historyAdjust = Theme.actionButton(frame, "secondary", L.adjust, 140, function()
        self:openAdjustment(self.historyEntry.key)
    end, 28)
    self.historyAdjust:SetWidth(math.ceil(Theme.textWidth(self.historyAdjust.label, 7)) + 26)
    self.historyAdjust:Hide()
    self.historyRemove = Theme.actionButton(frame, "red", L.eventRemove, 110, function()
        self:askRemove(self.historyEntry.key)
    end, 28)
    self.historyRemove:SetPoint("TOPRIGHT")
    self.historyRemove:Hide()
    -- The band of one race; the list of races has the guild points instead.
    local hero = PageParts.band(frame, self.core, 64)
    hero:SetPoint("TOPLEFT", 0, -34)
    hero:SetPoint("TOPRIGHT", 0, -34)
    self.historyHero = hero
    hero.title = Theme.text(hero.top, "page", colors.goldBright)
    hero.title:SetPoint("TOPLEFT", 16, -11)
    hero.title:SetPoint("RIGHT", -16, 0)
    hero.title:SetWordWrap(false)
    self.historyHeading = Theme.text(hero.top, "meta", colors.railText)
    self.historyHeading:SetPoint("TOPLEFT", 16, -39)
    self.historyHeading:SetPoint("RIGHT", -16, 0)
    self.historyHeading:SetWordWrap(false)
    local list = Theme.panel(frame, L.competitionHistory)
    list:SetPoint("BOTTOMRIGHT", 0, 22)
    self.historyPanel = list
    self.historyNotice = PageParts.notice(list.body, "competitions")
    self.historyList, self.historyDetails = {}, {}
    for i = 1, 8 do
        local top = -(i - 1) * historyRowHeight
        local row = PageParts.pictureRow(list.body, self.core, function()
            self.historyEntry = self.historyRows[i]
            self:show("history")
        end)
        row:SetPoint("TOPLEFT", 0, top)
        row:SetPoint("TOPRIGHT", 0, top)
        self.historyList[i] = row
    end
    for i = 1, 12 do
        local row = PageParts.standing(list.body)
        local top = sizes.panelPadding - (i - 1) * 44
        row:SetPoint("TOPLEFT", -sizes.panelPadding + 1, top)
        row:SetPoint("TOPRIGHT", sizes.panelPadding - 1, top)
        row.badge:Hide()
        row.rank:Hide()
        row.cup = Theme.icon(row, "competitions", 20, colors.gold)
        row.cup:SetPoint("CENTER", row.badge)
        self.historyDetails[i] = row
    end
    self.historyPages = self:pages(list.body, 0)
    pagesAtFoot(self.historyPages)
end

-- Rows of the history panel that fit the window.
function View:historySize(entries, limit, height)
    return self:rowsThatFit(entries, limit, 64 + sizes.gap, height)
end

function View:buildHistoryReprice()
    local frame = panel(self.pane)
    self.historyReprice = frame
    self.repriceBack = self:back(frame, "history")
    Theme.setTrail(self.repriceBack, L.competitionReprice)
    local card = Theme.panel(frame, L.competitionReprice)
    card:SetPoint("TOPLEFT", 0, -34)
    card:SetPoint("BOTTOMRIGHT", 0, 22)
    local body = card.body

    self.repriceRule = Theme.actionButton(body, "secondary", "", 310, function()
        local draft = self.repriceDraft

        if not draft or draft.newPoints then
            return
        end

        draft.index = draft.index % #draft.options + 1
        self.repriceInput:SetText(tostring(draft.options[draft.index].points))
        self:refresh()
    end, 30)
    self.repriceRule:SetPoint("TOPLEFT", 0, -2)

    self.repriceInput = field(body, L.competitionRepriceValue, 0, -46, 130, 4)
    self.repriceInput:SetHeight(30)
    self.repriceInput:SetNumeric(true)

    self.repriceSummary = Theme.text(body, "panel", colors.goldBright)
    self.repriceSummary:SetPoint("TOPLEFT", 0, -6)
    self.repriceSummary:SetPoint("TOPRIGHT", 0, -6)
    self.repriceSummary:SetWordWrap(true)

    self.repriceReview = Theme.actionButton(body, "primary", L.competitionRepriceReview, 160, function()
        self:reviewHistoryReprice()
    end, 34)
    self.repriceReview:SetPoint("BOTTOMRIGHT")

    self.repriceConfirm = Theme.actionButton(body, "primary", L.competitionRepriceConfirm, 170, function()
        self:saveHistoryReprice()
    end, 34)
    self.repriceConfirm:SetPoint("BOTTOMRIGHT")

    self.repriceCancel = Theme.actionButton(body, "secondary", L.competitionRepriceCancel, 100, function()
        self.repriceDraft = nil
        self:show("history")
    end, 34)
    self.repriceCancel:SetPoint("BOTTOMRIGHT", -178, 0)
end

function View:openHistoryReprice()
    local entry = self.historyEntry

    if not entry then
        return
    end

    local options, revision = self.service:pointRepriceOptions(entry.key)

    if not options then
        return
    end

    self.repriceDraft = {
        key = entry.key,
        actor = self.core.character,
        revision = revision,
        options = options,
        index = 1,
    }

    self:need("historyReprice")
    self.repriceInput:SetText(tostring(options[1].points))
    self:show("historyReprice")
end

function View:currentHistoryReprice()
    local draft = self.repriceDraft
    local entry = self.historyEntry

    if not draft or not entry or entry.key ~= draft.key or draft.actor ~= self.core.character then
        return nil
    end

    local selected = draft.options[draft.index]
    local options, revision = self.service:pointRepriceOptions(draft.key)

    if not options or revision ~= draft.revision then
        return nil
    end

    for _, option in ipairs(options) do
        if option.rule == selected.rule and option.points == selected.points then
            return draft, selected
        end
    end
end

function View:reviewHistoryReprice()
    local draft, selected = self:currentHistoryReprice()

    if not draft then
        self.repriceDraft = nil
        self:show("history", "competitionRepriceStale")
        return
    end

    local points = tonumber(self.repriceInput:GetText())

    if not addon.isInteger(points, 1, Model.maximumRulePoints) or points == selected.points then
        self:show("historyReprice", "competitionInvalidScore")
        return
    end

    draft.newPoints = points
    self:show("historyReprice")
end

function View:saveHistoryReprice()
    local draft, selected = self:currentHistoryReprice()

    if not draft or not draft.newPoints then
        self.repriceDraft = nil
        self:show("history", "competitionRepriceStale")
        return
    end

    local saved = self.service:repricePoints(draft.key, selected.rule, draft.newPoints, draft.revision + 1)

    self.repriceDraft = nil
    self:show("history", saved and "competitionSaved" or "competitionRepriceStale")
end

function View:refreshHistoryReprice()
    local draft, selected = self:currentHistoryReprice()

    if not draft then
        self.repriceDraft = nil
        self:show("history", "competitionRepriceStale")
        return
    end

    local confirming = draft.newPoints ~= nil
    local rule =
        Widget.display(self.rules:name(self.historyEntry.competitionKind, selected.rule, draft.index))

    self.repriceRule:SetText(L.competitionRepriceRule:format(rule, selected.points))

    self.repriceRule:SetShown(not confirming)
    self.repriceRule:SetEnabled(#draft.options > 1)
    self.repriceInput:SetShown(not confirming)
    self.repriceInput.viperiumCaption:SetShown(not confirming)
    self.repriceReview:SetShown(not confirming)
    self.repriceCancel:SetPoint(
        "BOTTOMRIGHT",
        -(confirming and self.repriceConfirm or self.repriceReview):GetWidth() - 8,
        0
    )
    self.repriceConfirm:SetShown(confirming)

    self.repriceSummary:SetText(
        confirming and L.competitionRepriceSummary:format(rule, selected.points, draft.newPoints) or ""
    )
end

--- Opens a race of the history from its notice, or the list without it.
function View:openResult(key)
    self.historyEntry = nil
    for _, row in ipairs(self.service:archives()) do
        if row.key == key then
            self.historyEntry = row
        end
    end
    self:show("history")
end

function View:refreshHistory()
    local entry = self.historyEntry
    if entry and (self.core.guild.competitionResults or {})[entry.key] ~= entry.result then
        -- Deleted for the whole guild while it was open.
        self.historyEntry, entry = nil, nil
    end
    self.historyRefresh:SetShown(entry == nil)
    self.historyRepriceAction:SetShown(entry ~= nil and self.service:pointRepriceOptions(entry.key) ~= nil)
    local removable = entry ~= nil and self.service.removals:canRemove("C", entry.key)
    self.historyRemove:SetShown(removable)
    local right = removable and -118 or 0
    self.historyRepriceAction:SetPoint("TOPRIGHT", right, 0)
    local adjustable = entry ~= nil
        and self.service.adjustments:canAdjust()
        and self.service.adjustments:subject("C", entry.key) ~= nil
    self.historyAdjust:SetShown(adjustable)
    right = right - (self.historyRepriceAction:IsShown() and self.historyRepriceAction:GetWidth() + 8 or 0)
    self.historyAdjust:SetPoint("TOPRIGHT", right, 0)
    local width = self:size()
    self.historyPanel:SetPoint("TOPLEFT", 0, -34 - 64 - sizes.gap)
    for _, control in ipairs(entry and self.historyList or self.historyDetails) do
        control:Hide()
    end
    if entry then
        self.historyNotice:say(nil)
        local title = entry.title and Widget.display(entry.title) or L.competitionHistoricTitle
        self.historyHero:show(addon.Art.competitionPicture(entry.competitionKind))
        Theme.setText(self.historyHero.title, title)
        self.historyHeading:SetText(L.competitionClosedOn:format(Date.formatRome(entry.result.at)))
        Theme.setTrail(self.historyBack, title)
        Theme.setText(self.historyPanel.title, L.competitionParticipants)
        local participants = {}
        for guid, participant in pairs(entry.result.participants) do
            participants[#participants + 1] = { guid = guid, row = participant }
        end
        table.sort(participants, function(a, b)
            if a.row.won ~= b.row.won then
                return a.row.won
            end
            return a.guid < b.guid
        end)
        local size = self:historySize(#participants, #self.historyDetails, 44)
        local offset = self:paginate(participants, size, self.historyPages)
        self.historyPanel.count:SetText(tostring(#participants))
        for index, control in ipairs(self.historyDetails) do
            local participant = index <= size and participants[offset + index] or nil
            control:SetShown(participant ~= nil)
            if participant then
                local row = participant.row
                local member = self.core.roster.members[participant.guid]
                local meta = { row.attended and L.competitionAttendedShort or L.competitionEnrolledShort }
                if row.team > 0 then
                    table.insert(meta, 1, L.competitionTeam:format(row.team))
                end
                control.cup:SetShown(row.won == true)
                control:set({
                    name = self:member(participant.guid),
                    color = member and addon.TournamentView and addon.TournamentView.classColor(
                        member.classID
                    ) or nil,
                    member = member or {},
                    meta = table.concat(meta, " · "),
                    points = row.won and L.competitionWinnerShort or "",
                    own = participant.guid == self.core.character,
                }, width - 2)
                control.badge:Hide()
            end
        end
    else
        local archive = self.service:archives()
        self.historyNotice:say(#archive == 0 and L.competitionHistoryEmpty or nil, L.competitionHistoryHint)
        local points = self.service:pointHistoryAvailable() and self.service:pointTotal(self.core.character)
            or nil
        if points ~= nil then
            self.historyHeading:SetText(L.competitionGuildPoints:format(points))
        else
            self.historyHeading:SetText(L.competitionPointsUnavailable)
        end
        self.historyHero:show(addon.Art.picture("EventTrophy"))
        Theme.setText(self.historyHero.title, L.competitionHistory)
        Theme.setTrail(self.historyBack, L.competitionHistory)
        Theme.setText(self.historyPanel.title, L.competitionFinished)
        self.historyPanel.count:SetText(#archive > 0 and tostring(#archive) or "")
        local size = self:historySize(#archive, #self.historyList, historyRowHeight)
        local offset = self:paginate(archive, size, self.historyPages)
        self.historyRows = {}
        for index, control in ipairs(self.historyList) do
            local row = index <= size and archive[offset + index] or nil
            self.historyRows[index] = row
            control:SetShown(row ~= nil)
            if row then
                local count, winners = 0, {}
                for guid, participant in pairs(row.result.participants) do
                    count = count + 1
                    if participant.won then
                        winners[#winners + 1] = self:member(guid)
                    end
                end
                table.sort(winners)
                control:set({
                    file = addon.Art.competitionPicture(row.competitionKind),
                    title = row.title and Widget.display(row.title) or L.competitionHistoricTitle,
                    meta = Date.formatRome(row.result.at) .. " · " .. enrolled(count),
                    extra = #winners > 0 and L.competitionWonBy:format(table.concat(winners, ", ")) or "",
                    chips = L.competitionKinds[row.competitionKind]
                            and { { "grey", L.competitionKinds[row.competitionKind] } }
                        or nil,
                })
            end
        end
    end
end

function View:member(guid)
    local member = self.core.roster.members[guid]
    return Widget.display(member and member.target or L.none)
end

-- The organizer seals after the end; who manages the races of the guild may
-- seal a public competition left unsealed (owner, 2026-12-24). Only
-- the organizer holds a hidden ledger before the seal.
function View:sealable(record, at)
    local me, event = self.core.character, record.event
    return event.owner == me
        or (
            self.core.policy:displayManagesRaces()
            and not event.hidden
            and at >= Model.finish(event) + Model.reconciliation
        )
end

function View:refreshBoard(at)
    self.new:SetShown(self.service:canCreate(true) == true)
    local entries, pending = {}, {}
    for _, entry in
        ipairs(self.service:list(math.max(0, at - Model.retention - 86400), at + Model.horizon + 1))
    do
        local record = entry.record
        if not record.cancelled and not record.seal then
            if at < Model.limit(record.event) then
                entries[#entries + 1] = entry
            elseif self:sealable(record, at) and next(record.players) then
                pending[#pending + 1] = entry
            end
        end
    end
    self.boardFilter:SetShown(self.showPending or #pending > 0)
    self.boardFilter:SetText(self.showPending and L.competitionActive or L.competitionPending)
    Theme.setText(self.boardTitle, self.showPending and L.competitionPending or L.competitionActive)
    entries = self.showPending and pending or entries
    if self.screen == "board" and entries[1] then
        -- The race in progress first, else the next one.
        local chosen = entries[1]
        for _, entry in ipairs(entries) do
            if at >= entry.record.event.start then
                chosen = entry
                break
            end
        end
        self.key, self.team, self.screen = chosen.key, 1, "detail"
    end
    Theme.setText(self.boardCount, #entries > 0 and tostring(#entries) or "")
    self:refreshCards(entries, at)
    -- An open race stands under the cards: the notice would cover it.
    self.noRows:say(
        self.screen ~= "detail"
                and #entries == 0
                and (self.showPending and L.competitionPendingEmpty or L.competitionEmpty)
            or nil,
        not self.showPending and L.competitionEmptyHint or nil
    )
end

-- The buttons of the page from the right edge, then a card for each race.
function View:refreshCards(entries, at)
    local width, height = self:size()
    local columns = width >= 900 and 4 or 3
    if self.cardKey ~= self.key then
        -- The chosen race is on the page of cards in sight.
        self.cardKey = self.key
        for index, entry in ipairs(entries) do
            if entry.key == self.key then
                self.cardPage = math.ceil(index / columns)
            end
        end
    end
    local pages = math.max(1, math.ceil(#entries / columns))
    self.cardPage = math.max(1, math.min(self.cardPage, pages))
    self.cardsNext:SetShown(pages > 1)
    self.cardsBack:SetShown(pages > 1)
    self.cardsNext:SetEnabled(self.cardPage < pages)
    self.cardsBack:SetEnabled(self.cardPage > 1)
    local x = 0
    for _, control in ipairs({
        self.new,
        self.historyButton,
        self.boardFilter,
        self.cardsNext,
        self.cardsBack,
    }) do
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("TOPRIGHT", -x, control.label and 0 or -2)
            x = x + (control:GetWidth() or 0) + 8
        end
    end
    local across = math.floor((width - (columns - 1) * cardGap) / columns)
    for index, card in ipairs(self.cards) do
        local entry = index <= columns and entries[(self.cardPage - 1) * columns + index] or nil
        card.key = entry and entry.key
        card:SetShown(entry ~= nil)
        if entry then
            local row = entry.record.event
            local title = Widget.display(row.title)
            -- A battleground competition limited to one battleground names it.
            if row.kind == Model.battleground and row.zone ~= Model.anyBattleground then
                title = L.competitionTitleScope:format(title, self:zoneName(row.zone, row.kind))
            end
            local players = 0
            for _ in pairs(entry.record.players) do
                players = players + 1
            end
            local state = L.competitionStateScheduled
            if self.showPending then
                state = L.competitionStateEnded
            elseif at >= Model.finish(row) then
                state = L.competitionStateWaiting
            elseif at >= row.start then
                state = L.competitionStateLive
            end
            card:SetSize(across, cardHeight(height))
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", (index - 1) * (across + cardGap), -boardHead)
            addon.PictureCard.set(card, {
                kind = state,
                title = title,
                info = Date.formatRome(row.start) .. " · " .. enrolled(players),
                subject = { file = addon.Art.competitionPicture(row.kind) },
                selected = entry.key == self.key,
            })
        end
    end
end

-- The zone line of a competition: a battleground competition covers every
-- battleground or one battleground instance instead of a map.
function View:zoneName(zone, kind)
    if kind == Model.battleground then
        return zone == Model.anyBattleground and L.competitionAnyBattleground
            or L.competitionBattlegrounds[zone]
            or L.pickerUnknownZone
    end
    return Catalog.zoneName(self.core.platform, zone) or L.pickerUnknownZone
end

-- The points panel: the button that opens the loot, then the rules chosen so
-- far with their points.
function View:refreshRules(battleground, locked, height)
    local rules = self.rules.drafts[self.kind]
    local narrow = (self.formPoints:GetWidth() or 0) < 230
    local tall = narrow and math.min(46, math.floor((height - 40) / #self.battlegroundRows)) or 46
    for id, row in ipairs(self.battlegroundRows) do
        row:SetShown(battleground and not locked)
        local _, points = self.rules:find(Model.battleground, id)
        Theme.setOutline(row.switch.edges, points and colors.success or colors.wellEdge)
        row.switch.fill:SetColorTexture(unpack(points and Theme.chipStyles.green[1] or colors.well))
        row.switch.knob:ClearAllPoints()
        row.switch.knob:SetPoint(points and "RIGHT" or "LEFT", points and -3 or 3, 0)
        row.switch.knob:SetColorTexture(unpack(points and colors.successText or colors.placeholder))
        row.name:SetTextColor(unpack(points and colors.text or colors.muted))
        -- A narrow column puts the name over its switch and points.
        row:SetHeight(tall)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -(id - 1) * tall)
        row:SetPoint("TOPRIGHT", 0, -(id - 1) * tall)
        row.name:ClearAllPoints()
        row.switch:ClearAllPoints()
        row.points:ClearAllPoints()
        row.unit:ClearAllPoints()
        if narrow then
            row.name:SetPoint("TOPLEFT", 0, -3)
            row.name:SetPoint("TOPRIGHT", 0, -3)
            row.switch:SetPoint("BOTTOMLEFT", 0, 5)
            row.points:SetPoint("BOTTOMRIGHT", -26, 4)
            row.unit:SetPoint("BOTTOMRIGHT", 0, 9)
        else
            row.name:SetPoint("LEFT", 50, 0)
            row.name:SetPoint("RIGHT", row.points, "LEFT", -8, 0)
            row.switch:SetPoint("LEFT")
            row.points:SetPoint("RIGHT", -26, 0)
            row.unit:SetPoint("RIGHT")
        end
        row.points:SetHeight(narrow and 22 or 30)
        row.name:SetWordWrap(not narrow)
        if points and not (row.points.HasFocus and row.points:HasFocus()) then
            Theme.setText(row.points, tostring(points))
        end
    end
    local loot = not battleground and not locked
    self.lootChooser:SetShown(loot)
    Theme.setText(
        self.formPoints.count,
        loot and #rules > 0 and ("%d / %d"):format(#rules, Model.maximumRules) or ""
    )
    local drops = self.kind == 2 and loot
    self.creatureDropsControl:SetShown(drops)
    self.creatureDropsControl:SetText(self.creatureDrops and L.competitionDropsOn or L.competitionDropsOff)
    local listed = not battleground or locked
    local top = (loot and 38 or 0) + (drops and 38 or 0)
    local footer = self.formFooter or 42
    local room = math.floor((height - top - footer) / 30)
    local size = math.max(0, math.min(#self.formRules, room))
    -- The last line says how many do not fit.
    local shown = #rules > size and size - 1 or #rules
    for index, row in ipairs(self.formRules) do
        local rule = listed and index <= shown and rules[index] or nil
        local more = listed and not rule and index == shown + 1 and index <= size and #rules > shown
        row:SetShown(rule ~= nil or more)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -top - (index - 1) * 30)
        row:SetPoint("TOPRIGHT", 0, -top - (index - 1) * 30)
        local item = rule and self.kind <= 2
        Widget.setItem(row, item and rule.id)
        row.name:ClearAllPoints()
        row.name:SetPoint("LEFT", item and 30 or 0, 0)
        row.name:SetPoint("RIGHT", row.points, "LEFT", -8, 0)
        if rule then
            Theme.setText(row.points, L.competitionPointsValue:format(rule.points))
            Theme.setText(row.name, Widget.display(self.rules:name(self.kind, rule.id, index)))
        elseif more then
            Theme.setText(row.points, "")
            Theme.setText(row.name, L.competitionMoreRules:format(#rules - shown))
        end
        row.name:SetTextColor(unpack(rule and colors.text or colors.muted))
    end
    self.formNoRules:SetPoint("TOPLEFT", 0, -top)
    self.formNoRules:SetPoint("BOTTOMRIGHT", 0, footer)
    self.formNoRules:say(loot and #rules == 0 and L.competitionNoRules or nil, L.competitionNoRulesHint)
end

function View:refreshForm()
    local record = self.editing and self.service:get(self.editing)
    if self.editing and not record then
        -- Deleted for the whole guild while its form was open.
        self.editing = nil
        self:show("board", "competitionRemoved")
        return
    end
    local at = self.core.platform:serverTime()
    -- The kind is fixed once published; from the start also what makes the
    -- points (Model.locked), and once the time is over the end and the Scaglie.
    local fixed = record ~= nil
    local locked = fixed and at ~= nil and at >= record.event.start
    local over = locked and at >= Model.finish(record.event)
    local battleground = self.kind == Model.battleground
    Theme.setText(self.formMain.title, fixed and L.competitionEdit or L.competitionNew)
    Theme.setTrail(self.formBack, fixed and Widget.display(record.event.title) or L.competitionNew)
    self.publishControl:SetText(fixed and L.competitionSaveEdit or L.competitionPublish)
    if fixed and not self.message then
        self.message = locked and "competitionEditLocked" or "competitionEditing"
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
    Theme.setText(self.zoneCaption, battleground and L.competitionBattlegroundScope or L.competitionZone)
    local width, height = self:size()
    -- The kinds are pictures over the whole page; a small window has them as
    -- plain choices inside the form. An edited race shows its own picture.
    local roomy = width >= 640 and height >= 430
    self.kindTiles:SetShown(roomy and not fixed)
    self.formHero:SetShown(roomy and fixed)
    local top = 34
    if roomy then
        self.kindTiles:arrange(width, #L.competitionKinds, 66)
        self.formHero:show(addon.Art.competitionPicture(self.kind))
        Theme.setText(self.formHero.title, fixed and Widget.display(record.event.title) or "")
        Theme.setText(self.formHero.meta, L.competitionKinds[self.kind])
        top = top + 66 + sizes.gap
    end
    self.formMain:SetPoint("TOPLEFT", 0, -top)
    self.formPoints:SetPoint("TOPRIGHT", 0, -top)
    local pointsWidth = math.max(220, math.min(320, math.floor(width * 0.36)))
    self.formPoints:SetWidth(pointsWidth)
    self:placeFormActions(pointsWidth - 2 * sizes.panelPadding)
    local inner = width - pointsWidth - sizes.gap - 2 * sizes.panelPadding - 22
    local content, y = self.formContent, 0
    local function show(control, visible)
        control:SetShown(visible)
        if control.viperiumCaption then
            control.viperiumCaption:SetShown(visible)
        end
        return visible
    end
    local function pin(control, x, offset)
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", x, offset)
    end
    local function heading(name, visible)
        local control = self.formHeadings[name]
        control:SetShown(visible)
        if visible then
            y = y - (y < 0 and 6 or 0)
            pin(control, 0, y)
            control:SetWidth(inner)
            y = y - 28
        end
    end
    -- Lay the fields out top-down, skipping what this state hides.
    local chips = show(self.kindControl, not fixed and not roomy)
    self.kindCaption:SetShown(chips)
    if chips then
        pin(self.kindCaption, 0, y)
        pin(self.kindControl, 0, y - 18)
        y = y - 18 - Theme.layoutChoices(self.kindControl, inner) - 14
    end
    local open = not locked
    heading("race", true)
    show(self.formFields.title, true)
    place(self.formFields.title, 0, y, inner)
    y = y - 60
    self.zoneCaption:SetShown(open)
    show(self.battlegroundControl, open and battleground)
    show(self.zoneChoice, open and not battleground)
    show(self.currentZone, open and not battleground)
    if open then
        pin(self.zoneCaption, 0, y)
        if battleground then
            pin(self.battlegroundControl, 0, y - 18)
            y = y - 18 - Theme.layoutChoices(self.battlegroundControl, inner) - 14
        else
            pin(self.zoneChoice, 0, y - 18)
            local current = math.ceil(Theme.textWidth(self.currentZone.label, 7)) + 26
            self.currentZone:SetWidth(math.min(current, inner))
            self.currentZone:ClearAllPoints()
            -- The current-zone button follows the zone, or goes under it.
            if inner - current - 8 >= 140 then
                self.zoneChoice:SetWidth(inner - current - 8)
                self.currentZone:SetPoint("LEFT", self.zoneChoice, "RIGHT", 8, 0)
                y = y - 62
            else
                self.zoneChoice:SetWidth(inner)
                self.currentZone:SetPoint("TOPLEFT", self.zoneChoice, "BOTTOMLEFT", 0, -6)
                y = y - 98
            end
        end
    end
    heading("time", not over)
    self.startCaption:SetShown(open)
    show(self.start.frame, open)
    show(self.formFields.duration, not over)
    if locked and not over then
        place(self.formFields.duration, 0, y, 90)
        y = y - 62
    end
    if open then
        pin(self.startCaption, 0, y)
        pin(self.start.frame, 0, y - 18)
        -- The duration follows the start, or goes under it.
        local beside = inner >= 240 + 70
        y = beside and y or y - 60
        place(self.formFields.duration, beside and 240 or 0, y, 90)
        y = y - 62
    end
    heading("play", open)
    local series = battleground and open
    show(self.formFields.matches, series)
    self.scoringCaption:SetShown(series)
    show(self.scoringControl, series)
    self.matchesHint:SetShown(series)
    if series then
        place(self.formFields.matches, 0, y, 60)
        local captionWidth = math.ceil(Theme.textWidth(self.formFields.matches.viperiumCaption, 7)) + 14
        local x = math.max(100, captionWidth)
        pin(self.scoringCaption, x, y)
        pin(self.scoringControl, x, y - 18)
        Theme.layoutChoices(self.scoringControl, inner - x)
        y = y - 54
        pin(self.matchesHint, 0, y)
        self.matchesHint:SetWidth(inner)
        y = y - math.max(14, math.ceil(self.matchesHint:GetStringHeight() or 0)) - 12
        -- One battleground, or no number, needs no way to combine them.
        Theme.selectChoice(self.scoringControl, self.scoring)
        local number = tonumber(self.formFields.matches:GetText() or "")
        self.scoringControl:SetAlpha(number and number > 1 and 1 or 0.45)
    end
    self.teamCaption:SetShown(open)
    show(self.teamControl, open)
    self.hiddenCaption:SetShown(open)
    show(self.hiddenControl, open)
    self.hiddenHint:SetShown(open and self.hidden == true)
    show(self.formFields.minimum, open)
    show(self.formFields.maximum, open)
    if open then
        pin(self.teamCaption, 0, y)
        pin(self.teamControl, 0, y - 18)
        Theme.layoutChoices(self.teamControl, inner)
        y = y - 62
        pin(self.hiddenCaption, 0, y)
        pin(self.hiddenControl, 0, y - 18)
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
            pin(self.hiddenHint, 0, y - 53)
        end
        if under then
            x, y = 0, y - 62 - (self.hidden and 10 or 0)
        end
        place(self.formFields.minimum, x, y, 60)
        place(self.formFields.maximum, x + levels[1], y, 60)
        y = y - 62 - (self.hidden and not under and 10 or 0)
    end
    heading("prizes", true)
    self.prizesCaption:SetShown(not over)
    self.prizeInputs:SetShown(not over)
    if not over then
        pin(self.prizesCaption, 0, y)
        pin(self.prizeInputs, 0, y - 18)
        y = y - 32 - self.prizeInputs:arrange(inner)
    end
    place(self.formFields.prize, 0, y, inner)
    y = y - 60
    place(self.formFields.description, 0, y, inner)
    y = y - 56
    content:SetSize(inner, -y)
    self:refreshRules(battleground, locked, height - top - 22 - sizes.panelHeader - 2 * sizes.panelPadding)
end

-- Actions with a shorter caption for a button too narrow for the whole one.
local briefCaptions = {}
for _, key in ipairs({ "Record", "Terminate", "Seal", "Reconciling", "Leave", "LeaveConfirm" }) do
    briefCaptions[L["competition" .. key]] = L.competitionBrief[key]
end
briefCaptions[L.adjust] = L.adjustBrief

--- Lays out the card's action pairs from the bottom of the card.
-- Two in a row, so the facts keep some room.
function View:layoutActions(width)
    local rows = {}
    for _, pair in ipairs(self.detailActions) do
        for _, control in ipairs(pair) do
            if control:IsShown() then
                if #rows == 0 or #rows[#rows] == 2 then
                    rows[#rows + 1] = {}
                end
                table.insert(rows[#rows], control)
            end
        end
    end
    local y = 0
    for index = #rows, 1, -1 do
        local row = rows[index]
        local size = #row == 1 and width or math.floor((width - 8) / 2)
        for column, control in ipairs(row) do
            control:ClearAllPoints()
            control:SetPoint("BOTTOMLEFT", (column - 1) * (size + 8), y)
            control:SetWidth(size)
            local caption = control.fullCaption
            if caption then
                control:SetText(caption)
                if Theme.textWidth(control.label, 7) > size - 16 then
                    control:SetText(briefCaptions[caption])
                end
            end
        end
        y = y + 38
    end
    return y
end

function View:refreshDetail(record, at)
    local row, me = record.event, self.core.character
    local joined = record.players[me]
    local active = not record.cancelled and not record.seal
    Theme.setText(self.heroTitle, Widget.display(row.title))
    -- Chips: state, mode, kind.
    local state, style
    if record.cancelled then
        state, style = L.competitionStateCancelled, "red"
    elseif record.seal then
        state, style = L.competitionStateSealed, "gold"
    elseif at >= Model.finish(row) then
        state, style = row.matches and L.competitionStateWaiting or L.competitionStateEnded, "gold"
    elseif at >= row.start then
        state, style = L.competitionStateLive, "green"
    else
        state, style = L.competitionStateScheduled, "sky"
    end
    Theme.setChip(self.cardChips[1], style, state)
    -- Hidden scores stay concealed until the seal reveals the standings.
    local concealed = row.hidden and not record.seal and not record.cancelled
    self.cardChips[1]:Show()
    self.cardChips[2]:SetShown(concealed == true)
    Theme.setChip(self.cardChips[2], "grey", L.competitionHidden)
    Theme.setChip(
        self.cardChips[3],
        "grey",
        row.teams > 0 and L.competitionTeams:format(row.teams) or L.competitionSolo
    )
    self.cardChips[3]:Show()
    Theme.setChip(self.cardChips[4], "grey", L.competitionKinds[row.kind])
    self.cardChips[4]:Show()
    local width, height = self:size()
    local cardWidth = math.max(240, math.min(320, math.floor(width * 0.38)))
    local inner = cardWidth - 2 * sizes.panelPadding - 12
    self.cardInfo:SetWidth(inner)
    local top = boardHead + cardHeight(height) + 8
    self.detail:SetPoint("TOPLEFT", 0, -top)
    -- After its time a race with a number of battlegrounds shows how many
    -- members it is waiting for; hidden scores tell only the organizer.
    local scores = self.service:canSeeScores(record)
    local waitingFor = active
            and row.matches
            and at >= Model.finish(row)
            and scores
            and Model.unfinished(record)
        or {}
    local live = active and (at < Model.finish(row) or #waitingFor > 0)
    self.timerCaption:SetShown(live)
    self.timer:SetShown(live)
    if #waitingFor > 0 then
        local players = 0
        for _ in pairs(record.players) do
            players = players + 1
        end
        Theme.setText(self.timerCaption, L.competitionWaitingFor)
        Theme.setText(self.timer, L.competitionWaitingCount:format(#waitingFor, players))
    elseif live then
        local starting = at < row.start
        Theme.setText(self.timerCaption, starting and L.competitionStartsIn or L.competitionTimeLeft)
        Theme.setText(self.timer, clock((starting and row.start or Model.finish(row)) - at))
    end
    -- The state, and that the scores are hidden, always show; the other
    -- chips leave when they do not fit.
    self.heroTitle:SetWidth(0)
    local timer = live and Theme.textWidth(self.timer, 9) + Theme.textWidth(self.timerCaption, 7) + 34 or 0
    local titleWidth = math.min(math.ceil(Theme.textWidth(self.heroTitle, 10)) + 2, width - timer - 90)
    self.heroTitle:SetWidth(math.max(60, titleWidth))
    local x, room = titleWidth + 14, width - timer
    for index, chip in ipairs(self.cardChips) do
        if chip:IsShown() and index > 2 and x + chip:GetWidth() > room then
            chip:Hide()
        end
        if chip:IsShown() then
            chip:ClearAllPoints()
            chip:SetPoint("LEFT", self.hero, "LEFT", x, 0)
            x = x + chip:GetWidth() + 6
        end
    end
    -- Facts.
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
    local y = 0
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
            fact.value:SetWidth(inner - 70)
            Theme.setText(fact.value, value[2])
            local lines = math.max(value[3], math.ceil((fact.value:GetStringHeight() or 0) / 18))
            y = y - 18 * math.max(1, lines) - 8
        end
    end
    -- Notes that matter to the member, one short line each.
    local lines = {}
    local departed = record.departed and record.departed[me]
    if departed and departed.forced and active then
        lines[#lines + 1] = L.competitionExpelledNote
    elseif joined then
        lines[#lines + 1] = joined.team > 0 and L.competitionTeam:format(joined.team) or L.competitionJoined
    elseif departed and departed.at >= row.start then
        lines[#lines + 1] = L.competitionLeftLate
    end
    if row.kind == 4 and joined and self.service:canSeeScores(record) and not record.seal then
        local opponent = Model.nextOpponent(record, me)
        if opponent then
            lines[#lines + 1] = L.competitionPairing:format(self:member(opponent))
        end
    end
    if row.matches and joined then
        lines[#lines + 1] = L.competitionMatchesPlayed:format(self.service:matchesPlayed(record), row.matches)
    end
    if row.matches and active and scores and at >= Model.finish(row) and #waitingFor == 0 then
        lines[#lines + 1] = L.competitionAllFinished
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
    self.detailText:ClearAllPoints()
    self.detailText:SetPoint("TOPLEFT", 0, y)
    self.detailText:SetWidth(inner)
    self.detailText:SetText(table.concat(lines, "\n"))
    local infoHeight = -y + (#lines > 0 and (self.detailText:GetStringHeight() or 14 * #lines) or 0) + 8
    -- Actions.
    local lateLeaver = departed and (departed.forced or departed.at >= row.start)
    local canJoin = active
        and at < Model.finish(row)
        and not lateLeaver
        and (not joined or (row.teams > 0 and at < row.start))
    self.joinTeam:SetShown(canJoin and row.teams > 0)
    self.joinTeam:SetText(L.competitionTeam:format(self.team))
    self.join:SetShown(canJoin)
    self.join:SetEnabled(Model.eligible(row, self.core.roster.members[me]) == true)
    Theme.styleButton(self.join, "primary")
    self.duplicate:SetShown(self.service:canCreate(true) == true)
    self.leave:SetShown(joined ~= nil and active and at < Model.limit(row))
    self.leave.fullCaption = self.confirmLeave == self.key and L.competitionLeaveConfirm or L.competitionLeave
    self.adjust:SetShown(not record.cancelled and self.service.adjustments:canAdjust())
    self.adjust.fullCaption = L.adjust
    self.edit:SetShown(self.service:canEdit(record, true) == true)
    self.endNow:SetShown(self.service:canEndNow(record, at, true) == true)
    self.cancel:SetShown(self.service.removals:canRemove("C", self.key))
    self.manual.fullCaption = L.competitionRecord
    -- Before the start every result is refused.
    self.manual:SetShown(active and at >= row.start and self.service:canRecord(record, true))
    local ended = active and at >= Model.finish(row) and self:sealable(record, at)
    self.seal:SetShown(ended)
    local waiting = ended and not Model.settled(record, at)
    self.seal:SetEnabled(not waiting)
    Theme.styleButton(self.seal, "primary")
    self.seal.fullCaption = (
        waiting and L.competitionReconciling
        or row.matches and L.competitionTerminate
        or L.competitionSeal
    )
    self.card:SetWidth(cardWidth)
    local actions = self:layoutActions(cardWidth - 2 * sizes.panelPadding)
    local scroll = self.cardScroll
    scroll:SetPoint("BOTTOMRIGHT", 0, actions + 4)
    self.cardInfo:SetHeight(math.max(1, infoHeight))
    room = scroll:GetHeight() or 0
    local bar = scroll.ScrollBar
    if type(bar) == "table" and type(bar.SetShown) == "function" then
        bar:SetShown(room > 0 and infoHeight > room)
    end
    self:refreshStandings(record)
end

-- "2 di 3 giocati · 410 / 655": the battlegrounds of a member and the points
-- of each, in the order played.
local function matchesText(record, guid)
    local points, played = Model.matchPoints(record, guid)
    local scores = {}
    for match = 1, record.event.matches do
        if points[match] then
            scores[#scores + 1] = tostring(points[match])
        end
    end
    local text = L.competitionMatchesPlayed:format(played, record.event.matches)
    return played > 0 and text .. " · " .. table.concat(scores, " / ") or text
end

--- What a closed race really gave, by member or team: the Scaglie held before
--- it decide the ties. Read again every five seconds, like UI:scaglieStanding.
function View:credited(record)
    local key, at = Model.key(record.event), self.core.platform:serverTime() or 0
    local cache = self.creditedCache
    if not cache or cache.key ~= key or at >= cache.expires then
        cache = { key = key, expires = at + 5, amounts = {} }
        for guid, award in pairs(addon.Scaglie.raceAwards(self.core, "c:" .. key) or {}) do
            local player = record.players[guid]
            cache.amounts[record.event.teams > 0 and player and player.team or guid] = award.amount
        end
        self.creditedCache = cache
    end
    return cache.amounts
end

--- The rows of a standings panel. `inner` is the width of a row.
function View:drawStandings(rows, record, board, offset, size, inner)
    local final = record.seal
        and self.core.guild.competitionResults
        and self.core.guild.competitionResults[Model.key(record.event)]
    local winners = final and Model.winners(record, record.seal.winner)
    local credited = final and record.event.prizes and self:credited(record) or nil
    local me = self.core.character
    local leader = board[1] and math.max(0, board[1].total) or 0
    local team = record.event.teams > 0
    -- "2 di 3 giocati · 410 / 655", up to four figures a battleground.
    local letters = record.event.matches and 17 + 6 * math.min(3, record.event.matches) or 0
    for index, control in ipairs(rows) do
        local row = index <= size and board[offset + index] or nil
        control:SetShown(row ~= nil)
        if row then
            local member = not team and self.core.roster.members[row.key] or nil
            local player = not team and record.players[row.key]
            local meta = {}
            if player and player.team > 0 then
                meta[#meta + 1] = L.competitionTeam:format(player.team)
            end
            if player and record.event.matches then
                meta[#meta + 1] = matchesText(record, row.key)
            end
            if winners and winners[row.key] then
                meta[#meta + 1] = L.competitionWinnerShort
            end
            -- What the place earns, once it has points.
            local amount = row.total > 0 and addon.Scaglie.amount(record.event.prizes, row.rank) or 0
            if credited then
                amount = credited[row.key] or 0
            end
            control:set({
                rank = row.rank,
                name = team and L.competitionTeam:format(row.key) or self:member(row.key),
                color = member and addon.TournamentView and addon.TournamentView.classColor(member.classID)
                    or nil,
                member = member,
                meta = table.concat(meta, " · "),
                letters = letters,
                points = L.competitionPointsValue:format(row.total),
                share = leader > 0 and math.max(0, row.total) / leader or 0,
                prize = record.event.prizes and (amount > 0 and ("+%d"):format(amount) or "") or nil,
                own = row.key == me
                    or (team and record.players[me] and record.players[me].team == row.key)
                    or false,
            }, inner)
        end
    end
end

--- The standings panel: rank, name, a short meta line and the points.
function View:refreshStandings(record)
    local visible = self.service:canSeeScores(record)
    local final = record.seal
        and self.core.guild.competitionResults
        and self.core.guild.competitionResults[Model.key(record.event)]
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
    local rest = height - boardHead - cardHeight(height) - 8 - detailHead - 4 - 22 - 34 - 12 - 44
    local size = math.max(1, math.min(#self.standingRows, math.floor(rest / 44)))
    local cardWidth = math.max(240, math.min(320, math.floor(width * 0.38)))
    self:drawStandings(self.standingRows, record, board, 0, size, width - cardWidth - 28)
    self.standingsEmpty:say(
        not visible and self:concealedText(record) or (#board == 0 and L.competitionNoScores or nil)
    )
end

-- What a participant sees of a hidden race before the seal: the notice that
-- the standings are hidden and, once enrolled, the points they were told of.
function View:concealedText(record)
    if record.seal then
        return L.competitionWaiting
    end
    if not record.players[self.core.character] then
        return L.competitionScoresHidden
    end
    return L.competitionScoresHidden
        .. "\n"
        .. L.competitionOwnPoints:format(self.service:personalPoints(record))
end

function View:refreshResults(record)
    local visible = self.service:canSeeScores(record)
    Theme.setTrail(self.resultsBack, Widget.display(record.event.title))
    self.toggleAudit:SetShown(visible)
    self.toggleAudit:SetText(self.audit and L.competitionResults or L.competitionAudit)
    self.toggleAudit:SetWidth(math.ceil(Theme.textWidth(self.toggleAudit.label, 7)) + 26)
    Theme.setText(self.resultsPanel.title, self.audit and L.competitionAudit or L.competitionResults)
    local final = record.seal
        and self.core.guild.competitionResults
        and self.core.guild.competitionResults[Model.key(record.event)]
    local entries = {}
    if visible and self.audit then
        for index = record.head, 1, -1 do
            local entry = record.ledger[index]
            if entry then
                entries[#entries + 1] = entry
            end
        end
        for _, row in ipairs(addon.Adjustments.of(self.core.guild, "C", self.key)) do
            if row.points ~= 0 then
                -- The newest first, like the ledger.
                entries[#entries + 1] = {
                    delta = row.points,
                    target = row.target,
                    reason = row.reason,
                    source = "A",
                    at = row.at,
                }
            end
        end
        table.sort(entries, function(a, b)
            if a.at ~= b.at then
                return a.at > b.at
            end
            return (a.sequence or math.huge) > (b.sequence or math.huge)
        end)
    elseif visible then
        entries = self.service:standings(record)
    end
    local heading = record.seal and (final and L.competitionFinalized or L.competitionWaiting)
        or L.competitionLive
    if final and record.seal.reason ~= "" then
        heading = heading .. " " .. Widget.display(record.seal.reason)
    end
    self.resultHeading:SetText(heading)
    self.resultHeading:SetShown(#entries > 0 and not self.audit)
    self.resultsEmpty:say(
        not visible and self:concealedText(record) or (#entries == 0 and L.competitionNoScores or nil)
    )
    self.resultsPanel.count:SetText(#entries > 0 and tostring(#entries) or "")
    local top = self.audit and -sizes.panelPadding or 24
    local size = self:rowsThatFit(#entries, #self.resultRows, top, 44)
    local offset = self:paginate(entries, size, self.resultPages)
    for index, control in ipairs(self.resultRows) do
        for _, row in ipairs({ control, self.auditRows[index] }) do
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", -sizes.panelPadding + 1, -top - (index - 1) * 44)
            row:SetPoint("TOPRIGHT", sizes.panelPadding - 1, -top - (index - 1) * 44)
        end
        local row = self.audit and index <= size and entries[offset + index] or nil
        local entry = self.auditRows[index]
        entry:SetShown(row ~= nil)
        if row then
            Theme.setText(entry.delta, ("%+d"):format(row.delta))
            entry.delta:SetTextColor(unpack(row.delta < 0 and colors.danger or colors.successText))
            Theme.setText(entry.name, self:member(row.target))
            Theme.setText(entry.reason, Widget.display(row.reason))
            local reasoned = entry.reason:GetText() ~= nil and entry.reason:GetText() ~= ""
            entry.name:ClearAllPoints()
            entry.name:SetPoint(reasoned and "TOPLEFT" or "LEFT", 88, reasoned and -6 or 0)
            entry.name:SetPoint("RIGHT", entry.source, "LEFT", -8, 0)
            Theme.setChip(entry.source, "grey", L.competitionSources[row.source] or "")
        end
    end
    local width = self:size()
    self:drawStandings(self.resultRows, record, self.audit and {} or entries, offset, size, width - 2)
end

--- `quiet` marks the refresh of every half second. The pages of the loot are
--- always drawn again: it shows what their search has found meanwhile.
function View:refresh(quiet)
    local at = self.core.platform:serverTime()
    local ready = at ~= nil and self.service:ready()
    local searching = self.screen == "lootRules" or self.screen == "fishingLoot"
    if addon.PageParts.settled(self, ready and at, quiet and not searching) then
        return
    end
    if self.character ~= self.core.character then
        self.character, self.screen, self.key, self.historyEntry = self.core.character, "board", nil, nil
        self.showPending = nil
        self.repriceDraft = nil
    end
    local record = ready and self.key and self.service:get(self.key)
    if
        ready
        and not record
        and self.screen ~= "board"
        and self.screen ~= "form"
        and self.screen ~= "lootRules"
        and self.screen ~= "fishingLoot"
        and self.screen ~= "history"
        and self.screen ~= "historyReprice"
        and self.screen ~= "adjustment"
    then
        self.screen = "board"
    end
    if ready and (self.screen == "board" or self.screen == "detail") then
        -- An open race stays under the cards; without one the board picks it.
        self:refreshBoard(at)
        record = self.key and self.service:get(self.key)
        self.board:Show()
    else
        self.board:Hide()
    end
    self:showBuilt(ready and self.screen or nil)
    if ready then
        self.service:touch()
        if self.screen == "history" then
            self:refreshHistory()
        elseif self.screen == "historyReprice" then
            self:refreshHistoryReprice()
        elseif self.screen == "form" then
            self:refreshForm()
        elseif self.screen == "lootRules" then
            self:refreshLootRules()
        elseif self.screen == "fishingLoot" then
            self.fishingLoot:refresh()
        elseif self.screen == "adjustment" then
            if not self.adjustment:refresh(self:size()) then
                self:show(self.historyEntry and "history" or "board")
                return
            end
        elseif self.screen == "detail" then
            self:refreshDetail(record, at)
        elseif self.screen == "unfinished" then
            self:refreshUnfinished(record)
        elseif self.screen == "results" then
            self:refreshResults(record)
        elseif self.screen == "score" then
            self:refreshScore(record)
        elseif self.screen == "final" then
            self:refreshFinal(record)
        end
    end
    if ready then
        self.rules:requestNames()
    end
    self.status:SetText(ready and (L[self.message] or "") or L.unavailable)
end
