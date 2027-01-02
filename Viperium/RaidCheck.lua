local _, addon = ...
-- Before entering a raid: the gear to repair, potions and food. Each client reads only its
-- own character, never inside an instance, and from an hour before the raid who comes tells
-- the guild three outcomes: how worn the worst piece is, whether there is a potion or an
-- elixir for the role, whether there is food with a bonus. Never what is in the bags.
-- What a client cannot read is not said, and nobody is told to be ready or not.
-- What counts is in ViperiumDB/RaidSupplyData.lua. Not yet tried in Forever.
local texts = addon.L.raidCheck
local Codec = { prefix = "VIPERIUMCK1", maxParts = 1 }
local Check = {
    -- From when to when the outcomes are told, around the beginning of the raid.
    early = 3600,
    late = 900,
    -- From when the rows are on the page of the event, and the notice to who lacks something.
    rows = 86400,
    notice = 1800,
    -- Under this much the gear is worth a repair.
    worn = 50,
    every = 300,
}
Check.__index = Check
addon.RaidCheck = Check
Check.prefix, Check.codec = Codec.prefix, Codec

-- Seconds between two readings, and for which one is good for the page.
local beat, fresh = 20, 4
-- Seconds before who organizes asks, and those a message may be on its way.
local wait, late = 45, 10
local lastSlot = 18

function Check.new(core)
    return setmetatable({ core = core, revision = 0 }, Check)
end

function Check:reset()
    self.transport, self.lookAt, self.reading = nil, nil, nil
    -- By event: what was told and when, when to tell it, the question to ask
    -- ({ at, since }) and whether this client has been there since it was asked.
    self.said, self.due, self.asking, self.met = {}, {}, {}, {}
    self.deaf = nil
    self.revision = self.revision + 1
end

function Check:start()
    if not self.transport and self.core.platform:register(Codec.prefix) then
        self.transport = addon.RecordTransport.new(self.core, self, Codec)
    end
end

--- What each one has said, by event and member, and for who organizes `heard`, until
--- when this client has heard everybody. It outlives a /reload, not the event.
function Check:data(create)
    local guild = self.core.guild
    if guild and type(guild.raidChecks) ~= "table" and create then
        guild.raidChecks = {}
    end
    return guild and type(guild.raidChecks) == "table" and guild.raidChecks or nil
end

-- The own character ------------------------------------------------------------------------

-- How worn the worst piece is, in hundredths, and how many are broken. Nil when the client
-- says nothing, or when nothing worn can break.
local function repairs(platform)
    local native, worst, broken = platform.api.GetInventoryItemDurability, nil, 0
    for slot = 1, type(native) == "function" and lastSlot or 0 do
        local ok, now, most = pcall(native, slot)
        now, most = platform:plain(now), platform:plain(most)
        if ok and type(now) == "number" and type(most) == "number" and most > 0 then
            local left = now > 0 and math.max(1, math.floor(now / most * 100)) or 0
            worst = math.min(worst or 100, left)
            broken = broken + (left == 0 and 1 or 0)
        end
    end
    return worst, broken
end

-- Who a potion is for: the letters of RaidSupplyData.
local physical = { [1] = true, [3] = true, [4] = true }
local magic = { [5] = true, [8] = true, [9] = true }

--- The supplies that serve a class in a role, as { [letter] = true }.
function Check.wants(classID, role)
    local wants = { a = true, m = classID ~= 1 and classID ~= 4 or nil }
    if role == "H" then
        wants.h, wants.s = true, true
    elseif role == "T" then
        wants.t, wants.p, wants.s = true, true, classID == 2 or nil
    else
        wants.p, wants.s = not magic[classID] or nil, not physical[classID] or nil
    end
    return wants
end

-- How many of a list are in the bags; nil when the client does not say.
local function carried(platform, list, wants)
    local api, many = platform.api, 0
    local native = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    for id, kinds in pairs(list) do
        local serves = false
        for kind in kinds:gmatch(".") do
            serves = serves or wants[kind] == true
        end
        if serves then
            local count = platform:read(native, id, false, false, false, false)
            if not addon.isInteger(count, 0, 10000000) then
                return nil
            end
            many = many + count
        end
    end
    return many
end

--- What the character has with it for a role: { repair, broken, drinks, food }, without
--- what the client does not say.
function Check.read(core, role)
    local platform, data = core.platform, addon.RaidSupplyData
    local member = core.roster.members[core.character]
    local wants = Check.wants(member and member.classID, role)
    local repair, broken = repairs(platform)
    return {
        repair = repair,
        broken = broken,
        drinks = carried(platform, data.drinks, wants),
        food = carried(platform, data.foods, wants),
    }
end

--- The same, read a moment ago at most.
function Check:own(role)
    local now = self.core.platform:time() or 0
    local last = self.reading
    if not last or last.role ~= role or now - last.at > fresh or now < last.at then
        -- `sample` is the one of a rehearsal.
        last = { at = now, role = role, found = self.sample or Check.read(self.core, role) }
        self.reading = last
    end
    return last.found
end

-- What is told of a reading.
local function outcome(found)
    local function some(count)
        if count == nil then
            return nil
        end
        return count > 0
    end
    return { repair = found.repair, drinks = some(found.drinks), food = some(found.food) }
end

-- In words ----------------------------------------------------------------------------------

--- What somebody lacks, in few words each. Facts: how worn, no potion, no food.
function Check.lacks(row)
    local list = {}
    if row.repair == 0 then
        list[1] = texts.broken
    elseif row.repair and row.repair < Check.worn then
        list[1] = texts.worn:format(row.repair)
    end
    if row.drinks == false then
        list[#list + 1] = texts.noDrinks
    end
    if row.food == false then
        list[#list + 1] = texts.noFood
    end
    return list
end

local function known(row)
    return row ~= nil and (row.repair ~= nil or row.drinks ~= nil or row.food ~= nil)
end

--- What a member has said before an event, nil for nothing.
function Check:of(key, guid)
    local data = self:data()
    local row = data and data[key] and data[key][guid]
    return known(row) and row or nil
end

--- Whether it is the hour of an event in which the outcomes are told.
function Check.open(event, at)
    return event.kind == "raid"
        and not event.cancelled
        and at >= event.start - Check.early
        and at < event.start + Check.late
end

--- The line of who comes: how many have everything, and of how many nothing is known.
function Check:line(key, lineup)
    local all, full, unknown = 0, 0, 0
    for _, seat in ipairs(lineup) do
        if seat.status == "C" then
            local row = self:of(key, seat.guid)
            all = all + (row and 1 or 0)
            full = full + (row and #Check.lacks(row) == 0 and 1 or 0)
            unknown = unknown + (row and 0 or 1)
        end
    end
    if all == 0 then
        return nil
    end
    local text = texts.count[full == 1 and 1 or 2]:format(full, all)
    return unknown > 0 and text .. ", " .. addon.Widgets.counted(texts.silent, unknown) or text
end

-- On the way ----------------------------------------------------------------------------------

-- S|key|repair|drinks|food   the worst piece in hundredths, 1 or 0; "-" for what is not read
-- Q|key|since                who organizes was away, or in a boss fight where nobody is
--                            heard: who has spoken from then on says it again

local signs = { ["1"] = true, ["0"] = false }

local function sign(value)
    return value == nil and "-" or value and "1" or "0"
end

function Codec.encode(key, row)
    local repair = row.repair and ("%d"):format(row.repair) or "-"
    return table.concat({ "S", key, repair, sign(row.drinks), sign(row.food) }, "|")
end

local function validKey(key)
    local owner, id = key:match("^(.+):([0-9a-f]+)$")
    return addon.isGUID(owner) and addon.isHex(id, 16)
end

function Codec.decodeAction(message)
    local asked, since = message:match("^Q|([^|]+)|(%d+)$")
    if asked then
        since = tonumber(since)
        if validKey(asked) and addon.isInteger(since, 0, 4294967295) then
            return "Q", { key = asked, since = since }
        end
        return nil
    end
    local key, repair, drinks, food = message:match("^S|([^|]+)|([%d%-]+)|([01%-])|([01%-])$")
    local worn = key and repair ~= "-" and tonumber(repair) or nil
    if not key or not validKey(key) or repair ~= "-" and not addon.isInteger(worn, 0, 100) then
        return nil
    end
    return "S", { key = key, repair = worn, drinks = signs[drinks], food = signs[food] }
end

-- Nothing longer than an action is ever sent.
function Codec.unpack() end
function Check.acceptSnapshot() end
function Check.recover() end

-- Whether a member comes to an event, or is kept for it.
local function comes(record, guid)
    local answer = record.responses[guid]
    return answer ~= nil and (answer.status == "C" or answer.status == "R")
end

function Check:acceptAction(lead, row, actor, at, channel, now)
    local core = self.core
    local record = core.calendar:get(row.key)
    if
        channel ~= "GUILD"
        or actor == core.character
        or not core:verified()
        or not core.roster.members[actor]
        or not record
        or not Check.open(record.current, at)
    then
        return
    end
    if lead == "S" then
        -- The answer to the event may still be on its way: the pages look at who comes.
        local data = self:data(true)
        data[row.key] = data[row.key] or {}
        data[row.key][actor] = { repair = row.repair, drinks = row.drinks, food = row.food }
        self.revision = self.revision + 1
    elseif lead == "Q" then
        -- Two who organize and arrive together are one question, if it goes far enough back.
        local own, said = self.asking[row.key], self.said[row.key]
        if own and row.since <= own.since then
            self.asking[row.key] = nil
        end
        -- What was said while who asks was already waiting has been heard.
        if said and now - said.at > wait - 5 and said.time >= row.since - late then
            self.due[row.key] = self.due[row.key] or now + core.platform.jitter() * 4
        end
    end
end

-- Whether what is read now is worth another message.
local function differs(row, said)
    local now, before = row.repair, said.repair
    if row.drinks ~= said.drinks or row.food ~= said.food or (now == nil) ~= (before == nil) then
        return true
    end
    return now ~= nil
        and (
            (now < Check.worn) ~= (before < Check.worn)
            or (now == 0) ~= (before == 0)
            or math.abs(now - before) >= 10
        )
end

-- Who lacks something hears it once, half an hour before.
local function warn(self, key, event, row, at)
    local left, lacks = event.start - at, Check.lacks(row)
    if left > 0 and left <= Check.notice and lacks[1] then
        self.core:notify(
            "noticeRaidCheck",
            false,
            texts.notice:format(event.title, table.concat(lacks, ", ")),
            event.id .. ":" .. event.start,
            "calendar",
            key
        )
    end
end

-- Whether somebody who comes and is in the game has said nothing yet.
local function silent(self, key, record, at)
    for _, seat in ipairs((self.core.calendar:lineup(record, at))) do
        local member = self.core.roster.members[seat.guid]
        if
            seat.status == "C"
            and seat.guid ~= self.core.character
            and member
            and not addon.RosterReader.away(member)
            and not self:of(key, seat.guid)
        then
            return true
        end
    end
    return false
end

-- Who organizes asks when it has just come, or has not heard the others for a while.
local function listen(self, key, now, at)
    local data, asking = self:data(true), self.asking[key]
    data[key] = data[key] or {}
    if asking then
        -- What was said during another silence is lost too.
        asking.at = self.deaf and now + wait or asking.at
        return
    elseif self.deaf or not self.met[key] then
        self.met[key] = true
        self.asking[key] = { at = now + wait, since = data[key].heard or 0 }
    else
        -- Not before the question has left: who goes away again still has to ask it.
        data[key].heard = at
    end
end

-- Reads the character for the raids of this hour and decides what has to be said.
local function look(self, now, at)
    local core, me = self.core, self.core.character
    local found, inside = {}, core.platform:inInstance()
    for key, record in pairs(core.calendar:data() or {}) do
        if Check.open(record.current, at) and core.calendar:get(key) then
            found[key] = true
            if not comes(record, me) then
                -- Who changes its mind twice says it again.
                self.said[key], self.due[key] = nil, nil
            elseif not inside then
                local row = outcome(self:own(record.responses[me].role))
                local data, said = self:data(true), self.said[key]
                data[key] = data[key] or {}
                data[key][me] = row
                if known(row) and (not said or now - said.at >= Check.every and differs(row, said.row)) then
                    self.due[key] = self.due[key] or now + core.platform.jitter() * 8
                end
                warn(self, key, record.current, row, at)
            end
            if core.calendar:canAct(record.current, true) then
                listen(self, key, now, at)
            end
        end
    end
    self.deaf = nil
    -- What was said for a raid is gone with it.
    for key in pairs(self:data() or {}) do
        if not found[key] then
            self:data()[key] = nil
            self.said[key], self.due[key], self.asking[key], self.met[key] = nil, nil, nil, nil
        end
    end
end

-- One message at a time: what this client has to say, or the question of who organizes.
local function speak(self, now, at)
    local core = self.core
    for key, when in pairs(self.due) do
        local row = now >= when and self:of(key, core.character)
        if row then
            self.due[key], self.said[key] = nil, { at = now, time = at, row = row }
            return self.transport:enqueue({ Codec.encode(key, row) }, nil, false)
        end
    end
    for key, question in pairs(self.asking) do
        local record = now >= question.at and core.calendar:get(key)
        if record then
            self.asking[key] = nil
            -- Who was there from the beginning of the hour has nothing to ask.
            if question.since > 0 or silent(self, key, record, at) then
                return self.transport:enqueue({ ("Q|%s|%d"):format(key, question.since) }, nil, false)
            end
        end
    end
end

function Check:tick(now, allowed)
    local core = self.core
    if not self.transport then
        return false
    end
    local at = core.platform:serverTime()
    if core.platform:silenced() then
        self.deaf = true
    elseif at and now >= (self.lookAt or 0) and core:verified() then
        self.lookAt = now + beat
        look(self, now, at)
    end
    if at and allowed and core:transportReady() then
        speak(self, now, at)
    end
    return self.transport:tick(now, allowed)
end
