local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, display = Theme.colors, addon.Widgets.display
local Squads, Words, Date = addon.Squads, addon.CalendarWords, addon.CalendarDate
local Ready = addon.RaidReady
-- The raid the evenings are counted for while none is in the calendar: the one
-- that needs the fewest people.
local smallest = "barrowDeeps"

-- Gilda › Raid di gilda: the next raid, who can enter it (GoalsEntry), who wants to
-- come to the raids and on which evenings (GoalsRoster) and how far the equipment of its
-- squad is from the best one available before the raids. Everybody sees the totals,
-- member by member is for the officers.
local View = {}
View.__index = View
addon.GoalsView = View
View.smallest = smallest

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

--- go = { guide(raid), event(key), plan(raid, day), members(), member(guid) }.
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
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -heroHeight - 14)
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    self.entering = addon.GoalsEntry.new(content)
    self.squadTitle = title(content, L.goalsSquad)
    self.squadCounts = {}
    for index, color in ipairs({ colors.successText, colors.goldTitle, colors.secondary }) do
        self.squadCounts[index] = line(content, "body", color)
    end
    self.squadBar = meter(content, 12)
    self.totalTitle = title(content, L.goalsTotal)
    self.roster = addon.GoalsRoster.new(content, {
        say = function(evenings)
            self:told(core.raidRoster:say(evenings))
        end,
        edit = function()
            self:editRoster()
        end,
        member = go.member,
    })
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
            if self.squads:advance(self.team and self.team.guids or self.alone, now) then
                self:refresh()
            end
        end
    end)
    self.alone = { core.character }
    return self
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
    self.guide = Theme.actionButton(top, "secondary", L.goalsGuide, 170, function()
        self.go.guide(self.raid)
    end, 30)
    self.main = Theme.actionButton(top, "primary", "", 130, function()
        if self.entry then
            self.go.event(self.entry.key)
        else
            self.go.plan(self.raid, self.goodDay)
        end
    end, 30)
end

local function raidName(self, key)
    return display(addon.DungeonCatalogue.name(self.core.platform, key) or "")
end

--- Opens the page on a raid of the squad ("onyxiasLair"); without one it goes
--- back to the next raid.
function View:choose(raid)
    self.wanted = raid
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
    local entry = self.entry
    local team = entry and self.squads:team(entry, at)
    self.team = team
    if team then
        self.squads:request(team)
    end
    self.prepared = team and Ready.team(self.core, entry, team)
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

-- After a click on the roster: the page again, or why nothing happened.
function View:told(done)
    if not done then
        Widgets.printLine(L.roster.refused)
    end
    self:refresh()
end

--- Any member of the guild, to add to the roster or to take away.
function View:editRoster()
    local core = self.core
    local roster, rows = core.raidRoster, {}
    for guid, member in pairs(core.roster.members) do
        if member.target then
            rows[#rows + 1] = {
                id = guid,
                name = member.target,
                detail = (roster:of(guid)) and L.roster.remove or L.roster.add,
            }
        end
    end
    self.picker:open(L.roster.edit, function(query)
        return (addon.NameCatalog.results(rows, query))
    end, function(row)
        local role = addon.RaidRoster.rolesOf(core.profiles:memberProfile(row.id)):sub(1, 1)
        self:told(roster:decide(row.id, not roster:of(row.id), role ~= "" and role or nil))
    end)
end

-- The civil midnight of the next such evening.
local function nextDay(weekday, at)
    local civil = Date.toRome(at)
    local today = select(6, Date.parts(civil))
    return Date.midnight(civil) + (weekday - today) % 7 * Date.day
end

View.nextDay = nextDay

function View:drawRoster(at)
    local core, entry, me = self.core, self.entry, self.core.character
    local roster = core.raidRoster
    local rows = roster:rows()
    local found, plan, best
    self.goodDay, self.hint = nil, nil
    local seats = addon.CalendarPlan.seats[self.named or smallest]
    seats = { T = seats[2], H = seats[3], D = seats[4] }
    if entry then
        found = addon.GoalsEntry.read(core, entry, rows, at)
        addon.GoalsEntry.request(core, rows)
    else
        plan, best = addon.RaidRoster.plan(rows, seats)
        if best then
            local weekday = best.evening.weekday
            self.goodDay = nextDay(weekday, at)
            self.hint = L.roster.best:format(
                L.calendarWeekdayNames[weekday],
                best.total,
                addon.GoalsRoster.lacking(best.lacks)
            )
        end
    end
    self.entering:draw(found)
    self.roster:draw({
        rows = rows,
        own = { roster:of(me) },
        plan = plan,
        best = best,
        seats = seats,
        entry = found,
        edits = roster:decides(nil, true),
        -- One gold button: the one of the raid comes first.
        leads = not self.main:IsShown(),
    })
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

function View:drawOthers(upcoming, at)
    local rows, dated = {}, {}
    for _, entry in ipairs(upcoming) do
        dated[entry.raid] = dated[entry.raid] or entry
    end
    for _, key in ipairs(Squads.order) do
        if key ~= self.named then
            rows[#rows + 1] = {
                name = raidName(self, key),
                count = dated[key] and Words.sentence(Words.shortMoment(dated[key].event.start, at))
                    or L.goalsNoDate,
                open = function()
                    self:choose(key)
                end,
            }
        end
    end
    for _, goal in ipairs(self.squads:others(self.entry and self.entry.event.capacity)) do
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

function View:arrange()
    local width, place = Widgets.layScroll(self.scroll)
    if not width or not self.raid then
        return
    end
    local function put(region, ...)
        place(region, ...)
        region:Show()
    end
    -- In a narrow window the buttons leave the line of the date.
    local wide = width >= 760
    local last = self.named and self.guide or self.main
    self.main:ClearAllPoints()
    if self.named then
        self.main:SetPoint("RIGHT", self.guide, "LEFT", -10, 0)
    end
    last:ClearAllPoints()
    last:SetPoint(wide and "BOTTOMRIGHT" or "TOPRIGHT", -16, wide and 14 or -14)
    self.when:SetPoint(
        "RIGHT",
        wide and self.main:IsShown() and self.main or self.band.top,
        wide and self.main:IsShown() and "LEFT" or "RIGHT",
        -14,
        0
    )
    put(self.roster.frame, 0, 0)
    local y = self.roster:arrange(width, function(top)
        if not self.entering.found then
            return top
        end
        put(self.entering.frame, 0, top)
        return top + self.entering:arrange(width) + 22
    end) + 26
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

function View:refresh()
    local core = self.core
    local at = core:verified() and core.platform:serverTime()
    if not at then
        return
    end
    local upcoming = self.squads:upcoming(at)
    self.officer = core.policy:displayModerates() and true or false
    self.raid = self.wanted or upcoming[1] and upcoming[1].raid or smallest
    -- Without a date and without a choice the page speaks of no raid.
    self.named = (self.wanted or upcoming[1]) and self.raid or nil
    self.entry = nil
    for _, entry in ipairs(upcoming) do
        if entry.raid == self.raid then
            self.entry = entry
            break
        end
    end
    local entry = self.entry
    if self.shown ~= self.raid then
        self.shown = self.raid
        self.band.art:set(addon.Art.dungeonSubject(self.raid))
    end
    Theme.setText(self.kicker, entry and L.goalsKicker or L.goalsKickerNone)
    Theme.setText(self.name, self.named and raidName(self, self.named) or L.goalsNone)
    self.guide:SetShown(self.named ~= nil)
    if entry then
        local owner = core.roster.members[entry.event.owner]
        Theme.setText(
            self.when,
            L.goalsWhen:format(
                Words.sentence(Words.moment(entry.event.start)),
                entry.event.capacity,
                Widgets.memberName(owner)
            )
        )
        local answer = entry.record.responses[core.character]
        Theme.setText(self.main, answer and answer.status ~= "N" and L.goalsEvent or L.calendarReply)
    else
        Theme.setText(self.main, L.goalsPlan)
    end
    self.main:SetWidth(math.max(130, math.ceil(Theme.textWidth(self.main.label, 7)) + 30))
    self.main:SetShown(entry ~= nil or core.calendar:canCreate("raid", core.character, true))
    self:drawTeam(at)
    self:drawRoster(at)
    if not entry then
        Theme.setText(self.when, self.hint or self.named and L.goalsNoDate or "")
    end
    self:drawMembers()
    self:drawOthers(upcoming, at)
    self:arrange()
end
