local _, addon = ...
-- What each member of the player's party can take in the dungeon they are in.
-- The client cannot be trusted on the others: it calls missing a quest that is
-- in their journal, finished or out of their reach. So every client reads its
-- own journal and tells the guildmates of its party, by whisper, which quests
-- of the dungeon its character could accept now. DungeonShare.lua crosses the
-- answers with the player's journal.
--
-- One packet, sent when the list changes: "T|7067,7068", or "A|..." the first
-- time, which asks for the other's list too.
local Service = {
    prefix = "VIPERIUMQT1",
    -- Seconds between two readings of the journal.
    every = 4,
    limit = 30,
}
Service.__index = Service
addon.QuestShares = Service

local maximumID = 10000000

function Service.new(core)
    return setmetatable({ core = core, peers = {}, told = {} }, Service)
end

function Service:reset()
    self.peers, self.told, self.nextLook, self.text = {}, {}, nil, nil
end

function Service:start()
    if not self.registered then
        self.registered = self.core.platform:register(Service.prefix) or nil
    end
end

--- Whether a member said that they can take a quest now.
function Service:takes(guid, id)
    local list = self.peers[guid]
    return list ~= nil and list[id] == true
end

function Service.pack(ids)
    local text = ""
    for index = 1, math.min(#ids, Service.limit) do
        local longer = text .. (index > 1 and "," or "") .. ids[index]
        -- Two characters go to the kind.
        if #longer > addon.Wire.maxBytes - 2 then
            break
        end
        text = longer
    end
    return text
end

--- The kind and the set of a packet, or nil when it is not a valid one.
function Service.unpack(message)
    if type(message) ~= "string" or #message > addon.Wire.maxBytes then
        return nil
    end
    local kind, text = message:match("^([AT])|([%d,]*)$")
    if not kind then
        return nil
    end
    local list, count = {}, 0
    for value in text:gmatch("[^,]+") do
        local id = tonumber(value)
        count = count + 1
        if count > Service.limit or not addon.isInteger(id, 1, maximumID) then
            return nil
        end
        list[id] = true
    end
    return kind, list
end

function Service:receive(message, channel, sender)
    local kind, list = Service.unpack(message)
    if channel ~= "WHISPER" or not kind or not self.core.platform:inOwnGroup(sender) then
        return
    end
    self.peers[sender] = list
    if kind == "A" then
        self.told[sender] = nil
    end
end

-- The guildmates of the party who run a client that can answer.
local function mates(self)
    local core, list = self.core, {}
    local platform = core.platform
    local api = platform.api
    for index = 1, platform:read(api.IsInGroup) == true and 4 or 0 do
        local guid = platform:read(api.UnitGUID, "party" .. index)
        local known = type(guid) == "string"
            and guid ~= core.character
            and core.sync
            and core.sync.peers[guid]
        if known and core.roster.members[guid] then
            list[#list + 1] = guid
        end
    end
    return list
end

--- The player's own list as text; empty outside a dungeon.
function Service:own()
    local core = self.core
    local platform = core.platform
    local key = addon.DungeonLootModel.current(platform)
    local member = core.roster.members[core.character]
    local level = platform:read(platform.api.UnitLevel, "player")
    if not key or not addon.isInteger(level, 1, 100) then
        return ""
    end
    local faction = platform:read(platform.api.UnitFactionGroup, "player")
    local who = addon.DungeonPlan.character(platform, member, level, faction)
    return Service.pack(addon.DungeonPlan.takeable(platform, key, who))
end

--- Reads and sends, one whisper a turn. Returns whether something was sent.
function Service:tick(now, allowed)
    if not self.registered then
        return false
    end
    if now >= (self.nextLook or 0) then
        self.nextLook = now + Service.every
        self.waiting = mates(self)
        local here = {}
        for _, guid in ipairs(self.waiting) do
            here[guid] = true
        end
        -- Who left and comes back starts from the beginning.
        for _, held in ipairs({ self.peers, self.told }) do
            for guid in pairs(held) do
                if not here[guid] and not self.core.platform:inOwnGroup(guid) then
                    held[guid] = nil
                end
            end
        end
        self.text = #self.waiting > 0 and self:own() or nil
    end
    for _, guid in ipairs(allowed and self.text and self.waiting or {}) do
        local told = self.told[guid]
        -- Nothing to say to who never heard from this client.
        if told ~= self.text and (told or self.text ~= "") then
            local kind = self.peers[guid] and "T" or "A"
            local result = self.core:sendAddon(kind .. "|" .. self.text, guid, Service.prefix)
            if result == "sent" then
                self.told[guid] = self.text
            else
                -- The client is silent in some fights: again at the next turn.
                self.waiting = {}
            end
            return result ~= "dropped"
        end
    end
    return false
end
