local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Reader, Catalog, Picker =
    addon.SignalModel, addon.SignalReader, addon.NameCatalog, addon.NamePicker
local View = {}
View.__index = View
addon.GroupsView = View

local colors = Theme.colors
local dim = { 0.63, 0.65, 0.64, 1 }
local dimBackground = { 0.125, 0.143, 0.134, 1 }

local function label(parent, left, top, color, font)
    local text = Theme.label(parent, font or "GameFontHighlight", color)
    text:SetPoint("TOPLEFT", left, top)
    return text
end

local function edit(parent, left, top, width, count)
    local field = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    field:SetSize(width, 22)
    field:SetPoint("TOPLEFT", left, top)
    field:SetMaxLetters(count)
    field:SetAutoFocus(false)
    return field
end

local function button(parent, text, width, left, top, action)
    local control = Widgets.button(parent, text, width, action)
    control:SetPoint("TOPLEFT", left, top)
    return control
end

local function roleNames(mask)
    local result = {}
    for _, role in ipairs(Model.roles) do
        if Model.hasRole(mask, role.bit) then
            result[#result + 1] = L.calendarRoles[role.name]
        end
    end
    return table.concat(result, ", ")
end

local function schedule(value, at)
    local Date = addon.CalendarDate
    if value:match("^%d%d:%d%d$") then
        value = Date.formatRome(at):sub(1, 10) .. " " .. value
    end
    local start = Date.parseRome(value, at)
    return start and start > at and start <= at + 7 * 86400 and start or nil
end

function View.new(core, frame, heading)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -12)
    pane:SetPoint("BOTTOMRIGHT", -20, 15)
    local fields = {
        core = core,
        service = core.groups,
        pane = pane,
        frame = frame,
        screen = "board",
        page = 1,
        rows = {},
    }
    local self = setmetatable(fields, View)
    self.status = label(pane, 0, 0, colors.gold)
    self.status:ClearAllPoints()
    self.status:SetPoint("BOTTOMLEFT", 0, 0)
    self.status:SetPoint("BOTTOMRIGHT", 0, 0)
    self:buildBoard()
    self:buildForm()
    self:buildDetails()
    self.picker = Picker.new(pane)
    return self
end

function View:buildBoard()
    local pane = CreateFrame("Frame", nil, self.pane)
    pane:SetAllPoints()
    self.board = pane
    self.filter = Picker.dropdown(pane, L.signalAll, 205, 0, 0, function(_, menu)
        local function option(title, kind)
            menu:CreateRadio(title, function()
                return self.kind == kind
            end, function()
                self.kind, self.page = kind, 1
                self:refresh()
            end)
        end
        option(L.signalAll)
        for _, kind in ipairs(Model.kinds) do
            option(L.signalKinds[kind], kind)
        end
    end)
    local create = Widgets.button(pane, L.signalNew, 165, function()
        self:begin(self.kind or "questing")
    end)
    create:SetPoint("TOPRIGHT")
    self.empty = label(pane, 0, -43, colors.muted)
    for index = 1, 9 do
        local row = Theme.surface(pane, function(control)
            self:select(control.entry.key)
        end)
        Widgets.span(row, pane, 0, -34 - (index - 1) * 41, 0)
        row:SetHeight(38)
        row.title = label(row, 10, -5)
        row.title:SetPoint("TOPRIGHT", -9, -5)
        row.title:SetWordWrap(false)
        row.subtitle = label(row, 10, -21, colors.muted, "GameFontHighlightSmall")
        row.subtitle:SetPoint("TOPRIGHT", -9, -21)
        row.subtitle:SetWordWrap(false)
        row:SetScript("OnEnter", function(control)
            if control.tooltip and GameTooltip then
                GameTooltip:SetOwner(control, "ANCHOR_RIGHT")
                GameTooltip:SetText(control.tooltip, 1, 1, 1, 1, true)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function()
            if GameTooltip then
                GameTooltip:Hide()
            end
        end)
        self.rows[index] = row
    end
    self.back = Widgets.button(pane, L.membersPrevious, 90, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.back:SetPoint("BOTTOMLEFT", 0, 19)
    self.forward = Widgets.button(pane, L.membersNext, 90, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.forward:SetPoint("BOTTOMLEFT", 151, 19)
    self.pageText = Theme.label(pane, "GameFontHighlightSmall", colors.muted)
    self.pageText:SetPoint("BOTTOMLEFT", 103, 26)
end

function View:buildForm()
    local form = CreateFrame("Frame", nil, self.pane)
    form:SetAllPoints()
    self.form = form
    button(form, L.calendarBack, 90, 0, 0, function()
        self:open()
    end)
    self.formKind = Picker.dropdown(form, L.signalSelectKind, 235, 98, 0, function(_, menu)
        for _, kind in ipairs(Model.kinds) do
            menu:CreateRadio(L.signalKinds[kind], function()
                return self.input.kind == kind
            end, function()
                self:begin(kind)
            end)
        end
    end)
    self.formInfo = label(form, 0, -34, colors.muted)
    self.formInfo:SetPoint("TOPRIGHT", 0, -34)
    self.selectActivity = button(form, "", 280, 0, -67, function()
        self:pickActivity()
    end)
    self.selectHelp = button(form, L.signalChooseHelp, 280, 0, -67, function()
        self:pickQuests()
    end)
    self.minimumTitle = label(form, 0, -100, colors.gold)
    self.minimumTitle:SetText(L.signalMinimum)
    self.minimum = edit(form, 112, -98, 42, 3)
    self.minimum:SetNumeric(true)
    self.recommended = label(form, 168, -100, colors.gold)
    self.recommended:SetText(L.signalRecommended)
    self.low = edit(form, 296, -98, 42, 3)
    self.high = edit(form, 349, -98, 42, 3)
    self.low:SetNumeric(true)
    self.high:SetNumeric(true)
    self.pvpRange = label(form, 0, -103, colors.muted)
    self.zone = button(form, L.signalZoneOptional, 255, 0, -125, function()
        self:pickZone()
    end)
    self.clearZone = button(form, L.signalClearZone, 119, 264, -125, function()
        self.input.zone, self.input.zoneName = nil, nil
        self:refreshForm()
    end)
    self.xp = button(form, L.signalXp, 118, 0, -126, function()
        self.input.xp = not self.input.xp
        self:refreshForm()
    end)
    self.loot = button(form, L.signalLoot, 88, 125, -126, function()
        self.input.loot = not self.input.loot
        self:refreshForm()
    end)
    self.quest = button(form, L.signalChooseQuest, 230, 0, -156, function()
        self:pickQuests()
    end)
    self.clearQuests = button(form, L.signalClearQuests, 150, 238, -156, function()
        self.input.quests, self.input.questNames = {}, {}
        self:refreshForm()
    end)
    self.questSummary = label(form, 0, -185, colors.muted)
    self.questSummary:SetPoint("TOPRIGHT", 0, -185)
    self.questSummary:SetWordWrap(false)
    self.roles = Picker.dropdown(form, L.signalRoles, 250, 0, -207, function(_, menu)
        for _, role in ipairs(Model.roles) do
            menu:CreateCheckbox(L.calendarRoles[role.name], function()
                return Model.hasRole(self.input.roles, role.bit)
            end, function()
                self.input.roles = self.input.roles
                    + (Model.hasRole(self.input.roles, role.bit) and -role.bit or role.bit)
                self:refreshForm()
            end)
        end
    end)
    self.scheduleToggle = Widgets.button(form, L.signalSchedule, 162, function()
        self.input.planned = not self.input.planned
        self:refreshForm()
        if self.input.planned then
            self.clock:SetFocus()
        end
    end)
    self.scheduleToggle:SetPoint("BOTTOMLEFT", 0, 53)
    self.clockTitle = Theme.label(form, "GameFontHighlightSmall", colors.gold)
    self.clockTitle:SetPoint("BOTTOMLEFT", 177, 80)
    self.clockTitle:SetText(L.signalScheduleField)
    self.clock = edit(form, 0, 0, 190, 16)
    self.clock:ClearAllPoints()
    self.clock:SetPoint("BOTTOMLEFT", 177, 53)
    local publish = Widgets.button(form, L.signalPublish, 170, function()
        self:publish()
    end)
    publish:SetPoint("BOTTOMLEFT", 0, 19)
end

function View:buildDetails()
    local pane = CreateFrame("Frame", nil, self.pane)
    pane:SetAllPoints()
    self.details = pane
    button(pane, L.calendarBack, 90, 0, 0, function()
        self:open()
    end)
    self.detailTitle = label(pane, 0, -40, colors.gold, "GameFontNormalLarge")
    self.detailTitle:SetPoint("TOPRIGHT", 0, -40)
    local scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -75)
    scroll:SetPoint("BOTTOMRIGHT", -24, 53)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.scroll, self.detailContent = scroll, content
    self.detailBody = label(content, 0, 0)
    self.detailBody:SetPoint("TOPRIGHT")
    self.detailBody:SetWordWrap(true)
    self.contact = Widgets.button(pane, "", 260, function()
        local util = self.core.platform.api.ChatFrameUtil
        if util and self.target then
            self.core.platform:read(util.SendTell, self.target)
        end
    end)
    self.contact:SetPoint("BOTTOMLEFT", 0, 20)
    self.withdraw = Widgets.button(pane, L.signalWithdraw, 182, function()
        local status = self.service:withdraw(self.key)
        if status == "signalWithdrawn" then
            self:open()
        end
        self.message = status
        self:refresh()
    end)
    self.withdraw:SetPoint("BOTTOMLEFT", 0, 20)
end

function View:open(kind)
    if kind then
        self.kind = kind
    end
    self.screen, self.page, self.key, self.message = "board", 1, nil, nil
    self.service:touch()
    self:refresh()
end

function View:select(key)
    self.screen, self.key, self.message = "details", key, nil
    self.scroll:SetVerticalScroll(0)
    self:refresh()
end

function View:begin(kind)
    self.screen, self.message, self.input =
        "form", nil, { kind = kind, quests = {}, questNames = {}, roles = 0 }
    for _, field in ipairs({ self.clock, self.minimum, self.low, self.high }) do
        field:SetText("")
    end
    self:refresh()
end

function View:pickActivity()
    local kind = self.input.kind
    local title = kind == "dungeon" and L.signalChooseDungeon or L.signalChoosePvp
    self.picker:open(title, function(query)
        local rows, issue
        if kind == "pvp" then
            rows = Reader.pvpActivities()
        else
            rows, issue = Catalog.dungeons(self.core.platform)
        end
        return rows and Catalog.results(rows, query), issue
    end, function(choice)
        self.input.activity, self.input.activityName = choice.id, choice.name
        if kind == "dungeon" then
            local row = Reader.activity(self.core.platform, choice.id)
            self.input.dungeon = row
            self.minimum:SetText(row and row.minimum and tostring(row.minimum) or "")
            self.low:SetText(row and row.low and tostring(row.low) or "")
            self.high:SetText(row and row.high and tostring(row.high) or "")
        end
        self.message = nil
        self:refresh()
    end)
end

function View:pickQuests()
    local input = self.input
    self.picker:open(input.kind == "help" and L.signalChooseHelp or L.signalChooseQuest, function(query)
        local rows, issue = Catalog.quests(self.core.platform)
        local matches = {}
        for _, row in ipairs(rows or {}) do
            if input.kind == "help" or not input.questNames[row.id] then
                matches[#matches + 1] = row
            end
        end
        return rows and Catalog.results(matches, query), issue
    end, function(choice)
        if input.kind == "help" then
            input.quests, input.questNames = { choice.id }, { [choice.id] = choice.name }
        elseif #input.quests < Model.maxSelected then
            input.quests[#input.quests + 1], input.questNames[choice.id] = choice.id, choice.name
        else
            self.message = "signalQuestLimit"
        end
        self:refresh()
    end, nil, L.groupNoActiveQuests)
end

function View:pickZone()
    self.picker:open(L.signalZoneOptional, function(query)
        local platform = self.core.platform
        local map = platform.api.C_Map
        local current = map and platform:read(map.GetBestMapForUnit, "player")
        local rows, issue = Catalog.zones(platform, current)
        return rows and Catalog.results(rows, query), issue
    end, function(choice)
        self.input.zone, self.input.zoneName = choice.id, choice.name
        self:refresh()
    end)
end

function View:publish()
    local input, at = self.input, self.core.platform:serverTime()
    if input.planned then
        input.start = at and schedule(addon.trim(self.clock:GetText()), at)
        if not input.start then
            self.message = "signalScheduleInvalid"
            self:refresh()
            return
        end
    else
        input.start = nil
    end
    input.minimum, input.low, input.high =
        tonumber(self.minimum:GetText()), tonumber(self.low:GetText()), tonumber(self.high:GetText())
    local result, key = self.service:publish(input)
    if key then
        self:select(key)
    end
    self.message = result
    self:refresh()
end

function View:warning(entry)
    local reason, row = entry.reason, entry.row
    if not reason then
        return
    end
    local message = L[reason]
    if reason == "signalPvpMismatch" then
        local alts = self.service:altNames(row)
        if #alts > 0 then
            message = message .. "\n" .. L.signalAltMatches:format(Widgets.display(table.concat(alts, ", ")))
        end
    end
    return message
end

function View:refreshBoard(at)
    local entries = self.service:list(self.kind, at)
    local visible = math.min(
        #self.rows,
        math.max(4, math.floor(((self.pane:GetHeight() or self.frame:GetHeight() - 110) - 82) / 41))
    )
    local pages = math.max(1, math.ceil(#entries / visible))
    self.page = math.min(self.page, pages)
    Picker.caption(self.filter, self.kind and L.signalKinds[self.kind] or L.signalAll)
    self.empty:SetText(#entries == 0 and L.signalEmpty or "")
    self.back:SetShown(pages > 1)
    self.forward:SetShown(pages > 1)
    self.back:SetEnabled(self.page > 1)
    self.forward:SetEnabled(self.page < pages)
    self.pageText:SetText(pages > 1 and L.membersPage:format(self.page, pages) or "")
    for index, control in ipairs(self.rows) do
        local entry = index <= visible and entries[(self.page - 1) * visible + index]
        control.entry = entry
        control:SetShown(entry and true or false)
        if entry then
            local row = entry.row
            local title = self.service:label(row)
            if row.kind == "questing" then
                title = L.signalListRow:format(L.signalKinds.questing, title)
            end
            local author = entry.own and L.signalOwn or self.core.roster.members[row.owner].target or L.none
            local timing = self.service:timing(row, at)
            if row.copy then
                author = L.signalListRow:format(author, L.signalCopy)
            end
            local reason = entry.reason
            local incompatible = reason == "signalXpMismatch"
                or reason == "signalPvpMismatch"
                or reason == "signalLevelLow"
                or reason == "signalUnknownLevel"
            Theme.setText(control.title, Widgets.display(title))
            Theme.setText(control.subtitle, Widgets.display(L.signalListRow:format(timing, author)))
            control.title:SetTextColor(unpack(incompatible and dim or colors.text))
            control.subtitle:SetTextColor(
                unpack(incompatible and dim or row.start > at and colors.gold or colors.muted)
            )
            control.fill:SetColorTexture(unpack(incompatible and dimBackground or colors.surface))
            control.tooltip = self:warning(entry)
        end
    end
end

function View:refreshForm()
    local input, kind = self.input, self.input.kind
    local dungeon, help, pvp = kind == "dungeon", kind == "help", kind == "pvp"
    local questing, world = kind == "questing", pvp and input.activity == Model.pvp.world
    local activity = input.dungeon
    Picker.caption(self.formKind, L.signalKinds[kind])
    self.formInfo:SetText(
        L[questing and "signalQuestingInfo" or help and "signalHelpInfo" or dungeon and "signalDungeonInfo" or "signalPvpInfo"]
    )
    self.selectActivity:SetShown(dungeon or pvp)
    self.selectActivity:SetText(
        input.activityName or (dungeon and L.signalChooseDungeon or L.signalChoosePvp)
    )
    self.selectHelp:SetShown(help)
    self.selectHelp:SetText(Widgets.display(input.questNames[input.quests[1]] or L.signalChooseHelp))
    self.minimumTitle:SetShown(help or activity ~= nil)
    self.minimum:SetShown(help or activity ~= nil)
    self.minimum:SetEnabled(not activity or not activity.minimum)
    self.recommended:SetShown(activity ~= nil)
    self.low:SetShown(activity ~= nil)
    self.high:SetShown(activity ~= nil)
    self.low:SetEnabled(not activity or not activity.low)
    self.high:SetEnabled(not activity or not activity.high)
    self.pvpRange:SetShown(pvp and input.activity ~= nil)
    local low, high
    if pvp and input.activity and not world then
        low, high = Model.bracket(input.activity, self.service:level())
    end
    local range = world and L.signalPvpWorld
        or low and L.signalBracketDetail:format(low, high)
        or L.signalBracketInvalid
    if low and input.activity == Model.pvp.battleground and self.service:level() >= 51 then
        range = L.signalListRow:format(range, L.signalExtraAlterac)
    end
    self.pvpRange:SetText(range)
    self.zone:SetShown(world)
    self.zone:SetText(Widgets.display(input.zoneName or L.signalZoneOptional))
    self.clearZone:SetShown(world and input.zone ~= nil)
    self.xp:SetShown(dungeon)
    self.loot:SetShown(dungeon)
    self.xp.fill:SetColorTexture(unpack(input.xp and colors.selected or colors.surface))
    self.loot.fill:SetColorTexture(unpack(input.loot and colors.selected or colors.surface))
    self.roles:SetShown(dungeon)
    Picker.caption(self.roles, input.roles > 0 and roleNames(input.roles) or L.signalRoles)
    self.quest:SetShown(dungeon)
    self.clearQuests:SetShown(dungeon and #input.quests > 0)
    local names = {}
    for _, id in ipairs(input.quests) do
        names[#names + 1] = input.questNames[id]
    end
    self.questSummary:SetText(
        #names > 0 and Widgets.display(L.signalQuestChoices:format(table.concat(names, ", "))) or ""
    )
    self.questSummary:SetShown(dungeon and #names > 0)
    self.scheduleToggle:SetShown(not questing)
    self.scheduleToggle.fill:SetColorTexture(unpack(input.planned and colors.selected or colors.surface))
    self.clockTitle:SetShown(input.planned == true)
    self.clock:SetShown(input.planned == true)
end

function View:refreshDetails(row, at)
    local member = self.core.roster.members[row.owner]
    local own = row.owner == self.core.character
    local context = row.kind == "questing" and self.service:questContext(at) or { quests = {} }
    local reason = not own and Model.relevance(row, self.service:level(), context) or nil
    local lines = { L.signalAuthor:format(member.target or L.none), self.service:timing(row, at) }
    if row.copy then
        lines[#lines + 1] = L.signalCopyDetail
    end
    if row.kind == "questing" then
        lines[#lines + 1] = L.signalActiveQuests:format(#row.quests)
    elseif row.kind == "help" then
        lines[#lines + 1] = L.signalHelpLevel:format(row.minimum)
    elseif row.kind == "pvp" then
        lines[#lines + 1] = row.activity == Model.pvp.world and L.signalPvpWorld
            or L.signalBracketDetail:format(row.low, row.high)
        if row.activity == Model.pvp.battleground and row.level >= 51 then
            lines[#lines + 1] = L.signalExtraAlterac
        end
    else
        lines[#lines + 1] = L.signalDungeonRange:format(row.minimum, row.low, row.high)
        if row.xp or row.loot then
            lines[#lines + 1] = row.xp and row.loot and L.signalListRow:format(L.signalXp, L.signalLoot)
                or row.xp and L.signalXp
                or L.signalLoot
        end
        if row.roles > 0 then
            lines[#lines + 1] = L.signalRolesDetail:format(roleNames(row.roles))
        end
        for index, id in ipairs(row.quests) do
            lines[#lines + 1] = "• " .. (Catalog.questName(self.core.platform, id) or row.questNames[index])
        end
    end
    local warning = self:warning({ row = row, reason = reason })
    for i, line in ipairs(lines) do
        lines[i] = Widgets.display(line)
    end
    local text = table.concat(lines, "\n")
    if warning then
        text = text .. "\n\n" .. warning
    end
    Theme.setText(self.detailTitle, Widgets.display(self.service:label(row)))
    self.detailContent:SetWidth(math.max(1, self.scroll:GetWidth() or self.frame:GetWidth() - 244))
    Theme.setText(self.detailBody, text)
    self.detailContent:SetHeight(math.max(1, self.detailBody:GetStringHeight() + 10))
    self.target = member.target
    self.withdraw:SetShown(own)
    local util = self.core.platform.api.ChatFrameUtil
    local canChat = not own and util and type(util.SendTell) == "function" and self.target ~= nil
    self.contact:SetShown(canChat == true)
    self.contact:SetEnabled(reason ~= "signalPvpMismatch" and reason ~= "signalLevelLow")
    if canChat then
        self.contact:SetText(L.signalWhisper:format(Widgets.display(self.target)))
    end
end

function View:refresh()
    local at = self.core.platform:serverTime()
    local ready = at and self.service:ready()
    local record
    if ready and self.screen == "details" then
        record = self.service:get(self.key)
        if not record then
            self.screen, self.key = "board", nil
        end
    end
    self.board:SetShown(ready and self.screen == "board" or false)
    self.form:SetShown(ready and self.screen == "form" or false)
    self.details:SetShown(ready and self.screen == "details" or false)
    if not ready then
        self.picker:close()
    elseif self.screen == "form" then
        self:refreshForm()
    elseif self.screen == "details" then
        self:refreshDetails(record, at)
    else
        self:refreshBoard(at)
    end
    Theme.setText(self.status, not ready and L.signalUnavailable or (self.message and L[self.message] or ""))
end
