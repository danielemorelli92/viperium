local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, display = Theme.colors, addon.Widgets.display
local Squads, Words, Page = addon.Squads, addon.CalendarWords, addon.RosterPage
local says, Ready = L.roster, addon.RaidReady

-- Gilda › Raid di gilda: the rosters of the guild (RosterPage). Of the one open: its raid,
-- the line of the player (GoalsWeek), who asks to come in (GoalsProposals), the evenings
-- when most are there (GoalsEvenings) or, with a date, who can enter it (GoalsEntry), the
-- names (GoalsRoster) and how far the equipment of its squad is from the best one before
-- the raids. Everybody sees the totals, member by member is for the officers.
local View = {}
View.__index = View
addon.GoalsView = View

local heroHeight, rowHeight, lineHeight, memberHeight = 116, 54, 34, 30
local gap = 36

local line, title = Theme.textLine, Theme.blockTitle

-- A bar with one or two coloured shares.
local function meter(parent, height)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(height)
    Theme.rectangle(bar, colors.divider):SetAllPoints()
    bar.parts = {}
    for index, color in ipairs({ colors.success, colors.gold }) do
        local part = Theme.rectangle(bar, color, "ARTWORK")
        part:SetPoint("TOP")
        part:SetPoint("BOTTOM")
        bar.parts[index] = part
    end
    function bar.set(_, width, shares)
        bar:SetWidth(width)
        local x = 0
        for index, part in ipairs(bar.parts) do
            local size = math.max(0, math.min(1, shares[index] or 0)) * width
            part:SetShown(size >= 1)
            part:ClearAllPoints()
            part:SetPoint("TOPLEFT", x, 0)
            part:SetSize(math.max(1, size), height)
            x = x + size
        end
    end
    return bar
end

--- go = { guide(raid), event(key), plan(wanted), members(), member(guid) }; `wanted` is
--- what CalendarView:plan takes.
function View.new(core, frame, heading, go)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({
        core = core,
        pane = pane,
        go = go,
        totals = {},
        goals = {},
        members = {},
    }, View)
    self.squads = Squads.of(core)
    self:buildHero()
    self.scroll = Widgets.scrollFrame(pane)
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    self.tabs = addon.GoalsTabs.new(content, core, function(id)
        self:choose(id)
    end)
    self:buildBar(content)
    self:buildBlocks(content)
    self.squadTitle = title(content, L.goalsSquad)
    self.squadCounts = {}
    for index, color in ipairs({ colors.successText, colors.goldTitle, colors.secondary }) do
        self.squadCounts[index] = line(content, "body", color)
    end
    self.squadBar = meter(content, 12)
    self.totalTitle = title(content, L.goalsTotal)
    self.picker = addon.NamePicker.new(pane)
    self.shared = Theme.text(content, "meta", colors.muted)
    self.shared:SetWordWrap(true)
    self.shared:SetText(L.goalsShared)
    self.otherTitle = title(content, L.goalsOthers)
    self.detailTitle = title(content, L.goalsDetails)
    self.detailHint = line(content, "body", colors.muted)
    self.detailHint:SetText(L.goalsDetailsHint)
    self.scroll:HookScript("OnSizeChanged", function()
        if self.scroll:IsVisible() then
            self:arrange()
        end
    end)
    -- One member at a time, so that a large squad never holds the game.
    pane:SetScript("OnUpdate", function()
        local now = core.platform:time() or 0
        if now >= (self.nextRead or 0) then
            self.nextRead = now + 0.1
            if self.squads:advance(self.guids, now) then
                self:refresh()
            end
        end
    end)
    self.guids = { core.character }
    return self
end

-- The blocks of the roster, each with what its clicks do.
function View:buildBlocks(content)
    local service = self.core.raidRoster
    local function say(name)
        return function(...)
            self:told(service[name](service, ...))
        end
    end
    local function onRoster(name)
        return function()
            self:told(self.shown.roster ~= nil and service[name](service, self.shown.roster.id))
        end
    end
    self.week = addon.GoalsWeek.new(content, {
        toggle = say("toggle"),
        confirm = say("confirm"),
        always = say("always"),
        hours = say("hours"),
        propose = onRoster("propose"),
        leave = onRoster("leave"),
    })
    self.proposals = addon.GoalsProposals.new(content, {
        decide = function(rows, inside)
            self:told(Page.decide(self.core, self.shown.roster, rows, inside))
        end,
        member = self.go.member,
    })
    self.evenings = addon.GoalsEvenings.new(content, {
        choose = function(day)
            self.day = day
            self:refresh()
        end,
        plan = function(evening)
            self:plan(evening)
        end,
        back = function()
            self.again = nil
            self:refresh()
        end,
    })
    for _, block in ipairs({ self.week, self.proposals }) do
        function block.changed()
            self:refresh()
        end
    end
    self.entering = addon.GoalsEntry.new(content)
    local change, new, guide = self:links()
    self.roster = addon.GoalsRoster.new(content, {
        edit = function()
            Page.pick(self.core, self.picker, self.shown.roster, function(done)
                self:told(done)
            end)
        end,
        member = self.go.member,
    }, { { says.change, change }, { says.new, new }, { L.goalsGuide, guide } })
end

-- What the links of a roster do: change it, a new one, the guide of its raid.
function View:links()
    return function()
        self:openForm(self.shown.roster)
    end, function()
        self:openForm(nil)
    end, function()
        self.go.guide(self.shown.raid)
    end
end

-- The two buttons of a roster, over its picture or in the bar under the cards.
function View:headButtons(parent)
    return Theme.actionButton(parent, "primary", "", 130, function()
        self:lead()
    end, 30),
        Theme.actionButton(parent, "secondary", "", 130, function()
            if self.shown.date then
                self.again, self.day = true, nil
                self:refresh()
            else
                self:openForm(self.shown.roster)
            end
        end, 30)
end

function View:buildHero()
    local band = addon.PageParts.band(self.pane, self.core, heroHeight, 0.62)
    band:SetPoint("TOPLEFT", 0, 0)
    band:SetPoint("TOPRIGHT", 0, 0)
    self.band = band
    local top = band.top
    self.kicker = line(top, "body", colors.mint)
    self.kicker:SetPoint("TOPLEFT", 18, -14)
    self.name = line(top, "banner", colors.goldBright)
    self.name:SetPoint("TOPLEFT", 18, -36)
    self.when = line(top, "body", colors.railText)
    self.when:SetPoint("BOTTOMLEFT", 18, 15)
    self.main, self.second = self:headButtons(top)
    local change, new, guide = self:links()
    self.change = Theme.link(top, says.change, change)
    self.new = Theme.link(top, says.new, new)
    self.guide = Theme.link(top, L.goalsGuide, guide)
end

-- With many rosters there is no large picture: the date and its buttons in a low bar.
function View:buildBar(content)
    local bar = CreateFrame("Frame", nil, content)
    bar:SetHeight(48)
    Theme.roundBox(bar, colors.surface, colors.divider)
    bar.when = line(bar, "body", colors.text)
    bar.when:SetPoint("LEFT", 14, 0)
    bar.main, bar.second = self:headButtons(bar)
    self.bar = bar
end

--- The gold button: the answer to the date, a date for a raid without a roster, or the
--- first roster.
function View:lead()
    local shown = self.shown
    if shown.date then
        self.go.event(shown.date.key)
    elseif shown.raid then
        self.go.plan({ content = shown.raid })
    else
        self:openForm(nil)
    end
end

function View:plan(evening)
    local at = self.core.platform:serverTime()
    if evening and at then
        self.go.plan(Page.plan(self.shown.roster, evening, at))
    end
end

function View:openForm(roster)
    if not self.form then
        self.form = addon.RosterForm.new(self.core, self.pane, {
            close = function(id)
                self.form.frame:Hide()
                self.wanted = id
                self:refresh()
            end,
            refused = Widgets.printLine,
        })
    end
    self.form:show(roster, not roster and not self.shown.roster and self.shown.raid or nil)
    self:refresh()
end

local function raidName(self, key)
    return display(addon.DungeonCatalogue.name(self.core.platform, key) or "")
end

--- Opens the page on a roster, by its id, or on a raid ("onyxiasLair"); without one it
--- goes back to the first roster of the player.
function View:choose(wanted)
    self.wanted, self.day, self.again = wanted, nil, nil
    if self.form then
        self.form.frame:Hide()
    end
    self.scroll:SetVerticalScroll(0)
    self:refresh()
end

local function slotName(slot)
    return L.goalsSlots[slot] or L.equipmentSlots[slot]
end

function View:total(index)
    local row = self.totals[index]
    if not row then
        row = CreateFrame("Frame", nil, self.scroll.content)
        row:SetHeight(lineHeight)
        row.name = line(row, "body", colors.text)
        row.name:SetPoint("LEFT")
        row.bar = meter(row, 8)
        row.count = line(row, "body", colors.text)
        row.count:SetPoint("RIGHT")
        row.count:SetJustifyH("RIGHT")
        self.totals[index] = row
    end
    return row
end

function View:drawTeam(at)
    local date = self.shown.date
    local team = date and date.raid and self.squads:team(date, at) or nil
    self.team = team
    if team then
        self.squads:request(team)
    end
    self.prepared = team and Ready.team(self.core, date, team)
    Theme.setText(
        self.shared,
        self.prepared and L.raidPrepared.about .. " " .. L.goalsShared or L.goalsShared
    )
    local texts = team
            and {
                self.prepared and team.rows[1] and Ready.count(self.prepared) or "",
                team.average and L.goalsAverage:format(team.average) or "",
                L.goalsRead:format(team.read, #team.rows),
            }
        or {}
    for index, text in ipairs(self.squadCounts) do
        Theme.setText(text, texts[index] or "")
    end
    local slots = team and team.slots or {}
    self.slotCount = math.min(4, #slots)
    for index = 1, self.slotCount do
        local slot, row = slots[index], self:total(index)
        row.entry = { count = slot.count, total = team.read }
        Theme.setText(row.name, slot.name)
        Theme.setText(row.count, L.goalsLack:format(slot.count, team.read))
    end
    for index, row in ipairs(self.totals) do
        row:SetShown(index <= self.slotCount)
    end
end

-- After a click: the page again, or why nothing happened.
function View:told(done)
    if not done then
        Widgets.printLine(L.roster.refused)
    end
    self:refresh()
end

function View:goal(index)
    local row = self.goals[index]
    if row then
        return row
    end
    row = CreateFrame("Button", nil, self.scroll.content)
    row:SetHeight(rowHeight - 14)
    Theme.line(row, "BOTTOM", colors.divider)
    Theme.roundHover(row)
    row:SetScript("OnClick", function()
        if row.entry.open then
            row.entry.open()
        end
    end)
    row.name = line(row, "body", colors.text)
    row.name:SetPoint("LEFT", 4, 0)
    row.bar = meter(row, 8)
    row.count = line(row, "body", colors.secondary)
    row.count:SetPoint("RIGHT", -4, 0)
    row.count:SetJustifyH("RIGHT")
    self.goals[index] = row
    return row
end

function View:drawOthers(at)
    local shown, rows, dated, loose, listed = self.shown, {}, {}, {}, {}
    for _, date in ipairs(shown.dates) do
        if date.raid then
            dated[date.raid] = dated[date.raid] or date
            loose[date.raid] = loose[date.raid] or not date.roster and date or nil
        end
    end
    for _, entry in ipairs(#shown.list > 1 and shown.list or {}) do
        listed[entry.roster.content] = true
    end
    for _, key in ipairs(Squads.order) do
        local alone = key == shown.raid and not shown.roster
        -- The raid of a roster that is here already has a row for the date that nobody
        -- gave to a roster: it opens the event.
        local here = key == shown.raid or listed[key]
        local date = here and loose[key] or not here and dated[key] or nil
        if not alone and (date or not here) then
            rows[#rows + 1] = {
                name = raidName(self, key),
                count = date and Words.sentence(Words.shortMoment(date.event.start, at)) or L.goalsNoDate,
                open = function()
                    if here then
                        self.go.event(date.key)
                    else
                        self:choose(key)
                    end
                end,
            }
        end
    end
    for _, goal in ipairs(self.squads:others(shown.date and shown.date.event.capacity)) do
        if goal.key == "level" then
            rows[#rows + 1] = {
                name = L.goalsLevel:format(goal.total, Squads.level),
                share = goal.count / goal.total,
                count = L.goalsLevelCount:format(goal.count, goal.total),
                open = self.go.members,
            }
        else
            rows[#rows + 1] = {
                name = L.goalsCraft:format(display(addon.GameNames.profession(goal.name))),
                share = goal.count / goal.total,
                count = L.goalsCraftCount:format(Widgets.memberName(goal.member), goal.count),
                open = self.go.members,
            }
        end
    end
    self.goalCount = #rows
    for index, entry in ipairs(rows) do
        local row = self:goal(index)
        row.entry = entry
        Theme.setText(row.name, entry.name)
        Theme.setText(row.count, entry.count)
    end
    for index, row in ipairs(self.goals) do
        row:SetShown(index <= #rows)
    end
end

function View:member(index)
    local row = self.members[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, self.scroll.content)
    row:SetHeight(memberHeight)
    Theme.line(row, "BOTTOM", colors.divider)
    row.name = line(row, "body", colors.text)
    row.name:SetPoint("LEFT", 4, 0)
    row.role = line(row, "meta", colors.secondary)
    row.percent = line(row, "body", colors.goldTitle)
    row.percent:SetJustifyH("RIGHT")
    row.missing = line(row, "body", colors.secondary)
    self.members[index] = row
    return row
end

function View:drawMembers()
    local rows = self.officer and self.team and self.team.rows or {}
    self.memberCount = #rows
    for index, entry in ipairs(rows) do
        local row, fit = self:member(index), entry.fit
        local text = L.goalsMemberState[entry.state]
        if fit then
            local names, seen = {}, {}
            for _, piece in ipairs(fit.gaps) do
                local name = slotName(piece.slot)
                if #names < 3 and not seen[name] then
                    seen[name] = true
                    names[#names + 1] = name
                end
            end
            text = #names > 0 and L.goalsImproves:format(table.concat(names, ", "))
                or fit.percent < 100 and L.goalsMemberNear
                or L.goalsMemberDone
        end
        if self.prepared then
            local found = self.prepared.byGuid[entry.guid]
            -- Of who has told nothing the sentence says why.
            text = (fit or found.lacks[1]) and addon.joined(Ready.line(found), fit and text) or text
        end
        Theme.setText(row.name, Widgets.memberName(entry.member))
        row.name:SetTextColor(unpack(Theme.classColor(entry.member.classID)))
        Theme.setText(row.role, L.calendarRoles[entry.role] or "")
        Theme.setText(row.percent, fit and L.goalsShare:format(fit.percent) or "–")
        Theme.setText(row.missing, text or "")
    end
    for index, row in ipairs(self.members) do
        row:SetShown(index <= #rows)
    end
end

-- The squad: how many come and how ready they are on the average.
local function arrangeSquad(self, put, y, width)
    put(self.squadTitle, 0, y)
    local sizes, room = {}, width - math.ceil(Theme.textWidth(self.squadTitle, 8)) - 12
    for index, text in ipairs(self.squadCounts) do
        local size = (text:GetText() or "") ~= "" and math.ceil(Theme.textWidth(text, 7)) + 2 or 0
        -- In a narrow window the last ones give way.
        size = size <= room and size or 0
        sizes[index], room = size, room - size - 18
        text:SetShown(size > 0)
    end
    local x = 0
    for index = #self.squadCounts, 1, -1 do
        local text, size = self.squadCounts[index], sizes[index]
        text:ClearAllPoints()
        text:SetPoint("TOPRIGHT", self.scroll.content, "TOPLEFT", width - x, -y - 3)
        x = x + size + (size > 0 and 18 or 0)
    end
    put(self.squadBar, 0, y + 30)
    self.squadBar:set(width, { 0, (self.team.average or 0) / 100 })
    return y + 60
end

-- What the squad misses for each slot and what it shares: two columns side by
-- side, or one under the other in a narrow window.
local function arrangeSlots(self, put, y, width)
    local wide = width >= 760 and self.slotCount > 0
    local left = wide and math.floor((width - gap) * 0.6) or width
    local bottom = y
    if self.slotCount > 0 then
        put(self.totalTitle, 0, y)
        bottom = y + 30
    else
        self.totalTitle:Hide()
    end
    local name = math.min(210, math.floor(left * 0.46))
    for index = 1, self.slotCount do
        local row = self.totals[index]
        put(row, 0, bottom, left)
        row.name:SetWidth(name)
        row.count:SetWidth(110)
        row.bar:ClearAllPoints()
        row.bar:SetPoint("LEFT", name + 8, 0)
        row.bar:set(math.max(20, left - name - 134), { 0, row.entry.count / row.entry.total })
        bottom = bottom + lineHeight
    end
    local side = wide and y + 4 or bottom + 8
    put(self.shared, wide and left + gap or 0, side, wide and width - gap - left or width)
    side = side + math.ceil(self.shared:GetStringHeight() or 28) + 6
    return math.max(bottom, side) + 20
end

-- Who misses what, for who leads.
local function arrangeMembers(self, put, y, width)
    if self.memberCount == 0 then
        self.detailTitle:Hide()
        self.detailHint:Hide()
        return y
    end
    put(self.detailTitle, 0, y)
    self.detailHint:ClearAllPoints()
    self.detailHint:SetPoint("LEFT", self.detailTitle, "RIGHT", 12, -1)
    self.detailHint:Show()
    y = y + 28
    for index = 1, self.memberCount do
        local row = self.members[index]
        put(row, 0, y, width)
        row.name:SetWidth(170)
        row.role:SetPoint("LEFT", 184, 0)
        row.role:SetWidth(90)
        row.percent:SetPoint("LEFT", 278, 0)
        row.percent:SetWidth(48)
        row.missing:SetPoint("LEFT", 344, 0)
        row.missing:SetWidth(math.max(40, width - 348))
        y = y + memberHeight
    end
    return y + 20
end

-- The other goals of the guild.
local function arrangeGoals(self, put, y, width)
    put(self.otherTitle, 0, y)
    y = y + 28
    local name, count = math.floor(width * 0.42), math.floor(width * 0.25)
    for index = 1, self.goalCount do
        local row = self.goals[index]
        local share = row.entry.share
        put(row, 0, y, width)
        row.name:SetWidth(name)
        row.count:SetWidth(share and count or width - name - 16)
        row.bar:SetShown(share ~= nil)
        if share then
            row.bar:ClearAllPoints()
            row.bar:SetPoint("LEFT", name + 16, 0)
            row.bar:set(math.max(20, width - name - count - 40), { 0, share })
        end
        y = y + rowHeight - 14
    end
    return y
end

-- The buttons at the right end of the picture or of the bar; where they begin.
local function arrangeHead(head, room, words, brief, lift)
    local edge = -14
    for _, button in ipairs({ head.second, head.main }) do
        if button:IsShown() then
            button:ClearAllPoints()
            button:SetPoint(lift and "BOTTOMRIGHT" or "RIGHT", edge, lift or 0)
            edge = edge - button:GetWidth() - 10
        end
    end
    head.when:SetPoint("RIGHT", edge - 4, 0)
    Theme.setText(head.when, words)
    if brief and Theme.textWidth(head.when, 7) > room + edge - 24 then
        -- Who leads gives way to the date.
        Theme.setText(head.when, brief)
    end
end

-- The links over the picture, from the right.
function View:arrangeLinks()
    local edge = -16
    for _, link in ipairs({ self.new, self.change, self.guide }) do
        if link:IsShown() then
            link:ClearAllPoints()
            link:SetPoint("TOPRIGHT", edge, -9)
            edge = edge - link:GetWidth() - 18
        end
    end
    self.name:SetPoint("RIGHT", -18, 0)
end

function View:arrange()
    local shown = self.shown
    if not shown then
        return
    end
    self.scroll:SetPoint("TOPLEFT", 0, self.band:IsShown() and -heroHeight - 14 or 0)
    local width, place = Widgets.layScroll(self.scroll)
    if not width then
        return
    end
    local function put(region, ...)
        place(region, ...)
        region:Show()
    end
    arrangeHead(self, width, self.words, self.brief, 14)
    self:arrangeLinks()
    local y = self.tabs:arrange(width)
    if y > 0 then
        place(self.tabs.frame, 0, 0)
        y = y + 14
    end
    if self.bar:IsShown() then
        place(self.bar, 0, y, width)
        arrangeHead(self.bar, width, self.words, self.brief)
        y = y + 48 + 10
    end
    place(self.week.frame, 0, y)
    y = y + self.week:arrange(width) + 10
    place(self.proposals.frame, 0, y)
    local proposals = self.proposals:arrange(width)
    y = y + proposals + (proposals > 0 and 10 or 0) + 10
    place(self.evenings.frame, 0, y)
    local evenings = self.evenings:arrange(width)
    y = y + evenings + (evenings > 0 and 22 or 0)
    if self.entering.found then
        place(self.entering.frame, 0, y)
        y = y + self.entering:arrange(width) + 22
    end
    place(self.roster.frame, 0, y)
    local names = self.roster:arrange(width)
    y = y + names + (names > 0 and 26 or 0)
    if self.team then
        y = arrangeSlots(self, put, arrangeSquad(self, put, y, width), width)
    else
        for _, region in ipairs({ self.squadTitle, self.squadBar, self.shared, self.totalTitle }) do
            region:Hide()
        end
    end
    y = arrangeGoals(self, put, arrangeMembers(self, put, y, width), width)
    Widgets.fitScroll(self.scroll, y + 8)
end

-- Under the name: the date and who leads, or what there is to do without a roster.
local function headWords(self, shown)
    local core, date, roster = self.core, shown.date, shown.roster
    local about = roster and Page.about(core, roster) or nil
    if date and not roster then
        local owner = core.roster.members[date.event.owner]
        return L.goalsWhen:format(
            Words.sentence(Words.moment(date.event.start)),
            date.event.capacity,
            Widgets.memberName(owner)
        )
    elseif date then
        local when = Words.sentence(Words.moment(date.event.start))
        return addon.joined(when, about), when
    elseif roster then
        return about
    elseif shown.raid then
        return L.goalsNoDate
    elseif not shown.edits then
        return says.noneMember
    end
    local former = 0
    for _ in pairs(core.raidRoster:formerMembers()) do
        former = former + 1
    end
    return former > 0 and says.noneFormer:format(former) or says.noneOfficer
end

function View:drawHead()
    local shown, core = self.shown, self.core
    local date, roster, edits = shown.date, shown.roster, shown.edits
    local many = #shown.list > 1 and roster ~= nil
    self.band:SetShown(not many)
    self.bar:SetShown(many)
    self.words, self.brief = headWords(self, shown)
    local lead, second
    if date then
        local answer = date.record.responses[core.character]
        lead = answer and answer.status ~= "N" and L.goalsEvent or L.calendarReply
        second = edits and roster and not self.again and says.again or nil
    elseif not roster and edits then
        lead = shown.raid and L.goalsPlan or says.new
    elseif edits and not many then
        second = says.change
    end
    for _, head in ipairs({ self, self.bar }) do
        for _, button in ipairs({ { head.main, lead }, { head.second, second } }) do
            button[1]:SetShown(button[2] ~= nil)
            Theme.setText(button[1], button[2] or "")
            button[1]:SetWidth(math.ceil(Theme.textWidth(button[1].label, 7)) + 30)
        end
    end
    self.guide:SetShown(shown.raid ~= nil)
    self.new:SetShown(edits and (roster ~= nil or shown.raid ~= nil))
    self.change:SetShown(edits and roster ~= nil and date ~= nil)
    for index, link in ipairs(self.roster.links) do
        link:SetShown(many and (index == 3 and shown.raid ~= nil or index < 3 and edits))
    end
    if many then
        return
    end
    local picture = roster and roster.id or shown.raid or "none"
    if self.pictured ~= picture then
        self.pictured = picture
        local content = roster and roster.content or shown.raid or "barrowDeeps"
        self.band.art:set(addon.GoalsTabs.subject({ content = content }))
    end
    Theme.setText(self.kicker, date and L.goalsKicker or roster and says.kicker or L.goalsKickerNone)
    Theme.setText(
        self.name,
        roster and display(roster.name) or shown.raid and raidName(self, shown.raid) or says.none
    )
end

function View:refresh()
    local core = self.core
    local at = core:verified() and core.platform:serverTime()
    if not at then
        return
    end
    local editing = self.form ~= nil and self.form.frame:IsShown()
    self.scroll:SetShown(not editing)
    if editing then
        self.band:Hide()
        return
    end
    self.officer = core.policy:displayModerates() and true or false
    local shown = Page.read(core, at, { wanted = self.wanted, day = self.day, again = self.again })
    self.shown = shown
    shown.missing = shown.standing ~= "out" and Page.lacks(core, shown.roster, shown.own) or nil
    self:drawTeam(at)
    self.guids = Page.guids(core, shown, self.team)
    Page.request(core, shown)
    self:drawHead()
    self.tabs:draw(shown, at)
    self.week:draw(shown, not self.main:IsShown() and not (shown.edits and shown.evening))
    self.proposals:draw(core, shown)
    self.evenings:draw(shown)
    self.entering:draw(shown.found)
    self.roster:draw(shown)
    self:drawMembers()
    self:drawOthers(at)
    self:arrange()
end
