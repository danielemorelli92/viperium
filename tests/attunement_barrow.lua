-- Standalone: lua tests/attunement_barrow.lua (run by scripts/check.sh).
-- luacheck: globals CreateFrame
local addon = {}
assert(loadfile("Viperium/Locale.lua"))("Viperium", addon)
assert(loadfile("Viperium/RewardAccess.lua"))("Viperium", addon)
assert(loadfile("Viperium/RewardDalaran.lua"))("Viperium", addon)

local function widget()
    return {
        SetPoint = function(self, ...)
            self.point = { ... }
        end,
        SetJustifyH = function() end,
        SetWordWrap = function() end,
        SetEnabled = function(self, value)
            self.enabled = value
        end,
    }
end

CreateFrame = widget
local controls = {}
addon.Theme = {
    colors = {},
    button = function(_, caption, width, height, click)
        local control = widget()
        control.width, control.height = width, height
        control.caption, control.scripts = caption, { OnClick = click }
        controls[caption] = control
        return control
    end,
    label = widget,
    setText = function(control, text)
        control.text = text
    end,
}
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
assert(loadfile("Viperium/RewardAccessView.lua"))("Viperium", addon)
local L = addon.L
local returned = 0
local view = addon.RewardAccessView.new(core, widget(), widget(), function()
    returned = returned + 1
end)
local function includes(text)
    assert(view.body.text:find(text, 1, true), text)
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
assert(not view.body.text:find(L.accessState.locked, 1, true))
assert(not view.body.text:find(L.accessState.ready, 1, true))
assert(reads == before)
view:refresh(true)
assert(reads == before)
verified = false
view:refresh(true)
assert(view.body.text == L.unavailable)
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
assert(view.ubrs.point[2] == view.onyxia and view.ubrs.point[4] == 0 and view.ubrs.point[5] == -8)
assert(view.scholomance.point[2] == view.ubrs)
assert(view.body.point[5] == -116)
assert(view.onyxia.width + view.dalaran.width + view.barrow.width + 16 <= 680 - 190 - 44)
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
    includes(L.accessDungeonRecommended)
    includes(case[3])
    includes(case[4])
    includes(L.accessDungeonGateUnknown)
    assert(not view.body.text:find(L.accessState.locked, 1, true))
    assert(not view.body.text:find(L.accessState.ready, 1, true))
    level = 1
    view:refresh(true)
    includes(case[3])
    assert(reads == start)
    verified = false
    view:refresh(true)
    assert(view.body.text == L.unavailable)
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
click(controls[L.overview])
assert(returned == 1)
print("PASS attunement UBRS and Scholomance")
