local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, display = Theme.colors, addon.Widgets.display
local Squads, Date = addon.Squads, addon.CalendarDate

-- Gilda › Obiettivi: the next raid of the guild, how ready its squad is and
-- what the player still has to prepare. Everybody sees the own preparation
-- and the totals; the answers member by member are for the officers.
local View = {}
View.__index = View
addon.GoalsView = View

local heroHeight, rowHeight, lineHeight, memberHeight = 116, 54, 34, 30
local gap = 36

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

--- go = { guide(raid), access(key), equipment(), order(), event(key),
--- plan(raid), professions() }.
function View.new(core, frame, heading, go)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({
        core = core,
        pane = pane,
        go = go,
        tasks = {},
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
    self.squadTitle = title(content, L.goalsSquad)
    self.squadCounts = {}
    for index, color in ipairs({ colors.successText, colors.goldTitle, colors.secondary, colors.muted }) do
        self.squadCounts[index] = line(content, "body", color)
    end
    self.squadBar = meter(content, 12)
    self.ownTitle = title(content, L.goalsOwn)
    self.ownCount = line(content, "body", colors.muted)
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
        if pane:IsVisible() then
            self:arrange()
        end
    end)
    return self
end

function View:buildHero()
    local band = addon.PageParts.band(self.pane, self.core, heroHeight, 0.62)
    band:SetPoint("TOPLEFT")
    band:SetPoint("TOPRIGHT")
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

--- The raid on the page: the one chosen below, else the next in the calendar.
function View:choose(raid)
    self.wanted = raid
    self.scroll:SetVerticalScroll(0)
    self:refresh()
end

local taskNames = {
    access = L.goalsAccess,
    gear = L.goalsGear,
    supplies = L.goalsSupplies,
    guide = L.goalsGuideRead,
}

function View:task(index)
    local row = self.tasks[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, self.scroll.content)
    row:SetHeight(rowHeight)
    Theme.line(row, "BOTTOM", colors.divider)
    row.ring = Theme.disc(row, 22, colors.gold, "ARTWORK", 0)
    row.ring:SetPoint("LEFT", 2, 0)
    row.disc = Theme.disc(row, 19, colors.content, "ARTWORK", 1)
    row.disc:SetPoint("CENTER", row.ring)
    row.name = line(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 36, -8)
    row.meta = line(row, "meta", colors.secondary)
    row.meta:SetPoint("TOPLEFT", 36, -30)
    row.action = Theme.actionButton(row, "secondary", "", 120, function()
        self:open(row.entry)
    end, 28)
    row.action:SetPoint("RIGHT")
    row.name:SetPoint("RIGHT", row.action, "LEFT", -10, 0)
    row.meta:SetPoint("RIGHT", row.action, "LEFT", -10, 0)
    self.tasks[index] = row
    return row
end

function View:open(entry)
    if entry.key == "access" then
        self.go.access(entry.target)
    elseif entry.key == "gear" then
        self.go.equipment()
    elseif entry.key == "supplies" then
        self.go.order()
    else
        self.go.guide(entry.target)
    end
end

local function describe(entry)
    if entry.key == "access" then
        if entry.done then
            return L.goalsAccessDone, L.goalsSee
        end
        return L.goalsAccessSteps:format(entry.steps, entry.total), L.helpGuide
    elseif entry.key == "gear" then
        return L.goalsGearCount:format(entry.count, entry.total, Squads.gearLevel),
            entry.done and L.goalsSee or L.goalsImprove
    elseif entry.key == "supplies" then
        return L.goalsSuppliesCount:format(entry.count, entry.total), entry.done and L.goalsSee or L.helpOrder
    end
    if entry.at then
        local _, month, day = Date.parts(Date.toRome(entry.at))
        return L.goalsRead:format(day, L.calendarMonths[month]:lower()), L.goalsReread
    end
    return L.goalsUnread, L.helpGuide
end

function View:drawOwn()
    local tasks, done = self.squads:preparation(self.raid), 0
    self.taskCount = #tasks
    for index, entry in ipairs(tasks) do
        local row = self:task(index)
        row.entry = entry
        done = done + (entry.done and 1 or 0)
        local meta, action = describe(entry)
        Theme.setText(row.name, entry.fire and L.goalsSuppliesFire or taskNames[entry.key])
        Theme.setText(row.meta, meta)
        Theme.setText(row.action, action)
        row.ring:SetVertexColor(unpack(entry.done and colors.success or colors.gold))
        row.disc:SetVertexColor(unpack(entry.done and colors.success or colors.content))
    end
    for index, row in ipairs(self.tasks) do
        row:SetShown(index <= #tasks)
    end
    Theme.setText(self.ownCount, L.goalsOwnCount:format(done, #tasks))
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
                team.ready > 0 and L.goalsReady[team.ready == 1 and 1 or 2]:format(team.ready),
                team.close > 0 and L.goalsClose:format(team.close),
                team.behind > 0 and L.goalsBehind:format(team.behind),
                team.unknown > 0 and L.goalsUnknown:format(team.unknown),
            }
        or {}
    for index, text in ipairs(self.squadCounts) do
        Theme.setText(text, texts[index] or "")
    end
    local checks = {}
    if team then
        for _, check in ipairs(Squads.checks) do
            if check ~= "access" or Squads.raids[self.raid].access then
                checks[#checks + 1] = {
                    name = check == "supplies" and Squads.raids[self.raid].fire and L.goalsSuppliesFire
                        or taskNames[check],
                    count = team.checks[check],
                    total = math.max(1, #team.rows),
                }
            end
        end
    end
    self.checkCount = #checks
    for index, check in ipairs(checks) do
        local row = self:total(index)
        row.entry = check
        Theme.setText(row.name, check.name)
        Theme.setText(row.count, L.goalsOf:format(check.count, #team.rows))
    end
    for index, row in ipairs(self.totals) do
        row:SetShown(index <= #checks)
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
            local tasks, done = self.squads:preparation(key), 0
            for _, task in ipairs(tasks) do
                done = done + (task.done and 1 or 0)
            end
            rows[#rows + 1] = {
                name = dated[key]
                        and L.goalsRaidOn:format(raidName(self, key), moment(dated[key].event.start))
                    or raidName(self, key),
                share = done / #tasks,
                count = L.goalsRaidOwn:format(done, #tasks),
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
    row.missing = line(row, "body", colors.secondary)
    self.members[index] = row
    return row
end

function View:drawMembers()
    local rows = self.officer and self.team and self.team.rows or {}
    self.memberCount = #rows
    for index, entry in ipairs(rows) do
        local row, missing = self:member(index), {}
        for _, check in ipairs(Squads.checks) do
            if entry.mask and not Squads.has(entry.mask, check) then
                missing[#missing + 1] = #missing == 0 and L.goalsMissing[check]
                    or L.goalsMissing[check]:lower()
            end
        end
        Theme.setText(row.name, display(entry.member.name or entry.member.target or L.none))
        row.name:SetTextColor(unpack(Theme.classColor(entry.member.classID)))
        Theme.setText(row.role, L.calendarRoles[entry.role] or "")
        Theme.setText(
            row.missing,
            not entry.mask and L.goalsNoAnswer
                or #missing == 0 and L.goalsAllReady
                or L.goalsMisses:format(table.concat(missing, ", "))
        )
        row.missing:SetTextColor(
            unpack(entry.mask and #missing == 0 and colors.successText or colors.secondary)
        )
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
    for _, region in ipairs({ self.squadTitle, self.squadBar, self.totalTitle, self.shared }) do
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
        local seats = math.max(1, #team.rows)
        put(self.squadBar, 0, y + 30)
        self.squadBar:set(width, { team.ready / seats, team.close / seats })
        y = y + 60
    end
    -- Two columns side by side, or one under the other in a narrow window.
    local wide = width >= 760
    local left = wide and math.floor((width - gap) * 0.55) or width
    local right = wide and width - gap - left or width
    put(self.ownTitle, 0, y)
    self.ownCount:ClearAllPoints()
    self.ownCount:SetPoint("LEFT", self.ownTitle, "RIGHT", 12, -1)
    local bottom = y + 28
    for index = 1, self.taskCount do
        put(self.tasks[index], 0, bottom, left)
        bottom = bottom + rowHeight
    end
    local side, x = wide and y or bottom + 22, wide and left + gap or 0
    if team then
        put(self.totalTitle, x, side)
        side = side + 30
        for index = 1, self.checkCount do
            local row = self.totals[index]
            put(row, x, side, right)
            local name = math.min(210, math.floor(right * 0.46))
            row.name:SetWidth(name)
            row.count:SetWidth(64)
            row.bar:ClearAllPoints()
            row.bar:SetPoint("LEFT", name + 8, 0)
            local share = row.entry.count / row.entry.total
            row.bar:set(math.max(20, right - name - 88), share >= 0.65 and { share } or { 0, share })
            side = side + lineHeight
        end
        local at = x
        for _, text in ipairs(self.roles) do
            put(text, at, side + 8)
            at = at + math.ceil(Theme.textWidth(text, 7)) + 22
        end
        side = side + 38
        put(self.shared, x, side, right)
        side = side + math.ceil(self.shared:GetStringHeight() or 28) + 6
        self.noSquad:Hide()
    else
        put(self.noSquad, x, side + 2, right)
        side = side + math.ceil(self.noSquad:GetStringHeight() or 40) + 12
    end
    y = math.max(bottom, side) + 20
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
            row.missing:SetPoint("LEFT", 284, 0)
            row.missing:SetWidth(math.max(40, width - 288))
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
        row.bar:ClearAllPoints()
        row.bar:SetPoint("LEFT", name + 16, 0)
        row.bar:set(math.max(20, width - name - count - 40), { 0, row.entry.share })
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
    self:drawOwn()
    self:drawTeam(at)
    self:drawMembers()
    self:drawOthers(upcoming)
    self:arrange()
end
