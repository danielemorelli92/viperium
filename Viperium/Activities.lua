local _, addon = ...
local Catalog, Reader, Signals = addon.NameCatalog, addon.ActivityReader, addon.SignalReader
local Service = {}
Service.__index = Service
addon.Activities = Service

function Service.new(core)
    return setmetatable({ core = core }, Service)
end

function Service:reset()
    self.result, self.job, self.nextRead, self.dungeons = nil, nil, nil, nil
    self.questRequests, self.items = {}, nil
end

function Service:invalidate()
    local now = self.core.platform:time()
    if now then
        self.nextRead = math.min(self.nextRead or now + 1, now + 1)
    end
end

function Service:questChanged(id)
    if self.questRequests and self.questRequests[id] then
        self:invalidate()
    end
end

function Service:itemChanged(id)
    if self.items and self.items[id] then
        self:invalidate()
    end
end

local function better(a, b)
    if a.priority ~= b.priority then
        return a.priority > b.priority
    elseif a.xp ~= b.xp then
        return (a.xp or 0) > (b.xp or 0)
    elseif a.name ~= b.name then
        return a.name < b.name
    elseif a.kind ~= b.kind then
        return a.kind < b.kind
    end
    return a.id < b.id
end

local function bestReward(service, quest, measure, step)
    local best
    for _, kind in ipairs({ "reward", "choice" }) do
        for _, item in ipairs(Reader.rewards(service.core.platform, quest, kind)) do
            local comparison, name = measure(item)
            if
                comparison
                and comparison.delta > 0
                and name
                and (not best or comparison.delta > best.delta)
            then
                best = {
                    name = name,
                    delta = comparison.delta,
                    slot = comparison.slot,
                    choice = kind == "choice",
                    partial = comparison.partial,
                }
            end
            step()
        end
    end
    return best
end

function Service:scan(member, level, now)
    local core, items = self.core, {}
    local platform = core.platform
    local api, log = platform.api, platform.api.C_QuestLog
    self.items = items
    local journal = Catalog.quests(platform)
    local result = { quests = {}, dungeons = {}, all = {}, hasJournal = journal ~= nil }
    local remaining = 6
    local function step()
        remaining = remaining - 1
        if remaining == 0 then
            remaining = 6
            coroutine.yield()
        end
    end
    local activityCache = self.dungeons
    if not activityCache or activityCache.level ~= level or now >= activityCache.expires then
        local activities = Signals.dungeons(platform, level, false)
        activityCache = { level = level, rows = activities, expires = now + (activities and 300 or 15) }
        self.dungeons = activityCache
    end
    result.hasDungeons = activityCache.rows ~= nil
    local match = Signals.dungeonMatcher(platform, activityCache.rows or {})
    local zoneID = Signals.zone(platform)
    local zone = zoneID > 0 and Catalog.zoneName(platform, zoneID)
    local zoneKey = zone and Catalog.key(zone)
    local xpMax = platform:read(api.UnitXPMax, "player")
    local loadout, comparisons = nil, {}
    local function measure(item)
        items[item] = true
        if comparisons[item] == nil then
            if loadout == nil then
                loadout = core.upgrades:loadout(member) or false
            end
            local comparison, _, candidate = core.upgrades:measure(item, loadout)
            local name = candidate and candidate.name
            comparisons[item] = comparison and name and { comparison, name } or false
        end
        local cached = comparisons[item]
        if cached then
            return cached[1], cached[2]
        end
    end

    local byDungeon = {}
    local requests = {}
    for _, quest in ipairs(journal or {}) do
        local id = quest.id
        local ready = platform:read(log.ReadyForTurnIn, id) == true
        local xp, reward, unlock, alreadyKnown
        if platform:read(api.HaveQuestRewardData, id) == false then
            local requested = self.questRequests[id]
            if not requested or requested <= now - 60 then
                requested, self.questRequests[id] = now, now
                platform:read(log.RequestLoadQuestByID, id)
            end
            requests[id] = requested
        else
            xp = xpMax ~= 0 and platform:read(api.GetQuestLogRewardXP, id) or nil
            xp = addon.isInteger(xp, 1, 10000000) and xp or nil
            reward = bestReward(self, id, measure, step)
            unlock, alreadyKnown = Reader.unlock(platform, id)
        end
        local class = Reader.isClassQuest(platform, id, member.classID)
        local dungeon = not ready and match(id, quest.detail) or nil
        local chain, futureUnlock
        if not dungeon and not unlock then
            chain, futureUnlock = Reader.chainTarget(platform, id, match)
        end
        if dungeon then
            local rows = byDungeon[dungeon.id] or {}
            byDungeon[dungeon.id] = rows
            rows[#rows + 1] = { name = quest.name, reward = reward }
        end
        if
            ready
            or xp
            or reward
            or unlock
            or futureUnlock
            or chain
            or (class and not alreadyKnown)
            or dungeon
        then
            local nearby = zoneKey ~= nil and Catalog.key(quest.detail) == zoneKey
            local priority = (
                unlock and 88
                or futureUnlock and 78
                or ready and 58
                or reward and 44
                or chain and 38
                or class and 34
                or dungeon and 24
                or 10
            )
            priority = priority + (nearby and 6 or 0) + (reward and math.min(8, reward.delta) or 0)
            if xp and addon.isInteger(xpMax, 1, 10000000) then
                priority = priority + math.min(12, 100 * xp / xpMax)
            end
            result.quests[#result.quests + 1] = {
                id = id,
                name = quest.name,
                kind = "quest",
                area = quest.detail,
                ready = ready,
                xp = xp,
                class = class,
                reward = reward,
                unlock = unlock,
                futureUnlock = futureUnlock,
                dungeon = dungeon or chain,
                chain = chain ~= nil and not dungeon,
                priority = priority,
            }
        end
        step()
    end
    self.questRequests = requests
    for _, activity in ipairs(activityCache.rows or {}) do
        local quests = byDungeon[activity.id] or {}
        local count, best = #quests, nil
        for _, quest in ipairs(quests) do
            if quest.reward and (not best or quest.reward.delta > best.delta) then
                best = quest.reward
            end
        end
        result.dungeons[#result.dungeons + 1] = {
            id = activity.id,
            name = activity.name,
            kind = "dungeon",
            activity = activity,
            quests = quests,
            reward = best,
            priority = (count > 0 and 28 + math.min(32, count * 8) or 4)
                + (best and math.min(10, best.delta) or 0)
                - math.abs(level - (activity.low + activity.high) / 2) / 10,
        }
        step()
    end
    for _, rows in ipairs({ result.quests, result.dungeons }) do
        table.sort(rows, better)
        for _, row in ipairs(rows) do
            result.all[#result.all + 1] = row
        end
    end
    table.sort(result.all, better)
    self.result = result
end

function Service:snapshot()
    local core, now = self.core, self.core.platform:time()
    if not now or not core:ready() then
        return nil, false
    end
    local guid = core.character
    local member = guid and core.roster.members[guid]
    local level = core.groups:level()
    if not member or not addon.SignalModel.level(level) then
        return nil, false
    end
    if self.owner ~= guid or self.level ~= level then
        self:reset()
        self.owner, self.level = guid, level
    end
    if not self.job and (not self.nextRead or now >= self.nextRead) then
        self.nextRead = now + (self.result and 60 or 15)
        self.job = coroutine.create(function()
            self:scan(member, level, now)
        end)
    end
    if self.job and self.lastStep ~= now then
        self.lastStep = now
        local ok, issue = coroutine.resume(self.job)
        if not ok or coroutine.status(self.job) == "dead" then
            self.job = nil
            if not ok then
                self.result = nil
                self.nextRead = now + 15
                if addon.DebugLog then
                    addon.DebugLog.capture(issue, true)
                end
            end
        end
    end
    return self.result, self.job ~= nil
end
