local _, addon = ...
local Guides = addon.Guides

-- What the addon follows until the player edits the list, `automatic` guides of
-- different kinds at most, and what else can be followed.
local automatic = 4
-- Below this level a dungeon key is not advised yet.
Guides.accessLevel = 50

--- The suggestions for the character (HomeAdvice), all kinds in turn, kept
--- while nothing they are made from is read again.
function Guides:advice()
    local core = self.core
    local snapshot, loading = core.activities:snapshot()
    local gains = core.reputationGains and core.reputationGains:current()
    local reputations, context = addon.ReputationGuide.read(core)
    if not context then
        return {}
    end
    -- "Non ora" changes the order of the rounds without another reading.
    local first = core.tours and core.tours:zones()
    local rounds = first and first[1] and first[1].id
    local kept = self.advised
    if
        kept
        and kept.snapshot == snapshot
        and kept.gains == gains
        and kept.reputations == reputations
        and kept.rounds == rounds
        -- A reading under way matters only while there is nothing to advise.
        and (kept.loading == loading or not addon.HomeAdvice.bare(kept.rows))
    then
        return kept.rows
    end
    local members = core.roster and core.roster.members
    local member = members and members[core.character]
    local rows = addon.HomeAdvice.list({
        platform = core.platform,
        level = context.level,
        classID = member and member.classID,
        raceID = member and member.raceID,
        snapshot = snapshot,
        zones = addon.HomeAdvice.zones(core, snapshot),
        loading = loading,
        skills = context.skills,
        reputations = reputations,
        context = context,
        gains = gains,
        nextStep = function(id)
            return self:professionStep(id, context)
        end,
    }, 10)
    self.advised = {
        snapshot = snapshot,
        gains = gains,
        reputations = reputations,
        rounds = rounds,
        loading = loading,
        rows = rows,
    }
    return rows
end

--- The guide a suggestion belongs to, nil when it has none.
function Guides.adviceID(row)
    local target = type(row.target) == "table" and row.target or {}
    if row.page == "activities" and target.dungeonKey then
        return Guides.id("dungeon", target.dungeonKey)
    elseif row.page == "reputations" and target.faction then
        return Guides.id("reputation", target.faction)
    elseif row.page == "rewardRecipeMaterials" and target.id then
        return Guides.id("profession", target.id)
    end
    return nil
end

--- The first choice, the same rule for everybody: the reputation with the
--- best reward (or the one already going), the profession left behind, the
--- dungeon with most to offer and a key already started.
function Guides:automatic()
    local chosen = self.chosen
    -- Nothing read yet: the choice is made again at the next look.
    if chosen and (chosen[1] or self.chosenAt == self.core.platform:time()) then
        return chosen
    end
    local rows = self:advice()
    local list, seen = {}, {}
    local function add(id)
        local kind = id and Guides.split(id)
        if kind and not seen[kind] and #list < automatic then
            local guide = self:read(id)
            if guide and not guide.finished then
                seen[kind], list[#list + 1] = true, id
            end
        end
    end
    -- A raid the player signed up to comes before any advice.
    local at = self.core.platform:serverTime()
    for _, entry in ipairs(at and addon.Squads.of(self.core):joined(at) or {}) do
        add(Guides.id("raid", entry.raid))
    end
    for _, section in ipairs({ "reputations", "professions", "gear" }) do
        for _, row in ipairs(rows) do
            if row.section == section then
                add(Guides.adviceID(row))
            end
        end
    end
    for _, status in ipairs(addon.ReputationGuide.read(self.core) or {}) do
        if status.state == "now" and addon.ReputationGuide.earned(status) > 0 then
            add(Guides.id("reputation", status.faction.id))
        end
    end
    for _, key in ipairs(Guides.accesses) do
        local guide = self:read(Guides.id("access", key))
        if guide and (guide.started or guide.done > 0) then
            add(guide.id)
        end
    end
    self.chosen, self.chosenAt = list, self.core.platform:time() or false
    return list
end

--- What can be followed besides, the most useful first in each kind.
function Guides:others()
    local rows, counts = {}, {}
    local function add(id, limit)
        local kind = id and Guides.split(id)
        if not kind or (counts[kind] or 0) >= limit or self:follows(id) or counts[id] then
            return
        end
        local guide = self:read(id)
        if guide and not guide.finished then
            rows[#rows + 1] = guide
            counts[kind], counts[id] = (counts[kind] or 0) + 1, 1
        end
    end
    local at = self.core.platform:serverTime()
    for _, event in ipairs(addon.WorldEvents.active(at)) do
        add(Guides.id("holiday", event.key), 3)
    end
    for _, entry in ipairs(at and addon.Squads.of(self.core):upcoming(at) or {}) do
        add(Guides.id("raid", entry.raid), 3)
    end
    local statuses, context = addon.ReputationGuide.read(self.core)
    for _, status in ipairs(statuses or {}) do
        if status.state == "now" then
            add(Guides.id("reputation", status.faction.id), 5)
        end
    end
    local snapshot = self.core.activities:snapshot()
    for _, row in ipairs(snapshot and snapshot.dungeons or {}) do
        if row.dungeonKey then
            add(Guides.id("dungeon", row.dungeonKey), 5)
        end
    end
    if context and context.level >= Guides.accessLevel then
        for _, key in ipairs(Guides.accesses) do
            add(Guides.id("access", key), 5)
        end
    end
    local ids = {}
    for id in pairs(context and context.skills or {}) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        add(Guides.id("profession", id), 6)
    end
    -- The specialization of each, once the character can take it.
    for _, id in ipairs(ids) do
        local key = addon.Specializations.first(self.core, { id })
        local path = key and addon.SpecializationData.paths[key]
        if
            path
            and context.level >= path.level
            and addon.Specializations.state(self.core, key) ~= "closed"
        then
            add(Guides.id("specialization", key), 3)
        end
    end
    return rows
end
