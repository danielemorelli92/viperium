local _, addon = ...
local L, Theme, Keys = addon.L, addon.Theme, addon.GamepadKeys
local colors = Theme.colors

-- What each button of the joystick does, the same in every page: shown over the
-- window the first time it is used with the joystick, then from Opzioni.
local Lesson = { width = 860, row = 50 }
addon.GamepadLesson = Lesson

-- In two columns, with the words in L.gamepadLesson.
local columns = {
    { { "CROSS" }, { "PAD1" }, { "PAD2" }, { "PAD3" }, { "PAD4" } },
    {
        { "PADLSHOULDER", "PADRSHOULDER" },
        { "PADLTRIGGER", "PADRTRIGGER" },
        { "RIGHT" },
        { "PADFORWARD" },
        { "PADBACK" },
    },
}

local function picture(self, parent, button, size)
    local texture = parent:CreateTexture(nil, "ARTWORK")
    texture:SetSize(size, size)
    self.pictures[#self.pictures + 1] = { texture, button }
    return texture
end

local function words(parent, left, top, entry)
    local title = Theme.text(parent, "body", colors.text)
    title:SetPoint("TOPLEFT", left, top)
    title:SetText(entry[1])
    if entry[2] then
        local detail = Theme.text(parent, "meta", colors.muted)
        detail:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
        detail:SetText(entry[2])
        return detail
    end
end

-- How Viperium is opened while playing: two keys together.
local function opener(self, index)
    local entry, box = L.gamepadLesson.openers[index], CreateFrame("Frame", nil, self.card)
    Theme.roundBox(box, colors.surface, colors.divider)
    box:SetSize((Lesson.width - 40 - 16) / 2, 76)
    box.keys = { box:CreateTexture(nil, "ARTWORK"), box:CreateTexture(nil, "ARTWORK") }
    for place, key in ipairs(box.keys) do
        key:SetSize(30, 30)
        key:SetPoint("LEFT", place == 1 and 14 or 64, 0)
    end
    local plus = Theme.text(box, "panel", colors.secondary)
    plus:SetPoint("LEFT", 50, 0)
    plus:SetText("+")
    box.detail = words(box, 108, -20, entry)
    return box
end

local function build(parent)
    local shade = CreateFrame("Frame", nil, parent)
    shade:SetFrameStrata("FULLSCREEN_DIALOG")
    shade:EnableMouse(true)
    Theme.shadeWindow(shade)
    local card = CreateFrame("Frame", nil, shade)
    Theme.raise(card, colors.window)
    card:SetPoint("CENTER")
    local self = { shade = shade, card = card, pictures = {} }
    local title = Theme.text(card, "bar", colors.goldBright)
    title:SetPoint("TOPLEFT", 20, -18)
    title:SetText(L.gamepadLesson.title)
    local half = Lesson.width / 2
    for side, list in ipairs(columns) do
        for index, buttons in ipairs(list) do
            local left, top = 20 + (side - 1) * (half - 10), -58 - (index - 1) * Lesson.row
            for place, button in ipairs(buttons) do
                -- One button stands where the second of a pair does.
                local at = left + (side == 2 and #buttons == 1 and 36 or (place - 1) * 36)
                picture(self, card, button, 30):SetPoint("TOPLEFT", at, top)
            end
            local entry = L.gamepadLesson[side == 1 and "left" or "right"][index]
            words(card, left + (side == 2 and 80 or 44), top - (entry[2] and 0 or 7), entry)
        end
    end
    local y = -58 - #columns[1] * Lesson.row - 8
    self.openers = { opener(self, 1), opener(self, 2) }
    self.openers[1]:SetPoint("TOPLEFT", 20, y)
    self.openers[2]:SetPoint("TOPRIGHT", -20, y)
    -- With the two keys taken by something else.
    self.sticks = Theme.text(card, "body", colors.text)
    self.sticks:SetPoint("TOPLEFT", 20, y - 28)
    self.sticks:SetText(L.gamepadWheel.sticks)
    self.done = Theme.actionButton(card, "primary", L.gamepadLesson.done, 150, function()
        shade:Hide()
    end, 34)
    self.done:SetPoint("BOTTOMRIGHT", -20, 16)
    card:SetSize(Lesson.width, -y + 76 + 16 + 34 + 16)
    return self
end

-- The pictures and the words of the joystick in use.
local function dress(self, platform)
    for _, entry in ipairs(self.pictures) do
        entry[1]:SetAtlas(Keys.atlas(platform, entry[2]))
    end
    for index, name in ipairs({ "wheel", "take" }) do
        local keys = { addon.GamepadWheel.chord(name) }
        for place, key in ipairs(self.openers[index].keys) do
            key:SetAtlas(Keys.atlas(platform, keys[place]))
        end
    end
    self.openers[1].detail:SetText(
        addon.GamepadWheel.single and L.gamepadLesson.share or L.gamepadLesson.openers[1][2]
    )
end

--- Another joystick was connected.
function Lesson.pictures(platform)
    if Lesson.shown then
        dress(Lesson.shown, platform)
    end
end

--- Shows it over the window, or alone over the game in the rehearsal.
function Lesson.open(platform, parent)
    Lesson.shown = Lesson.shown or build(parent)
    local self = Lesson.shown
    self.shade:SetParent(parent)
    self.shade:SetFrameStrata("FULLSCREEN_DIALOG")
    self.shade:ClearAllPoints()
    self.shade:SetAllPoints(parent)
    dress(self, platform)
    local keys = addon.GamepadWheel.complete or not addon.GamepadWheel.active
    for _, box in ipairs(self.openers) do
        box:SetShown(keys)
    end
    self.sticks:SetShown(not keys)
    self.shade:Show()
end

function Lesson.close()
    if Lesson.shown then
        Lesson.shown.shade:Hide()
    end
end
