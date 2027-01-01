local _, addon = ...
-- The form of a new search on the page Gruppi: what to do as four tiles, the
-- fields of each kind, the departure and, beside them, the search as the guild
-- will see it.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Catalog, Parts = addon.SignalModel, addon.NameCatalog, addon.GroupParts
local View = addon.GroupsView
local ui = View.ui
local label, action, fit, kindIcons = ui.label, ui.action, ui.fit, ui.kindIcons
local colors, compact = Theme.colors, Theme.sizes.compactButton
local cardHeight, bandHeight, previewWidth = 178, 54, 310

-- The search as a card, for the preview of the form: the picture with kind,
-- state and title, who is looking, the places and one meta line.
local function card(parent, core, onClick)
    local control = Theme.surface(parent, onClick)
    control:SetHeight(cardHeight)
    Theme.roundSurface(control)
    control.band = Parts.band(control, core, 0.3)
    control.band:SetPoint("TOPLEFT")
    control.band:SetPoint("TOPRIGHT")
    control.band:SetHeight(bandHeight)
    local top = control.band.top
    control.kindIcon = Theme.icon(top, "groups", 14, colors.goldTitle)
    control.kindIcon:SetPoint("TOPLEFT", 12, -8)
    control.category = label(top, 31, -9, colors.goldTitle, "meta")
    control.timing = Theme.text(top, "meta", colors.successText)
    control.timing:SetPoint("TOPRIGHT", -14, -10)
    control.timing:SetJustifyH("RIGHT")
    control.timing:SetWordWrap(false)
    -- A dark plate keeps the state readable over a bright picture.
    local plate = CreateFrame("Frame", nil, control.band)
    plate:SetFrameLevel((top:GetFrameLevel() or 1) - 1)
    plate:SetPoint("TOPLEFT", control.timing, "TOPLEFT", -7, 4)
    plate:SetPoint("BOTTOMRIGHT", control.timing, "BOTTOMRIGHT", 7, -4)
    Theme.roundGround(plate, Theme.hex("#0A0F0D", 0.72), 20)
    control.title = label(top, 12, -28, colors.goldBright, "panel")
    control.title:SetPoint("RIGHT", -12, 0)
    control.title:SetWordWrap(false)
    control.slots = Parts.slots(control, 22)
    control.slots:SetPoint("TOPRIGHT", -12, -(bandHeight + 9))
    control.subtitle = label(control, 12, -(bandHeight + 13), colors.secondary, "meta")
    control.subtitle:SetWordWrap(false)
    control.meta = label(control, 12, -(bandHeight + 37), colors.muted, "meta")
    control.meta:SetPoint("RIGHT", -12, 0)
    control.meta:SetWordWrap(false)
    control.star = Theme.icon(control, "diamond", 12, colors.successText)
    control.star:SetPoint("TOPLEFT", 12, -(bandHeight + 58))
    control.needs = label(control, 29, -(bandHeight + 57), colors.successText, "meta")
    control.needs:SetPoint("RIGHT", -12, 0)
    control.needs:SetWordWrap(false)
    -- The frame is drawn over the picture.
    local frame = CreateFrame("Frame", nil, control)
    frame:SetAllPoints()
    frame:SetFrameLevel((control:GetFrameLevel() or 1) + 6)
    control.edges = Theme.roundLine(frame, colors.panelEdge)
    return control
end

-- The first question of the form: what to do, as four picture-like tiles.
local tileHeight = 50
local function kindTiles(parent, onSelect)
    local group = CreateFrame("Frame", nil, parent)
    group:SetHeight(tileHeight)
    group.tiles = {}
    for index, kind in ipairs(Model.categories) do
        local tile = Theme.surface(group, function()
            onSelect(kind)
        end)
        tile.kindKey = kind
        tile:SetHeight(tileHeight)
        Theme.roundSurface(tile, colors.panelEdge)
        tile.icon = Theme.icon(tile, kindIcons[kind], 20, colors.gold)
        tile.icon:SetPoint("LEFT", 10, 0)
        tile.label = Theme.text(tile, "meta")
        tile.label:SetPoint("LEFT", tile.icon, "RIGHT", 8, 0)
        tile.label:SetPoint("RIGHT", -6, 0)
        tile.label:SetWordWrap(true)
        tile:SetFontString(tile.label)
        tile:SetText(L.signalKinds[kind])
        Theme.hint(tile, function()
            return L.signalKinds[kind], { L.signalKindInfo[kind] }
        end)
        group.tiles[index] = tile
    end
    function group.arrange(_, width)
        local columns = width >= 480 and 4 or 2
        local tall = columns == 4 and tileHeight or 32
        local size = (width - (columns - 1) * 6) / columns
        for index, tile in ipairs(group.tiles) do
            local column, line = (index - 1) % columns, math.floor((index - 1) / columns)
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT", column * (size + 6), -line * (tall + 6))
            tile:SetSize(size, tall)
        end
        local lines = math.ceil(#group.tiles / columns)
        group:SetSize(width, lines * (tall + 6) - 6)
        return group:GetHeight()
    end
    function group.select(_, kind)
        for _, tile in ipairs(group.tiles) do
            local selected = tile.kindKey == kind
            tile.selected = selected
            tile.fill:SetColorTexture(unpack(selected and colors.selected or colors.surface))
            Theme.setOutline(tile.edges, selected and colors.selectedEdge or colors.panelEdge)
            tile.label:SetTextColor(unpack(selected and colors.selectedText or colors.secondary))
        end
    end
    return group
end

-- The search as the guild will see it, on the right of the form.
function View:buildPreview()
    local preview = Theme.panel(self.form, L.groupsPreview)
    preview:SetPoint("TOPRIGHT", 0, -34)
    preview:SetPoint("BOTTOMRIGHT", 0, 0)
    preview:SetWidth(previewWidth)
    self.preview = preview
    self.previewCard = card(preview.body, self.core, nil)
    self.previewCard:EnableMouse(false)
    self.previewCard:SetPoint("TOPLEFT", 0, 0)
    self.previewCard:SetPoint("TOPRIGHT", 0, 0)
    self.audience = Theme.text(preview.body, "meta", colors.text)
    self.audience:SetPoint("BOTTOMLEFT", 24, 2)
    self.audience:SetPoint("BOTTOMRIGHT", 0, 2)
    self.audience:SetWordWrap(true)
    local bell = Theme.icon(preview.body, "notifications", 16, colors.gold)
    bell:SetPoint("BOTTOMLEFT", 0, 2)
    self.previewNeedsTitle = Theme.text(preview.body, "panel", colors.goldTitle)
    self.previewNeedsTitle:SetText(L.groupsForYou)
    self.previewNeeds = Parts.needsBlock(preview.body)
end

-- The fields of each kind scroll when the window is short.
function View:buildFields(body)
    local scroll = CreateFrame("ScrollFrame", nil, body, "UIPanelScrollFrameTemplate")
    local fields = CreateFrame("Frame", nil, scroll)
    fields:SetSize(1, 1)
    scroll:SetScrollChild(fields)
    self.fieldsScroll, self.fields = scroll, fields
    self.formInfo = label(fields, 0, 0, colors.secondary, "body")
    self.formInfo:SetPoint("TOPRIGHT", 0, 0)
    self.formInfo:SetText(L.groupsQuestingInfo)
    self.dungeonDraft = addon.DungeonDraftView.new(self, fields)
    self.pvpDraft = addon.PvpDraftView.new(self, fields)
    self.helpCaption = Theme.caption(fields, L.groupsQuest)
    self.helpCaption:SetPoint("TOPLEFT", 0, 0)
    self.selectHelp = action(fields, "secondary", L.signalChooseHelp, 290, function()
        self:pickQuests()
    end)
    self.selectHelp:SetPoint("TOPLEFT", 0, -18)
    self.selectHelp:SetPoint("RIGHT", 0, 0)
end

-- The height the fields of the draft ask for, and the least they can do with.
local function fieldsHeight(self)
    if self.draftCategory == "dungeon" then
        return self.dungeonDraft:fullHeight(), addon.DungeonDraftView.height
    end
    local height = self.draftCategory == "battleground" and addon.PvpDraftView.height or 60
    return height, height
end

--- Gives the fields their room under the tiles. The departure, the message and
--- the button follow the last field; when the fields scroll they stay at the
--- bottom.
function View:arrangeForm()
    local scroll, fields, foot = self.fieldsScroll, self.fields, self.formFoot
    local body = scroll:GetParent()
    local width = body:GetWidth() or 0
    if width <= 0 then
        return
    end
    local top = self.formTabs:arrange(width) + 10
    -- The departure and the message take their own line only when used.
    local bottom = Theme.sizes.button
    if self.input and self.input.planned and self.draftCategory ~= "questing" then
        bottom = bottom + compact + 6
    end
    self.formStatus:SetPoint("BOTTOMLEFT", 0, bottom + 10)
    self.formStatus:SetPoint("BOTTOMRIGHT", 0, bottom + 10)
    if self.message then
        bottom = bottom + 20
    end
    local full, least = fieldsHeight(self)
    local room = math.max(1, (body:GetHeight() or 0) - top - bottom - 10)
    self.scrolling = least > room
    local height = math.min(full, room)
    local inner = math.max(1, width - (self.scrolling and 20 or 0))
    scroll:SetPoint("TOPLEFT", 0, -top)
    scroll:SetSize(inner, height)
    fields:SetSize(inner, math.max(least, height))
    foot:SetHeight(bottom)
    foot:SetPoint("TOPLEFT", 0, -(top + height + 10))
    foot:SetPoint("TOPRIGHT", 0, -(top + height + 10))
    local bar = scroll.ScrollBar
    if type(bar) == "table" and type(bar.SetShown) == "function" then
        bar:SetShown(self.scrolling)
    end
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
    local panel = Theme.panel(form, L.groupsKind)
    panel:SetPoint("TOPLEFT", 0, -34)
    panel:SetPoint("BOTTOMLEFT", 0, 0)
    self:buildPreview()
    local body = panel.body
    self.formTabs = kindTiles(body, function(kind)
        if self.draftCategory ~= kind then
            self:begin(kind)
        end
    end)
    self.formTabs:SetPoint("TOPLEFT", 0, 0)
    self:buildFields(body)
    panel:SetPoint("BOTTOMRIGHT", -(previewWidth + Theme.sizes.gap), 0)

    local foot = CreateFrame("Frame", nil, body)
    self.formFoot = foot
    self.scheduleToggle = Widgets.checkbox(foot, L.signalSchedule, 139, function(checked)
        self.input.planned = checked
        self:refreshForm()
    end)
    self.scheduleToggle:SetPoint("BOTTOMLEFT", 0, 9)
    self.departure = self.dates:field(foot, 150, 0, true)
    self.departure.frame:ClearAllPoints()
    self.departure.frame:SetPoint("BOTTOMLEFT", 0, Theme.sizes.button + 8)
    self.formStatus = Theme.text(foot, "meta", colors.gold)
    self.formStatus:SetWordWrap(false)
    self.publishButton = Theme.actionButton(foot, "primary", "", 170, function()
        self:publish()
    end)
    self.publishButton:SetPoint("BOTTOMRIGHT", 0, 0)
    -- The size handlers come last: reading any size (the hour menu does it
    -- while it is made) lets the client run them at once.
    local function arrange()
        self:arrangeForm()
    end
    body:HookScript("OnSizeChanged", arrange)
    local function split(_, width)
        local wide = (width or 0) >= 640
        self.preview:SetShown(wide)
        panel:SetPoint("BOTTOMRIGHT", wide and -(previewWidth + Theme.sizes.gap) or 0, 0)
        arrange()
    end
    form:HookScript("OnSizeChanged", split)
    -- A form already laid out gets no event for the size it has.
    if (form:GetWidth() or 0) > 0 then
        split(form, form:GetWidth())
    end
end

function View:begin(category, dungeon)
    local now = self.core.platform:serverTime()
    if not now then
        return
    end
    self:need("form")
    self.screen, self.message, self.draftCategory = "form", nil, category
    self.input = {
        kind = category == "battleground" and "pvp" or category,
        quests = {},
        questNames = {},
        roles = category == "dungeon" and self.service:myRoles() or 0,
    }
    if category == "dungeon" and dungeon then
        addon.DungeonDraftView.select(self, dungeon)
    end
    self.departure:set(addon.DatePicker.upcoming(now))
    self:refresh()
end

function View:pickQuests()
    local input = self.input
    local activity
    if input.kind ~= "help" then
        activity = input.activity and addon.SignalReader.activity(self.core.platform, input.activity)
        if not activity then
            return
        end
    end
    self.message = nil
    self.questChoice = self.questChoice
        or addon.GroupQuestsView.new(self.pane, self.core, function()
            self:refresh()
        end)
    self.questChoice:open(input, activity)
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

-- The draft in the shape of a signal, for the preview card and the count of
-- members it would reach.
function View:draftRow()
    local input, category = self.input, self.draftCategory
    local platform, level = self.core.platform, self.service:level() or 0
    local row = {
        kind = input.kind,
        owner = self.core.character,
        level = level,
        activity = input.activity or 0,
        activityName = "",
        zone = 0,
        minimum = 0,
        low = 0,
        high = 100,
        quests = input.quests,
        questNames = {},
        roles = input.roles,
        xp = input.xp == true,
        loot = input.loot == true,
        start = 0,
        created = 0,
    }
    local title
    if category == "dungeon" then
        local activity = input.activity and addon.SignalReader.activity(platform, input.activity)
        if activity then
            title = activity.name
            row.minimum, row.low, row.high = activity.minimum, activity.low, activity.high
        end
    elseif category == "help" then
        title = input.questNames[input.quests[1]]
        if title then
            local _, minimum = addon.SignalReader.helpQuest(platform, input.quests[1], level)
            row.minimum, row.low = minimum or 0, minimum or 0
        end
    elseif category == "questing" then
        row.zone = addon.SignalReader.zone(platform)
        title = Catalog.zoneName(platform, row.zone)
    elseif input.activity then
        title = L.signalPvpActivities[input.activity]
        local low, high = Model.bracket(input.activity, level)
        row.minimum, row.low, row.high = low or 0, low or 0, high or 0
    end
    return row, title
end

-- The search as the guild will see it, what the player finds there and who
-- will be told.
function View:refreshPreview()
    local input, category = self.input, self.draftCategory
    local control, at = self.previewCard, self.core.platform:serverTime()
    local row, title = self:draftRow()
    local subject = ("%s:%s:%s"):format(category, tostring(input.activity), tostring(input.quests[1]))
    control.band:show(
        category == "dungeon" and tostring(input.activity) or subject,
        Parts.subject(self.core, row)
    )
    Theme.setIcon(control.kindIcon, kindIcons[category], colors.goldTitle)
    Theme.setText(control.category, L.signalKinds[category])
    Theme.setText(control.timing, input.planned and L.signalSchedule or L.signalNow)
    Theme.setText(control.title, Widgets.display(title or L.groupsNotChosen))
    control.title:SetTextColor(unpack(title and colors.goldBright or colors.muted))
    Theme.setText(control.subtitle, Parts.author(self.core.roster.members[self.core.character], true))
    local dungeon = category == "dungeon"
    control.slots:SetShown(dungeon)
    control.subtitle:SetPoint(
        "RIGHT",
        dungeon and control.slots or control,
        dungeon and "LEFT" or "RIGHT",
        dungeon and -8 or -12,
        0
    )
    if dungeon then
        control.slots:set((Model.seat({ { roles = input.roles, name = L.groupsYou } })))
    end
    if category == "questing" then
        Theme.setText(control.meta, "")
    else
        Theme.setText(control.meta, title and self:metaLine(row) or "")
    end
    Theme.setText(control.needs, "")
    control.star:Hide()
    control:SetHeight(bandHeight + 62)
    local needs = dungeon and title and at and self.service.needs:of(row, at)
    self.previewNeedsTitle:SetShown(needs and true or false)
    self.previewNeeds:SetShown(needs and true or false)
    if needs then
        local top = bandHeight + 62 + 16
        self.previewNeedsTitle:SetPoint("TOPLEFT", 0, -top)
        self.previewNeeds:SetPoint("TOPLEFT", 0, -(top + 24))
        self.previewNeeds:SetPoint("TOPRIGHT", 0, -(top + 24))
        -- Fewer lines on a low window, so the last row stays free.
        local room = (self.preview.body:GetHeight() or 400) - top - 24 - 44
        for limit = 4, 1, -1 do
            if self.previewNeeds:set(needs, limit) <= room then
                break
            end
        end
    end
    local count = title and category ~= "questing" and self.service:audience(row)
    Theme.setText(
        self.audience,
        category == "questing" and L.signalQuestingInfo
            or not count and L.groupsAudiencePick
            or count == 0 and L.groupsAudienceNone
            or count == 1 and L.groupsAudienceOne
            or L.groupsAudience:format(count)
    )
end

function View:refreshForm()
    local input, category = self.input, self.draftCategory
    local dungeon, help, pvp = category == "dungeon", category == "help", input.kind == "pvp"
    local questing = category == "questing"
    self.formTabs:select(category)
    Theme.setText(self.publishButton, L.signalPublish[category])
    fit(self.publishButton, 150)
    self.formInfo:SetShown(questing)
    self.dungeonDraft.pane:SetShown(dungeon)
    if dungeon then
        self.dungeonDraft:refresh(input)
    end
    self.pvpDraft.pane:SetShown(pvp)
    if pvp then
        self.pvpDraft:refresh(input)
    end
    self.helpCaption:SetShown(help)
    self.selectHelp:SetShown(help)
    self.selectHelp:SetText(Widgets.display(input.questNames[input.quests[1]] or L.signalChooseHelp))
    self.scheduleToggle:SetShown(not questing)
    self.scheduleToggle:SetChecked(input.planned == true)
    self.departure.frame:SetShown(input.planned == true)
    local layout = ("%s:%d:%s:%s"):format(
        category,
        (fieldsHeight(self)),
        tostring(input.planned == true),
        tostring(self.message ~= nil)
    )
    if self.arrangedLayout ~= layout then
        self.arrangedLayout = layout
        self:arrangeForm()
        if self.arrangedCategory ~= category then
            self.arrangedCategory = category
            self.fieldsScroll:SetVerticalScroll(0)
        end
    end
    self:refreshPreview()
end
