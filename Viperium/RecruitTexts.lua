local _, addon = ...
local Wire, Service = addon.RecruitWire, addon.Recruiting
-- The texts of the campaigns, the two phrases for who answers and the waits.
-- Each change is a record of its own, with who made it and when: the last one
-- of a key is in force, the others are the register (owner, 2026-12-29).
--
-- The guild leader, the deputies and the addon administrator write the texts;
-- the waits belong to the leader and the administrator. A change is accepted
-- from its author, or from another of them who passes it on.

-- Changes kept besides those in force.
local LIMIT = 60
-- Seconds before the same member is answered again.
local PAUSE = 120
-- Room for the first name of a newcomer: twelve letters, also with accents.
local LONGEST = ("x"):rep(24)

local function allowed(self, key, guid)
    local roster = self.core.roster
    if key == "w" then
        return addon.Permissions.adjusts(roster, guid)
    end
    return self:directs(guid)
end

function Service:resetTexts()
    self.stampCache, self.answered, self.answers, self.helloAt = nil, {}, {}, nil
end

local function sorted(edits)
    table.sort(edits, function(left, right)
        if left.at ~= right.at then
            return left.at < right.at
        elseif left.key ~= right.key then
            return left.key < right.key
        end
        return left.actor < right.actor
    end)
end

--- Every change kept, the oldest first.
function Service:edits()
    return self:table("edits") or {}
end

-- The change in force for each key.
local function current(self)
    local result = {}
    for _, edit in ipairs(self:edits()) do
        result[edit.key] = edit
    end
    return result
end

local function digest(edits)
    local parts = {}
    for index, edit in ipairs(edits) do
        parts[index] = ("%s:%d:%s"):format(edit.key, edit.at, edit.actor)
    end
    return addon.sha256(table.concat(parts, "|")):sub(1, 6)
end

--- What is in force, in six letters: members with the same letters have the
--- same texts. The second is of the whole register.
function Service:stamp()
    if not self.stampCache then
        local inForce, list = current(self), {}
        for _, key in ipairs(Wire.keys) do
            list[#list + 1] = inForce[key]
        end
        self.stampCache = { digest(list), digest(self:edits()) }
    end
    return self.stampCache[1], self.stampCache[2]
end

-- The guild's name and its size are never written in a text of the addon: the
-- client gives them.
local function render(self, text, newcomer)
    local core = self.core
    local size = core.roster and core.roster.size or 0
    local name = core.identity and core.identity.name and addon.trim(core.identity.name) or ""
    return (
        text:gsub("{(%a+)}", function(word)
            if word == "gilda" then
                return (name:gsub("|", ""))
            elseif word == "membri" then
                return tostring(size >= 20 and size - size % 10 or size)
            elseif word == "nome" then
                return newcomer
            end
        end)
    )
end

--- A text as it is kept: { text, at, actor }. Defaults have no author.
function Service:entry(key)
    local edit = current(self)[key]
    return edit or { key = key, text = addon.L.recruit.defaults[key] or "" }
end

--- The texts to send, { version, text }, empty ones left out.
function Service:texts()
    local result, inForce = {}, current(self)
    for version = 1, Wire.versions do
        local key = tostring(version)
        local text = render(self, inForce[key] and inForce[key].text or addon.L.recruit.defaults[key] or "")
        if text ~= "" and #text <= Wire.maxText then
            result[#result + 1] = { version = version, text = text }
        end
    end
    return result
end

--- The phrase for who is handed over ("h") or is in another guild ("g"), the welcome
--- in the chat of the guild ("b") and by whisper ("d"). `name` is who it is for.
function Service:phrase(key, name)
    return render(self, self:entry(key).text, name and name:match("^%S+"):gsub("|", "") or nil)
end

function Service:waits()
    return Wire.waits(self:entry("w").text)
end

--- How many bytes a text takes in the chat.
function Service:length(text)
    return #render(self, text, LONGEST)
end

local function insert(self, edit)
    local edits = self:table("edits", true)
    for _, other in ipairs(edits) do
        if other.key == edit.key and other.at == edit.at and other.actor == edit.actor then
            return false
        end
    end
    edits[#edits + 1] = edit
    sorted(edits)
    if #edits > LIMIT then
        local inForce = current(self)
        for index, other in ipairs(edits) do
            if inForce[other.key] ~= other then
                table.remove(edits, index)
                break
            end
        end
    end
    self.stampCache = nil
    return true
end

--- Saves what changed in `values`, by key, for the whole guild. Returns the
--- status to show.
function Service:save(values)
    local core = self.core
    local at, actor = core.platform:serverTime(), core.character
    if not self.registered or not at or not core:transportReady() then
        return "unavailable"
    end
    local changed, left = {}, 0
    for _, key in ipairs(Wire.keys) do
        local before = self:entry(key).text
        local text = values[key] and addon.trim(values[key]) or before
        if text ~= before then
            if not allowed(self, key, actor) then
                return "recruitDenied"
            elseif not Wire.allows(key, text) or self:length(text) > Wire.maxText then
                return "recruitTextInvalid"
            end
            changed[#changed + 1] = { key = key, text = text, actor = actor, at = at }
        end
        if key:find("%d") and text ~= "" then
            left = left + 1
        end
    end
    if left == 0 then
        return "recruitNoText"
    end
    for _, edit in ipairs(changed) do
        local previous = current(self)[edit.key]
        edit.at = math.max(at, previous and previous.at + 1 or 0)
        insert(self, edit)
        self.outbox:enqueue(
            addon.RecordWire.frames(Wire.packEdit(edit), Wire.maxParts),
            nil,
            ("edit%s:%d"):format(edit.key, edit.at)
        )
    end
    if #changed > 0 and self:active() then
        self:announce(core.platform:time() + 5)
    end
    return #changed > 0 and "recruitSaved" or "recruitUnchanged"
end

function Service:acceptEdit(edit, sender)
    local at = self.core.platform:serverTime()
    if not edit or not at or edit.at > at + 300 then
        return false
    elseif
        edit.actor ~= sender and not self:directs(sender)
        or edit.actor == sender and not allowed(self, edit.key, sender)
    then
        return false
    elseif edit.key == "w" and not addon.Permissions.adjusts(self.core.roster, edit.actor) then
        return false
    end
    return insert(self, edit)
end

--- The register, the last change first: { at, actor, key, before, after }.
function Service:register()
    local result, before = {}, {}
    for _, edit in ipairs(self:edits()) do
        table.insert(result, 1, {
            at = edit.at,
            actor = edit.actor,
            key = edit.key,
            before = before[edit.key] or addon.L.recruit.defaults[edit.key] or "",
            after = edit.text,
        })
        before[edit.key] = edit.text
    end
    return result
end

-- Who has something else asks, or is noticed by its stamp ------------------

function Service:startTexts(now)
    if self:directs() then
        self.helloAt = now + self.core.platform:probeDelay(#self:edits() > 0)
    end
end

-- The first by name of those who write the texts and run the addon now, so
-- that one alone answers. `except` is who asks.
local function firstEditor(self, except)
    local core, first = self.core, nil
    local peers = core.sync and core.sync.peers or {}
    for guid, member in pairs(core.roster.members) do
        local here = guid == core.character or peers[guid] and not addon.RosterReader.away(member)
        if here and guid ~= except and self:directs(guid) and (not first or guid < first) then
            first = guid
        end
    end
    return first
end

local function answer(self, guid, whole, now)
    local last = self.answered[guid]
    if last and now - last < PAUSE then
        return
    end
    self.answered[guid] = now
    self.answers[#self.answers + 1] = { guid = guid, whole = whole, at = now + self.core.platform.jitter() }
end

--- A member who takes part has other texts: one of who writes them sends its own.
function Service:heardStamp(sender, stamp, now)
    if stamp ~= self:stamp() and self:directs() and firstEditor(self, sender) == self.core.character then
        answer(self, sender, self:directs(sender), now)
    end
end

--- Another of who writes the texts came online: both send what they have, when
--- it is not the same.
function Service:heardHello(sender, stamp, now)
    local _, own = self:stamp()
    if stamp == own or not self:directs(sender) or not self:directs() then
        return
    end
    answer(self, sender, true, now)
end

function Service:tickTexts(now)
    if self.helloAt and now >= self.helloAt then
        self.helloAt = nil
        local _, whole = self:stamp()
        self:whisper(Wire.hello(whole))
    end
    local next = self.answers[1]
    if next and now >= next.at then
        table.remove(self.answers, 1)
        if next.greets then
            self:whisper(Wire.hello(select(2, self:stamp())), next.guid)
            return
        end
        local inForce = current(self)
        for _, edit in ipairs(self:edits()) do
            if next.whole or inForce[edit.key] == edit then
                self.outbox:enqueue(
                    addon.RecordWire.frames(Wire.packEdit(edit), Wire.maxParts),
                    next.guid,
                    ("edit%s:%d"):format(edit.key, edit.at)
                )
            end
        end
        -- Whoever answers a greeting greets too, once: the other may have more.
        if next.whole and not self.greeted then
            self.greeted = true
            self.answers[#self.answers + 1] = { guid = next.guid, greets = true, at = now + 40 }
        end
    end
end
