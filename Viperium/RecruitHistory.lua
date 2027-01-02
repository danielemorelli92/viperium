local _, addon = ...
local Wire, Service = addon.RecruitWire, addon.Recruiting
-- The campaigns that are over: how long, who took part and what came of them,
-- in numbers. Whoever took part last sends the summary to the guild leader, the
-- deputies and the addon administrator, who alone read it. No name of who
-- answered and did not come is in it.

local LIMIT = 60

local function identifier(row)
    return row.start .. ":" .. row.starter
end

function Service:past()
    return self:table("history") or {}
end

local function merge(self, row)
    local history = self:table("history", true)
    local key = identifier(row)
    local kept = history[key]
    if not kept then
        history[key] = row
        while addon.count(history) > LIMIT do
            local oldest
            for other, entry in pairs(history) do
                if not oldest or entry.start < history[oldest].start then
                    oldest = other
                end
            end
            history[oldest] = nil
        end
        return
    end
    kept.stop = math.max(kept.stop, row.stop)
    for map, count in pairs(row.maps) do
        kept.maps[map] = math.max(kept.maps[map] or 0, count)
    end
    for guid in pairs(row.joined) do
        kept.joined[guid] = true
    end
    for guid, person in pairs(row.people) do
        local before = kept.people[guid]
        if not before then
            kept.people[guid] = person
        else
            before.recruiter = before.recruiter or person.recruiter
            before.joined = math.min(before.joined, person.joined)
            for _, field in ipairs({ "left", "sent", "invited", "entered" }) do
                before[field] = math.max(before[field], person[field])
            end
            for index, value in ipairs(person.replies) do
                before.replies[index] = math.max(before.replies[index], value)
            end
        end
    end
end

-- Sent to who reads it, one by one: it waits for who is not in the game.
local function tell(self, row)
    local frames = addon.RecordWire.frames(Wire.packPast(row), Wire.maxParts)
    for guid in pairs(self.core.roster.members) do
        if guid ~= self.core.character and self:directs(guid) then
            self.outbox:enqueue(frames, guid, "past" .. identifier(row))
        end
    end
end

--- Keeps the summary of a campaign. `tells`: this client sends it.
function Service:archive(campaign, at, tells)
    local row = {
        start = campaign.start,
        starter = campaign.starter,
        stop = at,
        maps = campaign.maps,
        people = {},
        joined = {},
        solo = campaign.solo,
    }
    for guid, person in pairs(campaign.people) do
        row.people[guid] = {
            recruiter = person.recruiter == true,
            joined = person.joined,
            left = math.max(person.joined, person.left or at),
            sent = person.sent,
            replies = person.replies,
            invited = person.invited,
            entered = person.entered,
        }
    end
    for _, contact in pairs(self:contacts()) do
        if contact.state == "entered" and contact.member and contact.at >= campaign.start then
            row.joined[contact.member] = true
        end
    end
    if self:directs() then
        merge(self, row)
    elseif tells then
        -- Until the last of its contacts enters.
        self:data(true).ended = row
    end
    if tells then
        tell(self, row)
    end
end

--- Somebody invited in the campaign enters the guild after its end.
function Service:lateEntry(contact, at)
    for _, row in pairs({ self:data().ended, unpack(self:pastList()) }) do
        local person = row.people[self.core.character]
        if
            person
            and contact.at >= row.start
            and contact.at <= row.stop + 3600
            and at - row.stop < Service.keep
        then
            person.entered = person.entered + 1
            if not contact.counted then
                -- The invitation was after the end too.
                contact.counted, person.invited = true, person.invited + 1
            end
            row.joined[contact.member] = true
            tell(self, row)
            return
        end
    end
end

function Service:acceptPast(row)
    local at = self.core.platform:serverTime()
    if row and at and row.stop <= at + 300 and self:directs() then
        merge(self, row)
    end
end

--- The past campaigns, the last one first.
function Service:pastList()
    local list = {}
    for _, row in pairs(self:past()) do
        list[#list + 1] = row
    end
    table.sort(list, function(left, right)
        if left.start ~= right.start then
            return left.start > right.start
        end
        return left.starter < right.starter
    end)
    return list
end

--- The numbers of a campaign, on now or over: { recruiters, helpers, sent,
--- replies, versions = { ... }, invited, entered, stayed, zones = { { map,
--- sent }, ... } }. `stayed` is how many of who came are still in the guild.
function Service:totals(campaign)
    local result = {
        recruiters = 0,
        helpers = 0,
        sent = 0,
        replies = 0,
        versions = { 0, 0, 0, 0, 0 },
        invited = 0,
        entered = 0,
        zones = {},
    }
    for _, person in pairs(campaign.people) do
        local role = person.recruiter and "recruiters" or "helpers"
        result[role] = result[role] + 1
        result.sent = result.sent + person.sent
        result.invited = result.invited + person.invited
        result.entered = result.entered + person.entered
        for index, value in ipairs(person.replies) do
            result.versions[index] = result.versions[index] + value
            result.replies = result.replies + value
        end
    end
    for map, sent in pairs(campaign.maps) do
        result.zones[#result.zones + 1] = { map = map, sent = sent }
    end
    table.sort(result.zones, function(left, right)
        if left.sent ~= right.sent then
            return left.sent > right.sent
        end
        return left.map < right.map
    end)
    if campaign.joined and next(campaign.joined) then
        result.stayed = 0
        for guid in pairs(campaign.joined) do
            result.stayed = result.stayed + (self.core.roster.members[guid] and 1 or 0)
        end
    end
    return result
end

-- What became of who answered in a campaign ---------------------------------

-- Whether a contact came from this campaign, on now or over.
local function belongs(campaign, contact)
    return campaign.people[contact.from] ~= nil
        and contact.at >= campaign.start
        and contact.at <= (campaign.stop or math.huge)
end

local function outcome(self, contact, at)
    if contact.state == "entered" or contact.state == "refused" then
        return contact.state
    end
    local place = self:groupOf(contact, at)
    return place == "closed" and "silent" or place
end

--- A contact leaves the list after its seven days: the campaigns keep its outcome as a
--- number. Who was still to hear again never came.
function Service:keepOutcome(contact)
    if type(contact) ~= "table" or not contact.at or contact.dropped or contact.unkept then
        return
    end
    local key = outcome(self, contact, math.huge)
    key = key == "again" and "silent" or key
    for _, row in pairs(self:past()) do
        if key and belongs(row, contact) then
            row.outcomes = row.outcomes or {}
            row.outcomes[key] = (row.outcomes[key] or 0) + 1
        end
    end
end

--- How many of who answered are { entered, again, running, silent, refused, waiting },
--- as far as this client was told.
function Service:outcomes(campaign)
    local at, result = self.core.platform:serverTime() or 0, {}
    for _, key in ipairs({ "entered", "again", "running", "silent", "refused", "waiting" }) do
        result[key] = campaign.outcomes and campaign.outcomes[key] or 0
    end
    for _, contact in pairs(self:contacts()) do
        if not contact.dropped and not contact.unkept and belongs(campaign, contact) then
            local key = outcome(self, contact, at)
            result[key] = result[key] + 1
        end
    end
    return result
end

--- The people of a campaign, recruiters first, then by name.
function Service:pastPeople(campaign)
    local list, members = {}, self.core.roster.members
    for guid, person in pairs(campaign.people) do
        list[#list + 1] = { guid = guid, person = person, member = members[guid] }
    end
    table.sort(list, function(left, right)
        if left.person.recruiter ~= right.person.recruiter then
            return left.person.recruiter == true
        end
        return (left.member and left.member.nameKey or "~" .. left.guid)
            < (right.member and right.member.nameKey or "~" .. right.guid)
    end)
    return list
end
