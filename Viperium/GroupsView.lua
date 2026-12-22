local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Catalog, Picker = addon.SignalModel, addon.NameCatalog, addon.NamePicker
local View = {}
View.__index = View
addon.GroupsView = View

local colors = Theme.colors
local dim = { 0.63, 0.65, 0.64, 1 }
local dimBackground = { 0.125, 0.143, 0.134, 1 }

local function label(parent, left, top, color, style)
    local text = Theme.text(parent, style or "body", color)
    text:SetPoint("TOPLEFT", left, top)
    return text
end

local compact = Theme.sizes.compactButton
local function action(parent, kind, text, width, onClick)
    return Theme.actionButton(parent, kind, text, width, onClick, compact)
end

local function button(parent, text, width, left, top, onClick)
    local control = action(parent, "secondary", text, width, onClick)
    control:SetPoint("TOPLEFT", left, top)
    return control
end

local tabWidths = { all = 52, questing = 70, help = 52, dungeon = 90, battleground = 70, world = 118 }
local function tabName(category)
    return category == "battleground" and L.signalBattlegroundTab or L.signalKinds[category]
end
local rowHeight, sectionHeight = 50, 28
local maxRows = 12

local function tabs(pane, left, all, select)
    local controls = {}
    local function add(kind, caption)
        local width = tabWidths[kind]
        local tab = Theme.filterChip(pane, caption, width, function()
            select(kind)
        end, compact)
        width = math.max(width, math.ceil(Theme.textWidth(tab.label, 7)) + 18)
        tab:SetWidth(width)
        tab:SetPoint("TOPLEFT", left, 0)
        controls[kind], left = tab, left + width + 6
    end
    if all then
        add("all", L.signalAll)
    end
    for _, kind in ipairs(Model.categories) do
        add(kind, tabName(kind))
    end
    return controls, left
end

local function selectTab(controls, selected)
    for kind, tab in pairs(controls) do
        Theme.selectFilterChip(tab, kind == selected)
    end
end

local function rule(parent, point, offset)
    local line = Theme.rectangle(parent, colors.frame)
    line:SetPoint(point .. "LEFT", 0, offset)
    line:SetPoint(point .. "RIGHT", 0, offset)
    line:SetHeight(1)
end

local function pageButton(parent, glyph, tooltip, onClick)
    local control = action(parent, "secondary", glyph, 32, onClick)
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
        local category = Model.category(entry.row)
        buckets[category] = buckets[category] or {}
        local bucket = buckets[category]
        bucket[#bucket + 1] = entry
    end
    if kind then
        add(buckets[kind] or {})
    else
        for _, category in ipairs(Model.categories) do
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
    self.dates = addon.DatePicker.new(pane, core.platform)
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
    local filtersRight
    self.filters, filtersRight = tabs(pane, 0, true, function(kind)
        self.kind, self.page = kind ~= "all" and kind or nil, 1
        self:refresh()
    end)
    local create = action(pane, "primary", L.signalNew, 150, function()
        self:begin(self.kind or "questing")
    end)
    -- Beside the filters when they fit, otherwise at the bottom left.
    local function placeCreate(_, width)
        local wide = (width or 0) >= filtersRight + create:GetWidth() + 6
        create:ClearAllPoints()
        if wide then
            create:SetPoint("TOPRIGHT", 0, 0)
        else
            create:SetPoint("BOTTOMLEFT", 0, 15)
        end
    end
    pane:HookScript("OnSizeChanged", placeCreate)
    placeCreate(pane, pane:GetWidth())
    self.empty = label(pane, 3, -54, colors.muted)

    self.sections = {}
    for index = 1, #Model.categories do
        local section = CreateFrame("Frame", nil, pane)
        section:SetHeight(sectionHeight - 6)
        section.title = label(section, 0, -4, colors.gold, "label")
        local line = Theme.rectangle(section, colors.dividerStrong)
        line:SetPoint("LEFT", section.title, "RIGHT", 10, 0)
        line:SetPoint("RIGHT")
        line:SetHeight(1)
        self.sections[index] = section
    end
    for index = 1, maxRows do
        local row = Theme.surface(pane, function(control)
            self:select(control.entry.key)
        end)
        row:SetHeight(rowHeight - 6)
        row.lip:Hide()
        row.edge:Hide()
        Theme.outline(row, colors.panelEdge)
        row.title = label(row, 12, -7)
        row.title:SetPoint("TOPRIGHT", -184, -7)
        row.title:SetWordWrap(false)
        row.subtitle = label(row, 12, -25, colors.muted, "meta")
        row.subtitle:SetPoint("TOPRIGHT", -184, -25)
        row.subtitle:SetWordWrap(false)
        row.timing = Theme.text(row, "meta", colors.muted)
        row.timing:SetPoint("TOPRIGHT", -12, -8)
        row.timing:SetPoint("TOPLEFT", row.title, "TOPRIGHT", 6, -1)
        row.timing:SetJustifyH("RIGHT")
        row.timing:SetWordWrap(false)
        row.warning = Theme.text(row, "meta", dim)
        row.warning:SetPoint("BOTTOMRIGHT", -12, 7)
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
    self.back:SetPoint("BOTTOMRIGHT", -90, 15)
    self.forward = pageButton(pane, "›", L.membersNext, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.forward:SetPoint("BOTTOMRIGHT", 0, 15)
    self.pageText = Theme.text(pane, "meta", colors.muted)
    self.pageText:SetPoint("LEFT", self.back, "RIGHT", 9, 0)
end

function View:buildForm()
    local form = CreateFrame("Frame", nil, self.pane)
    form:SetAllPoints()
    self.form = form
    button(form, L.calendarBack, 78, 0, 0, function()
        self:open()
    end)
    self.formTabs = tabs(form, 90, false, function(kind)
        if self.draftCategory ~= kind then
            self:begin(kind)
        end
    end)
    rule(form, "TOP", -36)
    self.formTitle = label(form, 0, -50, colors.goldTitle, "panel")
    self.formInfo = label(form, 0, -77, colors.muted, "meta")
    self.formInfo:SetPoint("TOPRIGHT", 0, -77)
    self.formInfo:SetText(L.signalQuestingInfo)
    self.dungeonDraft = addon.DungeonDraftView.new(self, form)
    self.pvpDraft = addon.PvpDraftView.new(self, form)
    self.selectHelp = button(form, L.signalChooseHelp, 290, 0, -75, function()
        self:pickQuests()
    end)
    self.scheduleToggle = Widgets.checkbox(form, L.signalSchedule, 139, function(checked)
        self.input.planned = checked
        self:refreshForm()
    end)
    self.scheduleToggle:SetPoint("BOTTOMLEFT", 0, 55)
    self.departure = self.dates:field(form, 180, 0, true)
    self.departure.frame:ClearAllPoints()
    self.departure.frame:SetPoint("BOTTOMLEFT", 180, 55)

    rule(form, "BOTTOM", 53)
    self.formStatus = Theme.text(form, "meta", colors.gold)
    self.formStatus:SetPoint("BOTTOMLEFT", 0, 18)
    self.formStatus:SetPoint("BOTTOMRIGHT", -196, 18)
    self.publishButton = Theme.actionButton(form, "primary", "", 180, function()
        self:publish()
    end)
    self.publishButton:SetPoint("BOTTOMRIGHT", 0, 8)
end

function View:buildDetails()
    local pane = CreateFrame("Frame", nil, self.pane)
    pane:SetAllPoints()
    self.details = pane
    button(pane, L.calendarBack, 90, 0, 0, function()
        self:open()
    end)
    self.detailTitle = label(pane, 0, -44, colors.goldTitle, "page")
    self.detailTitle:SetPoint("TOPRIGHT", 0, -44)
    self.detailTitle:SetWordWrap(false)
    local plate = Theme.plate(pane)
    plate:SetPoint("TOPLEFT", 0, -80)
    plate:SetPoint("BOTTOMRIGHT", 0, 60)
    local scroll = CreateFrame("ScrollFrame", nil, plate, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -10)
    scroll:SetPoint("BOTTOMRIGHT", -30, 10)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.scroll, self.detailContent = scroll, content
    self.detailBody = label(content, 0, 0)
    self.detailBody:SetPoint("TOPRIGHT")
    self.detailBody:SetWordWrap(true)
    self.contact = action(pane, "secondary", "", 260, function()
        local util = self.core.platform.api.ChatFrameUtil
        if util and self.target then
            self.core.platform:read(util.SendTell, self.target)
        end
    end)
    self.contact:SetPoint("BOTTOMRIGHT", 0, 16)
    self.withdraw = action(pane, "red", L.signalWithdraw, 182, function()
        local status
        if self.moderating then
            status = self.service:moderate(self.key)
        else
            status = self.service:withdraw(self.key)
        end
        if status == "signalWithdrawn" or status == "signalModerated" then
            self:open()
        end
        self.message = status
        self:refresh()
    end)
    self.withdraw:SetPoint("BOTTOMLEFT", 0, 16)
    self.interest = action(pane, "primary", L.signalInterested, 170, function()
        self.message = self.service:setInterest(self.key, not self.interested)
        self:refresh()
    end)
    self.interest:SetPoint("BOTTOMLEFT", 0, 16)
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

function View:begin(category, dungeon)
    local now = self.core.platform:serverTime()
    if not now then
        return
    end
    local pvp = category == "battleground" or category == "world"
    self.screen, self.message, self.draftCategory = "form", nil, category
    self.input = {
        kind = pvp and "pvp" or category,
        activity = category == "world" and Model.pvp.world or nil,
        quests = {},
        questNames = {},
        roles = 0,
    }
    if category == "dungeon" and dungeon then
        addon.DungeonDraftView.select(self, dungeon)
    end
    self.departure:set(addon.DatePicker.upcoming(now))
    self:refresh()
end

function View:pickQuests()
    local input = self.input
    local help = input.kind == "help"
    self.picker:open(help and L.signalChooseHelp or L.signalManageQuests, function(query)
        local rows, issue = Catalog.quests(self.core.platform)
        local matches = rows and Catalog.results(rows, query)
        if not help then
            for _, row in ipairs(matches or {}) do
                if input.questNames[row.id] then
                    row.detail = row.detail and (row.detail .. " · " .. L.signalQuestSelected)
                        or L.signalQuestSelected
                end
            end
        end
        return matches, issue
    end, function(choice)
        self.message = nil
        if help then
            input.quests, input.questNames = { choice.id }, { [choice.id] = choice.name }
        elseif input.questNames[choice.id] then
            for index, id in ipairs(input.quests) do
                if id == choice.id then
                    table.remove(input.quests, index)
                    break
                end
            end
            input.questNames[choice.id] = nil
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
        self.message = nil
        self:refresh()
    end)
end

function View:publish()
    local input, at = self.input, self.core.platform:serverTime()
    if self.draftCategory == "battleground" and not input.activity then
        self.message = "signalChooseBattleground"
        self:refresh()
        return
    end
    if input.planned then
        local start = self.departure:value()
        if not start or not at or start <= at or start > at + 7 * addon.CalendarDate.day then
            self.message = "signalScheduleInvalid"
            self:refresh()
            return
        end
        input.start = start
    else
        input.start = nil
    end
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
    local height = (self.pane:GetHeight() or self.frame:GetHeight() - Theme.sizes.contentTop - 6) - 78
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
                Widgets.span(control, self.board, 0, -44 - section.top, 0)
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
                Widgets.span(control, self.board, 0, -44 - position.top, 0)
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
    local input, category = self.input, self.draftCategory
    local dungeon, help, pvp = category == "dungeon", category == "help", input.kind == "pvp"
    local questing = category == "questing"
    selectTab(self.formTabs, category)
    self.formTitle:SetShown(help or questing)
    Theme.setText(self.formTitle, L.signalDraft[category] or "")
    Theme.setText(self.publishButton, L.signalPublish[category])
    self.formInfo:SetShown(questing)
    self.dungeonDraft.pane:SetShown(dungeon)
    if dungeon then
        self.dungeonDraft:refresh(input)
    end
    self.pvpDraft.pane:SetShown(pvp)
    if pvp then
        self.pvpDraft:refresh(input, category)
    end
    self.selectHelp:SetShown(help)
    self.selectHelp:SetText(Widgets.display(input.questNames[input.quests[1]] or L.signalChooseHelp))
    self.scheduleToggle:SetShown(not questing)
    self.scheduleToggle:SetChecked(input.planned == true)
    self.departure.frame:SetShown(input.planned == true)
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
        lines[#lines + 1] = addon.DungeonDraftView.range(row.low, row.high)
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
        if not row.copy then
            local names, interested = self.service:interestRoster(self.key)
            self.interested = interested
            lines[#lines + 1] = ""
            lines[#lines + 1] = L.signalInterestRoster:format(#names)
            for _, name in ipairs(names) do
                lines[#lines + 1] = "• " .. name
            end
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
    self.detailContent:SetWidth(
        math.max(1, self.scroll:GetWidth() or self.frame:GetWidth() - Theme.sizes.contentLeft - 76)
    )
    Theme.setText(self.detailBody, text)
    self.detailContent:SetHeight(math.max(1, self.detailBody:GetStringHeight() + 10))
    self.target = member.target
    self.moderating = not own and not row.copy and self.service:canModerate(self.core.character)
    self.withdraw:SetShown(own or self.moderating)
    Theme.setText(self.withdraw, self.moderating and L.signalModerate or L.signalWithdraw)
    local interest = row.kind == "dungeon" and not row.copy and not own
    -- A moderator's button sits beside the interest button it would cover.
    self.withdraw:ClearAllPoints()
    self.withdraw:SetPoint("BOTTOMLEFT", interest and self.moderating and 180 or 0, 16)
    self.interest:SetShown(interest)
    self.interest:SetEnabled(interest and (self.interested or (self.service:level() or 0) >= row.minimum))
    Theme.setText(self.interest, self.interested and L.signalInterestCancel or L.signalInterested)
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
