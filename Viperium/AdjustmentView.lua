local _, addon = ...
-- The page of what the administrator and the guild leader decide by hand in a
-- race or a tournament: give or take points and Scaglie, enrol or put out a
-- member (Adjustments.lua). The pages of the races and of the tournaments
-- each have one, opened on the race or tournament being looked at. The one of
-- Tesoro gives and takes Scaglie outside every event.
local L, Widget, Model = addon.L, addon.Widgets, addon.CompetitionModel
local Theme, Parts = addon.Theme, addon.PageParts
local colors, sizes = Theme.colors, Theme.sizes
local View = {}
View.__index = View
addon.AdjustmentView = View

-- `done(status)` leaves the page; without a status nothing was decided.
-- Outside the events the page stays open for the next member.
function View.new(core, pane, kind, done)
    local frame = CreateFrame("Frame", nil, pane)
    frame:SetAllPoints()
    frame:Hide()
    local self = setmetatable({ core = core, frame = frame, kind = kind, action = "give", team = 1 }, View)
    self.back = Theme.backLink(frame, L.calendarBack, function()
        done()
    end)
    self.back:SetPoint("TOPLEFT")
    self.card = Theme.panel(frame, L.adjust)
    self.aside = Parts.aside(frame, core)
    local body = self.card.body
    self.actions = Theme.segmentedBar(body, 32, function(key)
        self.action, self.message = key, nil
        self:refresh()
    end)
    self.actions:SetPoint("TOPLEFT")
    self.memberCaption = Theme.caption(body, L.adjustMemberCaption)
    self.member = Theme.actionButton(body, "secondary", "", 200, function()
        self:chooseMember()
    end, 30)
    self.held = Theme.text(body, "meta", colors.goldTitle)
    self.held:SetWordWrap(true)
    local function input(caption, limit, numeric)
        local control = Theme.input(body, 120, limit, 30)
        control.caption = Theme.caption(body, caption)
        if numeric then
            control:SetNumeric(true)
        end
        return control
    end
    self.points = input(L.awardLogPoints, 7, true)
    self.scaglie = input(L.scaglie, 6, true)
    self.teamCaption = Theme.caption(body, L.adjustTeamCaption)
    self.teamButton = Theme.actionButton(body, "secondary", "", 120, function()
        local subject = self:subject()
        if subject and subject.record then
            self.team = self.team % subject.record.event.teams + 1
        end
        self:refresh()
    end, 30)
    self.reason = input(L.competitionReason, 120)
    self.help = Theme.text(body, "meta", colors.secondary)
    self.help:SetWordWrap(true)
    self.help:SetJustifyV("TOP")
    self.save = Theme.actionButton(body, "primary", "", 140, function()
        local status, subject = self:submit(), self:subject()
        if status == "adjustSaved" and subject and subject.direct then
            self:open(self.key)
            self.message = status
            self:refresh()
        elseif status == "adjustSaved" then
            done(status)
        else
            self.message = status
            self:refresh()
        end
    end, 34)
    self.save:SetPoint("BOTTOMRIGHT")
    self.status = Theme.text(body, "meta", colors.goldTitle)
    self.status:SetPoint("BOTTOMLEFT", 0, 4)
    self.status:SetPoint("BOTTOMRIGHT", self.save, "BOTTOMLEFT", -12, 4)
    self.status:SetWordWrap(true)
    self.picker = addon.NamePicker.new(pane)
    return self
end

function View:service()
    return self.core.competitions.adjustments
end

function View:subject()
    return self:service():subject(self.kind, self.key)
end

function View:open(key)
    self.key, self.target, self.action, self.team, self.message = key, nil, "give", 1, nil
    for _, control in ipairs({ self.points, self.scaglie, self.reason }) do
        control:SetText("")
    end
end

function View:close()
    self.picker:close()
    self.frame:Hide()
end

function View:named(guid)
    local member = self.core.roster.members[guid]
    return member and Widget.display(member.target or member.name) or nil
end

-- Everybody in the guild, who is already in the race marked as such.
function View:chooseMember()
    local subject, rows = self:subject(), {}
    if not subject then
        return
    end
    local players = self.kind == "C" and subject.record and subject.record.players or {}
    for guid, member in pairs(self.core.roster.members) do
        if member.target or member.name then
            rows[#rows + 1] = {
                id = guid,
                name = member.target or member.name,
                detail = players[guid] and L.adjustEnrolled or nil,
            }
        end
    end
    self.picker:open(L.adjustMemberCaption, function(query)
        return addon.NameCatalog.results(rows, query)
    end, function(row)
        self.target, self.message = row.id, nil
        self:refresh()
    end)
end

local function amount(control)
    local text = addon.trim(control:GetText() or "")
    return text == "" and 0 or tonumber(text)
end

function View:submit()
    local service, reason = self:service(), addon.trim(self.reason:GetText() or "")
    if not self.target then
        return "adjustMember"
    end
    if self.action == "enrol" or self.action == "expel" then
        local subject = self:subject()
        local teams = self.kind == "C" and subject and subject.record and subject.record.event.teams or 0
        return service:enrol(
            self.action == "enrol" and "J" or "Q",
            self.kind,
            self.key,
            self.target,
            teams > 0 and self.team or 0,
            reason
        )
    end
    local direct = addon.Adjustments.direct(self.kind, self.key)
    local points, scaglie = direct and 0 or amount(self.points), amount(self.scaglie)
    if not points or not scaglie then
        return direct and "adjustScaglieAmount" or "adjustAmount"
    end
    local sign = self.action == "take" and -1 or 1
    return service:award(self.kind, self.key, self.target, sign * points, sign * scaglie, reason)
end

--- Draws the page. False when the race or the tournament is gone, or this
--- character may no longer decide.
function View:refresh(width, height)
    self.width, self.height = width or self.width, height or self.height
    local subject, service = self:subject(), self:service()
    if not subject or not service:canAdjust() or not self.width then
        return false
    end
    width, height = self.width, self.height
    local at = self.core.platform:serverTime() or 0
    local inner = Parts.beside(self.card, self.aside, width, 34, 22) - 2 * sizes.panelPadding
    local record, tournament = subject.record, self.kind == "T"
    Theme.setTrail(self.back, Widget.display(subject.title))
    local items = { { "give", L.adjustGive }, { "take", L.adjustTake } }
    for _, item in ipairs({ { "enrol", L.adjustEnrol, "J" }, { "expel", L.adjustExpel, "Q" } }) do
        if addon.Adjustments.open(subject, self.kind, item[3], at) then
            items[#items + 1] = item
        end
    end
    local known = false
    for _, item in ipairs(items) do
        known = known or item[1] == self.action
    end
    self.action = known and self.action or "give"
    self.actions:set(items)
    self.actions:select(self.action)
    local low = height < 420
    local step, y = low and 50 or 60, low and -40 or -48
    local function pin(control, caption, x, size, visible)
        control:SetShown(visible ~= false)
        caption:SetShown(visible ~= false)
        caption:ClearAllPoints()
        caption:SetPoint("TOPLEFT", x, y)
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", x, y - 18)
        control:SetWidth(size)
    end
    local half = math.floor((inner - 12) / 2)
    pin(self.member, self.memberCaption, 0, half)
    Theme.setText(self.member, self.target and self:named(self.target) or L.adjustChoose)
    self.held:ClearAllPoints()
    self.held:SetPoint("LEFT", self.member, "RIGHT", 12, 0)
    self.held:SetWidth(half)
    -- One reading of the ledger, for the member and for the latest Scaglie.
    local list, balances
    if self.target or subject.direct then
        list, balances = addon.Scaglie.ledger(self.core.guild)
    end
    local held = ""
    if self.target then
        local points, scaglie = service:held(self.kind, self.key, self.target, balances)
        held = subject.direct and L.awardLogScaglieAmount:format(addon.ScaglieUI.signed(scaglie))
            or L.awardLogHolds:format(
                points and addon.ScaglieUI.signed(points) or "?",
                addon.ScaglieUI.signed(scaglie)
            )
    end
    -- A low window has no room for the message beside the button.
    local message = self.message and L[self.message] or ""
    Theme.setText(self.held, low and message ~= "" and message or held)
    y = y - step
    local awards = self.action == "give" or self.action == "take"
    local amountWidth = math.min(140, half)
    pin(self.points, self.points.caption, 0, amountWidth, awards and not subject.direct)
    pin(self.scaglie, self.scaglie.caption, subject.direct and 0 or amountWidth + 12, amountWidth, awards)
    local teams = not tournament and record and record.event.teams or 0
    self.team = math.min(self.team, math.max(1, teams))
    local chooses = self.action == "enrol" and teams > 0
    pin(self.teamButton, self.teamCaption, 0, 140, chooses)
    Theme.setText(self.teamButton, L.competitionTeam:format(self.team))
    if awards or chooses then
        y = y - step
    end
    pin(self.reason, self.reason.caption, 0, low and inner - 152 or inner)
    y = y - step
    local help
    if self.action == "enrol" then
        help = tournament and L.adjustHelpEnrolTournament or L.adjustHelpEnrol
    elseif self.action == "expel" then
        help = tournament and L.adjustHelpExpelTournament or L.adjustHelpExpel
    elseif subject.direct then
        help = L.adjustHelpDirect
    elseif subject.closed then
        help = tournament and L.adjustHelpClosedTournament or L.adjustHelpClosed
    else
        help = tournament and L.adjustHelpOpenTournament or L.adjustHelpOpen
    end
    self.help:ClearAllPoints()
    self.help:SetPoint("TOPLEFT", 0, y)
    self.help:SetWidth(inner)
    self.help:SetText(help)
    self.help:SetShown(not low)
    local captions =
        { give = L.adjustGive, take = L.adjustTake, enrol = L.adjustEnrol, expel = L.adjustExpel }
    Theme.setText(self.save, captions[self.action])
    Theme.styleButton(self.save, (self.action == "take" or self.action == "expel") and "red" or "primary")
    Theme.setText(self.status, low and "" or message)
    self:showStandings(subject, list)
    return true
end

-- The latest Scaglie given or taken outside the events, by either of the two,
-- from the ledger `list`.
function View:showDirect(list)
    local rows = {}
    for index = #list, 1, -1 do
        local row = list[index].adjustment
        if row and addon.Adjustments.direct(row.kind, row.key) then
            rows[#rows + 1] = {
                self:named(row.target) or L.awardLogUnknown,
                (row.scaglie > 0 and "+" or "") .. addon.ScaglieUI.signed(row.scaglie),
            }
        end
        if #rows == #self.aside.rows then
            break
        end
    end
    self.aside:set({
        file = addon.Art.addonFile("BannerTreasury"),
        title = L.scaglie,
        meta = L.adjustDirectTitle,
        caption = L.adjustDirectLatest,
        rows = rows,
        note = #rows == 0 and L.adjustDirectNone or nil,
    })
end

function View:showStandings(subject, list)
    if subject.direct then
        self:showDirect(list)
        return
    end
    local rows, record = {}, subject.record
    if self.kind == "T" then
        for index, row in ipairs((self.core.competitions.tournaments:standings(record))) do
            rows[index] = {
                ("%d. %s"):format(row.rank, self:named(row.guid) or L.none),
                addon.ScaglieUI.points(row.total),
            }
        end
    elseif record and self.core.competitions:canSeeScores(record) then
        for index, row in ipairs(self.core.competitions:standings(record)) do
            rows[index] = {
                ("%d. %s"):format(
                    row.rank,
                    record.event.teams > 0 and L.competitionTeam:format(row.key)
                        or self:named(row.key)
                        or L.none
                ),
                addon.ScaglieUI.points(row.total),
            }
        end
    end
    local kind = record and self.kind == "C" and record.event.kind
        or subject.result and subject.result.competitionKind
    self.aside:set({
        file = self.kind == "T" and addon.Art.picture("EventTrophy")
            or addon.Art.competitionPicture(Model.kinds[kind] and kind or 5),
        title = Widget.display(subject.title),
        meta = subject.closed and L.competitionClosedOn:format(
            addon.CalendarWords.shortMoment(subject.closed, self.core.platform:serverTime())
        ) or L.competitionLive,
        caption = L.competitionResults,
        rows = rows,
        note = #rows == 0 and L.competitionNoScores or nil,
    })
end
