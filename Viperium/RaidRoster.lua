local _, addon = ...
-- The roster of the raids: the members who want to come and the evenings they are
-- usually free. Each one says it for oneself with a click; who creates the raids can
-- add and take away. It outlives every date: who comes to one raid is its event.
-- Of a member's own word and an officer's, the later one holds.
local Profile, Wire = addon.Profile, addon.RecordWire
local Codec = { prefix = "VIPERIUMRR1", maxParts = 8 }
local Roster = {}
Roster.__index = Roster
addon.RaidRoster = Roster
Roster.prefix, Roster.codec = Codec.prefix, Codec

-- The evenings, by the bit of each; `weekday` as CalendarDate.parts says it.
Roster.evenings = {
    { bit = 1, weekday = 5 },
    { bit = 2, weekday = 6 },
    { bit = 4, weekday = 7 },
}
local every = 7
Roster.order = { "T", "H", "D" }
-- From this level a member can raid; the others are on their way.
Roster.level = 60
-- Days without entering the game after which a member is not counted.
Roster.away = 14
-- Members an officer's record can name.
Roster.decided = 40

local letters = { TANK = "T", HEALER = "H", DAMAGER = "D" }

function Roster.new(core)
    return setmetatable({ core = core, revision = 0 }, Roster)
end

function Roster:reset()
    self.transport, self.probed, self.probeAt, self.shareAt = nil, nil, nil, nil
    self.checkAt, self.nextReply = nil, nil
    self.revision = self.revision + 1
end

function Roster:start()
    if not self.transport and self.core.platform:register(Codec.prefix) then
        self.transport = addon.RecordTransport.new(self.core, self, Codec)
    end
end

function Roster:data(create)
    local guild = self.core.guild
    if guild and type(guild.raidRoster) ~= "table" and create then
        guild.raidRoster = {}
    end
    local data = guild and type(guild.raidRoster) == "table" and guild.raidRoster or nil
    if data then
        data.members = type(data.members) == "table" and data.members or {}
        data.decisions = type(data.decisions) == "table" and data.decisions or {}
    end
    return data
end

-- The records --------------------------------------------------------------------

-- S|at|changed|evenings|roles   the sender's own word: `at` is the click, `changed`
--                               the last time anything in it changed; no evening
--                               means out of the roster
-- O|guid:at:+:role,…            what an officer decided, the latest first

local function validRoles(roles)
    if type(roles) ~= "string" or #roles > 3 or roles:find("[^THD]") then
        return false
    end
    for index = 2, #roles do
        if roles:sub(1, index - 1):find(roles:sub(index, index), 1, true) then
            return false
        end
    end
    return true
end

function Codec.own(row)
    return ("S|%d|%d|%d|%s"):format(row.at, row.changed, row.evenings, row.roles)
end

function Codec.decisions(rows)
    local parts = {}
    for _, row in ipairs(rows) do
        local sign = row.inside and "+" or "-"
        parts[#parts + 1] = table.concat({ row.target, row.at, sign, row.role or "" }, ":")
    end
    return "O|" .. table.concat(parts, ",")
end

function Codec.unpack(body, now)
    local function moment(text)
        local value = Wire.number(text)
        return value and value >= 1 and value <= now + 120 and value or nil
    end
    local at, changed, evenings, roles = body:match("^S|(%d+)|(%d+)|(%d)|(%a*)$")
    if at then
        at, changed, evenings = moment(at), moment(changed), tonumber(evenings)
        if at and changed and changed >= at and evenings <= every and validRoles(roles) then
            return { kind = "S", at = at, changed = changed, evenings = evenings, roles = roles }
        end
        return nil
    end
    local list = body:match("^O|(.+)$")
    if not list then
        return nil
    end
    local rows = {}
    for part in (list .. ","):gmatch("([^,]*),") do
        local target, when, sign, role = part:match("^([^:]+):(%d+):([+-]):([THD]?)$")
        when = moment(when)
        if not when or not addon.isGUID(target) or #rows >= Roster.decided then
            return nil
        end
        rows[#rows + 1] =
            { target = target, at = when, inside = sign == "+", role = role ~= "" and role or nil }
    end
    return { kind = "O", rows = rows }
end

-- What is known --------------------------------------------------------------------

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

--- Whether a member is in the roster, then the evenings (0 while not said) and
--- the roles ("" while not known).
function Roster:of(guid)
    local data = self:data()
    local own = data and data.members[guid]
    local decision = data and data.decisions[guid]
    local evenings, roles = own and own.evenings or 0, own and own.roles or ""
    local inside = evenings > 0
    if decision and (not own or decision.at >= own.at) then
        inside = decision.inside
        -- A decision the member answered later is not told any more: what it says
        -- of the role counts only while it holds.
        roles = roles ~= "" and roles or decision.role or ""
    end
    return inside, evenings, roles
end

--- The roster, the highest level first: { guid, member, evenings, roles, ready }.
--- `ready` has the level of the raids. Who has been away for long is left out.
function Roster:rows()
    local data, rows, members = self:data(), {}, self.core.roster.members
    local seen = {}
    local function add(guid)
        local member = members[guid]
        if seen[guid] or not member then
            return
        end
        seen[guid] = true
        local inside, evenings, roles = self:of(guid)
        if inside and (addon.GuildBoard.absence(member) or 0) < Roster.away then
            rows[#rows + 1] = {
                guid = guid,
                member = member,
                name = member.target or "",
                level = member.level or 0,
                evenings = evenings,
                roles = roles,
                ready = (member.level or 0) >= Roster.level,
            }
        end
    end
    for _, kind in ipairs({ "members", "decisions" }) do
        for guid in pairs(data and data[kind] or {}) do
            add(guid)
        end
    end
    table.sort(rows, function(a, b)
        if a.level ~= b.level then
            return a.level > b.level
        elseif a.name ~= b.name then
            return a.name < b.name
        end
        return a.guid < b.guid
    end)
    return rows
end

function Roster.free(row, evening)
    return math.floor(row.evenings / evening.bit) % 2 == 1
end

-- Gives every member one role: first who has only one, then the others where the
-- largest part of the seats is still free, so that the two Tanks come before the
-- sixth DPS.
local function seat(members, seats)
    local counts = { T = 0, H = 0, D = 0 }
    local function free(role)
        return seats[role] > 0 and math.max(0, seats[role] - counts[role]) / seats[role] or 0
    end
    for size = 1, 3 do
        for _, row in ipairs(members) do
            if #row.roles == size then
                local best = row.roles:sub(1, 1)
                for index = 2, size do
                    local role = row.roles:sub(index, index)
                    if free(role) > free(best) then
                        best = role
                    end
                end
                counts[best] = counts[best] + 1
            end
        end
    end
    return counts
end

--- Who can raid on each evening, for the seats of a raid ({ T, H, D }):
--- { evening, total, counts, lacks }, and the best one: where most seats are
--- taken, then where more people are. Nil for the best when nobody can.
function Roster.plan(rows, seats)
    local plan, best, most = {}, nil, 0
    for index, evening in ipairs(Roster.evenings) do
        local free = {}
        for _, row in ipairs(rows) do
            if row.ready and Roster.free(row, evening) then
                free[#free + 1] = row
            end
        end
        local counts, lacks, taken = seat(free, seats), {}, 0
        for _, role in ipairs(Roster.order) do
            lacks[role] = math.max(0, seats[role] - counts[role])
            taken = taken + math.min(seats[role], counts[role])
        end
        plan[index] = { evening = evening, total = #free, counts = counts, lacks = lacks }
        local worth = taken * 1000 + #free
        if worth > most then
            best, most = plan[index], worth
        end
    end
    return plan, best
end

-- What one says ------------------------------------------------------------------

local function send(self)
    self.shareAt = self.core.platform:time()
end

--- The evenings of the player, as a mask; 0 leaves the roster. False when it
--- cannot be said now.
function Roster:say(evenings)
    local core = self.core
    local at = core.platform:serverTime()
    if not at or not core:verified() or not addon.isInteger(evenings, 0, every) then
        return false
    end
    local data, me = self:data(true), core.character
    local own, decision = data.members[me], data.decisions[me]
    if evenings == 0 and not own and not decision then
        return false
    end
    -- A click wins over what was decided before it, whatever the clocks say.
    at = math.max(at, decision and decision.at + 1 or 1, own and own.changed + 1 or 1)
    data.members[me] = { at = at, changed = at, evenings = evenings, roles = self:ownRoles() }
    self.revision = self.revision + 1
    send(self)
    return true
end

--- Who creates the raids decides for the roster too.
function Roster:decides(guid, preview)
    local calendar = self.core.calendar
    return calendar:canCreate("raid", guid or self.core.character, preview) and true or false
end

--- Adds a member or takes one away.
function Roster:decide(guid, inside, role)
    local core = self.core
    local at = core.platform:serverTime()
    if not at or not core:verified() or not core.roster.members[guid] or not self:decides() then
        return false
    end
    local data = self:data(true)
    local own, previous = data.members[guid], data.decisions[guid]
    at = math.max(at, own and own.at + 1 or 1, previous and previous.at + 1 or 1)
    data.decisions[guid] = { at = at, by = core.character, inside = inside and true or false, role = role }
    self.revision = self.revision + 1
    send(self)
    return true
end

-- The guild ------------------------------------------------------------------------

-- What the guild hears from this character: its own word, what it decided and what
-- was decided by who creates raids no longer. Nobody hears that one any more: without
-- another voice who joins later would see another roster.
function Roster:bodies()
    local data, me = self:data(), self.core.character
    local own, rows = data and data.members[me], {}
    local decides = self:decides()
    for guid, row in pairs(decides and data and data.decisions or {}) do
        -- A later word of the member has closed the matter.
        local said = data.members[guid]
        local mine = row.by == me or not (row.by and self:decides(row.by))
        if mine and not (said and said.at > row.at) then
            rows[#rows + 1] = { target = guid, at = row.at, inside = row.inside, role = row.role }
        end
    end
    table.sort(rows, function(a, b)
        return a.at > b.at or a.at == b.at and a.target < b.target
    end)
    for index = #rows, Roster.decided + 1, -1 do
        rows[index] = nil
    end
    local decided = #rows > 0 and Codec.decisions(rows) or nil
    while decided and #decided > Codec.maxParts * Wire.partSize do
        rows[#rows] = nil
        decided = Codec.decisions(rows)
    end
    return own and Codec.own(own) or nil, decided
end

local function share(self, recipient)
    local own, decided = self:bodies()
    if own then
        self.transport:enqueue(Wire.frames(own, Codec.maxParts), recipient, "own")
    end
    if decided then
        self.transport:enqueue(Wire.frames(decided, Codec.maxParts), recipient, "decided")
    end
end

local function choice(row)
    return (row.inside and "+" or "-") .. (row.role or "")
end

-- Of two decisions the later; at the same moment the same one on every client,
-- whoever tells it.
local function later(row, previous)
    return not previous or row.at > previous.at or row.at == previous.at and choice(row) > choice(previous)
end

function Roster:acceptSnapshot(row, actor)
    local core = self.core
    if not core:verified() or not core.roster.members[actor] or actor == core.character then
        return false
    end
    local data, changed = self:data(true), false
    if row.kind == "S" then
        local previous = data.members[actor]
        if previous and previous.changed >= row.changed then
            return false
        end
        data.members[actor] =
            { at = row.at, changed = row.changed, evenings = row.evenings, roles = row.roles }
        changed = true
    elseif self:decides(actor) then
        for _, decision in ipairs(row.rows) do
            if core.roster.members[decision.target] and later(decision, data.decisions[decision.target]) then
                data.decisions[decision.target] =
                    { at = decision.at, by = actor, inside = decision.inside, role = decision.role }
                changed = true
            end
        end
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

-- Members gone and damaged rows.
function Roster:prune()
    local data, members = self:data(), self.core.roster and self.core.roster.members
    if not data or not members then
        return
    end
    for guid, row in pairs(data.members) do
        local sound = type(row) == "table"
            and type(row.at) == "number"
            and type(row.changed) == "number"
            and addon.isInteger(row.evenings, 0, every)
            and validRoles(row.roles)
        if not sound or not members[guid] then
            data.members[guid] = nil
        end
    end
    for guid, row in pairs(data.decisions) do
        if type(row) ~= "table" or type(row.at) ~= "number" or not members[guid] then
            data.decisions[guid] = nil
        end
    end
end

-- Another role is told by itself; the click stays the one it was.
function Roster:checkRoles(at)
    local data = self:data()
    local own = data and data.members[self.core.character]
    local roles = own and own.evenings > 0 and self:ownRoles()
    if roles and roles ~= "" and roles ~= own.roles then
        own.roles, own.changed = roles, math.max(at, own.changed + 1)
        self.revision = self.revision + 1
        send(self)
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
            -- Who was away at the last change has no other way to know it.
            send(self)
        end
    elseif at and now >= (self.checkAt or 0) then
        self.checkAt = now + 30
        self:checkRoles(at)
    end
    if self.probed and self.shareAt and now >= self.shareAt and core:transportReady() then
        self.shareAt = nil
        share(self)
    end
    return self.transport:tick(now, allowed)
end
