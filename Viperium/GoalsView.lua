local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, display = Theme.colors, addon.Widgets.display
local Squads, Date = addon.Squads, addon.CalendarDate

-- Gilda › Obiettivi. La mia lista holds the pieces saved with "Lo voglio"
-- (WishListView) and Percorso the way to get the followed ones (WishRoadView).
-- Equipaggiamento is the own road to the best pieces with the raids, place by
-- place (GearRoadView). Raid e gilda is the next raid and how
-- far the equipment of its squad is from the best one available before the
-- raids: everybody sees the totals, member by member is for the officers.
local View = {}
View.__index = View
addon.GoalsView = View

local heroHeight, rowHeight, lineHeight, memberHeight = 116, 54, 34, 30
local gap, tabsHeight = 36, 32

local function line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    return text
end

local function title(parent, text)
    local label = line(parent, "bar", colors.goldTitle)
    label:SetText(text)
    return label
end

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

--- go = { guide(raid), equipment(), piece(id), enter(dungeon), event(key),
--- plan(raid), members() }.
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
    self.tabs = Theme.segmentedBar(pane, tabsHeight, function(tab)
        self:open(tab)
    end)
    self.tabs:SetPoint("TOPLEFT")
    local tabs = {}
    for index, key in ipairs({ "list", "road", "gear", "guild" }) do
        tabs[index] = { key, L.goalsTabs[key] }
    end
    self.tabs:set(tabs)
    self.road = addon.GearRoadView.new(core, pane, self.tabs, go)
    self:buildWishes()
    self:buildHero()
    self.scroll = Widgets.scrollFrame(pane)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -tabsHeight - 14 - heroHeight - 14)
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    self.squadTitle = title(content, L.goalsSquad)
    self.squadCounts = {}
    for index, color in ipairs({ colors.goldTitle, colors.secondary }) do
        self.squadCounts[index] = line(content, "body", color)
    end
    self.squadBar = meter(content, 12)
    self.totalTitle = title(content, L.goalsTotal)
    self.roles = {}
    for index = 1, 3 do
        self.roles[index] = line(content, "body", colors.secondary)
    end
    self.noSquad = Theme.text(content, "body", colors.secondary)
    self.noSquad:SetWordWrap(true)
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
            if
                self.squads:advance(self.tab == "guild" and self.team and self.team.guids or self.alone, now)
            then
                self:refresh()
            end
        end
    end)
    self.alone = { core.character }
    self:open(#core.wishes:followed() > 0 and "road" or "gear")
    return self
end

-- The two pages of the wished pieces, which know each other.
function View:buildWishes()
    local go = setmetatable({
        list = function()
            self:open("list")
        end,
        reread = function()
            self:wishesChanged()
        end,
    }, { __index = self.go })
    self.wishPages = {
        list = addon.WishListView.new(self.core, self.pane, self.tabs, go),
        road = addon.WishRoadView.new(self.core, self.pane, self.tabs, go),
    }
end

--- The list changed, here or from the game: read again at the next refresh.
function View:wishesChanged()
    self.wishesAt = nil
    if self.pane:IsVisible() then
        self:refresh()
    end
end

-- Seconds before the road is read again, and before what is known of each piece
-- (artisans, standings, quests) is.
local reread, renew = 3, 30

function View:refreshWishes()
    local core = self.core
    local known, now = self.squads:fit(core.character), core.platform:time() or 0
    local revision = core.wishes.revision
    if known == self.wishKnown and revision == self.wishRevision and now < (self.wishesAt or 0) then
        return
    end
    self.wishKnown, self.wishRevision, self.wishesAt = known, revision, now + reread
    if now >= (self.wishFactsTil or 0) then
        self.wishFacts, self.wishFactsTil = {}, now + renew
    end
    local cache = self.wishFacts
    local function facts(id)
        cache[id] = cache[id] or addon.WishRoad.facts(core, id)
        return cache[id]
    end
    if self.tab == "list" then
        self.wishPages.list:refresh(facts)
    else
        self.wishPages.road:refresh(known, cache, facts)
    end
end

function View:buildHero()
    local band = addon.PageParts.band(self.pane, self.core, heroHeight, 0.62)
    band:SetPoint("TOPLEFT", 0, -tabsHeight - 14)
    band:SetPoint("TOPRIGHT", 0, -tabsHeight - 14)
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
            self.go.plan(self.raid)
        end
    end, 30)
    self.main:SetPoint("RIGHT", self.guide, "LEFT", -10, 0)
end

local function raidName(self, key)
    return display(addon.DungeonCatalogue.name(self.core.platform, key) or "")
end

--- "sabato 30 gennaio, 21:00".
local function moment(start)
    local _, month, day, hour, minute, weekday = Date.parts(Date.toRome(start))
    return L.goalsMoment:format(L.goalsWeekdays[weekday], day, L.calendarMonths[month]:lower(), hour, minute)
end

--- Shows one of the tabs: "list", "road", "gear" or "guild".
function View:open(tab)
    self.tab, self.roadAt, self.wishesAt = tab, nil, nil
    for key, page in pairs(self.wishPages) do
        page:SetShown(tab == key)
    end
    self.tabs:select(tab)
    self.road:SetShown(tab == "gear")
    self.band:SetShown(tab == "guild")
    self.scroll:SetShown(tab == "guild")
    self:refresh()
end

--- Opens the page on a raid of the squad ("onyxiasLair"), or on the own road
--- ("gear", "road" or "list"). Without a target the tab stays, back on the next
--- raid.
function View:choose(target)
    local tab = L.goalsTabs[target] and target
    self.wanted = not tab and target or nil
    self.scroll:SetVerticalScroll(0)
    self:open(tab or target and "guild" or self.tab)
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
    local texts = team
            and {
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
        Theme.setText(row.count, L.goalsOf:format(slot.count, team.read))
    end
    for index, row in ipairs(self.totals) do
        row:SetShown(index <= self.slotCount)
    end
    for index, role in ipairs({ "T", "H", "D" }) do
        local text = self.roles[index]
        text:SetShown(team ~= nil)
        if team then
            local quota, count = team.quotas[role], team.roles[role]
            local short = quota > 0 and count < quota
            Theme.setText(
                text,
                quota > 0 and L.goalsRoleOf:format(L.goalsRoles[role], count, quota)
                    or L.goalsRole:format(L.goalsRoles[role], count)
            )
            text:SetTextColor(unpack(short and colors.goldTitle or colors.secondary))
        end
    end
    Theme.setText(self.noSquad, team and "" or self.officer and L.goalsNoSquadOfficer or L.goalsNoSquad)
end

function View:goal(index)
    local row = self.goals[index]
    if row then
        return row
    end
    row = CreateFrame("Button", nil, self.scroll.content)
    row:SetHeight(rowHeight - 14)
    Theme.line(row, "BOTTOM", colors.divider)
    local hover = Theme.rectangle(row, colors.hover, "HIGHLIGHT")
    hover:SetAllPoints()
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

function View:drawOthers(upcoming)
    local rows, dated = {}, {}
    for _, entry in ipairs(upcoming) do
        dated[entry.raid] = dated[entry.raid] or entry
    end
    for _, key in ipairs(Squads.order) do
        if key ~= self.raid then
            rows[#rows + 1] = {
                name = raidName(self, key),
                count = dated[key] and moment(dated[key].event.start) or L.goalsNoDate,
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
                name = L.goalsCraft:format(display(goal.name)),
                share = goal.count / goal.total,
                count = L.goalsCraftCount:format(
                    display(goal.member.name or goal.member.target or L.none),
                    goal.count
                ),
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
            text = #names > 0 and L.goalsImproves:format(table.concat(names, ", ")) or L.goalsMemberDone
        end
        Theme.setText(row.name, display(entry.member.name or entry.member.target or L.none))
        row.name:SetTextColor(unpack(Theme.classColor(entry.member.classID)))
        Theme.setText(row.role, L.calendarRoles[entry.role] or "")
        Theme.setText(row.percent, fit and L.goalsShare:format(fit.percent) or "–")
        Theme.setText(row.missing, text or "")
    end
    for index, row in ipairs(self.members) do
        row:SetShown(index <= #rows)
    end
end

function View:arrange()
    local width = self.scroll:GetWidth() or 0
    if width <= 0 or not self.raid then
        return
    end
    self.scroll.content:SetWidth(width)
    local content, y = self.scroll.content, 0
    local function put(region, x, at, size)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", content, "TOPLEFT", x, -at)
        if size then
            region:SetWidth(size)
        end
        region:Show()
    end
    -- In a narrow window the buttons leave the line of the date.
    self.guide:ClearAllPoints()
    self.guide:SetPoint(width >= 760 and "BOTTOMRIGHT" or "TOPRIGHT", -16, width >= 760 and 14 or -14)
    self.when:SetPoint(
        "RIGHT",
        width >= 760 and self.main or self.band.top,
        width >= 760 and "LEFT" or "RIGHT",
        -14,
        0
    )
    local team = self.team
    for _, region in ipairs({ self.squadTitle, self.squadBar, self.shared }) do
        region:SetShown(team ~= nil)
    end
    if team then
        put(self.squadTitle, 0, y)
        local x = 0
        for index = #self.squadCounts, 1, -1 do
            local text = self.squadCounts[index]
            local size = (text:GetText() or "") ~= "" and math.ceil(Theme.textWidth(text, 7)) + 2 or 0
            text:ClearAllPoints()
            text:SetPoint("TOPRIGHT", content, "TOPLEFT", width - x, -y - 3)
            x = x + size + (size > 0 and 18 or 0)
        end
        put(self.squadBar, 0, y + 30)
        self.squadBar:set(width, { 0, (team.average or 0) / 100 })
        y = y + 60
    end
    -- Two columns side by side, or one under the other in a narrow window.
    if team then
        local wide = width >= 760 and self.slotCount > 0
        local left = wide and math.floor((width - gap) * 0.6) or width
        local bottom = y
        self.totalTitle:SetShown(self.slotCount > 0)
        if self.slotCount > 0 then
            put(self.totalTitle, 0, y)
            bottom = y + 30
        end
        for index = 1, self.slotCount do
            local row = self.totals[index]
            put(row, 0, bottom, left)
            local name = math.min(210, math.floor(left * 0.46))
            row.name:SetWidth(name)
            row.count:SetWidth(64)
            row.bar:ClearAllPoints()
            row.bar:SetPoint("LEFT", name + 8, 0)
            row.bar:set(math.max(20, left - name - 88), { 0, row.entry.count / row.entry.total })
            bottom = bottom + lineHeight
        end
        local x, right = wide and left + gap or 0, wide and width - gap - left or width
        local side = wide and y + 4 or bottom + 8
        local at = x
        for _, text in ipairs(self.roles) do
            local size = math.ceil(Theme.textWidth(text, 7))
            if at > x and at + size > x + right then
                at, side = x, side + 24
            end
            put(text, at, side)
            at = at + size + 22
        end
        side = side + 32
        put(self.shared, x, side, right)
        side = side + math.ceil(self.shared:GetStringHeight() or 28) + 6
        self.noSquad:Hide()
        y = math.max(bottom, side) + 20
    else
        self.totalTitle:Hide()
        put(self.noSquad, 0, y + 2, width)
        y = y + math.ceil(self.noSquad:GetStringHeight() or 40) + 26
    end
    if self.memberCount > 0 then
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
        y = y + 20
    else
        self.detailTitle:Hide()
        self.detailHint:Hide()
    end
    put(self.otherTitle, 0, y)
    y = y + 28
    for index = 1, self.goalCount do
        local row = self.goals[index]
        put(row, 0, y, width)
        local name, count = math.floor(width * 0.42), math.floor(width * 0.25)
        row.name:SetWidth(name)
        row.count:SetWidth(count)
        row.bar:SetShown(row.entry.share ~= nil)
        if row.entry.share then
            row.bar:ClearAllPoints()
            row.bar:SetPoint("LEFT", name + 16, 0)
            row.bar:set(math.max(20, width - name - count - 40), { 0, row.entry.share })
        end
        y = y + rowHeight - 14
    end
    Widgets.fitScroll(self.scroll, y + 8)
end

function View:refresh()
    local core = self.core
    local at = core:verified() and core.platform:serverTime()
    if not at then
        return
    end
    if self.tab == "list" or self.tab == "road" then
        self:refreshWishes()
        return
    end
    if self.tab == "gear" then
        local known, now = self.squads:fit(core.character), core.platform:time() or 0
        if known ~= self.roadKnown or now >= (self.roadAt or 0) then
            self.roadKnown, self.roadAt = known, now + 3
            self.road:refresh(known)
        end
        return
    end
    local upcoming = self.squads:upcoming(at)
    self.officer = core.policy:displayModerates() and true or false
    self.raid = self.wanted or upcoming[1] and upcoming[1].raid or Squads.order[1]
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
    Theme.setText(self.name, raidName(self, self.raid))
    if entry then
        local owner = core.roster.members[entry.event.owner]
        Theme.setText(
            self.when,
            L.goalsWhen:format(
                moment(entry.event.start),
                entry.event.capacity,
                display(owner and (owner.name or owner.target) or L.none)
            )
        )
        local answer = entry.record.responses[core.character]
        Theme.setText(self.main, answer and answer.status ~= "N" and L.goalsEvent or L.goalsJoin)
    else
        Theme.setText(self.when, L.goalsNoDate)
        Theme.setText(self.main, L.goalsPlan)
    end
    self.main:SetShown(entry ~= nil or core.calendar:canCreate("raid", core.character, true))
    self:drawTeam(at)
    self:drawMembers()
    self:drawOthers(upcoming)
    self:arrange()
end
