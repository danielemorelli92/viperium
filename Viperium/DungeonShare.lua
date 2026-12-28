local _, addon = ...
-- "Da condividere": inside a dungeon, the journal quests of that dungeon that
-- someone of the party can still take from the player. The client tells whether
-- a quest can be shared and who has it, not who finished it already: each
-- player is proposed once for each quest, until it is shared or the card is
-- closed. DungeonShareCard.lua shows them; only a click shares.
local Share = {
    -- Seconds between two readings of the journal and of the party.
    every = 3,
    -- Seconds left to the others to answer before they are no longer proposed.
    answer = 30,
}
Share.__index = Share
addon.DungeonShare = Share

local Catalog, Catalogue, Model = addon.NameCatalog, addon.DungeonCatalogue, addon.DungeonLootModel

function Share.new(ui)
    return setmetatable({ ui = ui, core = ui.core, settled = {}, sent = {} }, Share)
end

local function contains(list, value)
    for _, entry in ipairs(list) do
        if entry == value then
            return true
        end
    end
    return false
end

--- Whether a journal quest is done in the dungeon `key`, or in another part
--- of the same instance. `header` is its section in the journal, for the
--- quests the data does not know.
function Share.belongs(key, id, header)
    local quest = Catalogue.quest(id)
    local step = quest or addon.DungeonData.steps[id]
    if not step then
        local title = header and Catalog.key(header)
        for _, name in ipairs(title and Catalogue.names(key) or {}) do
            if Catalog.key(name) == title then
                return true
            end
        end
        return false
    end
    local places = quest and quest.objective and quest.dungeons or { step.within }
    for _, place in ipairs(places) do
        if place == key or Model.together(place, key) then
            return true
        end
    end
    return false
end

--- Whether a member { level, class, race } may take a quest. What is not
--- known never excludes.
function Share.fits(id, member)
    local quest = Catalogue.quest(id) or addon.DungeonData.steps[id]
    if not quest then
        return true
    end
    return not (
        member.level and quest.minimum and member.level < quest.minimum
        or member.level and quest.maximum and member.level > quest.maximum
        or member.class and quest.class and member.class ~= quest.class
        or member.race and quest.races and not contains(quest.races, member.race)
    )
end

-- UnitClass and UnitRace give the number as their third value.
local function third(platform, method, unit)
    local value = platform:read(function()
        return (select(3, method(unit)))
    end)
    return addon.isInteger(value, 1, 1000) and value or nil
end

--- Who is in the party and close enough to receive a quest. In a raid group
--- these are the members of the player's own party.
function Share.members(platform)
    local api, list = platform.api, {}
    for index = 1, platform:read(api.IsInGroup) == true and 4 or 0 do
        local unit = "party" .. index
        local guid = platform:read(api.UnitExists, unit) == true and platform:read(api.UnitGUID, unit)
        local name = guid and platform:read(api.UnitName, unit)
        if
            type(guid) == "string"
            and addon.Profile.validText(name, 60)
            and platform:read(api.UnitIsConnected, unit) ~= false
            and platform:read(api.UnitIsVisible, unit) ~= false
        then
            local level = platform:read(api.UnitLevel, unit)
            list[#list + 1] = {
                unit = unit,
                guid = guid,
                name = name,
                level = addon.isInteger(level, 1, 100) and level or nil,
                class = third(platform, api.UnitClass, unit),
                race = third(platform, api.UnitRace, unit),
            }
        end
    end
    return list
end

--- The quests to share in the dungeon `key`: { id, name, to = members }, the
--- ones more members can take first. `settled` has the pairs, as "guid id",
--- not to propose again.
function Share.rows(platform, key, settled)
    local members, rows = Share.members(platform), {}
    local log = platform.api.C_QuestLog
    if #members == 0 or not log then
        return rows
    end
    for _, quest in ipairs(Catalog.quests(platform) or {}) do
        local id = quest.id
        if Share.belongs(key, id, quest.detail) and platform:read(log.IsPushableQuest, id) == true then
            local to = {}
            for _, member in ipairs(members) do
                if
                    not settled[member.guid .. " " .. id]
                    and Share.fits(id, member)
                    and platform:read(log.IsUnitOnQuest, member.unit, id) == false
                then
                    to[#to + 1] = member
                end
            end
            if #to > 0 then
                rows[#rows + 1] = { id = id, name = quest.name, to = to }
            end
        end
    end
    table.sort(rows, function(a, b)
        return #a.to > #b.to or #a.to == #b.to and a.id < b.id
    end)
    return rows
end

--- Whether the client lets the addon share. Without it the card only tells.
function Share.able(platform)
    local api = platform.api
    local log = api.C_QuestLog
    return type(api.QuestLogPushQuest) == "function"
        and log ~= nil
        and type(log.SetSelectedQuest) == "function"
end

--- Shares a quest as the button of the journal does. False when the client
--- has no way to.
function Share.push(platform, id)
    local api = platform.api
    local log = api.C_QuestLog
    if not Share.able(platform) then
        return false
    end
    -- The journal keeps the quest the player was reading.
    local reading = platform:read(log.GetSelectedQuest)
    local ok = pcall(log.SetSelectedQuest, id) and pcall(api.QuestLogPushQuest)
    if addon.isInteger(reading, 1, 10000000) then
        pcall(log.SetSelectedQuest, reading)
    end
    return ok
end

function Share:settle(row)
    for _, member in ipairs(row.to) do
        self.settled[member.guid .. " " .. row.id] = true
    end
end

--- The button of a quest.
function Share:send(row)
    if self.sent[row.id] or not Share.push(self.core.platform, row.id) then
        return
    end
    self.sent[row.id] = { at = self.core.platform:time() or 0, row = row }
    self:show()
end

--- The cross: who is shown now is not proposed again for these quests.
function Share:dismiss()
    for _, row in ipairs(self.offers or {}) do
        self:settle(row)
    end
    self:close()
end

function Share:close()
    self.offers = nil
    if self.card then
        self.card:close()
    end
end

--- Between two rehearsals: nothing shown, nobody proposed, no reading until a
--- rehearsal asks for it.
function Share:rest()
    self:close()
    self.core, self.idle = self.ui.core, true
    self.settled, self.sent = {}, {}
end

function Share:show()
    self.card = self.card or addon.DungeonShareCard.new(self.ui, self)
    self.card:open(self.key, self.offers, self.sent)
end

--- Reads the journal and the party and shows what is left to share.
function Share:look(now)
    local core = self.core
    local platform = core.platform
    local settings = core.settings
    local key = not (settings and settings.dungeonShare == false)
        and platform:read(platform.api.IsInGroup) == true
        and Model.current(platform)
    if not key then
        self.sent = {}
        return self:close()
    end
    for id, sent in pairs(self.sent) do
        if now - sent.at >= Share.answer then
            self:settle(sent.row)
            self.sent[id] = nil
        end
    end
    local rows = Share.rows(platform, key, self.settled)
    if #rows == 0 then
        return self:close()
    end
    local before = self.offers ~= nil
    -- It never comes up in the middle of a fight.
    if not before and platform:inCombat() then
        return
    end
    self.key, self.offers = key, rows
    self:show()
    if not before then
        addon.NoticeCard.sound(core)
    end
end

--- Every half second while Viperium runs.
function Share:tick()
    local now = not self.idle and self.core:ready() and self.core.platform:time()
    if not now or self.at and now >= self.at and now - self.at < Share.every then
        return
    end
    self.at = now
    self:look(now)
end
