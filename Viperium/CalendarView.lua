local _, addon = ...
-- Eventi › Calendario: the page, its screens and how one leads to another. The
-- board is in CalendarBoardView with the panel of the day in CalendarDayView,
-- one event in CalendarDetailView, its participants in CalendarLineupView and
-- the form in CalendarForm.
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
local roleColors = { T = colors.info, H = colors.success, D = hex("#D0533F") }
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

local function pages(page, length, size)
    local total = math.max(1, math.ceil(length / math.max(1, size)))
    return math.min(total, math.max(1, page)), total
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
    pips:SetSize(250, 12)
    pips.groups = {}
    for _, role in ipairs(Event.roles) do
        local group = { label = Theme.text(pips, "label", colors.secondary), boxes = {} }
        group.label:SetText(L.calendarRoleShort[role])
        for box = 1, 6 do
            group.boxes[box] = Theme.swatch(pips, roleColors[role], 8, true)
        end
        pips.groups[role] = group
    end
    return pips
end

--- Lay out the role seat markers: one square per reserved seat, filled
--- when taken. Returns whether any role has a reservation.
local function setPips(pips, event, counts)
    local x, any, quotas = 0, false, Event.quotas(event)
    for _, role in ipairs(Event.roles) do
        local group, quota = pips.groups[role], quotas[role]
        local shown = quota > 0
        group.label:SetShown(shown)
        for box, swatch in ipairs(group.boxes) do
            swatch:SetShown(shown and box <= math.min(quota, #group.boxes))
        end
        if shown then
            any = true
            group.label:ClearAllPoints()
            group.label:SetPoint("LEFT", x, 0)
            x = x + 12
            for box = 1, math.min(quota, #group.boxes) do
                local swatch = group.boxes[box]
                swatch:ClearAllPoints()
                swatch:SetPoint("LEFT", x, 0)
                Theme.setSwatch(swatch, roleColors[role], box > (counts[role] or 0))
                x = x + 11
            end
            x = x + 10
        end
    end
    pips:SetShown(any)
    return any
end

-- Pieces shared by the files of the page.
View.ui = {
    frame = frame,
    bold = bold,
    pages = pages,
    kindOf = kindOf,
    listed = listed,
    buildPips = buildPips,
    setPips = setPips,
    statusChips = statusChips,
}

function View.new(core, parent, heading, openCompetition)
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
        pane = pane,
        screen = "board",
        mode = "month",
        page = 1,
        sidePage = 1,
        memberPage = 1,
        roleIndex = 3,
        hiddenKinds = {},
    }, View)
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

addon.PageParts.lazy(View, { detail = "buildDetail", lineup = "buildLineup", form = "buildForm" })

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

--- Seats per role and the member's own lineup status for one event.
function View:seating(record, at)
    local lineup, seated = self.service:lineup(record, at)
    local counts, mine = { T = 0, H = 0, D = 0 }, nil
    for _, row in ipairs(lineup) do
        if row.status == "C" and counts[row.role] then
            counts[row.role] = counts[row.role] + 1
        end
        if row.guid == self.core.character then
            mine = row.status
        end
    end
    return counts, seated, mine
end

-- Navigation ----------------------------------------------------------------

function View:result(key)
    self.message = key
    self:refresh()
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

function View:openRow(row)
    if row.competition then
        self.openCompetition(row.key)
    elseif not row.native then
        self:openEvent(row.key)
    end
end

function View:openForm(record)
    local at = self.core.platform:serverTime()
    if at and self.service:ready() then
        self.screen, self.message = "form", nil
        self.confirm:Hide()
        self:need("form")
        self.form:open(record, at, self.day)
        self:refresh()
    end
end

--- A new raid event with its name and place already written, for the squad
--- of Obiettivi.
function View:planRaid(key)
    if not self.service:canCreate("raid", self.core.character, true) then
        return
    end
    self:openForm()
    if self.screen == "form" then
        local name = addon.DungeonCatalogue.name(self.core.platform, key) or ""
        self.form:chooseKind("raid")
        self.form.fields.title:SetText(name)
        self.form.fields.location:SetText(name)
        self:refresh()
    end
end

function View:returnFromForm()
    if self.form.record and self.key then
        self:openEvent(self.key)
    else
        self:openBoard()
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
    if ready and (self.screen == "detail" or self.screen == "lineup") then
        record = self.service:get(self.key)
        if not record then
            self.screen = "board"
            self.confirm:Hide()
        end
    end
    self.board:SetShown(ready and self.screen == "board" or false)
    self:showBuilt(ready and self.screen or nil)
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
    else
        self.form:refresh()
    end
    self.status:SetText(self.message and L[self.message] or "")
end
