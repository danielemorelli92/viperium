local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, display = Theme.colors, addon.Widgets.display
local Squads, Date = addon.Squads, addon.CalendarDate

-- Gilda › Obiettivi: the next raid of the guild and how far the equipment of
-- its squad is from the best one available before the raids. Everybody sees the
-- own pieces to improve and the totals; member by member is for the officers.
local View = {}
View.__index = View
addon.GoalsView = View

local heroHeight, rowHeight, lineHeight, memberHeight = 116, 54, 34, 30
local gap, iconSize = 36, 38
-- The pieces to improve on the page; the rest is in Equipaggiamento.
local pieceLimit = 6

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

--- go = { guide(raid), equipment(), piece(id), event(key), plan(raid),
--- members() }.
function View.new(core, frame, heading, go)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({
        core = core,
        pane = pane,
        go = go,
        pieces = {},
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
    for index, color in ipairs({ colors.goldTitle, colors.secondary }) do
        self.squadCounts[index] = line(content, "body", color)
    end
    self.squadBar = meter(content, 12)
    self.ownTitle = title(content, L.goalsOwn)
    self.ownCount = line(content, "body", colors.goldTitle)
    self.ownBuild = line(content, "meta", colors.muted)
    self.ownBar = meter(content, 8)
    self.ownNote = Theme.text(content, "body", colors.secondary)
    self.ownNote:SetWordWrap(true)
    self.all = Theme.actionButton(content, "secondary", L.goalsAll, 170, function()
        go.equipment()
    end, 28)
    self.all:SetWidth(math.ceil(Theme.textWidth(self.all.label, 7)) + 32)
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

local function slotName(slot)
    return L.goalsSlots[slot] or L.equipmentSlots[slot]
end

local function itemName(self, id)
    return display(addon.NameCatalog.itemName(self.core.platform, id) or L.pickerUnknownItem)
end

function View:piece(index)
    local row = self.pieces[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, self.scroll.content)
    row:SetHeight(rowHeight)
    Theme.line(row, "BOTTOM", colors.divider)
    row.icon = Theme.itemSlot(row, iconSize)
    row.icon:SetPoint("LEFT", 0, 0)
    row.icon.compareTooltip = true
    row.name = line(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", iconSize + 12, -8)
    row.meta = line(row, "meta", colors.secondary)
    row.meta:SetPoint("TOPLEFT", iconSize + 12, -30)
    row.action = Theme.actionButton(row, "secondary", L.goalsHow, 120, function()
        self.go.piece(row.entry.id)
    end, 28)
    row.action:SetPoint("RIGHT")
    row.gain = line(row, "body", colors.mint)
    row.gain:SetPoint("RIGHT", row.action, "LEFT", -12, 0)
    row.gain:SetJustifyH("RIGHT")
    row.gain:SetWidth(62)
    row.name:SetPoint("RIGHT", row.gain, "LEFT", -8, 0)
    row.meta:SetPoint("RIGHT", row.gain, "LEFT", -8, 0)
    self.pieces[index] = row
    return row
end

-- Where a piece of the list comes from, and whether its guide has steps.
local function placeOf(core, id)
    local way = addon.ItemSteps.ways(core, id)[1]
    if way then
        return addon.EquipmentChoices.place(core, id, way), true
    end
    return L.goalsPlaces[addon.PreRaidData.places[id]] or "", false
end

function View:drawOwn()
    local core = self.core
    local known = self.squads:fit(core.character)
    local fit = known.state == "read" and known.fit or nil
    local count = fit and math.min(pieceLimit, #fit.gaps) or 0
    self.own, self.pieceCount = fit, count
    for index = 1, count do
        local miss, row = fit.gaps[index], self:piece(index)
        row.entry = miss
        Theme.setItemSlot(row.icon, miss.id)
        local name = itemName(self, miss.id)
        if miss.second then
            name = L.goalsPair:format(name, itemName(self, miss.second))
        end
        Theme.setText(row.name, L.goalsPiece:format(slotName(miss.slot), name))
        local place, guided = placeOf(core, miss.id)
        local instead = miss.worn and L.equipmentInstead:format(itemName(self, miss.worn)) or L.goalsNothing
        Theme.setText(row.meta, place ~= "" and L.goalsPieceFrom:format(place, instead) or instead)
        Theme.setText(row.gain, addon.ComparisonPresentation.percent(miss.percent) or "")
        row.action:SetShown(guided)
    end
    for index, row in ipairs(self.pieces) do
        row:SetShown(index <= count)
    end
    Theme.setText(self.ownCount, fit and L.goalsPercent:format(fit.percent) or "")
    Theme.setText(self.ownBuild, fit and L.goalsBuild:format(addon.PreRaid.buildName(fit.build)) or "")
    Theme.setText(
        self.ownNote,
        not fit and L.goalsOwnState[known.state] or count == 0 and L.goalsOwnDone or ""
    )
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
    local wide = width >= 760
    local left = wide and math.floor((width - gap) * 0.55) or width
    local right = wide and width - gap - left or width
    put(self.ownTitle, 0, y)
    self.ownCount:ClearAllPoints()
    self.ownCount:SetPoint("LEFT", self.ownTitle, "RIGHT", 12, -1)
    self.ownBuild:ClearAllPoints()
    self.ownBuild:SetPoint("LEFT", self.ownCount, "RIGHT", 12, 0)
    local bottom = y + 30
    self.ownBar:SetShown(self.own ~= nil)
    if self.own then
        put(self.ownBar, 0, bottom)
        self.ownBar:set(left, { 0, self.own.percent / 100 })
        bottom = bottom + 16
    end
    for index = 1, self.pieceCount do
        put(self.pieces[index], 0, bottom, left)
        bottom = bottom + rowHeight
    end
    self.ownNote:SetShown(self.pieceCount == 0)
    if self.pieceCount == 0 then
        put(self.ownNote, 0, bottom, left)
        bottom = bottom + math.ceil(self.ownNote:GetStringHeight() or 20)
    end
    put(self.all, 0, bottom + 10)
    bottom = bottom + 38
    local side, x = wide and y or bottom + 22, wide and left + gap or 0
    if team then
        self.totalTitle:SetShown(self.slotCount > 0)
        if self.slotCount > 0 then
            put(self.totalTitle, x, side)
            side = side + 30
        end
        for index = 1, self.slotCount do
            local row = self.totals[index]
            put(row, x, side, right)
            local name = math.min(210, math.floor(right * 0.46))
            row.name:SetWidth(name)
            row.count:SetWidth(64)
            row.bar:ClearAllPoints()
            row.bar:SetPoint("LEFT", name + 8, 0)
            local share = row.entry.count / row.entry.total
            row.bar:set(math.max(20, right - name - 88), { 0, share })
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
        self.totalTitle:Hide()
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
