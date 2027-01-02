local _, addon = ...
-- The rosters of the guild. Who may create the raids makes one for one content, lets
-- in who asked and sets aside who has to wait; a member asks to come in, or leaves.
-- Everybody says once, for all of them, when one is free (RosterWeek). A roster
-- outlives every date: who comes to one raid is its event, and a link of its own says
-- which roster the event belongs to, because an event has no room for it.
local Profile, Wire, Week, Codec = addon.Profile, addon.RecordWire, addon.RosterWeek, addon.RosterWire
local Roster = {}
Roster.__index = Roster
addon.RaidRoster = Roster
Roster.prefix, Roster.codec = Codec.prefix, Codec

Roster.order = Week.roles
-- From this level a member can raid; the others are on their way.
Roster.level = 60
-- Days without entering the game after which a member is not counted.
Roster.away = 14
-- The contents of a roster, in the order of the form.
Roster.contents = { "barrowDeeps", "hyjalSummit", "onyxiasLair", "dungeon" }
-- Up to these seats there is a measure of who is ready (RaidReady).
Roster.measured = 10
-- Rosters open together, and days a closed one is remembered, so that who was away
-- does not bring it back.
Roster.most, Roster.remembered = 8, 120
-- Days for which the officers repeat who left a roster.
Roster.recalled = 30
-- Days in which a roster is still news.
local news = 14

local letters = { TANK = "T", HEALER = "H", DAMAGER = "D" }

function Roster.new(core)
    return setmetatable({ core = core, revision = 0, due = {} }, Roster)
end

function Roster:reset()
    self.transport, self.probed, self.probeAt, self.shareAt = nil, nil, nil, nil
    self.checkAt, self.nextReply, self.due = nil, nil, {}
    self.revision = self.revision + 1
end

function Roster:start()
    if not self.transport and self.core.platform:register(Codec.prefix) then
        self.transport = addon.RecordTransport.new(self.core, self, Codec)
    end
end

-- `members` and `decisions` are those of the version with one roster.
local parts = { "members", "decisions", "words", "rosters", "links" }

function Roster:data(create)
    local guild = self.core.guild
    if guild and type(guild.raidRoster) ~= "table" and create then
        guild.raidRoster = {}
    end
    local data = guild and type(guild.raidRoster) == "table" and guild.raidRoster or nil
    if data then
        for _, part in ipairs(parts) do
            data[part] = type(data[part]) == "table" and data[part] or {}
        end
    end
    return data
end

local function stored(self, part)
    local data = self:data()
    return data and data[part] or {}
end

-- Something of this character's has to reach the guild, a moment later: who clicks on
-- three evenings says it once.
local function touch(self, what)
    self.revision = self.revision + 1
    self.due[what] = true
    self.shareAt = (self.core.platform:time() or 0) + 2
end

-- The members ------------------------------------------------------------------------

--- The roles of a profile, the one in play first: "TD".
function Roster.rolesOf(profile)
    local combat = profile and type(profile.combat) == "table" and profile.combat or {}
    local first = letters[Profile.playedRole(combat) or combat.role]
    local text = first or ""
    for _, role in ipairs(Profile.rolesOf(Profile.declaredRoles(combat))) do
        if letters[role] ~= first then
            text = text .. letters[role]
        end
    end
    return text
end

function Roster:ownRoles()
    return Roster.rolesOf(self.core.profiles:localProfile(self.core.character))
end

-- The evenings said with the version before: Friday, Saturday and Sunday, as usual.
local function former(own)
    local week = Week.new()
    week.usual, week.sure = own.evenings * 16, own.evenings > 0 and 1 or 0
    return week
end

--- When a member is free (RosterWeek), also when nothing was ever said.
function Roster:week(guid)
    local word, own = stored(self, "words")[guid], stored(self, "members")[guid]
    return word or own and former(own) or Week.new()
end

--- Who was in the only roster of the version before, as guid -> role or false.
function Roster:formerMembers()
    local found, members = {}, self.core.roster.members
    local said, decided = stored(self, "members"), stored(self, "decisions")
    for _, list in ipairs({ said, decided }) do
        for guid in pairs(list) do
            local own, decision = said[guid], decided[guid]
            local inside = own ~= nil and own.evenings > 0
            if decision and (not own or decision.at >= own.at) then
                inside = decision.inside
            end
            if inside and members[guid] then
                found[guid] = decision and decision.role or false
            end
        end
    end
    return found
end

-- The rosters --------------------------------------------------------------------------

function Roster:get(id)
    local roster = id and stored(self, "rosters")[id]
    return roster and roster.state ~= "x" and roster or nil
end

function Roster.capacity(roster)
    return roster.seats.T + roster.seats.H + roster.seats.D
end

--- The seats a content asks for: { T, H, D }.
function Roster.usualSeats(content)
    local seats = addon.CalendarPlan.seats[content] or { 5, 1, 1, 3 }
    return { T = seats[2], H = seats[3], D = seats[4] }
end

--- How long an evening lasts, in half hours: as the form of the calendar proposes.
function Roster.length(roster)
    return roster.content == "dungeon" and 4 or 6
end

-- When a member last asked to come into a roster and when it last left it, and the role it
-- asked with. Its own word says so; the officers repeat it for who is not in the game now
-- and for who plays from another computer. Of each the last moment holds.
local function moments(self, roster, guid)
    local word, heard = stored(self, "words")[guid], roster.asks[guid]
    local own = word and word.rosters[roster.id]
    return math.max(own and own.asked or 0, heard and heard.at or 0),
        math.max(own and own.left or 0, roster.gone[guid] or 0),
        heard and heard.role
end

--- How a member stands in a roster, then the role an officer gave:
---   in     let in, and not left since
---   asked  asks to come in
---   later  still asks, but an officer set it aside
---   out
--- Only who leaves cancels what an officer decided: who asks before hearing that it was
--- let in stays in.
function Roster:standing(roster, guid)
    local asked, left, role = moments(self, roster, guid)
    local decision = roster.decisions[guid]
    if decision and decision.inside and decision.at > left then
        return "in", decision.role
    elseif asked > left then
        return decision and not decision.inside and "later" or "asked", role
    end
    return "out"
end

-- Every guid a roster has to do with.
local function concerned(self, roster)
    local seen = {}
    for _, list in ipairs({ roster.decisions, roster.asks, roster.gone }) do
        for guid in pairs(list) do
            seen[guid] = true
        end
    end
    for guid, word in pairs(stored(self, "words")) do
        if word.rosters[roster.id] then
            seen[guid] = true
        end
    end
    return seen
end

local function byLevel(a, b)
    if a.level ~= b.level then
        return a.level > b.level
    elseif a.name ~= b.name then
        return a.name < b.name
    end
    return a.guid < b.guid
end

--- The members let in, the highest level first, and those who ask: { guid, member,
--- name, level, week, roles, ready, standing }. `ready` has the level of the raids.
--- Who has been away for long is left out.
function Roster:rows(roster)
    local inside, asking, core = {}, {}, self.core
    for guid in pairs(concerned(self, roster)) do
        local member = core.roster.members[guid]
        local standing, role = self:standing(roster, guid)
        if member and standing ~= "out" and (addon.GuildBoard.absence(member) or 0) < Roster.away then
            local word = stored(self, "words")[guid]
            local own = stored(self, "members")[guid]
            local roles = word and word.roles or own and own.roles or ""
            roles = roles ~= "" and roles or role or Roster.rolesOf(core.profiles:memberProfile(guid))
            local list = standing == "in" and inside or asking
            list[#list + 1] = {
                guid = guid,
                member = member,
                name = member.target or "",
                level = member.level or 0,
                week = self:week(guid),
                roles = roles,
                ready = (member.level or 0) >= Roster.level,
                standing = standing,
            }
        end
    end
    table.sort(inside, byLevel)
    table.sort(asking, byLevel)
    return inside, asking
end

--- Whether who asks could come in now: { state, lacks, unknown, percent, enough } as
--- RaidReady says it. The measure of the equipment is for a raid of ten: for the
--- others only the level and the access count.
function Roster:entrance(roster, guid)
    local raid = roster.content ~= "dungeon" and roster.content or nil
    local found = addon.RaidReady.of(self.core, guid, raid)
    if raid and Roster.capacity(roster) <= Roster.measured then
        return found
    end
    local result = { lacks = {}, unknown = {} }
    for _, list in ipairs({ "lacks", "unknown" }) do
        for _, what in ipairs(found[list]) do
            if what ~= "gear" then
                table.insert(result[list], what)
            end
        end
    end
    result.state = result.lacks[1] and "short" or result.unknown[1] and "unknown" or "ready"
    return result
end

--- Who asks, as the officers see it: those to look at, then those who have to wait
--- because something is missing or because an officer said so. Each row has `entrance`.
function Roster:proposals(roster, asking)
    local now, later = {}, {}
    for _, row in ipairs(asking or select(2, self:rows(roster))) do
        row.entrance = self:entrance(roster, row.guid)
        local waits = row.standing == "later" or row.entrance.state == "short"
        table.insert(waits and later or now, row)
    end
    return now, later
end

--- Whether «Accetta i pronti» is offered: only where there is a measure of it.
function Roster.measures(roster)
    return roster.content ~= "dungeon" and Roster.capacity(roster) <= Roster.measured
end

--- The open rosters, those of the player first, then the oldest: { roster, standing }.
function Roster:list()
    local rows, rank = {}, { ["in"] = 1, asked = 2, later = 2, out = 3 }
    for _, roster in pairs(stored(self, "rosters")) do
        if roster.state ~= "x" then
            rows[#rows + 1] = { roster = roster, standing = (self:standing(roster, self.core.character)) }
        end
    end
    table.sort(rows, function(a, b)
        local first, second = rank[a.standing], rank[b.standing]
        if first ~= second then
            return first < second
        end
        local born, other = Codec.born(a.roster.id), Codec.born(b.roster.id)
        if born ~= other then
            return born < other
        end
        return a.roster.id < b.roster.id
    end)
    return rows
end

-- The calendar ---------------------------------------------------------------------------

local function laterLink(row, previous)
    return not previous or row.at > previous.at or row.at == previous.at and row.id > previous.id
end

--- The roster an event belongs to: the one it was made for, or the only open one of
--- that raid.
function Roster:rosterOf(key, event)
    local link = stored(self, "links")[key]
    if link then
        return self:get(link.id)
    end
    local raid, only = addon.Squads.raidOf(event), nil
    for _, roster in pairs(raid and stored(self, "rosters") or {}) do
        if roster.state ~= "x" and roster.content == raid then
            if only then
                return nil
            end
            only = roster
        end
    end
    return only
end

--- The events to come, the soonest first, each { key, event, record, raid, roster }.
function Roster:dates(at)
    local core, rows = self.core, {}
    for key, record in pairs(core.calendar:data() or {}) do
        local event = record.current
        if addon.CalendarEvent.live(event, at) and core.roster.members[event.owner] then
            rows[#rows + 1] = {
                key = key,
                event = event,
                record = record,
                raid = addon.Squads.raidOf(event),
                roster = self:rosterOf(key, event),
            }
        end
    end
    table.sort(rows, function(a, b)
        if a.event.start ~= b.event.start then
            return a.event.start < b.event.start
        end
        return a.key < b.key
    end)
    return rows
end

-- Who has a seat at the `dates`, by guid, and the days on which the player has one. Read
-- once for the same dates: a page asks it for each roster.
local function seated(self, dates, at)
    if dates.seats then
        return dates.seats, dates.mine
    end
    local core, seats, mine = self.core, {}, {}
    for _, date in ipairs(dates) do
        local event = date.event
        for _, seat in ipairs(core.calendar:lineup(date.record, at)) do
            if seat.status == "C" then
                seats[seat.guid] = seats[seat.guid] or {}
                table.insert(seats[seat.guid], {
                    start = event.start,
                    stop = addon.CalendarEvent.finish(event),
                    name = date.roster and date.roster.name or event.title,
                    at = seat.at,
                })
                if seat.guid == core.character then
                    mine[Week.today(event.start)] = true
                end
            end
        end
    end
    dates.seats, dates.mine = seats, mine
    return seats, mine
end

--- What else a member does, for RosterWeek.evening: taken(guid, day, start, length)
--- gives { name } of the event where that member has a seat at those hours, and
--- { state = "lock", til } when the raid is already begun with others. Who only waits
--- for a seat is free. Then the days on which the player has one.
function Roster:taken(roster, dates, at)
    local core = self.core
    local seats, mine = seated(self, dates, at)
    local raid = roster and roster.content ~= "dungeon" and roster.content
    return function(guid, day, start, length)
        local from = Week.moment(day, start, at)
        local stop, found = from + length * Week.half, nil
        for _, seat in ipairs(seats[guid] or {}) do
            -- Of two at the same time the last one chosen holds.
            if seat.start < stop and seat.stop > from and (not found or seat.at > found.at) then
                found = seat
            end
        end
        if found then
            return found
        end
        local lock = raid and addon.EntryShare.state(core, guid, raid, from)
        return lock and lock.state == "busy" and { state = "lock", til = lock.til } or nil
    end,
        mine
end

--- The answer of the player to another event at the same hours: its key and its event.
function Roster:clash(wanted, at)
    local finish, event = addon.CalendarEvent.finish, wanted.current
    local key = addon.CalendarEvent.key(event.owner, event.id)
    for other, record in pairs(self.core.calendar:data() or {}) do
        local current, answer = record.current, record.responses[self.core.character]
        if
            other ~= key
            and answer
            and answer.status == "C"
            and addon.CalendarEvent.live(current, at)
            and current.start < finish(event)
            and finish(current) > event.start
        then
            return other, current
        end
    end
end

-- What the player says ----------------------------------------------------------------------

local function speaking(self)
    local core = self.core
    local at = core.platform:serverTime()
    return at and core:verified() and at or nil
end

-- A word is told again only with a later moment.
local function spoken(self, word, at)
    word.changed = math.max(at, word.changed + 1)
    word.roles = self:ownRoles()
    touch(self, "own")
end

-- A member says something of a few rosters at a time: those closed for long go first.
local function rowOf(self, word, id)
    if not word.rosters[id] then
        local ids = {}
        for other in pairs(word.rosters) do
            ids[#ids + 1] = other
        end
        table.sort(ids, function(a, b)
            local first, second = self:get(a) and 1 or 0, self:get(b) and 1 or 0
            return first < second or first == second and a < b
        end)
        if #ids >= Codec.mostRosters then
            word.rosters[ids[1]] = nil
        end
        word.rosters[id] = { left = 0, asked = 0 }
    end
    return word.rosters[id]
end

-- The record of the player, made the first time there is something to say. What was said
-- from another computer the officers repeat: this one says it again with the rest.
local function ownWord(self)
    local data, me = self:data(true), self.core.character
    local word = data.words[me]
    if not word then
        word = self:week(me)
        word.changed, word.week, word.roles, word.rosters = 0, 0, self:ownRoles(), {}
        data.words[me] = word
    end
    for id, roster in pairs(data.rosters) do
        local asked, left = moments(self, roster, me)
        if roster.state ~= "x" and math.max(asked, left) > 0 then
            local row = rowOf(self, word, id)
            row.asked, row.left = asked, left
        end
    end
    return word
end

-- Changes the week of the player; `change(word, today)` may refuse with false.
local function sayWeek(self, change)
    local at = speaking(self)
    if not at then
        return false
    end
    local word, today = ownWord(self), Week.today(at)
    Week.forget(word, today)
    if change(word, today) == false then
        return false
    end
    word.week = math.max(at, word.week + 1)
    spoken(self, word, at)
    return true
end

--- A click on a day of the next seven.
function Roster:toggle(day)
    return sayWeek(self, function(word, today)
        if day < today or day >= today + Week.days then
            return false
        end
        Week.toggle(word, day)
    end)
end

--- The evenings shown are right for these seven days.
function Roster:confirm()
    return sayWeek(self, Week.confirm)
end

--- They are right for every week.
function Roster:always()
    return sayWeek(self, Week.always)
end

function Roster:hours(from, till, day)
    return sayWeek(self, function(word)
        return Week.hours(word, from, till, day)
    end)
end

--- The player asks to come into a roster. It never lets anybody in.
function Roster:propose(id)
    local at, roster = speaking(self), self:get(id)
    if not at or not roster or roster.state ~= "o" then
        return false
    end
    local standing = self:standing(roster, self.core.character)
    if standing ~= "out" then
        return false
    end
    local word = ownWord(self)
    local row = rowOf(self, word, id)
    row.asked = math.max(at, row.left + 1)
    if Week.choosing(word) and word.usual > 0 then
        -- The first choice is at once the usual one and the one of this week.
        Week.confirm(word, Week.today(at))
        word.week = math.max(at, word.week + 1)
    end
    spoken(self, word, at)
    return true
end

--- The player leaves a roster, or takes back what it asked.
function Roster:leave(id)
    local at, roster = speaking(self), self:get(id)
    if not at or not roster or self:standing(roster, self.core.character) == "out" then
        return false
    end
    local word = ownWord(self)
    local row, decision = rowOf(self, word, id), roster.decisions[self.core.character]
    -- It wins over what was decided before it, whatever the clocks say.
    row.left = math.max(at, row.asked, decision and decision.at or 0)
    spoken(self, word, at)
    return true
end

-- What the officers decide ----------------------------------------------------------------------

--- Who creates the raids makes the rosters and lets in.
function Roster:decides(guid, preview)
    local calendar = self.core.calendar
    return calendar:canCreate("raid", guid or self.core.character, preview) and true or false
end

--- Lets members in or sets them aside: `rows` are { guid, role }.
function Roster:decide(id, rows, inside)
    local at, roster = speaking(self), self:get(id)
    if not at or not roster or not self:decides() then
        return false
    end
    local done = false
    for _, row in ipairs(rows) do
        if self.core.roster.members[row.guid] then
            local _, left = moments(self, roster, row.guid)
            local previous = roster.decisions[row.guid]
            roster.decisions[row.guid] = {
                at = math.max(at, left + 1, previous and previous.at + 1 or 1),
                inside = inside and true or false,
                role = inside and row.role or nil,
            }
            done = true
        end
    end
    if done then
        touch(self, id)
    end
    return done
end

local function valid(draft)
    local total = 0
    for _, role in ipairs(Roster.order) do
        if not addon.isInteger(draft.seats[role], 0, Codec.mostSeats) then
            return false
        end
        total = total + draft.seats[role]
    end
    return Codec.validName(draft.name)
        and total >= 1
        and total <= Codec.mostSeats
        and #draft.leads <= Codec.mostLeads
end

-- Each raid of the calendar that belongs to the only roster of its content says so
-- before there is a second one.
local function keepLinks(self, content, at)
    for _, date in ipairs(self:dates(at)) do
        if date.roster and date.roster.content == content and not stored(self, "links")[date.key] then
            self:link(date.key, date.roster.id)
        end
    end
end

--- A new roster. `draft` is { content, name, seats, leads }; `source` is "former" for
--- who was in the roster of the version before, the id of a roster, or nil. Who was
--- there comes in at once. Returns its id.
function Roster:create(draft, source)
    local at = speaking(self)
    if not at or not self:decides() or not Codec.kinds[draft.content] or not valid(draft) then
        return nil
    end
    local id = Codec.id(at, self.core.character)
    if stored(self, "rosters")[id] or #self:list() >= Roster.most then
        return nil
    end
    local decisions = {}
    if source == "former" then
        for guid, role in pairs(self:formerMembers()) do
            decisions[guid] = { at = at, inside = true, role = role or nil }
        end
    elseif source and self:get(source) then
        for _, row in ipairs((self:rows(self:get(source)))) do
            local role = row.roles:sub(1, 1)
            decisions[row.guid] = { at = at, inside = true, role = role ~= "" and role or nil }
        end
    end
    keepLinks(self, draft.content, at)
    self:data(true).rosters[id] = {
        id = id,
        changed = at,
        content = draft.content,
        name = addon.trim(draft.name),
        seats = draft.seats,
        leads = draft.leads,
        state = "o",
        decisions = decisions,
        asks = {},
        gone = {},
    }
    touch(self, id)
    return id
end

--- Changes { name, seats, leads, state } of a roster; "x" closes it for good.
function Roster:change(id, draft)
    local at, roster = speaking(self), self:get(id)
    if not at or not roster or not self:decides() then
        return false
    end
    local wanted = {}
    for _, key in ipairs({ "name", "seats", "leads", "state" }) do
        wanted[key] = draft[key] or roster[key]
    end
    if not valid(wanted) or not Codec.states[wanted.state] then
        return false
    end
    for key, value in pairs(wanted) do
        roster[key] = value
    end
    roster.name, roster.changed = addon.trim(roster.name), math.max(at, roster.changed + 1)
    touch(self, id)
    return true
end

--- An event of the calendar belongs to a roster.
function Roster:link(key, id)
    local at = speaking(self)
    if not at or not self:decides() or not self:get(id) then
        return false
    end
    local links = self:data(true).links
    links[key] = { id = id, at = math.max(at, links[key] and links[key].at + 1 or 1) }
    touch(self, "links")
    return true
end

-- The guild --------------------------------------------------------------------------------------

-- A roster as this client knows it, without what no longer holds. Who left is named for a
-- while: an officer who was away then still has it among those let in.
local function told(self, roster)
    local words, row = stored(self, "words"), {}
    local since = math.max(0, (self.core.platform:serverTime() or 0) - Roster.recalled * 86400)
    for key, value in pairs(roster) do
        row[key] = value
    end
    row.kind, row.decisions, row.asks, row.gone = roster.content, {}, {}, {}
    for guid in pairs(concerned(self, roster)) do
        local standing, decision = self:standing(roster, guid), roster.decisions[guid]
        local asked, left, role = moments(self, roster, guid)
        if standing == "in" or decision and not decision.inside then
            row.decisions[guid] = decision
        end
        if standing == "asked" or standing == "later" then
            local first = words[guid] and words[guid].roles:sub(1, 1) or ""
            row.asks[guid] = { at = asked, role = first ~= "" and first or role }
        end
        if standing ~= "in" and left > since then
            row.gone[guid] = left
        end
    end
    return row
end

local function upcomingLinks(self)
    local rows, at = {}, self.core.platform:serverTime() or 0
    for key, link in pairs(stored(self, "links")) do
        local record = self.core.calendar:get(key)
        if record and addon.CalendarEvent.live(record.current, at) then
            rows[#rows + 1] = { key = key, id = link.id, at = link.at, start = record.current.start }
        end
    end
    table.sort(rows, function(a, b)
        return a.start < b.start or a.start == b.start and a.key < b.key
    end)
    return rows
end

--- What the guild hears from this character, by what it is about: its own word and, from
--- who may create the raids, every roster and the raids that belong to one. They all
--- repeat them: with one voice alone who comes later could miss a part.
function Roster:bodies()
    local bodies, own = {}, stored(self, "words")[self.core.character]
    bodies.own = own and Codec.word(own) or nil
    if self:decides() then
        for id, roster in pairs(stored(self, "rosters")) do
            bodies[id] = Codec.roster(told(self, roster))
        end
        local links = upcomingLinks(self)
        bodies.links = links[1] and Codec.links(links) or nil
    end
    return bodies
end

local function share(self, recipient, due)
    for what, body in pairs(self:bodies()) do
        if not due or due[what] then
            self.transport:enqueue(Wire.frames(body, Codec.maxParts), recipient, what)
        end
    end
end

-- Of two decisions the later; at the same moment the same one on every client,
-- whoever tells it.
local function choice(row)
    return (row.inside and "+" or "-") .. (row.role or "")
end

local function later(row, previous)
    return not previous or row.at > previous.at or row.at == previous.at and choice(row) > choice(previous)
end

-- The members by the last eight digits of the GUID. Two with the same ones cannot be
-- told apart: neither is there.
local function byShort(members)
    local found = {}
    for guid in pairs(members) do
        local short = Codec.short(guid)
        found[short] = found[short] == nil and guid or false
    end
    return found
end

-- The member who sent a word of the version before is read until it updates.
local function acceptFormer(self, row, actor)
    local data = self:data(true)
    if row.kind == "S" then
        local previous = data.members[actor]
        if previous and previous.changed >= row.changed then
            return false
        end
        data.members[actor] =
            { at = row.at, changed = row.changed, evenings = row.evenings, roles = row.roles }
        return true
    end
    local changed = false
    for _, decision in ipairs(self:decides(actor) and row.rows or {}) do
        if self.core.roster.members[decision.target] and later(decision, data.decisions[decision.target]) then
            data.decisions[decision.target] =
                { at = decision.at, inside = decision.inside, role = decision.role }
            changed = true
        end
    end
    return changed
end

local function acceptWord(self, row, actor)
    local words = self:data(true).words
    local previous = words[actor]
    if previous and previous.changed >= row.changed then
        return false
    end
    -- From another computer of that player it may come without what was asked or left from
    -- the first one: of each roster the last moments hold, whichever of the two said them.
    for id, own in pairs(previous and previous.rosters or {}) do
        if row.rosters[id] or self:get(id) then
            local same = rowOf(self, row, id)
            same.left, same.asked = math.max(same.left, own.left), math.max(same.asked, own.asked)
        end
    end
    -- When the week was last said stays on the computer of who said it: the same moment
    -- on two characters would tell that they are of one person.
    row.kind, row.week = nil, 0
    words[actor] = row
    return true
end

local function acceptLinks(self, row)
    local links, changed = self:data(true).links, false
    for _, link in ipairs(row.rows) do
        if laterLink(link, links[link.key]) then
            links[link.key] = { id = link.id, at = link.at }
            changed = true
        end
    end
    return changed
end

-- Which of the characters of this account are in a roster.
local function ownInside(self, roster)
    local found = {}
    for guid in pairs(self.core.guild.members or {}) do
        found[guid] = roster ~= nil and self:standing(roster, guid) == "in"
    end
    local me = self.core.character
    found[me] = roster ~= nil and self:standing(roster, me) == "in"
    return found
end

-- A roster that is new for the whole guild, or the player has just been let in.
local function announce(self, roster, actor, before, fresh)
    local core, after = self.core, ownInside(self, roster)
    local at, me = core.platform:serverTime(), core.character
    if roster.state == "x" then
        return
    end
    core:notifyCharacters(actor, function(guid)
        return after[guid] and not before[guid] or false
    end, "noticeRosterIn", roster.name, roster.id, "goals", roster.id, at)
    local born = Codec.born(roster.id)
    if fresh and roster.state == "o" and not after[me] and at - born < news * 86400 then
        core:notify("noticeRosterNew", false, roster.name, roster.id, "goals", roster.id, born)
    end
end

local function acceptRoster(self, row, actor)
    local data, names = self:data(true), byShort(self.core.roster.members)
    local roster = data.rosters[row.id]
    local fresh, changed = roster == nil, false
    local before = ownInside(self, roster)
    local leads = {}
    for _, short in ipairs(row.leads) do
        leads[#leads + 1] = names[short] or nil
    end
    row.leads = leads
    if fresh then
        if row.state ~= "x" and #self:list() >= 2 * Roster.most then
            return false
        end
        roster = { id = row.id, changed = 0, decisions = {}, asks = {}, gone = {} }
        data.rosters[row.id] = roster
    end
    local function definition(of)
        return Codec.definition({
            kind = of.content,
            seats = of.seats,
            state = of.state,
            leads = of.leads,
            name = of.name,
        })
    end
    if
        row.changed > roster.changed
        or row.changed == roster.changed and definition(row) > definition(roster)
    then
        for _, key in ipairs({ "changed", "content", "seats", "state", "leads", "name" }) do
            roster[key] = row[key]
        end
        changed = true
    end
    for short, decision in pairs(row.decisions) do
        local guid = names[short]
        if guid and later(decision, roster.decisions[guid]) then
            roster.decisions[guid] = decision
            changed = true
        end
    end
    for short, ask in pairs(row.asks) do
        local guid = names[short]
        if guid and ask.at > (roster.asks[guid] and roster.asks[guid].at or 0) then
            roster.asks[guid] = ask
            changed = true
        end
    end
    for short, left in pairs(row.gone) do
        local guid = names[short]
        if guid and left > (roster.gone[guid] or 0) then
            roster.gone[guid] = left
            changed = true
        end
    end
    if changed then
        announce(self, roster, actor, before, fresh)
    end
    return changed
end

function Roster:acceptSnapshot(row, actor)
    local core = self.core
    if not core:verified() or not core.roster.members[actor] or actor == core.character then
        return false
    end
    local changed
    if row.kind == "S" or row.kind == "O" then
        changed = acceptFormer(self, row, actor)
    elseif row.kind == "W" then
        changed = acceptWord(self, row, actor)
    elseif not self:decides(actor) then
        return false
    elseif row.kind == "L" then
        changed = acceptLinks(self, row)
    else
        changed = acceptRoster(self, row, actor)
    end
    if changed then
        self.revision = self.revision + 1
    end
    return changed
end

function Roster:recover(recipient, now)
    if now < (self.nextReply or 0) then
        return false
    end
    self.nextReply = now + 5
    share(self, recipient)
end

-- What is saved can be damaged: it is good when it could travel.
local function sound(pack, row, now)
    local fine, body = pcall(pack, row)
    return fine and Codec.unpack(body, now) ~= nil
end

-- Members gone, damaged rows, rosters closed for long and events that are no more.
function Roster:prune()
    local data, members = self:data(), self.core.roster and self.core.roster.members
    local at = self.core.platform:serverTime()
    if not data or not members or not at then
        return
    end
    for guid, row in pairs(data.members) do
        local fine = type(row) == "table"
            and type(row.at) == "number"
            and type(row.changed) == "number"
            and addon.isInteger(row.evenings, 0, 7)
            and Codec.validRoles(row.roles)
        if not fine or not members[guid] then
            data.members[guid] = nil
        end
    end
    for guid, row in pairs(data.decisions) do
        if type(row) ~= "table" or type(row.at) ~= "number" or not members[guid] then
            data.decisions[guid] = nil
        end
    end
    for guid, word in pairs(data.words) do
        if type(word) == "table" and type(word.days) == "table" then
            pcall(Week.forget, word, Week.today(at))
        end
        if not members[guid] or not sound(Codec.word, word, at) then
            data.words[guid] = nil
        end
    end
    for id, roster in pairs(data.rosters) do
        local fine = sound(function(row)
            for _, part in ipairs({ "decisions", "asks", "gone" }) do
                for guid, entry in pairs(row[part]) do
                    local moment = type(entry) == "table" and entry.at or entry
                    if not members[guid] or type(moment) ~= "number" then
                        row[part][guid] = nil
                    end
                end
            end
            for index = #row.leads, 1, -1 do
                if not members[row.leads[index]] then
                    table.remove(row.leads, index)
                end
            end
            return Codec.roster(told(self, row))
        end, roster, at)
        if
            not fine
            or roster.id ~= id
            or roster.state == "x" and at - roster.changed > Roster.remembered * 86400
        then
            data.rosters[id] = nil
        end
    end
    for key, link in pairs(data.links) do
        local fine = type(link) == "table" and type(link.at) == "number" and Codec.born(link.id)
        if not fine or at - link.at > 7 * 86400 and not self.core.calendar:get(key) then
            data.links[key] = nil
        end
    end
end

-- The evenings belong to who plays: the last ones said with another character of this
-- account hold for this one too. And a role that changed is told.
function Roster:checkOwn(at)
    local words, me = stored(self, "words"), self.core.character
    if not words[me] and stored(self, "members")[me] then
        -- What was said with the version before, in the words of this one.
        local word = ownWord(self)
        word.week = stored(self, "members")[me].at
        spoken(self, word, at)
    end
    local latest = words[me]
    for guid in pairs(self.core.guild.members or {}) do
        local word = words[guid]
        if word and word.week > (latest and latest.week or 0) then
            latest = word
        end
    end
    local own = words[me]
    if latest and latest ~= own then
        own = ownWord(self)
        for _, key in ipairs({ "week", "usual", "from", "till", "sure" }) do
            own[key] = latest[key]
        end
        own.days = {}
        for day, row in pairs(latest.days) do
            own.days[day] = { free = row.free, from = row.from, till = row.till }
        end
        spoken(self, own, at)
    elseif own then
        local roles = self:ownRoles()
        if roles ~= "" and roles ~= own.roles then
            spoken(self, ownWord(self), at)
        end
    end
end

function Roster:tick(now, allowed)
    local core = self.core
    if not self.transport then
        return false
    end
    local at = core.platform:serverTime()
    if not self.probed then
        self.probeAt = self.probeAt or now + 25 + core.platform.jitter() * 20
        if at and now >= self.probeAt and core:transportReady() and self.transport:enqueue({ "H" }) then
            self.probed, self.probeAt = true, nil
            self:prune()
            self:checkOwn(at)
            -- Who was away at the last change has no other way to know it.
            share(self)
        end
    elseif at and now >= (self.checkAt or 0) then
        self.checkAt = now + 30
        self:checkOwn(at)
    end
    if self.probed and self.shareAt and now >= self.shareAt and core:transportReady() then
        local due = self.due
        self.shareAt, self.due = nil, {}
        share(self, nil, due)
    end
    return self.transport:tick(now, allowed)
end
