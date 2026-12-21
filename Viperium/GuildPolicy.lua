local _, addon = ...
local Permissions, Wire = addon.Permissions, addon.Wire
local GuildPolicy = {}
GuildPolicy.__index = GuildPolicy
addon.GuildPolicy = GuildPolicy

function GuildPolicy.new(core)
    return setmetatable({ core = core, pending = {} }, GuildPolicy)
end

-- `master` is the effective record (administrator or legacy leader) and keeps
-- its name for the feature services that read it; `deputy` is a legacy
-- amendment and `admin` the stored administrator record.
function GuildPolicy:readRoster()
    self.master, self.deputy, self.admin = Permissions.current(self.core.guild, self.core.roster)
end

function GuildPolicy:invalidateRoster()
    self.master, self.deputy, self.admin = nil, nil, nil
end

function GuildPolicy:source()
    if self.admin then
        return "administrator"
    end
    return self.master and "legacy" or "defaults"
end

function GuildPolicy:caps()
    return self.deputy and self.deputy.caps or self.master and self.master.caps or Permissions.defaultCaps
end

function GuildPolicy:reset()
    self:invalidateRoster()
    self.pending = {}
end

function GuildPolicy:can(capability)
    return self.core:verified()
        and Permissions.can(self.core.roster, self.master, self.deputy, self.core.identity.guid, capability)
end

-- Access previews are confined to view code. Received and stored policy uses the native roster.
function GuildPolicy:displayCan(capability)
    local core = self.core
    local preview = addon.DebugRole and addon.DebugRole.get(core)
    return core:verified()
        and Permissions.can(core.roster, self.master, self.deputy, core.identity.guid, capability, preview)
end

-- 2.14 clients reject an administrator record, so the legacy DATA reply,
-- which reaches only them, never carries it.
function GuildPolicy:authoredPolicy(kind)
    local me = self.core.identity.guid
    if self.admin then
        if kind ~= "D" and self.admin.actor == me and Permissions.isAdministrator(self.core.roster, me) then
            return self.admin.raw
        end
        return nil
    end
    -- An upgraded leader still serves the legacy record it authored before.
    if self.master and self.master.actor == me then
        return self.master.raw
    end
    if self.deputy and self.deputy.actor == me then
        return self.deputy.raw
    end
end

function GuildPolicy:checkPending(now)
    for actor, candidate in pairs(self.pending) do
        if not now or candidate.expires <= now then
            self.pending[actor] = nil
        else
            local result = Permissions.apply(
                self.core.guild,
                self.core.roster,
                self.master,
                self.deputy,
                actor,
                candidate.operation,
                self.core.platform:serverTime()
            )
            if result ~= "waiting" then
                self.pending[actor] = nil
            end
            if result == "applied" then
                self:readRoster()
            end
        end
    end
end

function GuildPolicy:apply(actor, policy, now)
    if not self.core:verified() then
        return "rejected"
    end
    local result = Permissions.apply(
        self.core.guild,
        self.core.roster,
        self.master,
        self.deputy,
        actor,
        policy,
        self.core.platform:serverTime()
    )
    if result == "applied" then
        self:readRoster()
        if policy.kind == "M" then
            self:checkPending(now)
        end
    elseif result == "waiting" and now then
        local count = 0
        for guid, entry in pairs(self.pending) do
            if entry.expires <= now then
                self.pending[guid] = nil
            else
                count = count + 1
            end
        end
        if count < 8 and not self.pending[actor] then
            self.pending[actor] = { operation = policy, expires = now + 25 }
        end
    end
    return result
end

function GuildPolicy:manage()
    if self.core:verified() then
        return Permissions.canManage(self.core.roster, self.master, self.core.identity.guid)
    end
end

function GuildPolicy:role()
    if self.core:verified() then
        return (addon.DebugRole and addon.DebugRole.get(self.core))
            or Permissions.roleFor(self.core.roster, self.master, self.core.identity.guid)
    end
end

-- The administrator's first record starts from the policy currently in force.
function GuildPolicy:draft()
    if self:manage() ~= "administrator" then
        return nil
    end
    local mapping = Permissions.rankMapping(self.core.roster, self.master)
    local ranks = mapping and { unpack(mapping) } or { "-", "-", "-", "-", "-" }
    return {
        kind = "A",
        ranks = ranks,
        caps = "0" .. self:caps():sub(2),
        revision = (self.admin and self.admin.revision or 0) + 1,
    }
end

function GuildPolicy:commit(draft)
    local at, now = self.core.platform:serverTime(), self.core.platform:time()
    if not draft or not at or not now or not self:manage() then
        return "policyInvalid"
    end
    draft.at = at
    local operation = Wire.packPolicy(draft)
    if not operation or self:apply(self.core.identity.guid, operation, now) ~= "applied" then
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
            draft.caps = draft.caps:sub(1, i - 1) .. tostring(level) .. draft.caps:sub(i + 1)
            return self:commit(draft)
        end
    end
    return "policyInvalid"
end
