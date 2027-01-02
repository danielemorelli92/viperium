local _, addon = ...
-- What a raid evening of the guild was: the bosses tried, how many times and when each
-- one fell, and who was there. Whoever was there writes it from the fights the client
-- announces, next to the event of the calendar it belongs to; without an event there is
-- no report. Once out of the instance one of them tells the guild, and two stories of
-- the same evening become one: the most tries, the earliest fall, everybody seen.
-- Of who is not of the guild only how many they were. Never any damage or healing.
-- The fights are read online, not yet seen in Forever.
local Wire = addon.RecordWire
local Codec = { prefix = "VIPERIUMRN1", maxParts = 8 }
local Report = {
    -- Evenings kept, tries of a boss and members of an evening.
    kept = 12,
    tries = 50,
    present = 40,
    -- An evening belongs to an event from an hour before it to six hours after, and the
    -- fights of one go on for some hours more.
    early = 3600,
    late = 6 * 3600,
    longest = 10 * 3600,
    -- Evenings older than this are not told: their events are gone.
    told = addon.CalendarEvent.retention,
}
Report.__index = Report
addon.RaidReport = Report
Report.prefix, Report.codec = Codec.prefix, Codec

local maxBosses = 20
-- Seconds in which two signs of the same fight arrive, in which a fight is the one
-- going on before a /reload, and for which a reading of the group is good.
local echo, fight, fresh = 30, 900, 900

function Report.new(core)
    return setmetatable({ core = core, revision = 0 }, Report)
end

function Report:reset()
    self.transport, self.askAt = nil, nil
    self.telling, self.names, self.group = {}, {}, nil
    self.wants, self.wanted, self.wantAt = {}, {}, nil
    self.lookAt, self.weekAt, self.inside = nil, nil, nil
    self.revision = self.revision + 1
end

function Report:start()
    if not self.transport and self.core.platform:register(Codec.prefix) then
        self.transport = addon.RecordTransport.new(self.core, self, Codec)
    end
end

--- The evenings, by the key of their event.
function Report:data(create)
    local guild = self.core.guild
    if guild and type(guild.raidReports) ~= "table" and create then
        guild.raidReports = {}
    end
    return guild and type(guild.raidReports) == "table" and guild.raidReports or nil
end

function Report:of(key)
    local data = self:data()
    return data and data[key] or nil
end

-- The bosses ------------------------------------------------------------------------

--- The bosses of a raid, in the order of its guide: { id, name }.
function Report.bosses(raid)
    local list = {}
    local walk = addon.DungeonWalkData[raid] and addon.DungeonWalk.data(raid)
    for _, step in ipairs(walk and walk.steps or {}) do
        for _, boss in ipairs(step.bosses) do
            if type(boss[1]) == "number" and boss.name then
                list[#list + 1] = { id = boss[1], name = boss.name }
            end
        end
    end
    return list
end

-- The creature that stands for a boss, from what the client says of the fight: its
-- number or, when that is hidden, its name.
local function bossOf(raid, encounter, title)
    if not addon.DungeonWalkData[raid] then
        return nil
    end
    local _, boss = addon.DungeonWalk.encounter(raid, encounter, title)
    return boss and type(boss[1]) == "number" and boss[1] or nil
end

-- The evening in progress -------------------------------------------------------------

-- Who is in the group: { guids, outside, total }. In a fight the client may hide some of
-- them: what was seen just before holds.
local function readGroup(self, now)
    local Group, core = addon.LootGroup, self.core
    if not Group.together(core.platform) then
        self.group = nil
        return nil
    end
    local members = Group.members(core.platform)
    local found = { at = now, guids = {}, outside = 0, total = #members + members.hidden }
    for _, member in ipairs(members) do
        if core.roster.members[member.guid] then
            found.guids[#found.guids + 1] = member.guid
        else
            found.outside = found.outside + 1
        end
    end
    local before = self.group
    if members.hidden > 0 and before and now - before.at <= fresh then
        return before
    end
    self.group = members.hidden == 0 and found or self.group
    return found
end

-- How many of the group have answered to an event: of two for the same raid on the same
-- evening it is the one most of them come for.
local function answered(record, guids)
    local many = 0
    for _, guid in ipairs(guids) do
        local answer = record.responses[guid]
        many = many + (answer and answer.status ~= "N" and 1 or 0)
    end
    return many
end

-- Whether a fight of then is of this event.
local function within(event, at)
    return at >= event.start - Report.early and at <= event.start + Report.late
end

--- The event an evening in this raid belongs to, by its key.
function Report:eventOf(raid, at, guids)
    local key, many, away
    for other, record in pairs(self.core.calendar:data() or {}) do
        local event = record.current
        if not event.cancelled and within(event, at) and addon.Squads.raidOf(event) == raid then
            local come, gap = answered(record, guids), math.abs(at - event.start)
            if not key or come > many or come == many and (gap < away or gap == away and other < key) then
                key, many, away = other, come, gap
            end
        end
    end
    return key
end

-- The evening this fight is part of, written for the first time when it has to.
local function evening(self, raid, at, guids)
    local data = self:data(true)
    -- The one going on, also when its event is past by more than six hours.
    for key, report in pairs(data) do
        if
            report.raid == raid
            and report.present[self.core.character]
            and at >= report.from
            and at - report.to <= Report.early
            and at - report.from <= Report.longest
        then
            return key, report
        end
    end
    local key = self:eventOf(raid, at, guids)
    if key and not data[key] then
        data[key] = { raid = raid, from = at, to = at, bosses = {}, present = {}, outside = 0 }
    end
    return key, key and data[key]
end

-- A sign of a fight: the boss, the evening and the group when they are of the guild.
local function meet(self, encounter, title)
    local core = self.core
    local now, at = core.platform:time(), core.platform:serverTime()
    local raid = now and at and core:verified() and addon.DungeonLootModel.current(core.platform)
    if not raid or not addon.Squads.raids[raid] then
        return nil
    end
    local group = readGroup(self, now)
    if not group or #group.guids * 2 < group.total then
        return nil
    end
    return raid, bossOf(raid, encounter, title), group, at
end

-- After a fight: who was there, and that the guild does not know it yet.
local function note(self, report, group, at)
    report.from, report.to = math.min(report.from, at), math.max(report.to, at)
    local many = 0
    for _ in pairs(report.present) do
        many = many + 1
    end
    for _, guid in ipairs(group.guids) do
        if not report.present[guid] and many < Report.present then
            report.present[guid], many = true, many + 1
        end
    end
    report.outside = math.min(Report.present, math.max(report.outside, group.outside))
    report.untold = true
    self.revision = self.revision + 1
end

--- ENCOUNTER_START: one more try.
function Report:pulled(encounter, title)
    local raid, boss, group, at = meet(self, encounter, title)
    if not boss then
        return
    end
    local key, report = evening(self, raid, at, group.guids)
    if not key then
        return
    end
    local row = report.bosses[boss] or { tries = 0 }
    report.bosses[boss] = row
    row.tries, row.pulled = math.min(Report.tries, row.tries + 1), at
    note(self, report, group, at)
end

-- The end of a fight with a boss, or the sign that it has fallen.
local function finish(self, raid, boss, group, at, won)
    local key, report = evening(self, raid, at, group.guids)
    if not key then
        return
    end
    local row = report.bosses[boss] or { tries = 0 }
    if row.killedAt or not won and row.ended and at - row.ended <= echo then
        return
    end
    report.bosses[boss] = row
    -- Its beginning was not heard.
    if won ~= "body" and (not row.pulled or at - row.pulled > fight) then
        row.tries = math.min(Report.tries, row.tries + 1)
    end
    row.pulled, row.ended, row.killedAt = nil, at, won and at or nil
    row.tries = math.max(1, row.tries)
    note(self, report, group, at)
end

--- ENCOUNTER_END and, for who falls, BOSS_KILL after it.
function Report:ended(encounter, title, won)
    local raid, boss, group, at = meet(self, encounter, title)
    if won then
        -- The server writes down the week in a moment.
        self.weekAt = (self.core.platform:time() or 0) + 8
        if raid then
            -- What was begun together is of the guild, with an event or without.
            addon.RaidWeek.mark(self.core, raid, at)
        end
    end
    if boss then
        finish(self, raid, boss, group, at, won)
    end
end

--- LOOT_OPENED: the body of a boss proves that it is dead, when the client has hidden
--- which fight it was.
function Report:looted(creatures)
    local raid, _, group, at = meet(self)
    for _, boss in ipairs(raid and Report.bosses(raid) or {}) do
        if creatures[boss.id] then
            finish(self, raid, boss.id, group, at, "body")
        end
    end
end

-- On the way ----------------------------------------------------------------------------

-- R|key|raid|from|length|outside|id:tries:fall,…|realm=member.member;…
-- The fall is in seconds from the first fight; "-" for a boss still standing.
-- K|name of each evening:its contents,…   what a client knows: who knows better tells it

local function sortedKeys(rows)
    local list = {}
    for key in pairs(rows) do
        list[#list + 1] = key
    end
    table.sort(list)
    return list
end

function Codec.encode(key, report)
    local bosses, realms, order = {}, {}, {}
    for _, id in ipairs(sortedKeys(report.bosses)) do
        local row = report.bosses[id]
        bosses[#bosses + 1] = ("%d:%d:%s"):format(
            id,
            row.tries,
            row.killedAt and ("%d"):format(row.killedAt - report.from) or "-"
        )
    end
    for _, guid in ipairs(sortedKeys(report.present)) do
        local realm, member = guid:match("^Player%-(%d+)%-(%x+)$")
        if not realms[realm] then
            realms[realm], order[#order + 1] = {}, realm
        end
        table.insert(realms[realm], member)
    end
    local present = {}
    for index, realm in ipairs(order) do
        present[index] = realm .. "=" .. table.concat(realms[realm], ".")
    end
    return table.concat({
        "R",
        key,
        report.raid,
        ("%d"):format(report.from),
        ("%d"):format(report.to - report.from),
        ("%d"):format(report.outside),
        table.concat(bosses, ","),
        table.concat(present, ";"),
    }, "|")
end

local function unpackBosses(text, from, length)
    local bosses, many = {}, 0
    for part in (text .. ","):gmatch("([^,]*),") do
        local id, tries, fall = part:match("^(%d+):(%d+):([%d%-]+)$")
        id, tries = Wire.number(id), Wire.number(tries)
        local after = fall ~= "-" and Wire.number(fall) or nil
        if
            not id
            or bosses[id]
            or many >= maxBosses
            or not addon.isInteger(tries, 1, Report.tries)
            or fall ~= "-" and not (after and after <= length)
        then
            return nil
        end
        bosses[id], many = { tries = tries, killedAt = after and from + after or nil }, many + 1
    end
    return bosses
end

local function unpackPresent(text)
    local present, many = {}, 0
    for group in (text .. ";"):gmatch("([^;]*);") do
        local realm, list = group:match("^(%d+)=([%x%.]+)$")
        for member in ((list or "") .. "."):gmatch("([^%.]*)%.") do
            local guid = ("Player-%s-%s"):format(realm or "", member)
            if not addon.isGUID(guid) or many >= Report.present then
                return nil
            end
            if not present[guid] then
                present[guid], many = true, many + 1
            end
        end
    end
    return present
end

function Codec.unpack(body, now)
    local key, raid, from, length, outside, bosses, present =
        body:match("^R|([^|]+)|(%a+)|(%d+)|(%d+)|(%d+)|([^|]+)|([^|]+)$")
    if not key then
        return nil
    end
    local owner, id = key:match("^(.+):([0-9a-f]+)$")
    from, length, outside = Wire.number(from), Wire.number(length), Wire.number(outside)
    if
        not addon.isGUID(owner)
        or not addon.isHex(id, 16)
        or not addon.Squads.raids[raid]
        or not from
        or not addon.isInteger(length, 0, Report.longest)
        or not addon.isInteger(outside, 0, Report.present)
        or from + length > now + 120
    then
        return nil
    end
    local rows, people = unpackBosses(bosses, from, length), unpackPresent(present)
    if not rows or not people then
        return nil
    end
    return {
        key = key,
        raid = raid,
        from = from,
        to = from + length,
        outside = outside,
        bosses = rows,
        present = people,
    }
end

-- The short name of an evening and the one of its contents.
local function signature(self, key, report)
    local known, body = self.names[key], Codec.encode(key, report)
    if not known or known.body ~= body then
        known = { body = body, name = addon.sha256(key):sub(1, 6), contents = addon.sha256(body):sub(1, 6) }
        self.names[key] = known
    end
    return known.name, known.contents
end

--- "K|<name><contents>[+],…": the evenings known, "+" where who speaks was there and can
--- tell it.
function Codec.list(rows)
    local parts = {}
    for _, row in ipairs(rows) do
        parts[#parts + 1] = row[1] .. row[2] .. (row.there and "+" or "")
    end
    return "K|" .. table.concat(parts, ",")
end

function Codec.decodeAction(message)
    local text = message:match("^K|([0-9a-f+,]*)$")
    if not text then
        return nil
    end
    local known, many = {}, 0
    for part in text:gmatch("[^,]+") do
        many = many + 1
        local name, contents, there = part:match("^(%x%x%x%x%x%x)(%x%x%x%x%x%x)(%+?)$")
        if not name or many > Report.kept then
            return nil
        end
        known[name] = { contents = contents, there = there ~= "" }
    end
    return "K", known
end

-- The guild -----------------------------------------------------------------------------

--- Two stories of the same evening in one, whatever the order they arrive in. Returns
--- whether `report` has changed.
function Report.merge(report, other)
    local before = Codec.encode("", report)
    report.from, report.to = math.min(report.from, other.from), math.max(report.to, other.to)
    report.outside = math.max(report.outside, other.outside)
    for id, row in pairs(other.bosses) do
        local own = report.bosses[id]
        if not own then
            own = { tries = 0 }
            report.bosses[id] = own
        end
        own.tries = math.max(own.tries, row.tries)
        own.killedAt = own.killedAt and row.killedAt and math.min(own.killedAt, row.killedAt)
            or own.killedAt
            or row.killedAt
    end
    -- Of more members than an evening has, the same ones on every client.
    for guid in pairs(other.present) do
        report.present[guid] = true
    end
    local people = sortedKeys(report.present)
    for index = Report.present + 1, #people do
        report.present[people[index]] = nil
    end
    local ids = sortedKeys(report.bosses)
    for index = maxBosses + 1, #ids do
        report.bosses[ids[index]] = nil
    end
    return Codec.encode("", report) ~= before
end

-- The last evenings whose events are still in the calendar, the newest first.
local function recent(self, at)
    local rows = {}
    for key, report in pairs(self:data() or {}) do
        if at - report.from < Report.told then
            rows[#rows + 1] = { key = key, report = report }
        end
    end
    table.sort(rows, function(a, b)
        return a.report.from > b.report.from or a.report.from == b.report.from and a.key < b.key
    end)
    return rows
end

-- This client will tell an evening, unless another one does it first: then what it
-- would say has already been heard.
local function tell(self, key, now, wait)
    local report = self:of(key)
    if report and report.present[self.core.character] and not self.telling[key] then
        self.telling[key] = now + 2 + self.core.platform.jitter() / 4 * (wait or 20)
    end
end

--- Somebody tells an evening. Only who was there, in the guild, for an event we know.
function Report:acceptSnapshot(row, actor)
    local core = self.core
    local record, now = core.calendar:get(row.key), core.platform:time()
    local event = record and record.current
    if
        not core:verified()
        or actor == core.character
        or not core.roster.members[actor]
        or not row.present[actor]
        or not event
        or not within(event, row.from)
        or addon.Squads.raidOf(event) ~= row.raid
    then
        return false
    end
    local data, key, said = self:data(true), row.key, Codec.encode("", row)
    local own, news = data[key], true
    if own then
        news = Report.merge(own, row)
    else
        row.key, own = nil, row
        data[key] = own
    end
    if next(self.wants) then
        self.wants[signature(self, key, own)] = nil
    end
    if Codec.encode("", own) == said then
        -- What was just said is all there is to say.
        self.telling[key], own.untold = nil, nil
    else
        tell(self, key, now)
    end
    if news then
        self.revision = self.revision + 1
        self:prune()
    end
    return news
end

-- Who logged in when nobody of a raid was in the game has asked in vain. When one of
-- them logs in, and says what it can tell, this client asks again: one of those who miss
-- it for all, and a few times at most for an evening that never arrives.
local function want(self, known, own, now)
    for name, contents in pairs(self.wants) do
        -- Who misses it too has just asked.
        if not known[name] or known[name].contents ~= contents then
            self.wants[name] = nil
        end
    end
    self.wantAt = next(self.wants) and self.wantAt
    -- The first question, still to come, asks for everything.
    for name, said in pairs(self.askAt == math.huge and known or {}) do
        local times = self.wanted[name] or 0
        if said.there and own[name] ~= said.contents and times < 3 then
            self.wants[name], self.wanted[name] = said.contents, times + 1
            self.wantAt = self.wantAt or now + 30 + self.core.platform.jitter() * 8
        end
    end
end

--- Somebody says which evenings it knows: those it lacks, or knows otherwise, are told.
function Report:acceptAction(lead, known, _, at, channel, now)
    if lead ~= "K" or channel ~= "GUILD" then
        return
    end
    local own = {}
    for _, row in ipairs(recent(self, at)) do
        local name, contents = signature(self, row.key, row.report)
        local said = known[name]
        own[name] = contents
        if not said or said.contents ~= contents then
            tell(self, row.key, now)
            -- Who was there tells its own story, and hears the rest in answer.
            own[name] = said and row.report.present[self.core.character] and said.contents or contents
        end
    end
    want(self, known, own, now)
end

--- Who heard nothing for a while asks for everything (Silence).
function Report:recover(_, now, at)
    for _, row in ipairs(recent(self, at)) do
        tell(self, row.key, now)
    end
end

--- Out of a raid, where nothing was heard: the question is asked again.
function Report:again(now)
    self.askAt = now
end

--- Asks the guild for the evenings this client does not know.
function Report:ask()
    local at = self.core.platform:serverTime()
    if not self.transport or not at then
        return false
    end
    local rows = {}
    for index, row in ipairs(recent(self, at)) do
        rows[index] = { signature(self, row.key, row.report) }
        rows[index].there = row.report.present[self.core.character]
    end
    if self.transport:enqueue({ Codec.list(rows) }, nil, false) then
        self.wants, self.wantAt = {}, nil
        return true
    end
    return false
end

-- The evenings beyond those kept, and damaged rows.
function Report:prune()
    local rows = {}
    for key, report in pairs(self:data() or {}) do
        if
            type(report) == "table"
            and addon.Squads.raids[report.raid]
            and type(report.from) == "number"
            and type(report.to) == "number"
            and type(report.outside) == "number"
            and type(report.bosses) == "table"
            and type(report.present) == "table"
        then
            rows[#rows + 1] = { key = key, from = report.from }
        else
            self:data()[key] = nil
        end
    end
    table.sort(rows, function(a, b)
        return a.from > b.from or a.from == b.from and a.key < b.key
    end)
    for index = Report.kept + 1, #rows do
        self:data()[rows[index].key] = nil
    end
end

-- In the raid who is there is read again and again, so that a fight that hides them
-- finds them known; out of it what happened is told.
local function look(self, now)
    local core, was = self.core, self.inside
    local raid = addon.DungeonLootModel.current(core.platform)
    self.inside = raid ~= nil and addon.Squads.raids[raid] == true
    if self.inside then
        if not core.platform:inCombat() then
            readGroup(self, now)
        end
        return
    end
    self.group = nil
    if was then
        -- What was to be told before going in waits again: its time has passed for
        -- everybody, and the whole raid would say it together.
        local waiting = self.telling
        self.telling = {}
        for key in pairs(waiting) do
            tell(self, key, now, 60)
        end
    end
    for key, report in pairs(self:data() or {}) do
        if report.untold then
            -- Everybody comes out together: a minute for the first one to speak.
            tell(self, key, now, 60)
        end
    end
end

-- One at a time, and never from inside the raid.
local function send(self, now)
    for key, when in pairs(self.inside == false and self.telling or {}) do
        local report = self:of(key)
        if not report or now >= when then
            self.telling[key] = nil
        end
        if report and now >= when then
            report.untold = nil
            self.transport:enqueue(Wire.frames(Codec.encode(key, report), Codec.maxParts), nil, key)
            return
        end
    end
end

function Report:tick(now, allowed)
    local core = self.core
    if not self.transport then
        return false
    end
    if now >= (self.lookAt or 0) then
        self.lookAt = now + 10
        look(self, now)
    end
    if self.weekAt and now >= self.weekAt then
        self.weekAt = nil
        addon.RaidWeek.ask(core)
    end
    if core:transportReady() then
        -- After the calendar, whose events the evenings belong to.
        if not self.askAt then
            self.askAt = now + 45 + core.platform.jitter() * 8
            self:prune()
        elseif self.askAt ~= math.huge and now >= self.askAt and self:ask() then
            self.askAt = math.huge
            addon.Silence.asks(core, Codec.prefix)
        elseif self.wantAt and now >= self.wantAt and (not next(self.wants) or self:ask()) then
            self.wantAt = nil
        end
        send(self, now)
    end
    return self.transport:tick(now, allowed)
end
