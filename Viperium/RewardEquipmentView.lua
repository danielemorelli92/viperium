local _, addon = ...
local L = addon.L
local View = {}
View.__index = View
addon.RewardEquipmentView = View

local function sourceText(source)
    if not source then
        return nil
    end
    local data = source.data
    local instance = addon.DungeonData.instances[data.dungeon]
    local name = instance and instance.names[1]
    local parts = {}
    if data.kind == "dungeon" and data.ordinaryEntrance == true and source.state == "unknown" and name then
        parts[1] = L.rewardGroupDungeonLoot:format(
            addon.Widgets.display(name),
            addon.Widgets.display(data.name or "")
        )
    else
        parts = { L.rewardSourceKind[data.kind] or L.rewardEquipment, L.rewardSourceState[source.state] }
        if name then
            parts[#parts + 1] = addon.Widgets.display(name)
        end
        if data.name and data.name ~= "" then
            parts[#parts + 1] = addon.Widgets.display(data.name)
        end
    end
    parts[#parts + 1] = L.rewardEffort[source.effort] or L.rewardUnknownEffort
    if source.effortReason then
        parts[#parts + 1] = source.effortReason
    end
    if data.detail and data.detail ~= source.effortReason then
        parts[#parts + 1] = data.detail
    end
    return table.concat(parts, " · ")
end

function View.sourceLines(source)
    local lines = { sourceText(source) }
    local data = source.data
    if data.offer then
        lines[#lines + 1] = data.offer
    end
    if data.hint then
        local hint = data.hint
        lines[#lines + 1] = hint.action and L[hint.action]:format(addon.Widgets.display(hint.name))
            or L[hint.reason]
    end
    return lines
end

local function candidateSummary(trace)
    local items = {}
    for _, entry in ipairs(trace) do
        items[#items + 1] = ("%d:%s:%s"):format(entry.id, entry.outcome, tostring(entry.routes or "-"))
    end
    return table.concat(items, ", ")
end

local function collectSlot(core, slot, read)
    local trace = {}
    local result, reason = read(core, trace)
    local state = reason
        or (result and result.pending and "caricamento")
        or (result and result.incomplete and "parziale")
        or (result and "letto")
        or "ignoto"
    return ("Equip %s | slot=%s | profilo=%s | stato=%s | varianti-cache=%s | proposte=%s | da-verificare=%s | %s"):format(
        slot,
        trace.equipped or "ignoto",
        trace.profileState or "ignoto",
        state,
        result and result.cache and tostring(#result.cache) or "-",
        result and tostring(#(result.slots[slot] or {})) or "-",
        result and tostring(#result.verify) or "-",
        candidateSummary(trace)
    )
end

function View.appendEquipmentChecks(core, lines)
    if not addon.pageAvailable("rewardEquipment") then
        return
    end
    local reader = addon.RewardEquipmentReader
    lines[#lines + 1] = collectSlot(core, "ShoulderSlot", reader.pilotShoulder)
    lines[#lines + 1] = collectSlot(core, "NeckSlot", reader.pilotNeck)
end

function View:equipmentReportLine(trace)
    local kinds = 0
    for _ in pairs(self.kinds) do
        kinds = kinds + 1
    end
    local result = self.result
    local all = result and (#(result.slots[self.slot] or {}) + #result.verify) or 0
    local profileDetail = trace.slot and (" | profilo=" .. (trace.profileState or "ignoto")) or ""
    return ("Equip %s | slot=%s%s | stato=%s | filtro=%s | tutte=%d | visibili=%d | fonti=%d | %s"):format(
        self.slot,
        trace.equipped or "ignoto",
        profileDetail,
        self.reason
            or (result and result.pending and "caricamento")
            or (result and result.incomplete and "parziale")
            or "letto",
        self.kind or "tutte",
        all,
        trace.visible or 0,
        kinds,
        candidateSummary(trace)
    )
end
