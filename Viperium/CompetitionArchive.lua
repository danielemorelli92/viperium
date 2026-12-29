local _, addon = ...
-- The outcomes of the past races: their list, and how those a member does not
-- have come from who organized them.
local Model, Codec = addon.CompetitionModel, addon.CompetitionWire
local Service = addon.Competitions

function Service:archives()
    local results = self.core.guild and self.core.guild.competitionResults
    if not self:ready() or type(results) ~= "table" then
        return {}
    end
    if self.history then
        return self.history
    end
    local rows = {}
    for key, result in pairs(results) do
        local owner = result.owner or key:match("^(Player%-%d+%-%x+):")
        local record = (self:data() or {})[key]
        local event = record and record.event
        local hidden = result.hidden
        if hidden == nil and event then
            hidden = event.hidden
        end
        if hidden == false or owner == self.core.character then
            rows[#rows + 1] = {
                key = key,
                result = result,
                title = result.title or (event and event.title),
                competitionKind = result.competitionKind or (event and event.kind),
                teams = result.teams or (event and event.teams) or 0,
            }
        end
    end
    table.sort(rows, function(a, b)
        return a.result.at > b.result.at or (a.result.at == b.result.at and a.key < b.key)
    end)
    self.history = rows
    return rows
end

function Service:touchArchive()
    local now = self.platform:time()
    if
        now
        and now >= self.nextArchiveProbe
        and self:ready()
        and self.transport:enqueue({ "Y" }, nil, false)
    then
        self.nextArchiveProbe = now + 15
    end
end

function Service:recoverArchive(recipient, now, at)
    if now < self.nextArchiveReply or #self.transport.queue >= 12 then
        return false
    end
    self.nextArchiveReply = now + 5
    local results = {}
    for _, item in ipairs(self:archives()) do
        local result = item.result
        if
            result.owner == self.core.character
            and result.hidden == false
            and (not self:get(item.key) or result.at < at - Model.retention)
        then
            results[#results + 1] = result
        end
    end
    local cursor = self.archiveCursor[recipient] or 1
    local index = math.min(cursor, math.max(1, #results))
    for current = index, math.min(index + 3, #results) do
        if not self.transport:enqueue(Codec.archive(results[current]), recipient) then
            return
        end
    end
    self.archiveCursor[recipient] = index + 4 <= #results and index + 4 or nil
end

-- Results of one organizer accepted from the archive.
Service.archiveLimit = 500

--- Takes the outcome of a past race from who organized it.
function Service:acceptArchive(row, actor)
    local guild = self.core.guild
    guild.competitionResults = guild.competitionResults or {}
    local live = (self:data() or {})[row.id]
    if guild.competitionResults[row.id] or (live and live.cancelled) then
        return false
    end
    local own = 0
    for _, result in pairs(guild.competitionResults) do
        own = own + (result.owner == actor and 1 or 0)
    end
    if own >= Service.archiveLimit then
        return false
    end
    row.packet = nil
    guild.competitionResults[row.id] = row
    addon.Finalizations.competition(self.core, row)
    self.history = nil
    self.core:notify("noticeCompetitionResult", false, row.title, row.id, "competitions", row.id, row.at)
    addon.Scaglie.notify(self.core)
    addon.AwardLog.touch(self.core)
    return true
end
