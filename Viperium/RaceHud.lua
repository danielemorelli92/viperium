local _, addon = ...
local L, Theme = addon.L, addon.Theme

-- The race window (board PuntiEvento): while a joined competition runs it
-- shows the own points, the place, the Scaglie at stake for that place and
-- the time left; the latest gains fade below it, a new one flies to the
-- window and an overtaking shows a short banner. It only presents the
-- competition's own ledger: it scores and sends nothing.
local Hud = {}
Hud.__index = Hud
addon.RaceHud = Hud

local WIDTH, HEADER = 230, 24
local LOG_LINES, LOG_SECONDS, FADE_SECONDS = 3, 12, 4
local BANNER_SECONDS, FLIGHT_SECONDS = 2.5, 0.9

-- The place and the prize a sealed race would give now, tie rule included.
local function atStake(core, record, board, own, teamMode)
    local Scaglie = addon.Scaglie
    local prizes = record.event.prizes
    if not prizes or own.total <= 0 then
        return own.rank, 0
    end
    local members = {}
    for guid, player in pairs(record.players) do
        local key = teamMode and player.team or guid
        members[key] = members[key] or {}
        table.insert(members[key], guid)
    end
    local rows, tied = {}, false
    for _, row in ipairs(board) do
        rows[#rows + 1] = { rank = row.rank, total = row.total, members = members[row.key] or {} }
        tied = tied or (row ~= own and row.rank == own.rank)
    end
    -- The balances only order a tie, so they are read only then.
    local balances
    if tied and own.rank <= Scaglie.places then
        local _, held = Scaglie.ledger(core.guild)
        balances = held
    end
    local award = Scaglie.award(Scaglie.standings(rows), prizes, balances)[core.character]
    return award and award.place or own.rank, award and award.amount or 0
end

-- The joined competition running now, the first to end when there are more.
function Hud.current(core, at, dismissed)
    local service, Model = core.competitions, addon.CompetitionModel
    local best, bestKey
    if not at or not service:ready() then
        return nil
    end
    for key, record in pairs(service:data() or {}) do
        local event = record.event
        if
            record.players[core.character]
            and not record.cancelled
            and not record.seal
            and at >= event.start
            and at < Model.limit(event)
            -- After the time only who still has battlegrounds to play.
            and (at < Model.finish(event) or service:matchesPlayed(record) < event.matches)
            and service:visible(record, at)
            and not (dismissed and dismissed[key])
        then
            local finish = best and Model.finish(best.event)
            if
                not best
                or Model.finish(event) < finish
                or (Model.finish(event) == finish and key < bestKey)
            then
                best, bestKey = record, key
            end
        end
    end
    return best, bestKey
end

-- What the window shows for a race: `rank`, `gap`, `fraction` and `prize`
-- only when this client may see the scores.
function Hud.read(core, record, at)
    local Model, me = addon.CompetitionModel, core.character
    local event = record.event
    local state = { title = event.title, left = math.max(0, Model.finish(event) - at), gains = {} }
    -- Catches count here at once; the standings get their totals later.
    local run = record.catchRuns and record.catchRuns[me]
    local waiting = core.competitions:waitingPoints(record)
    for _, catch in ipairs(run and run.recent or {}) do
        state.gains[catch.id] = { points = catch.points, rule = catch.rule }
    end
    if event.matches then
        state.matches, state.played = event.matches, core.competitions:matchesPlayed(record)
    end
    if not core.competitions:canSeeScores(record) then
        state.hidden = true
        state.points = core.competitions:personalPoints(record) + waiting
        for id, points in pairs((record.personalGains or {})[me] or {}) do
            if not (run and run.sent[id]) then
                state.gains[id] = { points = points }
            end
        end
        return state
    end
    local teamMode = event.teams > 0
    local board = Model.board(record)
    local mine = teamMode and record.players[me].team or me
    local own, below
    for _, row in ipairs(board) do
        if row.key == mine then
            own = row
        elseif own and not below then
            below = row
        end
    end
    state.team = teamMode
    state.points = (own and own.total or 0) + waiting
    if own and own.total > 0 then
        state.rank, state.prize = atStake(core, record, board, own, teamMode)
        state.prizes = event.prizes ~= nil
        state.gap = board[1].total - own.total
        state.fraction = own.total / math.max(1, board[1].total)
        state.below = below and below.key
    end
    for id, sequence in pairs(record.index) do
        local entry = record.ledger[sequence]
        if entry and entry.target == me and entry.delta ~= 0 and not (run and run.sent[id]) then
            state.gains[id] = { points = entry.delta, rule = entry.rule, sequence = sequence }
        end
    end
    return state
end

function Hud.new(ui)
    return setmetatable({ ui = ui, core = ui.core, dismissed = {}, log = {} }, Hud)
end

function Hud:saved()
    local private = self.core.private
    local record = private and type(private.record) == "function" and private:record()
    if not record then
        return nil
    end
    if type(record.raceHud) ~= "table" then
        record.raceHud = {}
    end
    return record.raceHud
end

local function fraction(value)
    return type(value) == "number" and value >= -0.5 and value <= 0.5 and value or nil
end

function Hud:place()
    local card = self.card
    if card.dragging then
        return
    end
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local saved = self:saved()
    -- By default below the minimap, left of the tracked quests.
    local x = fraction(saved and saved.x) or 0.5
    local top = fraction(saved and saved.y) or 0.5 - 200 / math.max(400, height)
    local limit = math.max(0, width / 2 - WIDTH / 2 - 16)
    card:ClearAllPoints()
    card:SetPoint("TOP", UIParent, "CENTER", math.max(-limit, math.min(limit, x * width)), top * height)
end

local function build(self)
    local card = CreateFrame("Frame", nil, UIParent)
    card:SetFrameStrata("MEDIUM")
    Theme.solid(card)
    card:SetClampedToScreen(true)
    card:SetMovable(true)
    card:SetSize(WIDTH, 92)
    Theme.rectangle(card, { 0.055, 0.078, 0.067, 0.88 }, "BACKGROUND"):SetAllPoints()
    Theme.outline(card, Theme.colors.frame)
    local header = CreateFrame("Button", nil, card)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    header:RegisterForDrag("LeftButton")
    Theme.rectangle(header, Theme.colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", Theme.colors.frame, 1, "ARTWORK")
    header:SetScript("OnEnter", function(control)
        Theme.showTooltip(control, L.raceHudMove)
    end)
    header:SetScript("OnLeave", function()
        Theme.hideTooltip()
    end)
    header:SetScript("OnClick", function()
        self.ui:navigate("competitions", nil, self.key)
        if not self.ui.frame:IsShown() then
            self.ui:show()
        end
    end)
    card.header = header
    card.close = Theme.iconButton(header, "close", L.raceHudClose, 18, function()
        -- Hidden for this race only; the option turns it off for good.
        self.dismissed[self.key] = true
        self:tick()
    end)
    card.close:SetPoint("RIGHT", -3, 0)
    card.time = Theme.text(header, "meta", Theme.colors.goldBright)
    card.time:SetPoint("RIGHT", card.close, "LEFT", -6, 0)
    card.title = Theme.text(header, "meta", Theme.colors.goldTitle)
    card.title:SetPoint("LEFT", 8, 0)
    card.title:SetPoint("RIGHT", card.time, "LEFT", -6, 0)
    card.title:SetWordWrap(false)
    card.points = Theme.text(card, "banner", Theme.colors.text)
    Theme.font(card.points, "page")
    card.points:SetPoint("TOPLEFT", 10, -(HEADER + 6))
    card.rank = Theme.text(card, "button", Theme.colors.goldTitle)
    card.rank:SetPoint("BOTTOMLEFT", card.points, "BOTTOMRIGHT", 8, 2)
    card.gap = Theme.text(card, "label", Theme.colors.secondary)
    card.gap:SetPoint("TOPRIGHT", -10, -(HEADER + 14))
    card.bar = Theme.progress(card, 6, Theme.colors.gold)
    card.bar:SetPoint("TOPLEFT", 10, -(HEADER + 34))
    card.bar:SetPoint("TOPRIGHT", -10, -(HEADER + 34))
    card.mark = Theme.icon(card, "treasury", 14, Theme.colors.goldTitle)
    card.mark:SetPoint("TOPLEFT", 10, -(HEADER + 46))
    card.prize = Theme.text(card, "meta", Theme.colors.secondary)
    card.prize:SetPoint("RIGHT", -10, 0)
    card.lines = {}
    for index = 1, LOG_LINES do
        local line = Theme.text(card, "meta", Theme.colors.text)
        line:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 6, -4 - (index - 1) * 17)
        line:SetPoint("RIGHT", card, "RIGHT", -6, 0)
        line:SetWordWrap(false)
        line:Hide()
        card.lines[index] = line
    end
    local function finishDrag()
        if not card.dragging then
            return
        end
        card:StopMovingOrSizing()
        card.dragging = false
        local saved, x, y = self:saved(), card:GetCenter()
        local cx, cy = UIParent:GetCenter()
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        if saved and x and y and cx and cy and width > 0 and height > 0 then
            saved.x = math.max(-0.5, math.min(0.5, (x - cx) / width))
            saved.y = math.max(-0.5, math.min(0.5, (y + card:GetHeight() / 2 - cy) / height))
        end
        self:place()
    end
    header:SetScript("OnDragStart", function()
        Theme.hideTooltip()
        card.dragging = true
        card:StartMoving()
    end)
    header:SetScript("OnDragStop", finishDrag)
    card:SetScript("OnHide", finishDrag)
    card:RegisterEvent("DISPLAY_SIZE_CHANGED")
    card:RegisterEvent("UI_SCALE_CHANGED")
    card:SetScript("OnEvent", function()
        self:place()
    end)
    card:Hide()
    self.card = card
    return card
end

local function clock(seconds)
    if seconds >= 3600 then
        return ("%d:%02d:%02d"):format(seconds / 3600, seconds / 60 % 60, seconds % 60)
    end
    return ("%02d:%02d"):format(seconds / 60, seconds % 60)
end

function Hud:sound(kit)
    local api, settings = self.core.platform.api, self.core.settings
    local prefs = settings and addon.Notifications.preferences(settings) or {}
    local id = prefs.sound and api.SOUNDKIT and api.SOUNDKIT[kit]
    if id then
        self.core.platform:read(api.PlaySound, id)
    end
end

-- "+2 pt" from the middle of the screen to the window.
function Hud:fly(points)
    if not self.flight then
        local flight = CreateFrame("Frame", nil, UIParent)
        flight:SetFrameStrata("HIGH")
        flight:SetSize(120, 40)
        flight.text = Theme.text(flight, "banner", Theme.colors.goldBright)
        flight.text:SetPoint("CENTER")
        flight:SetScript("OnUpdate", function(frame, elapsed)
            frame.elapsed = frame.elapsed + elapsed
            local step = math.min(1, frame.elapsed / FLIGHT_SECONDS)
            local eased = step * step
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "CENTER", frame.toX * eased, 90 + (frame.toY - 90) * eased)
            frame:SetAlpha(1 - 0.7 * eased)
            if step >= 1 then
                frame:Hide()
            end
        end)
        self.flight = flight
    end
    local flight = self.flight
    local x, y = self.card:GetCenter()
    local cx, cy = UIParent:GetCenter()
    if not x or not y or not cx or not cy then
        return
    end
    Theme.setText(flight.text, L.raceHudGain:format(points))
    flight.toX, flight.toY, flight.elapsed = x - cx, y - cy, 0
    flight:ClearAllPoints()
    flight:SetPoint("CENTER", UIParent, "CENTER", 0, 90)
    flight:SetAlpha(1)
    flight:Show()
    self:sound("LOOT_WINDOW_COIN_SOUND")
end

function Hud:banner(state)
    if not self.overtaking then
        local banner = CreateFrame("Frame", nil, UIParent)
        banner:SetFrameStrata("HIGH")
        banner:SetSize(460, 92)
        banner:SetPoint("TOP", UIParent, "TOP", 0, -150)
        Theme.rectangle(banner, { 0.055, 0.078, 0.067, 0.72 }, "BACKGROUND"):SetAllPoints()
        Theme.line(banner, "TOP", Theme.colors.gold, 1, "ARTWORK")
        Theme.line(banner, "BOTTOM", Theme.colors.gold, 1, "ARTWORK")
        banner.tag = Theme.text(banner, "meta", Theme.colors.goldBright)
        banner.tag:SetPoint("TOP", 0, -10)
        Theme.setText(banner.tag, L.raceHudOvertaking:upper())
        banner.title = Theme.text(banner, "banner", Theme.colors.goldBright)
        banner.title:SetPoint("TOP", 0, -26)
        banner.detail = Theme.text(banner, "body", Theme.colors.text)
        banner.detail:SetPoint("TOP", 0, -64)
        self.overtaking = banner
    end
    local banner, parts = self.overtaking, {}
    local member = not state.team and self.core.roster.members[state.below]
    if state.team and state.below then
        parts[1] = L.raceHudPassed:format(L.competitionTeam:format(state.below))
    elseif member then
        parts[1] = L.raceHudPassed:format(addon.Widgets.display(member.name or member.target))
    end
    if state.prize > 0 then
        parts[#parts + 1] = L.raceHudStake:format(addon.ScaglieUI.amount(state.prize))
    end
    Theme.setText(banner.title, (state.team and L.raceHudTeamPlace or L.raceHudPlace):format(state.rank))
    Theme.setText(banner.detail, table.concat(parts, " · "))
    banner:Show()
    self.bannerUntil = self.core.platform:time() + BANNER_SECONDS
    self:sound("LEVEL_UP")
end

function Hud:ruleName(record, gain)
    if not gain.rule or gain.rule == 0 then
        return gain.rule and L.raceHudCorrection or L.raceHudOwnGain
    end
    local rules = self.ui.competitions and self.ui.competitions.rules
    if not rules then
        self.rules = self.rules or addon.CompetitionRuleDraft.new(self.core)
        rules = self.rules
    end
    return addon.Widgets.display(rules:name(record.event.kind, gain.rule, 1))
end

-- New gains since the last look; the first look at a race only takes note.
function Hud:observe(record, state, now)
    local fresh = {}
    for id, gain in pairs(state.gains) do
        if self.known and not self.known[id] then
            gain.id = id
            fresh[#fresh + 1] = gain
        end
    end
    table.sort(fresh, function(a, b)
        if (a.sequence or 0) ~= (b.sequence or 0) then
            return (a.sequence or 0) < (b.sequence or 0)
        end
        return a.id < b.id
    end)
    local sum = 0
    for _, gain in ipairs(fresh) do
        sum = sum + gain.points
        table.insert(self.log, 1, {
            at = now,
            text = L.raceHudLog:format(gain.points, self:ruleName(record, gain)),
        })
    end
    for index = #self.log, LOG_LINES + 1, -1 do
        self.log[index] = nil
    end
    if sum > 0 then
        self:fly(sum)
    end
    if self.known and state.rank and self.rank and state.rank < self.rank then
        self:banner(state)
    end
    self.known = state.gains
    self.rank = state.rank or self.rank
end

function Hud:present(state, now)
    local card = self.card
    Theme.setText(card.title, addon.Widgets.display(state.title))
    local time = state.left > 0 and clock(state.left) or nil
    if state.matches then
        local played = L.raceHudMatches:format(state.played, state.matches)
        time = time and played .. " · " .. time or played
    end
    Theme.setText(card.time, time or clock(0))
    Theme.setText(card.points, L.competitionPointsValue:format(state.points))
    Theme.setText(card.rank, state.rank and L.scagliePlace:format(state.rank) or "")
    Theme.setText(card.gap, state.gap and state.gap > 0 and L.raceHudGap:format(state.gap) or "")
    Theme.setProgress(card.bar, state.fraction or 0, WIDTH - 20)
    local line, marked
    if state.hidden then
        line = L.raceHudHidden
    elseif not state.rank then
        line = L.raceHudStart
    elseif state.prizes then
        marked = state.prize > 0
        line = marked and L.raceHudPrize:format(state.rank, addon.ScaglieUI.amount(state.prize))
            or L.raceHudNoPrize
    else
        line = state.team and L.raceHudTeam or L.raceHudFree
    end
    card.mark:SetShown(marked == true)
    card.prize:SetPoint("TOPLEFT", marked and 28 or 10, -(HEADER + 46))
    Theme.setText(card.prize, line)
    for index, region in ipairs(card.lines) do
        local row = self.log[index]
        local age = row and now - row.at
        local shown = age ~= nil and age < LOG_SECONDS
        region:SetShown(shown)
        if shown then
            Theme.setText(region, row.text)
            local fade = math.min(1, (LOG_SECONDS - age) / FADE_SECONDS)
            region:SetAlpha(fade * (1 - 0.25 * (index - 1)))
        end
    end
end

function Hud:hide()
    if self.card then
        self.card:Hide()
    end
    for _, frame in pairs({ self.flight, self.overtaking }) do
        frame:Hide()
    end
    self.key, self.known, self.rank, self.log = nil, nil, nil, {}
end

-- Whether the window is telling this race's points, so no toast repeats them.
function Hud:tells(title)
    return self.card ~= nil and self.card:IsShown() and self.title == title
end

-- Every half second from the addon ticker, whatever page is open.
function Hud:tick()
    local core = self.core
    local now, at = core.platform:time(), core.platform:serverTime()
    local settings = core.settings
    local record, key
    if now and at and not (settings and settings.raceHud == false) then
        record, key = Hud.current(core, at, self.dismissed)
    end
    if not record then
        if self.key or (self.card and self.card:IsShown()) then
            self:hide()
        end
        return
    end
    if self.key ~= key or self.character ~= core.character then
        self:hide()
        self.key, self.character = key, core.character
    end
    if not self.card then
        build(self)
    end
    self.title = record.event.title
    if not self.card:IsShown() then
        self:place()
        self.card:Show()
    end
    local state = Hud.read(core, record, at)
    self:observe(record, state, now)
    self:present(state, now)
    if self.overtaking and self.bannerUntil and now >= self.bannerUntil then
        self.overtaking:Hide()
        self.bannerUntil = nil
    end
end
