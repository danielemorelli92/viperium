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

function Evidence.combat(service)
    local platform = service.platform
    local reader = platform.api.CombatLogGetCurrentEventInfo
    if type(reader) ~= "function" or not service:ready() then
        return
    end
    local ok, _, action, _, source, _, _, _, target = pcall(reader)
    if ok and platform:plain(action) == "PARTY_KILL" then
        service:hunt(platform:plain(source), platform:plain(target))
    end
end
