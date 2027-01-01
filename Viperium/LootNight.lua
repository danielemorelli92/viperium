local _, addon = ...
-- The loot of an evening: what each boss gave, who it goes to and the record of
-- who had it. The client of who gives the loot decides and writes; the others
-- keep a copy, so that another member can go on from there. LootNightRolls has
-- the rolls, LootNightHands the hand-over.
local Night = { prefix = addon.LootWire.prefix }
Night.__index = Night
addon.LootNight = Night

local Wire, Group, Fit = addon.LootWire, addon.LootGroup, addon.LootFit
local Reserves, Event = addon.RaidReserves, addon.CalendarEvent

Night.rest = 6 * 3600 -- seconds without loot after which another evening begins
Night.tradeTime = 7200 -- in which a piece picked up can still be traded
Night.maxPieces = 400
Night.glance = 2 -- seconds between two looks at the group while nobody rolls
local freshKill = 900 -- seconds in which a body is of the last boss beaten
local freshRaid = 5 -- seconds a reading of the reserves serves

function Night.new(core)
    return setmetatable({ core = core, platform = core.platform, heard = {}, queue = {} }, Night)
end

function Night:reset()
    self.heard, self.queue, self.members, self.roll = {}, {}, nil, nil
    self.registered, self.reading, self.present, self.beaten = nil, nil, nil, nil
    self.masterGuid, self.method, self.body, self.hands, self.chatList = nil, nil, nil, nil, nil
    self.serial, self.outcome, self.asked, self.popup = nil, nil, nil, nil
    self.mine, self.tie, self.wait, self.interrupted, self.refused = nil, nil, nil, nil, nil
    self.askedAt, self.toldAt, self.tellAt, self.tellsRoll, self.lines = nil, nil, nil, nil, nil
    self.lookedAt, self.told, self.saw = nil, nil, nil
end

function Night:start()
    self.registered = self.platform:register(Night.prefix) or nil
end

-- The evening ----------------------------------------------------------------------

--- What the evening gave: { id, at, bosses = { [n] }, pieces = { [n] } }, nil
--- before the first boss.
function Night:data()
    return self.core.guild and self.core.guild.lootNight
end

function Night:changed()
    self.revision = (self.revision or 0) + 1
    if self.notify then
        self.notify()
    end
end

-- Another evening takes the place of this one.
local function begin(self, id, at)
    self:archive()
    self:forgetRolls()
    local night = { id = id, at = at, bosses = {}, pieces = {} }
    self.core.guild.lootNight = night
    return night
end

local function open(self, at)
    local night = self:data()
    return night and at - night.at <= Night.rest and night or begin(self, at, at)
end

--- The pieces, in the order they came: all, or of one boss; of `night`, one of
--- the evenings, or of this one.
function Night:pieces(boss, night)
    night = night or self:data()
    local list = {}
    for _, piece in pairs(night and night.pieces or {}) do
        if not boss or piece.boss == boss then
            list[#list + 1] = piece
        end
    end
    table.sort(list, function(a, b)
        return a.id < b.id
    end)
    return list
end

--- The boss whose loot is shown: the last that is not of common enemies, or the
--- last of all with `any`.
function Night:lastBoss(any)
    local night, last = self:data(), nil
    for _, boss in pairs(night and night.bosses or {}) do
        if (any or not boss.quiet) and (not last or boss.id > last.id) then
            last = boss
        end
    end
    return last
end

-- The group --------------------------------------------------------------------------

--- Who is in the group now, read again at every beat.
function Night:group()
    if not self.members then
        self.members = Group.members(self.platform)
    end
    return self.members
end

--- Whether the player gives the loot.
function Night:gives()
    return self.masterGuid ~= nil and self.masterGuid == self.core.character
end

--- The name of somebody, also of who has left the group, or the guild after an
--- evening gone by (`night`).
function Night:nameOf(guid, night)
    local member = self:group().byGuid[guid]
    local known = self.core.roster and self.core.roster.members[guid]
    night = night or self:data()
    local kept = night and night.names and night.names[guid]
    return member and member.name or known and known.target or kept and kept.name or addon.L.none,
        member and member.classID or known and known.classID or kept and kept.classID
end

-- Who is not of the guild is remembered with the piece.
local function keepName(self, guid)
    local member = self:group().byGuid[guid]
    if member and not self.core.roster.members[guid] then
        local night = self:data()
        night.names = night.names or {}
        night.names[guid] = { name = member.name, classID = member.classID }
    end
end

--- How many of who is connected have not shown the addon of this version.
function Night:without()
    local count = 0
    for _, member in ipairs(self:group()) do
        if member.online and member.guid ~= self.core.character and not self.heard[member.guid] then
            count = count + 1
        end
    end
    return count
end

-- What is spoken for --------------------------------------------------------------------

-- A raid often lasts longer than its event of the calendar, an hour unless who
-- made it wrote more: the reserves count for the whole evening.
local function going(event, at)
    return not event.cancelled and at < math.max(Event.finish(event), event.start + Night.rest)
end

--- The raid of the calendar the group is doing: { key, record, board }. Among
--- those going on in this place, the one with most of the group.
function Night:raid()
    local core, at = self.core, self.platform:serverTime()
    if self.reading and at and at >= self.reading.at and at - self.reading.at < freshRaid then
        return self.reading.raid
    end
    if not at or not core:ready() then
        return nil
    end
    local here = addon.DungeonLootModel.current(self.platform)
    local best
    for key, record in pairs(core.calendar:data() or {}) do
        local event, rules = record.current, nil
        if event.kind == "raid" and going(event, at) and event.start - at < 7200 and record.loot then
            rules = Reserves.rules(record, at)
        end
        if rules and rules.raid and (not here or rules.raid == here) then
            local count = 0
            for _, member in ipairs(self:group()) do
                local answer = record.responses[member.guid]
                count = count + (answer and (answer.status == "C" or answer.status == "R") and 1 or 0)
            end
            if
                count > 0
                and (not best or count > best.count or count == best.count and event.start < best.start)
            then
                best = { key = key, record = record, count = count, start = event.start }
            end
        end
    end
    if best then
        best.board = Reserves.read(core, best.record, at)
    end
    self.reading = { at = at, raid = best }
    return best
end

-- Who was there when the boss fell, nil when nobody saw it.
local function there(boss)
    return boss and boss.present
end

--- Who may have a piece now: { kind, holders, reason }. A member who already had
--- the same piece tonight through a reserve has used it. A piece the guild keeps
--- goes to who is written for it, when they are here.
function Night:claims(piece)
    local raid = not piece.opened and self:raid()
    local boss = self:data().bosses[piece.boss]
    if not raid then
        return "F", {}
    end
    local reason = raid.board.hard[piece.item]
    local used, holders = {}, {}
    for _, other in pairs(self:data().pieces) do
        local how = other.how
        if other.item == piece.item and (how == "S" or how == "O" or how == "H") and other.target then
            used[other.target] = true
        end
    end
    local members, present = self:group(), there(boss)
    for _, entry in ipairs(reason and { raid.board.heirs[piece.item] } or raid.board.byItem[piece.item] or {}) do
        local guid = entry.guid
        local member = members.byGuid[guid] or entry.outside and Group.byName(members, entry.key)
        if member and not used[member.guid] and (not present or present[member.guid]) then
            holders[#holders + 1] = member.guid
        end
    end
    return reason and "H" or #holders > 0 and "S" or "F", holders, reason
end

--- Who reserved a piece, or has it by hard reserve, and is not in the group, by
--- name.
function Night:absent(piece)
    local raid = self:raid()
    local members, list = self:group(), {}
    local board = raid and raid.board
    for _, entry in ipairs(board and (board.byItem[piece.item] or { board.heirs[piece.item] }) or {}) do
        if not (members.byGuid[entry.guid] or entry.outside and Group.byName(members, entry.key)) then
            list[#list + 1] = entry.member.target
        end
    end
    return list
end

--- Who may roll for a free piece: who was there and can use it.
function Night:everybody(piece)
    local boss, people = self:data().bosses[piece.boss], {}
    local present = there(boss)
    for _, member in ipairs(self:group()) do
        if
            (not present or present[member.guid]) and Fit.usable(self.platform, piece.item, member.classID)
        then
            people[member.guid] = true
        end
    end
    return people
end

-- What leaves ------------------------------------------------------------------------------

--- Sends to the group; `urgent` before what waits.
function Night:send(kind, row, urgent)
    local message = type(row) == "string" and row or Wire.pack(kind, row)
    if #message > addon.Wire.maxBytes or not self.registered then
        return
    end
    local queue = self.queue
    if #queue < 300 then
        local place = #queue + 1
        if urgent then
            place = 1
            while queue[place] and queue[place].urgent do
                place = place + 1
            end
        end
        table.insert(queue, place, { message = message, urgent = urgent })
    end
    self:flush()
end

function Night:flush()
    local platform = self.platform
    local now = platform:time()
    if not now or self.pausedUntil and now < self.pausedUntil then
        return
    end
    while self.queue[1] do
        if not Group.together(platform) then
            self.queue = {}
            return
        end
        local sent = platform:send(
            self.core.release:encode(self.queue[1].message),
            Group.channel(platform),
            nil,
            Night.prefix
        )
        if sent == "throttled" then
            self.pausedUntil = now + 1
            return
        end
        table.remove(self.queue, 1)
    end
end

--- Writes a piece again and sends it.
function Night:write(piece)
    piece.revision, piece.by = (piece.revision or 0) + 1, nil
    piece.night = self:data().id
    self:changed()
    self:send("I", piece)
end

--- Reads again who may have the pieces still to give, and sends what changed.
function Night:review(boss)
    if not self:gives() then
        return
    end
    for _, piece in ipairs(self:pieces(boss)) do
        if piece.state == "N" then
            local kind, holders, reason = self:claims(piece)
            local before = table.concat(piece.holders or {}, ",")
            if
                piece.kind ~= kind
                or piece.reason ~= reason
                or before ~= table.concat(holders, ",")
                or not piece.revision
            then
                piece.kind, piece.holders, piece.reason, piece.held = kind, holders, reason, #holders
                self:write(piece)
            end
        end
    end
end

-- The body ------------------------------------------------------------------------------------

--- A boss beaten: who is in the group now may have its loot, also who lost the
--- connection in the fight.
function Night:won(name)
    self.members = nil
    local present, at = {}, self.platform:serverTime()
    for _, member in ipairs(self:group()) do
        present[member.guid] = true
    end
    self.beaten = at and next(present) and { name = name, at = at, present = present } or nil
end

-- Whose loot this is: a boss of the place that gives one of these pieces, else
-- the boss just beaten, else common enemies.
local function source(self, rows, at)
    local here = addon.DungeonLootModel.current(self.platform)
    local loot = here and addon.DungeonCatalogue.lootGroups(here)
    local beaten = self.beaten and at - self.beaten.at < freshKill and self.beaten or nil
    local best, most
    for _, group in ipairs(loot and loot.groups or {}) do
        local count = 0
        for _, row in ipairs(rows) do
            for _, id in ipairs(group.kind == "boss" and group.index and group.items or {}) do
                count = count + (id == row.item and 1 or 0)
            end
        end
        -- A few pieces belong to two bosses: the one just beaten comes first.
        local fresh = beaten and group.name == beaten.name
        if count > (most or 0) or count > 0 and count == most and fresh then
            best, most = group, count
        end
    end
    if best then
        return { name = best.name or beaten and beaten.name, raid = here, npc = best.id }, beaten
    end
    local shared = false
    for _, row in ipairs(rows) do
        shared = shared or loot ~= nil and loot.sources[row.item] ~= nil
    end
    if beaten and beaten.name and not shared then
        return { name = beaten.name, raid = here }, beaten
    end
    return { name = addon.L.lootNight.common, raid = here, quiet = true }
end

local list

--- The loot window is open: what is on the body, kept to give it from there. Who
--- gives the loot lists it, once however many times the body is opened; another
--- member tells them what it holds.
function Night:opened()
    local at = self.platform:serverTime()
    self:look()
    if not at or not self.masterGuid or not self.core:ready() then
        return
    end
    local raid = self:raid()
    local threshold, rows = Group.threshold(self.platform) or 2, {}
    for _, row in ipairs(Group.body(self.platform)) do
        local wanted = raid and (raid.board.byItem[row.item] or raid.board.hard[row.item])
        if wanted or (row.quality or 0) >= math.max(2, threshold) then
            rows[#rows + 1] = row
        end
    end
    if not self:gives() then
        local items = {}
        for index = 1, math.min(#rows, Wire.maxItems) do
            items[index] = rows[index].item
        end
        local seen = table.concat(items, ",")
        if #items > 0 and self.beaten and self.saw ~= seen then
            self.saw = seen
            self:send("L", { items = items }, true)
        end
        return
    end
    self.body = rows
    if #rows > 0 then
        list(self, rows, at)
    end
end

-- Lists what a body holds; `told` when another member opened it.
function list(self, rows, at, told)
    local from, beaten = source(self, rows, at)
    if told and (from.quiet or not beaten) then
        return
    end
    local night = open(self, at)
    local boss
    for _, known in pairs(night.bosses) do
        -- The same boss may fall again in the evening.
        local same = from.quiet and at - known.at < freshKill
            or not from.quiet and (not beaten or known.at >= beaten.at)
        if known.name == from.name and same then
            boss = (not boss or known.id > boss.id) and known or boss
        end
    end
    -- The same body shows no more of a piece than were listed.
    local listed, fresh = boss and self:pieces(boss.id) or {}, {}
    for _, row in ipairs(rows) do
        local found
        for index, piece in ipairs(listed) do
            if
                piece.item == row.item
                and (not piece.source or not row.source or piece.source == row.source)
            then
                found = index
                break
            end
        end
        if found then
            table.remove(listed, found)
        else
            fresh[#fresh + 1] = row
        end
    end
    if #fresh == 0 then
        -- The body opened again brings the list back.
        self.popup = not (boss.quiet or told) and { boss = boss.id, at = at } or self.popup
        self:changed()
        return
    end
    if not boss then
        local id = 1
        while night.bosses[id] do
            id = id + 1
        end
        boss = {
            id = id,
            name = from.name,
            raid = from.raid,
            quiet = from.quiet,
            npc = from.npc,
            at = at,
            present = beaten and beaten.present,
        }
        night.bosses[id] = boss
    end
    boss.at, night.at = at, at
    boss.night = night.id
    self:send("B", boss)
    local last = 0
    for id in pairs(night.pieces) do
        last = math.max(last, id)
    end
    for _, row in ipairs(fresh) do
        if last < Night.maxPieces then
            last = last + 1
            night.pieces[last] =
                { id = last, boss = boss.id, item = row.item, state = "N", at = at, source = row.source }
            self.links = self.links or {}
            self.links[row.item] = row.link
        end
    end
    self:review(boss.id)
    self:changed()
    if not boss.quiet then
        self.popup = { boss = boss.id, at = at }
        -- The others tell first whether they have the addon.
        self.chatList = { boss = boss.id, at = (self.platform:time() or 0) + 3 }
    end
end

function Night:closed()
    self.body = nil
end

-- What arrives ---------------------------------------------------------------------------------

local hear = {}

-- The evening told by who gives the loot, also when it is not the one here.
local function follow(self, id)
    local night, at = self:data(), self.platform:serverTime()
    if night and night.id == id then
        return night
    elseif not at or id > at + 120 or at - id > 86400 then
        return nil
    end
    return begin(self, id, at)
end

function hear.B(self, _, row)
    local night = follow(self, row.night)
    if not night then
        return
    end
    local known = night.bosses[row.id]
    night.at = math.max(night.at, math.min(row.at, self.platform:serverTime()))
    night.bosses[row.id] = {
        id = row.id,
        name = row.name,
        raid = row.raid,
        quiet = row.quiet,
        at = row.at,
        night = row.night,
        present = known and known.present or self.beaten and self.beaten.present or nil,
    }
    -- Also when more comes out of the same body, not when the copy is sent again.
    if not row.quiet and self.platform:serverTime() - row.at < 60 and (not known or known.at ~= row.at) then
        self.popup = { boss = row.id, at = row.at }
    end
    self:send("A", {})
    self:changed()
end

function hear.I(self, sender, row)
    local night = follow(self, row.night)
    local known = night and night.pieces[row.id]
    -- When another member takes over the loot, the evening is as they have it.
    if not night or known and known.by == sender and known.revision >= row.revision then
        return
    end
    row.by = sender
    night.pieces[row.id] = row
    if row.target then
        keepName(self, row.target)
    end
    self:changed()
end

local again = 20 -- seconds before the evening is sent once more

--- Somebody arrives in the middle, or has lost something: the roll going on is
--- told at once, the evening now or as soon as it may be sent again.
function hear.Q(self)
    local night, now, at = self:data(), self.platform:time(), self.platform:serverTime()
    if not night or not at or at - night.at > Night.rest or not self:gives() then
        return
    end
    self.tellsRoll = self.roll ~= nil and self.roll.phase ~= "done" or nil
    self.tellAt = self.tellAt or math.max(now, (self.toldAt or now - again) + again)
end

-- Sends all of the evening again.
local function tellNight(self, now)
    local night, at = self:data(), self.platform:serverTime()
    self.toldAt, self.tellAt = now, nil
    -- An evening gone by is not told: who was away for part of it would take from
    -- the others what they saw given.
    if not night or not at or at - night.at > Night.rest or not self:gives() then
        return
    end
    for _, boss in pairs(night.bosses) do
        boss.night = night.id
        self:send("B", boss)
    end
    for _, piece in ipairs(self:pieces()) do
        piece.night = night.id
        self:send("I", piece)
    end
end

--- Asks who gives the loot for what the evening gave and for the roll going on.
function Night:ask()
    local night, now = self:data(), self.platform:time()
    if now and not self:gives() and (not self.askedAt or now - self.askedAt >= 10) then
        self.askedAt = now
        self:send("Q", { night = night and night.id }, true)
    end
end

--- Another member opened a body before who gives the loot: only of the boss just
--- beaten, and only pieces that the raid drops.
function hear.L(self, _, row)
    local at, here = self.platform:serverTime(), addon.DungeonLootModel.current(self.platform)
    local loot, rows = here and addon.DungeonCatalogue.lootGroups(here), {}
    if not at or not loot or not self:gives() or not self.core:ready() then
        return
    end
    for _, item in ipairs(row.items) do
        if loot.sources[item] then
            rows[#rows + 1] = { item = item }
        end
    end
    if #rows > 0 then
        list(self, rows, at, true)
    end
end

function hear.A() end
Night.hear = hear

local anybody = { A = true, K = true, L = true, Q = true }

--- A message of the group: `sender` is a member of the guild in the group.
function Night:receive(message, _, sender, now)
    local kind, row = Wire.read(message)
    if not kind then
        return
    end
    local known = self:group().byGuid[sender] and (anybody[kind] or sender == self.masterGuid)
    if not known and self.lookedAt ~= now then
        -- Somebody may have joined, or who gives the loot may have changed, since
        -- the last look.
        self:look()
    end
    if not self:group().byGuid[sender] then
        return
    end
    self.heard[sender] = now
    if anybody[kind] or sender == self.masterGuid then
        hear[kind](self, sender, row, now)
    end
end

-- Time --------------------------------------------------------------------------------------------

--- Reads the group and who gives the loot.
function Night:look()
    self.lookedAt = self.platform:time()
    local known, members = self.members, Group.members(self.platform)
    if known and members.hidden > 0 then
        -- The client hides somebody for a moment, as in a fight.
        for _, member in ipairs(known) do
            if #members < 40 and not members.byGuid[member.guid] and not members.byKey[member.key] then
                members[#members + 1] = member
                members.byGuid[member.guid], members.byKey[member.key] = member, member
            end
        end
    end
    self.members = members
    local method, master = Group.looter(self.platform, self.members)
    local before = self.masterGuid
    self.method, self.masterGuid = method, master and master.guid or nil
    if before ~= self.masterGuid then
        self:changed()
        if before and self:gives() then
            self.tellAt = self.tellAt or self.lookedAt and self.lookedAt + Night.glance
        end
        -- Who arrives in the middle asks once for what the evening gave.
        if self.masterGuid and not self:gives() and self.asked ~= self.masterGuid then
            self.asked, self.askedAt = self.masterGuid, nil
            self:ask()
        end
    end
end

--- What is wrong with the loot of a raid with reserves: "off" without Master
--- Loot, "low" when the game would share a reserved piece by itself; whether the
--- player can put it right. Nil when all is well.
function Night:problem()
    local raid = Group.together(self.platform) and self.method and self:raid()
    if not raid or not (next(raid.board.byItem) or next(raid.board.hard)) then
        return nil
    end
    local me = self:group().byGuid[self.core.character]
    local lead = me ~= nil and me.lead
    if self.method ~= Group.master then
        return (lead or self.core.calendar:canAct(raid.record.current)) and "off" or nil, lead
    end
    local threshold = Group.threshold(self.platform)
    if threshold and threshold > 2 and raid.board.rules.raid == "onyxiasLair" then
        return (lead or self:gives()) and "low" or nil, false
    end
end

function Night:tick(now)
    if not self.registered or not Group.together(self.platform) then
        if self.masterGuid or self.roll then
            self.masterGuid, self.roll, self.method, self.heard, self.asked = nil, nil, nil, {}, nil
            self:changed()
        end
        self.members = nil
        return
    end
    -- A raid is forty members with seven questions each: at every beat only while
    -- somebody rolls.
    if self.roll or not self.lookedAt or now - self.lookedAt >= Night.glance then
        self:look()
    end
    self:flush()
    if self.tellAt and now >= self.tellAt then
        tellNight(self, now)
    end
    self:tickRoll(now)
    self:tickHands(now)
    if self.chatList and now >= self.chatList.at and not self.platform:silenced() then
        local boss = self.chatList.boss
        self.chatList = nil
        self:tellList(boss)
    end
end
