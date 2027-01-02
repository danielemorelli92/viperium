local _, addon = ...
-- What the player is told of the searches of the others: once for each, with the
-- reason when there is something to do there for this character. The answer that
-- a search waits for is in GroupOffers.
local Model, Groups = addon.SignalModel, addon.Groups

local notices = {
    questing = "noticeSignalQuesting",
    help = "noticeSignalHelp",
    dungeon = "noticeSignalDungeon",
    battleground = "noticeSignalBattleground",
}

-- The same notices when the player has something to do there (GroupNeeds).
local neededNotices = { help = "noticeSignalHelpNeeded", dungeon = "noticeSignalDungeonNeeded" }

-- How long a notice may wait for the recommendations still being read.
local needsPatience, needsRetry = 20, 3

-- The notice for a signal: everybody who fits it is told; who also needs
-- something there gets the important notice, with the reason. The third value
-- asks to wait for recommendations still being read.
function Groups:noticeFor(key, row, announce, at)
    local category = Model.category(row)
    local needed = neededNotices[category]
    if not needed or not Model.fitsLevel(row, self:level()) then
        return announce and notices[category]
    end
    local needs = self.needs:of(row, at)
    local since = self.waiting[key] or at
    self.waiting[key] = since
    if needs.pending and at < since + needsPatience then
        return nil, nil, true
    elseif needs.strong then
        return needed, addon.GroupNeeds.reason(needs)
    end
    return announce and notices[category]
end

--- The searches this character was already told about, with the time in which
--- each one ends.
function Groups:notified(at)
    local core, me = self.core, self.core.character
    local localState = core.settings and core.settings.signalNotices
    if type(localState) ~= "table" then
        localState = {}
        core.settings.signalNotices = localState
    end
    if type(localState[me]) ~= "table" then
        localState[me] = {}
    end
    local notified = localState[me]
    for key, expiry in pairs(notified) do
        if type(expiry) ~= "number" or expiry <= at then
            notified[key] = nil
        end
    end
    return notified
end

--- Tells the player about a search, or looks again soon when the reasons for it
--- are still being read.
function Groups:tell(key, row, level, notified, at)
    local _, _, announce = Model.relevance(row, level, self:contextOf(row, at))
    local notice, reason, wait = self:noticeFor(key, row, announce, at)
    if wait then
        local now = self.platform:time()
        self.nextScan = now and math.min(self.nextScan or now + needsRetry, now + needsRetry)
        return
    elseif not notice or not self:hasPlace(key, row) then
        -- A place may come free later: it is looked at again.
        return
    end
    self.waiting[key] = nil
    notified[key] = Model.expires(row)
    local member = self.core.roster.members[row.owner]
    local subject = (member.target or addon.L.none) .. " · " .. self:label(row)
    if row.start > 0 then
        subject = subject .. " · " .. self:timing(row, at)
    end
    if reason then
        subject = subject .. " · " .. reason
    end
    -- The same search started again is written in the center and no more.
    local again = Model.joinable(row) and not self:remember(key, row, notice, at)
    self.core:notify(notice, again, subject, key, "groups", key, at)
end
