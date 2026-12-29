local _, addon = ...
-- Who may close the search of somebody else, and what happens when he does: also
-- when his word arrives before the search.
local Model, Codec, Groups = addon.SignalModel, addon.SignalWire, addon.Groups
local copy = addon.copy

-- Moderations received before their signal, bounded and kept for the
-- longest signal lifetime (seven days ahead plus two hours on the board).
local maxModerations, moderationLifetime = 64, 8 * 86400

function Groups:moderations(at)
    local guild = self.core.guild
    if not guild then
        return {}
    end
    if type(guild.signalModerations) ~= "table" then
        guild.signalModerations = {}
    end
    local pending = guild.signalModerations
    if at then
        for key, entry in pairs(pending) do
            if type(entry) ~= "table" or entry.at + moderationLifetime <= at then
                pending[key] = nil
            end
        end
    end
    return pending
end

-- Besides the author, the addon administrator, Signore and Vicario may
-- withdraw any signal (owner, 2026-12-21). Authority comes from the verified
-- native roster and the policy in force.
function Groups:canModerate(actor)
    local core = self.core
    if not core:verified() or core.rosterStaleAt or not core.roster.members[actor] then
        return false
    end
    local Permissions = addon.Permissions
    local role = Permissions.roleFor(core.roster, core.policy and core.policy.record, actor)
    return Permissions.isAdministrator(core.roster, actor) or role == 1 or role == 2
end

--- Applies a moderator's withdrawal. The closed row keeps who moderated it
--- and when, until it expires like any other signal.
function Groups:acceptModeration(key, moderatedAt, actor, at)
    local data = self:data(true)
    local row = data and (data[key] or self.copies.rows[key])
    if
        row
        and row.closed
        and not row.moderator
        and not row.copy
        and moderatedAt <= row.changed
        and actor ~= row.owner
        and self:ready()
        and self:canModerate(actor)
    then
        -- The author's republished closure arrived first: keep the trace.
        row.moderator, row.moderatedAt = actor, moderatedAt
        return true
    end
    if not row then
        -- The signal may reach this client later: keep the moderation.
        local pending = self:moderations(at)
        local owner = key:match("^([^:]+):")
        local count = 0
        for _ in pairs(pending) do
            count = count + 1
        end
        if
            not self:ready()
            or actor == owner
            or not self:canModerate(actor)
            or moderatedAt > at + 300
            or moderatedAt + moderationLifetime <= at
            or pending[key]
            or count >= maxModerations
        then
            return false
        end
        pending[key] = { moderator = actor, at = moderatedAt }
        return true
    end
    if
        not self:ready()
        or row.closed
        or actor == row.owner
        or not self:canModerate(actor)
        or moderatedAt < row.created
        or moderatedAt > at + 300
        or Model.expires(row) <= at
    then
        return false
    end
    local closed = copy(row)
    closed.copy, closed.closed = nil, true
    closed.moderator, closed.moderatedAt = actor, moderatedAt
    data[key], self.copies.rows[key], self.listCache = closed, nil, nil
    if addon.DebugLog then
        addon.DebugLog.event("group_moderated")
    end
    -- The author's client republishes the closure, so peers that missed the
    -- moderation converge through the author as for an ordinary withdrawal.
    if row.owner == self.core.character then
        local published = copy(closed)
        published.moderator, published.moderatedAt = nil, nil
        published.changed, published.revision = math.max(at, row.changed), row.revision + 1
        if self:queue(published) then
            closed.changed, closed.revision = published.changed, published.revision
        end
    end
    return true
end

function Groups:moderate(key)
    local at, me = self.platform:serverTime(), self.core.character
    local row = self:get(key)
    if not at or not self:ready() or not row or row.owner == me or not self:canModerate(me) then
        return "signalUnavailable"
    end
    local packet = Codec.moderation(row.owner, row.id, at)
    if not self.transport.outbox:canEnqueue(1, "M/" .. key) or not self:acceptModeration(key, at, me, at) then
        return "signalRetry"
    end
    self.transport:enqueue({ packet }, nil, "M/" .. key)
    return "signalModerated"
end
