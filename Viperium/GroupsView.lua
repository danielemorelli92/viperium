local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Catalog, Picker = addon.SignalModel, addon.NameCatalog, addon.NamePicker
local Parts = addon.GroupParts
local View = {}
View.__index = View
addon.GroupsView = View

local colors = Theme.colors
local dim = { 0.63, 0.65, 0.64, 1 }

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

-- Board cards: the picture of what is searched, who is looking, the places
-- of the group and what the player would find there.
local cardHeight, cardGap, minimumCard, previewWidth = 178, 12, 370, 310
local bandHeight, suggestionHeight = 54, 104
local maxCards, maxSuggestions = 12, 3
local kindIcons = { questing = "quest", help = "help", dungeon = "dungeon", battleground = "tournaments" }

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

-- Entries of the chosen kind, or all of them grouped in category order. The
-- player's own search leads, then the ones that matter to the player.
local function ordered(entries, kind, weight)
    local buckets, position = {}, {}
    for index, entry in ipairs(entries) do
        local category = Model.category(entry.row)
        buckets[category] = buckets[category] or {}
        table.insert(buckets[category], entry)
        position[entry] = index
    end
    local list = {}
    for _, category in ipairs(Model.categories) do
        local bucket = (not kind or kind == category) and buckets[category] or {}
        table.sort(bucket, function(a, b)
            local first, second = weight(a), weight(b)
            if first ~= second then
                return first > second
            end
            return position[a] < position[b]
        end)
        for _, entry in ipairs(bucket) do
            list[#list + 1] = entry
        end
    end
    return list
end

-- One card: the picture with kind, state and title, who is looking and the
-- places, one meta line, what the player needs there and the next steps.
local function card(parent, core, onClick)
    local control = Theme.surface(parent, onClick)
    control:SetHeight(cardHeight)
    control.lip:Hide()
    control.edge:Hide()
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
    local plate = Theme.rectangle(top, Theme.hex("#0A0F0D", 0.72), "BORDER")
    plate:SetPoint("TOPLEFT", control.timing, "TOPLEFT", -7, 4)
    plate:SetPoint("BOTTOMRIGHT", control.timing, "BOTTOMRIGHT", 7, -4)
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
    control.actions = {}
    for index = 1, 2 do
        local button = action(control, index == 1 and "primary" or "secondary", "", 96, function(self)
            if self.run then
                self.run()
            end
        end)
        button:SetPoint("BOTTOMLEFT", 12 + (index - 1) * 110, 10)
        button:Hide()
        control.actions[index] = button
    end
    -- The frame is drawn over the picture.
    local frame = CreateFrame("Frame", nil, control)
    frame:SetAllPoints()
    frame:SetFrameLevel((control:GetFrameLevel() or 1) + 6)
    control.edges = Theme.outline(frame, colors.panelEdge)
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
    local x = 12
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
            button:SetPoint("BOTTOMLEFT", x, 10)
            x = x + button:GetWidth() + 8
        end
    end
end

-- A dungeon worth going to, with the search one click away.
local function suggestionCard(parent, core, onClick)
    local control = CreateFrame("Button", nil, parent)
    control:SetHeight(suggestionHeight)
    control:SetScript("OnClick", function()
        onClick(control.activity)
    end)
    control.band = Parts.band(control, core, 0.45)
    control.band:SetAllPoints()
    local top = control.band.top
    control.edges = Theme.outline(top, colors.frame)
    control.title = label(top, 12, -10, colors.goldBright, "panel")
    control.title:SetPoint("RIGHT", -10, 0)
    control.title:SetWordWrap(false)
    control.needs = label(top, 12, -32, colors.successText, "meta")
    control.needs:SetPoint("RIGHT", -10, 0)
    control.needs:SetWordWrap(true)
    control.find = Theme.text(top, "meta", colors.goldTitle)
    control.find:SetPoint("BOTTOMLEFT", 12, 10)
    control.find:SetText(L.groupsSuggestedFind .. " ›")
    local hover = Theme.rectangle(top, colors.hover, "ARTWORK")
    hover:SetAllPoints()
    hover:Hide()
    control:SetScript("OnEnter", function()
        hover:Show()
    end)
    control:SetScript("OnLeave", function()
        hover:Hide()
    end)
    return control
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
local function kindChoices(parent, onSelect)
    local keys, captions = { "all" }, { L.signalAll }
    for _, kind in ipairs(Model.categories) do
        keys[#keys + 1], captions[#captions + 1] = kind, L.signalKinds[kind]
    end
    local group = Theme.choices(parent, captions, function(index)
        onSelect(keys[index])
    end, true, compact)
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
        tile.lip:Hide()
        tile.edge:Hide()
        tile.edges = Theme.outline(tile, colors.panelEdge)
        tile.icon = Theme.icon(tile, kindIcons[kind], 20, colors.gold)
        tile.icon:SetPoint("LEFT", 10, 0)
        tile.label = Theme.text(tile, "meta")
        tile.label:SetPoint("LEFT", tile.icon, "RIGHT", 8, 0)
        tile.label:SetPoint("RIGHT", -6, 0)
        tile.label:SetWordWrap(true)
        tile:SetFontString(tile.label)
        tile:SetText(L.signalKinds[kind])
        tile:SetScript("OnEnter", function(owner)
            Theme.showTooltip(owner, L.signalKinds[kind], { L.signalKindInfo[kind] })
        end)
        tile:SetScript("OnLeave", Theme.hideTooltip)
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

function View:buildBoard()
    local pane = CreateFrame("Frame", nil, self.pane)
    pane:SetAllPoints()
    self.board = pane
    self.filters = kindChoices(pane, function(kind)
        self.kind, self.page = kind ~= "all" and kind or nil, 1
        self:refresh()
    end)
    self.create = action(pane, "primary", L.signalNew, 150, function()
        self:begin(self.kind or "dungeon")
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
        for _, button in ipairs(self.filters.buttons) do
            Theme.buttonFont(button, width < 620 and "meta" or "body")
        end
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
    -- Nobody looking: say so with the way to start.
    self.emptyPanel = Theme.plate(self.grid)
    self.emptyPanel:SetPoint("TOPLEFT")
    self.emptyPanel:SetPoint("TOPRIGHT")
    self.emptyPanel:SetHeight(96)
    local emptyIcon = Theme.icon(self.emptyPanel, "groups", 34, colors.gold)
    emptyIcon:SetPoint("LEFT", 22, 0)
    self.empty = label(self.emptyPanel, 74, -28, colors.text)
    self.empty:SetPoint("RIGHT", -16, 0)
    self.emptyHint = label(self.emptyPanel, 74, -52, colors.muted, "meta")
    self.emptyHint:SetPoint("RIGHT", -16, 0)
    self.emptyHint:SetText(L.groupsEmptyHint)
    self.suggestedTitle = Theme.text(self.grid, "panel", colors.goldTitle)
    self.suggestedTitle:SetText(L.groupsSuggested)
    self.suggestions = {}
    for index = 1, maxSuggestions do
        self.suggestions[index] = suggestionCard(self.grid, self.core, function(activity)
            self:begin("dungeon", activity)
        end)
        self.suggestions[index]:Hide()
    end
    for index = 1, maxCards do
        self.cards[index] = card(self.grid, self.core, function(control)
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
    -- The page holds as many cards as the grid fits. Set last: the client
    -- may run it at the next size read, and it needs every control above.
    self.grid:SetScript("OnSizeChanged", function()
        local at = self.core.platform:serverTime()
        if at and pane:IsShown() and self.service:ready() then
            self:refreshBoard(at)
        end
    end)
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
    self.formPanel = panel
    local preview = Theme.panel(form, L.groupsPreview)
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
    local body = panel.body
    self.formTabs = kindTiles(body, function(kind)
        if self.draftCategory ~= kind then
            self:begin(kind)
        end
    end)
    self.formTabs:SetPoint("TOPLEFT", 0, 0)
    -- The fields of each kind scroll when the window is short.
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
    local function arrange()
        local width = body:GetWidth() or 0
        if width <= 0 then
            return
        end
        local height = self.formTabs:arrange(width)
        scroll:SetPoint("TOPLEFT", 0, -height - 10)
        -- The departure and the message take their own line only when used.
        local bottom = Theme.sizes.button + 10
        if self.input and self.input.planned and self.draftCategory ~= "questing" then
            bottom = bottom + compact + 6
        end
        self.formStatus:SetPoint("BOTTOMLEFT", 0, bottom)
        self.formStatus:SetPoint("BOTTOMRIGHT", 0, bottom)
        if self.message then
            bottom = bottom + 20
        end
        scroll:SetPoint("BOTTOMRIGHT", self.scrolling and -20 or 0, bottom)
        local inner = math.max(1, (scroll:GetWidth() or width))
        fields:SetWidth(inner)
        local natural = self.draftCategory == "dungeon" and addon.DungeonDraftView.height
            or self.draftCategory == "battleground" and addon.PvpDraftView.height
            or 60
        local room = scroll:GetHeight() or 0
        fields:SetHeight(math.max(natural, room))
        local bar = scroll.ScrollBar
        if type(bar) == "table" and type(bar.SetShown) == "function" then
            bar:SetShown(natural > room)
        end
        if self.scrolling ~= (natural > room) then
            self.scrolling = natural > room
            scroll:SetPoint("BOTTOMRIGHT", self.scrolling and -20 or 0, bottom)
            fields:SetWidth(math.max(1, width - (self.scrolling and 20 or 0)))
        end
    end
    self.arrangeForm = arrange
    panel:SetPoint("BOTTOMRIGHT", -(previewWidth + Theme.sizes.gap), 0)

    self.scheduleToggle = Widgets.checkbox(body, L.signalSchedule, 139, function(checked)
        self.input.planned = checked
        self:refreshForm()
    end)
    self.scheduleToggle:SetPoint("BOTTOMLEFT", 0, 9)
    self.departure = self.dates:field(body, 150, 0, true)
    self.departure.frame:ClearAllPoints()
    self.departure.frame:SetPoint("BOTTOMLEFT", 0, Theme.sizes.button + 8)
    self.formStatus = Theme.text(body, "meta", colors.gold)
    self.formStatus:SetWordWrap(false)
    self.publishButton = Theme.actionButton(body, "primary", "", 170, function()
        self:publish()
    end)
    self.publishButton:SetPoint("BOTTOMRIGHT", 0, 0)
    -- The size handlers come last: reading any size (the hour menu does it
    -- while it is made) lets the client run them at once.
    body:HookScript("OnSizeChanged", arrange)
    scroll:HookScript("OnSizeChanged", arrange)
    local function split(_, width)
        local wide = (width or 0) >= 640
        preview:SetShown(wide)
        panel:SetPoint("BOTTOMRIGHT", wide and -(previewWidth + Theme.sizes.gap) or 0, 0)
        arrange()
    end
    form:HookScript("OnSizeChanged", split)
    -- A form already laid out gets no event for the size it has.
    if (form:GetWidth() or 0) > 0 then
        split(form, form:GetWidth())
    end
end

local detailBanner, maxOthers = 108, 8

function View:buildDetails()
    local pane = CreateFrame("Frame", nil, self.pane)
    pane:SetAllPoints()
    self.details = pane
    self.detailBack = Theme.backLink(pane, L.calendarBack, function()
        self:open()
    end)
    self.detailBack:SetPoint("TOPLEFT", 0, 0)
    local band = Parts.band(pane, self.core)
    band:SetPoint("TOPLEFT", 0, -34)
    band:SetPoint("TOPRIGHT", 0, -34)
    band:SetHeight(detailBanner)
    self.detailBand = band
    Theme.outline(band.top, colors.frame)
    self.detailKindIcon = Theme.icon(band.top, "groups", 16, colors.goldTitle)
    self.detailKindIcon:SetPoint("TOPLEFT", 16, -14)
    self.detailKind = label(band.top, 38, -15, colors.goldTitle, "meta")
    self.detailTitle = label(band.top, 16, -36, colors.goldBright, "page")
    self.detailTitle:SetPoint("RIGHT", -16, 0)
    self.detailTitle:SetWordWrap(false)
    self.detailAuthor = label(band.top, 16, -72, colors.secondary)
    self.detailAuthor:SetWordWrap(false)
    self.detailTiming = Theme.text(band.top, "body", colors.successText)
    self.detailTiming:SetPoint("BOTTOMRIGHT", -16, 19)
    self.detailAuthor:SetPoint("RIGHT", self.detailTiming, "LEFT", -10, 0)

    local scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -(34 + detailBanner + Theme.sizes.gap))
    scroll:SetPoint("BOTTOMRIGHT", -20, compact + 12)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.scroll, self.detailContent = scroll, content

    local group = Theme.panel(content, L.groupsComposition)
    self.groupPanel = group
    self.places, self.others = {}, {}
    local function personRow()
        local row = Parts.personRow(group.body, self.core, function(status)
            self.message = status
            self:refresh()
        end)
        row:Hide()
        return row
    end
    for index = 1, #Parts.places do
        self.places[index] = personRow()
    end
    for index = 1, maxOthers do
        self.others[index] = personRow()
    end
    self.othersTitle = Theme.text(group.body, "meta", colors.goldTitle)
    self.roleTitle = Theme.text(group.body, "meta", colors.goldTitle)
    self.roleTitle:SetText(L.signalOfferedRoles)
    self.roleChoice = Parts.roleChoice(group.body, 32, function(mask)
        self.service:chooseRoles(mask)
        if self.interested then
            self.message = self.service:setInterest(self.key, true, mask)
        end
        self:refresh()
    end)
    self.needsPanel = Theme.panel(content, L.groupsForYou)
    self.needsBlock = Parts.needsBlock(self.needsPanel.body)
    self.needsBlock:SetPoint("TOPLEFT")
    self.needsBlock:SetPoint("TOPRIGHT")
    self.wantsPanel = Theme.panel(content, L.groupsAuthorWants)
    self.wants = {}

    self.contact = Theme.actionButton(pane, "secondary", "", 220, function()
        Parts.whisper(self.core, self.author)
    end, compact)
    self.withdraw = Theme.actionButton(pane, "red", L.signalWithdraw, 170, function()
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
    self.interest = Theme.actionButton(pane, "primary", L.signalInterested, 160, function()
        self.message = self.service:setInterest(self.key, not self.interested)
        self:refresh()
    end, compact)
end

-- One line of "Cosa vuole fare": a glyph, the text and a note at the right.
function View:wantLine(index)
    local row = self.wants[index]
    if not row then
        row = CreateFrame("Frame", nil, self.wantsPanel.body)
        row:SetHeight(22)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 22)
        row:SetPoint("TOPRIGHT", 0, -(index - 1) * 22)
        row.icon = Theme.icon(row, "quest", 14, colors.gold)
        row.icon:SetPoint("LEFT", 2, 0)
        row.note = Theme.text(row, "meta", colors.successText)
        row.note:SetPoint("RIGHT", 0, 0)
        row.text = Theme.text(row, "meta", colors.text)
        row.text:SetPoint("LEFT", 24, 0)
        row.text:SetPoint("RIGHT", row.note, "LEFT", -6, 0)
        row.text:SetWordWrap(false)
        self.wants[index] = row
    end
    return row
end

-- What the author wants to do and the conditions, as { icon, text, note }.
function View:wantRows(row, at)
    local rows = {}
    local function add(icon, text, note)
        rows[#rows + 1] = { icon = icon, text = text, note = note }
    end
    if row.kind == "dungeon" then
        add("activities", addon.DungeonDraftView.range(row.low, row.high))
        if row.xp then
            add("upgrades", L.groupsXpGoal)
        end
        if row.loot then
            add("treasury", L.groupsLootGoal)
        end
    elseif row.kind == "help" then
        add(
            "activities",
            row.minimum > 0 and L.signalHelpLevel:format(row.minimum) or L.signalHelpLevelUnknown
        )
    elseif row.kind == "pvp" then
        add("activities", L.signalBracketDetail:format(row.low, row.high))
        if row.activity == Model.pvp.battleground and row.level >= 51 then
            add("tournaments", L.signalExtraAlterac)
        end
    else
        add("quest", L.signalActiveQuests:format(#row.quests))
    end
    local own = row.owner == self.core.character
    local common = not own and self.service.needs:common(row, at) or {}
    for index, id in ipairs(row.quests) do
        local name = Catalog.questName(self.core.platform, id)
            or (row.questNames[index] and addon.GameNames.quest(id, row.questNames[index]))
        -- Quest companions list only what both have; the rest is a number.
        if name and (row.kind ~= "questing" or common[id]) then
            add("quest", name, common[id] and L.groupsCommon or nil)
        end
    end
    return rows
end

-- The people panel: the five places of a dungeon group, or who wants to join.
function View:drawPeople(row, own)
    local people = self.service:people(self.key)
    local y, others = 0, {}
    local function put(control, person, role, height)
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", 0, -y)
        control:SetPoint("TOPRIGHT", 0, -y)
        control:Show()
        if person then
            control:set(person, role, own)
        end
        y = y + (height or 28)
    end
    local dungeon = row.kind == "dungeon"
    Theme.setText(self.groupPanel.title, dungeon and L.groupsComposition or L.groupsWhoWants)
    if dungeon then
        local seats, unseated, free = Model.seat(people)
        local taken = { T = 0, H = 0, D = 0 }
        for index, role in ipairs(Parts.places) do
            taken[role] = taken[role] + 1
            local person, control = seats[role][taken[role]], self.places[index]
            put(control, person, role)
            if not person then
                control:vacant(role)
            end
        end
        others = unseated
        Theme.setText(self.groupPanel.count, row.copy and "" or Parts.missing(free))
    else
        for _, control in ipairs(self.places) do
            control:Hide()
        end
        for index = 2, #people do
            others[#others + 1] = people[index]
        end
        Theme.setText(self.groupPanel.count, "")
    end
    self.othersTitle:SetShown(dungeon and #others > 0 or not dungeon and #others == 0)
    if self.othersTitle:IsShown() then
        y = y + (dungeon and 6 or 0)
        self.othersTitle:SetPoint("TOPLEFT", 0, -y)
        self.othersTitle:SetTextColor(unpack(dungeon and colors.goldTitle or colors.muted))
        Theme.setText(self.othersTitle, dungeon and L.groupsOthers or L.groupsNobodyYet)
        y = y + 20
    end
    for index, control in ipairs(self.others) do
        control:Hide()
        if others[index] then
            put(control, others[index])
        end
    end
    local asks = dungeon and not own and not row.copy
    self.roleTitle:SetShown(asks)
    self.roleChoice:SetShown(asks)
    if asks then
        y = y + 8
        self.roleTitle:SetPoint("TOPLEFT", 0, -y)
        self.roleChoice:SetPoint("TOPLEFT", 0, -(y + 18))
        self.roleChoice:SetPoint("TOPRIGHT", 0, -(y + 18))
        self.roleChoice:set(self.service:myRoles())
        y = y + 18 + 32
    end
    return y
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

local function questCount(count)
    return count == 1 and L.groupsQuestOne or L.groupsQuestCount:format(count)
end

-- The one meta line of a card: level range or bracket, quests, goals.
function View.metaLine(_, row)
    local parts = {}
    if row.kind == "questing" then
        parts[1] = questCount(#row.quests)
    elseif row.kind == "help" then
        parts[1] = row.minimum > 0 and L.groupsFromLevel:format(row.minimum) or nil
    elseif row.kind == "pvp" then
        parts[1] = L.signalBracketDetail:format(row.low, row.high)
    else
        parts[1] = row.low > 0 and row.high < 100 and L.signalLevelRange:format(row.low, row.high) or nil
        if row.xp then
            parts[#parts + 1] = L.signalXp
        end
        if row.loot then
            parts[#parts + 1] = L.signalLoot
        end
        if #row.quests > 0 then
            parts[#parts + 1] = questCount(#row.quests)
        end
    end
    return table.concat(parts, " · ")
end

-- The card's state: the places still free, who wants to join, or timing.
function View:cardState(entry, at)
    local row = entry.row
    if row.start > at then
        return self.service:timing(row, at), colors.goldTitle
    elseif row.copy or not Model.joinable(row) then
        return self.service:timing(row, at), colors.successText
    end
    local people = self.service:people(entry.key)
    if row.kind == "dungeon" and (row.roles > 0 or #people > 1) then
        local _, _, free = Model.seat(people)
        return Parts.missing(free), colors.successText
    end
    return Parts.interested(#people - 1), colors.successText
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
    if Model.joinable(row) and not row.copy then
        local _, interested = self.service:interestRoster(key)
        local allowed = interested or Model.fitsLevel(row, self.service:level())
        specs[1] = {
            interested and "secondary" or "primary",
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
    control.band:show(entry.key, Parts.subject(self.core, row))
    Theme.setIcon(control.kindIcon, kindIcons[category], colors.goldTitle)
    Theme.setText(control.category, entry.own and L.signalOwn or L.signalKinds[category])
    local state, stateColor = self:cardState(entry, at)
    Theme.setText(control.timing, state)
    control.timing:SetTextColor(unpack(warning and dim or stateColor))
    Theme.setText(control.title, Widgets.display(self.service:label(row)))
    local seats = row.kind == "dungeon" and not row.copy
    control.slots:SetShown(seats)
    if seats then
        control.slots:set((Model.seat(self.service:people(entry.key))))
    end
    control.subtitle:SetPoint(
        "RIGHT",
        seats and control.slots or control,
        seats and "LEFT" or "RIGHT",
        seats and -8 or -12,
        0
    )
    local author = Parts.author(member, entry.own)
    if row.copy then
        author = L.signalListRow:format(author, L.signalCopy)
    end
    Theme.setText(control.subtitle, author)
    Theme.setText(control.meta, self:metaLine(row))
    -- One line to decide: what stops the player, or what the group gives.
    local gives = not warning and not entry.own and Parts.needsLine(self.service.needs:of(row, at))
    if row.kind == "questing" and not entry.own and entry.reason then
        gives = L[entry.reason]
    elseif entry.own then
        gives = Parts.waiting(self.service, row, at)
    end
    Theme.setText(control.needs, warning or gives or "")
    control.needs:SetTextColor(
        unpack(warning and colors.goldTitle or entry.own and colors.secondary or colors.successText)
    )
    control.star:SetShown((warning or gives) and true or false)
    Theme.setIcon(
        control.star,
        warning and "help" or entry.own and "dot" or "diamond",
        warning and colors.goldTitle or colors.successText
    )
    control.title:SetTextColor(unpack(warning and dim or colors.goldBright))
    Theme.setOutline(
        control.edges,
        entry.own and colors.goldTitle or gives and colors.success or colors.panelEdge
    )
    control.fill:SetColorTexture(unpack(colors.surface))
    control.tooltip = self:warning(entry)
end

--- Dungeons with something for the player that nobody is searching yet.
function View:suggested(at)
    local result = self.core.activities and self.core.activities:snapshot()
    local searching, rows = {}, {}
    for _, entry in ipairs(self.service:board(at)) do
        if entry.row.kind == "dungeon" then
            searching[entry.row.activity] = true
        end
    end
    for _, row in ipairs(result and result.dungeons or {}) do
        local needs = not searching[row.id] and self.service.needs:dungeon(row.activity, at)
        if needs and needs.strong and #rows < maxSuggestions then
            rows[#rows + 1] = { activity = row.activity, needs = needs, key = row.dungeonKey }
        end
    end
    return rows
end

-- The suggestions under the cards, when the page has room for them.
function View:drawSuggestions(at, top, width, height)
    local wanted = (not self.kind or self.kind == "dungeon") and height - top >= suggestionHeight + 30
    local rows = wanted and self:suggested(at) or {}
    local columns = width >= 640 and maxSuggestions or width >= 420 and 2 or 1
    local size = math.floor((width - (columns - 1) * cardGap) / columns)
    self.suggestedTitle:SetShown(#rows > 0)
    self.suggestedTitle:ClearAllPoints()
    self.suggestedTitle:SetPoint("TOPLEFT", 0, -top)
    for index, control in ipairs(self.suggestions) do
        local row = index <= columns and rows[index] or nil
        control:SetShown(row ~= nil)
        if row then
            control.activity = row.activity
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", (index - 1) * (size + cardGap), -(top + 26))
            control:SetWidth(size)
            control.band:show(
                row.activity.id,
                row.key and addon.Art.dungeonSubject(row.key) or { icon = "dungeon" }
            )
            Theme.setText(control.title, Widgets.display(row.activity.name))
            Theme.setText(control.needs, Parts.needsLine(row.needs) or "")
        end
    end
end

function View:refreshBoard(at)
    local weights = {}
    local entries = ordered(self.service:board(at), self.kind, function(entry)
        if not weights[entry] then
            weights[entry] = entry.own and 3
                or not entry.dashboard and 0
                or self.service.needs:of(entry.row, at).strong and 2
                or 1
        end
        return weights[entry]
    end)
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
    self.emptyPanel:SetShown(#entries == 0)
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
    local shown = math.min(size, #entries - first)
    local top = #entries == 0 and 96 + 18 or math.ceil(shown / columns) * (cardHeight + cardGap) + 6
    self:drawSuggestions(at, top, width, pages > 1 and height - compact - 10 or height)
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
    setActions(control, {})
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
    local layout = ("%s:%s:%s"):format(
        category,
        tostring(input.planned == true),
        tostring(self.message ~= nil)
    )
    if self.arrangedLayout ~= layout then
        self.arrangedLayout = layout
        self.arrangeForm()
        self.fieldsScroll:SetVerticalScroll(0)
    end
    self:refreshPreview()
end

function View:refreshDetails(row, at)
    local own = row.owner == self.core.character
    local category = Model.category(row)
    local context = row.kind == "questing" and self.service:questContext(at) or { quests = {} }
    local reason = not own and Model.relevance(row, self.service:level(), context) or nil
    local title = Widgets.display(self.service:label(row))
    local member = self.core.roster.members[row.owner]
    Theme.setTrail(self.detailBack, title)
    self.detailBand:show(self.key, Parts.subject(self.core, row))
    Theme.setIcon(self.detailKindIcon, kindIcons[category], colors.goldTitle)
    Theme.setText(self.detailKind, own and L.signalOwn or L.signalKinds[category])
    Theme.setText(self.detailTitle, title)
    Theme.setText(self.detailAuthor, Parts.author(member, own))
    Theme.setText(self.detailTiming, Parts.waiting(self.service, row, at))
    local names, interested = self.service:interestRoster(self.key)
    self.interested, self.interestCount = interested, #names

    -- Two columns on a wide page, one under the other on a narrow one.
    local width = math.max(1, self.scroll:GetWidth() or 1)
    if width <= 1 then
        width = math.max(1, self.frame:GetWidth() - Theme.sizes.contentLeft - 60)
    end
    local gap, chrome = Theme.sizes.gap, Theme.sizes.panelHeader + 2 * Theme.sizes.panelPadding
    local wide = width >= 600
    local size = wide and math.floor((width - gap) / 2) or width
    local joinable = Model.joinable(row)
    local left, right = 0, 0
    local function place(panel, height, column)
        local top = wide and column == 2 and right or left
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT", wide and column == 2 and size + gap or 0, -top)
        panel:SetSize(size, height + chrome)
        top = top + height + chrome + gap
        if wide and column == 2 then
            right = top
        else
            left = top
        end
    end
    self.groupPanel:SetShown(joinable)
    if joinable then
        self.groupPanel:SetWidth(size)
        place(self.groupPanel, self:drawPeople(row, own), 1)
    end
    local lines = {}
    if row.copy then
        lines[1] = { icon = "help", text = L.signalCopyDetail }
    end
    for _, line in ipairs(self:wantRows(row, at)) do
        lines[#lines + 1] = line
    end
    local warning = self:warning({ row = row, reason = reason })
    local needsShown = not warning and (category == "dungeon" or category == "help") and not own
    self.needsPanel:SetShown(needsShown or false)
    if needsShown then
        self.needsPanel:SetWidth(size)
        place(self.needsPanel, self.needsBlock:set(self.service.needs:of(row, at), 5), 2)
    end
    if warning then
        lines[#lines + 1] =
            { icon = "help", text = Widgets.display((warning:gsub("\n", " "))), warning = true }
    end
    local height = 0
    for index = 1, math.max(#lines, #self.wants) do
        local line, control = lines[index], self:wantLine(index)
        control:SetShown(line ~= nil)
        if line then
            Theme.setIcon(control.icon, line.icon, line.warning and colors.goldTitle or colors.gold)
            Theme.setText(control.note, line.note or "")
            control.text:SetTextColor(unpack(line.warning and colors.goldTitle or colors.text))
            local long = line.warning or line.text == L.signalCopyDetail
            control.text:SetWordWrap(long and true or false)
            Theme.setText(control.text, line.warning and line.text or Widgets.display(line.text))
            control:SetHeight(long and 52 or 22)
            height = height + control:GetHeight()
        end
    end
    -- Lines follow each other, as a long one takes more room.
    local y = 0
    for index = 1, #lines do
        local control = self.wants[index]
        control:SetPoint("TOPLEFT", 0, -y)
        control:SetPoint("TOPRIGHT", 0, -y)
        y = y + control:GetHeight()
    end
    self.wantsPanel:SetWidth(size)
    Theme.setText(self.wantsPanel.title, own and L.groupsYouWant or L.groupsAuthorWants)
    place(self.wantsPanel, height, joinable and right < left and 2 or 1)
    local contentHeight = math.max(1, math.max(left, right) - gap)
    self.detailContent:SetSize(width, contentHeight)
    local bar = self.scroll.ScrollBar
    if type(bar) == "table" and type(bar.SetShown) == "function" then
        bar:SetShown(contentHeight > (self.scroll:GetHeight() or 0) + 1)
    end

    self.author = { guid = row.owner }
    self.moderating = not own and not row.copy and self.service:canModerate(self.core.character)
    local canJoin = joinable and not row.copy and not own
    local x = 0
    local function button(control, shown, caption, kind)
        control:SetShown(shown)
        if shown then
            Theme.styleButton(control, kind)
            Theme.setText(control.label, caption)
            control:SetText(caption)
            fit(control, 110)
            control:ClearAllPoints()
            control:SetPoint("BOTTOMLEFT", x, 0)
            x = x + control:GetWidth() + 8
        end
    end
    button(
        self.interest,
        canJoin,
        interested and L.signalInterestCancel or L.signalInterested,
        interested and "secondary" or "primary"
    )
    self.interest:SetEnabled(canJoin and (interested or Model.fitsLevel(row, self.service:level())))
    local canChat = not own and Parts.canWhisper(self.core) and member.target ~= nil
    button(self.contact, canChat, L.groupsWhisper, canJoin and "secondary" or "primary")
    self.contact:SetEnabled(reason ~= "signalPvpMismatch" and reason ~= "signalLevelLow")
    button(
        self.withdraw,
        own or self.moderating,
        self.moderating and L.signalModerate or L.signalWithdraw,
        "red"
    )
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
