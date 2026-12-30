local _, addon = ...
-- What the guild sees while playing, which corrects the published data:
-- merchant and trainer prices, fishing catches, and where creatures and nodes
-- give a material. Here is what is saved; FieldObservations fills it,
-- FieldAnswers reads it for the pages, FieldExchange shares it with the guild.
--
-- Every character writes only its own rows and sends them itself, so a row
-- heard twice replaces itself and catches are never counted twice. The rows of
-- an author carry a growing sequence number; a peer that is behind asks for
-- what it misses. Nothing here names a player or tells when something was done,
-- apart from the day of a price.
local Rows = addon.FieldRows
local put, sound, valid = Rows.put, Rows.sound, Rows.valid
local Field = { prefix = "VIPERIUMF1" }
Field.__index = Field
addon.FieldData = Field

Field.flushDelay = 120 -- seconds between two broadcasts of new rows
Field.flushPackets = 6 -- packets in one broadcast
Field.replyPackets = 60 -- packets in the answer to one request
Field.freshDays = 30 -- a newer price wins over one this much older
Field.redateDays = 7 -- a price seen again is dated again after this long
Field.minimumHits = 3 -- loots before a place nobody documented is proposed
Field.movedHits = 10 -- loots before a documented zone is corrected
-- One member never decides alone for the others: beyond these a member's
-- catches in a zone, and the loots of a material in a place, weigh no more.
Field.memberCatches, Field.memberHits = 500, 5
Field.memberSpots = Rows.memberSpots

function Field.new(core)
    return setmetatable({ core = core, revision = 0, cache = {}, looted = {}, lootOrder = {} }, Field)
end

function Field:reset()
    self.registered, self.queue, self.want, self.waiting, self.asked = nil, nil, nil, nil, nil
    self.helloAt, self.tellAt, self.answerAt, self.flushAt, self.sent = nil, nil, nil, nil, nil
    self.nextSend, self.interest = nil, nil
    self:touch()
end

function Field:touch()
    self.revision = self.revision + 1
    self.cache = {}
end

--- The saved rows by author, nil outside a verified guild.
function Field:authors(create)
    local guild = self.core.guild
    if not guild then
        return nil
    end
    if type(guild.fieldData) ~= "table" then
        if not create then
            return nil
        end
        guild.fieldData = {}
    end
    return guild.fieldData
end

-- This character's own rows. The catches counted before 3.8 have no character:
-- the first one to start takes them, once.
function Field:own()
    local core = self.core
    local authors, at = self:authors(true), core.platform:serverTime()
    if not authors or not at or not core.character then
        return nil
    end
    local own = authors[core.character]
    if sound(own) then
        return own
    end
    own = { epoch = at, seq = 0, rows = {}, sizes = {} }
    authors[core.character] = own
    local settings = core.settings
    if settings and not settings.fieldSeeded then
        settings.fieldSeeded = true
        for _, row in ipairs(type(settings.fishingCounts) == "table" and settings.fishingCounts or {}) do
            for item, amount in pairs(type(row) == "table" and type(row.items) == "table" and row.items or {}) do
                self:write("F", { row.zone, item, amount })
            end
        end
    end
    return own
end

--- Writes a row of this character and has it sent with the next broadcast.
function Field:write(kind, values)
    local own = valid(kind, values) and self:own()
    if not own or not put(own, kind, values) then
        return false
    end
    own.seq = own.seq + 1
    values.s = own.seq
    local now = self.core.platform:time()
    if now and not self.flushAt then
        self.flushAt = now + Field.flushDelay
    end
    self:touch()
    return true
end
