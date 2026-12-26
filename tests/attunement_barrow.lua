-- Standalone: lua tests/attunement_barrow.lua (run by scripts/check.sh).
-- luacheck: globals CreateFrame
local addon = {}
assert(loadfile("Viperium/Locale.lua"))("Viperium", addon)
for _, file in ipairs({ "RewardAccessData", "RewardDalaranData", "RewardKeysData" }) do
    assert(loadfile("ViperiumDB/" .. file .. ".lua"))("ViperiumDB", addon)
end
assert(loadfile("Viperium/RewardAccess.lua"))("Viperium", addon)
assert(loadfile("Viperium/RewardDalaran.lua"))("Viperium", addon)
assert(loadfile("Viperium/RewardKeys.lua"))("Viperium", addon)

local function widget()
    local self = { scripts = {}, shown = true }
    local methods = {
        SetPoint = function(w, ...)
            w.point = { ... }
            w.points = rawget(w, "points") or {}
            w.points[#w.points + 1] = w.point
        end,
        SetEnabled = function(w, value)
            w.enabled = value
        end,
        SetText = function(w, value)
            w.text = value
        end,
        GetText = function(w)
            return w.text
        end,
        SetScript = function(w, key, handler)
            w.scripts[key] = handler
        end,
        SetShown = function(w, value)
            w.shown = value
        end,
        Show = function(w)
            w.shown = true
        end,
        Hide = function(w)
            w.shown = false
        end,
        IsShown = function(w)
            return w.shown
        end,
        GetStringHeight = function()
            return 14
        end,
        CreateTexture = function()
            return widget()
        end,
        CreateFontString = function()
            return widget()
        end,
    }
    return setmetatable(self, {
        __index = function(_, key)
            -- Widget methods are capitalized; fields such as edges stay nil.
            if methods[key] or key:match("^%u") then
                return methods[key] or function() end
            end
        end,
    })
end

CreateFrame = widget
assert(loadfile("Viperium/Theme.lua"))("Viperium", addon)
addon.isInteger = function(value, minimum, maximum)
    return type(value) == "number" and value % 1 == 0 and value >= minimum and value <= maximum
end
local reads, verified, amulets, level = 0, true, 0, 60
local faction, carried, completed, active, ready = "Horde", {}, {}, {}, {}
local core = {
    character = "fixture",
    verified = function()
        return verified
    end,
    platform = {
        api = {
            UnitLevel = function()
                return level
            end,
            UnitFactionGroup = function()
                return faction
            end,
            C_Item = {
                GetItemCount = function(id)
                    return id == 16309 and amulets or carried[id] or 0
                end,
            },
            C_QuestLog = {
                IsOnQuest = function(id)
                    return active[id] == true
                end,
                IsQuestFlaggedCompleted = function(id)
                    return completed[id] == true
                end,
                ReadyForTurnIn = function(id)
                    return ready[id] == true
                end,
            },
        },
        read = function(_, fn, ...)
            reads = reads + 1
            if fn then
                return fn(...)
            end
        end,
    },
}
assert(loadfile("Viperium/Art.lua"))("Viperium", addon)
assert(loadfile("Viperium/RewardAccessView.lua"))("Viperium", addon)
local L = addon.L
local view = addon.RewardAccessView.new(core, widget(), widget())
local function includes(text)
    assert(view:detailText():find(text, 1, true), text)
end
local function click(control)
    assert(control and control.enabled ~= false, "Barrow Deeps entry missing or disabled")
    control.scripts.OnClick(control)
end
view:refresh(true)
includes(L.accessAmuletMissing)
local before = reads
click(view.barrow)
assert(view.target == "barrow" and view.barrow.enabled == false)
assert(view.onyxia.enabled and view.dalaran.enabled)
includes(L.accessBarrowEntrance)
includes(L.accessBarrowFinalGate)
includes("Thera Duskwhisper")
includes("Nelanna Keeneye")
assert(not view:detailText():find(L.accessState.locked, 1, true))
assert(not view:detailText():find(L.accessState.ready, 1, true))
-- The Brooch, the two quests, the two items and the quest the Gemstone starts.
assert(reads - before <= 8)
verified = false
view:refresh(true)
assert(view:detailText() == L.unavailable)
verified = true
view:refresh(true)
includes(L.accessBarrowFinalGate)
click(view.dalaran)
includes(L.accessDalaranGate)
includes(L.accessDalaranGateAlternatives)
click(view.onyxia)
includes(L.accessAmuletMissing)
amulets = 1
view:refresh(true)
includes(L.accessAmuletFound)
includes(L.accessState.ready)
print("PASS attunement Barrow Deeps")

-- One member is enough: the page never judges the character's readiness.
-- The attunements stack in one column beside the detail panel.
assert(
    view.dalaran.points[1][3] == 0
        and view.scholomance.points[1][3] == -66
        and view.barrow.points[1][3] == -264
)
assert(view.detail.points[1][2] == view.column)
for _, case in ipairs({
    { view.ubrs, "ubrs", L.accessUBRSGate, L.accessUBRSAlternative },
    { view.scholomance, "scholomance", L.accessScholomanceGate, L.accessScholomanceAlternatives },
}) do
    click(case[1])
    assert(view.target == case[2] and case[1].enabled == false)
    for _, control in ipairs({ view.onyxia, view.dalaran, view.barrow, view.ubrs, view.scholomance }) do
        assert(control.enabled == (control ~= case[1]))
    end
    includes(L.accessDungeonLevels)
    includes(case[3])
    includes(case[4])
    includes(L.accessOwnKeyTitle)
    assert(not view:detailText():find(L.accessState.locked, 1, true))
    assert(not view:detailText():find(L.accessState.ready, 1, true))
    level = 1
    view:refresh(true)
    includes(case[3])
    verified = false
    view:refresh(true)
    assert(view:detailText() == L.unavailable)
    verified = true
    view:refresh(true)
    includes(case[3])
end
level = 60
click(view.barrow)
includes(L.accessBarrowFinalGate)
click(view.dalaran)
includes(L.accessDalaranGateAlternatives)
click(view.onyxia)
includes(L.accessState.ready)
print("PASS attunement UBRS and Scholomance")

-- Every step of a route has its text, and its place when it has a map.
for target, route in pairs(addon.RewardKeys.routes) do
    local copy = L.accessKeyRoutes[target]
    assert(#copy == #route.steps, target)
    for index, step in ipairs(route.steps) do
        assert(
            copy[index][1] and copy[index][2] and (step.map == nil) == (copy[index][3] == nil),
            target .. index
        )
    end
end
local function states(target)
    local list, route = {}, addon.RewardKeys.read(core.platform, target)
    for index, step in ipairs(route.steps) do
        list[index] = step.state
    end
    return table.concat(list, " "), route
end
-- A finished quest closes the steps before it; the log marks the current one.
completed[838], completed[964], active[5514] = true, true, true
local list, route = states("scholomance")
assert(list == "done done done current todo todo todo" and route.next == 4)
click(view.scholomance)
includes(L.accessNextStop:format("Gadgetzan"))
assert(view.calloutMap == 1446)
-- The key in the bags ends the route and shows on the card.
carried[13704] = 1
view:refresh(true)
includes(L.accessKeyChip)
includes(L.accessPlaces.caerDarrow)
assert(select(2, states("scholomance")).next == nil)
-- Gems in the bags do not vouch for the seal, nor the other way round.
carried[12335], carried[12336], carried[12337] = 1, 1, 1
assert(states("ubrs") == "todo done todo todo todo")
completed[4742], active[4743] = true, true
assert(states("ubrs") == "done done done current todo")
ready[4743] = true
assert(states("ubrs") == "done done done done current")
-- The Gemstone starts the first Barrow Deeps quest; the Filigree is bought.
assert(states("barrow") == "todo todo todo todo")
carried[277154] = 1
assert(states("barrow") == "done todo todo todo")
carried[277154], active[96265] = nil, true
assert(states("barrow") == "done current todo todo")
completed[96265], carried[277153] = true, 1
assert(states("barrow") == "done done done todo")
completed[96266] = true
assert(states("barrow") == "done done done done")
completed[96265], completed[96266], active[96265] = nil, nil, nil
-- Chains checked for the Horde are not shown to the Alliance.
carried, faction = {}, "Alliance"
assert(states("scholomance") == "" and states("dalaran") == "")
click(view.barrow)
click(view.scholomance)
includes(L.accessHordeOnly)
click(view.barrow)
includes("Winterspring")
print("PASS key routes")
