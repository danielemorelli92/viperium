local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Parts, PageParts, Art = addon.GroupParts, addon.PageParts, addon.Art
local Model, Signal = addon.OutsideModel, addon.SignalModel

-- The page of the player's own dungeon search: the five places on top, the
-- guild on one side and, once the player asks, who is outside it on the other.
-- A narrow window shows one side at a time. OutsideListView adds the two lists,
-- OutsideChatView the conversations.
local View = {}
View.__index = View
addon.OutsideView = View

local colors = Theme.colors
local compact = Theme.sizes.compactButton
local heroHeight, heroLow = 156, 104

local function action(parent, kind, text, onClick, height)
    local control = Theme.actionButton(parent, kind, text, 80, onClick, height or compact)
    control:SetWidth(math.max(64, math.ceil(Theme.textWidth(control.label, 7)) + 24))
    return control
end

local function caption(control, text)
    if control:GetText() ~= text then
        control:SetText(text)
        Theme.setText(control.label, text)
        control:SetWidth(math.max(64, math.ceil(Theme.textWidth(control.label, 7)) + 24))
    end
end

local function line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    return text
end

local function colored(person)
    local color = Theme.classColor(person.classID or person.member and person.member.classID)
    return ("|cff%02x%02x%02x%s|r"):format(
        color[1] * 255,
        color[2] * 255,
        color[3] * 255,
        Widgets.display(person.name or L.none)
    )
end

-- A scrolling list that makes and draws only the rows in sight.
local function list(parent, height, build, draw)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    scroll.content = content
    local self = { scroll = scroll, rows = {}, items = {} }
    local function make()
        local row = CreateFrame("Frame", nil, content)
        row:SetHeight(height - 6)
        row.fill = Theme.rectangle(row, colors.surface)
        row.fill:SetAllPoints()
        row.edges = Theme.outline(row, colors.panelEdge)
        build(row)
        return row
    end
    local function place()
        local room = scroll:GetHeight() or 0
        local first = math.floor(math.max(0, scroll:GetVerticalScroll() or 0) / height)
        local last = math.min(#self.items, first + math.ceil((room > 0 and room or 600) / height) + 1)
        local used = 0
        for index = first + 1, last do
            used = used + 1
            self.rows[used] = self.rows[used] or make()
            local row = self.rows[used]
            row:SetPoint("TOPLEFT", 0, -(index - 1) * height)
            row:SetPoint("TOPRIGHT", 0, -(index - 1) * height)
            row:Show()
            draw(row, self.items[index])
        end
        for index = used + 1, #self.rows do
            self.rows[index]:Hide()
        end
    end
    function self.set(_, items)
        self.items = items
        content:SetSize(math.max(1, scroll:GetWidth() or 1), math.max(1, #items * height))
        Widgets.fitScroll(scroll, #items * height)
        place()
    end
    scroll:HookScript("OnVerticalScroll", place)
    return self
end

local function heading(parent, icon, text)
    local head = CreateFrame("Frame", nil, parent)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(32)
    head.icon = Theme.icon(head, icon, 20, colors.goldTitle)
    head.icon:SetPoint("LEFT")
    head.title = line(head, "bar", colors.goldTitle)
    head.title:SetPoint("LEFT", 28, 0)
    head.title:SetText(text)
    head.count = line(head, "meta", colors.muted)
    head.count:SetPoint("LEFT", head.title, "RIGHT", 10, 0)
    return head
end

-- What the files of the page share.
View.ui = {
    action = action,
    caption = caption,
    line = line,
    colored = colored,
    heading = heading,
    list = list,
}

function View.new(owner)
    local self = setmetatable({
        owner = owner,
        core = owner.core,
        service = owner.core.outside,
        tab = "players",
        side = "guild",
    }, View)
    local frame = CreateFrame("Frame", nil, owner.pane)
    frame:SetAllPoints()
    self.frame = frame
    self.back = Theme.backLink(frame, L.calendarBack, function()
        owner:open()
    end)
    self.back:SetPoint("TOPLEFT")
    self:buildHero()
    self:buildFilters()
    self:buildColumns()
    self:buildChats()
    self:buildFooter()
    self:buildPublish()
    frame:HookScript("OnSizeChanged", function()
        self:arrange()
        self.fresh = nil
    end)
    self:arrange()
    return self
end

--- Runs a step of the service and shows what it answers.
function View:act(status)
    self.message, self.messageUntil = status, status and self.service:now() + 6
    self.owner:refresh()
end

function View:buildHero()
    local hero = Parts.band(self.frame, self.core, 0.35)
    hero:SetPoint("TOPLEFT", 0, -28)
    hero:SetPoint("TOPRIGHT", 0, -28)
    Theme.outline(hero.top, colors.frame)
    self.hero = hero
    self.title = line(hero.top, "page", colors.goldBright)
    self.title:SetPoint("TOPLEFT", 16, -12)
    self.info = line(hero.top, "body", colors.railText)
    self.stop = action(hero.top, "red", L.signalWithdraw, function()
        local status = self.service:stop(self.key)
        if status == "signalWithdrawn" then
            Parts.sound(self.core, "leave")
            self.owner:open()
        end
        self.owner.message = status
        self.owner:refresh()
    end)
    self.stop:SetPoint("TOPRIGHT", -12, -10)
    self.guide = action(hero.top, "secondary", L.outsideGuide, function()
        self.owner.go.guide(self.dungeon)
    end)
    self.guide:SetPoint("RIGHT", self.stop, "LEFT", -8, 0)
    self.info:SetPoint("LEFT", self.title, "RIGHT", 14, -2)
    self.info:SetPoint("RIGHT", self.guide, "LEFT", -10, 0)
    self.places = {}
    for index = 1, Model.partySize do
        local place = CreateFrame("Frame", nil, hero.top)
        place.large, place.small = Parts.medallion(place, 54), Parts.medallion(place, 36)
        place.large:SetPoint("TOP")
        place.small:SetPoint("TOP")
        place.name = line(place, "body", colors.text)
        place.name:SetJustifyH("CENTER")
        place.note = line(place, "meta", colors.muted)
        place.note:SetJustifyH("CENTER")
        self.places[index] = place
    end
end

function View:buildFilters()
    local strip = CreateFrame("Frame", nil, self.frame)
    strip:SetHeight(32)
    strip:SetPoint("TOPLEFT", self.hero, "BOTTOMLEFT", 0, -8)
    strip:SetPoint("TOPRIGHT", self.hero, "BOTTOMRIGHT", 0, -8)
    self.strip, self.classes = strip, {}
    for index, classID in ipairs(Model.classOrder) do
        local control = CreateFrame("Button", nil, strip)
        control:SetSize(28, 28)
        control:SetPoint("LEFT", (index - 1) * 31, 0)
        control.token = Theme.roundAvatar(control, 28)
        control.token:SetPoint("CENTER")
        control.token.dot:Hide()
        control.token.dotEdge:Hide()
        local name = Parts.className(self.core, classID) or Model.classFiles[classID]
        Theme.setRoundAvatar(control.token, name, Theme.classColor(classID))
        Art.setPortrait(control.token, classID)
        control:SetScript("OnClick", function()
            local filter = self.service.filter
            if filter then
                filter.classes[classID] = not filter.classes[classID] or nil
                self.owner:refresh()
            end
        end)
        control:SetScript("OnEnter", function(owner)
            Theme.showTooltip(owner, name, { L.outsideClassTip })
        end)
        control:SetScript("OnLeave", Theme.hideTooltip)
        self.classes[index] = control
        control.classID = classID
    end
    self.reload = action(strip, "secondary", L.outsideReload, function()
        self:act(self.service:search(self.key))
    end)
    self.reload:SetPoint("RIGHT")
    self.style = addon.NamePicker.dropdown(strip, L.outsideAllStyles, 124, 0, 0, function(_, menu)
        local function selected(value)
            return self.service.filter and self.service.filter.style == (value or nil)
        end
        local function choose(value)
            if self.service.filter then
                self.service.filter.style = value or nil
                self.owner:refresh()
            end
        end
        menu:CreateRadio(L.outsideAllStyles, selected, choose, false)
        for _, style in ipairs(Model.styles) do
            menu:CreateRadio(L.outsideStyles[style][1], selected, choose, style)
        end
    end)
    self.style:ClearAllPoints()
    self.style:SetPoint("RIGHT", self.reload, "LEFT", -8, 0)
    local function level(field)
        local input = Theme.input(strip, 36, 2, compact)
        input:SetNumeric(true)
        input:SetScript("OnTextChanged", function(box, typed)
            local value, filter = tonumber(box:GetText()), self.service.filter
            if typed and filter and addon.isInteger(value, 1, 60) then
                filter[field] = value
                self.owner:refresh()
            end
        end)
        return input
    end
    self.high, self.low = level("high"), level("low")
    self.high:SetPoint("RIGHT", self.style, "LEFT", -10, 0)
    local dash = line(strip, "body", colors.muted)
    dash:SetText("–")
    dash:SetPoint("RIGHT", self.high, "LEFT", -4, 0)
    self.low:SetPoint("RIGHT", dash, "LEFT", -4, 0)
    self.levelCaption = line(strip, "body", colors.secondary)
    self.levelCaption:SetText(L.outsideLevel)
    self.levelCaption:SetPoint("RIGHT", self.low, "LEFT", -8, 0)
end

function View:buildFooter()
    local foot = CreateFrame("Frame", nil, self.frame)
    foot:SetPoint("BOTTOMLEFT")
    foot:SetPoint("BOTTOMRIGHT")
    foot:SetHeight(compact)
    self.foot = foot
    self.list = action(foot, "primary", L.outsidePublish, function()
        if self.service.refused then
            self.service.refused = nil
            self:act(self.service:openNative())
        elseif self.service:listed() then
            self:act(self.service:unlist())
        else
            self.publishing = true
            self.owner:refresh()
        end
    end)
    self.list:SetPoint("RIGHT")
    self.inbox = action(foot, "secondary", L.outsideMessages, function()
        self.messages = not self.messages or nil
        if self.messages and not self.chat then
            self.chat = self.service.chats[1]
        end
        self.owner:refresh()
    end)
    self.inbox:SetPoint("RIGHT", self.list, "LEFT", -8, 0)
    self.languages = addon.NamePicker.dropdown(foot, L.outsideLanguages, 112, 0, 0, function(_, menu)
        for _, language in ipairs(self.service:languages()) do
            menu:CreateCheckbox(L.outsideLanguageNames[language.key], function()
                for _, entry in ipairs(self.service:languages()) do
                    if entry.key == language.key then
                        return entry.chosen
                    end
                end
            end, function()
                if not language.locked then
                    self.service:toggleLanguage(language.key)
                    self:act("outsideLanguageNext")
                end
            end)
        end
    end)
    self.languages:ClearAllPoints()
    self.languages:SetPoint("RIGHT", self.inbox, "LEFT", -8, 0)
    self.count = line(foot, "body", colors.secondary)
    self.count:SetPoint("LEFT")
    self.count:SetPoint("RIGHT", self.languages, "LEFT", -10, 0)
end

local stylePictures = { "GuildFire", "CoverSunkenTemple", "CoverUpperBlackrockSpire" }

function View:buildPublish()
    local sheet = CreateFrame("Frame", nil, self.frame)
    sheet:SetPoint("TOPLEFT", self.strip, "TOPLEFT")
    sheet:SetPoint("BOTTOMRIGHT")
    sheet:SetFrameLevel((self.frame:GetFrameLevel() or 1) + 30)
    sheet:EnableMouse(true)
    Theme.rectangle(sheet, colors.content):SetAllPoints()
    Theme.outline(sheet, colors.frame)
    local title = line(sheet, "bar", colors.goldTitle)
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText(L.outsidePublishTitle)
    local items = {}
    for index, style in ipairs(Model.styles) do
        items[index] = { Art.picture(stylePictures[index]), L.outsideStyles[style][1] }
    end
    self.styles = PageParts.tiles(sheet, self.core, items, function(index)
        self.chosenStyle = index
        self:drawPublish()
    end)
    self.styles:SetPoint("TOPLEFT", 14, -42)
    self.styleText = Theme.text(sheet, "body", colors.text)
    self.styleText:SetWordWrap(true)
    self.styleText:SetPoint("TOPLEFT", self.styles, "BOTTOMLEFT", 0, -10)
    self.styleText:SetPoint("RIGHT", -14, 0)
    local confirm = action(sheet, "primary", L.outsidePublishNow, function()
        self.publishing = nil
        self:act(self.service:publish(Model.styles[self.chosenStyle or 2]))
    end)
    confirm:SetPoint("BOTTOMRIGHT", -14, 12)
    local cancel = action(sheet, "secondary", L.outsideCancel, function()
        self.publishing = nil
        self.owner:refresh()
    end)
    cancel:SetPoint("RIGHT", confirm, "LEFT", -8, 0)
    self.publishText = line(sheet, "body", colors.secondary)
    self.publishText:SetPoint("BOTTOMLEFT", 14, 18)
    self.publishText:SetPoint("RIGHT", cancel, "LEFT", -10, 0)
    sheet:Hide()
    self.sheet = sheet
end

--- Places the parts for the size of the page.
function View:arrange()
    local width, height = self.frame:GetWidth() or 0, self.frame:GetHeight() or 0
    if width <= 1 then
        return
    end
    self.wide = width >= 820
    local tall = height >= 520
    self.hero:SetHeight(tall and heroHeight or heroLow)
    self.info:SetShown(self.wide)
    local size = (width - 24) / #self.places
    for index, place in ipairs(self.places) do
        place:ClearAllPoints()
        place:SetPoint("TOPLEFT", 12 + (index - 1) * size, tall and -52 or -42)
        place:SetSize(size, 100)
        place.large:SetShown(tall)
        place.small:SetShown(not tall)
        place.name:ClearAllPoints()
        place.name:SetPoint("TOPLEFT", 2, tall and -60 or -41)
        place.name:SetPoint("RIGHT", -2, 0)
        place.note:SetShown(tall)
        place.note:SetPoint("TOPLEFT", 2, -78)
        place.note:SetPoint("RIGHT", -2, 0)
    end
    self.levelCaption:SetShown(self.wide)
    -- A narrow strip keeps the classes and the levels.
    local roomy = width >= 600
    self.style:SetShown(roomy)
    self.high:SetPoint("RIGHT", roomy and self.style or self.reload, "LEFT", -10, 0)
    for index, control in ipairs(self.classes) do
        control:SetPoint("LEFT", (index - 1) * 31, 0)
        control:SetScale(roomy and 1 or 0.8)
    end
    self.tabs.buttons.guild:SetShown(not self.wide)
    self.tabs.layout()
    local left = self.wide and math.floor(width * 0.36) or width
    for _, pane in ipairs({ self.guild, self.chatPane, self.outside }) do
        pane:ClearAllPoints()
        pane:SetPoint("BOTTOM", self.foot, "TOP", 0, 8)
        pane:SetPoint("TOP", self.strip, "BOTTOM", 0, self.wide and -8 or -40)
    end
    for _, pane in ipairs({ self.guild, self.chatPane }) do
        pane:SetPoint("LEFT")
        pane:SetWidth(left)
    end
    self.outside:SetPoint("RIGHT")
    self.outside:SetWidth(self.wide and width - left - 18 or width)
    self.tabs:ClearAllPoints()
    if self.wide then
        self.tabs:SetPoint("TOPRIGHT", self.outside, "TOPRIGHT", 0, -2)
    else
        self.tabs:SetPoint("TOPLEFT", self.strip, "BOTTOMLEFT", 0, -6)
    end
    local beside = self.wide and self.tabs or nil
    for index = #Signal.roles, 1, -1 do
        local control = self.roles[index]
        control:ClearAllPoints()
        if beside then
            control:SetPoint("RIGHT", beside, "LEFT", beside == self.tabs and -12 or -4, 0)
        else
            control:SetPoint("TOPRIGHT", self.outside, "TOPRIGHT", 0, -3)
        end
        beside = control
    end
    self.rolesCaption:ClearAllPoints()
    self.rolesCaption:SetPoint("RIGHT", beside, "LEFT", -8, 0)
    self.styles:arrange(width - 28, 3, math.max(66, math.min(130, height - 28 - self.hero:GetHeight() - 190)))
end

function View:drawHero(row, at)
    local groups = self.core.groups
    local title = Widgets.display(groups:label(row))
    Theme.setTrail(self.back, title)
    self.hero:show(self.key, Parts.subject(self.core, row))
    Theme.setText(self.title, title)
    Theme.setText(
        self.info,
        addon.DungeonDraftView.range(row.low, row.high) .. " · " .. Parts.waiting(groups, row, at)
    )
    local activity = addon.SignalReader.activity(self.core.platform, row.activity)
    self.dungeon = activity and addon.GroupNeeds.dungeonKey(self.core, activity)
    self.guide:SetShown(self.wide and self.dungeon ~= nil and self.owner.go.guide ~= nil)
    local seats, _, free = Signal.seat(groups:people(self.key))
    self.free = free
    for index, seat in ipairs(Parts.seated(seats)) do
        local place, person = self.places[index], seat.person
        local waiting = person ~= nil
            and not person.own
            and not person.outsider
            and not self.core.platform:inOwnGroup(person.guid)
        for _, token in ipairs({ place.large, place.small }) do
            if person then
                token:set(person, seat.role, waiting)
            else
                token:vacant(seat.role)
            end
        end
        if person then
            Theme.setText(place.name, person.own and L.groupsYou or colored(person))
            Theme.setText(
                place.note,
                person.own and ""
                    or waiting and L.outsideWants
                    or person.outsider and L.outsideMember
                    or L.groupsInGroup
            )
            place.note:SetTextColor(unpack(waiting and colors.mint or colors.railText))
        else
            Theme.setText(place.name, L.outsideWanted:format(L.calendarRoles[seat.role]))
            Theme.setText(place.note, L.outsideAnywhere)
            place.note:SetTextColor(unpack(colors.railText))
        end
        place.name:SetTextColor(unpack(person and colors.text or colors.goldTitle))
    end
end

function View:drawPublish()
    local style = self.chosenStyle or 2
    self.styles:select(style)
    Theme.setText(self.styleText, L.outsideStyles[Model.styles[style]][2])
    local row = self.core.groups:get(self.key)
    Theme.setText(
        self.publishText,
        row
                and L.outsidePublishFor:format(
                    Widgets.display(self.core.groups:label(row)),
                    Parts.missing(self.free):gsub("^%u", string.lower)
                )
            or ""
    )
end

-- What the page shows that may change with no click and no event of the finder.
function View:state(key, row, at)
    local service, core = self.service, self.core
    local facts = {
        key,
        row.revision,
        core.groups:label(row),
        Parts.waiting(core.groups, row, at),
        core.roster,
        service.version,
        service.pending ~= nil,
        service.failed,
        service.refused,
        service.publishing ~= nil,
        service:listed(),
        self.message ~= nil and service:now() < (self.messageUntil or 0),
        Model.due(row, at, 1, 1),
    }
    local count = 13
    local function add(value)
        count = count + 1
        facts[count] = value
    end
    for asked in pairs(service.asked) do
        add(asked)
        add(service:state(asked))
    end
    for _, person in ipairs(core.groups:people(key)) do
        add(person.guid)
        add(person.roles)
        add(person.online)
        add(person.hidden)
        add(core.platform:inOwnGroup(person.guid))
    end
    for index = 1, count do
        facts[index] = tostring(facts[index])
    end
    return table.concat(facts, ";", 1, count)
end

--- `quiet` marks the refresh of every half second: the page is drawn again
--- only when something in it changed, and every ten seconds.
function View:refresh(key, row, at, quiet)
    if quiet and self.fresh and at < self.drawAgain and self.fresh == self:state(key, row, at) then
        return
    end
    self:draw(key, row, at)
    self.fresh, self.drawAgain = self:state(key, row, at), at + 10
end

function View:drawFilters()
    local filter = self.service.filter
    for _, control in ipairs(self.classes) do
        local on = not next(filter.classes) or filter.classes[control.classID]
        control:SetAlpha(on and 1 or 0.35)
    end
    for field, input in pairs({ low = self.low, high = self.high }) do
        if not (input.HasFocus and input:HasFocus()) then
            Theme.setText(input, tostring(filter[field]))
        end
    end
    addon.NamePicker.caption(
        self.style,
        filter.style and L.outsideStyles[filter.style][1] or L.outsideAllStyles
    )
end

-- What the size of the page and the choices of the player leave in sight.
function View:showSides()
    local left = self.wide or self.side == "guild" or self.messages
    self.guild:SetShown(left and not self.messages)
    self.chatPane:SetShown(self.messages == true)
    -- A narrow window leaves the room of the filters to the words.
    local reading = not self.wide and self.messages == true
    self.strip:SetShown(not reading)
    self.tabs:SetShown(not reading)
    self.chatPane:SetPoint("TOP", reading and self.hero or self.strip, "BOTTOM", 0, -8)
    self.outside:SetShown(self.wide or not left)
    if self.messages then
        self:drawChats()
    end
end

function View:drawFooter(row, shown)
    local service = self.service
    local unread = service:unreadCount()
    caption(self.inbox, unread > 0 and L.outsideMessagesCount:format(unread) or L.outsideMessages)
    Theme.styleButton(self.inbox, unread > 0 and "red" or "secondary")
    local chosen = 0
    for _, language in ipairs(service:languages()) do
        chosen = chosen + (language.chosen and 1 or 0)
    end
    self.languages:SetShown(chosen > 0)
    addon.NamePicker.caption(self.languages, L.outsideLanguagesCount:format(chosen))
    local listed = service:listed()
    caption(
        self.list,
        service.refused and L.outsideOpenNative or listed and L.outsideUnlist or L.outsidePublish
    )
    Theme.styleButton(self.list, listed and "red" or "primary")
    self.list:SetEnabled(service.publishing == nil)
    if self.message and service:now() >= (self.messageUntil or 0) then
        self.message = nil
    end
    local label = Widgets.display(self.core.groups:label(row))
    local text = self.message and L[self.message]
        or service.refused and L.outsidePublishFailed
        or listed and L.outsideListed
        or service.searched and shown > 0 and self:found(shown):format(shown, label)
        or ""
    Theme.setText(self.count, text)
    self.count:SetTextColor(unpack(self.message and colors.goldTitle or colors.secondary))
end

function View:draw(key, row, at)
    local service = self.service
    if self.key ~= key then
        self.key, self.chat, self.publishing, self.messages = key, nil, nil, nil
        self.tab, self.side = "players", "outside"
    end
    service:select(key)
    if self.chat then
        local held = false
        for _, chat in ipairs(service.chats) do
            held = held or chat == self.chat
        end
        self.chat = held and self.chat or nil
    end
    self.knows = service:known()
    self:drawHero(row, at)
    self:drawFilters()
    self:drawGuild(row)
    local shown = self:drawOutside(row, at)
    self:showSides()
    self:drawFooter(row, shown)

    local publishing = self.publishing == true
    self.sheet:SetShown(publishing)
    for _, control in ipairs({ self.count, self.inbox, self.list }) do
        control:SetShown(not publishing)
    end
    if publishing then
        -- The sheet takes the whole page under the dungeon.
        for _, part in ipairs({
            self.strip,
            self.tabs,
            self.guild,
            self.chatPane,
            self.outside,
            self.languages,
        }) do
            part:Hide()
        end
        self:drawPublish()
    end
end
