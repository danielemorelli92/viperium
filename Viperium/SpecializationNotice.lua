local _, addon = ...
-- "Specializzazione sbloccata": told once for each character and profession,
-- when the rank reaches what the game asks for. Until the chapter is opened the
-- first time it blinks on the page of the profession. Who already has a
-- specialization, or has chosen one to follow, is told nothing.
local Spec = addon.Specializations

local Notice = {}
addon.SpecializationNotice = Notice

local professions = { 164, 165, 202 }
local PERIOD = 1.6

-- What is saved of a character: { told = { profession = true }, opened = the same }.
local function marks(core, kind, create)
    local own = Spec.choices(core, create)
    if type(own[kind]) ~= "table" then
        if not create then
            return {}
        end
        own[kind] = {}
    end
    return own[kind]
end

local function toChoose(core, profession)
    return Spec.options(core, profession)[1] ~= nil and not Spec.chosen(core, profession)
end

--- Tells of each profession that has reached its specializations.
function Notice.check(core)
    if not core:verified() then
        return
    end
    for _, profession in ipairs(professions) do
        if not marks(core, "told")[profession] and toChoose(core, profession) then
            marks(core, "told", true)[profession] = true
            core:notify(
                "noticeSpecialization",
                false,
                addon.L.professionNames[profession],
                "specialization:" .. profession,
                "rewardRecipeMaterials",
                tostring(profession)
            )
        end
    end
end

--- Whether the chapter of some professions was never opened and asks for it.
function Notice.fresh(core, ids)
    for _, profession in ipairs(ids) do
        if not marks(core, "opened")[profession] and toChoose(core, profession) then
            return true
        end
    end
    return false
end

--- The chapter of some professions is on the screen.
function Notice.opened(core, ids)
    for _, profession in ipairs(ids) do
        if not marks(core, "opened")[profession] and Spec.options(core, profession)[1] then
            marks(core, "opened", true)[profession] = true
            -- Found by itself: nothing to tell any more.
            marks(core, "told", true)[profession] = true
        end
    end
end

--- Makes the edge of a control blink, or stop.
function Notice.blink(control, on)
    local light = control.blinking
    if not light then
        if not on then
            return
        end
        light = CreateFrame("Frame", nil, control)
        light:SetAllPoints()
        light:SetFrameLevel((control:GetFrameLevel() or 1) + 3)
        addon.Theme.roundGlow(light, addon.Theme.colors.goldBright)
        light:SetScript("OnUpdate", function(_, elapsed)
            light.phase = ((light.phase or 0) + elapsed) % PERIOD
            light:SetAlpha(0.55 + 0.45 * math.cos(light.phase / PERIOD * 2 * math.pi))
        end)
        control.blinking = light
    end
    light:SetShown(on == true)
end
