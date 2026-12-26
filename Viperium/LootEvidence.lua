local _, addon = ...
local Evidence = {}
addon.LootEvidence = Evidence

local Source = addon.GatheringSource
local matchWindow, lootLifetime = 3, 120

local function signal(key)
    if addon.DebugLog then
        addon.DebugLog.event(key)
    end
end

local function lootPattern(format, count)
    if type(format) ~= "string" or #format > 256 then
        return nil
    end
    local fields = {}
    local escaped = format:gsub("%%%d+%$", "%%"):gsub("%%([sd])", function(kind)
        fields[#fields + 1] = kind
        return kind == "s" and "\001" or "\002"
    end)
    if #fields ~= count or (count == 1 and fields[1] ~= "s") or (count == 2 and fields[1] == fields[2]) then
        return nil
    end
    escaped = escaped:gsub("([^%w\001\002])", "%%%1"):gsub("\001", "(.+)"):gsub("\002", "(%%d+)")
    return { pattern = "^" .. escaped .. "$", first = fields[1] }
end

local function receipt(service, text)
    if type(text) ~= "string" or #text > 1024 then
        return
    end
    if not service.lootPatterns then
        local api = service.platform.api
        service.lootPatterns = {
            multiple = lootPattern(api.LOOT_ITEM_SELF_MULTIPLE, 2),
            single = lootPattern(api.LOOT_ITEM_SELF, 1),
        }
    end
    local patterns = service.lootPatterns
    if patterns.multiple then
        local first, second = text:match(patterns.multiple.pattern)
        if first and second then
            if patterns.multiple.first == "d" then
                first, second = second, first
            end
            local item, variant = addon.Order.item(first)
            local size = tonumber(second)
            if variant and addon.isInteger(size, 1, 1000) then
                return item, variant, size
            end
        end
    end
    local link = patterns.single and text:match(patterns.single.pattern)
    local item, variant = addon.Order.item(link)
    if variant then
        return item, variant, 1
    end
end

function Evidence.cast(service, unit, cast, spell)
    local platform = service.platform
    if platform:plain(unit) ~= "player" then
        return
    end
    cast, spell = platform:plain(cast), platform:plain(spell)
    local source = Source.spells[spell]
    if source and type(cast) == "string" and #cast <= 64 then
        local now = platform:time()
        if now then
            service.gatherCast = { at = now, source = source }
            signal("loot_gather_cast")
        end
    end
end

local function classify(service, now, cast)
    local platform = service.platform
    if platform:read(platform.api.IsFishingLoot) == true then
        return 1
    end
    cast = cast and now >= cast.at and now - cast.at <= 1.5 and cast or nil
    local source = Source.read(platform, 1)
    if Source.matches(source, cast) then
        return 2, source
    end
    if source and source.kind == "Creature" and service:tracksCreatureDrops() then
        return 2, source, true
    end
    if cast then
        signal("loot_gather_source_unverified")
    end
    return nil, source
end

local function snapshot(service, kind, now, first, creatureDrop)
    local platform = service.platform
    local api = platform.api
    signal(
        kind == 1 and "loot_fishing_context"
            or creatureDrop and "loot_creature_context"
            or first and first.cultivated and "loot_cultivated_context"
            or "loot_gather_context"
    )
    addon.CompetitionEvidence.hint(service, kind, creatureDrop)
    local zone, at = service:zone(), platform:serverTime()
    local count = platform:read(api.GetNumLootItems)
    if not zone or not at or not addon.isInteger(count, 1, 24) or type(api.GetLootSlotInfo) ~= "function" then
        return
    end
    local window = {
        now = now,
        at = at,
        zone = zone,
        kind = kind,
        source = first and first.guid,
        resourceNode = kind == 2 and first and first.node,
        creatureDrop = creatureDrop,
        slots = {},
    }
    for slot = 1, count do
        local ok, _, _, size, currency = pcall(api.GetLootSlotInfo, slot)
        local item, variant = addon.Order.item(platform:read(api.GetLootSlotLink, slot))
        local quantity = platform:plain(size)
        local origin = kind == 1
        if first then
            local source = slot == 1 and first or Source.read(platform, slot)
            origin = source and source.guid == first.guid and source.amount == quantity
        end
        if
            ok
            and origin
            and variant
            and not platform:plain(currency)
            and addon.isInteger(quantity, 1, 1000)
        then
            window.slots[slot] = { item = item, variant = variant, quantity = quantity }
        end
    end
    if next(window.slots) then
        window.key = platform:nonce(tostring(kind) .. ":" .. tostring(zone) .. ":loot")
        signal("loot_slots_snapshot")
        return window
    end
end

local function hasUncleared(window)
    for _, slot in pairs(window.slots) do
        if not slot.cleared then
            return true
        end
    end
    return false
end

local function sameSource(window, kind, source)
    if window.kind == 1 then
        return kind == 1
    end
    return source and source.guid == window.source
end

function Evidence.ready(service)
    local platform, current = service.platform, service.lootWindow
    local now = platform:time()
    if not now then
        return
    end
    if current and now - current.now > lootLifetime then
        current, service.lootWindow = nil, nil
    end
    local kind, source, creatureDrop = classify(service, now, service.gatherCast)
    if not kind then
        if
            current
            and not sameSource(current, kind, source)
            and (
                (current.resourceNode and (source or current.closed))
                or (current.early and (current.kind == 1 or source or hasUncleared(current)))
            )
        then
            service.lootWindow = nil
        end
        return
    end
    if not service:ready() then
        return
    end
    if current and not current.closed and sameSource(current, kind, source) and hasUncleared(current) then
        return
    end
    local window = snapshot(service, kind, now, source, creatureDrop)
    if window then
        window.early = true
        service.lootWindow = window
        service.gatherCast = nil
    elseif current and not sameSource(current, kind, source) then
        service.lootWindow = nil
    end
end

function Evidence.open(service, fromItem)
    local platform, cast, current = service.platform, service.gatherCast, service.lootWindow
    service.lootWindow, service.gatherCast = nil, nil
    if fromItem ~= false or not service:ready() then
        return
    end
    local now = platform:time()
    if not now then
        return
    end
    local kind, source, creatureDrop = classify(service, now, cast)
    if
        current
        and current.early
        and not current.closed
        and now - current.now <= matchWindow
        and (
            sameSource(current, kind, source)
            or (current.kind == 2 and not kind and not source and not hasUncleared(current))
        )
    then
        current.early = nil
        service.lootWindow = current
    elseif kind then
        service.lootWindow = snapshot(service, kind, now, source, creatureDrop)
    end
end

local function correlate(service, window, slot, data)
    if data.used or not data.receipt then
        return
    end
    local confirmedClear = data.cleared and math.abs(data.cleared - data.receipt) <= matchWindow
    -- Some node loot closes without a slot-clear event. The exact personal loot receipt
    -- can corroborate an already verified resource slot around the native closure.
    local confirmedNode = window.resourceNode
        and window.closed
        and math.abs(window.closed - data.receipt) <= matchWindow
    if not confirmedClear and not confirmedNode then
        return
    end
    data.used = true
    if not confirmedClear then
        signal("loot_resource_receipt_confirmed")
    end
    signal("loot_correlated")
    if not window.creatureDrop then
        addon.CompetitionLoot.observe(service.core.settings, window.kind, window.zone, data.item)
        if window.kind == 1 then
            addon.FishingLoot.count(service.core.settings, window.zone, data.item)
            service.core.fieldData:catch(window.zone, data.item)
        end
    end
    if
        service:lootScore(
            window.kind,
            data.item,
            data.quantity,
            window.zone,
            window.at,
            window.key .. ":" .. slot,
            window.creatureDrop
        )
    then
        signal("loot_score_recorded")
    end
end

function Evidence.clear(service, slot)
    local window, now = service.lootWindow, service.platform:time()
    slot = service.platform:plain(slot)
    local data = window and window.slots[slot]
    if data and now and not window.closed and not data.cleared and now - window.now <= lootLifetime then
        data.cleared = now
        signal("loot_slot_confirmed")
        correlate(service, window, slot, data)
    end
end

function Evidence.chat(service, text, line, guid)
    local window = service.lootWindow
    if not window then
        return
    end
    local platform = service.platform
    local now = platform:time()
    line, guid = platform:plain(line), platform:plain(guid)
    if
        not now
        or now - window.now > lootLifetime
        or (window.closed and now - window.closed > matchWindow)
    then
        service.lootWindow = nil
        return
    end
    local seen = service.lootChatLines
    if
        (guid and guid ~= "" and guid ~= service.core.character)
        or not addon.isInteger(line, 1, 9007199254740991)
        or seen[line]
    then
        return
    end
    local item, variant, quantity = receipt(service, platform:plain(text))
    if not item then
        return
    end
    local match, data
    for slot, candidate in pairs(window.slots) do
        if not candidate.used and candidate.variant == variant and candidate.quantity == quantity then
            if data then
                signal("loot_ambiguous")
                return
            end
            match, data = slot, candidate
        end
    end
    if data and not data.receipt then
        local order = service.lootChatOrder
        if #order >= 64 then
            seen[table.remove(order, 1)] = nil
        end
        order[#order + 1], seen[line], data.receipt = line, true, now
        signal("loot_self_receipt")
        correlate(service, window, match, data)
    end
end

function Evidence.close(service)
    local window = service.lootWindow
    if not window or window.closed then
        return
    end
    local now = service.platform:time()
    if not now then
        return
    end
    window.closed = now
    if window.resourceNode and now - window.now <= lootLifetime then
        for slot, data in pairs(window.slots) do
            correlate(service, window, slot, data)
        end
    end
end
