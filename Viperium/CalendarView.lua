local _, addon = ...
-- Eventi › Calendario: the page, its screens and how one leads to another. The
-- board is in CalendarBoardView with the panel of the day in CalendarDayView and
-- the rows of the agenda in CalendarAgendaView,
-- one event in CalendarDetailView with who comes in CalendarComingView, every
-- answer to it in CalendarLineupView and the form in CalendarForm. For a raid
-- the loot that is spoken for is in ReservesView, its rules in ReserveRulesView
-- and what the evening was in CalendarReportView.
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local colors, sizes, hex = Theme.colors, Theme.sizes, Theme.hex
local display = Widgets.display
local Date, Event = addon.CalendarDate, addon.CalendarEvent
local View = {}
View.__index = View
addon.CalendarView = View

-- One color per event kind, as the mockup's legend; game events are sky.
View.kindColors = {
    dungeon = hex("#3FA373"),
    raid = hex("#D0533F"),
    pvp = hex("#9B7BE0"),
    progression = hex("#D9A441"),
    social = hex("#5AA9FF"),
    custom = hex("#9AA59C"),
    competition = hex("#E08A3F"),
}
View.gameColor = hex("#5AA9FF")
local roleColors = Theme.roleColors
local statusChips = { C = "green", W = "gold", R = "gold", U = "gold", N = "red", I = "grey" }
local roleIndexes = { TANK = 1, HEALER = 2, DAMAGER = 3 }

local function frame(parent)
    local child = CreateFrame("Frame", nil, parent)
    child:SetAllPoints()
    return child
end

local function bold(region, size)
    if region.SetFont then
        region:SetFont(Theme.fonts.body, size or 14, "")
    end
    return region
end

local function kindOf(row)
    return row.competition and "competition" or row.record.current.kind
end

-- The title of an event in a list, where a cancelled one says so.
local function listed(event)
    local title = display(event.title)
    return event.cancelled and L.calendarCancelledRow:format(title) or title
end

local function buildPips(parent)
    local pips = CreateFrame("Frame", nil, parent)
    pips.groups = {}
    for _, role in ipairs(Event.roles) do
        local group = { label = Theme.text(pips, "label", colors.secondary), boxes = {} }
        group.label:SetText(L.calendarRoleShort[role])
        pips.groups[role] = group
    end
    return pips
end

-- Letter, square and line of the places of a role: side by side with the other
-- roles, or on lines of its own when a raid has too many for one.
local pipsTogether = { letter = 12, size = 8, step = 11, line = 12, gap = 8 }
local pipsApart = { letter = 12, size = 6, step = 8, line = 10 }

--- How the places reserved by an event stand in `width`: the measures of the
--- two above, the squares of a line and the height. Nil without any.
local function pipsLayout(event, width)
    local quotas, together, any = Event.quotas(event), -pipsTogether.gap, false
    for _, role in ipairs(Event.roles) do
        if quotas[role] > 0 then
            any = true
            together = together + pipsTogether.letter + quotas[role] * pipsTogether.step + pipsTogether.gap
        end
    end
    if not any then
        return nil
    elseif together <= width then
        return pipsTogether, event.capacity, pipsTogether.line
    end
    local across, lines = math.max(1, math.floor((width - pipsApart.letter) / pipsApart.step)), 0
    for _, role in ipairs(Event.roles) do
        lines = lines + math.ceil(quotas[role] / across)
    end
    return pipsApart, across, lines * pipsApart.line
end

--- One square for each place reserved to a role, filled when it is taken.
local function setPips(pips, event, counts, width)
    local quotas, measure, across, height = Event.quotas(event), pipsLayout(event, width)
    pips:SetSize(width, math.max(1, height or 0))
    local x, y = 0, 0
    for _, role in ipairs(Event.roles) do
        local group, quota = pips.groups[role], measure and quotas[role] or 0
        group.label:SetShown(quota > 0)
        for box = 1, math.max(quota, #group.boxes) do
            local swatch = group.boxes[box] or Theme.swatch(pips, roleColors[role], 8, true)
            group.boxes[box] = swatch
            swatch:SetShown(box <= quota)
            if box <= quota then
                local column, line = (box - 1) % across, math.floor((box - 1) / across)
                local middle = -y - line * measure.line - measure.line / 2
                swatch:SetSize(measure.size, measure.size)
                swatch:ClearAllPoints()
                swatch:SetPoint("LEFT", pips, "TOPLEFT", x + measure.letter + column * measure.step, middle)
                Theme.setSwatch(swatch, roleColors[role], box > (counts[role] or 0))
            end
        end
        if quota > 0 then
            group.label:ClearAllPoints()
            group.label:SetPoint("LEFT", pips, "TOPLEFT", x, -y - measure.line / 2)
            if measure == pipsApart then
                y = y + math.ceil(quota / across) * measure.line
            else
                x = x + measure.letter + quota * measure.step + measure.gap
            end
        end
    end
end

-- Pieces shared by the files of the page.
View.ui = {
    frame = frame,
    bold = bold,
    kindOf = kindOf,
    listed = listed,
    buildPips = buildPips,
    pipsLayout = pipsLayout,
    setPips = setPips,
    statusChips = statusChips,
}

--- `go` leads elsewhere: { access(key), pieces(), fights(raid, creature) }; without it the
--- rows that need it have no button. `class` is the view that goes on from this
--- one (PadCalendar.lua).
function View.new(core, parent, heading, openCompetition, go, class)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    pane:SetPoint(
        "BOTTOMRIGHT",
        parent,
        "BOTTOMRIGHT",
        -(sizes.padX + sizes.frame),
        sizes.padBottom + sizes.frame
    )
    local self = setmetatable({
        core = core,
        service = core.calendar,
        parent = parent,
        openCompetition = openCompetition,
        go = go or {},
        pane = pane,
        screen = "board",
        mode = L.calendarModes[core.settings.calendarMode] and core.settings.calendarMode or "list",
        page = 1,
        sidePage = 1,
        memberPage = 1,
        roleIndex = 3,
        hiddenKinds = {},
    }, class or View)
    self:buildBoard()
    self.confirm = addon.PageParts.confirm(pane)
    self.status = Theme.text(pane, "meta", colors.goldTitle)
    self.status:SetPoint("BOTTOMLEFT", 0, 0)
    self.status:SetPoint("BOTTOMRIGHT", 0, 0)
    self.status:SetWordWrap(false)
    pane:HookScript("OnSizeChanged", function()
        self.layoutKey = nil
        if pane:IsVisible() then
            self:refresh()
        end
    end)
    return self
end

addon.PageParts.lazy(View, {
    detail = "buildDetail",
    lineup = "buildLineup",
    form = "buildForm",
    reserves = "buildReserves",
    rules = "buildRules",
    report = "buildReport",
})

function View:buildForm()
    self.form = addon.CalendarForm.new(self)
end

--- The pane size, with a fallback from the window before the first layout.
function View:size()
    local width, height = self.pane:GetWidth(), self.pane:GetHeight()
    if type(width) ~= "number" or width <= 0 then
        width = (self.parent:GetWidth() or sizes.window[1]) - sizes.contentLeft - sizes.padX - sizes.frame
    end
    if type(height) ~= "number" or height <= 0 then
        height = (self.parent:GetHeight() or sizes.window[2])
            - sizes.contentTop
            - sizes.padBottom
            - sizes.frame
            + sizes.gap
            - 10
    end
    return math.floor(width), math.floor(height)
end

-- Navigation ----------------------------------------------------------------

function View:result(key)
    self.message = key
    self:refresh()
end

--- The answer of the player to `record`. Who already comes to another event at the same
--- hours chooses which one to keep: the other one becomes «Non posso».
function View:respond(record, status, role)
    local service, me = self.service, self.core.character
    local own, at = record and record.responses[me], self.core.platform:serverTime()
    local key, other
    if record and at and status == "C" and not (own and own.status == "C") then
        key, other = self.core.raidRoster:clash(record, at)
    end
    if not key then
        self:result(service:respond(record, status, role))
        return
    end
    local words, answered = L.roster.clash, addon.CalendarEvent.key(record.current.owner, record.current.id)
    self.confirm:ask({
        title = words.title,
        text = words.text:format(
            addon.Widgets.display(other.title),
            addon.CalendarWords.shortMoment(other.start, at)
        ),
        back = words.there,
        actions = {
            {
                words.here,
                "primary",
                function()
                    local result = service:respond(service:get(answered), status, role)
                    if result == "calendarResponseSaved" then
                        service:respond(service:get(key), "N", role)
                    end
                    self:result(result)
                end,
            },
        },
    })
end

function View:openBoard()
    self.screen, self.message = "board", nil
    self.confirm:Hide()
    self:refresh()
end

function View:openEvent(key)
    self.screen, self.key, self.message = "detail", key, nil
    self.confirm:Hide()
    local record = self.service:get(key)
    local own = record and record.responses[self.core.character]
    -- Before an answer: the role the player declared or plays.
    local profile = self.core.profiles and self.core.profiles:localProfile(self.core.character)
    local combat = profile and type(profile.combat) == "table" and profile.combat or {}
    self.roleIndex = roleIndexes[addon.Profile.playedRole(combat) or combat.role] or 3
    for i, role in ipairs(Event.roles) do
        if own and own.role == role then
            self.roleIndex = i
        end
    end
    self:refresh()
end

--- The page of every answer to the event open now.
function View:openLineup()
    self.screen, self.memberPage, self.selectedMember, self.message = "lineup", 1, nil, nil
    self:refresh()
end

function View:openRow(row)
    if row.competition then
        self.openCompetition(row.key)
    elseif not row.native then
        self:openEvent(row.key)
    end
end

function View:openForm(record, day)
    local at = self.core.platform:serverTime()
    if at and self.service:ready() then
        self.screen, self.message, self.formBack = "form", nil, nil
        self.confirm:Hide()
        self:need("form")
        self.form:open(record, at, day or self.day)
        self:refresh()
    end
end

--- A new event for a dungeon or a raid, already chosen in the form; `back` is
--- where who gives up returns, the calendar without it. `wanted` is its key, or the
--- evening of a roster (RosterPage.plan).
function View:plan(wanted, back)
    local plan = type(wanted) == "table" and wanted or { content = wanted }
    local key = plan.content ~= "dungeon" and plan.content or nil
    if key and not addon.CalendarPlan.allowed(self.core, key) then
        return
    end
    self:openForm(nil, plan.day)
    if self.screen == "form" then
        self.form:chooseKind(key and addon.CalendarPlan.kindOf(key) or "dungeon")
        if key then
            self.form:choosePlace(key)
        end
        self.form:takeRoster(plan)
        self.form:refresh()
        self.formBack = back
    end
end

function View:returnFromForm()
    local back = self.formBack
    self.formBack = nil
    if self.form.record and self.key then
        self:openEvent(self.key)
    else
        self:openBoard()
        if back then
            back()
        end
    end
end

function View:move(direction)
    if self.mode == "month" then
        self.focus = Date.month(self.focus, direction) or self.focus
    elseif self.mode == "week" then
        self.focus = math.max(Date.day * 7, self.focus + direction * Date.day * 7)
    end
    self.day, self.page, self.sidePage = nil, 1, 1
    self:refresh()
end

--- `quiet` marks the refresh of every half second: only the form changes while
--- the player types, the rest of the page with the time.
function View:refresh(quiet)
    local at = self.core.platform:serverTime()
    local ready = at and self.service:ready()
    if addon.PageParts.settled(self, ready and at, quiet and self.screen ~= "form") then
        return
    end
    if self.character ~= self.core.character or self.core.state == "denied" then
        self.screen, self.key, self.message, self.character = "board", nil, nil, self.core.character
    end
    local record
    if ready and self.screen ~= "board" and self.screen ~= "form" then
        record = self.service:get(self.key)
        if not record then
            self.screen = "board"
            self.confirm:Hide()
        elseif self.screen == "report" and not self:reportOf(record) then
            self.screen = "detail"
        end
    end
    self.board:SetShown(ready and self.screen == "board" or false)
    self:showBuilt(ready and self.screen or nil)
    if record or self.raidTabs then
        self:drawRaidTabs(record)
    end
    if not ready then
        self.status:SetText(L.unavailable)
        return
    end
    -- Changes arrive by themselves: the page only asks for what was missed.
    local now = self.core.platform:time()
    if now and now >= (self.nextAsk or 0) then
        self.nextAsk = now + 300
        self.service:touch()
    end
    if self.screen == "board" then
        self:refreshBoard(at)
    elseif self.screen == "detail" then
        self:refreshDetail(record, at)
    elseif self.screen == "lineup" then
        self:refreshLineup(record, at)
    elseif self.screen == "reserves" then
        self:refreshReserves(record, at)
    elseif self.screen == "rules" then
        self:refreshRules(record, at)
    elseif self.screen == "report" then
        self:refreshReport(record, at)
    else
        self.form:refresh()
    end
    self.status:SetText(self.message and L[self.message] or "")
end
