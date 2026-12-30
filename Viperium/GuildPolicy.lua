local _, addon = ...
local Permissions, Wire = addon.Permissions, addon.Wire
local GuildPolicy = {}
GuildPolicy.__index = GuildPolicy
addon.GuildPolicy = GuildPolicy

function GuildPolicy.new(core)
    return setmetatable({ core = core }, GuildPolicy)
end

-- `record` is the administrator's policy record in force, or nil while the
-- defaults apply.
function GuildPolicy:readRoster()
    self.record = Permissions.current(self.core.guild)
end

function GuildPolicy:invalidateRoster()
    self.record = nil
end

function GuildPolicy:source()
    return self.record and "administrator" or "defaults"
end

function GuildPolicy:caps()
    return self.record and Permissions.effective(self.record.caps) or Permissions.defaultCaps
end

function GuildPolicy:reset()
    self:invalidateRoster()
end

function GuildPolicy:can(capability)
    return self.core:verified()
        and Permissions.can(self.core.roster, self.record, self.core.identity.guid, capability)
end

-- Access previews are confined to view code. Received and stored policy uses the native roster.
function GuildPolicy:displayCan(capability)
    local core = self.core
    local preview = addon.DebugRole and addon.DebugRole.get(core)
    return core:verified()
        and Permissions.can(core.roster, self.record, core.identity.guid, capability, preview)
end

--- The same for the events of the whole guild (Permissions.moderates).
function GuildPolicy:displayModerates()
    local core = self.core
    local preview = addon.DebugRole and addon.DebugRole.get(core)
    return core:verified() and Permissions.moderates(core.roster, self.record, core.identity.guid, preview)
end

--- The same for races and tournaments (Permissions.managesRaces).
function GuildPolicy:displayManagesRaces()
    local core = self.core
    local preview = addon.DebugRole and addon.DebugRole.get(core)
    return core:verified() and Permissions.managesRaces(core.roster, self.record, core.identity.guid, preview)
end

--- The same for what is decided by hand (Permissions.adjusts).
function GuildPolicy:displayAdjusts()
    local core = self.core
    local preview = addon.DebugRole and addon.DebugRole.get(core)
    return core:verified() and Permissions.adjusts(core.roster, core.identity.guid, preview)
end

--- The same for the campaigns of the guild (Permissions.directs).
function GuildPolicy:displayDirects()
    local core = self.core
    local preview = addon.DebugRole and addon.DebugRole.get(core)
    return core:verified() and Permissions.directs(core.roster, self.record, core.identity.guid, preview)
end

-- Only the administrator sends its own record.
function GuildPolicy:authoredPolicy()
    local record, me = self.record, self.core.identity.guid
    if record and record.actor == me and Permissions.isAdministrator(self.core.roster, me) then
        return record.raw
    end
end

function GuildPolicy:apply(actor, policy)
    if not self.core:verified() then
        return "rejected"
    end
    local result =
        Permissions.apply(self.core.guild, self.core.roster, actor, policy, self.core.platform:serverTime())
    if result == "applied" then
        self:readRoster()
    end
    return result
end

function GuildPolicy:manage()
    if self.core:verified() then
        return Permissions.canManage(self.core.roster, self.core.identity.guid)
    end
end

function GuildPolicy:role()
    if self.core:verified() then
        return (addon.DebugRole and addon.DebugRole.get(self.core))
            or Permissions.roleFor(self.core.roster, self.record, self.core.identity.guid)
    end
end

-- The administrator's first record starts from the policy currently in force.
function GuildPolicy:draft()
    if self:manage() ~= "administrator" then
        return nil
    end
    local mapping = Permissions.rankMapping(self.core.roster, self.record)
    local ranks = mapping and { unpack(mapping) } or { "-", "-", "-", "-", "-" }
    return {
        kind = "A",
        ranks = ranks,
        caps = "0" .. self:caps():sub(2),
        revision = (self.record and self.record.revision or 0) + 1,
    }
end

function GuildPolicy:commit(draft)
    local at, now = self.core.platform:serverTime(), self.core.platform:time()
    if not draft or not at or not now or not self:manage() then
        return "policyInvalid"
    end
    draft.at = at
    -- From the time, so a new installation of the administrator comes after the old one.
    draft.revision = math.max(draft.revision, at)
    local operation = Wire.packPolicy(draft)
    if not operation or self:apply(self.core.identity.guid, operation) ~= "applied" then
        return "policyInvalid"
    end
    if self.core.sync then
        self.core.sync:announce(now)
    end
    return "policySaved"
end

function GuildPolicy:mapRank(role, order)
    local draft = self:draft()
    if not draft or not addon.isInteger(role, 2, 6) or not addon.isInteger(order, 0, 32) or order == 1 then
        return "policyInvalid"
    end
    local rank = self.core.roster.ranks[order]
    if order > 0 and not rank then
        return "policyInvalid"
    end
    local key = rank and rank.key or "-"
    for index, mapped in ipairs(draft.ranks) do
        if key ~= "-" and mapped == key and index ~= role - 1 then
            -- One native rank maps to one role; moving it clears the old slot.
            draft.ranks[index] = "-"
        end
    end
    draft.ranks[role - 1] = key
    return self:commit(draft)
end

function GuildPolicy:defaultRanks()
    local draft = self:draft()
    if not draft or not self.core.roster.automaticRanks then
        return "policyInvalid"
    end
    draft.ranks = { unpack(self.core.roster.automaticRanks) }
    return self:commit(draft)
end

function GuildPolicy:changeCapability(key, level)
    local draft = self:draft()
    if not draft or not addon.isInteger(level, 0, 6) then
        return "policyInvalid"
    end
    for i, capability in ipairs(Permissions.capabilities) do
        if capability.key == key and not capability.administrator then
            if level > (capability.ceiling or 6) then
                return "policyRacesReserved"
            end
            draft.caps = draft.caps:sub(1, i - 1) .. tostring(level) .. draft.caps:sub(i + 1)
            return self:commit(draft)
        end
    end
    return "policyInvalid"
end
