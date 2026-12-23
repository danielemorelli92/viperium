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

local function fit(control, minimum)
    control:SetWidth(math.max(minimum or 72, math.ceil(Theme.textWidth(control.label, 7)) + 26))
end

local function tabName(category)
    return category == "battleground" and L.signalBattlegroundTab or L.signalKinds[category]
end

-- Board cards: a colored edge per kind, as the mockup's Gruppi board.
local cardHeight, cardGap, minimumCard, previewWidth = 134, 12, 300, 300
local maxCards = 12
local accents = {
    questing = colors.success,
    help = colors.danger,
    dungeon = colors.gold,
    battleground = colors.info,
    world = colors.info,
}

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

local function roleNames(mask)
    local result = {}
    for _, role in ipairs(Model.roles) do
        if Model.hasRole(mask, role.bit) then
            result[#result + 1] = L.calendarRoles[role.name]
        end
    end
    return table.concat(result, ", ")
end

-- Entries of the chosen kind, or all of them grouped in category order.
local function ordered(entries, kind)
    local buckets = {}
    for _, entry in ipairs(entries) do
        local category = Model.category(entry.row)
        buckets[category] = buckets[category] or {}
        local bucket = buckets[category]
        bucket[#bucket + 1] = entry
    end
    if kind then
        return buckets[kind] or {}
    end
    local list = {}
    for _, category in ipairs(Model.categories) do
        for _, entry in ipairs(buckets[category] or {}) do
            list[#list + 1] = entry
        end
    end
    return list
end

-- One card: kind caption and state on the first line, the title, who is
-- looking, one meta line and the next steps as buttons.
local function card(parent, onClick)
    local control = Theme.surface(parent, onClick)
    control:SetHeight(cardHeight)
    control.lip:Hide()
    control.edge:Hide()
    control.edges = Theme.outline(control, colors.panelEdge)
    control.accent = Theme.rectangle(control, colors.gold, "ARTWORK")
    control.accent:SetPoint("TOPLEFT", 0, 0)
    control.accent:SetPoint("BOTTOMLEFT", 0, 0)
    control.accent:SetWidth(3)
    control.category = label(control, 14, -12, colors.muted, "label")
    control.timing = Theme.text(control, "meta", colors.successText)
    control.timing:SetPoint("TOPRIGHT", -12, -11)
    control.timing:SetPoint("LEFT", control.category, "RIGHT", 8, 0)
    control.timing:SetJustifyH("RIGHT")
    control.timing:SetWordWrap(false)
    control.title = label(control, 14, -30, colors.text)
    control.title:SetPoint("RIGHT", -12, 0)
    control.title:SetWordWrap(false)
    control.subtitle = label(control, 14, -50, colors.secondary, "meta")
    control.subtitle:SetPoint("RIGHT", -12, 0)
    control.subtitle:SetWordWrap(false)
    control.meta = label(control, 14, -70, colors.muted, "meta")
    control.meta:SetPoint("RIGHT", -12, 0)
    control.meta:SetWordWrap(false)
    control.actions = {}
    for index = 1, 2 do
        local button = action(control, index == 1 and "primary" or "secondary", "", 96, function(self)
            if self.run then
                self.run()
            end
        end)
        button:SetPoint("BOTTOMLEFT", 14 + (index - 1) * 110, 12)
        button:Hide()
        control.actions[index] = button
    end
    control:SetScript("OnEnter", function(self)
        if self.tooltip and GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.tooltip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    control:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)
    return control
end

-- Fills the card buttons from { kind, caption, run, enabled } specs.
local function setActions(control, specs)
    local x = 14
    for index, button in ipairs(control.actions) do
        local spec = specs[index]
        button:SetShown(spec ~= nil)
        if spec then
            Theme.styleButton(button, spec[1])
            Theme.setText(button.label, spec[2])
            button:SetText(spec[2])
            fit(button, 88)
            button.run = spec[3]
            button:SetEnabled(spec[4] ~= false)
            button:ClearAllPoints()
            button:SetPoint("BOTTOMLEFT", x, 12)
            x = x + button:GetWidth() + 8
        end
    end
end

-- "Name · Class 38" for a member, with the name in the class color.
local function authorLine(member, own)
    if own then
        local parts = { L.groupsYou }
        if member and member.className then
            parts[2] = member.level and L.membersClassLevel:format(member.className, member.level)
                or member.className
        end
        return Widgets.display(table.concat(parts, " · "))
    end
    if not member then
        return L.none
    end
    local color = Theme.classColor(member.classID)
    local name = ("|cff%02x%02x%02x%s|r"):format(
        color[1] * 255,
        color[2] * 255,
        color[3] * 255,
        Widgets.display(member.target or member.name or L.none)
    )
    if member.className then
        local class = member.level and L.membersClassLevel:format(member.className, member.level)
            or member.className
        return name .. " · " .. Widgets.display(class)
    end
    return name
end

function View.new(core, frame, heading)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local fields = {
        core = core,
        service = core.groups,
        pane = pane,
        frame = frame,
        screen = "board",
        page = 1,
        cards = {},
    }
    local self = setmetatable(fields, View)
    self.status = label(pane, 0, 0, colors.gold)
    self.status:ClearAllPoints()
    self.status:SetPoint("BOTTOMRIGHT", 0, 6)
    self.status:SetPoint("BOTTOMLEFT", 150, 6)
    self.status:SetJustifyH("RIGHT")
    self.dates = addon.DatePicker.new(pane, core.platform)
    self:buildBoard()
    self:buildForm()
    self:buildDetails()
    self.picker = Picker.new(pane)
    return self
end

-- The kind filter: one joined strip, each segment flagged when selected.
local function kindChoices(parent, all, onSelect)
    local keys, captions = {}, {}
    if all then
        keys[1], captions[1] = "all", L.signalAll
    end
    for _, kind in ipairs(Model.categories) do
        keys[#keys + 1], captions[#captions + 1] = kind, tabName(kind)
    end
    local group = Theme.choices(parent, captions, function(index)
        onSelect(keys[index])
    end, all, compact)
    group.keys = keys
    return group
end

local function selectKind(group, kind)
    local selected
    for index, key in ipairs(group.keys) do
        group.buttons[index].selected = key == kind
        if key == kind then
            selected = index
        end
    end
    Theme.selectChoice(group, selected)
end

function View:buildBoard()
    local pane = CreateFrame("Frame", nil, self.pane)
    pane:SetAllPoints()
    self.board = pane
    self.filters = kindChoices(pane, true, function(kind)
        self.kind, self.page = kind ~= "all" and kind or nil, 1
        self:refresh()
    end)
    self.create = action(pane, "primary", L.signalNew, 150, function()
        self:begin(self.kind or "questing")
    end)
    fit(self.create, 130)
    self.create:SetPoint("TOPRIGHT", 0, 0)
    self.grid = CreateFrame("Frame", nil, pane)
    self.grid:SetPoint("BOTTOMRIGHT", 0, 0)
    -- The filters share the first line with the button when they fit, and
    -- take their own line below it otherwise.
    local function arrange(_, width)
        width = width or 0
        if width <= 0 then
            return
        end
        local room = width - self.create:GetWidth() - 14
        self.filters:ClearAllPoints()
        Theme.layoutChoices(self.filters, nil)
        local top
        if self.filters:GetWidth() <= room then
            self.filters:SetPoint("TOPLEFT", 0, 0)
            top = compact + Theme.sizes.gap
        else
            Theme.layoutChoices(self.filters, width)
            self.filters:SetPoint("TOPLEFT", 0, -compact - 8)
            top = 2 * compact + 8 + Theme.sizes.gap
        end
        self.grid:SetPoint("TOPLEFT", 0, -top)
    end
    pane:HookScript("OnSizeChanged", arrange)
    arrange(pane, pane:GetWidth())
    self.empty = label(self.grid, 3, -4, colors.muted)
    -- The page holds as many cards as the grid fits.
    self.grid:SetScript("OnSizeChanged", function()
        local at = self.core.platform:serverTime()
        if at and pane:IsShown() and self.service:ready() then
            self:refreshBoard(at)
        end
    end)
    for index = 1, maxCards do
        self.cards[index] = card(self.grid, function(control)
            self:select(control.entry.key)
        end)
        self.cards[index]:Hide()
    end
    self.back = pageButton(pane, "‹", L.membersPrevious, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.back:SetPoint("BOTTOMLEFT", 0, 0)
    self.pageText = Theme.text(pane, "meta", colors.muted)
    self.pageText:SetPoint("LEFT", self.back, "RIGHT", 10, 0)
    self.forward = pageButton(pane, "›", L.membersNext, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.forward:SetPoint("LEFT", self.pageText, "RIGHT", 10, 0)
end

function View:buildForm()
    local form = CreateFrame("Frame", nil, self.pane)
    form:SetAllPoints()
    self.form = form
    self.formBack = Theme.backLink(form, L.calendarBack, function()
        self:open()
    end)
    self.formBack:SetPoint("TOPLEFT", 0, 0)
    Theme.setTrail(self.formBack, L.groupsNewSearch)
    local panel = Theme.panel(form, L.groupsNewSearch)
    panel:SetPoint("TOPLEFT", 0, -34)
    panel:SetPoint("BOTTOMLEFT", 0, 0)
    self.formPanel = panel
    local preview = Theme.panel(form, L.groupsPreview)
    preview:SetPoint("TOPRIGHT", 0, -34)
    preview:SetPoint("BOTTOMRIGHT", 0, 0)
    preview:SetWidth(previewWidth)
    self.preview = preview
    self.previewCard = card(preview.body, nil)
    self.previewCard:EnableMouse(false)
    self.previewCard:SetPoint("TOPLEFT", 0, 0)
    self.previewCard:SetPoint("TOPRIGHT", 0, 0)
    local body = panel.body
    self.kindCaption = Theme.caption(body, L.groupsKind)
    self.kindCaption:SetPoint("TOPLEFT", 0, 0)
    self.formTabs = kindChoices(body, false, function(kind)
        if self.draftCategory ~= kind then
            self:begin(kind)
        end
    end)
    self.formTabs:SetPoint("TOPLEFT", 0, -18)
    -- The fields of each kind scroll when the window is short.
    local scroll = CreateFrame("ScrollFrame", nil, body, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("BOTTOMRIGHT", -20, 2 * compact + 18)
    local fields = CreateFrame("Frame", nil, scroll)
    fields:SetSize(1, 1)
    scroll:SetScrollChild(fields)
    self.fieldsScroll, self.fields = scroll, fields
    self.formInfo = label(fields, 0, 0, colors.secondary, "body")
    self.formInfo:SetPoint("TOPRIGHT", 0, 0)
    self.formInfo:SetText(L.signalQuestingInfo)
    self.dungeonDraft = addon.DungeonDraftView.new(self, fields)
    self.pvpDraft = addon.PvpDraftView.new(self, fields)
    for _, draft in ipairs({ self.dungeonDraft, self.pvpDraft }) do
        draft.pane:ClearAllPoints()
        draft.pane:SetAllPoints()
    end
    self.helpCaption = Theme.caption(fields, L.groupsQuest)
    self.helpCaption:SetPoint("TOPLEFT", 0, 0)
    self.selectHelp = action(fields, "secondary", L.signalChooseHelp, 290, function()
        self:pickQuests()
    end)
    self.selectHelp:SetPoint("TOPLEFT", 0, -18)
    self.selectHelp:SetPoint("RIGHT", 0, 0)
    local function arrange()
        local width = body:GetWidth() or 0
        if width <= 0 then
            return
        end
        local height = Theme.layoutChoices(self.formTabs, width)
        scroll:SetPoint("TOPLEFT", 0, -18 - height - Theme.sizes.gap)
        local inner = math.max(1, (scroll:GetWidth() or width - 20))
        fields:SetWidth(inner)
        local natural = self.draftCategory == "dungeon" and 250
            or self.draftCategory == "battleground" and 190
            or self.draftCategory == "world" and 104
            or 50
        local room = scroll:GetHeight() or 0
        fields:SetHeight(math.max(natural, room))
        local bar = scroll.ScrollBar
        if type(bar) == "table" and type(bar.SetShown) == "function" then
            bar:SetShown(natural > room)
        end
    end
    self.arrangeForm = arrange
    body:HookScript("OnSizeChanged", arrange)
    scroll:HookScript("OnSizeChanged", arrange)
    form:HookScript("OnSizeChanged", function(_, width)
        local wide = (width or 0) >= 640
        preview:SetShown(wide)
        panel:SetPoint("BOTTOMRIGHT", wide and -(previewWidth + Theme.sizes.gap) or 0, 0)
        arrange()
    end)
    panel:SetPoint("BOTTOMRIGHT", -(previewWidth + Theme.sizes.gap), 0)

    self.scheduleToggle = Widgets.checkbox(body, L.signalSchedule, 139, function(checked)
        self.input.planned = checked
        self:refreshForm()
    end)
    self.scheduleToggle:SetPoint("BOTTOMLEFT", 0, compact + 14)
    self.departure = self.dates:field(body, 150, 0, true)
    self.departure.frame:ClearAllPoints()
    self.departure.frame:SetPoint("BOTTOMLEFT", 150, compact + 12)
    self.formStatus = Theme.text(body, "meta", colors.gold)
    self.formStatus:SetPoint("BOTTOMLEFT", 0, 10)
    self.formStatus:SetPoint("BOTTOMRIGHT", -290, 10)
    self.formStatus:SetWordWrap(false)
    self.publishButton = Theme.actionButton(body, "primary", "", 170, function()
        self:publish()
    end)
    self.publishButton:SetPoint("BOTTOMRIGHT", 0, 0)
    self.cancelButton = Theme.actionButton(body, "secondary", L.groupsCancel, 96, function()
        self:open()
    end)
    self.cancelButton:SetPoint("RIGHT", self.publishButton, "LEFT", -8, 0)
end

function View:buildDetails()
    local pane = CreateFrame("Frame", nil, self.pane)
    pane:SetAllPoints()
    self.details = pane
    self.detailBack = Theme.backLink(pane, L.calendarBack, function()
        self:open()
    end)
    self.detailBack:SetPoint("TOPLEFT", 0, 0)
    local panel = Theme.panel(pane, "")
    panel:SetPoint("TOPLEFT", 0, -34)
    panel:SetPoint("BOTTOMRIGHT", 0, 0)
    self.detailPanel = panel
    self.detailTitle = panel.title
    panel.title:SetPoint("RIGHT", panel.count, "LEFT", -10, 0)
    panel.title:SetWordWrap(false)
    local body = panel.body
    self.detailAuthor = label(body, 0, 0, colors.secondary)
    self.detailAuthor:SetPoint("RIGHT", 0, 0)
    self.detailAuthor:SetWordWrap(false)
    local scroll = CreateFrame("ScrollFrame", nil, body, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -28)
    scroll:SetPoint("BOTTOMRIGHT", -20, Theme.sizes.button + 12)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.scroll, self.detailContent = scroll, content
    self.detailBody = label(content, 0, 0, colors.text)
    self.detailBody:SetPoint("TOPRIGHT")
    self.detailBody:SetWordWrap(true)
    self.detailBody:SetSpacing(4)
    self.contact = Theme.actionButton(body, "secondary", "", 220, function()
        local util = self.core.platform.api.ChatFrameUtil
        if util and self.target then
            self.core.platform:read(util.SendTell, self.target)
        end
    end, compact)
    self.contact:SetPoint("BOTTOMRIGHT", 0, 0)
    self.withdraw = Theme.actionButton(body, "red", L.signalWithdraw, 170, function()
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
    end, compact)
    self.withdraw:SetPoint("BOTTOMLEFT", 0, 0)
    self.interest = Theme.actionButton(body, "primary", L.signalInterested, 160, function()
        self.message = self.service:setInterest(self.key, not self.interested)
        self:refresh()
    end, compact)
    self.interest:SetPoint("BOTTOMLEFT", 0, 0)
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

-- The one meta line of a card: level range or bracket, quests, goals.
function View.metaLine(_, row)
    local parts = {}
    if row.kind == "questing" then
        parts[1] = L.groupsQuestCount:format(#row.quests)
    elseif row.kind == "help" then
        parts[1] = row.minimum > 0 and L.groupsFromLevel:format(row.minimum) or nil
    elseif row.kind == "pvp" then
        parts[1] = row.activity == Model.pvp.world and L.signalPvpWorld
            or L.signalBracketDetail:format(row.low, row.high)
    else
        parts[1] = row.low > 0 and row.high < 100 and L.signalLevelRange:format(row.low, row.high) or nil
        if row.xp then
            parts[#parts + 1] = L.signalXp
        end
        if row.loot then
            parts[#parts + 1] = L.signalLoot
        end
        if #row.quests > 0 then
            parts[#parts + 1] = L.groupsQuestCount:format(#row.quests)
        end
    end
    return table.concat(parts, " · ")
end

-- The card's state: who is still needed, the interest so far, or timing.
function View:cardState(entry, at)
    local row = entry.row
    if row.kind == "dungeon" and not row.copy then
        if entry.own then
            local names = self.service:interestRoster(entry.key)
            return #names > 0 and L.groupsInterested:format(#names) or L.groupsNobodyYet, colors.successText
        elseif row.roles > 0 then
            return L.groupsSeeking:format(roleNames(row.roles)), colors.successText
        end
    end
    return self.service:timing(row, at), row.start > at and colors.goldTitle or colors.successText
end

function View:cardActions(entry)
    local row, key = entry.row, entry.key
    if entry.own then
        return {
            {
                "red",
                L.signalWithdraw,
                function()
                    local status = self.service:withdraw(key)
                    self.message = status
                    self:refresh()
                end,
            },
        }
    end
    local specs = {}
    if row.kind == "dungeon" and not row.copy then
        local _, interested = self.service:interestRoster(key)
        local allowed = interested or (self.service:level() or 0) >= row.minimum
        specs[1] = {
            "primary",
            interested and L.signalInterestCancel or L.signalInterested,
            function()
                self.message = self.service:setInterest(key, not interested)
                self:refresh()
            end,
            allowed,
        }
    end
    local member = self.core.roster.members[row.owner]
    local util = self.core.platform.api.ChatFrameUtil
    if member and member.target and util and type(util.SendTell) == "function" then
        specs[#specs + 1] = {
            #specs == 0 and "primary" or "secondary",
            L.groupsWhisper,
            function()
                self.core.platform:read(util.SendTell, member.target)
            end,
            entry.reason ~= "signalPvpMismatch" and entry.reason ~= "signalLevelLow",
        }
    end
    return specs
end

function View:drawCard(control, entry, at)
    local row = entry.row
    local category = Model.category(row)
    local member = self.core.roster.members[row.owner]
    local warning = L.signalShortWarning[entry.reason]
    Theme.setText(control.category, (entry.own and L.signalOwn or L.groupsKindNames[category]):upper())
    local state, stateColor = self:cardState(entry, at)
    Theme.setText(control.timing, state)
    control.timing:SetTextColor(unpack(warning and dim or stateColor))
    Theme.setText(control.title, Widgets.display(self.service:label(row)))
    local author = authorLine(member, entry.own)
    if row.copy then
        author = L.signalListRow:format(author, L.signalCopy)
    end
    Theme.setText(control.subtitle, author)
    local meta = self:metaLine(row)
    if warning then
        meta = meta ~= "" and L.signalListRow:format(meta, warning) or warning
    end
    Theme.setText(control.meta, meta)
    control.title:SetTextColor(unpack(warning and dim or colors.text))
    control.meta:SetTextColor(unpack(warning and dim or colors.muted))
    control.accent:SetColorTexture(
        unpack(entry.own and colors.frameOuter or accents[category] or colors.gold)
    )
    control.fill:SetColorTexture(unpack(warning and dimBackground or colors.surface))
    control.tooltip = self:warning(entry)
end

function View:refreshBoard(at)
    local entries = ordered(self.service:board(at), self.kind)
    local width = self.grid:GetWidth() or 0
    local height = self.grid:GetHeight() or 0
    -- Before the first layout pass, estimate the grid from the window.
    if width <= 0 then
        width = self.pane:GetWidth() or (self.frame:GetWidth() or 1120) - Theme.sizes.contentLeft - 22
    end
    if height <= 0 then
        height = (self.pane:GetHeight() or (self.frame:GetHeight() or 720) - Theme.sizes.contentTop - 18) - 44
    end
    local columns = math.max(1, math.floor((width + cardGap) / (minimumCard + cardGap)))
    local function perPage(room)
        local rows = math.max(1, math.floor((room + cardGap) / (cardHeight + cardGap)))
        return math.min(maxCards, rows * columns)
    end
    local size = perPage(height)
    if #entries > size then
        size = perPage(height - compact - 10)
    end
    local pages = math.max(1, math.ceil(#entries / size))
    self.page = math.max(1, math.min(self.page, pages))
    selectKind(self.filters, self.kind or "all")
    Theme.setText(self.empty, #entries == 0 and L.signalEmpty or "")
    self.back:SetShown(pages > 1)
    self.forward:SetShown(pages > 1)
    self.back:SetEnabled(self.page > 1)
    self.forward:SetEnabled(self.page < pages)
    self.pageText:SetText(pages > 1 and L.membersPage:format(self.page, pages) or "")
    local cardWidth = math.floor((width - (columns - 1) * cardGap) / columns)
    local first = (self.page - 1) * size
    for index, control in ipairs(self.cards) do
        local entry = index <= size and entries[first + index] or nil
        control.entry = entry
        control:SetShown(entry ~= nil)
        if entry then
            local column, line = (index - 1) % columns, math.floor((index - 1) / columns)
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", column * (cardWidth + cardGap), -line * (cardHeight + cardGap))
            control:SetWidth(cardWidth)
            self:drawCard(control, entry, at)
            setActions(control, self:cardActions(entry))
        end
    end
end

-- The preview card of the search being drafted, as the guild will see it.
function View:refreshPreview()
    local input, category = self.input, self.draftCategory
    local platform = self.core.platform
    local control = self.previewCard
    local title
    if category == "dungeon" then
        local activity = input.activity and addon.SignalReader.activity(platform, input.activity)
        title = activity and activity.name
    elseif category == "help" then
        title = input.questNames[input.quests[1]]
    elseif category == "questing" then
        local map = platform.api.C_Map
        title = Catalog.zoneName(platform, map and platform:read(map.GetBestMapForUnit, "player"))
    elseif input.activity then
        title = L.signalPvpActivities[input.activity]
        if input.zoneName then
            title = L.signalListRow:format(title, input.zoneName)
        end
    end
    Theme.setText(control.category, L.groupsKindNames[category]:upper())
    Theme.setText(control.timing, input.planned and L.signalSchedule or L.signalNow)
    Theme.setText(control.title, Widgets.display(title or L.groupsKindNames[category]))
    Theme.setText(control.subtitle, authorLine(self.core.roster.members[self.core.character], true))
    local parts = {}
    if category == "dungeon" and input.roles > 0 then
        parts[1] = L.groupsSeeking:format(roleNames(input.roles))
    end
    if #input.quests > 0 and category ~= "help" then
        parts[#parts + 1] = L.groupsQuestCount:format(#input.quests)
    end
    Theme.setText(control.meta, table.concat(parts, " · "))
    control.accent:SetColorTexture(unpack(accents[category] or colors.gold))
    setActions(control, {})
    control:SetHeight(cardHeight - 42)
end

function View:refreshForm()
    local input, category = self.input, self.draftCategory
    local dungeon, help, pvp = category == "dungeon", category == "help", input.kind == "pvp"
    local questing = category == "questing"
    selectKind(self.formTabs, category)
    Theme.setText(self.publishButton, L.signalPublish[category])
    fit(self.publishButton, 150)
    self.formInfo:SetShown(questing)
    self.dungeonDraft.pane:SetShown(dungeon)
    if dungeon then
        self.dungeonDraft:refresh(input)
    end
    self.pvpDraft.pane:SetShown(pvp)
    if pvp then
        self.pvpDraft:refresh(input, category)
    end
    self.helpCaption:SetShown(help)
    self.selectHelp:SetShown(help)
    self.selectHelp:SetText(Widgets.display(input.questNames[input.quests[1]] or L.signalChooseHelp))
    self.scheduleToggle:SetShown(not questing)
    self.scheduleToggle:SetChecked(input.planned == true)
    self.departure.frame:SetShown(input.planned == true)
    if self.arrangedCategory ~= category then
        self.arrangedCategory = category
        self.arrangeForm()
        self.fieldsScroll:SetVerticalScroll(0)
    end
    self:refreshPreview()
end

function View:refreshDetails(row, at)
    local member = self.core.roster.members[row.owner]
    local own = row.owner == self.core.character
    local context = row.kind == "questing" and self.service:questContext(at) or { quests = {} }
    local reason = not own and Model.relevance(row, self.service:level(), context) or nil
    local lines = {}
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
            lines[#lines + 1] = "• "
                .. (
                    Catalog.questName(self.core.platform, id)
                    or addon.GameNames.quest(id, row.questNames[index])
                )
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
    local title = Widgets.display(self.service:label(row))
    Theme.setTrail(self.detailBack, title)
    Theme.setText(self.detailTitle, title)
    Theme.setText(self.detailPanel.count, self.service:timing(row, at))
    Theme.setText(self.detailAuthor, authorLine(member, own))
    self.detailContent:SetWidth(
        math.max(1, self.scroll:GetWidth() or self.frame:GetWidth() - Theme.sizes.contentLeft - 76)
    )
    Theme.setText(self.detailBody, text)
    local contentHeight = math.max(1, self.detailBody:GetStringHeight() + 10)
    self.detailContent:SetHeight(contentHeight)
    local bar = self.scroll.ScrollBar
    if type(bar) == "table" and type(bar.SetShown) == "function" then
        bar:SetShown(contentHeight > (self.scroll:GetHeight() or 0))
    end
    self.target = member.target
    self.moderating = not own and not row.copy and self.service:canModerate(self.core.character)
    self.withdraw:SetShown(own or self.moderating)
    Theme.setText(self.withdraw, self.moderating and L.signalModerate or L.signalWithdraw)
    local interest = row.kind == "dungeon" and not row.copy and not own
    -- A moderator's button sits beside the interest button it would cover.
    self.withdraw:ClearAllPoints()
    self.withdraw:SetPoint("BOTTOMLEFT", interest and self.moderating and 170 or 0, 0)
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
