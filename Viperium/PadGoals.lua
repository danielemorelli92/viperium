local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Mouse, Parts, Squads = addon.GoalsView, addon.PadParts, addon.Squads
local Roster, Words, Entry = addon.RaidRoster, addon.CalendarWords, addon.GoalsEntry
local colors, display, text, words = Theme.colors, Widgets.display, L.roster, L.padGoals

-- Raid di gilda with the joystick: LT and RT turn the raids, the evenings of the
-- roster, who is in it, the squad of the next raid for the officers and the other
-- goals, each a list with its sheet (PadList.lua). The numbers are those of
-- GoalsView.lua.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadGoals = View

function View.new(core, frame, heading, go)
    local pane = Parts.pane(frame, heading)
    local self =
        setmetatable({ core = core, pane = pane, go = go, signed = true, listed = "raids", does = {} }, View)
    self.squads = Squads.of(core)
    self.subjects = {}
    self.list = addon.PadList.new(core, pane, function(key)
        self.listed = key
        self:refresh()
    end)
    self.picker = addon.NamePicker.new(pane)
    self.alone = { core.character }
    self.leave = Parts.hidden(pane, function()
        self:told(core.raidRoster:say(0))
    end)
    self.without = Parts.hidden(pane, function()
        local entry = self.list.shown
        if entry and entry.bit then
            self:told(core.raidRoster:say(self.evenings - entry.bit))
        end
    end)
    self.edit = Parts.hidden(pane, function()
        self:editRoster()
    end)
    -- One member at a time, as with the mouse.
    pane:SetScript("OnUpdate", function()
        local now = core.platform:time() or 0
        if now >= (self.nextRead or 0) then
            self.nextRead = now + 0.1
            if self.squads:advance(self.team and self.team.guids or self.alone, now) then
                self:refresh()
            end
        end
    end)
    return self
end

--- A raid somebody asked for, or the page from its beginning.
function View:choose(raid)
    self.listed = "raids"
    self.list:point(raid or "")
    self:refresh()
end

-- The same table for the same raid, so that its picture is drawn once.
local function subjectOf(self, raid)
    self.subjects[raid] = self.subjects[raid] or addon.Art.dungeonSubject(raid)
    return self.subjects[raid]
end

-- The raids -----------------------------------------------------------------------------

-- What the next raid misses: who can enter, the places and the slots of the squad.
local function teamSheet(team, found, prepared, facts)
    for _, role in ipairs(Roster.order) do
        facts[#facts + 1] = { L.calendarRoles[role], addon.joined(Entry.place(found.places[role])) }
    end
    for _, box in ipairs(found.boxes or {}) do
        facts[#facts + 1] = { Words.sentence(box[2]), tostring(box[1]) }
    end
    if prepared and team.rows[1] then
        facts[#facts + 1] = { words.ready, L.goalsOf:format(prepared.ready, prepared.total) }
    end
    if team.average then
        facts[#facts + 1] = { words.gear, L.goalsAverage:format(team.average) }
    end
    local rows = {}
    for index = 1, math.min(4, #team.slots) do
        local slot = team.slots[index]
        rows[index] = { "upgrades", slot.name, L.goalsLack:format(slot.count, team.read) }
    end
    return rows[1] and { { L.goalsTotal, rows, 2 } } or nil
end

local function raidEntry(self, key, entry, at)
    local core = self.core
    local name = display(addon.DungeonCatalogue.name(core.platform, key) or "")
    local when = entry and Words.sentence(Words.shortMoment(entry.event.start, at)) or L.goalsNoDate
    local answer = entry and entry.record.responses[core.character]
    local plans = not entry and core.calendar:canCreate("raid", core.character, true)
    local gold = entry
            and {
                answer and answer.status ~= "N" and L.goalsEvent or L.calendarReply,
                function()
                    self.go.event(entry.key)
                end,
            }
        or plans and {
            L.goalsPlan,
            function()
                self.go.plan(key, self.goodDay)
            end,
        }
        or nil
    return {
        key = key,
        name = name,
        text = when,
        value = answer and L.calendarStates[answer.status] or nil,
        color = entry and colors.goldTitle or nil,
        icon = "dungeon",
        primary = gold,
        verb = L.goalsGuide,
        open = function()
            self.go.guide(key)
        end,
        sheet = function()
            local facts, parts = {}, nil
            if entry then
                local owner = core.roster.members[entry.event.owner]
                facts[1] = { words.leads, Widgets.memberName(owner) }
                facts[2] = { words.seats, tostring(entry.event.capacity) }
                if self.team and self.entry == entry then
                    parts = teamSheet(self.team, self.found, self.prepared, facts)
                end
            end
            return {
                title = name,
                text = when,
                subject = subjectOf(self, key),
                note = not entry and self.hint
                    or self.entry == entry and self.found and self.found.count
                    or nil,
                facts = facts,
                parts = parts,
            }
        end,
    }
end

local function raidEntries(self, upcoming, at)
    local dated, entries = {}, {}
    for _, entry in ipairs(upcoming) do
        dated[entry.raid] = dated[entry.raid] or entry
    end
    -- The next one first, then the others in the order of the raids.
    local function add(key)
        entries[#entries + 1] = {
            key = key,
            make = function()
                return raidEntry(self, key, dated[key], at)
            end,
        }
    end
    local first = upcoming[1] and upcoming[1].raid
    if first then
        add(first)
    end
    for _, key in ipairs(Squads.order) do
        if key ~= first then
            add(key)
        end
    end
    return entries
end

-- The evenings -----------------------------------------------------------------------------

local function evening(index)
    return Words.sentence(L.calendarWeekdayNames[Roster.evenings[index].weekday])
end

local function eveningEntry(self, index, plan, best)
    local night, entry = Roster.evenings[index], plan[index]
    local mine = self.inside and Roster.free({ evenings = self.evenings }, night)
    local facts = {}
    for place, role in ipairs(Roster.order) do
        facts[place] = { L.calendarRoles[role], L.goalsOf:format(entry.counts[role], self.places[role]) }
    end
    return {
        key = "evening:" .. index,
        bit = mine and night.bit or nil,
        name = evening(index),
        text = text.ready:format(entry.total),
        value = mine and words.there or nil,
        color = entry == best and colors.goldTitle or nil,
        icon = mine and "check" or "calendar",
        primary = not mine and {
            words.come,
            function()
                self:told(self.core.raidRoster:say((self.inside and self.evenings or 0) + night.bit))
            end,
        } or nil,
        sheet = function()
            return {
                title = evening(index),
                text = mine and words.there or "",
                subject = subjectOf(self, self.raid),
                note = entry == best and words.best or nil,
                facts = facts,
                parts = { { addon.GoalsRoster.lacking(entry.lacks), {} } },
            }
        end,
    }
end

-- Who is in the roster -----------------------------------------------------------------------

local function eveningsOf(row)
    local names = {}
    for index, night in ipairs(Roster.evenings) do
        names[#names + 1] = Roster.free(row, night) and evening(index) or nil
    end
    return table.concat(names, ", ")
end

local function rolesOf(row)
    local names = {}
    for index = 1, #row.roles do
        names[index] = L.calendarRoles[row.roles:sub(index, index)]
    end
    return table.concat(names, ", ")
end

local function memberEntry(self, row)
    local member, roles = row.member, rolesOf(row)
    local name, color = Widgets.memberName(member), Theme.classColor(member.classID)
    local found = self.found
    local level = row.ready and words.ready60 or text.level:format(row.level)
    local answer, state = found and found.answers[row.guid], nil
    if found and (answer or row.ready) then
        state = Entry.line(found.raid, found.states[row.guid], answer, found.known)
    end
    return {
        name = name,
        color = color,
        classID = member.classID,
        online = member.presence == "memberStatusOnline",
        text = addon.joined(roles, state or eveningsOf(row)),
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
                note = found and found.known and L.raidEntry.shared or nil,
                subject = subjectOf(self, self.raid),
                facts = {
                    { words.role, roles ~= "" and roles or words.noRole },
                    { text.evenings, eveningsOf(row) },
                    { words.level, level },
                    state and { words.nextRaid, state } or nil,
                },
            }
        end,
    }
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
                subject = subjectOf(self, self.raid),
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
            return { title = name, text = count, subject = subjectOf(self, self.raid) }
        end,
    }
end

-- The page -----------------------------------------------------------------------------------------

function View:refresh()
    local core = self.core
    local at = core:verified() and core.platform:serverTime()
    if not at then
        return
    end
    local upcoming, roster = self.squads:upcoming(at), core.raidRoster
    self.officer = core.policy:displayModerates() and true or false
    self.entry = upcoming[1]
    self.named = self.entry and self.entry.raid or nil
    self.raid = self.named or Mouse.smallest
    self.team = self.entry and self.squads:team(self.entry, at) or nil
    if self.team then
        self.squads:request(self.team)
    end
    self.prepared = self.team and addon.RaidReady.team(core, self.entry, self.team)
    local rows = roster:rows()
    self.found = self.entry and Entry.read(core, self.entry, rows, at) or nil
    if self.found then
        Entry.request(core, rows)
    end
    self.inside, self.evenings = roster:of(core.character)
    local seats = addon.CalendarPlan.seats[self.raid]
    self.places = { T = seats[2], H = seats[3], D = seats[4] }
    local plan, best = Roster.plan(rows, self.places)
    self.goodDay = best and Mouse.nextDay(best.evening.weekday, at) or nil
    self.hint = best
            and text.best:format(
                L.calendarWeekdayNames[best.evening.weekday],
                best.total,
                addon.GoalsRoster.lacking(best.lacks)
            )
        or nil
    local goals = self.squads:others(self.entry and self.entry.event.capacity)
    local team = self.officer and self.team and self.team.rows or nil
    local names = {
        { "raids", words.lists.raids },
        { "evenings", words.lists.evenings },
        { "roster", text.title, #rows },
    }
    names[#names + 1] = team and { "squad", L.goalsSquad, #team } or nil
    names[#names + 1] = goals[1] and { "goals", L.goalsOthers, #goals } or nil
    local found
    for _, name in ipairs(names) do
        found = found or name[1] == self.listed
    end
    self.listed = found and self.listed or "raids"
    local entries, message = {}, nil
    if self.listed == "raids" then
        entries = raidEntries(self, upcoming, at)
    elseif self.listed == "evenings" then
        for index = 1, #Roster.evenings do
            entries[index] = eveningEntry(self, index, plan, best)
        end
    elseif self.listed == "goals" then
        for index, goal in ipairs(goals) do
            entries[index] = goalEntry(self, goal)
        end
    else
        local squad = self.listed == "squad"
        for index, row in ipairs(squad and team or rows) do
            entries[index] = {
                key = row.guid,
                make = function()
                    if squad then
                        return squadEntry(self, row)
                    end
                    return memberEntry(self, row)
                end,
            }
        end
        message = text.nobody
    end
    self.list:set(names, self.listed, entries, not entries[1] and message or nil)
end

--- What «Altro» offers: to give up an evening, unless it is the only one, to leave the
--- roster and, for who decides, to add and take away members.
function View:more()
    local more, entry = {}, self.list.shown
    if self.listed == "evenings" then
        if entry and entry.bit and self.evenings ~= entry.bit then
            more[1] = { words.notThere, self.without, own = true }
        end
    end
    if self.inside and (self.listed == "evenings" or self.listed == "roster") then
        more[#more + 1] = { words.leave, self.leave }
    end
    if self.listed == "roster" and self.core.raidRoster:decides(nil, true) then
        more[#more + 1] = { text.edit, self.edit }
    end
    return more
end
