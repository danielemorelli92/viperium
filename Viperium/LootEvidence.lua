local _, addon = ...
local Evidence = {}
addon.LootEvidence = Evidence

local gathering = { [2366] = true, [2575] = true, [8613] = true }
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
    if gathering[spell] and type(cast) == "string" and #cast <= 64 then
        local now = platform:time()
        if now then
            service.gatherCast = { at = now, source = spell == 8613 and "Creature" or "GameObject" }
            signal("loot_gather_cast")
        end
    end
end

local function snapshot(service, kind, now, cast)
    local platform = service.platform
    local api = platform.api
    signal(kind == 1 and "loot_fishing_context" or "loot_gather_context")
    addon.CompetitionEvidence.hint(service, kind)
    local zone, at = service:zone(), platform:serverTime()
    local count = platform:read(api.GetNumLootItems)
    if not zone or not at or not addon.isInteger(count, 1, 24) or type(api.GetLootSlotInfo) ~= "function" then
        return
    end
    local window = { now = now, at = at, zone = zone, kind = kind, slots = {} }
    for slot = 1, count do
        local ok, _, _, size, currency = pcall(api.GetLootSlotInfo, slot)
        local item, variant = addon.Order.item(platform:read(api.GetLootSlotLink, slot))
        local quantity = platform:plain(size)
        local origin = kind == 1
        if kind == 2 and type(api.GetLootSourceInfo) == "function" then
            local sourceOK, source, sourceSize, secondSource = pcall(api.GetLootSourceInfo, slot)
            source = platform:plain(source)
            origin = sourceOK
                and type(source) == "string"
                and #source <= 64
                and source:match("^([A-Za-z]+)%-") == cast.source
                and platform:plain(sourceSize) == quantity
                and (not api.issecretvalue or not api.issecretvalue(secondSource))
                and secondSource == nil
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

function Evidence.ready(service)
    local platform, current = service.platform, service.lootWindow
    if platform:read(platform.api.IsFishingLoot) ~= true then
        if current and current.early then
            service.lootWindow = nil
        end
        return
    end
    local now = platform:time()
    if not now or not service:ready() then
        return
    end
    if current and current.kind == 1 and not current.closed and now - current.now <= lootLifetime then
        for _, slot in pairs(current.slots) do
            if not slot.cleared then
                return
            end
        end
    end
    local window = snapshot(service, 1, now)
    if window then
        window.early = true
        service.lootWindow = window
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
    local kind = platform:read(platform.api.IsFishingLoot) == true and 1
        or (cast and now >= cast.at and now - cast.at <= 1.5 and 2)
    if
        kind == 1
        and current
        and current.early
        and not current.closed
        and now - current.now <= matchWindow
    then
        current.early = nil
        service.lootWindow = current
    elseif kind then
        service.lootWindow = snapshot(service, kind, now, cast)
    end
end

local function correlate(service, window, slot, data)
    if
        data.used
        or not data.cleared
        or not data.receipt
        or math.abs(data.cleared - data.receipt) > matchWindow
    then
        return
    end
    data.used = true
    signal("loot_correlated")
    if window.kind == 1 then
        addon.FishingLoot.observe(service.core.settings, window.zone, data.item)
    end
    if
        service:lootScore(
            window.kind,
            data.item,
            data.quantity,
            window.zone,
            window.at,
            window.key .. ":" .. slot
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
    if window then
        window.closed = service.platform:time() or 0
    end
end
