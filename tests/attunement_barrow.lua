-- Standalone: lua tests/attunement_barrow.lua (run by scripts/check.sh).
-- luacheck: globals CreateFrame
local addon = {}
assert(loadfile("Viperium/Locale.lua"))("Viperium", addon)
assert(loadfile("Viperium/RewardAccess.lua"))("Viperium", addon)
assert(loadfile("Viperium/RewardDalaran.lua"))("Viperium", addon)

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
                return "Horde"
            end,
            C_Item = {
                GetItemCount = function(id)
                    return id == 16309 and amulets or 0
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
includes(L.accessBarrowBroochGuide)
includes(L.accessBarrowGateUnknown)
assert(not view:detailText():find(L.accessState.locked, 1, true))
assert(not view:detailText():find(L.accessState.ready, 1, true))
assert(reads == before)
view:refresh(true)
assert(reads == before)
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

-- Shared gates are guides only; no personal-key or level checks.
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
    local start = reads
    click(case[1])
    assert(view.target == case[2] and case[1].enabled == false)
    for _, control in ipairs({ view.onyxia, view.dalaran, view.barrow, view.ubrs, view.scholomance }) do
        assert(control.enabled == (control ~= case[1]))
    end
    includes(L.accessDungeonLevels)
    includes(case[3])
    includes(case[4])
    includes(L.accessDungeonGateUnknown)
    assert(not view:detailText():find(L.accessState.locked, 1, true))
    assert(not view:detailText():find(L.accessState.ready, 1, true))
    level = 1
    view:refresh(true)
    includes(case[3])
    assert(reads == start)
    verified = false
    view:refresh(true)
    assert(view:detailText() == L.unavailable)
    verified = true
    view:refresh(true)
    includes(case[3])
    assert(reads == start)
end
level = 60
click(view.barrow)
includes(L.accessBarrowFinalGate)
click(view.dalaran)
includes(L.accessDalaranGateAlternatives)
click(view.onyxia)
includes(L.accessState.ready)
print("PASS attunement UBRS and Scholomance")
