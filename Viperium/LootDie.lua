local _, addon = ...
-- The die with a hundred faces: it rolls through the window and stops on the
-- number of `/roll`. It starts only when the server has given the number, and
-- never shows another one: with a number that the client hides the face stays
-- empty, or the client writes it by itself.
local Theme, Kit = addon.Theme, addon.LootKit
local Die = { rolls = 2.25, rests = 0.45, lasts = 4.4 }
addon.LootDie = Die

local path = "Interface\\AddOns\\Viperium\\LootDie"
local frames, columns = 64, 8
-- From the place where it stops, and the size: the same way of
-- scripts/loot_art/draw.js, which turns the die as it goes.
local way = { { -30, 10 }, { 116, 4 }, { -114, -14 }, { 0, 0 } }
local radius, still = 38, 56

-- In sight at the end of the first film: a result among these takes the second,
-- which has other numbers there, so that none is on the die twice.
local seen = {}
for _, value in ipairs({
    2,
    6,
    10,
    13,
    14,
    17,
    21,
    22,
    25,
    26,
    30,
    32,
    34,
    36,
    37,
    41,
    45,
    49,
    51,
    53,
    56,
    57,
    60,
    64,
    68,
    72,
    75,
    76,
    79,
    80,
    83,
    84,
    88,
    91,
    94,
    95,
    98,
    99,
}) do
    seen[value] = true
end

--- The film for a result.
function Die.film(value)
    return type(value) == "number" and seen[value] and "B" or "A"
end

local lengths, whole = {}, 0
for index = 2, #way do
    local x, y = way[index][1] - way[index - 1][1], way[index][2] - way[index - 1][2]
    lengths[index] = math.sqrt(x * x + y * y)
    whole = whole + lengths[index]
end

--- Where the die is at `part` of its way, from 0 to 1.
function Die.at(part)
    local gone = (1 - (1 - part) ^ 1.9) * whole
    for index = 2, #way do
        if gone <= lengths[index] or index == #way then
            local share = math.min(1, gone / lengths[index])
            local from, to = way[index - 1], way[index]
            return from[1] + (to[1] - from[1]) * share, from[2] + (to[2] - from[2]) * share
        end
        gone = gone - lengths[index]
    end
end

local function write(region, value)
    -- A hidden number is not ours to read, only to hand to the client.
    if not pcall(region.SetText, region, value) then
        region:SetText("")
    end
end

--- The die on `parent`, its resting place in the middle of it.
function Die.new(parent)
    local die = CreateFrame("Frame", nil, parent)
    die:SetSize(still * 2, still * 2)
    local glow = Kit.sign(die, "glow", 260, "BACKGROUND")
    glow:SetPoint("CENTER")
    glow:SetVertexColor(1, 0.83, 0.5)
    local rays = Kit.sign(die, "rays", 230, "BACKGROUND", 1)
    rays:SetPoint("CENTER")
    rays:SetVertexColor(1, 0.89, 0.63)
    local shadow = Theme.disc(die, radius * 2, { 0, 0, 0, 0.45 }, "BORDER")
    local ball = CreateFrame("Frame", nil, die)
    local film = ball:CreateTexture(nil, "ARTWORK")
    film:SetPoint("CENTER")
    if ball.CreateMaskTexture and film.AddMaskTexture then
        local mask = ball:CreateMaskTexture()
        mask:SetTexture(Theme.discTexture, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetPoint("TOPLEFT")
        mask:SetPoint("BOTTOMRIGHT")
        film:AddMaskTexture(mask)
    end
    local face = Kit.text(ball, 11, Theme.hex("#5B3A08"))
    face:SetPoint("CENTER")
    local number = Kit.text(die, 64, Kit.colors.title)
    if number.SetFont then
        number:SetFont(Theme.fonts.body, 64, "THICKOUTLINE")
    end
    number:SetPoint("CENTER")

    -- The ball at a place, its picture larger than it as the sheet has room around.
    local function show(size, x, y, margin)
        ball:SetSize(size * 2, size * 2)
        ball:ClearAllPoints()
        ball:SetPoint("CENTER", die, "CENTER", x, y)
        film:SetSize(size * 2 * margin, size * 2 * margin)
    end

    --- Draws the moment `age` seconds from the start.
    function die.draw(_, age)
        die.age = age
        local part = math.min(1, age / Die.rolls)
        local rolling = part < 1
        if rolling then
            local x, y = Die.at(part)
            local hop = math.abs(math.sin(part * math.pi * 3)) * (1 - part) * 34
            local index = math.min(frames - 1, math.floor(part * frames))
            if die.shown ~= "film" then
                die.shown = "film"
                film:SetTexture(path .. die.film .. ".blp")
            end
            local column, row = index % columns, math.floor(index / columns)
            film:SetTexCoord(column / columns, (column + 1) / columns, row / columns, (row + 1) / columns)
            show(radius * (1 + hop / 110), x, y + hop * 0.5, 64 / 60)
            shadow:ClearAllPoints()
            shadow:SetPoint("CENTER", die, "CENTER", x + 5 + hop * 0.4, y - radius * 0.72 - hop * 0.3)
            shadow:SetSize(radius * 1.9, radius * 0.85)
        elseif die.shown ~= "still" then
            die.shown = "still"
            film:SetTexture(path .. die.film .. "Still.blp")
            film:SetTexCoord(0, 1, 0, 1)
        end
        shadow:SetShown(rolling)
        local rest = age - Die.rolls
        local grown = math.max(0, math.min(1, rest / 0.3))
        if not rolling then
            show(radius + (still - radius) * grown, 0, 0, 128 / 120)
        end
        -- Then the number leaves the face and takes the place of the die.
        local out = math.max(0, math.min(1, (rest - Die.rests) / 0.35))
        ball:SetAlpha(1 - 0.72 * out)
        face:SetShown(rest > 0.1 and out < 0.3)
        number:SetAlpha(out)
        glow:SetAlpha(0.45 * grown + 0.2 * out)
        rays:SetAlpha(0.32 * out)
    end

    --- Rolls to `value`, which the client may hide.
    function die.play(_, value, secret)
        die.film, die.shown = secret and "A" or Die.film(value), nil
        write(face, secret and "" or value)
        write(number, value)
        die:draw(0)
        die:Show()
    end
    die:SetScript("OnUpdate", function(_, elapsed)
        if die.age and die.age < Die.lasts then
            die:draw(die.age + (elapsed or 0))
        end
    end)
    die:Hide()
    return die
end
