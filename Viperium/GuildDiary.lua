local _, addon = ...
local L = addon.L
local Runs, Squads = addon.GuildRuns, addon.Squads
-- What happens in the guild, found by comparing what this client saved with what it
-- reads now: who reaches the last level or the top of a profession, the first time a
-- raid is finished, who comes in and who goes away. Nothing of it travels: who was
-- out of the game finds it at the next login. What is read for the first time is
-- only where the comparison starts from.
--
-- guild.diary = {
--   at, since      the last complete list of the guild, and the first one,
--   members        { [guid] = { name, class, level, crafts = { [id] = rank },
--                  came = { from, to }, gone } }: `gone` is when it was missing once,
--   raids, raidsSince  when each raid was first finished, and from when it counts,
--   milestones     { { kind, guid, name, subject, at, done } },
--   came, left     { { guid, name, class, level, from, to, came } },
-- }
local Diary = {}
Diary.__index = Diary
addon.GuildDiary = Diary

local DAY = 86400
-- Days a milestone stays, and how many of them are shown.
Diary.days, Diary.shown = 7, 2
-- Days of who came and went, days after which a newcomer has stayed, and the
-- newcomers from which it says something.
Diary.kept, Diary.settled, Diary.enough = 180, 30, 3
-- Seconds between two lists, and before a missing member is one that left.
local pause, sure = 10, 60
-- Profiles read in one beat, and seconds between two rounds.
local slice, rest = 25, 30

function Diary.of(core)
    if not core.guildDiary or core.guildDiary.core ~= core then
        core.guildDiary = setmetatable({ core = core }, Diary)
    end
    return core.guildDiary
end

local function part(data, key)
    if type(data[key]) ~= "table" then
        data[key] = {}
    end
    return data[key]
end

--- The saved part; nil without `create` when there is none.
function Diary:data(create)
    local guild = self.core.guild
    if guild and create then
        return part(guild, "diary")
    end
    return guild and type(guild.diary) == "table" and guild.diary or nil
end

local function drop(rows, gone)
    for index = #rows, 1, -1 do
        if gone(rows[index]) then
            table.remove(rows, index)
        end
    end
end

local function celebrate(data, kind, guid, name, subject, at)
    local rows = part(data, "milestones")
    drop(rows, function(row)
        return row.kind == kind and row.guid == guid and row.subject == subject
    end)
    rows[#rows + 1] = { kind = kind, guid = guid, name = name, subject = subject, at = at }
end

-- Who comes and who goes --------------------------------------------------------

-- Whether the list holds the whole guild. Part of it would look like members who
-- left: then it waits for the next one.
local function complete(self, data, now)
    local core, roster = self.core, self.core.roster
    if not roster.complete then
        return false
    end
    local total = core.platform:read(core.platform.api.GetNumGuildMembers)
    if addon.isInteger(total, 1, 1000) and total > roster.size then
        core:askRoster(now, 30)
        return false
    end
    local known, missing = 0, 0
    for guid in pairs(data.members or {}) do
        known = known + 1
        missing = missing + (roster.members[guid] and 0 or 1)
    end
    return missing * 2 <= known
end

local function moved(rows, guid, member, from, to)
    local row = {
        guid = guid,
        name = member.name,
        class = member.class,
        level = member.level,
        from = math.min(from, to),
        to = to,
    }
    rows[#rows + 1] = row
    return row
end

--- Compares the list of the guild just read with the one saved.
function Diary:readRoster(at, now)
    local data = self:data(true)
    if not complete(self, data, now) then
        return false
    end
    local first = data.at == nil
    local members, last = part(data, "members"), data.at or at
    for guid, member in pairs(self.core.roster.members) do
        local held = members[guid]
        if not held then
            held = { name = member.target, class = member.classID, level = member.level }
            members[guid] = held
            if not first then
                local row = moved(part(data, "came"), guid, held, last, at)
                held.came = { row.from, row.to }
            end
        end
        if member.level == Squads.level and held.level and held.level < Squads.level then
            celebrate(data, "level", guid, member.target or held.name, nil, at)
        end
        held.name, held.class = member.target or held.name, member.classID or held.class
        held.level, held.gone = member.level or held.level, nil
    end
    for guid, held in pairs(members) do
        if not self.core.roster.members[guid] then
            if not held.gone then
                held.gone = { last, at }
            elseif at - held.gone[2] >= sure then
                moved(part(data, "left"), guid, held, held.gone[1], held.gone[2]).came = held.came
                members[guid] = nil
            end
        end
    end
    data.at, data.since = at, data.since or at
    for _, key in ipairs({ "came", "left" }) do
        drop(part(data, key), function(row)
            return row.to < at - Diary.kept * DAY
        end)
    end
    drop(part(data, "milestones"), function(row)
        return row.at < at - Diary.days * DAY
    end)
    return true
end

-- What the profiles say ---------------------------------------------------------

local function readCrafts(data, guid, profile, at)
    local held = part(data, "members")[guid]
    local values = held and type(profile.professions) == "table" and profile.professions.values
    for _, skill in ipairs(type(values) == "table" and values or {}) do
        local crafts, rank, top = part(held, "crafts"), skill.rank or 0, addon.GuildBoard.top
        if rank >= top and crafts[skill.id] and crafts[skill.id] < top and L.professionNames[skill.id] then
            celebrate(data, "craft", guid, held.name, skill.id, at)
        end
        crafts[skill.id] = rank
    end
end

-- The raids finished by at least two guildmates, the oldest time of each.
local function readRaids(found, profile, at)
    local runs = type(profile.combat) == "table" and profile.combat.runs
    for _, run in ipairs(type(runs) == "table" and runs or {}) do
        if Squads.raids[run.key] and run.mates > 1 and run.at <= at + 300 then
            found[run.key] = math.min(found[run.key] or run.at, run.at)
        end
    end
end

-- A raid finished before the count began was not the first: also when who was there
-- says it later.
local function firstRaids(data, found, at)
    local raids = part(data, "raids")
    data.raidsSince = data.raidsSince or at
    for key, time in pairs(found) do
        if not raids[key] or time < raids[key] then
            local new = not raids[key]
            raids[key] = time
            if time < data.raidsSince then
                drop(part(data, "milestones"), function(row)
                    return row.kind == "raid" and row.subject == key
                end)
            elseif new then
                celebrate(data, "raid", nil, nil, key, time)
            end
        end
    end
end

local function readProfiles(self, at, now)
    local round = self.round
    if not round or round.guild ~= self.core.guild then
        if not round and now < (self.nextRound or 0) then
            return
        end
        round = { guild = self.core.guild, place = 0, found = {}, guids = {} }
        for index, member in ipairs(self.core.roster.namedMembers) do
            round.guids[index] = member.guid
        end
        self.round = round
    end
    local data = self:data(true)
    for _ = 1, slice do
        round.place = round.place + 1
        local guid = round.guids[round.place]
        if not guid then
            firstRaids(data, round.found, at)
            self.round, self.nextRound = nil, now + rest
            return
        end
        local profile = self.core.profiles:memberProfile(guid)
        if profile then
            readCrafts(data, guid, profile, at)
            readRaids(round.found, profile, at)
        end
    end
end

function Diary:tick(now)
    local core = self.core
    if core.platform:inCombat() or not core:verified() or core.rosterStaleAt then
        return
    end
    local at = core.platform:serverTime()
    if not at then
        return
    end
    if self.read ~= core.lastRosterRead and now >= (self.nextRead or 0) then
        self.read, self.nextRead = core.lastRosterRead, now + pause
        self:readRoster(at, now)
    end
    readProfiles(self, at, now)
end

-- Milestones --------------------------------------------------------------------

-- Whether it is of a character of this player: nobody congratulates themselves.
local function own(self, row)
    if row.kind ~= "raid" then
        return self.core.guild.members[row.guid] == true
    end
    local profile = self.core.profiles:localProfile(self.core.character)
    local combat = profile and type(profile.combat) == "table" and profile.combat or {}
    for _, run in ipairs(type(combat.runs) == "table" and combat.runs or {}) do
        if run.key == row.subject and math.abs(run.at - row.at) < Runs.again then
            return true
        end
    end
    return false
end

local function subjectName(self, row)
    if row.kind == "raid" then
        return addon.DungeonCatalogue.name(self.core.platform, row.subject)
    end
    return row.kind == "craft" and L.professionNames[row.subject] or ""
end

-- `{nome}` and `{cosa}` in a sentence.
local function fill(text, name, subject)
    return (text:gsub("{(%a+)}", { nome = name or "", cosa = subject }))
end

local function place(row)
    return row.kind .. (row.guid or "") .. tostring(row.subject)
end

--- The newest milestones of the last days: { row, title, greets }, where `greets`
--- is whether the player can still congratulate.
function Diary:recent(at)
    local data, rows = self:data(), {}
    for _, row in ipairs(data and data.milestones or {}) do
        if
            row.at >= at - Diary.days * DAY
            and (row.kind == "raid" or row.name and self.core.roster.members[row.guid])
            and (row.kind ~= "raid" or Squads.raids[row.subject])
        then
            rows[#rows + 1] = row
        end
    end
    table.sort(rows, function(a, b)
        if a.at ~= b.at then
            return a.at > b.at
        end
        return place(a) < place(b)
    end)
    local shown = {}
    for index = 1, math.min(#rows, Diary.shown) do
        local row = rows[index]
        shown[index] = {
            row = row,
            title = fill(L.diary.titles[row.kind], row.name, subjectName(self, row)),
            greets = not row.done and not own(self, row),
        }
    end
    return shown
end

--- Congratulates in the chat of the guild, from a click: one line, once for each
--- milestone, one of several so that two members seldom write the same.
function Diary:greet(row)
    local api = self.core.platform.api
    local chat = api.C_ChatInfo
    local send = chat and chat.SendChatMessage or api.SendChatMessage
    if row.done or own(self, row) or type(send) ~= "function" then
        return "notSent"
    end
    local texts = L.diary.greetings[row.kind]
    local name = row.name and row.name:match("^%S+")
    local text = fill(texts[math.random(#texts)], name, subjectName(self, row)):gsub("|", "")
    if not pcall(send, text, "GUILD") then
        return "notSent"
    end
    row.done = true
    return "sent"
end

-- The board ---------------------------------------------------------------------

local function newest(a, b)
    if a.to ~= b.to then
        return a.to > b.to
    end
    return a.guid < b.guid
end

--- Who came and who left in the last `days`, and how many of the newcomers of more
--- than a month ago are still here. Nil before the first list.
function Diary:moves(at, days)
    local data = self:data()
    if not data or not data.since then
        return nil
    end
    local moves = { since = data.since, days = days, came = {}, left = {} }
    for _, key in ipairs({ "came", "left" }) do
        for _, row in ipairs(data[key] or {}) do
            if row.to >= at - days * DAY then
                moves[key][#moves[key] + 1] = row
            end
        end
        table.sort(moves[key], newest)
    end
    local counted, new, stayed = {}, 0, 0
    for _, row in ipairs(data.came or {}) do
        if row.to <= at - Diary.settled * DAY and not counted[row.guid] then
            counted[row.guid], new = true, new + 1
            stayed = stayed + (self.core.roster.members[row.guid] and 1 or 0)
        end
    end
    if new >= Diary.enough then
        moves.new, moves.stayed = new, stayed
    end
    return moves
end
