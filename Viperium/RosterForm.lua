local _, addon = ...
-- The form of a roster, new or changed: what it does, its name, the seats of each role,
-- who leads it and, for a new one, who is in it from the start. It covers the page.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, roleColors = Theme.colors, Theme.roleColors
local Roster, Page, Codec = addon.RaidRoster, addon.RosterPage, addon.RosterWire
local text, words = L.roster, L.roster.form
local Form = {}
Form.__index = Form
addon.RosterForm = Form

local rowGap, buttonHeight = 18, 34
-- From this width the captions stand beside the choices.
local wide, captionWidth = 700, 260

local function width(region, each)
    return math.ceil(Theme.textWidth(region, each or 7)) + 2
end

local function caption(parent, title, about)
    local row = { title = Theme.textLine(parent, "body", colors.goldTitle) }
    row.title:SetText(title)
    if about then
        row.about = Theme.text(parent, "meta", colors.muted)
        row.about:SetWordWrap(true)
        row.about:SetText(about)
    end
    return row
end

--- go = { close(id), refused(reason) }: the id of the roster to show afterwards.
function Form.new(core, parent, go)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    local self = setmetatable({ core = core, frame = frame, go = go, leads = {}, leadChips = {} }, Form)
    self.scroll = Widgets.scrollFrame(frame)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT")
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    self.title = Theme.textLine(content, "banner", colors.goldBright)
    self.rule = Theme.rectangle(content, colors.divider, "BORDER")
    self.rule:SetHeight(1)
    self:buildContent(content)
    self:buildSeats(content)
    self:buildLeads(content)
    self:buildSource(content)
    self.openRow = caption(content, words.open, words.openAbout)
    self.open = Theme.choices(content, { words.opened, words.shut }, function(index)
        self.draft.state = index == 1 and "o" or "s"
        self:refresh()
    end)
    self.save = Theme.actionButton(content, "primary", "", 150, function()
        self:finish()
    end, buttonHeight)
    self.cancel = Theme.actionButton(content, "secondary", words.cancel, 110, function()
        go.close(self.roster and self.roster.id)
    end, buttonHeight)
    self.cancel.leadsBack = "close"
    self.remove = Theme.actionButton(content, "remove", words.close, 140, function()
        self:askClose()
    end, buttonHeight)
    self.remove:SetWidth(width(self.remove.label) + 30)
    self.picker = addon.NamePicker.new(frame)
    self.confirm = addon.PageParts.confirm(frame)
    self.scroll:HookScript("OnSizeChanged", function()
        if self.draft and self.scroll:IsVisible() then
            self:arrange()
        end
    end)
    frame:Hide()
    return self
end

function Form:buildContent(content)
    local names = {}
    for index, key in ipairs(Roster.contents) do
        names[index] = Page.contentName(self.core, key)
    end
    self.contentRow = caption(content, words.content, words.contentAbout)
    self.content = Theme.choices(content, names, function(index)
        self:chooseContent(Roster.contents[index])
        self:refresh()
    end)
    self.nameRow = caption(content, words.name)
    self.name = Theme.input(content, 300, Codec.longestName, 32)
end

function Form:buildSeats(content)
    self.seatsRow = caption(content, words.seats)
    self.steppers = {}
    for index, role in ipairs(Roster.order) do
        local stepper = Theme.stepper(content, function(delta)
            self.draft.seats[role] = self.draft.seats[role] + delta
            self:refresh()
        end)
        stepper.caption = Theme.textLine(content, "body", roleColors[role])
        stepper.caption:SetText(L.calendarRoles[role])
        self.steppers[index] = stepper
    end
    self.total = Theme.textLine(content, "body", colors.secondary)
end

function Form:buildLeads(content)
    self.leadsRow = caption(content, words.leads, words.leadsAbout)
    for index = 1, Codec.mostLeads do
        local chip = Theme.filterChip(content, "", 100, function()
            table.remove(self.draft.leads, index)
            self:refresh()
        end, 30)
        self.leadChips[index] = chip
    end
    self.addLead = Theme.actionButton(content, "secondary", words.lead, 110, function()
        self:pickLead()
    end, 30)
end

-- Who is in from the start: the roster of the version before, another one, or nobody.
function Form:buildSource(content)
    self.sourceRow = caption(content, words.source, words.sourceAbout)
    local blank = {}
    for index = 1, Roster.most + 2 do
        blank[index] = ""
    end
    self.source = Theme.choices(content, blank, function(index)
        self.sourceIndex = index
        self:refresh()
    end)
end

-- Who may lead: those who decide on the rosters.
function Form:pickLead()
    local core, rows, taken = self.core, {}, {}
    for _, guid in ipairs(self.draft.leads) do
        taken[guid] = true
    end
    for guid, member in pairs(core.roster.members) do
        if member.target and not taken[guid] and core.raidRoster:decides(guid) then
            rows[#rows + 1] = { id = guid, name = member.target }
        end
    end
    self.picker:open(words.leads, function(query)
        return (addon.NameCatalog.results(rows, query))
    end, function(row)
        table.insert(self.draft.leads, row.id)
        self:refresh()
    end)
end

--- Another content writes the name and the seats, unless the player wrote others.
function Form:chooseContent(content)
    local draft, before = self.draft, self.draft.content
    local typed = addon.trim(self.name:GetText() or "")
    if typed == "" or before and typed == Page.contentName(self.core, before) then
        self.name:SetText(Page.contentName(self.core, content))
    end
    local usual, same = before and Roster.usualSeats(before), true
    for _, role in ipairs(Roster.order) do
        same = same and (not usual or draft.seats[role] == usual[role])
    end
    if same then
        draft.seats = Roster.usualSeats(content)
    end
    draft.content = content
end

--- Opens the form: for `roster`, or for a new one of `content`.
function Form:show(roster, content)
    local core, service = self.core, self.core.raidRoster
    self.roster, self.sources, self.sourceIndex = roster, {}, 1
    self.draft = { seats = { T = 0, H = 0, D = 0 }, leads = {}, state = "o" }
    self.name:SetText("")
    if roster then
        self.draft.content, self.draft.state = roster.content, roster.state
        for _, role in ipairs(Roster.order) do
            self.draft.seats[role] = roster.seats[role]
        end
        for index, guid in ipairs(roster.leads) do
            self.draft.leads[index] = guid
        end
        self.name:SetText(roster.name)
    else
        self:chooseContent(content or Roster.contents[1])
        self.draft.leads[1] = core.character
        local list, former = service:list(), 0
        for _ in pairs(service:formerMembers()) do
            former = former + 1
        end
        if not list[1] and former > 0 then
            self.sources[1] = { "former", words.former:format(former) }
        end
        for _, entry in ipairs(list) do
            local count = #(service:rows(entry.roster))
            if count > 0 then
                self.sources[#self.sources + 1] = {
                    entry.roster.id,
                    words.roster:format(Widgets.display(entry.roster.name), count),
                }
            end
        end
        self.sources[#self.sources + 1] = { nil, words.empty }
        -- Only who was in the roster before is carried without asking.
        self.sourceIndex = self.sources[1][1] == "former" and 1 or #self.sources
    end
    self.scroll:SetVerticalScroll(0)
    self.frame:Show()
    self:refresh()
end

function Form:refresh()
    local draft, total = self.draft, 0
    Theme.setText(self.title, self.roster and text.changeTitle or text.new)
    Theme.setText(self.save, self.roster and words.save or words.create)
    self.save:SetWidth(width(self.save.label) + 40)
    Theme.setText(self.contentRow.about, self.roster and "" or words.contentAbout)
    for index, key in ipairs(Roster.contents) do
        -- A roster does one thing: to do another one makes another roster.
        self.content.buttons[index]:SetShown(not self.roster or key == draft.content)
        if key == draft.content then
            Theme.selectChoice(self.content, index)
        end
    end
    for _, role in ipairs(Roster.order) do
        total = total + draft.seats[role]
    end
    for index, role in ipairs(Roster.order) do
        local seats = draft.seats[role]
        Theme.setStepper(self.steppers[index], seats, 0, seats + Codec.mostSeats - total)
    end
    Theme.setText(self.total, words.total:format(total))
    for index, chip in ipairs(self.leadChips) do
        local member = self.core.roster.members[draft.leads[index]]
        chip:SetShown(draft.leads[index] ~= nil)
        Theme.setText(chip, Widgets.memberName(member) .. "  ×")
        chip:SetWidth(width(chip.label) + 24)
        if member then
            chip.label:SetTextColor(unpack(Theme.classColor(member.classID)))
        end
    end
    self.addLead:SetShown(#draft.leads < Codec.mostLeads)
    for index, control in ipairs(self.source.buttons) do
        local source = self.sources[index]
        control:SetShown(source ~= nil)
        Theme.setText(control, source and source[2] or "")
    end
    Theme.selectChoice(self.source, self.sourceIndex)
    Theme.selectChoice(self.open, draft.state == "o" and 1 or 2)
    self.remove:SetShown(self.roster ~= nil)
    self:arrange()
end

function Form:arrange()
    local room, place = Widgets.layScroll(self.scroll)
    if not room then
        return
    end
    local beside = room >= wide
    local left = beside and captionWidth or 0
    local y = 52
    place(self.title, 0, 6)
    place(self.rule, 0, y, room)
    y = y + 20
    -- A caption and, beside it or under it, what `draw(x, y, width)` places.
    local function row(head, shown, draw)
        head.title:SetShown(shown)
        if head.about then
            head.about:SetShown(shown)
        end
        if not shown then
            return
        end
        place(head.title, 0, y + 6)
        local top, height = y + 30, 30
        if head.about then
            place(head.about, 0, top, beside and captionWidth - 30 or room)
            height = 30 + math.ceil(head.about:GetStringHeight() or 14)
        end
        local start = beside and y or y + height + 6
        local used = draw(left, start, room - left)
        y = math.max(y + height, start + used) + rowGap
    end
    row(self.contentRow, true, function(x, top, size)
        place(self.content, x, top)
        return Theme.layoutChoices(self.content, size)
    end)
    row(self.nameRow, true, function(x, top, size)
        place(self.name, x, top, math.min(size, 420))
        return 32
    end)
    row(self.seatsRow, true, function(x, top, size)
        local start, line = x, top
        for _, stepper in ipairs(self.steppers) do
            local name = width(stepper.caption) + 10
            if start > x and start + name + 96 > x + size then
                start, line = x, line + 38
            end
            place(stepper.caption, start, line + 7)
            place(stepper, start + name, line)
            start = start + name + 96 + 22
        end
        if start + width(self.total) > x + size then
            start, line = x, line + 38
        end
        place(self.total, start, line + 7)
        return line - top + 30
    end)
    row(self.leadsRow, true, function(x, top, size)
        local start, line = x, top
        for _, control in ipairs({ self.leadChips[1], self.leadChips[2], self.leadChips[3], self.addLead }) do
            if control:IsShown() then
                if start > x and start + control:GetWidth() > x + size then
                    start, line = x, line + 36
                end
                place(control, start, line)
                start = start + control:GetWidth() + 8
            end
        end
        return line - top + 30
    end)
    self.source:SetShown(self.roster == nil)
    row(self.sourceRow, self.roster == nil, function(x, top, size)
        place(self.source, x, top)
        return Theme.layoutChoices(self.source, size)
    end)
    self.open:SetShown(self.roster ~= nil)
    row(self.openRow, self.roster ~= nil, function(x, top, size)
        place(self.open, x, top)
        return Theme.layoutChoices(self.open, size)
    end)
    y = y + 6
    place(self.save, left, y)
    local x = left + self.save:GetWidth() + 10
    place(self.cancel, x, y)
    x = x + self.cancel:GetWidth() + 10
    if self.remove:IsShown() then
        local fits = x + self.remove:GetWidth() <= room
        y = fits and y or y + 44
        place(self.remove, fits and room - self.remove:GetWidth() or left, y)
    end
    Widgets.fitScroll(self.scroll, y + 50)
end

--- Makes the roster or changes it; why not, when it cannot be done.
function Form:finish()
    local draft, service = self.draft, self.core.raidRoster
    draft.name = addon.trim(self.name:GetText() or "")
    local total = draft.seats.T + draft.seats.H + draft.seats.D
    if not Codec.validName(draft.name) or total < 1 then
        self.go.refused(words.wrong)
        return
    end
    if self.roster then
        if service:change(self.roster.id, draft) then
            self.go.close(self.roster.id)
        else
            self.go.refused(text.refused)
        end
        return
    elseif #service:list() >= Roster.most then
        self.go.refused(words.many)
        return
    end
    local id = service:create(draft, self.sources[self.sourceIndex][1])
    if id then
        self.go.close(id)
    else
        self.go.refused(text.refused)
    end
end

function Form:askClose()
    local roster = self.roster
    self.confirm:ask({
        title = words.closeTitle:format(Widgets.display(roster.name)),
        text = words.closeText,
        back = words.cancel,
        actions = {
            {
                words.close,
                "remove",
                function()
                    if self.core.raidRoster:change(roster.id, { state = "x" }) then
                        self.go.close(nil)
                    else
                        self.go.refused(text.refused)
                    end
                end,
            },
        },
    })
end
