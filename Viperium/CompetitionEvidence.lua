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

-- The client keeps the combat log from addons. PARTY_KILL names who landed a
-- killing blow in the group, but says nothing when a pet lands it. The
-- character's own count of killing blows includes the pet's: it rises in the
-- same frame as the death, just before UNIT_DIED names the creature. So a death
-- counts when it follows a rise that no other death has used yet.
local KILLING_BLOWS = 1487 -- statistic "Total Killing Blows", creatures included
Evidence.blowWindow = 0.2
Evidence.maxBlows = 40 -- a greater rise is the statistics arriving, not kills

local function killingBlows(platform)
    local value = platform:read(platform.api.GetStatistic, KILLING_BLOWS)
    if type(value) ~= "string" and type(value) ~= "number" then
        return nil
    end
    -- "--" stands for none; some languages separate the thousands.
    return tonumber((tostring(value):gsub("%D", ""))) or 0
end

--- Follows deaths only while a hunt this character joined is open: outside it
--- neither event is registered. `service.watchDeaths(on)` comes from Main.
function Evidence.watch(service, at)
    local open, me = false, service.core.character
    for _, record in pairs(service:data() or {}) do
        local row = record.event
        if
            row.kind == 3
            and record.players[me]
            and not record.cancelled
            and not record.seal
            and at >= row.start - service.retryInterval
            and at < addon.CompetitionModel.finish(row)
        then
            open = true
            break
        end
    end
    if open ~= (service.blows ~= nil) then
        service.blows = open and { total = killingBlows(service.platform), free = 0, at = 0 } or nil
        if service.watchDeaths then
            service.watchDeaths(open)
        end
    end
end

--- CRITERIA_UPDATE: any count of the character may have changed.
function Evidence.blow(service)
    local blows, platform = service.blows, service.platform
    local total = blows and killingBlows(platform)
    if not total or total == blows.total then
        return
    end
    local rise, now = total - (blows.total or total), platform:time() or 0
    blows.total = total
    if rise > 0 and rise <= Evidence.maxBlows then
        blows.free = (now - blows.at <= Evidence.blowWindow and blows.free or 0) + rise
        blows.at = now
    end
end

--- UNIT_DIED: tells every death nearby, whoever caused it. The player's own
--- kills use their rise here too, and Service:hunt counts each creature once.
function Evidence.died(service, target)
    local blows, platform = service.blows, service.platform
    if not blows then
        return
    end
    Evidence.blow(service)
    if blows.free > 0 and (platform:time() or 0) - blows.at <= Evidence.blowWindow then
        blows.free = blows.free - 1
        service:hunt(service.core.character, platform:plain(target))
    end
end

--- PARTY_KILL: also told for the kills of the other group members.
function Evidence.kill(service, attacker, target)
    local platform = service.platform
    if platform:plain(attacker) == service.core.character then
        service:hunt(service.core.character, platform:plain(target))
    end
end
