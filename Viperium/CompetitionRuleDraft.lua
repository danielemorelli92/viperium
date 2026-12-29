local _, addon = ...
local L, Model = addon.L, addon.CompetitionModel
local Draft = {}
Draft.__index = Draft
addon.CompetitionRuleDraft = Draft

function Draft.new(core)
    return setmetatable(
        { core = core, creatures = {}, names = {}, requests = {}, pending = {}, nextRequest = 1 },
        Draft
    )
end

function Draft:reset(kind, template)
    self.drafts =
        { {}, {}, {}, { { id = 1, points = 1 } }, {}, { { id = Model.battlegroundRules.honor, points = 1 } } }
    self.names, self.requests, self.pending, self.nextRequest = {}, {}, {}, 1
    if template then
        local rules = {}
        for index, rule in ipairs(template) do
            rules[index] = { id = rule.id, points = rule.points }
        end
        self.drafts[kind] = rules
    end
end

function Draft:find(kind, id)
    for index, rule in ipairs(self.drafts[kind]) do
        if rule.id == id then
            return index, rule.points
        end
    end
end

function Draft:change(kind, id, points, remove)
    local rules = self.drafts[kind]
    local index = self:find(kind, id)
    if remove then
        if index then
            table.remove(rules, index)
        end
    elseif not addon.isInteger(points, 1, Model.maximumRulePoints) then
        return "lootPointsInvalid"
    elseif not index and #rules == Model.maximumRules then
        return "lootRulesLimit"
    else
        rules[index or #rules + 1] = { id = id, points = points }
    end
end

function Draft:itemName(id)
    local name = self.names[id]
    if not name then
        local platform = self.core.platform
        local items = platform.api.C_Item
        local native = items and platform:read(items.GetItemNameByID, id)
        name = addon.Profile.validText(native, 128) and native or false
        self.names[id] = name
        if not name and items and not self.requests[id] then
            self.requests[id] = true
            self.pending[#self.pending + 1] = id
        end
    end
    return addon.GameNames.item(name) or L.pickerUnknownItem
end

function Draft:itemInfoUpdated(id)
    if self.names[id] == false then
        self.names[id] = nil
        return true
    end
end

function Draft:name(kind, id, index)
    if kind <= 2 then
        return self:itemName(id)
    elseif kind == 3 then
        local known = not self.creatures[id] and self.core.fieldData:npc(id) or nil
        return addon.GameNames.npc(self.creatures[id] or known and known.name, true)
            or L.competitionCreatureUnknown
    elseif kind == 4 then
        return L.competitionDuelWin
    elseif kind == Model.battleground then
        return L.competitionBattlegroundRules[id] or L.competitionGenericRule:format(index or 1)
    end
    return L.competitionCustomRules[id] or L.competitionGenericRule:format(index or 1)
end

function Draft:catalogue(kind, zone, creatureDrops, selectedOnly, query)
    local keys, selected = {}, {}
    local rules = self.drafts[kind]
    for _, rule in ipairs(rules) do
        selected[rule.id] = rule.points
    end
    local candidates = {}
    if kind == 2 then
        candidates = addon.CompetitionLoot.candidates(self.core.settings, zone, rules, creatureDrops)
    else
        for _, rule in ipairs(rules) do
            candidates[#candidates + 1] = { id = rule.id, localLoot = true }
        end
        local fixed = (kind == 5 and L.competitionCustomRules)
            or (kind == Model.battleground and L.competitionBattlegroundRules)
        if fixed then
            for id in ipairs(fixed) do
                if not selected[id] then
                    candidates[#candidates + 1] = { id = id, localLoot = true }
                end
            end
        end
    end
    local rows = {}
    for index, entry in ipairs(candidates) do
        local points = selected[entry.id]
        if not selectedOnly or points then
            local name = self:name(kind, entry.id, index)
            local original = kind <= 2 and self.names[entry.id] or kind == 3 and self.creatures[entry.id]
            local key = addon.GameNames.searchKey(name, original)
            if (points or name ~= L.pickerUnknownItem) and key:find(query, 1, true) then
                entry.name, entry.points = name, points
                keys[entry.id] = key
                rows[#rows + 1] = entry
            end
        end
    end
    table.sort(rows, function(a, b)
        if (a.points ~= nil) ~= (b.points ~= nil) then
            return a.points ~= nil
        elseif a.localLoot ~= b.localLoot then
            return a.localLoot
        end
        return keys[a.id] < keys[b.id] or (keys[a.id] == keys[b.id] and a.id < b.id)
    end)
    return rows
end

function Draft:loading()
    return self.pending[self.nextRequest] ~= nil
end

function Draft:requestNames()
    local platform = self.core.platform
    local items = platform.api.C_Item
    local queued = self:loading()
    for _ = 1, 6 do
        local id = self.pending[self.nextRequest]
        if not id then
            break
        end
        self.nextRequest = self.nextRequest + 1
        if items and self.names[id] == false then
            platform:read(items.RequestLoadItemDataByID, id)
        end
    end
    return queued and not self:loading()
end
