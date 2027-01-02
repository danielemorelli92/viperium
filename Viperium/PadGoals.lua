local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Mouse, Parts, Squads = addon.GoalsView, addon.PadParts, addon.Squads
local Roster, Week, Page = addon.RaidRoster, addon.RosterWeek, addon.RosterPage
local Words, Entry, State = addon.CalendarWords, addon.GoalsEntry, addon.GoalsRoster.state
local colors, display, text, words = Theme.colors, Widgets.display, L.roster, L.padGoals

-- Raid di gilda with the joystick: LT and RT turn the rosters with the raids, the
-- evenings of the player, those when most of the roster is there, who asks to come in,
-- who is in it, the squad of the next raid for the officers and the other goals, each a
-- list with its sheet (PadList.lua). The roster chosen in the first list is the one the
-- others speak of. What is shown is that of RosterPage.lua, as for the mouse.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadGoals = View

function View.new(core, frame, heading, go)
    local pane = Parts.pane(frame, heading)
    local self =
        setmetatable({ core = core, pane = pane, go = go, signed = true, listed = "raids", does = {} }, View)
    self.squads = Squads.of(core)
    self.board = CreateFrame("Frame", nil, pane)
    self.board:SetAllPoints()
    self.list = addon.PadList.new(core, self.board, function(key)
        local entry = self.list.shown
        if self.listed == "raids" and entry then
            -- The lists after this one are of what was chosen here.
            self.wanted = entry.key
        end
        self.listed = key
        self:refresh()
    end)
    self.picker = addon.NamePicker.new(pane)
    self.alone = { core.character }
    self:buildActions(pane)
    self.form = addon.PadRosterForm.new(core, pane, frame, heading, {
        close = function(id)
            self:close()
            self.wanted, self.listed = id, "raids"
            self.list:point(id or "")
            self:refresh()
        end,
        refused = Widgets.printLine,
    })
    self.hours = addon.PadRosterHours.new(core, pane, frame, heading, {
        close = function()
            self:close()
        end,
        hours = function(...)
            if not core.raidRoster:hours(...) then
                Widgets.printLine(text.refused)
            end
        end,
    })
    -- One member at a time, as with the mouse.
    pane:SetScript("OnUpdate", function()
        local now = core.platform:time() or 0
        if now >= (self.nextRead or 0) then
            self.nextRead = now + 0.1
            if self.board:IsShown() and self.squads:advance(self.guids or self.alone, now) then
                self:refresh()
            end
        end
    end)
    return self
end

-- What only «Altro» does.
function View:buildActions(pane)
    local service = self.core.raidRoster
    -- The roster of the row chosen in the first list, or the one of the others.
    local function roster()
        local entry = self.list.shown
        return self.listed == "raids" and entry and entry.roster
            or self.listed ~= "raids" and self.shown.roster
    end
    local function action(run)
        return Parts.hidden(pane, function()
            local chosen = roster()
            if chosen then
                run(chosen)
            end
        end)
    end
    self.rosterOf = roster
    self.leave = action(function(chosen)
        self:told(service:leave(chosen.id))
    end)
    self.change = action(function(chosen)
        self:openForm(chosen)
    end)
    self.edit = action(function(chosen)
        Page.pick(self.core, self.picker, chosen, function(done)
            self:told(done)
        end)
    end)
    self.wait = action(function(chosen)
        local entry = self.list.shown
        if entry and entry.row then
            self:told(Page.decide(self.core, chosen, { entry.row }, false))
        end
    end)
    self.ready = action(function(chosen)
        self:told(Page.decide(self.core, chosen, Page.ready(chosen, self.shown.now), true))
    end)
    self.guide = action(function(chosen)
        self.go.guide(chosen.content)
    end)
    self.create = Parts.hidden(pane, function()
        self:openForm(nil)
    end)
    self.without = Parts.hidden(pane, function()
        local entry = self.list.shown
        if entry and entry.free then
            self:told(service:toggle(entry.free))
        end
    end)
    self.always = Parts.hidden(pane, function()
        self:told(service:always())
    end)
end

--- A roster or a raid somebody asked for, or the page from its beginning.
function View:choose(wanted)
    self.listed, self.wanted = "raids", wanted
    self:close()
    self.list:point(wanted or "")
    self:refresh()
end

function View:openForm(roster)
    self:close()
    self.board:Hide()
    self.form:show(roster)
    self:tab()
end

function View:openHours(day)
    self:close()
    self.board:Hide()
    self.hours:show(day)
    self:tab()
end

-- Back to the lists.
function View:close()
    self.form.frame:Hide()
    self.hours.frame:Hide()
    local other = not self.board:IsShown()
    self.board:Show()
    if other then
        self:refresh()
        self:tab()
    end
end

function View:tab()
    if self.onTab then
        self.onTab()
    end
end

function View:shellPath()
    if self.board:IsShown() then
        return nil
    end
    local title = self.hours.frame:IsShown() and text.pad.hours
        or self.form.roster and text.changeTitle
        or text.new
    return {
        {
            text = L.goals,
            open = function()
                self:close()
            end,
        },
        { text = title },
    }
end

-- The same table for the same raid, so that its picture is drawn once.
local function subjectOf(content)
    return addon.GoalsTabs.subject({ content = content or "barrowDeeps" })
end

-- The rosters and the raids ------------------------------------------------------------------

-- What a date misses: who can enter, the places and the slots of the squad.
local function teamSheet(self, date, found, facts)
    local team = date.raid and self.squads:team(date, self.at)
    local prepared = team and addon.RaidReady.team(self.core, date, team)
    for _, role in ipairs(Roster.order) do
        facts[#facts + 1] = { L.calendarRoles[role], addon.joined(Entry.place(found.places[role])) }
    end
    for _, box in ipairs(found.boxes or {}) do
        facts[#facts + 1] = { Words.sentence(box[2]), tostring(box[1]) }
    end
    if prepared and team.rows[1] then
        facts[#facts + 1] = { words.ready, L.goalsOf:format(prepared.ready, prepared.total) }
    end
    if team and team.average then
        facts[#facts + 1] = { words.gear, L.goalsAverage:format(team.average) }
    end
    local rows = {}
    for index = 1, math.min(4, team and #team.slots or 0) do
        local slot = team.slots[index]
        rows[index] = { "upgrades", slot.name, L.goalsLack:format(slot.count, team.read) }
    end
    return rows[1] and { { L.goalsTotal, rows, 2 } } or nil
end

local function reply(self, date)
    local answer = date.record.responses[self.core.character]
    return {
        answer and answer.status ~= "N" and L.goalsEvent or L.calendarReply,
        function()
            self.go.event(date.key)
        end,
    },
        answer and L.calendarStates[answer.status] or nil
end

local function planner(self, roster, evening)
    local weekday = L.calendarWeekdayNames[Week.weekday(evening.day)]
    return {
        text.plan:format(weekday),
        function()
            self.go.plan(Page.plan(roster, evening, self.at))
        end,
    }
end

local function dateFacts(self, date)
    return {
        { words.leads, Widgets.memberName(self.core.roster.members[date.event.owner]) },
        { words.seats, tostring(date.event.capacity) },
    }
end

local function rosterEntry(self, listed)
    local core, roster = self.core, listed.roster
    local shown = Page.read(core, self.at, { wanted = roster.id })
    local when, status = Page.card(listed, shown.dates, self.at)
    local date, name, gold = shown.date, display(roster.name), nil
    if date then
        gold, status = reply(self, date)
        status = status or text.status[listed.standing]
    elseif listed.standing == "out" and roster.state == "o" then
        gold = {
            shown.role and text.offerAs:format(L.calendarRoles[shown.role]) or text.offer,
            function()
                self:told(core.raidRoster:propose(roster.id))
            end,
        }
    elseif shown.edits and shown.evening then
        gold = planner(self, roster, shown.evening)
    end
    return {
        key = roster.id,
        roster = roster,
        standing = listed.standing,
        name = name,
        text = Words.sentence(when),
        value = Words.sentence(status),
        color = date and colors.goldTitle or nil,
        icon = "members",
        primary = gold,
        verb = text.pad.who,
        open = function()
            self.wanted, self.listed = roster.id, "roster"
            self:refresh()
        end,
        sheet = function()
            local facts, parts, note
            if date then
                facts = dateFacts(self, date)
                parts = teamSheet(self, date, shown.found, facts)
                note = shown.found.count
            else
                facts = { { words.seats, Page.about(core, roster) } }
                facts[2] = { text.title, Widgets.counted(text.people, #shown.rows) }
                if #shown.now + #shown.later > 0 then
                    facts[3] = { text.pad.proposals, tostring(#shown.now + #shown.later) }
                end
                local lacks = listed.standing ~= "out" and Page.lacks(core, roster, shown.own)
                note = lacks and Words.sentence(lacks)
                    or shown.evening and Words.sentence(Page.summary(shown.evening)) .. ". " .. Page.lacking(
                        shown.evening.lacks
                    )
                    or nil
            end
            return {
                title = name,
                text = Words.sentence(when),
                subject = subjectOf(roster.content),
                note = note,
                facts = facts,
                parts = parts,
            }
        end,
    }
end

-- A raid that no roster does.
local function raidEntry(self, key, date)
    local core = self.core
    local name = display(addon.DungeonCatalogue.name(core.platform, key) or "")
    local when = date and Words.sentence(Words.shortMoment(date.event.start, self.at)) or L.goalsNoDate
    local gold, answer
    if date then
        gold, answer = reply(self, date)
    elseif self.shown.edits then
        gold = {
            L.goalsPlan,
            function()
                self.go.plan({ content = key })
            end,
        }
    end
    return {
        key = key,
        name = name,
        text = when,
        value = answer,
        color = date and colors.goldTitle or nil,
        icon = "dungeon",
        primary = gold,
        verb = L.goalsGuide,
        open = function()
            self.go.guide(key)
        end,
        sheet = function()
            local facts, parts, found = {}, nil, nil
            if date then
                facts, found = dateFacts(self, date), Entry.read(core, date, {}, self.at)
                parts = teamSheet(self, date, found, facts)
            end
            return {
                title = name,
                text = when,
                subject = subjectOf(key),
                note = found and found.count or nil,
                facts = facts,
                parts = parts,
            }
        end,
    }
end

local function newEntry(self)
    return {
        key = "new",
        extra = true,
        name = text.new,
        text = text.noneOfficer,
        icon = "members",
        verb = text.new,
        open = function()
            self:openForm(nil)
        end,
        sheet = function()
            return { title = text.new, text = text.noneOfficer, subject = subjectOf(nil) }
        end,
    }
end

local function raidEntries(self)
    local shown, entries, dated, listed = self.shown, {}, {}, {}
    local function add(key, make)
        entries[#entries + 1] = { key = key, make = make }
    end
    for _, entry in ipairs(shown.list) do
        listed[entry.roster.content] = true
        add(entry.roster.id, function()
            return rosterEntry(self, entry)
        end)
    end
    for _, date in ipairs(shown.dates) do
        if date.raid and not date.roster then
            dated[date.raid] = dated[date.raid] or date
        end
    end
    -- Those with a date first, the soonest before the others.
    local keys = {}
    for _, date in ipairs(shown.dates) do
        if dated[date.raid] == date and not listed[date.raid] then
            keys[#keys + 1] = date.raid
        end
    end
    for _, key in ipairs(Squads.order) do
        if not listed[key] and not dated[key] then
            keys[#keys + 1] = key
        end
    end
    for _, key in ipairs(keys) do
        add(key, function()
            return raidEntry(self, key, dated[key])
        end)
    end
    if shown.edits then
        table.insert(entries, shown.list[1] and #entries + 1 or 1, newEntry(self))
    end
    return entries
end

-- The evenings of the player -----------------------------------------------------------------------

local function mineEntry(self, day)
    local shown, service = self.shown, self.core.raidRoster
    local state, from, till = Week.read(shown.week, day)
    local seat = shown.mine[day]
    local free = state == "can" or state == "usual"
    local look = seat and "busy" or state
    local name = Words.sentence(Page.longDay(day))
    return {
        key = "day:" .. day,
        name = name,
        text = free and Words.sentence(Page.hours(from, till)) or text.chip[look],
        value = free and text.pad[state] or nil,
        color = free and colors.goldTitle or nil,
        icon = free and "check" or "calendar",
        -- X never undoes: to take an evening back is in «Altro».
        free = free and day or nil,
        primary = not free and {
            text.pad.free,
            function()
                self:told(service:toggle(day))
            end,
        } or nil,
        verb = text.pad.hours,
        open = function()
            self:openHours(free and day or nil)
        end,
        sheet = function()
            return {
                title = name,
                text = free and Words.sentence(Page.hours(from, till)) or "",
                subject = self.subject,
                note = text.chip[look],
                facts = { { text.everyDay, Page.hours(shown.week.from, shown.week.till) } },
            }
        end,
    }
end

local function mineEntries(self)
    local shown, entries = self.shown, {}
    if Week.waits(shown.week, shown.today) and shown.week.usual > 0 then
        entries[1] = {
            key = "confirm",
            extra = true,
            name = text.pad.mine,
            text = Words.sentence(Week.choosing(shown.week) and text.choose or text.check),
            icon = "check",
            color = colors.goldTitle,
            primary = {
                text.confirm,
                function()
                    self:told(self.core.raidRoster:confirm())
                end,
            },
            sheet = function()
                return {
                    title = text.pad.mine,
                    text = Words.sentence(text.check),
                    subject = self.subject,
                    note = Words.sentence(Page.nights(shown.week, shown.today)),
                }
            end,
        }
    end
    for day = shown.today, shown.today + Week.days - 1 do
        entries[#entries + 1] = mineEntry(self, day)
    end
    return entries
end

-- The evenings of the roster ----------------------------------------------------------------------

local function eveningEntry(self, evening, best)
    local shown, facts = self.shown, {}
    for place, role in ipairs(Roster.order) do
        facts[place] =
            { L.calendarRoles[role], L.goalsOf:format(evening.counts[role], shown.roster.seats[role]) }
    end
    local name = Words.sentence(Page.longDay(evening.day))
    return {
        key = "evening:" .. evening.day,
        name = name,
        text = Page.can(evening.total),
        color = best and colors.goldTitle or nil,
        icon = "calendar",
        primary = shown.edits and planner(self, shown.roster, evening) or nil,
        sheet = function()
            return {
                title = name,
                text = Words.sentence(text.from:format(Week.hour(evening.start))),
                subject = self.subject,
                note = best and words.best or nil,
                facts = facts,
                parts = { { Page.lacking(evening.lacks), {} } },
            }
        end,
    }
end

-- The best ones first, then the others as they come.
local function eveningEntries(self)
    local shown, entries, listed = self.shown, {}, {}
    for index, evening in ipairs(shown.best) do
        listed[evening.day] = true
        entries[index] = eveningEntry(self, evening, index == 1)
    end
    for day = shown.today, shown.today + Week.days - 1 do
        if entries[1] and shown.byDay[day] and not listed[day] then
            entries[#entries + 1] = eveningEntry(self, shown.byDay[day])
        end
    end
    return entries
end

-- Who asks and who is in --------------------------------------------------------------------------

local function rolesOf(row)
    local names = {}
    for index = 1, #row.roles do
        names[index] = L.calendarRoles[row.roles:sub(index, index)]
    end
    return table.concat(names, ", ")
end

-- A member, with one thing to know in the row: `state` and its color.
local function memberEntry(self, row, state, note)
    local member, roles, shown = row.member, rolesOf(row), self.shown
    local name, color = Widgets.memberName(member), Theme.classColor(member.classID)
    local nights = Words.sentence(Page.nights(row.week, shown.today))
    local level = row.ready and words.ready60 or text.level:format(row.level)
    return {
        key = row.guid,
        row = row,
        name = name,
        color = color,
        classID = member.classID,
        online = member.presence == "memberStatusOnline",
        text = addon.joined(roles, state ~= "" and state or nil),
        value = not row.ready and level or nil,
        verb = L.padMembers.profile,
        open = function()
            self.go.member(row.guid)
        end,
        sheet = function()
            return {
                title = name,
                color = color,
                text = addon.ProfileView.memberStatus(member),
                note = note,
                subject = self.subject,
                facts = {
                    { words.role, roles ~= "" and roles or words.noRole },
                    { text.pad.evenings, nights },
                    { words.level, level },
                    shown.date and { words.nextRaid, state } or nil,
                },
            }
        end,
    }
end

local function proposalEntry(self, row)
    local roster = self.shown.roster
    local state = Page.entrance(self.core, roster, row)
    local entry = memberEntry(self, row, state, Words.sentence(state))
    -- What is missing is in the line already.
    entry.value = nil
    entry.primary = {
        text.accept,
        function()
            self:told(Page.decide(self.core, roster, { row }, true))
        end,
    }
    return entry
end

-- The squad, for the officers, and the other goals ----------------------------------------------

local function squadEntry(self, row)
    local member, fit = row.member, row.fit
    local name, color = Widgets.memberName(member), Theme.classColor(member.classID)
    local gaps = {}
    for _, piece in ipairs(fit and fit.gaps or {}) do
        gaps[#gaps + 1] = {
            piece.id or "upgrades",
            L.goalsSlots[piece.slot] or L.equipmentSlots[piece.slot],
            piece.id and display(addon.NameCatalog.itemName(self.core.platform, piece.id) or "") or nil,
        }
    end
    local state = not fit and L.goalsMemberState[row.state]
        or gaps[1] and words.gaps:format(#gaps)
        or fit.percent < 100 and L.goalsMemberNear
        or L.goalsMemberDone
    local found = self.prepared and self.prepared.byGuid[row.guid]
    -- Of who has told nothing the sentence says why.
    local said = found and (fit or found.lacks[1]) and addon.RaidReady.line(found) or nil
    return {
        name = name,
        color = color,
        classID = member.classID,
        online = member.presence == "memberStatusOnline",
        text = addon.joined(L.calendarRoles[row.role], said or state),
        value = fit and L.goalsShare:format(fit.percent) or nil,
        verb = L.padMembers.profile,
        open = function()
            self.go.member(row.guid)
        end,
        sheet = function()
            return {
                title = name,
                color = color,
                text = L.calendarRoles[row.role] or "",
                subject = self.subject,
                note = addon.joined(said, fit and L.goalsPercent:format(fit.percent) or not said and state),
                parts = gaps[1] and { { words.improve, gaps } } or nil,
            }
        end,
    }
end

local function goalEntry(self, goal)
    local level = goal.key == "level"
    local name = level and L.goalsLevel:format(goal.total, Squads.level)
        or L.goalsCraft:format(display(addon.GameNames.profession(goal.name)))
    local count = level and L.goalsLevelCount:format(goal.count, goal.total)
        or L.goalsCraftCount:format(Widgets.memberName(goal.member), goal.count)
    return {
        key = goal.key or goal.name,
        name = name,
        text = count,
        icon = level and "members" or "crafting",
        verb = words.members,
        open = self.go.members,
        sheet = function()
            return { title = name, text = count, subject = self.subject }
        end,
    }
end

-- The page -----------------------------------------------------------------------------------------

-- The names of the lists: those of a roster only when there is one.
local function namesOf(self, team, goals)
    local shown = self.shown
    local names = { { "raids", words.lists.raids }, { "mine", text.pad.mine } }
    if shown.roster then
        names[#names + 1] = { "evenings", text.pad.evenings }
        local asking = #shown.now + #shown.later
        names[#names + 1] = asking > 0 and { "proposals", text.pad.proposals, asking } or nil
        names[#names + 1] = { "roster", text.title, #shown.rows }
    end
    names[#names + 1] = team and { "squad", L.goalsSquad, #team } or nil
    names[#names + 1] = goals[1] and { "goals", L.goalsOthers, #goals } or nil
    return names
end

-- The rows of a list and, for when it is empty, what to say.
local function entriesOf(self, team, goals)
    local shown, entries = self.shown, {}
    local function all(rows, make)
        for _, row in ipairs(rows) do
            entries[#entries + 1] = {
                key = row.guid or row.key or row.name,
                make = function()
                    return make(self, row)
                end,
            }
        end
    end
    if self.listed == "raids" then
        return raidEntries(self)
    elseif self.listed == "mine" then
        return mineEntries(self)
    elseif self.listed == "evenings" then
        return eveningEntries(self), shown.rows[1] and text.pad.eveningsNone or text.eveningsEmpty
    elseif self.listed == "goals" then
        all(goals, goalEntry)
    elseif self.listed == "squad" then
        all(team, squadEntry)
    elseif self.listed == "proposals" then
        all(shown.now, proposalEntry)
        all(shown.later, proposalEntry)
    else
        all(shown.rows, function(_, row)
            local found = shown.found
            local note = found and found.known and L.raidEntry.shared or nil
            return memberEntry(self, row, (State(row, shown)), note)
        end)
    end
    return entries, text.nobody
end

function View:refresh()
    local core = self.core
    local at = core:verified() and core.platform:serverTime()
    if not at then
        return
    elseif not self.board:IsShown() then
        -- A form keeps what was chosen in it.
        return
    end
    self.officer = core.policy:displayModerates() and true or false
    local choice = { wanted = self.wanted, again = self.listed == "evenings" }
    local shown = Page.read(core, at, choice)
    if self.wanted and not shown.roster and not shown.raid then
        self.wanted, choice.wanted = nil, nil
        shown = Page.read(core, at, choice)
    end
    self.at, self.shown = at, shown
    self.subject = subjectOf(shown.roster and shown.roster.content or shown.raid)
    local date = shown.date
    self.team = date and date.raid and self.squads:team(date, at) or nil
    if self.team then
        self.squads:request(self.team)
    end
    self.prepared = self.team and addon.RaidReady.team(core, date, self.team)
    self.guids = Page.guids(core, shown, self.team)
    Page.request(core, shown)
    local goals = self.squads:others(date and date.event.capacity)
    local team = self.officer and self.team and self.team.rows or nil
    local names, found = namesOf(self, team, goals), false
    for _, name in ipairs(names) do
        found = found or name[1] == self.listed
    end
    self.listed = found and self.listed or "raids"
    local entries, message = entriesOf(self, team, goals)
    self.list:set(names, self.listed, entries, not entries[1] and message or nil)
end

--- What «Altro» offers: of a roster, to leave it and, for who decides, its members, its
--- form and who waits; of the own evenings, that they are always these.
function View:more()
    local more, entry = {}, self.list.shown
    if not self.board:IsShown() or not self.shown then
        return more
    end
    local service, roster = self.core.raidRoster, self.rosterOf()
    local edits = service:decides(nil, true)
    if self.listed == "mine" then
        local week, today = self.shown.week, self.shown.today
        if entry and entry.free then
            more[1] = { text.pad.busy, self.without, own = true }
        end
        if not Week.waits(week, today) and not Week.choosing(week) and Week.differs(week, today) then
            more[#more + 1] = { text.always, self.always }
        end
        return more
    elseif self.listed == "proposals" then
        if entry and entry.row and entry.row.standing ~= "later" then
            more[1] = { text.wait, self.wait, own = true }
        end
        local able = #Page.ready(roster, self.shown.now)
        if able > 0 then
            more[#more + 1] = { Widgets.counted(text.acceptReady, able), self.ready }
        end
        return more
    end
    if roster and (self.listed == "raids" or self.listed == "roster") then
        local standing = service:standing(roster, self.core.character)
        if standing ~= "out" then
            more[1] = { standing == "in" and words.leave or text.pad.takeBack, self.leave }
        end
        if edits then
            more[#more + 1] = { text.edit, self.edit }
            more[#more + 1] = { text.change, self.change }
        end
        if roster.content ~= "dungeon" then
            more[#more + 1] = { L.goalsGuide, self.guide }
        end
    end
    if edits and self.listed == "raids" then
        more[#more + 1] = { text.new, self.create }
    end
    return more
end
