local _, addon = ...
-- Gare: the closed races with who took part, and the change of the points of
-- a rule after the closing.
local L, Widget, Words, Model = addon.L, addon.Widgets, addon.CalendarWords, addon.CompetitionModel
local Theme, PageParts = addon.Theme, addon.PageParts
local colors, sizes = Theme.colors, Theme.sizes
local View = addon.CompetitionView
local ui = View.ui
local panel, field, enrolled = ui.panel, ui.field, ui.enrolled

local historyRowHeight = PageParts.rowHeight + 8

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
    self.historyPages = self:pagesAtFoot(list.body)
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

    local saved = self.service:repricePoints(draft.key, selected.rule, draft.newPoints, draft.revision)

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

--- The buttons of a closed race from the right edge; the list has its own.
function View:placeHistoryActions(entry)
    self.historyRefresh:SetShown(entry == nil)
    self.historyRepriceAction:SetShown(
        entry ~= nil
            and self.service.prices:canAdjust()
            and self.service:pointRepriceOptions(entry.key) ~= nil
    )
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
end

--- One closed race with who took part, the winners first.
function View:drawHistoryRace(entry)
    self.historyNotice:say(nil)
    local title = entry.title and Widget.display(entry.title) or L.competitionHistoricTitle
    self.historyHero:show(addon.Art.competitionPicture(entry.competitionKind))
    Theme.setText(self.historyHero.title, title)
    self.historyHeading:SetText(
        L.competitionClosedOn:format(Words.shortMoment(entry.result.at, self.core.platform:serverTime()))
    )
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
    local width = self:size()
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
                color = member and Theme.classColor(member.classID) or nil,
                member = member or {},
                meta = table.concat(meta, " · "),
                points = row.won and L.competitionWinnerShort or "",
                own = participant.guid == self.core.character,
            }, width - 2)
            control.badge:Hide()
        end
    end
end

-- How many took part in a closed race, and the names of who won it.
function View:raceOutcome(result)
    local count, winners = 0, {}
    for guid, participant in pairs(result.participants) do
        count = count + 1
        if participant.won then
            winners[#winners + 1] = self:member(guid)
        end
    end
    table.sort(winners)
    return count, winners
end

--- The closed races, under the points of the player in the guild.
function View:drawHistoryList()
    local archive = self.service:archives()
    self.historyNotice:say(#archive == 0 and L.competitionHistoryEmpty or nil, L.competitionHistoryHint)
    local points = self.service:pointHistoryAvailable() and self.service:pointTotal(self.core.character)
        or nil
    if points ~= nil then
        self.historyHeading:SetText(L.competitionGuildPoints:format(addon.grouped(points)))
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
            local count, winners = self:raceOutcome(row.result)
            control:set({
                file = addon.Art.competitionPicture(row.competitionKind),
                title = row.title and Widget.display(row.title) or L.competitionHistoricTitle,
                meta = Words.shortMoment(row.result.at, self.core.platform:serverTime())
                    .. " · "
                    .. enrolled(count),
                extra = #winners > 0 and L.competitionWonBy:format(table.concat(winners, ", ")) or "",
                chips = L.competitionKinds[row.competitionKind] and {
                    { "grey", L.competitionKinds[row.competitionKind] },
                } or nil,
            })
        end
    end
end

function View:refreshHistory()
    local entry = self.historyEntry
    if entry and (self.core.guild.competitionResults or {})[entry.key] ~= entry.result then
        -- Deleted for the whole guild while it was open.
        self.historyEntry, entry = nil, nil
    end
    self:placeHistoryActions(entry)
    self.historyPanel:SetPoint("TOPLEFT", 0, -34 - 64 - sizes.gap)
    for _, control in ipairs(entry and self.historyList or self.historyDetails) do
        control:Hide()
    end
    if entry then
        self:drawHistoryRace(entry)
    else
        self:drawHistoryList()
    end
end
