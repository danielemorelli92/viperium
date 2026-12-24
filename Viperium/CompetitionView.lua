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
    self:buildForm()
    self:buildLootRules()
    self:buildDetail()
    self:buildScore()
    self:buildResults()
    self:buildUnfinished()
    self:buildFinal()
    self:buildHistory()
    self:buildHistoryReprice()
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
    self.screen, self.message, self.page = screen, message, 1
    self:refresh()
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
local boardRowHeight = PageParts.rowHeight + 8

function View:buildBoard()
    local frame = panel(self.pane)
    self.board = frame
    self.new = Theme.actionButton(frame, "primary", L.competitionNew, 180, function()
        self:openForm()
    end, 32)
    self.new:SetPoint("TOPRIGHT")
    local history = Theme.actionButton(frame, "secondary", L.competitionHistory, 130, function()
        self.historyEntry = nil
        self.service:touchArchive()
        self:show("history")
    end, 32)
    history:SetPoint("TOPLEFT")
    self.boardFilter = Theme.actionButton(frame, "secondary", L.competitionPending, 140, function()
        self.showPending = not self.showPending
        self:show("board")
    end, 32)
    self.boardFilter:SetPoint("LEFT", history, "RIGHT", 8, 0)
    local list = Theme.panel(frame, L.competitionActive)
    list:SetPoint("TOPLEFT", 0, -44)
    list:SetPoint("BOTTOMRIGHT", 0, 22)
    self.boardPanel = list
    self.noRows = PageParts.notice(list.body, "competitions")
    -- Each race over the picture of its kind: title, when and where, prizes,
    -- and the state and kind chips.
    self.boardRows = {}
    for i = 1, 8 do
        local row = PageParts.pictureRow(list.body, self.core, function()
            local entry = self.rows[i]
            if entry then
                self:open(entry.key)
            end
        end)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * boardRowHeight)
        row:SetPoint("TOPRIGHT", 0, -(i - 1) * boardRowHeight)
        self.boardRows[i] = row
    end
    self.boardPages = self:pages(list.body, 0)
    self.boardPages.next:ClearAllPoints()
    self.boardPages.next:SetPoint("BOTTOMRIGHT", list.body, "BOTTOMRIGHT")
    self.boardPages.prev:ClearAllPoints()
    self.boardPages.prev:SetPoint("RIGHT", self.boardPages.next, "LEFT", -4, 0)
    self.boardPages.count:ClearAllPoints()
    self.boardPages.count:SetPoint("RIGHT", self.boardPages.prev, "LEFT", -8, 0)
end

local teamCounts = { 0, 2, 3, 4 }

function View:buildForm()
    local frame = panel(self.pane)
    self.form = frame
    self.formBack = self:back(frame, "board")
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
    self.kindControl = Theme.choices(content, L.competitionKinds, function(index)
        self.kind = index
        self.lootPick, self.lootOnlySelected = nil, false
        self.lootSearch:SetText("")
        self:refresh()
    end)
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
                self.rules:change(Model.battleground, id, tonumber(row.points:GetText()) or 1)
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
        row.name:SetWordWrap(false)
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
                self.rules:change(Model.battleground, id, value)
            end
        end)
        row.name:SetPoint("RIGHT", row.points, "LEFT", -8, 0)
        self.battlegroundRows[id] = row
    end
    self.formRuleText = Theme.text(body, "body", colors.text)
    self.formRuleText:SetPoint("TOPLEFT", 0, -6)
    self.lootChooser = Theme.actionButton(body, "secondary", L.lootRules, 200, function()
        self.lootZone = self.formZone
        self.lootZoneName = Catalog.zoneName(self.core.platform, self.lootZone)
        self.lootDirty = true
        self:show("lootRules")
    end, 30)
    self.lootChooser:SetPoint("TOPLEFT", 0, -32)
    self.lootChooser:SetPoint("RIGHT")
    self.creatureDropsControl = Theme.actionButton(body, "secondary", "", 200, function()
        self.creatureDrops = not self.creatureDrops
        self:refresh()
    end, 30)
    self.creatureDropsControl:SetPoint("TOPLEFT", 0, -70)
    self.creatureDropsControl:SetPoint("RIGHT")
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
    discard:SetWidth(math.max(90, math.ceil(Theme.textWidth(discard.label, 7)) + 28))
    publish:SetWidth(math.max(140, math.ceil(Theme.textWidth(publish.label, 7)) + 28))
    discard:ClearAllPoints()
    publish:ClearAllPoints()
    if discard:GetWidth() + publish:GetWidth() + 8 <= inner then
        publish:SetPoint("BOTTOMRIGHT")
        discard:SetPoint("RIGHT", publish, "LEFT", -8, 0)
    else
        publish:SetPoint("BOTTOMLEFT")
        publish:SetPoint("BOTTOMRIGHT")
        discard:SetPoint("BOTTOMLEFT", 0, 42)
        discard:SetPoint("BOTTOMRIGHT", 0, 42)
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
    self.start:set(editing and template.start or addon.DatePicker.upcoming(at))
    self.rules:reset(self.kind, template and template.rules)
    local battleground = template and template.kind == Model.battleground
    self.formZone = not battleground and template and template.zone or self.service:zone()
    self.formBattleground = battleground and template.zone or Model.anyBattleground
    self.lootPick, self.lootOnlySelected = nil, false
    self.lootSearch:SetText("")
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
        duration = template and template.duration or 60,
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
    end
end

function View:selectLootItem(id)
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
        self:selectLootItem(id)
    elseif self.kind <= 2 then
        self.picker:open(L.pickerItem, function(query)
            return Catalog.items(self.core, query)
        end, function(row)
            self.rules.names[row.id] = row.original or row.name
            self:selectLootItem(row.id)
        end, self.lootSearch:GetText(), L.pickerItemsEmpty)
    end
end

function View:buildLootRules()
    local frame = panel(self.pane)
    self.lootRules = frame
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
            self.lootZoneName,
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
    self.detailBack = self:back(frame, "board")
    -- The picture band: title and chips on the left, the timer on the right.
    local hero = PageParts.band(frame, self.core, 84)
    hero:SetPoint("TOPLEFT", 0, -30)
    hero:SetPoint("TOPRIGHT", 0, -30)
    self.hero = hero
    self.heroTitle = Theme.text(hero.top, "page", colors.goldBright)
    self.heroTitle:SetPoint("TOPLEFT", 16, -14)
    self.heroTitle:SetWordWrap(false)
    self.cardChips = {}
    for index = 1, 4 do
        self.cardChips[index] = Theme.chip(hero.top, "grey", "")
    end
    self.timerCaption = Theme.text(hero.top, "label", colors.railText)
    self.timerCaption:SetPoint("TOPRIGHT", -16, -18)
    self.timerCaption:SetJustifyH("RIGHT")
    self.timer = Theme.text(hero.top, "page", colors.goldBright)
    if self.timer.SetFont then
        self.timer:SetFont(Theme.fonts.serif, 24, "")
    end
    self.timer:SetPoint("TOPRIGHT", self.timerCaption, "BOTTOMRIGHT", 0, -4)
    self.timer:SetJustifyH("RIGHT")
    local standings = Theme.panel(frame, L.competitionLive)
    standings:SetPoint("TOPLEFT", hero, "BOTTOMLEFT", 0, -sizes.gap)
    standings:SetPoint("BOTTOMLEFT", 0, 22)
    self.standings = standings
    standings.title:SetPoint("RIGHT", standings.count, "LEFT", -8, 0)
    standings.title:SetWordWrap(false)
    self.standingRows = {}
    for index = 1, 10 do
        local row = CreateFrame("Frame", nil, standings.body)
        row:SetHeight(44)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 44)
        row:SetPoint("TOPRIGHT", 0, -(index - 1) * 44)
        Theme.line(row, "BOTTOM", colors.divider)
        -- The own row is selected, as in the mockup.
        row.highlight = Theme.rectangle(row, colors.selected)
        row.highlight:SetPoint("TOPLEFT", -sizes.panelPadding + 1, 0)
        row.highlight:SetPoint("BOTTOMRIGHT", sizes.panelPadding - 1, 1)
        row.highlight:Hide()
        local badge = CreateFrame("Frame", nil, row)
        badge:SetSize(28, 28)
        badge:SetPoint("LEFT", 2, 0)
        row.badge = Theme.rectangle(badge, colors.well, "ARTWORK")
        row.badge:SetAllPoints()
        row.badgeEdges = Theme.outline(badge, colors.wellEdge, 1, 0, "OVERLAY")
        row.rank = Theme.text(badge, "body", colors.text)
        row.rank:SetPoint("CENTER")
        row.name = Theme.text(row, "body", colors.text)
        row.name:SetPoint("TOPLEFT", 42, -7)
        row.name:SetWordWrap(false)
        row.meta = Theme.text(row, "meta", colors.muted)
        row.meta:SetPoint("TOPLEFT", 42, -25)
        row.meta:SetWordWrap(false)
        row.points = Theme.text(row, "body", colors.goldBright)
        row.points:SetPoint("RIGHT", -4, 0)
        row.points:SetWidth(70)
        row.points:SetJustifyH("RIGHT")
        -- Points as a share of the leader's.
        row.bar = CreateFrame("Frame", nil, row)
        row.bar:SetSize(160, 8)
        row.bar:SetPoint("RIGHT", row.points, "LEFT", -12, 0)
        Theme.rectangle(row.bar, Theme.hex("#26342D")):SetAllPoints()
        Theme.outline(row.bar, colors.dividerStrong)
        row.barFill = Theme.rectangle(row.bar, colors.gold, "ARTWORK")
        row.barFill:SetPoint("TOPLEFT", 1, -1)
        row.barFill:SetPoint("BOTTOMLEFT", 1, 1)
        row.meta:SetPoint("RIGHT", row.bar, "LEFT", -8, 0)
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
    card:SetPoint("TOPRIGHT", hero, "BOTTOMRIGHT", 0, -sizes.gap)
    card:SetPoint("BOTTOMRIGHT", 0, 22)
    standings:SetPoint("RIGHT", card, "LEFT", -sizes.gap, 0)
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
        local key = Theme.text(body, "label", colors.muted)
        local value = Theme.text(body, "body", colors.text)
        value:SetPoint("TOPLEFT", key, "BOTTOMLEFT", 0, -3)
        value:SetJustifyV("TOP")
        self.cardFacts[index] = { key = key, value = value }
    end
    self.detailText = Theme.text(body, "meta", colors.secondary)
    self.detailText:SetJustifyV("TOP")
    self.detailText:SetWordWrap(true)
    body = card.body
    local function action(kind, caption, onClick)
        return Theme.actionButton(body, kind, caption, 130, onClick, 30)
    end
    self.joinTeam = action("secondary", "", function()
        local event = self.service:get(self.key).event
        self.team = self.team % event.teams + 1
        self:refresh()
    end)
    self.join = action("primary", L.competitionJoin, function()
        local record = self.service:get(self.key)
        self:show("detail", self.service:join(record, record.event.teams > 0 and self.team or 0))
    end)
    self.manual = action("secondary", L.competitionRecord, function()
        self:openScore()
    end)
    self.seal = action("primary", L.competitionSeal, function()
        self.finalFields.winner:SetText("")
        self.finalFields.reason:SetText("")
        -- Who still has battlegrounds to play is shown before closing.
        local waiting = Model.unfinished(self.service:get(self.key))
        self:show(#waiting > 0 and "unfinished" or "final")
    end)
    self.edit = action("secondary", L.competitionEdit, function()
        local record = self.service:get(self.key)
        if record then
            self:openForm(record.event, self.key)
        end
    end)
    self.duplicate = action("secondary", L.competitionDuplicate, function()
        self:openForm(self.service:get(self.key).event)
    end)
    self.cancel = action("red", L.competitionCancel, function()
        self:show("detail", self.service:cancel(self.service:get(self.key)))
    end)
    self.leave = action("red", L.competitionLeave, function()
        local record = self.service:get(self.key)
        local at = self.core.platform:serverTime()
        if record and at and at >= record.event.start and self.confirmLeave ~= self.key then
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
        { self.edit, self.duplicate },
        { self.cancel },
        { self.leave },
    }
end

function View:buildScore()
    local frame = panel(self.pane)
    self.score = frame
    self:back(frame, "detail")
    self.scoreMode = button(frame, "", 165, 97, 0, function()
        self.correction = not self.correction
        self:refresh()
    end)
    self.scoreFields = {
        target = field(frame, L.competitionMember, 0, -40, nil, 80),
        amount = field(frame, L.competitionAmount, 220, -88, 213, 8),
        reason = field(frame, L.competitionReason, 0, -186, nil, 120),
    }
    label(frame, 0, -137):SetText(L.competitionWhen)
    self.observed = self.dates:field(frame, 0, -155, true)
    self.observedNow = button(frame, L.competitionUseNow, 194, 0, -155, function()
        self.useNow = false
        self:refresh()
    end)
    self.resetObserved = button(frame, L.dateNow, 85, 230, -155, function()
        self.useNow = true
        self:refresh()
    end)
    self.scoreChoice = Picker.dropdown(frame, L.competitionChooseRule, 209, 0, -106, function(_, menu)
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
    self.scoreMatch = button(frame, "", 165, 270, 0, function()
        local event = self.service:get(self.key).event
        self.matchPick = self.matchPick % event.matches + 1
        self:refresh()
    end)
    self.scoreZone = label(frame, 229, -137)
    self.opponent = field(frame, L.competitionOpponent, 0, -228, nil, 80)
    self.scoreHelp = label(frame, 0, -231)
    button(frame, L.calendarSave, 139, 285, -270, function()
        self:saveScore()
    end)
end

function View:openScore()
    local at = self.core.platform:serverTime()
    if not at then
        return
    end
    self.correction, self.useNow, self.matchPick = false, true, 1
    self.observed:set(at)
    self.opponent:SetText("")
    for key, control in pairs(self.scoreFields) do
        control:SetText(key == "amount" and "1" or "")
    end
    local rules = self.service:get(self.key).event.rules
    self.scoreRule = #rules == 1 and rules[1].id or nil
    self:show("score")
end

function View:saveScore()
    local f = values(self.scoreFields)
    local target = addon.RosterReader.resolve(self.core.roster, f.target)
    local record = self.service:get(self.key)
    local opponent
    if record.event.kind == 4 and not self.correction then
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
                self.correction,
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
    self:back(frame, "detail")
    self.toggleAudit = button(frame, L.competitionAudit, 135, 97, 0, function()
        self.audit, self.page = not self.audit, 1
        self:refresh()
    end)
    self.resultHeading = label(frame, 0, -35)
    self.resultRows = {}
    for i = 1, 8 do
        self.resultRows[i] = label(frame, 0, -62 - (i - 1) * 25)
    end
    self.resultPages = self:pages(frame, -275)
end

-- The warning before closing a race somebody has not finished: who, how many
-- battlegrounds are left, and the choice between closing and waiting.
function View:buildUnfinished()
    local frame = panel(self.pane)
    self.unfinished = frame
    self:back(frame, "detail")
    local card = Theme.panel(frame, L.competitionUnfinished)
    card:SetPoint("TOPLEFT", 0, -34)
    card:SetPoint("BOTTOMRIGHT", 0, 22)
    self.unfinishedPanel = card
    self.unfinishedRows = {}
    for index = 1, 10 do
        local row = Theme.text(card.body, "body", colors.text)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 26)
        row:SetPoint("TOPRIGHT", 0, -(index - 1) * 26)
        row:SetWordWrap(false)
        self.unfinishedRows[index] = row
    end
    local help = Theme.text(card.body, "meta", colors.secondary)
    help:SetPoint("BOTTOMLEFT", 0, 44)
    help:SetPoint("BOTTOMRIGHT", 0, 44)
    help:SetWordWrap(true)
    help:SetText(L.competitionUnfinishedHelp)
    self.waitAction = Theme.actionButton(card.body, "primary", L.competitionWait, 130, function()
        self:show("detail")
    end, 32)
    self.waitAction:SetPoint("BOTTOMRIGHT")
    self.sealAnyway = Theme.actionButton(card.body, "red", L.competitionSealAnyway, 170, function()
        self:show("final")
    end, 32)
    self.sealAnyway:SetPoint("RIGHT", self.waitAction, "LEFT", -8, 0)
end

function View:refreshUnfinished(record)
    local waiting = Model.unfinished(record)
    if #waiting == 0 then
        -- The last results arrived while the warning was open.
        self:show("final")
        return
    end
    local _, height = self:size()
    local size =
        math.max(1, math.min(#self.unfinishedRows, math.floor((height - 34 - 22 - 34 - 24 - 84) / 26)))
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
        control:SetText(text or "")
    end
end

function View:buildFinal()
    local frame = panel(self.pane)
    self.final = frame
    self:back(frame, "detail")
    self.finalFields = {
        winner = field(frame, L.competitionTieWinner, 0, -48, nil, 80),
        reason = field(frame, L.competitionReason, 0, -101, nil, 120),
    }
    label(frame, 0, -154):SetText(L.competitionTieHelp)
    label(frame, 0, -180):SetText(L.competitionFinalReview)
    button(frame, L.competitionSeal, 158, 273, -218, function()
        local f = values(self.finalFields)
        local record = self.service:get(self.key)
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
    end)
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
    self.historyRepriceAction = Theme.actionButton(frame, "secondary", L.competitionReprice, 140, function()
        self:openHistoryReprice()
    end, 28)
    self.historyRepriceAction:SetPoint("RIGHT", refresh, "LEFT", -8, 0)
    self.historyRepriceAction:Hide()
    -- One meta line (the guild points, or the race and its date), then the
    -- races or the participants as table rows.
    self.historyHeading = Theme.text(frame, "meta", colors.muted)
    self.historyHeading:SetPoint("TOPLEFT", 0, -38)
    self.historyHeading:SetPoint("TOPRIGHT", 0, -38)
    self.historyHeading:SetWordWrap(false)
    local list = Theme.panel(frame, L.competitionHistory)
    list:SetPoint("TOPLEFT", 0, -60)
    list:SetPoint("BOTTOMRIGHT", 0, 22)
    self.historyPanel = list
    self.historyNotice = PageParts.notice(list.body, "competitions")
    self.historyList, self.historyDetails = {}, {}
    for i = 1, 12 do
        local row = Theme.tableRow(list.body, function()
            self.historyEntry = self.historyRows[i]
            self:show("history")
        end)
        Widget.span(row, list.body, -sizes.panelPadding + 1, -(i - 1) * sizes.row, sizes.panelPadding - 1)
        Theme.stripeRow(row, i)
        row.label = Theme.text(row, "body", colors.text)
        row.label:SetPoint("LEFT", 12, 0)
        row.label:SetPoint("RIGHT", -12, 0)
        row.label:SetWordWrap(false)
        row:SetFontString(row.label)
        self.historyList[i] = row
        local detail = Theme.text(list.body, "body", colors.text)
        detail:SetPoint("TOPLEFT", 0, -(i - 1) * sizes.row - 9)
        detail:SetPoint("TOPRIGHT", 0, -(i - 1) * sizes.row - 9)
        detail:SetWordWrap(false)
        self.historyDetails[i] = detail
    end
    self.historyPages = self:pages(list.body, 0)
    self.historyPages.next:ClearAllPoints()
    self.historyPages.next:SetPoint("BOTTOMRIGHT")
    self.historyPages.prev:ClearAllPoints()
    self.historyPages.prev:SetPoint("RIGHT", self.historyPages.next, "LEFT", -4, 0)
    self.historyPages.count:ClearAllPoints()
    self.historyPages.count:SetPoint("RIGHT", self.historyPages.prev, "LEFT", -8, 0)
end

-- Rows of the history panel that fit the window.
function View:historySize()
    local _, height = self:size()
    return math.max(1, math.min(#self.historyList, math.floor((height - 60 - 22 - 34 - 24 - 40) / sizes.row)))
end

function View:buildHistoryReprice()
    local frame = panel(self.pane)
    self.historyReprice = frame

    self.repriceCancel = button(frame, L.competitionRepriceCancel, 100, 0, 0, function()
        self.repriceDraft = nil
        self:show("history")
    end)

    self.repriceRule = button(frame, "", 310, 0, -42, function()
        local draft = self.repriceDraft

        if not draft or draft.newPoints then
            return
        end

        draft.index = draft.index % #draft.options + 1
        self.repriceInput:SetText(tostring(draft.options[draft.index].points))
        self:refresh()
    end)

    self.repriceInput = field(frame, L.competitionRepriceValue, 0, -92, 130, 4)
    self.repriceInput:SetNumeric(true)

    self.repriceSummary = label(frame, 0, -155)

    self.repriceReview = button(frame, L.competitionRepriceReview, 150, 0, -205, function()
        self:reviewHistoryReprice()
    end)

    self.repriceConfirm = button(frame, L.competitionRepriceConfirm, 160, 0, -205, function()
        self:saveHistoryReprice()
    end)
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

    self.repriceRule:SetText(L.competitionRepriceRule:format(selected.rule, selected.points))

    self.repriceRule:SetShown(not confirming)
    self.repriceRule:SetEnabled(#draft.options > 1)
    self.repriceInput:SetShown(not confirming)
    self.repriceInput.viperiumCaption:SetShown(not confirming)
    self.repriceReview:SetShown(not confirming)
    self.repriceConfirm:SetShown(confirming)

    self.repriceSummary:SetText(
        confirming and L.competitionRepriceSummary:format(selected.rule, selected.points, draft.newPoints)
            or ""
    )
end

function View:refreshHistory()
    local entry = self.historyEntry
    self.historyRepriceAction:SetShown(entry ~= nil and self.service:pointRepriceOptions(entry.key) ~= nil)
    if entry then
        self.historyNotice:say(nil)
        local title = entry.title and Widget.display(entry.title) or L.competitionHistoricTitle
        self.historyHeading:SetText(L.competitionHistoryTitle:format(title, Date.formatRome(entry.result.at)))
        Theme.setTrail(self.historyBack, title)
        Theme.setText(self.historyPanel.title, title)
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
        local size = self:historySize()
        local offset = self:paginate(participants, size, self.historyPages)
        self.historyPanel.count:SetText(tostring(#participants))
        for index, control in ipairs(self.historyDetails) do
            local participant = index <= size and participants[offset + index] or nil
            self.historyList[index]:Hide()
            if participant then
                local row = participant.row
                local team = row.team > 0 and (" · " .. L.competitionTeam:format(row.team)) or ""
                local attendance = row.attended and L.competitionAttended or L.competitionEnrolledOnly
                control:SetText(
                    self:member(participant.guid)
                        .. team
                        .. attendance
                        .. (row.won and L.competitionWinner or "")
                )
                control:Show()
            else
                control:Hide()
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
        Theme.setTrail(self.historyBack, L.competitionHistory)
        Theme.setText(self.historyPanel.title, L.competitionHistory)
        self.historyPanel.count:SetText(#archive > 0 and tostring(#archive) or "")
        local size = self:historySize()
        local offset = self:paginate(archive, size, self.historyPages)
        self.historyRows = {}
        for index, control in ipairs(self.historyList) do
            local row = index <= size and archive[offset + index] or nil
            self.historyDetails[index]:Hide()
            self.historyRows[index] = row
            control:SetShown(row ~= nil)
            if row then
                local title = row.title and Widget.display(row.title) or L.competitionHistoricTitle
                control:SetText(L.competitionRow:format(Date.formatRome(row.result.at), title))
            end
        end
    end
end

function View:member(guid)
    local member = self.core.roster.members[guid]
    return Widget.display(member and member.target or L.none)
end

-- The organizer seals after the end; the addon administrator may seal a
-- public competition the organizer left unsealed (owner, 2026-12-21). Only
-- the organizer holds a hidden ledger before the seal.
function View:sealable(record, at)
    local me, event = self.core.character, record.event
    return event.owner == me
        or (
            self.service:administrator(me)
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
    -- The first visit opens the one race in progress directly; the list
    -- stays one "Indietro" away.
    local live = {}
    for _, entry in ipairs(entries) do
        if at >= entry.record.event.start then
            live[#live + 1] = entry
        end
    end
    if #live == 1 and not self.boardSeen and not self.showPending then
        self.boardSeen = true
        self:open(live[1].key)
        return
    end
    self.boardSeen = true
    self.boardFilter:SetShown(self.showPending or #pending > 0)
    self.boardFilter:SetText(self.showPending and L.competitionActive or L.competitionPending)
    Theme.setText(self.boardPanel.title, self.showPending and L.competitionPending or L.competitionActive)
    entries = self.showPending and pending or entries
    self.boardPanel.count:SetText(#entries > 0 and tostring(#entries) or "")
    local _, height = self:size()
    local room = height - 44 - 22 - 34 - 24
    local size = math.floor((room + 8) / boardRowHeight)
    if #entries > size then
        -- The page controls take the foot of the list.
        size = math.floor((room - 34) / boardRowHeight)
    end
    size = math.max(1, math.min(#self.boardRows, size))
    local offset = self:paginate(entries, size, self.boardPages)
    self.rows = {}
    for i, control in ipairs(self.boardRows) do
        local entry = i <= size and entries[offset + i] or nil
        self.rows[i] = entry
        control:SetShown(entry ~= nil)
        if entry then
            local row = entry.record.event
            local title = row.title
            -- A battleground competition limited to one battleground names it.
            if row.kind == Model.battleground and row.zone ~= Model.anyBattleground then
                title = L.competitionTitleScope:format(title, self:zoneName(row.zone, row.kind))
            end
            local players = 0
            for _ in pairs(entry.record.players) do
                players = players + 1
            end
            local state
            if self.showPending then
                state = { "gold", L.competitionStateEnded }
            elseif at >= Model.finish(row) then
                state = { "gold", L.competitionStateWaiting }
            elseif at >= row.start then
                state = { "green", L.competitionStateLive }
            else
                state = { "sky", L.competitionStateScheduled }
            end
            local meta = {
                Date.formatRome(row.start),
                Widget.display(self:zoneName(row.zone, row.kind)),
                L.competitionPlayers:format(players),
            }
            if row.matches then
                table.insert(meta, 3, scoringText(row))
            end
            control:set({
                file = addon.Art.competitionPicture(row.kind),
                title = Widget.display(title),
                meta = table.concat(meta, " · "),
                extra = addon.ScaglieUI.prizeLine(row.prizes),
                chips = { state, { "grey", L.competitionKinds[row.kind] } },
            })
        end
    end
    self.noRows:say(
        #entries == 0 and (self.showPending and L.competitionPendingEmpty or L.competitionEmpty) or nil,
        not self.showPending and L.competitionEmptyHint or nil
    )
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

function View:refreshForm()
    local record = self.editing and self.service:get(self.editing)
    local at = self.core.platform:serverTime()
    -- The kind is fixed once published; from the start only the description
    -- and the prize stay editable.
    local fixed = record ~= nil
    local locked = fixed and at ~= nil and at >= record.event.start
    local battleground = self.kind == Model.battleground
    Theme.setText(self.formMain.title, fixed and L.competitionEdit or L.competitionNew)
    Theme.setTrail(self.formBack, fixed and Widget.display(record.event.title) or L.competitionNew)
    self.publishControl:SetText(fixed and L.competitionSaveEdit or L.competitionPublish)
    if fixed and not self.message then
        self.message = locked and "competitionEditLocked" or "competitionEditing"
    end
    Theme.selectChoice(self.kindControl, self.kind)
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
    -- Lay the fields out top-down, skipping what this state hides.
    local width = self:size()
    local pointsWidth = math.max(220, math.min(330, math.floor(width * 0.36)))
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
    local function pin(control, x, top)
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", x, top)
    end
    if show(self.kindControl, not fixed) then
        self.kindCaption:Show()
        pin(self.kindCaption, 0, y)
        pin(self.kindControl, 0, y - 18)
        y = y - 18 - Theme.layoutChoices(self.kindControl, inner) - 14
    else
        self.kindCaption:Hide()
    end
    local zoned = not locked
    self.zoneCaption:SetShown(zoned)
    show(self.battlegroundControl, zoned and battleground)
    show(self.zoneChoice, zoned and not battleground)
    show(self.currentZone, zoned and not battleground)
    if zoned then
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
    if show(self.formFields.title, not locked) then
        place(self.formFields.title, 0, y, inner)
        y = y - 62
    end
    self.startCaption:SetShown(not locked)
    show(self.start.frame, not locked)
    if not locked then
        pin(self.startCaption, 0, y)
        pin(self.start.frame, 0, y - 18)
        place(self.formFields.duration, 240, y, math.max(60, math.min(110, inner - 240)))
        y = y - 62
    end
    show(self.formFields.duration, not locked)
    local series = battleground and not locked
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
    self.teamCaption:SetShown(not locked)
    show(self.teamControl, not locked)
    self.hiddenCaption:SetShown(not locked)
    show(self.hiddenControl, not locked)
    self.hiddenHint:SetShown(not locked and self.hidden == true)
    if not locked then
        pin(self.teamCaption, 0, y)
        pin(self.teamControl, 0, y - 18)
        Theme.layoutChoices(self.teamControl, inner)
        y = y - 62
        pin(self.hiddenCaption, 0, y)
        pin(self.hiddenControl, 0, y - 18)
        Theme.layoutChoices(self.hiddenControl, inner)
        y = y - 62
        if self.hidden then
            -- Hidden standings are revealed at the seal.
            pin(self.hiddenHint, 0, y + 10)
            y = y - 12
        end
    end
    -- Scaglie prizes are fixed at the start.
    local prized = not locked
    self.prizesCaption:SetShown(prized)
    self.prizeInputs:SetShown(prized)
    if prized then
        pin(self.prizesCaption, 0, y)
        pin(self.prizeInputs, 0, y - 18)
        y = y - 32 - self.prizeInputs:arrange(inner)
    end
    place(self.formFields.prize, 0, y, inner)
    y = y - 62
    place(self.formFields.description, 0, y, inner)
    y = y - 62
    show(self.formFields.minimum, not locked)
    show(self.formFields.maximum, not locked)
    if not locked then
        local half = math.floor((inner - 10) / 2)
        place(self.formFields.minimum, 0, y, math.min(half, 120))
        place(self.formFields.maximum, math.min(half, 120) + 10, y, math.min(half, 120))
        y = y - 62
    end
    content:SetSize(inner, -y)
    -- Points.
    local rules = self.rules.drafts[self.kind]
    for id, row in ipairs(self.battlegroundRows) do
        row:SetShown(battleground and not locked)
        local _, points = self.rules:find(Model.battleground, id)
        Theme.setOutline(row.switch.edges, points and colors.success or colors.wellEdge)
        row.switch.fill:SetColorTexture(unpack(points and Theme.chipStyles.green[1] or colors.well))
        row.switch.knob:ClearAllPoints()
        row.switch.knob:SetPoint(points and "RIGHT" or "LEFT", points and -3 or 3, 0)
        row.switch.knob:SetColorTexture(unpack(points and colors.successText or colors.placeholder))
        row.name:SetTextColor(unpack(points and colors.text or colors.muted))
        if points then
            Theme.setText(row.points, tostring(points))
        end
    end
    local loot = not battleground and not locked
    self.formRuleText:SetShown(loot)
    self.lootChooser:SetShown(loot)
    self.formRuleText:SetText(L.lootRuleCount:format(#rules, Model.maximumRules))
    self.creatureDropsControl:SetShown(self.kind == 2 and not locked)
    self.creatureDropsControl:SetText(self.creatureDrops and L.competitionDropsOn or L.competitionDropsOff)
end

--- Lays out the card's action pairs from the bottom of the card.
-- One row per group of actions; `packed` fills every row with two, so a low
-- window keeps some room for the facts.
function View:layoutActions(width, packed)
    local rows = {}
    for _, pair in ipairs(self.detailActions) do
        local last = rows[#rows]
        local visible = packed and last and #last == 1 and table.remove(rows) or {}
        for _, control in ipairs(pair) do
            if control:IsShown() then
                visible[#visible + 1] = control
            end
        end
        if #visible > 0 then
            rows[#rows + 1] = visible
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
        end
        y = y + 38
    end
    return y
end

function View:refreshDetail(record, at)
    local row, me = record.event, self.core.character
    local joined = record.players[me]
    local active = not record.cancelled and not record.seal
    self.hero:show(addon.Art.competitionPicture(row.kind))
    Theme.setText(self.heroTitle, Widget.display(row.title))
    Theme.setTrail(self.detailBack, L.competitions)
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
    Theme.setChip(
        self.cardChips[2],
        "grey",
        row.teams > 0 and L.competitionTeams:format(row.teams) or L.competitionSolo
    )
    Theme.setChip(self.cardChips[3], "grey", L.competitionKinds[row.kind])
    for index = 1, 3 do
        self.cardChips[index]:Show()
    end
    -- Hidden scores stay concealed until the seal reveals the standings.
    local concealed = row.hidden and not record.seal and not record.cancelled
    self.cardChips[4]:SetShown(concealed == true)
    if concealed then
        Theme.setChip(self.cardChips[4], "grey", L.competitionHidden)
    end
    local width, height = self:size()
    local cardWidth = math.max(240, math.min(320, math.floor(width * 0.38)))
    local inner = cardWidth - 2 * sizes.panelPadding - 20
    self.cardInfo:SetWidth(inner)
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
    -- A low window has a lower band; the title and the chips keep clear of
    -- the timer.
    local low = height < 420
    local heroRoom = width - 32 - (live and 110 or 0)
    self.heroTitle:SetPoint("TOPLEFT", 16, low and -8 or -14)
    self.heroTitle:SetWidth(heroRoom)
    self.timerCaption:SetPoint("TOPRIGHT", -16, low and -10 or -18)
    for index = 4, 2, -1 do
        -- The state always shows; the other chips leave when they do not fit.
        local total = 0
        for _, chip in ipairs(self.cardChips) do
            total = total + (chip:IsShown() and chip:GetWidth() + 6 or 0)
        end
        if total - 6 > heroRoom then
            self.cardChips[index]:Hide()
        end
    end
    PageParts.flowChips(self.cardChips, 16, low and -36 or -48, heroRoom)
    self.hero:SetHeight(low and 64 or 84)
    -- Facts.
    local rules = {}
    for index, rule in ipairs(row.rules) do
        if index > 4 then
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
            fact.value:SetWidth(inner)
            Theme.setText(fact.key, value[1]:upper())
            Theme.setText(fact.value, value[2])
            local lines = math.max(value[3], math.ceil((fact.value:GetStringHeight() or 0) / 18))
            y = y - 16 - 18 * math.max(1, lines) - 8
        end
    end
    -- Notes that matter to the member, one short line each.
    local lines = {}
    local departed = record.departed and record.departed[me]
    if joined then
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
    local lateLeaver = departed and departed.at >= row.start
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
    self.leave:SetText(self.confirmLeave == self.key and L.competitionLeaveConfirm or L.competitionLeave)
    self.edit:SetShown(self.service:canEdit(record) == true)
    self.cancel:SetShown(active and self.service:canRecord(record, true) and at <= Model.limit(row))
    self.manual:SetShown(active and self.service:canRecord(record, true))
    local ended = active and at >= Model.finish(row) and self:sealable(record, at)
    self.seal:SetShown(ended)
    local waiting = ended and not Model.settled(record, at)
    self.seal:SetEnabled(not waiting)
    Theme.styleButton(self.seal, "primary")
    self.seal:SetText(
        waiting and L.competitionReconciling or row.matches and L.competitionTerminate or L.competitionSeal
    )
    self.card:SetWidth(cardWidth)
    local actions = self:layoutActions(cardWidth - 2 * sizes.panelPadding, low)
    local scroll = self.cardScroll
    scroll:SetPoint("BOTTOMRIGHT", 0, actions + 4)
    self.cardInfo:SetHeight(math.max(1, infoHeight))
    local room = scroll:GetHeight() or 0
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
    local board = visible and Model.board(record) or {}
    local winners = final and Model.winners(record, record.seal.winner)
    local players = 0
    for _ in pairs(record.players) do
        players = players + 1
    end
    self.standings.count:SetText(L.competitionPlayers:format(players))
    local width, height = self:size()
    local size = math.max(
        1,
        math.min(
            #self.standingRows,
            math.floor((height - 30 - (height < 420 and 64 or 84) - sizes.gap - 22 - 34 - 24 - 36) / 44)
        )
    )
    local me = self.core.character
    local leader = board[1] and math.max(0, board[1].total) or 0
    -- The bar takes what is left of the standings once names have room.
    local cardWidth = math.max(240, math.min(320, math.floor(width * 0.38)))
    local barWidth = math.min(180, width - cardWidth - sizes.gap - 2 * sizes.panelPadding - 42 - 140 - 90)
    barWidth = barWidth >= 60 and barWidth or 0
    for index, control in ipairs(self.standingRows) do
        local row = index <= size and board[index] or nil
        control:SetShown(row ~= nil)
        if row then
            local first = row.rank == 1
            control.badge:SetColorTexture(unpack(first and colors.gold or colors.well))
            Theme.showOutline(control.badgeEdges, not first)
            control.rank:SetTextColor(unpack(first and Theme.hex("#1A140A") or colors.goldTitle))
            Theme.setText(control.rank, tostring(row.rank))
            local team = record.event.teams > 0
            local name = team and L.competitionTeam:format(row.key) or self:member(row.key)
            Theme.setText(control.name, name)
            local member = not team and self.core.roster.members[row.key]
            control.name:SetTextColor(
                unpack(
                    member and addon.TournamentView and addon.TournamentView.classColor(member.classID)
                        or colors.text
                )
            )
            control.highlight:SetShown(
                row.key == me or (team and record.players[me] and record.players[me].team == row.key) or false
            )
            local meta = {}
            local player = not team and record.players[row.key]
            if player and player.team > 0 then
                meta[#meta + 1] = L.competitionTeam:format(player.team)
            end
            if player and record.event.matches then
                meta[#meta + 1] = matchesText(record, row.key)
            end
            if winners and winners[row.key] then
                meta[#meta + 1] = L.competitionWinnerShort
            end
            Theme.setText(control.meta, table.concat(meta, " · "))
            control.bar:SetShown(barWidth > 0)
            if barWidth > 0 then
                control.bar:SetWidth(barWidth)
                local share = leader > 0 and math.max(0, row.total) / leader or 0
                control.barFill:SetWidth(math.max(1, math.floor((barWidth - 2) * share)))
            end
            control.name:ClearAllPoints()
            control.name:SetPoint(#meta > 0 and "TOPLEFT" or "LEFT", 42, #meta > 0 and -7 or 0)
            control.name:SetPoint("RIGHT", barWidth > 0 and control.bar or control.points, "LEFT", -8, 0)
            Theme.setText(control.points, L.competitionPointsValue:format(row.total))
        end
    end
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
    self.toggleAudit:SetShown(visible)
    self.toggleAudit:SetText(self.audit and L.competitionResults or L.competitionAudit)
    local final = record.seal
        and self.core.guild.competitionResults
        and self.core.guild.competitionResults[Model.key(record.event)]
    local lines = {}
    if visible then
        if self.audit then
            for index = record.head, 1, -1 do
                local entry = record.ledger[index]
                if entry then
                    lines[#lines + 1] = entry
                end
            end
        else
            local winnerKeys = final and Model.winners(record, record.seal.winner)
            for _, row in ipairs(Model.board(record)) do
                local name = record.event.teams > 0 and L.competitionTeam:format(row.key)
                    or self:member(row.key)
                lines[#lines + 1] = L.competitionResultRow:format(
                    row.rank,
                    name,
                    row.total,
                    winnerKeys and winnerKeys[row.key] and L.competitionWinner or ""
                )
            end
        end
    end
    local heading = not visible and self:concealedText(record)
        or (record.seal and (final and L.competitionFinalized or L.competitionWaiting) or L.competitionLive)
    if visible and #lines == 0 then
        heading = heading .. "\n" .. L.competitionNoScores
    elseif final and record.seal.reason ~= "" then
        heading = heading .. "\n" .. Widget.display(record.seal.reason)
    end
    self.resultHeading:SetText(heading)
    local offset = self:paginate(lines, #self.resultRows, self.resultPages)
    for index, control in ipairs(self.resultRows) do
        local row = lines[offset + index]
        if row and self.audit then
            row = L.competitionAuditRow:format(
                self:member(row.target),
                row.delta,
                L.competitionSources[row.source],
                Widget.display(row.reason)
            )
        end
        control:SetText(row or "")
    end
end

function View:refresh()
    local at = self.core.platform:serverTime()
    local ready = at ~= nil and self.service:ready()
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
        and self.screen ~= "history"
        and self.screen ~= "historyReprice"
    then
        self.screen = "board"
    end
    for _, name in ipairs({
        "board",
        "form",
        "lootRules",
        "detail",
        "score",
        "results",
        "unfinished",
        "final",
        "history",
        "historyReprice",
    }) do
        self[name]:SetShown(ready and self.screen == name or false)
    end
    if ready then
        self.service:touch()
        if self.screen == "board" then
            self:refreshBoard(at)
        elseif self.screen == "history" then
            self:refreshHistory()
        elseif self.screen == "historyReprice" then
            self:refreshHistoryReprice()
        elseif self.screen == "form" then
            self:refreshForm()
        elseif self.screen == "lootRules" then
            self:refreshLootRules()
        elseif self.screen == "detail" then
            self:refreshDetail(record, at)
        elseif self.screen == "unfinished" then
            self:refreshUnfinished(record)
        elseif self.screen == "results" then
            self:refreshResults(record)
        elseif self.screen == "score" then
            self.observed.frame:SetShown(not self.useNow)
            self.observedNow:SetShown(self.useNow)
            self.resetObserved:SetShown(not self.useNow)
            self.scoreMode:SetText(self.correction and L.competitionCorrection or L.competitionRecord)
            self.scoreChoice:SetShown(not self.correction)
            local matches = not self.correction and record.event.matches
            self.scoreMatch:SetShown(matches and matches > 1 or false)
            if matches then
                self.scoreMatch:SetText(L.competitionMatch:format(self.matchPick, matches))
            end
            Picker.caption(
                self.scoreChoice,
                self.scoreRule and Widget.display(self.rules:name(record.event.kind, self.scoreRule))
                    or L.competitionChooseRule
            )
            self.scoreZone:SetText(Widget.display(self:zoneName(record.event.zone, record.event.kind)))
            local duel = record.event.kind == 4 and not self.correction
            self.opponent:SetShown(duel)
            self.opponent.viperiumCaption:SetShown(duel)
            self.scoreHelp:SetText(
                duel and "" or (self.correction and L.competitionCorrectionHelp or L.competitionScoreHelp)
            )
        end
    end
    self.status:SetText(ready and (L[self.message] or "") or L.unavailable)
end
