local _, addon = ...
local Permissions, Wire = addon.Permissions, addon.Wire
local GuildPolicy = {}
GuildPolicy.__index = GuildPolicy
addon.GuildPolicy = GuildPolicy

function GuildPolicy.new(core)
    return setmetatable({ core = core, pending = {} }, GuildPolicy)
end

function GuildPolicy:readRoster()
    self.master, self.deputy = Permissions.current(self.core.guild, self.core.roster)
end

function GuildPolicy:invalidateRoster()
    self.master, self.deputy = nil, nil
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

function GuildPolicy:authoredPolicy()
    local me = self.core.identity.guid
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

function GuildPolicy:masterDraft()
    if self:manage() ~= "master" then
        return nil
    end
    local mapping = Permissions.rankMapping(self.core.roster, self.master)
    local ranks = mapping and { unpack(mapping) } or { "-", "-", "-", "-", "-" }
    return {
        kind = "M",
        ranks = ranks,
        delegate = self.master and self.master.delegate,
        caps = self.master and self.master.caps or Permissions.defaultCaps,
        revision = (self.master and self.master.revision or 0) + 1,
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
    local draft = self:masterDraft()
    if not draft or not addon.isInteger(role, 2, 6) or not addon.isInteger(order, 0, 32) or order == 1 then
        return "policyInvalid"
    end
    local rank = self.core.roster.ranks[order]
    if order > 0 and not rank then
        return "policyInvalid"
    end
    draft.ranks[role - 1] = rank and rank.key or "-"
    return self:commit(draft)
end

function GuildPolicy:defaultRanks()
    local draft = self:masterDraft()
    if not draft or not self.core.roster.automaticRanks then
        return "policyInvalid"
    end
    draft.ranks = { unpack(self.core.roster.automaticRanks) }
    return self:commit(draft)
end

function GuildPolicy:delegate(name)
    local draft = self:masterDraft()
    if not draft then
        return "policyInvalid"
    end
    local member = addon.RosterReader.resolve(self.core.roster, name)
    if name == "-" then
        draft.delegate = nil
    elseif member and member.rankKey and member.rankKey == draft.ranks[1] then
        draft.delegate = member.guid
    else
        return "policyInvalid"
    end
    return self:commit(draft)
end

function GuildPolicy:changeCapability(key, level)
    local authority = self:manage()
    if not authority or not addon.isInteger(level, 0, 5) then
        return "policyInvalid"
    end
    local draft
    if authority == "master" then
        draft = self:masterDraft()
    else
        draft = {
            kind = "V",
            parent = self.master.id,
            parentActor = self.master.actor,
            caps = self.deputy and self.deputy.caps or self.master.caps,
            revision = (self.deputy and self.deputy.revision or 0) + 1,
        }
    end
    if draft then
        for i, capability in ipairs(Permissions.capabilities) do
            if capability.key == key then
                draft.caps = draft.caps:sub(1, i - 1) .. tostring(level) .. draft.caps:sub(i + 1)
                return self:commit(draft)
            end
        end
    end
    return "policyInvalid"
end
