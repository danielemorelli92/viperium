local _, addon = ...
-- How the rows of FieldData go from member to member.
--
--   S|epoch|seq   guild     a session starts; every peer answers with its T
--   T|epoch|seq   any       where the sender's rows are, no answer
--   Q|epoch|seq   whisper   send me your rows after `seq`
--   D|epoch|from|to|rows    the sender's rows after `from`, up to `to`
--
-- The epoch is when the author's rows began: a new one, after lost
-- SavedVariables, replaces what peers had.
local Records = addon.RecordWire
local Field = addon.FieldData
local Rows = addon.FieldRows
local pack, unpackNumber = Rows.pack, Rows.unpackNumber
local encode, decode, put, sound = Rows.encode, Rows.decode, Rows.put, Rows.sound
local MAX, DAY = Rows.MAX, 86400
local maxAuthors, maxQueue = 200, 240

function Field:start(now)
    if self.registered or not self.core.platform:register(Field.prefix) then
        return
    end
    self.registered = true
    self.queue, self.want, self.waiting, self.asked = {}, {}, {}, {}
    self.answered = {}
    self.helloAt = now + 10 + self.core.platform.jitter() * 5
    local own = self:own()
    self.sent = own and own.seq or 0
end

function Field:enqueue(message, recipient)
    if #self.queue >= maxQueue then
        return false
    end
    self.queue[#self.queue + 1] = { message = message, recipient = recipient }
    return true
end

function Field:position(kind)
    local own = self:own()
    return own and ("%s|%s|%s"):format(kind, pack(own.epoch), pack(own.seq))
end

-- Queues this character's rows after `from`, at most `limit` packets. Returns
-- the sequence number they reach.
function Field:share(from, recipient, limit)
    local own, rows = self:own(), {}
    if not own then
        return from
    end
    for kind, groups in pairs(own.rows) do
        for _, group in pairs(groups) do
            for _, values in pairs(group) do
                if (values.s or 0) > from then
                    rows[#rows + 1] = { kind, values }
                end
            end
        end
    end
    table.sort(rows, function(a, b)
        return a[2].s < b[2].s
    end)
    local parts, reached, size, packets = {}, from, 0, 0
    local function send()
        local message = ("D|%s|%s|%s|%s"):format(
            pack(own.epoch),
            pack(from),
            pack(reached),
            table.concat(parts, ";")
        )
        if not self:enqueue(message, recipient) then
            return false
        end
        from, parts, size, packets = reached, {}, 0, packets + 1
        return packets < limit
    end
    for _, row in ipairs(rows) do
        local text = encode(row[1], row[2])
        -- The head takes at most 28 bytes.
        if size > 0 and size + #text + 1 > addon.Wire.maxBytes - 28 and not send() then
            return from
        end
        parts[#parts + 1], size, reached = text, size + #text + 1, row[2].s
    end
    if size > 0 then
        send()
    end
    return from
end

-- An author's rows, made or renewed for `epoch`; nil when there is no room.
-- What the author says last holds: with two computers its epoch goes back too.
function Field:author(guid, epoch)
    local authors = self:authors(true)
    local author = authors[guid]
    if sound(author) and author.epoch == epoch then
        return author
    end
    if not author then
        local size, former = 0, nil
        for other in pairs(authors) do
            size = size + 1
            former = former or not self.core.roster.members[other] and other
        end
        if size >= maxAuthors then
            if not former then
                return nil
            end
            authors[former] = nil
        end
    end
    author = { epoch = epoch, seq = 0, rows = {}, sizes = {} }
    authors[guid] = author
    return author
end

-- Whether the sender's rows go beyond ours: then ask, spread over some seconds.
function Field:compare(sender, epoch, seq, now)
    local authors = self:authors() or {}
    local known = sound(authors[sender]) and authors[sender] or { epoch = 0, seq = 0 }
    if epoch == known.epoch and seq <= known.seq or seq == 0 then
        self.want[sender] = nil
    elseif not self.want[sender] then
        self.want[sender] =
            { epoch = epoch, seq = seq, at = now + 2 + self.core.platform.jitter() * 3, tries = 0 }
    else
        self.want[sender].epoch, self.want[sender].seq = epoch, seq
    end
end

function Field:accept(sender, epoch, from, to, body)
    local author = (self:authors() or {})[sender]
    local reached = sound(author) and author.epoch == epoch and author.seq or 0
    if to <= from or from > reached then
        return false
    elseif to <= reached then
        return true
    end
    local rows, latest = {}, math.floor((self.core.platform:serverTime() + 120) / DAY)
    for _, text in ipairs(addon.fields(body, ";")) do
        local kind, values = decode(text)
        if not kind or Rows.priced(kind) and values[4] > latest then
            return false
        end
        rows[#rows + 1] = { kind, values }
    end
    author = self:author(sender, epoch)
    if not author then
        return false
    end
    local priced = false
    for _, row in ipairs(rows) do
        put(author, row[1], row[2])
        priced = priced or Rows.priced(row[1])
    end
    author.seq = to
    self:touch()
    if priced then
        self.core.prices:changed()
    end
    return true
end

function Field:receive(message, channel, sender, now)
    if not Records.packet(message) or sender == self.core.character then
        return
    end
    local parts = addon.fields(message, "|")
    local kind, epoch = parts[1], unpackNumber(parts[2])
    local at = self.core.platform:serverTime()
    if not at or not addon.isInteger(epoch, 1, at + 120) then
        return
    end
    if kind == "D" and #parts == 5 then
        local from, to = unpackNumber(parts[3]), unpackNumber(parts[4])
        if addon.isInteger(from, 0, MAX) and addon.isInteger(to, 1, MAX) then
            local known = self:accept(sender, epoch, from, to, parts[5])
            local want = self.want[sender]
            if want and known then
                local author = self:authors()[sender]
                if author.epoch == want.epoch and author.seq >= want.seq then
                    self.want[sender] = nil
                else
                    -- The answer is coming: more of it may be on its way.
                    want.at, want.tries = math.max(want.at, now + 30), 0
                end
            elseif not known and to > from then
                -- A gap: something was lost before this packet.
                self:compare(sender, epoch, to, now)
            end
        end
        return
    end
    local seq = unpackNumber(parts[3])
    if #parts ~= 3 or not addon.isInteger(seq, 0, MAX) then
        return
    end
    if (kind == "S" and channel == "GUILD") or kind == "T" then
        self:compare(sender, epoch, seq, now)
        local own = kind == "S" and self:own()
        if own and own.seq > 0 then
            self.waiting[sender] = true
            self.tellAt = self.tellAt or now + 5 + self.core.platform.jitter() * 6
        end
    elseif kind == "Q" and channel == "WHISPER" then
        local own = self:own()
        if own and now >= (self.answered[sender] or 0) then
            self.answered[sender] = now + 20
            -- Another epoch than ours: the peer has nothing of these rows.
            self.asked[sender] = epoch == own.epoch and seq or 0
            self.answerAt = self.answerAt or now + 4
        end
    end
end

local function size(rows)
    local total = 0
    for _ in pairs(rows) do
        total = total + 1
    end
    return total
end

-- What is due goes to the queue. Three or more peers with the same need get
-- one packet on the guild channel.
function Field:prepare(now)
    if self.helloAt and now >= self.helloAt then
        self.helloAt = nil
        local message = self:position("S")
        if message then
            self:enqueue(message)
        end
    end
    if self.tellAt and now >= self.tellAt then
        self.tellAt = nil
        local message = self:position("T")
        if message and size(self.waiting) >= 3 then
            self:enqueue(message)
        elseif message then
            for guid in pairs(self.waiting) do
                self:enqueue(message, guid)
            end
        end
        self.waiting = {}
    end
    if self.answerAt and now >= self.answerAt and #self.queue == 0 then
        self.answerAt = nil
        local lowest = MAX
        for _, seq in pairs(self.asked) do
            lowest = math.min(lowest, seq)
        end
        if size(self.asked) >= 3 then
            self:share(lowest, nil, Field.replyPackets)
        else
            for guid, seq in pairs(self.asked) do
                self:share(seq, guid, Field.replyPackets)
            end
        end
        self.asked = {}
    end
    if self.flushAt and now >= self.flushAt and #self.queue == 0 then
        self.sent = self:share(self.sent, nil, Field.flushPackets)
        local own = self:own()
        self.flushAt = own and own.seq > self.sent and now + Field.flushDelay or nil
    end
    local peers = self.core.sync and self.core.sync.peers or {}
    for guid, want in pairs(self.want) do
        if now >= want.at then
            if want.tries >= 5 or not self.core.roster.members[guid] then
                self.want[guid] = nil
            elseif peers[guid] then
                local author = self:authors()[guid]
                local seq = sound(author) and author.epoch == want.epoch and author.seq or 0
                self:enqueue(("Q|%s|%s"):format(pack(want.epoch), pack(seq)), guid)
                want.tries, want.at = want.tries + 1, now + 60 * (want.tries + 1)
            end
        end
    end
end

function Field:tick(now, allowed)
    if not self.registered then
        return false
    end
    self:prepare(now)
    local packet = self.queue[1]
    if not allowed or not packet or now < (self.nextSend or 0) then
        return false
    end
    local result = self.core:sendAddon(packet.message, packet.recipient, Field.prefix)
    self.nextSend = now + (result == "throttled" and 3 or 1)
    if result ~= "throttled" then
        table.remove(self.queue, 1)
        if result ~= "sent" and not packet.recipient then
            -- Nobody got it: the next session or the next gap recovers it.
            self.helloAt = self.helloAt or now + 300
        end
    end
    return true
end
