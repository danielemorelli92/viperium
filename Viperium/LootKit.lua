local _, addon = ...
local Theme, Widgets = addon.Theme, addon.Widgets
local hex = Theme.hex
-- What the windows of the loot of a raid are made of: the panel with golden
-- edges, the medallion of a piece with its clock, the round buttons of the roll
-- and those with cut corners. Drawn by scripts/generate_loot_art.py.
local Kit = {}
addon.LootKit = Kit

local path = "Interface\\AddOns\\Viperium\\"
local sheet = path .. "LootSigns.tga"

Kit.colors = {
    title = hex("#ECD08D"),
    text = hex("#E9E4D4"),
    soft = hex("#A9A793"),
    good = hex("#8FE0B4"),
    warn = hex("#F0B45A"),
    dark = hex("#241806"),
    ring = hex("#5FC795"),
}
local colors = Kit.colors

local cells = {
    N = { 0, 0 },
    G = { 1, 0 },
    P = { 2, 0 },
    ring = { 3, 0 },
    rays = { 0, 1 },
    glow = { 1, 1 },
    skull = { 2, 1 },
    top = { 3, 1 },
    bottom = { 0, 2 },
    gift = { 1, 2 },
    die = { 2, 2 },
    gem = { 3, 2 },
}

function Kit.sign(parent, name, size, layer, sublevel)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK", nil, sublevel)
    texture:SetTexture(sheet)
    Kit.setSign(texture, name)
    texture:SetSize(size, size)
    return texture
end

function Kit.setSign(texture, name, mirrored)
    local cell = cells[name]
    local left, top = cell[1] / 4, cell[2] / 4
    texture:SetTexCoord(mirrored and left + 0.25 or left, mirrored and left or left + 0.25, top, top + 0.25)
end

function Kit.text(parent, size, color, justify)
    local text = Theme.text(parent, "body", color or colors.text)
    if text.SetFont then
        text:SetFont(Theme.fonts.body, size, "")
    end
    text:SetJustifyH(justify or "CENTER")
    return text
end

--- A name of the group in the color of its class.
function Kit.name(night, guid, evening)
    local name, classID = night:nameOf(guid, evening)
    return Theme.colored(name, Theme.classColor(classID))
end

--- Names in a row, at most `most`, then how many are left.
function Kit.names(night, list, most)
    local words = {}
    for index, guid in ipairs(list) do
        if index > most then
            words[#words + 1] = "+" .. #list - most
            break
        end
        words[index] = Kit.name(night, guid)
    end
    return table.concat(words, ", ")
end

--- The name of a piece: nil until the client knows it.
function Kit.itemName(core, id)
    return addon.NameCatalog.itemName(core.platform, id) or addon.L.lootNight.piece:format(id)
end

-- The panel --------------------------------------------------------------------------

local corner = 32
local high, low = hex("#1B372B"), hex("#0D1511")
local light, deep = hex("#F6DDA0"), hex("#86602C")

--- Gives a frame the ground and the golden edges, at least 64 units high.
function Kit.panel(frame)
    local top = Theme.rectangle(frame, high, "BACKGROUND")
    top:SetPoint("TOPLEFT", corner, -4)
    top:SetPoint("TOPRIGHT", -corner, -4)
    top:SetHeight(corner - 4)
    local bottom = Theme.rectangle(frame, low, "BACKGROUND")
    bottom:SetPoint("BOTTOMLEFT", corner, 4)
    bottom:SetPoint("BOTTOMRIGHT", -corner, 4)
    bottom:SetHeight(corner - 4)
    local middle = frame:CreateTexture(nil, "BACKGROUND")
    middle:SetPoint("TOPLEFT", 4, -corner)
    middle:SetPoint("BOTTOMRIGHT", -4, corner)
    Theme.gradient(middle, low, high)
    for _, spot in ipairs({
        { "top", "TOPLEFT" },
        { "top", "TOPRIGHT", true },
        { "bottom", "BOTTOMLEFT" },
        { "bottom", "BOTTOMRIGHT", true },
    }) do
        local texture = Kit.sign(frame, spot[1], corner, "BORDER", 2)
        Kit.setSign(texture, spot[1], spot[3])
        if spot[1] == "bottom" then
            -- Drawn as an upper corner.
            local left, up = cells.bottom[1] / 4, cells.bottom[2] / 4
            texture:SetTexCoord(
                spot[3] and left + 0.25 or left,
                spot[3] and left or left + 0.25,
                up + 0.25,
                up
            )
        end
        texture:SetPoint(spot[2])
    end
    local black, inner = hex("#050807", 0.8), hex("#E3C07A", 0.32)
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local flat = side == "TOP" or side == "BOTTOM"
        local sign = (side == "TOP" or side == "RIGHT") and -1 or 1
        for index, line in ipairs({ { 0.5, 7, black }, { 2.5, 3 }, { 9.5, 1, inner } }) do
            local texture = Theme.rectangle(frame, line[3] or (side == "BOTTOM" and deep or light), "BORDER")
            if texture.SetDrawLayer then
                texture:SetDrawLayer("BORDER", index - 1)
            end
            if flat then
                texture:SetPoint(side .. "LEFT", corner, sign * line[1])
                texture:SetPoint(side .. "RIGHT", -corner, sign * line[1])
                texture:SetHeight(line[2])
            else
                texture:SetPoint("TOP" .. side, sign * line[1], -corner)
                texture:SetPoint("BOTTOM" .. side, sign * line[1], corner)
                texture:SetWidth(line[2])
                if not line[3] then
                    Theme.gradient(texture, deep, light)
                end
            end
        end
    end
end

--- A window over the game: a panel with a medallion on its upper edge. The
--- frame is as high as both, `frame.panel` is the panel.
function Kit.window(width, medal, closed)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("HIGH")
    frame.lift = medal and math.floor(medal / 2) or 0
    frame:SetWidth(width)
    local panel = CreateFrame("Button", nil, frame)
    panel:SetPoint("TOPLEFT", 0, -frame.lift)
    panel:SetPoint("BOTTOMRIGHT")
    Theme.solid(panel)
    Kit.panel(panel)
    frame.panel = panel
    if medal then
        frame.medal = Kit.medal(frame, medal, true, panel)
        frame.medal:SetPoint("CENTER", panel, "TOP", 0, -4)
        frame.medal:SetFrameLevel((panel:GetFrameLevel() or 1) + 3)
        frame.medal.time:SetFrameLevel((panel:GetFrameLevel() or 1) + 4)
    end
    local close = CreateFrame("Button", nil, panel)
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -18, -14)
    close.leadsBack = "close" -- what B presses (GamepadPage.lua)
    close.sign = Theme.icon(close, "close", 12, colors.soft)
    close.sign:SetPoint("CENTER")
    close:SetScript("OnEnter", function()
        close.sign:SetVertexColor(unpack(colors.title))
    end)
    close:SetScript("OnLeave", function()
        close.sign:SetVertexColor(unpack(colors.soft))
    end)
    close:SetScript("OnClick", closed)
    frame.close = close
    function frame.setHeight(_, height)
        frame:SetHeight(height + frame.lift)
    end
    return frame
end

-- The medallion ------------------------------------------------------------------------

local function round(parent, texture, size)
    if parent.CreateMaskTexture and texture.AddMaskTexture then
        local mask = parent:CreateMaskTexture()
        mask:SetTexture(Theme.discTexture, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetSize(size, size)
        mask:SetPoint("CENTER", texture)
        texture:AddMaskTexture(mask)
    end
end
Kit.round = round

--- A piece in a golden ring, with its tooltip. `large` adds the clock:
--- medal:clock(ends, seconds) and medal:clock(); `ground` is the panel that has
--- the rays, under its words.
function Kit.medal(parent, size, large, ground)
    local medal = CreateFrame("Button", nil, parent)
    medal:SetSize(size, size)
    if ground then
        for key, share in pairs({ rays = 2.2, glow = 2 }) do
            medal[key] = Kit.sign(ground, key, size * share, "BACKGROUND", 5)
            medal[key]:SetPoint("CENTER", medal)
            medal[key]:SetAlpha(0.35)
        end
    end
    Theme.disc(medal, math.floor(size * 0.94), hex("#0A100D"), "BORDER", 0):SetPoint("CENTER")
    local inside = math.floor(size * (large and 0.7 or 0.86))
    Widgets.itemIcon(medal, inside, 0)
    medal.itemIcon:ClearAllPoints()
    medal.itemIcon:SetPoint("CENTER")
    medal.itemIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    round(medal, medal.itemIcon, inside)
    medal.skull = Kit.sign(medal, "skull", math.floor(size * 0.92), "ARTWORK", 1)
    medal.skull:SetPoint("CENTER")
    medal.skull:Hide()
    medal.ring = Kit.sign(medal, "ring", size, "OVERLAY")
    medal.ring:SetPoint("CENTER")

    --- Shows a piece, or the skull of a boss without one.
    function medal.set(_, id, link)
        medal.skull:SetShown(id == nil)
        Widgets.setItem(medal, id, link)
        local quality = id and Theme.itemQuality(id)
        if ground then
            local color = quality and Theme.qualityColor(quality) or colors.title
            medal.rays:SetVertexColor(unpack(color))
            medal.glow:SetVertexColor(unpack(color))
        end
        return Theme.qualityColor(quality)
    end
    if large then
        local clock = CreateFrame("Cooldown", nil, medal, "CooldownFrameTemplate")
        clock:SetSize(size * 0.88, size * 0.88)
        clock:SetPoint("CENTER")
        clock:SetFrameLevel((medal:GetFrameLevel() or 1) + 1)
        clock:SetSwipeTexture(path .. "LootRing.tga")
        clock:SetSwipeColor(unpack(colors.ring))
        clock:SetDrawEdge(false)
        clock:SetDrawBling(false)
        clock:SetHideCountdownNumbers(true)
        clock.noCooldownCount = true
        clock:EnableMouse(false)
        clock:Hide()
        medal.time = clock
        function medal.clock(_, ends, seconds)
            clock:SetShown(ends ~= nil)
            if not ends then
                medal.ends = nil
            elseif not medal.ends or math.abs(medal.ends - ends) > 0.3 or medal.lasts ~= seconds then
                medal.ends, medal.lasts = ends, seconds
                clock:SetCooldown(ends - seconds, seconds)
            end
        end
    end
    return medal
end

-- Buttons ----------------------------------------------------------------------------------

-- What a button says, as one of the client tells it: the line of the joystick
-- asks (GamepadPage.lua).
local function caption(button)
    return button.label:GetText()
end

--- The round button of a choice, "N", "G" or "P", with its name under it. It
--- grows a little under the pointer.
function Kit.choice(parent, kind, size, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    if kind == "N" then
        button.glow = Kit.sign(button, "glow", size * 1.8, "BACKGROUND")
        button.glow:SetPoint("CENTER")
        button.glow:SetVertexColor(1, 0.83, 0.5)
        button.glow:SetAlpha(0.35)
    end
    local art = Kit.sign(button, kind, size, "ARTWORK")
    art:SetPoint("CENTER")
    local large = kind == "N"
    button.label = Kit.text(button, large and 17 or 14, kind == "P" and colors.soft or colors.title)
    button.label:SetPoint("TOP", button, "BOTTOM", 0, large and -6 or -4)
    button.label:SetWordWrap(false)
    button.GetText = caption
    button:SetScript("OnEnter", function()
        art:SetSize(size * 1.06, size * 1.06)
    end)
    button:SetScript("OnLeave", function()
        art:SetSize(size, size)
    end)
    button:SetScript("OnClick", onClick)
    return button
end

local forms = {
    primary = { 0, 0, colors.text },
    plain = { 0.5, 0, colors.title },
    gold = { 0, 0.125, colors.dark },
    outline = { 0.5, 0.125, colors.text },
}

-- The ends keep their shape, the middle stretches.
local function plate(frame, height, layer)
    local cap, list = height / 4, {}
    for index, part in ipairs({ { 0, 1 / 16 }, { 1 / 16, 7 / 16 }, { 7 / 16, 0.5 } }) do
        local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
        texture:SetTexture(sheet)
        texture.part = part
        texture:SetHeight(height)
        if index ~= 2 then
            texture:SetWidth(cap * 2)
        end
        list[index] = texture
    end
    list[1]:SetPoint("LEFT")
    list[3]:SetPoint("RIGHT")
    list[2]:SetPoint("LEFT", list[1], "RIGHT")
    list[2]:SetPoint("RIGHT", list[3], "LEFT")
    function frame.form(_, kind, tint)
        local form = forms[kind]
        -- A pixel inside its cell: the client blends in the one beside it.
        local pixel = 1 / 512
        for index, texture in ipairs(list) do
            texture:SetTexCoord(
                form[1] + texture.part[1] + (index == 1 and pixel or 0),
                form[1] + texture.part[2] - (index == 3 and pixel or 0),
                0.75 + form[2] + pixel,
                0.875 + form[2] - pixel
            )
            texture:SetVertexColor(unpack(tint or { 1, 1, 1, 1 }))
        end
        frame.label:SetTextColor(unpack(kind == "outline" and tint or form[3]))
    end
end

--- A button with cut corners: "primary" or "plain", with a sign or not.
function Kit.button(parent, kind, height, size, onClick, sign)
    local button = CreateFrame("Button", nil, parent)
    button:SetHeight(height)
    button.label = Kit.text(button, size)
    button.label:SetWordWrap(false)
    button.GetText = caption
    plate(button, height)
    button:form(kind)
    if sign then
        button.sign = Kit.sign(button, sign, math.floor(height * 0.66))
        button.sign:SetPoint("LEFT", math.floor(height * 0.24), 0)
        button.label:SetPoint("LEFT", button.sign, "RIGHT", 2, 0)
        button.label:SetPoint("RIGHT", -8, 0)
    else
        button.label:SetPoint("LEFT", 8, 0)
        button.label:SetPoint("RIGHT", -8, 0)
    end
    local shine = button:CreateTexture(nil, "HIGHLIGHT")
    shine:SetPoint("TOPLEFT", 6, -3)
    shine:SetPoint("BOTTOMRIGHT", -6, 3)
    shine:SetColorTexture(1, 1, 1, 0.07)
    button:SetScript("OnClick", onClick)
    return button
end

--- What a piece is for the player.
function Kit.badge(parent)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetHeight(24)
    badge.label = Kit.text(badge, 12)
    badge.label:SetPoint("CENTER")
    badge.label:SetWordWrap(false)
    plate(badge, 24)
    function badge.set(_, fit, text)
        Theme.setText(badge.label, text)
        badge:SetWidth(math.ceil(Theme.textWidth(badge.label, 7)) + 22)
        if fit == "bis" then
            badge:form("gold")
        else
            badge:form("outline", fit == "build" and colors.good or colors.soft)
        end
    end
    return badge
end

--- A button that is only words, for what must not be pressed by mistake.
function Kit.quiet(parent, size, color, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetHeight(24)
    button.label = Kit.text(button, size, color)
    button.label:SetPoint("CENTER")
    button.label:SetWordWrap(false)
    button.GetText = caption
    function button.set(_, text)
        Theme.setText(button.label, text)
        button:SetWidth(math.ceil(Theme.textWidth(button.label, 7)) + 16)
    end
    button:SetScript("OnEnter", function()
        button.label:SetTextColor(unpack(colors.text))
    end)
    button:SetScript("OnLeave", function()
        button.label:SetTextColor(unpack(color))
    end)
    button:SetScript("OnClick", onClick)
    return button
end

--- A band of light that fades at its ends, on the ground of a row under its
--- words: it goes `over` units above and below. Returns what shows and hides it.
function Kit.band(row, over)
    local clear, full = hex("#2C8059", 0), hex("#2C8059", 0.8)
    local left = row:CreateTexture(nil, "BACKGROUND")
    left:SetPoint("TOPLEFT", 0, over or 0)
    left:SetPoint("BOTTOMRIGHT", row, "BOTTOM", 0, -(over or 0))
    Theme.gradient(left, clear, full, "HORIZONTAL")
    local right = row:CreateTexture(nil, "BACKGROUND")
    right:SetPoint("TOPLEFT", row, "TOP", 0, over or 0)
    right:SetPoint("BOTTOMRIGHT", 0, -(over or 0))
    Theme.gradient(right, full, clear, "HORIZONTAL")
    return function(shown)
        left:SetShown(shown)
        right:SetShown(shown)
    end
end

--- A heading between two golden lines with a gem.
function Kit.divider(parent)
    local divider = CreateFrame("Frame", nil, parent)
    divider:SetHeight(24)
    divider.label = Kit.text(divider, 15, colors.title)
    divider.label:SetPoint("CENTER")
    divider.label:SetWordWrap(false)
    local clear, gold = hex("#D9AE5F", 0), hex("#D9AE5F", 0.9)
    for index, side in ipairs({ "LEFT", "RIGHT" }) do
        local gem = Kit.sign(divider, "gem", 12)
        gem:SetPoint("CENTER", divider.label, side, index == 1 and -22 or 22, 0)
        local line = divider:CreateTexture(nil, "ARTWORK")
        line:SetHeight(1)
        line:SetPoint(side)
        line:SetPoint(index == 1 and "RIGHT" or "LEFT", gem, "CENTER")
        Theme.gradient(line, index == 1 and clear or gold, index == 1 and gold or clear, "HORIZONTAL")
    end
    return divider
end
