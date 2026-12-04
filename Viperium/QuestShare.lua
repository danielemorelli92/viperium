local _, addon = ...
local QuestShare = {}
QuestShare.__index = QuestShare
addon.QuestShare = QuestShare

local validity, refresh, session = 300, 120, 1800

function QuestShare.parse(text)
    if type(text) ~= "string" or #text > 512 then
        return nil
    end
    local ids, seen = {}, {}
    text =
        addon.trim(text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|Hquest:(%d+):[^|]*|h.-|h", "%1"))
    if text == "" then
        return ids
    end
    if not text:match("^%d[%d%s,]*$") then
        return nil
    end
    for raw in text:gmatch("%d+") do
        local id = tonumber(raw)
        if not addon.Profile.id(id) then
            return nil
        end
        if not seen[id] then
            if #ids >= 3 then
                return nil
            end
            ids[#ids + 1], seen[id] = id, true
        end
    end
    table.sort(ids)
    return ids
end

function QuestShare.new(groups)
    return setmetatable({ groups = groups, shared = {}, nextAt = 0 }, QuestShare)
end

function QuestShare:activeIDs(ids)
    local platform = self.groups.platform
    local api = platform.api.C_QuestLog
    local active = {}
    for _, id in ipairs(ids) do
        if api and platform:read(api.IsOnQuest, id) == true then
            active[#active + 1] = id
        end
    end
    return active
end

function QuestShare:select(text)
    return self:selectIDs(QuestShare.parse(text))
end

function QuestShare:selectIDs(ids)
    local at = self.groups.platform:serverTime()
    if not at or not self.groups.core:transportReady() or not self.groups.transport then
        return "unavailable"
    end
    if type(ids) ~= "table" or #ids == 0 or #ids > 3 then
        return "groupQuestShareInvalid"
    end
    local seen = {}
    for _, id in ipairs(ids) do
        if not addon.Profile.id(id) or seen[id] then
            return "groupQuestShareInvalid"
        end
        seen[id] = true
    end
    if #self:activeIDs(ids) ~= #ids then
        return "groupQuestShareInvalid"
    end
    self.ids, self.expires, self.nextAt = { unpack(ids) }, at + session, at
    table.sort(self.ids)
    self.matchReported = nil
    return "groupQuestShareOn"
end

function QuestShare:stop()
    self.ids, self.expires, self.nextAt = nil, nil, 0
    return "groupQuestShareOff"
end

function QuestShare:tick(at)
    if at >= (self.cleanupAt or 0) then
        self.cleanupAt = at + refresh
        for guid, row in pairs(self.shared) do
            if row.stamp + validity <= at or not self.groups.core.roster.members[guid] then
                self.shared[guid] = nil
            end
        end
    end
    if at < self.nextAt or not (self.ids or self.announced) then
        return
    end
    if self.ids then
        self.ids = at < self.expires and self:activeIDs(self.ids) or nil
        if self.ids and #self.ids == 0 then
            self.ids = nil
        end
    end
    if self.lastChange and at <= self.lastChange then
        return
    end
    local ids = self.ids and table.concat(self.ids, ",") or ""
    if self.groups.transport:enqueue({ "Q|" .. at .. "|" .. ids }, nil, false) then
        self.announced, self.lastChange = self.ids ~= nil, at
        self.nextAt = self.ids and math.min(self.expires, at + refresh) or at + refresh
    else
        self.nextAt = at + 5
    end
end

function QuestShare:receive(text, sender, at)
    if type(text) ~= "string" or #text > 48 then
        return
    end
    local stamp, ids = text:match("^Q|(%d+)|([%d,]*)$")
    stamp = tonumber(stamp)
    if not addon.isInteger(stamp, math.max(1, at - validity + 1), at + 30) then
        return
    end
    local previous = self.shared[sender]
    if previous and stamp <= previous.stamp then
        return
    end
    local selected = QuestShare.parse(ids)
    if selected and table.concat(selected, ",") == ids then
        self.shared[sender] = { stamp = stamp, ids = selected }
    end
end

function QuestShare:matches(at)
    local rows = {}
    if not (self.ids and at and at < self.expires) then
        return rows
    end
    local own = {}
    for _, id in ipairs(self:activeIDs(self.ids)) do
        own[id] = true
    end
    local roster = self.groups.core.roster.members
    for guid, share in pairs(self.shared) do
        local member = roster[guid]
        if not member or share.stamp + validity <= at then
            self.shared[guid] = nil
        elseif member.presence == "memberStatusOnline" then
            for _, id in ipairs(share.ids) do
                if own[id] then
                    rows[#rows + 1] = { quest = id, member = member }
                end
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.quest ~= b.quest then
            return a.quest < b.quest
        end
        return a.member.nameKey < b.member.nameKey
    end)
    if #rows > 0 and not self.matchReported and addon.DebugLog then
        self.matchReported = true
        addon.DebugLog.event("quest_share_match")
    end
    return rows
end
