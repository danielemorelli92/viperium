-- Keeps the guild's public records complete whoever is online. At login a
-- member announces short marks of its own live records, so that whoever was
-- away asks for the missing ones; and asks an online member for the records
-- whose author is offline. Those copies are provisional: the author's own
-- packet always replaces them, and they go when an author who is back does
-- not confirm them. Only members who heard the author hand them over, and two
-- of them must say exactly the same; one is enough only for something new that
-- nobody contradicts. They never carry results, points, Scaglie or permissions.
local _, addon = ...
local Records, Wire = addon.GuildCopyRecords, addon.RecordWire
local Codec = { prefix = "VIPERIUMK1", maxParts = 18 }
local Copies = { prefix = Codec.prefix }
Copies.__index = Copies
addon.GuildCopies = Copies

local markLength, perRequest = 8, 20
Copies.maxMarks = 160 -- in one index
Copies.maxPackets = 120 -- in the answers to one member
Copies.maxQueries = 3 -- members asked in a session
Copies.startDelay, Copies.queryDelay, Copies.queryInterval = 20, 12, 30
Copies.maxHeld = 400 -- copies waiting for a second member
Copies.quietAfter = 20 -- without answers, before one member is enough
Copies.replyWindow, Copies.publishWindow = 300, 180
-- An author back online: asked after `remindAfter`, again the ordinary way
-- after `askAfter`; the copies go after `forgetAfter` seconds.
Copies.remindAfter, Copies.askAfter, Copies.forgetAfter = 90, 180, 420

-- "I" is the index of the sender's own records, "J" of the records it holds
-- for members who are away, "C" one copy.
function Codec.unpack(text)
    local lead, rest = text:match("^([IJ])|(%x*)$")
    if lead then
        if #rest % markLength ~= 0 or #rest > Copies.maxMarks * markLength then
            return nil
        end
        local marks = {}
        for mark in rest:gmatch(("%x"):rep(markLength)) do
            marks[#marks + 1] = mark
        end
        return { lead = lead, marks = marks }
    end
    local kind, actor, native = text:match("^C|(%u)|([^|]+)|(.+)$")
    return kind and addon.isGUID(actor) and { lead = "C", kind = kind, actor = actor, text = native } or nil
end

-- "Q" asks for the index "J", "W" for the index "I", "G" for the marked items.
function Codec.decodeAction(message)
    if message == "Q" or message == "W" then
        return message
    end
    local rest = message:match("^G|(%x+)$")
    if rest and #rest % markLength == 0 and #rest <= perRequest * markLength then
        local marks = {}
        for mark in rest:gmatch(("%x"):rep(markLength)) do
            marks[#marks + 1] = mark
        end
        return "G", marks
    end
end

function Copies.new(core)
    local self = setmetatable({ core = core }, Copies)
    self:reset()
    return self
end

function Copies:reset()
    self.transport, self.guild = nil, nil
    self.announceAt, self.queryAt, self.queries, self.asked = nil, nil, 0, {}
    self.requests, self.expected = {}, {}
    self.held, self.order, self.unsettled = {}, {}, false
    self.heardAt, self.exhausted, self.greetAt = 0, false, {}
    self.answered, self.published, self.budget = {}, {}, {}
    self.reviewAt, self.reminded = 0, {}
end

function Copies:start(now)
    if not self.transport and self.core.platform:register(Codec.prefix) then
        self.transport = addon.RecordTransport.new(self.core, self, Codec)
    end
    if self.transport and self.guild ~= self.core.guild then
        self.guild = self.core.guild
        self.announceAt = now + Copies.startDelay + 2 * self.core.platform.jitter()
    end
end

function Copies:offline(guid)
    return guid ~= self.core.character and addon.RelayRecords.offline(self.core, guid) == true
end

function Copies:present(guid, now)
    local member = self.core.roster.members[guid]
    return (self.core.sync.peers[guid] or 0) > now and member and member.target and member
end

local function send(self, lead, marks, recipient)
    local frames = Wire.frames(lead .. "|" .. table.concat(marks), Codec.maxParts)
    return self.transport:enqueue(frames, recipient, false)
end

-- The marks of what this client answers for, or holds for who is away.
function Copies:index(at, relayed)
    local marks = {}
    Records.each(self.core, at, not relayed and self.core.character or nil, function(item)
        local offered = not relayed and not item.copied
            or relayed
                and Records.relayed(item, function(guid)
                    return self:offline(guid)
                end)
        if offered and #marks < Copies.maxMarks then
            marks[#marks + 1] = Records.digest(item)
        end
    end)
    return marks
end

-- The marks this client lacks. What `author` announces counts as held only
-- when it came from the author.
function Copies:missing(marks, author, at)
    local held, rows = {}, {}
    Records.each(self.core, at, author, function(item)
        if not author or not item.copied then
            held[Records.digest(item)] = true
        end
    end)
    for _, mark in ipairs(marks) do
        if not held[mark] then
            rows[#rows + 1] = mark
        end
    end
    return rows
end

-- Asks another present member, a different one for each member who asks.
function Copies:query(now)
    local best, order
    for guid in pairs(self.core.sync.peers) do
        if self:present(guid, now) and not self.asked[guid] then
            local value = Records.digest({ kind = "", actor = guid, id = self.core.character, stamp = "" })
            if not order or value < order then
                best, order = guid, value
            end
        end
    end
    if best and self.transport:enqueue({ "Q" }, best, false) then
        self.asked[best], self.expected[best] = true, now + Copies.replyWindow
        self.queries = self.queries + 1
        self.heardAt = now
    end
    -- Nobody else to ask for now.
    self.exhausted = best == nil
end

local answered = { E = "calendar", C = "competitions" }

function Copies:store(entry, at)
    entry.settled = Records.accept(self.core, entry.kind, entry.actor, entry.text, at, function(guid)
        return self:offline(guid)
    end)
    local service = entry.settled and answered[entry.kind]
    if service then
        self.greetAt[service] = self.core.platform:time() + 8
    end
end

-- Members who are present repeat their own answers to a record that arrived
-- after they had told them.
function Copies:greet(now)
    for service, due in pairs(self.greetAt) do
        if now >= due then
            self.greetAt[service] = nil
            self.core[service]:touch()
            return
        end
    end
end

-- Keeps what one member says until a second one says exactly the same.
function Copies:hold(kind, actor, text, sender, at)
    local id = table.concat({ kind, actor, text }, "|")
    local entry = self.held[id]
    if entry then
        entry.twice = entry.twice or entry.by ~= sender
        if entry.twice and not entry.settled then
            self:store(entry, at)
        end
    elseif #self.order < Copies.maxHeld then
        entry = { by = sender, kind = kind, actor = actor, text = text }
        self.held[id], self.order[#self.order + 1] = entry, entry
        self.unsettled = true
    end
end

-- Nobody else is going to answer: what a single member said is stored only
-- when it is new and nobody else told a different version.
function Copies:conclude(at)
    local speaker, contested = {}, {}
    for _, entry in ipairs(self.order) do
        entry.subject, entry.known = Records.subject(self.core, entry.kind, entry.actor, entry.text)
        -- One member may hand over two versions: the author's and a deputy's.
        speaker[entry.subject] = speaker[entry.subject] or entry.by
        contested[entry.subject] = contested[entry.subject] or speaker[entry.subject] ~= entry.by
    end
    for _, entry in ipairs(self.order) do
        if not entry.settled and (entry.twice or not contested[entry.subject] and not entry.known) then
            self:store(entry, at)
        end
    end
    self.unsettled = false
end

-- The shared transport calls it for a greeting, which this prefix never uses.
function Copies.recover() end

-- A member may ask for this much in each window.
function Copies:allowance(guid, now)
    local budget = self.budget[guid]
    if not budget or now >= budget.untilAt then
        budget = { packets = Copies.maxPackets, untilAt = now + Copies.replyWindow }
        self.budget[guid] = budget
    end
    return budget
end

function Copies:serve(marks, sender, at, now)
    local wanted, budget = {}, self:allowance(sender, now)
    for _, mark in ipairs(marks) do
        wanted[mark] = true
    end
    Records.each(self.core, at, self.core.character, function(item)
        local mark = Records.digest(item)
        if wanted[mark] and not item.copied and now >= (self.published[mark] or 0) then
            -- Whoever else lacks it receives it with the same packets.
            self.published[mark] = now + Copies.publishWindow
            item.publish(sender)
        end
    end)
    local function offline(guid)
        return guid ~= sender and self:offline(guid)
    end
    Records.each(self.core, at, nil, function(item)
        if budget.packets <= 0 or not wanted[Records.digest(item)] or not Records.relayed(item, offline) then
            return
        end
        for _, row in ipairs(item.bodies(offline)) do
            local frames = Wire.frames("C|" .. table.concat(row, "|"), Codec.maxParts)
            if frames and #frames <= budget.packets and self.transport:enqueue(frames, sender, false) then
                budget.packets = budget.packets - #frames
            end
        end
    end)
end

function Copies:acceptAction(lead, marks, sender, at, channel, now)
    if channel ~= "WHISPER" or not now or not self:present(sender, now) then
        return false
    end
    if lead == "G" then
        self:serve(marks, sender, at, now)
        return true
    end
    local slot = lead .. sender
    if now < (self.answered[slot] or 0) then
        return false
    end
    self.answered[slot] = now + 30
    return send(self, lead == "Q" and "J" or "I", self:index(at, lead == "Q"), sender)
end

function Copies:acceptSnapshot(row, sender, at, channel)
    local now = self.core.platform:time()
    if not now or not self.core:ready() then
        return false
    end
    if row.lead == "I" then
        -- Everybody hears it: who lacks something asks at a different moment.
        if #row.marks > 0 then
            self.requests["I" .. sender] = {
                marks = row.marks,
                peer = sender,
                author = sender,
                due = now + 1 + 4 * self.core.platform.jitter(),
            }
        end
        return true
    end
    if channel ~= "WHISPER" or now >= (self.expected[sender] or 0) then
        return false
    end
    if row.lead == "J" then
        self.requests["J" .. sender] = { marks = row.marks, peer = sender, due = now }
        self.heardAt = now
        return true
    end
    self.heardAt = now
    for _, text in ipairs(Records.split(row.kind, row.text)) do
        self:hold(row.kind, row.actor, text, sender, at)
    end
    return true
end

function Copies:request(now, at)
    for slot, row in pairs(self.requests) do
        if now >= row.due then
            self.requests[slot] = nil
            if self:present(row.peer, now) then
                local marks = self:missing(row.marks, row.author, at)
                for first = 1, #marks, perRequest do
                    local last = math.min(#marks, first + perRequest - 1)
                    self.transport:enqueue({ "G|" .. table.concat(marks, "", first, last) }, row.peer, false)
                end
            end
            return
        end
    end
end

-- Authors who are back and did not confirm their copies yet.
function Copies:review(now, at)
    local waiting = {}
    Records.each(self.core, at, nil, function(item)
        if item.copied and item.actor then
            waiting[item.actor] = true
        end
        for guid in pairs(item.waiting or {}) do
            waiting[guid] = true
        end
    end)
    for guid in pairs(self.reminded) do
        if not waiting[guid] or not self.core.sync:presentSince(guid) then
            self.reminded[guid] = nil
        end
    end
    for guid in pairs(waiting) do
        local since = self.core.sync:presentSince(guid)
        local elapsed = since and self:present(guid, now) and now - since or 0
        local step = self.reminded[guid] or 0
        if elapsed >= Copies.forgetAfter then
            Records.forget(self.core, guid)
        elseif elapsed >= Copies.askAfter and step < 2 then
            self.reminded[guid] = 2
            Records.ask(self.core)
        elseif elapsed >= Copies.remindAfter and step < 1 then
            self.reminded[guid] = 1
            self.transport:enqueue({ "W" }, guid, false)
        end
    end
end

function Copies:tick(now, allowed)
    if not self.transport or not self.core:ready() then
        return false
    end
    local at = self.core.platform:serverTime()
    if at and not self.core.platform:inCombat() then
        if self.announceAt and now >= self.announceAt then
            self.announceAt = nil
            self.queryAt = now + Copies.queryDelay
            local marks = self:index(at)
            if #marks > 0 then
                send(self, "I", marks)
            end
        elseif self.queryAt and now >= self.queryAt then
            self.queryAt = now + Copies.queryInterval
            self:query(now)
            if self.queries >= Copies.maxQueries then
                self.queryAt = nil
            end
        elseif
            self.unsettled
            and (not self.queryAt or self.exhausted)
            and now >= self.heardAt + Copies.quietAfter
        then
            self:conclude(at)
        elseif now >= self.reviewAt then
            self.reviewAt = now + 30
            self:review(now, at)
            if self.order[1] and not self.unsettled and now >= self.heardAt + Copies.replyWindow then
                self.held, self.order = {}, {}
            end
        else
            self:greet(now)
            self:request(now, at)
        end
    end
    return self.transport:tick(now, allowed)
end
