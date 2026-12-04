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

local tabWidths = { all = 51, questing = 66, help = 52, dungeon = 95, pvp = 47 }
local rowHeight, sectionHeight = 46, 26
local maxRows = 12

local function tabs(pane, left, all, select)
    local controls = {}
    local function add(kind, caption)
        local width = tabWidths[kind]
        local tab = Theme.button(pane, caption, width, 28, function()
            select(kind)
        end, true)
        tab:SetPoint("TOPLEFT", left, 0)
        tab.underline = Theme.rectangle(tab, colors.gold, "ARTWORK")
        tab.underline:SetHeight(2)
        tab.underline:SetPoint("BOTTOMLEFT", 5, 0)
        tab.underline:SetPoint("BOTTOMRIGHT", -5, 0)
        controls[kind], left = tab, left + width + 3
    end
    if all then
        add("all", L.signalAll)
    end
    for _, kind in ipairs(Model.kinds) do
        add(kind, L.signalKinds[kind])
    end
    return controls
end

local function selectTab(controls, selected)
    for kind, tab in pairs(controls) do
        local active = kind == selected
        tab.fill:SetColorTexture(unpack(active and colors.selected or colors.content))
        tab.label:SetTextColor(unpack(active and colors.gold or colors.muted))
        tab.underline:SetShown(active)
    end
end

local function rule(parent, point, offset)
    local line = Theme.rectangle(parent, colors.divider)
    line:SetPoint(point .. "LEFT", 0, offset)
    line:SetPoint(point .. "RIGHT", 0, offset)
    line:SetHeight(1)
end

local function checkbox(parent, caption, width, x, y, onToggle)
    local control = CreateFrame("CheckButton", nil, parent, "UICheckButtonArtTemplate")
    control:SetSize(23, 23)
    control:SetHitRectInsets(0, -width, 0, 0)
    control:SetPoint("TOPLEFT", x, y)
    local text = Theme.label(control, "GameFontHighlight")
    text:SetPoint("LEFT", control, "RIGHT", 2, 0)
    text:SetText(caption)
    control:SetScript("OnClick", function(box)
        onToggle(box:GetChecked())
    end)
    return control
end

local function pageButton(parent, glyph, tooltip, onClick)
    local control = Widgets.button(parent, glyph, 29, onClick)
    control:SetScript("OnEnter", function(anchor)
        GameTooltip:SetOwner(anchor, "ANCHOR_TOP")
        GameTooltip:SetText(tooltip)
        GameTooltip:Show()
    end)
    control:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    return control
end

local function boardPages(entries, kind, height)
    local pages, page, used = {}, nil, 0
    local function add(rows, heading)
        local showHeading = heading ~= nil
        for _, entry in ipairs(rows) do
            local required = rowHeight + (showHeading and sectionHeight or 0)
            if not page or used + required > height or #page.rows == maxRows then
                page, used = { rows = {}, headings = {} }, 0
                pages[#pages + 1] = page
                showHeading = heading ~= nil
            end
            if showHeading then
                page.headings[#page.headings + 1] = { top = used, kind = heading }
                used, showHeading = used + sectionHeight, false
            end
            page.rows[#page.rows + 1] = { top = used, entry = entry }
            used = used + rowHeight
        end
    end

    local buckets = {}
    for _, entry in ipairs(entries) do
        local category = entry.row.kind
        buckets[category] = buckets[category] or {}
        local bucket = buckets[category]
        bucket[#bucket + 1] = entry
    end
    if kind then
        add(buckets[kind] or {})
    else
        for _, category in ipairs(Model.kinds) do
            add(buckets[category] or {}, category)
        end
    end
    return pages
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
    self.filters = tabs(pane, 0, true, function(kind)
        self.kind, self.page = kind ~= "all" and kind or nil, 1
        self:refresh()
    end)
    local create = Widgets.button(pane, L.signalNew, 132, function()
        self:begin(self.kind or "questing")
    end)
    create:SetPoint("TOPRIGHT", 0, -1)
    rule(pane, "TOP", -31)
    self.empty = label(pane, 3, -54, colors.muted)

    self.sections = {}
    for index = 1, #Model.kinds do
        local section = CreateFrame("Frame", nil, pane)
        section:SetHeight(21)
        local fill = Theme.rectangle(section, colors.header)
        fill:SetAllPoints()
        section.title = label(section, 9, -4, colors.gold)
        self.sections[index] = section
    end
    for index = 1, maxRows do
        local row = Theme.surface(pane, function(control)
            self:select(control.entry.key)
        end)
        row:SetHeight(rowHeight - 4)
        row.title = label(row, 10, -6)
        row.title:SetPoint("TOPRIGHT", -184, -6)
        row.title:SetWordWrap(false)
        row.subtitle = label(row, 10, -24, colors.muted, "GameFontHighlightSmall")
        row.subtitle:SetPoint("TOPRIGHT", -184, -24)
        row.subtitle:SetWordWrap(false)
        row.timing = Theme.label(row, "GameFontHighlightSmall", colors.muted)
        row.timing:SetPoint("TOPRIGHT", -10, -7)
        row.timing:SetPoint("TOPLEFT", row.title, "TOPRIGHT", 6, -1)
        row.timing:SetJustifyH("RIGHT")
        row.timing:SetWordWrap(false)
        row.warning = Theme.label(row, "GameFontHighlightSmall", dim)
        row.warning:SetPoint("BOTTOMRIGHT", -10, 6)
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
    self.back = pageButton(pane, "‹", L.membersPrevious, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.back:SetPoint("BOTTOMRIGHT", -82, 15)
    self.forward = pageButton(pane, "›", L.membersNext, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.forward:SetPoint("BOTTOMRIGHT", 0, 15)
    self.pageText = Theme.label(pane, "GameFontHighlightSmall", colors.muted)
    self.pageText:SetPoint("LEFT", self.back, "RIGHT", 9, 0)
end

function View:buildForm()
    local form = CreateFrame("Frame", nil, self.pane)
    form:SetAllPoints()
    self.form = form
    button(form, L.calendarBack, 90, 0, 0, function()
        self:open()
    end)
    self.formTabs = tabs(form, 98, false, function(kind)
        if self.input.kind ~= kind then
            self:begin(kind)
        end
    end)
    rule(form, "TOP", -31)
    self.formTitle = label(form, 0, -43, colors.gold, "GameFontNormalLarge")
    self.formInfo = label(form, 0, -77, colors.muted)
    self.formInfo:SetPoint("TOPRIGHT", 0, -77)
    self.formInfo:SetText(L.signalQuestingInfo)
    self.selectDungeon = Picker.dropdown(form, L.signalChooseDungeon, 250, 0, -75, function(_, menu)
        if not self.input or self.input.kind ~= "dungeon" then
            return
        end
        local rows = Reader.dungeons(self.core.platform, self.service:level())
        if not rows or #rows == 0 then
            menu:CreateTitle(not rows and L.groupActivitiesUnavailable or L.groupDungeonsEmpty)
            return
        end
        menu:SetScrollMode(320)
        for _, row in ipairs(rows) do
            local caption = row.name
            if row.low then
                local range = row.high and row.high > row.low and L.signalLevelRange:format(row.low, row.high)
                    or L.signalLevelValue:format(row.low)
                caption = L.signalListRow:format(caption, range)
            end
            menu:CreateRadio(Widgets.display(caption), function()
                return self.input.activity == row.id
            end, function()
                self:chooseDungeon(row)
            end)
        end
    end)
    self.selectPvp = button(form, "", 250, 0, -75, function()
        self:pickPvp()
    end)
    self.selectHelp = button(form, L.signalChooseHelp, 290, 0, -75, function()
        self:pickQuests()
    end)
    self.minimumTitle = label(form, 0, -115, colors.muted)
    self.minimumTitle:SetText(L.signalMinimum)
    self.minimum = edit(form, 112, -112, 42, 3)
    self.minimum:SetNumeric(true)
    self.recommended = label(form, 168, -115, colors.muted)
    self.recommended:SetText(L.signalRecommended)
    self.low = edit(form, 296, -112, 42, 3)
    self.high = edit(form, 349, -112, 42, 3)
    self.low:SetNumeric(true)
    self.high:SetNumeric(true)
    self.activityRange = label(form, 0, -114, colors.muted)
    self.activityRange:SetPoint("TOPRIGHT", 0, -114)
    self.zone = button(form, L.signalZoneOptional, 255, 0, -145, function()
        self:pickZone()
    end)
    self.clearZone = button(form, L.signalClearZone, 119, 264, -145, function()
        self.input.zone, self.input.zoneName = nil, nil
        self:refreshForm()
    end)
    self.goals = label(form, 0, -152, colors.gold)
    self.goals:SetText(L.signalGoals)
    self.xp = checkbox(form, L.signalXp, 84, 105, -146, function(checked)
        self.input.xp = checked
        self:refreshForm()
    end)
    self.loot = checkbox(form, L.signalLoot, 72, 222, -146, function(checked)
        self.input.loot = checked
        self:refreshForm()
    end)
    self.quest = button(form, L.signalChooseQuest, 178, 0, -177, function()
        self:pickQuests()
    end)
    self.clearQuests = button(form, L.signalClearQuests, 125, 186, -177, function()
        self.input.quests, self.input.questNames = {}, {}
        self:refreshForm()
    end)
    self.questSummary = label(form, 0, -208, colors.muted)
    self.questSummary:SetPoint("TOPRIGHT", 0, -208)
    self.questSummary:SetWordWrap(false)
    self.roles = Picker.dropdown(form, L.signalRoles, 180, 260, -75, function(_, menu)
        if not self.input or self.input.kind ~= "dungeon" then
            return
        end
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
    self.scheduleToggle = checkbox(form, L.signalSchedule, 139, 0, -237, function(checked)
        self.input.planned = checked
        self:refreshForm()
        if checked then
            self.clock:SetFocus()
        end
    end)
    self.clockTitle = label(form, 183, -228, colors.muted, "GameFontHighlightSmall")
    self.clockTitle:SetText(L.signalScheduleField)
    self.clock = edit(form, 185, -242, 165, 16)

    rule(form, "BOTTOM", 53)
    self.formStatus = Theme.label(form, "GameFontHighlightSmall", colors.gold)
    self.formStatus:SetPoint("BOTTOMLEFT", 0, 14)
    self.formStatus:SetPoint("BOTTOMRIGHT", -188, 14)
    self.publishButton = Theme.primaryButton(form, "", 173, function()
        self:publish()
    end)
    self.publishButton:SetPoint("BOTTOMRIGHT", 0, 9)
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
    self.contact:SetPoint("BOTTOMRIGHT", 0, 20)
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

function View:chooseDungeon(row)
    self.input.activity, self.input.dungeon = row.id, row
    self.minimum:SetText(row.minimum and tostring(row.minimum) or "")
    self.low:SetText(row.low and tostring(row.low) or "")
    self.high:SetText(row.high and tostring(row.high) or "")
    self.message = nil
    self:refresh()
end

function View:pickPvp()
    self.picker:open(L.signalChoosePvp, function(query)
        return Catalog.results(Reader.pvpActivities(), query)
    end, function(choice)
        self.input.activity, self.input.activityName = choice.id, choice.name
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
    local entries = self.service:board(at)
    local height = (self.pane:GetHeight() or self.frame:GetHeight() - 110) - 78
    local cache = self.boardLayout
    if not cache or cache.entries ~= entries or cache.kind ~= self.kind or cache.height ~= height then
        cache = {
            entries = entries,
            kind = self.kind,
            height = height,
            pages = boardPages(entries, self.kind, height),
        }
        self.boardLayout = cache
    end
    local pages = #cache.pages
    self.page = math.max(1, math.min(self.page, pages))
    local page = cache.pages[self.page]
    selectTab(self.filters, self.kind or "all")
    self.empty:SetText(not page and L.signalEmpty or "")
    self.back:SetShown(pages > 1)
    self.forward:SetShown(pages > 1)
    self.back:SetEnabled(self.page > 1)
    self.forward:SetEnabled(self.page < pages)
    self.pageText:SetText(pages > 1 and L.membersPage:format(self.page, pages) or "")
    for index, control in ipairs(self.sections) do
        local section = page and page.headings[index]
        control:SetShown(section ~= nil)
        if section then
            if control.layoutTop ~= section.top then
                Widgets.span(control, self.board, 0, -41 - section.top, 0)
                control.layoutTop = section.top
            end
            Theme.setText(control.title, L.signalKinds[section.kind])
        end
    end
    for index, control in ipairs(self.rows) do
        local position = page and page.rows[index]
        control:SetShown(position ~= nil)
        control.entry = position and position.entry
        if position then
            if control.layoutTop ~= position.top then
                Widgets.span(control, self.board, 0, -41 - position.top, 0)
                control.layoutTop = position.top
            end
            local entry = position.entry
            local row = entry.row
            local author = entry.own and L.signalOwn or self.core.roster.members[row.owner].target or L.none
            if row.copy then
                author = L.signalListRow:format(author, L.signalCopy)
            end
            local warning = L.signalShortWarning[entry.reason]
            Theme.setText(control.title, Widgets.display(self.service:label(row)))
            Theme.setText(control.subtitle, Widgets.display(author))
            Theme.setText(control.timing, self.service:timing(row, at))
            Theme.setText(control.warning, warning or "")
            control.title:SetTextColor(unpack(warning and dim or colors.text))
            control.subtitle:SetTextColor(unpack(warning and dim or colors.muted))
            control.timing:SetTextColor(unpack(row.start > at and colors.gold or colors.muted))
            control.fill:SetColorTexture(unpack(warning and dimBackground or colors.surface))
            control.tooltip = self:warning(entry)
        end
    end
end

function View:refreshForm()
    local input, kind = self.input, self.input.kind
    local dungeon, help, pvp = kind == "dungeon", kind == "help", kind == "pvp"
    local questing, world = kind == "questing", pvp and input.activity == Model.pvp.world
    local activity = input.dungeon
    selectTab(self.formTabs, kind)
    Theme.setText(self.formTitle, L.signalDraft[kind])
    Theme.setText(self.publishButton, L.signalPublish[kind])
    self.formInfo:SetShown(questing)
    self.selectDungeon:SetShown(dungeon)
    Picker.caption(self.selectDungeon, activity and Widgets.display(activity.name) or L.signalChooseDungeon)
    self.selectPvp:SetShown(pvp)
    self.selectPvp:SetText(input.activityName and Widgets.display(input.activityName) or L.signalChoosePvp)
    self.selectHelp:SetShown(help)
    self.selectHelp:SetText(Widgets.display(input.questNames[input.quests[1]] or L.signalChooseHelp))
    local complete = activity ~= nil
        and activity.minimum ~= nil
        and activity.low ~= nil
        and activity.high ~= nil
    local showLevels = activity ~= nil and not complete
    self.minimumTitle:SetShown(showLevels)
    self.minimum:SetShown(showLevels)
    self.minimum:SetEnabled(not activity or not activity.minimum)
    self.recommended:SetShown(showLevels)
    self.low:SetShown(showLevels)
    self.high:SetShown(showLevels)
    self.low:SetEnabled(not activity or not activity.low)
    self.high:SetEnabled(not activity or not activity.high)
    self.activityRange:SetShown(complete or pvp and input.activity ~= nil)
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
    if complete then
        range = L.signalDungeonRange:format(activity.minimum, activity.low, activity.high)
    end
    Theme.setText(self.activityRange, range)
    self.zone:SetShown(world)
    self.zone:SetText(Widgets.display(input.zoneName or L.signalZoneOptional))
    self.clearZone:SetShown(world and input.zone ~= nil)
    self.goals:SetShown(dungeon)
    self.xp:SetShown(dungeon)
    self.loot:SetShown(dungeon)
    self.xp:SetChecked(input.xp == true)
    self.loot:SetChecked(input.loot == true)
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
    self.scheduleToggle:SetChecked(input.planned == true)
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
        lines[#lines + 1] = row.minimum > 0 and L.signalHelpLevel:format(row.minimum)
            or L.signalHelpLevelUnknown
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
    local message = not ready and L.signalUnavailable or (self.message and L[self.message] or "")
    local form = ready and self.screen == "form"
    Theme.setText(self.status, form and "" or message)
    Theme.setText(self.formStatus, form and message or "")
end
