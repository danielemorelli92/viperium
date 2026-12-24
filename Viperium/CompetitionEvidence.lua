local _, addon = ...
local Evidence = {}
addon.CompetitionEvidence = Evidence

function Evidence.hint(service, kind, creatureDrop)
    local at = service.platform:serverTime()
    local zone = service:zone()
    if not at or not zone or not service:ready() then
        return
    end
    for _, entry in ipairs(service:list(0, at + 1)) do
        local record, row = entry.record, entry.record.event
        if
            row.kind == kind
            and (not creatureDrop or row.creatureDrops)
            and service:within(row.zone, zone)
            and not record.cancelled
            and not record.seal
            and record.players[service.core.character]
            and at < addon.CompetitionModel.finish(row)
        then
            service.hints = service.hints or {}
            service.hints[entry.key] = at
        end
    end
end

function Evidence.fishing(service, fromItem)
    local platform = service.platform
    if fromItem == false and platform:read(platform.api.IsFishingLoot) == true then
        Evidence.hint(service, 1)
    end
end

-- Combat log flags: the affiliation bit marks the player's own units and the
-- type bits mark pets and guardians (including totems) the player controls.
local AFFILIATION_MINE, TYPE_COMPANION = 0x1, 0x1000
local damageEvents = {
    SWING_DAMAGE = 13,
    RANGE_DAMAGE = 16,
    SPELL_DAMAGE = 16,
    SPELL_PERIODIC_DAMAGE = 16,
    SPELL_BUILDING_DAMAGE = 16,
    DAMAGE_SHIELD = 16,
}
Evidence.companionWindow = 3
Evidence.maxCompanionKills = 16

local function ownFlags(flags)
    return type(flags) == "number"
        and flags >= 0
        and flags % 2 == AFFILIATION_MINE
        and math.floor(flags / TYPE_COMPANION) % 4 ~= 0
end

-- A pet or guardian owned by the player counts as the player's own credit.
local function ownCompanion(platform, guid, flags)
    return type(guid) == "string" and (ownFlags(flags) or guid == platform:read(platform.api.UnitGUID, "pet"))
end

local function rememberCompanionKill(service, target, now)
    local kills = service.companionKills or {}
    service.companionKills = kills
    local size, oldest = 0, nil
    for guid, at in pairs(kills) do
        if now - at > Evidence.companionWindow then
            kills[guid] = nil
        else
            size = size + 1
            if not oldest or at < kills[oldest] then
                oldest = guid
            end
        end
    end
    if size >= Evidence.maxCompanionKills and oldest then
        kills[oldest] = nil
    end
    kills[target] = now
end

-- Runs for every line of the combat log, so what leaves most of them out comes
-- first: the event, then whose it is, and only at the end the service.
function Evidence.combat(service)
    local platform = service.platform
    local reader = platform.api.CombatLogGetCurrentEventInfo
    if type(reader) ~= "function" then
        return
    end
    local ok, _, action, _, source, _, flags, _, target = pcall(reader)
    if not ok then
        return
    end
    action = platform:plain(action)
    local damage = action ~= nil and damageEvents[action]
    if not damage and action ~= "PARTY_KILL" and action ~= "UNIT_DIED" then
        return
    end
    source, flags, target = platform:plain(source), platform:plain(flags), platform:plain(target)
    local me = service.core.character
    if action == "PARTY_KILL" then
        if (source == me or ownCompanion(platform, source, flags)) and service:ready() then
            service:hunt(me, target)
        end
    elseif action == "UNIT_DIED" then
        local kills, now = service.companionKills, platform:time()
        local at = kills and type(target) == "string" and kills[target]
        if at then
            kills[target] = nil
            if now and now - at <= Evidence.companionWindow and service:ready() then
                service:hunt(me, target)
            end
        end
    elseif damage and source ~= me and type(target) == "string" and ownFlags(flags) then
        local read, overkill = pcall(select, damage, reader())
        overkill = read and platform:plain(overkill)
        local now = platform:time()
        if type(overkill) == "number" and overkill >= 0 and now and service:ready() then
            rememberCompanionKill(service, target, now)
        end
    end
end
