local _, addon = ...
local L, Widget, Date, Model = addon.L, addon.Widgets, addon.CalendarDate, addon.CompetitionModel
local Catalog, Picker = addon.NameCatalog, addon.NamePicker
local Theme, colors = addon.Theme, addon.Theme.colors
local View = {}
View.__index = View
addon.CompetitionView = View

local function button(parent, title, width, x, y, action)
    local control = Widget.button(parent, title, width, action)
    control:SetPoint("TOPLEFT", x, y)
    return control
end

local function label(parent, x, y)
    local output = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    output:SetPoint("TOPLEFT", x, y)
    output:SetPoint("TOPRIGHT", -3, y)
    output:SetJustifyH("LEFT")
    output:SetJustifyV("TOP")
    return output
end

local function field(parent, text, x, y, width, limit)
    local caption = label(parent, x, y)
    caption:SetText(text)
    local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    input:SetPoint("TOPLEFT", x + 4, y - 19)
    if width then
        input:SetSize(width - 6, 22)
    else
        input:SetHeight(22)
        input:SetPoint("TOPRIGHT", -4, y - 19)
    end
    input:SetAutoFocus(false)
    input:SetMaxLetters(limit)
    input:SetScript("OnEnterPressed", input.ClearFocus)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    input.viperiumCaption = caption
    return input
end

local function panel(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    return frame
end

function View.new(core, parent, heading)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    pane:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -21, 11)
    local self = setmetatable({
        core = core,
        service = core.competitions,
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
    self:buildFinal()
    self:buildHistory()
    self:buildHistoryReprice()
    self.status = label(pane, 0, -314)
    return self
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
    button(parent, L.calendarBack, 86, 0, 0, function()
        self:show(screen)
    end)
end

function View:pages(parent, y)
    local previous = button(parent, L.membersPrevious, 94, 0, y, function()
        self.page = self.page - 1
        self:refresh()
    end)
    local more = button(parent, L.membersNext, 94, 197, y, function()
        self.page = self.page + 1
        self:refresh()
    end)
    return { prev = previous, next = more, count = label(parent, 115, y - 5) }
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

function View:buildBoard()
    local frame = panel(self.pane)
    self.board = frame
    self.new = Theme.primaryButton(frame, L.competitionNew, 126, function()
        self:openForm()
    end)
    self.new:SetHeight(28)
    self.new:SetPoint("TOPRIGHT", -4, 0)
    button(frame, L.competitionHistory, 114, 0, 0, function()
        self.historyEntry = nil
        self.service:touchArchive()
        self:show("history")
    end)
    self.boardFilter = button(frame, L.competitionPending, 137, 121, 0, function()
        self.showPending = not self.showPending
        self:show("board")
    end)
    self.boardRows, self.noRows, self.boardPages = {}, label(frame, 0, -40), self:pages(frame, -276)
    for i = 1, 8 do
        self.boardRows[i] = Theme.button(frame, "", 432, 24, function()
            local row = self.rows[i]
            if row then
                self:open(row.key)
            end
        end)
        self.boardRows[i].fill:SetColorTexture(unpack(i % 2 == 0 and colors.content or colors.surface))
        Widget.span(self.boardRows[i], frame, 0, -35 - (i - 1) * 28, 4)
    end
end

function View:buildForm()
    local frame = panel(self.pane)
    self.form = frame
    self:back(frame, "board")
    self.kindControl = button(frame, "", 130, 94, 0, function()
        self.kind = self.kind % #Model.kinds + 1
        self.lootPick, self.lootOnlySelected = nil, false
        self.lootSearch:SetText("")
        self:refresh()
    end)
    self.teamControl = button(frame, "", 92, 231, 0, function()
        self.teamCount = ({ [0] = 2, [2] = 3, [3] = 4, [4] = 0 })[self.teamCount]
        self:refresh()
    end)
    self.hiddenControl = button(frame, "", 107, 329, 0, function()
        self.hidden = not self.hidden
        self:refresh()
    end)
    self.formFields = {
        title = field(frame, L.calendarTitle, 0, -34, nil, 60),
        description = field(frame, L.competitionRules, 0, -79, nil, 200),
        prize = field(frame, L.competitionPrize, 0, -124, 218, 80),
        duration = field(frame, L.competitionDuration, 0, -169, 219, 4),
        minimum = field(frame, L.calendarMinimum, 0, -214, 104, 3),
        maximum = field(frame, L.calendarMaximum, 113, -214, 104, 3),
    }
    label(frame, 227, -124):SetText(L.calendarStartForm)
    self.start = self.dates:field(frame, 227, -143, true)
    label(frame, 227, -169):SetText(L.competitionZone)
    self.zoneChoice = button(frame, L.pickerZone, 210, 227, -188, function()
        local zones, issue = Catalog.zones(self.core.platform, self.service:zone())
        self.picker:open(L.pickerZone, function(query)
            return zones and Catalog.results(zones, query), issue
        end, function(row)
            self.formZone = row.id
            self:refresh()
        end)
    end)
    self.formRuleText = label(frame, 226, -214)
    self.lootChooser = button(frame, L.lootRules, 212, 226, -232, function()
        self.lootZone = self.formZone
        self.lootZoneName = Catalog.zoneName(self.core.platform, self.lootZone)
        self.lootDirty = true
        self:show("lootRules")
    end)
    button(frame, L.competitionCurrentZone, 149, 0, -271, function()
        local zone = self.service:zone()
        if zone then
            self.formZone = zone
            self:refresh()
        end
    end)
    self.creatureDropsControl = button(frame, "", 116, 154, -271, function()
        self.creatureDrops = not self.creatureDrops
        self:refresh()
    end)
    local publish = Theme.primaryButton(frame, L.competitionPublish, 161, function()
        self:publish()
    end)
    publish:SetHeight(28)
    publish:SetPoint("TOPRIGHT", -4, -269)
end

function View:openForm(template)
    self.kind, self.teamCount, self.hidden =
        template and template.kind or 1,
        template and template.teams or 0,
        template and template.hidden or false
    self.creatureDrops = template and template.creatureDrops == true or false
    local at = self.core.platform:serverTime()
    if not at then
        return
    end
    self.start:set(addon.DatePicker.upcoming(at))
    self.rules:reset(self.kind, template and template.rules)
    self.formZone = template and template.zone or self.service:zone()
    self.lootPick, self.lootOnlySelected = nil, false
    self.lootSearch:SetText("")
    local values = {
        title = template and template.title or "",
        description = template and template.description or "",
        prize = template and template.prize or "",
        duration = template and template.duration or 60,
        minimum = template and template.minimum or 0,
        maximum = template and template.maximum or 0,
    }
    for name, control in pairs(self.formFields) do
        control:SetText(tostring(values[name]))
    end
    self:show("form")
end

local function values(fields)
    local result = {}
    for key, control in pairs(fields) do
        result[key] = addon.trim(control:GetText() or "")
    end
    return result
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
    local status, key = self.service:create({
        title = f.title,
        description = f.description,
        prize = f.prize,
        start = start,
        duration = tonumber(f.duration),
        zone = self.formZone,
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
            self.rules.names[row.id] = row.name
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
    self:back(frame, "board")
    button(frame, L.competitionResults, 111, 94, 0, function()
        self.audit = false
        self:show("results")
    end)
    self.duplicate = button(frame, L.competitionDuplicate, 103, 212, 0, function()
        self:openForm(self.service:get(self.key).event)
    end)
    self.cancel = button(frame, L.competitionCancel, 116, 321, 0, function()
        self:show("detail", self.service:cancel(self.service:get(self.key)))
    end)
    self.detailText = label(frame, 0, -40)
    self.joinTeam = button(frame, "", 110, 0, -246, function()
        local event = self.service:get(self.key).event
        self.team = self.team % event.teams + 1
        self:refresh()
    end)
    self.join = button(frame, L.competitionJoin, 116, 118, -246, function()
        local record = self.service:get(self.key)
        self:show("detail", self.service:join(record, record.event.teams > 0 and self.team or 0))
    end)
    self.manual = button(frame, L.competitionRecord, 176, 244, -246, function()
        self:openScore()
    end)
    self.seal = button(frame, L.competitionSeal, 175, 244, -274, function()
        self.finalFields.winner:SetText("")
        self.finalFields.reason:SetText("")
        self:show("final")
    end)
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
    self.correction, self.useNow = false, true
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
                opponent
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
    button(frame, L.calendarBack, 86, 0, 0, function()
        if self.historyEntry then
            self.historyEntry = nil
            self:show("history")
        else
            self:show("board")
        end
    end)
    button(frame, L.competitionRefreshHistory, 175, 100, 0, function()
        self.service:touchArchive()
    end)
    self.historyRepriceAction = button(
        frame, L.competitionReprice, 140, 282, 0,
        function()
            self:openHistoryReprice()
        end
    )
    self.historyRepriceAction:Hide()
    self.historyHeading, self.historyList, self.historyDetails = label(frame, 0, -37), {}, {}
    self.historyPages = self:pages(frame, -278)
    for i = 1, 7 do
        self.historyList[i] = button(frame, "", 430, 0, -64 - (i - 1) * 27, function()
            self.historyEntry = self.historyRows[i]
            self:show("history")
        end)
        Widget.span(self.historyList[i], frame, 0, -64 - (i - 1) * 27, 4)
        self.historyDetails[i] = label(frame, 0, -72 - (i - 1) * 27)
    end
end

function View:buildHistoryReprice()
    local frame = panel(self.pane)
    self.historyReprice = frame

    self.repriceCancel = button(
        frame, L.competitionRepriceCancel, 100, 0, 0,
        function()
            self.repriceDraft = nil
            self:show("history")
        end
    )

    self.repriceRule = button(frame, "", 310, 0, -42, function()
        local draft = self.repriceDraft

        if not draft or draft.newPoints then
            return
        end

        draft.index = draft.index % #draft.options + 1
        self.repriceInput:SetText(
            tostring(draft.options[draft.index].points)
        )
        self:refresh()
    end)

    self.repriceInput = field(
        frame, L.competitionRepriceValue, 0, -92, 130, 4
    )
    self.repriceInput:SetNumeric(true)

    self.repriceSummary = label(frame, 0, -155)

    self.repriceReview = button(
        frame, L.competitionRepriceReview, 150, 0, -205,
        function()
            self:reviewHistoryReprice()
        end
    )

    self.repriceConfirm = button(
        frame, L.competitionRepriceConfirm, 160, 0, -205,
        function()
            self:saveHistoryReprice()
        end
    )
end

function View:openHistoryReprice()
    local entry = self.historyEntry

    if not entry then
        return
    end

    local options, revision =
        self.service:pointRepriceOptions(entry.key)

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

    if not draft or not entry
        or entry.key ~= draft.key
        or draft.actor ~= self.core.character
    then
        return nil
    end

    local selected = draft.options[draft.index]
    local options, revision =
        self.service:pointRepriceOptions(draft.key)

    if not options or revision ~= draft.revision then
        return nil
    end

    for _, option in ipairs(options) do
        if option.rule == selected.rule
            and option.points == selected.points
        then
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

    if not addon.isInteger(points, 1, Model.maximumRulePoints)
        or points == selected.points
    then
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

    local saved = self.service:repricePoints(
        draft.key,
        selected.rule,
        draft.newPoints,
        draft.revision + 1
    )

    self.repriceDraft = nil
    self:show("history",
        saved and "competitionSaved" or "competitionRepriceStale")
end

function View:refreshHistoryReprice()
    local draft, selected = self:currentHistoryReprice()

    if not draft then
        self.repriceDraft = nil
        self:show("history", "competitionRepriceStale")
        return
    end

    local confirming = draft.newPoints ~= nil

    self.repriceRule:SetText(
        L.competitionRepriceRule:format(
            selected.rule, selected.points
        )
    )

    self.repriceRule:SetShown(not confirming)
    self.repriceRule:SetEnabled(#draft.options > 1)
    self.repriceInput:SetShown(not confirming)
    self.repriceInput.viperiumCaption:SetShown(not confirming)
    self.repriceReview:SetShown(not confirming)
    self.repriceConfirm:SetShown(confirming)

    self.repriceSummary:SetText(confirming
        and L.competitionRepriceSummary:format(
            selected.rule, selected.points, draft.newPoints
        )
        or "")
end

function View:refreshHistory()
    local entry = self.historyEntry
    self.historyRepriceAction:SetShown(
        entry ~= nil
        and self.service:pointRepriceOptions(entry.key) ~= nil
    )
    if entry then
        local title = entry.title and Widget.display(entry.title) or L.competitionHistoricTitle
        self.historyHeading:SetText(L.competitionHistoryTitle:format(title, Date.formatRome(entry.result.at)))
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
        local offset = self:paginate(participants, #self.historyDetails, self.historyPages)
        for index, control in ipairs(self.historyDetails) do
            local participant = participants[offset + index]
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
        local heading = #archive == 0
            and L.competitionHistoryEmpty or L.competitionHistory
        local points = self.service:pointHistoryAvailable()
            and self.service:pointTotal(self.core.character)
            or nil
        if points ~= nil then
            heading = heading .. " · " .. L.competitionGuildPoints:format(points)
        else
            heading = heading .. " · " .. L.competitionPointsUnavailable
        end
        self.historyHeading:SetText(heading)
        local offset = self:paginate(archive, #self.historyList, self.historyPages)
        self.historyRows = {}
        for index, control in ipairs(self.historyList) do
            local row = archive[offset + index]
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

function View:refreshBoard(at)
    self.new:SetShown(self.service:canCreate(true) == true)
    local entries, pending = {}, {}
    for _, entry in
        ipairs(self.service:list(math.max(0, at - Model.retention - 86400), at + Model.horizon + 1))
    do
        local record = entry.record
        if not record.cancelled and not record.seal then
            if at < Model.finish(record.event) then
                entries[#entries + 1] = entry
            elseif record.event.owner == self.core.character and next(record.players) then
                pending[#pending + 1] = entry
            end
        end
    end
    self.boardFilter:SetShown(self.showPending or #pending > 0)
    self.boardFilter:SetText(self.showPending and L.competitionActive or L.competitionPending)
    entries = self.showPending and pending or entries
    local offset = self:paginate(entries, #self.boardRows, self.boardPages)
    self.rows = {}
    for i, control in ipairs(self.boardRows) do
        local entry = entries[offset + i]
        self.rows[i] = entry
        control:SetShown(entry ~= nil)
        if entry then
            local row = entry.record.event
            control:SetText(L.competitionRow:format(Date.formatRome(row.start), Widget.display(row.title)))
        end
    end
    self.noRows:SetText(
        #entries == 0 and (self.showPending and L.competitionPendingEmpty or L.competitionEmpty) or ""
    )
end

function View:refreshForm()
    self.kindControl:SetText(L.competitionKinds[self.kind])
    self.teamControl:SetText(
        self.teamCount == 0 and L.competitionSolo or L.competitionTeams:format(self.teamCount)
    )
    self.hiddenControl:SetText(self.hidden and L.competitionHidden or L.competitionPublic)
    self.creatureDropsControl:SetShown(self.kind == 2)
    self.creatureDropsControl:SetText(self.creatureDrops and L.competitionDropsOn or L.competitionDropsOff)
    local rules = self.rules.drafts[self.kind]
    self.zoneChoice:SetText(
        self.formZone
                and Widget.display(Catalog.zoneName(self.core.platform, self.formZone) or L.pickerUnknownZone)
            or L.pickerZone
    )
    self.formRuleText:SetText(L.lootRuleCount:format(#rules, Model.maximumRules))
end

function View:refreshDetail(record, at)
    local row, me = record.event, self.core.character
    local joined = record.players[me]
    local lines = {
        Widget.display(row.title) .. " · " .. L.competitionKinds[row.kind],
        L.calendarEventWhen:format(Date.formatRome(row.start), row.duration),
        L.competitionOwner:format(self:member(row.owner)),
    }
    local zone = Catalog.zoneName(self.core.platform, row.zone) or L.pickerUnknownZone
    lines[#lines + 1] = L.groupZone:format(Widget.display(zone))
    local rules = {}
    for index, rule in ipairs(row.rules) do
        rules[#rules + 1] =
            L.lootItemScore:format(Widget.display(self.rules:name(row.kind, rule.id, index)), rule.points)
    end
    lines[#lines + 1] = L.competitionWeights:format(table.concat(rules, ", "))
    lines[#lines + 1] = row.kind == 3 and L.competitionHuntEvidence
        or row.kind <= 2 and L.competitionLootEvidence
        or L.competitionManualEvidence
    if row.creatureDrops then
        lines[#lines + 1] = L.competitionDropsEnabled
    end
    if row.minimum > 0 or row.maximum > 0 then
        lines[#lines + 1] = L.calendarLevelRange:format(
            row.minimum > 0 and row.minimum or L.none,
            row.maximum > 0 and row.maximum or L.none
        )
    end
    if joined then
        lines[#lines + 1] = joined.team > 0 and L.competitionTeam:format(joined.team) or L.competitionJoined
    end
    if row.kind == 4 and joined and self.service:canSeeScores(record) and not record.seal then
        local opponent = Model.nextOpponent(record, me)
        if opponent then
            lines[#lines + 1] = L.competitionPairing:format(self:member(opponent))
        end
    end
    if record.cancelled then
        lines[#lines + 1] = L.competitionCancelled
    elseif record.seal then
        lines[#lines + 1] = L.competitionFinalized
    end
    if row.prize ~= "" then
        lines[#lines + 1] = L.competitionPrizeLine:format(Widget.display(row.prize))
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
    self.detailText:SetText(table.concat(lines, "\n"))
    local active = not record.cancelled and not record.seal
    local canJoin = active and at < Model.finish(row) and (not joined or (row.teams > 0 and at < row.start))
    self.joinTeam:SetShown(canJoin and row.teams > 0)
    self.joinTeam:SetText(L.competitionTeam:format(self.team))
    self.join:SetShown(canJoin)
    self.join:SetEnabled(Model.eligible(row, self.core.roster.members[me]) == true)
    self.duplicate:SetShown(self.service:canCreate(true) == true)
    self.cancel:SetShown(active and self.service:canRecord(record, true) and at <= Model.finish(row))
    self.manual:SetShown(active and self.service:canRecord(record, true))
    local ended = active and row.owner == me and at >= Model.finish(row)
    self.seal:SetShown(ended)
    local waiting = ended and at < Model.finish(row) + Model.reconciliation
    self.seal:SetEnabled(not waiting)
    self.seal:SetText(waiting and L.competitionReconciling or L.competitionSeal)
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
    local heading = not visible and L.competitionScoresHidden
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
        elseif self.screen == "results" then
            self:refreshResults(record)
        elseif self.screen == "score" then
            self.observed.frame:SetShown(not self.useNow)
            self.observedNow:SetShown(self.useNow)
            self.resetObserved:SetShown(not self.useNow)
            self.scoreMode:SetText(self.correction and L.competitionCorrection or L.competitionRecord)
            self.scoreChoice:SetShown(not self.correction)
            Picker.caption(
                self.scoreChoice,
                self.scoreRule and Widget.display(self.rules:name(record.event.kind, self.scoreRule))
                    or L.competitionChooseRule
            )
            local zone = Catalog.zoneName(self.core.platform, record.event.zone)
            self.scoreZone:SetText(zone and Widget.display(zone) or L.pickerUnknownZone)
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
