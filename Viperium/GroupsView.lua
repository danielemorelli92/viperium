local _, addon = ...
local L, Widgets, Date = addon.L, addon.Widgets, addon.CalendarDate
local Model, Catalog, Picker = addon.GroupModel, addon.NameCatalog, addon.NamePicker
local View = {}
View.__index = View
addon.GroupsView = View

local function button(parent, label, width, x, y, action)
    local control = Widgets.button(parent, label, width, action)
    control:SetPoint("TOPLEFT", x, y)
    return control
end

local function panel(parent)
    local child = CreateFrame("Frame", nil, parent)
    child:SetAllPoints()
    return child
end

local function label(parent, x, y)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", x, y)
    text:SetPoint("TOPRIGHT", -4, y)
    text:SetJustifyH("LEFT")
    return text
end

local function field(parent, text, x, y, width, maximum)
    label(parent, x, y):SetText(text)
    local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    input:SetPoint("TOPLEFT", x + 4, y - 19)
    if width then
        input:SetSize(width - 6, 22)
    else
        input:SetHeight(22)
        input:SetPoint("TOPRIGHT", -4, y - 19)
    end
    input:SetMaxLetters(maximum)
    input:SetAutoFocus(false)
    input:SetScript("OnEnterPressed", input.ClearFocus)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    return input
end

local function previousAndNext(parent, view, y)
    local previous = button(parent, L.membersPrevious, 90, 0, y, function()
        view.page = view.page - 1
        view:refresh()
    end)
    local nextPage = button(parent, L.membersNext, 91, 190, y, function()
        view.page = view.page + 1
        view:refresh()
    end)
    return previous, nextPage, label(parent, 105, y - 5)
end

local function durationText(seconds)
    if seconds < 3600 then
        return L.groupMinutes:format(seconds / 60)
    elseif seconds < 86400 then
        return L.groupHours:format(seconds / 3600)
    end
    return L.recipeDays:format(seconds / 86400)
end

local function memberName(core, guid)
    local member = core.roster.members[guid]
    return Widgets.display(member and member.target or L.none)
end

function View.new(core, parent, heading)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -9)
    pane:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -22, 11)
    local self = setmetatable({
        core = core,
        service = core.groups,
        pane = pane,
        screen = "board",
        tab = "all",
        page = 1,
    }, View)
    self.picker = Picker.new(pane)
    self:buildBoard()
    self:buildForm()
    self:buildDetail()
    self:buildCandidates()
    self:buildQuests()
    self.feedback = label(pane, 0, -314)
    return self
end

function View:open(screen, message)
    self.picker:close()
    self.screen, self.message, self.page, self.selected = screen, message, 1, nil
    self:refresh()
end

function View:select(key)
    self.key = key
    self.role = self.service:role() or "D"
    self:open("detail")
end

function View:buildBoard()
    self.board = panel(self.pane)
    self.tabs = {}
    for i, tab in ipairs({ "all", "group", "help" }) do
        self.tabs[tab] = button(self.board, L.groupTabs[tab], 91, (i - 1) * 96, 0, function()
            self.tab = tab
            self:open("board")
        end)
    end
    button(self.board, L.groupNew, 143, 292, 0, function()
        self:openForm()
    end)
    self.search = field(self.board, L.groupSearch, 0, -30, 240, 100)
    self.search:SetScript("OnTextChanged", function()
        self.page = 1
        self:refresh()
    end)
    self.category = Picker.dropdown(self.board, L.groupAllActivities, 180, 251, -49, function(_, menu)
        menu:CreateButton(L.groupAllActivities, function()
            self.categoryFilter, self.page = nil, 1
            self:refresh()
        end)
        for _, kind in ipairs(Model.kindOrder) do
            menu:CreateRadio(L.groupKinds[kind], function(value)
                return self.categoryFilter == value
            end, function(value)
                self.categoryFilter, self.page = value, 1
                self:refresh()
            end, kind)
        end
    end)
    self.boardRows = {}
    for i = 1, 7 do
        self.boardRows[i] = button(self.board, "", 436, 0, -80 - (i - 1) * 27, function()
            local row = self.visible[i]
            if row then
                self:select(row.key)
            end
        end)
        Widgets.span(self.boardRows[i], self.board, 0, -80 - (i - 1) * 27, 4)
    end
    self.boardPrev, self.boardNext, self.boardPage = previousAndNext(self.board, self, -278)
    button(self.board, L.groupQuestShare, 144, 292, -278, function()
        self.shareQuests = { unpack(self.service.questShare.ids or {}) }
        self:open("quests")
    end)
    self.boardEmpty = label(self.board, 0, -82)
end

function View:questCaption(ids)
    if #ids == 0 then
        return L.pickerQuest
    elseif #ids == 1 then
        return Widgets.display(Catalog.questName(self.core.platform, ids[1]) or L.pickerUnknownQuest)
    end
    return L.groupQuestsSelected:format(#ids)
end

function View:questDropdown(pane, state, x, y, width)
    return Picker.dropdown(pane, L.pickerQuest, width, x, y, function(_, menu)
        local available, issue = Catalog.quests(self.core.platform)
        local quests = Catalog.results(available or {}, "")
        local ids = self[state]
        if #quests == 0 then
            menu:CreateTitle(issue or L.groupNoActiveQuests)
        end
        if #ids > 0 then
            menu:CreateButton(L.groupClearQuests, function()
                self[state] = {}
                self:refresh()
            end)
        end
        local function selected(id)
            for _, current in ipairs(ids) do
                if current == id then
                    return true
                end
            end
            return false
        end
        local function toggle(id)
            for i, current in ipairs(ids) do
                if current == id then
                    table.remove(ids, i)
                    self:refresh()
                    return
                end
            end
            if #ids < 3 then
                ids[#ids + 1] = id
                table.sort(ids)
            end
            self:refresh()
        end
        for _, quest in ipairs(quests) do
            local name = quest.name .. (quest.detail and " · " .. quest.detail or "")
            menu:CreateCheckbox(Widgets.display(name), selected, toggle, quest.id)
        end
    end)
end

function View:chooseActivity()
    local kind = Model.kindOrder[self.kindIndex]
    local rows, issue = Catalog.activities(self.core.platform, kind)
    self.picker:open(L.groupChooseActivity, function(query)
        return rows and Catalog.results(rows, query), issue
    end, function(selected)
        self.activity = selected.name
        self:refresh()
    end, nil, L.groupNoActivities)
end

function View:generatedTitle()
    local kind = Model.kindOrder[self.kindIndex]
    if self.activity then
        return self.activity
    end
    local quest = self.wantedQuestIDs[1] and Catalog.questName(self.core.platform, self.wantedQuestIDs[1])
    if quest and #quest <= 70 and (kind == "quest" or kind == "help") then
        return quest
    end
    local zone = self.zone > 0 and Catalog.zoneName(self.core.platform, self.zone)
    if kind == "help" and zone and #zone <= 70 then
        return zone
    end
    return self.editing and self.editing.title or L.groupKinds[kind]
end

function View:buildQuests()
    local pane = panel(self.pane)
    self.quests = pane
    button(pane, L.calendarBack, 89, 0, 0, function()
        self:open("board")
    end)
    label(pane, 0, -38):SetText(L.groupQuestShareHelp)
    self.questSelection = self:questDropdown(pane, "shareQuests", 0, -79, 300)
    button(pane, L.groupQuestShareStart, 152, 0, -126, function()
        self:open("quests", self.service.questShare:selectIDs(self.shareQuests))
    end)
    self.questStop = button(pane, L.groupQuestShareStop, 152, 161, -126, function()
        self:open("quests", self.service.questShare:stop())
    end)
    self.questRows = label(pane, 0, -164)
    self.questPrev, self.questNext, self.questPage = previousAndNext(pane, self, -278)
end

function View:refreshQuests(at)
    local share = self.service.questShare
    local rows, size = share:matches(at), 6
    local pages = math.max(1, math.ceil(#rows / size))
    self.page = math.max(1, math.min(self.page, pages))
    local lines, first = {}, 1 + (self.page - 1) * size
    local quests, platform = self.core.platform.api.C_QuestLog, self.core.platform
    for index = first, math.min(first + size - 1, #rows) do
        local row = rows[index]
        local title = quests and platform:read(quests.GetTitleForQuestID, row.quest)
        title = addon.Profile.validText(title, 160) and title or L.pickerUnknownQuest
        lines[#lines + 1] =
            L.groupQuestShareRow:format(Widgets.display(title), Widgets.display(row.member.target))
    end
    self.questRows:SetText(#lines > 0 and table.concat(lines, "\n") or L.groupQuestShareEmpty)
    self.questStop:SetShown(share.ids ~= nil)
    Picker.caption(self.questSelection, self:questCaption(self.shareQuests))
    self.questPrev:SetEnabled(self.page > 1)
    self.questNext:SetEnabled(self.page < pages)
    self.questPage:SetText(L.membersPage:format(self.page, pages))
end

function View:buildForm()
    local pane = panel(self.pane)
    self.form = pane
    button(pane, L.calendarBack, 89, 0, 0, function()
        self:open(self.editing and "detail" or "board")
    end)
    self.kind = Picker.dropdown(pane, L.groupActivity, 137, 98, 0, function(_, menu)
        for index, kind in ipairs(Model.kindOrder) do
            menu:CreateRadio(L.groupKinds[kind], function(value)
                return self.kindIndex == value
            end, function(value)
                self.kindIndex, self.durationIndex, self.activity, self.zone = value, 1, nil, 0
                self.wantedQuestIDs = {}
                self.fields.capacity:SetText(
                    tostring(Model.capacity(Model.kindOrder[value]) == 40 and 10 or 5)
                )
                self:refresh()
            end, index)
        end
    end)
    self.duration = button(pane, "", 193, 244, 0, function()
        local durations = self:durations()
        self.durationIndex = self.durationIndex % #durations + 1
        self:refresh()
    end)
    self.fields = {
        description = field(pane, L.calendarDescription, 0, -84, nil, 210),
        start = field(pane, L.groupStartForm, 225, -132, 213, 22),
        minimum = field(pane, L.calendarMinimum, 0, -181, 100, 3),
        maximum = field(pane, L.calendarMaximum, 112, -181, 100, 3),
        capacity = field(pane, L.groupCapacityForm, 225, -181, 100, 2),
    }
    self.titlePreview = label(pane, 0, -37)
    self.activityChoice = button(pane, L.groupChooseActivity, 205, 0, -55, function()
        self:chooseActivity()
    end)
    self.formQuests = self:questDropdown(pane, "wantedQuestIDs", 0, -151, 213)
    self.formRoles = {}
    for i, role in ipairs(addon.CalendarEvent.roles) do
        self.formRoles[role] = button(pane, "", 99, (i - 1) * 106, -227, function()
            self.wanted[role] = not self.wanted[role]
            self:refresh()
        end)
    end
    self.approval = button(pane, "", 121, 316, -227, function()
        self.auto = not self.auto
        self:refresh()
    end)
    self.helpZone = button(pane, L.pickerZone, 141, 0, -269, function()
        local zones, issue = Catalog.zones(self.core.platform, self.service:zone())
        self.picker:open(L.pickerZone, function(query)
            return zones and Catalog.results(zones, query), issue
        end, function(selected)
            self.zone = selected.id
            self:refresh()
        end)
    end)
    self.shareZone = button(pane, "", 135, 148, -269, function()
        self.zone = self.zone > 0 and 0 or self.service:zone()
        self:refresh()
    end)
    button(pane, L.groupSave, 143, 294, -269, function()
        self:save()
    end)
end

function View:openForm(row)
    self.editing = row
    self.kindIndex, self.durationIndex = 1, 1
    if row then
        for i, kind in ipairs(Model.kindOrder) do
            if row.kind == kind then
                self.kindIndex = i
            end
        end
    elseif self.tab == "help" then
        self.kindIndex = 6
    end
    self.auto, self.zone = row and row.auto or false, row and row.zone or 0
    self.activity, self.wantedQuestIDs = nil, { unpack(row and row.quests or {}) }
    self.wanted = {}
    for _, role in ipairs(addon.CalendarEvent.roles) do
        self.wanted[role] = not row or row.roles:find(role, 1, true) ~= nil
    end
    local values = row
        or { title = "", description = "", capacity = 5, minimum = 0, maximum = 0, quests = {} }
    for fieldName, control in pairs(self.fields) do
        local value = values[fieldName]
        if fieldName == "start" then
            value = value and Date.formatRome(value) or ""
        end
        control:SetText(tostring(value))
    end
    self:open("form")
end

function View:durations()
    return Model.kindOrder[self.kindIndex] == "help" and Model.helpDurations or Model.durations
end

function View:save()
    local values = {}
    for name, control in pairs(self.fields) do
        values[name] = addon.trim(control:GetText() or "")
    end
    local start = values.start ~= "" and Date.parseRome(values.start, self.editing and self.editing.start)
        or nil
    if values.start ~= "" and not start then
        self:open("form", "calendarInvalidDate")
        return
    end
    local roles = {}
    for _, role in ipairs(addon.CalendarEvent.roles) do
        if self.wanted[role] then
            roles[#roles + 1] = role
        end
    end
    local kind = Model.kindOrder[self.kindIndex]
    local status, key = self.service:save({
        title = self:generatedTitle(),
        description = values.description,
        start = start,
        quests = self.wantedQuestIDs,
        minimum = tonumber(values.minimum == "" and "0" or values.minimum),
        maximum = tonumber(values.maximum == "" and "0" or values.maximum),
        capacity = tonumber(values.capacity),
        auto = self.auto,
        zone = kind == "help" and self.zone or 0,
        kind = kind,
        roles = table.concat(roles),
        duration = self:durations()[self.durationIndex],
    }, self.editing)
    if key then
        self:select(key)
        self.message = status
        self:refresh()
    else
        self:open("form", status)
    end
end

function View:buildDetail()
    local pane = panel(self.pane)
    self.detail = pane
    self.detailText = label(pane, 0, -38)
    button(pane, L.calendarBack, 82, 0, 0, function()
        self:open("board")
    end)
    self.edit = button(pane, L.calendarEdit, 91, 87, 0, function()
        local record = self.service:get(self.key)
        if record then
            self:openForm(record.current)
        end
    end)
    self.candidatesButton = button(pane, L.groupCandidates, 121, 184, 0, function()
        self:open("candidates")
    end)
    self.cancel = button(pane, L.groupCancel, 121, 311, 0, function()
        local status = self.service:close(self.service:get(self.key), false)
        self:open("detail", status)
    end)
    self.roleButton = button(pane, "", 134, 0, -239, function()
        self.role = ({ T = "H", H = "D", D = "T" })[self.role]
        self:refresh()
    end)
    self.apply = button(pane, L.groupApply, 128, 142, -239, function()
        self.message = self.service:apply(self.service:get(self.key), self.role, false)
        self:refresh()
    end)
    self.withdraw = button(pane, L.groupWithdraw, 147, 277, -239, function()
        self.message = self.service:apply(self.service:get(self.key), self.role, true)
        self:refresh()
    end)
    self.complete = button(pane, L.groupComplete, 145, 289, -239, function()
        self:open("detail", self.service:close(self.service:get(self.key), true))
    end)
end

function View:buildCandidates()
    local pane = panel(self.pane)
    self.candidates = pane
    button(pane, L.calendarBack, 84, 0, 0, function()
        self:open("detail")
    end)
    self.candidateButtons = {}
    for i = 1, 7 do
        self.candidateButtons[i] = button(pane, "", 436, 0, -33 - (i - 1) * 27, function()
            self.selected = self.visible[i]
            self:refresh()
        end)
    end
    self.candidatePrev, self.candidateNext, self.candidatePage = previousAndNext(pane, self, -230)
    self.approve = button(pane, L.groupApprove, 119, 0, -273, function()
        self.message = self.service:decide(self.service:get(self.key), self.selected, true)
        self:refresh()
    end)
    self.decline = button(pane, L.groupDecline, 119, 126, -273, function()
        self.message = self.service:decide(self.service:get(self.key), self.selected, false)
        self:refresh()
    end)
    self.invite = button(pane, L.calendarInvite, 119, 251, -273, function()
        self.message = self.service:invite(self.service:get(self.key), self.selected)
        self:refresh()
    end)
end

function View:paginate(rows, buttons, previous, nextPage, pageLabel)
    local pages = math.max(1, math.ceil(#rows / #buttons))
    self.page = math.max(1, math.min(pages, self.page))
    self.visible = {}
    for index, control in ipairs(buttons) do
        local row = rows[(self.page - 1) * #buttons + index]
        self.visible[index] = row
        control:SetShown(row ~= nil)
    end
    previous:SetShown(pages > 1)
    nextPage:SetShown(pages > 1)
    previous:SetEnabled(self.page > 1)
    nextPage:SetEnabled(self.page < pages)
    pageLabel:SetText(pages > 1 and ("%d / %d"):format(self.page, pages) or "")
end

function View:refreshBoard(at)
    local rows, query = {}, Catalog.key(self.search:GetText())
    local listings = self.service:list(self.tab, at)
    for _, row in ipairs(listings) do
        local current = row.record.current
        if
            (not self.categoryFilter or current.kind == self.categoryFilter)
            and Catalog.key(current.title .. " " .. current.description):find(query, 1, true)
        then
            rows[#rows + 1] = row
        end
    end
    Picker.caption(
        self.category,
        self.categoryFilter and L.groupKinds[self.categoryFilter] or L.groupAllActivities
    )
    for tab, control in pairs(self.tabs) do
        control:SetEnabled(tab ~= self.tab)
    end
    self:paginate(rows, self.boardRows, self.boardPrev, self.boardNext, self.boardPage)
    for index, row in ipairs(self.visible) do
        local current = row.record.current
        self.boardRows[index]:SetText(
            L.groupBoardRow:format(
                Widgets.display(current.title),
                row.active and L.groupOpenPlaces:format(self.service:available(row.record))
                    or L.groupStates[Model.state(row.record, at)],
                row.active and row.score > 0 and L.groupSuggested or ""
            )
        )
    end
    self.boardEmpty:SetText(#rows == 0 and (#listings == 0 and L.groupEmpty or L.groupNoMatches) or "")
end

function View:refreshForm()
    local kind = Model.kindOrder[self.kindIndex]
    Picker.caption(self.kind, L.groupKinds[kind])
    self.titlePreview:SetText(Widgets.display(self:generatedTitle()))
    self.activityChoice:SetShown(kind == "dungeon" or kind == "pvp")
    self.activityChoice:SetText(self.activity and Widgets.display(self.activity) or L.groupChooseActivity)
    Picker.caption(self.formQuests, self:questCaption(self.wantedQuestIDs))
    self.kind:SetEnabled(self.editing == nil)
    local seconds = self.editing and self.editing.expires - self.editing.created
        or self:durations()[self.durationIndex]
    self.duration:SetText(L.groupExpiryForm:format(durationText(seconds)))
    self.duration:SetEnabled(self.editing == nil)
    self.approval:SetText(self.auto and L.groupAuto or L.groupManual)
    for role, control in pairs(self.formRoles) do
        control:SetText((self.wanted[role] and "✓ " or "") .. L.calendarRoles[role])
    end
    self.shareZone:SetShown(kind == "help")
    self.helpZone:SetShown(kind == "help")
    self.helpZone:SetText(
        self.zone > 0
                and Widgets.display(Catalog.zoneName(self.core.platform, self.zone) or L.pickerUnknownZone)
            or L.pickerZone
    )
    self.shareZone:SetText(self.zone > 0 and L.groupClearZone or L.competitionCurrentZone)
end

function View:refreshDetail(record, at)
    local row = record.current
    local active, owner = Model.active(record, at), row.owner == self.core.character
    local available = self.service:available(record)
    local status = Model.status(record, self.core.character, self.core.roster.members[self.core.character])
    local state = Model.state(record, at)
    local lines = {
        Widgets.display(row.title),
        memberName(self.core, row.owner) .. " · " .. L.groupStates[state],
        L.groupSchedule:format(Date.formatRome(row.start), Date.formatRome(row.expires)),
        L.groupPlaces:format(row.capacity, available, row.size > 0 and row.size or L.none),
        L.groupApplicationState:format(L.groupApplications[status or "none"]),
    }
    local wanted = {}
    for role in row.roles:gmatch(".") do
        wanted[#wanted + 1] = L.calendarRoles[role]
    end
    lines[#lines + 1] = L.groupWantedRoles:format(table.concat(wanted, ", "))
    if row.minimum > 0 or row.maximum > 0 then
        lines[#lines + 1] = L.calendarLevelRange:format(
            row.minimum > 0 and row.minimum or L.none,
            row.maximum > 0 and row.maximum or L.none
        )
    end
    if #row.quests > 0 then
        local names, api = {}, self.core.platform.api.C_QuestLog
        for _, id in ipairs(row.quests) do
            local name = api and self.core.platform:read(api.GetTitleForQuestID, id)
            names[#names + 1] = addon.Profile.validText(name, 90) and Widgets.display(name)
                or L.pickerUnknownQuest
        end
        lines[#lines + 1] = L.groupQuestList:format(table.concat(names, ", "))
    end
    if row.zone > 0 then
        local api = self.core.platform.api.C_Map
        local info = api and self.core.platform:read(api.GetMapInfo, row.zone)
        local name = type(info) == "table" and self.core.platform:plain(info.name)
        lines[#lines + 1] = L.groupZone:format(
            addon.Profile.validText(name, 90) and Widgets.display(name) or L.pickerUnknownZone
        )
    end
    if row.description ~= "" then
        lines[#lines + 1] = Widgets.display(row.description)
    end
    self.detailText:SetText(table.concat(lines, "\n"))
    self.edit:SetShown(active and owner)
    self.candidatesButton:SetShown(owner)
    self.cancel:SetShown(active and (owner or self.service:canModerate(self.core.character)))
    self.complete:SetShown(active and owner)
    self.roleButton:SetShown(active and not owner)
    self.roleButton:SetText(L.calendarRole:format(L.calendarRoles[self.role]))
    self.apply:SetShown(active and not owner)
    self.apply:SetEnabled(
        Model.eligible(row, self.core.roster.members[self.core.character], self.role) == true
    )
    self.withdraw:SetShown(active and not owner and status ~= nil and status ~= "W")
end

function View:refreshCandidates(record, at)
    local rows = {}
    for guid in pairs(record.applications) do
        if self.core.roster.members[guid] then
            rows[#rows + 1] = guid
        end
    end
    table.sort(rows, function(a, b)
        local first, second = record.applications[a], record.applications[b]
        return first.at < second.at or (first.at == second.at and a < b)
    end)
    self:paginate(rows, self.candidateButtons, self.candidatePrev, self.candidateNext, self.candidatePage)
    if #rows == 0 then
        self.candidatePage:SetText(L.groupNoCandidates)
    end
    for index, guid in ipairs(self.visible) do
        local control = self.candidateButtons[index]
        control:SetText(
            L.groupCandidateRow:format(
                memberName(self.core, guid),
                L.calendarRoles[record.applications[guid].role],
                L.groupApplications[Model.status(record, guid, self.core.roster.members[guid])]
            )
        )
        control:SetEnabled(self.selected ~= guid)
    end
    local active = Model.active(record, at)
    local status = self.selected
        and Model.status(record, self.selected, self.core.roster.members[self.selected])
    self.approve:SetEnabled(
        active and (status == "P" or status == "D") and self.service:available(record) > 0
    )
    self.decline:SetEnabled(active and (status == "P" or status == "A"))
    self.invite:SetEnabled(active and status == "A")
end

function View:refresh()
    local at = self.core.platform:serverTime()
    local ready = at ~= nil and self.service:ready()
    if self.character ~= self.core.character then
        self.character, self.screen, self.key = self.core.character, "board", nil
    end
    local record
    if ready and (self.screen == "detail" or self.screen == "candidates") then
        record = self.service:get(self.key)
        if not record then
            self.screen = "board"
        end
    end
    for _, screen in ipairs({ "board", "form", "detail", "candidates", "quests" }) do
        self[screen]:SetShown(ready and self.screen == screen or false)
    end
    if ready then
        self.service:touch()
        if self.screen == "board" then
            self:refreshBoard(at)
        elseif self.screen == "form" then
            self:refreshForm()
        elseif self.screen == "detail" then
            self:refreshDetail(record, at)
        elseif self.screen == "quests" then
            self:refreshQuests(at)
        else
            self:refreshCandidates(record, at)
        end
    end
    local message = self.message
    if ready and self.screen == "quests" and (not message or message == "groupQuestShareOn") then
        local share = self.service.questShare
        message = share.ids and at < share.expires and "groupQuestShareOn" or nil
    end
    self.feedback:SetText(ready and (L[message] or "") or L.unavailable)
end
