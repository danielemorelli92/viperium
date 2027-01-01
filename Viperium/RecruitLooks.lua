local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
-- The three looks of the button that writes in General: a box with the text, one
-- line, a round button. RecruitHud puts the chosen one on screen, the page shows
-- them side by side for the first choice. Each has the way out always in sight.
local Looks = {}
addon.RecruitLooks = Looks

Looks.width = 304
local PAD, HEADER = 11, 36
local dull = { 0.37, 0.46, 0.42, 1 }

function Looks.clock(seconds)
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

--- What a look shows for a state of the service: { zone, line, short, note,
--- button, buttonShort, on, tone, fraction, quote }. `name(guid)` is a member.
function Looks.describe(state, name)
    local texts = L.recruit
    local zone = Widgets.display(state.zone or texts.elsewhere)
    local view = {
        zone = zone,
        button = texts.send,
        buttonShort = texts.sendShort,
        on = false,
        fraction = 0,
        tone = colors.text,
        quote = state.text and texts.quote:format(Widgets.display(state.text.text)) or nil,
    }
    local kind = state.kind
    if kind == "mine" then
        view.on, view.tone = true, colors.successText
        view.line = state.left and texts.yoursLeft:format(state.left) or texts.yours
        view.short = state.left and texts.yoursShort:format(state.left) or texts.yours
        view.note = texts.click
        view.fraction = state.left and state.left / state.total or 1
    elseif kind == "wait" then
        view.line, view.short = texts.lastBy:format(name(state.last)), texts.waiting
        view.button = texts.again:format(Looks.clock(state.left))
        view.buttonShort = Looks.clock(state.left)
        view.note, view.fraction, view.held = view.button, state.left / state.total, true
        view.left, view.total = state.left, state.total
    elseif kind == "other" then
        local member = state.member
        view.line = texts.turnOf:format(name(member.guid))
        view.short = texts.turnShort:format((name(member.guid):match("^%S+")))
    elseif kind == "sending" then
        view.line, view.short = texts.sending, texts.sending
    else
        -- nowhere, channel, arriving, recruiter, campaign
        view.line, view.short, view.note = texts[kind], texts[kind], texts[kind .. "Long"]
        view.quote = nil
    end
    return view
end

local function ground(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetWidth(Looks.width)
    Theme.rectangle(frame, { 0.043, 0.063, 0.055, 0.95 }, "BACKGROUND"):SetAllPoints()
    frame.edges = Theme.outline(frame, colors.frame)
    return frame
end

local function leaveButton(parent, actions, height)
    return Theme.actionButton(parent, "red", L.recruit.leave, 46, actions.leave, height)
end

local function gear(parent, actions, size)
    local control = Theme.iconButton(parent, "options", L.recruit.settings, size, function(button)
        actions.tune(button)
    end)
    control.fill:SetColorTexture(0, 0, 0, 0)
    control.edge:Hide()
    control.lip:Hide()
    return control
end

local function setSend(control, view, caption)
    if control.shownCaption ~= caption or control.shownOn ~= view.on then
        control.shownCaption, control.shownOn = caption, view.on
        control:SetText(caption)
        Theme.setText(control.label, caption)
        Theme.styleButton(control, "primary")
        control:SetEnabled(view.on)
        -- The hint says why it waits.
        control:SetMotionScriptsWhileDisabled(true)
    end
end

--- The text before it is sent, a line, the button: { frame, handle, show(view) }.
function Looks.box(parent, actions)
    local frame = ground(parent)
    local header = CreateFrame("Button", nil, frame)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    Theme.rectangle(header, colors.header, "BACKGROUND"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    local badge = Theme.icon(header, "announcements", 20, colors.goldTitle)
    badge:SetPoint("LEFT", PAD, 0)
    local leave = leaveButton(header, actions, 24)
    leave:SetPoint("RIGHT", -PAD, 0)
    local tune = gear(header, actions, 24)
    tune:SetPoint("RIGHT", leave, "LEFT", -6, 0)
    frame.zone = Theme.text(header, "panel", colors.goldTitle)
    frame.zone:SetPoint("LEFT", badge, "RIGHT", 8, 0)
    frame.zone:SetPoint("RIGHT", tune, "LEFT", -6, 0)
    frame.zone:SetWordWrap(false)
    frame.line = Theme.text(frame, "body", colors.text)
    frame.line:SetPoint("TOPLEFT", PAD, -(HEADER + 11))
    frame.line:SetWidth(Looks.width - 2 * PAD)
    frame.line:SetWordWrap(false)
    frame.quote = Theme.text(frame, "meta", colors.secondary)
    frame.quote:SetPoint("TOPLEFT", PAD, -(HEADER + 32))
    frame.quote:SetWidth(Looks.width - 2 * PAD)
    frame.quote:SetWordWrap(true)
    frame.send = Theme.actionButton(frame, "primary", "", Looks.width - 2 * PAD, actions.send, 28)
    frame.track = Theme.progress(frame, 5, colors.success)
    frame.track:SetWidth(Looks.width - 2 * PAD)
    frame.leave, frame.tune, frame.handle = leave, tune, header
    function frame.show(_, view)
        Theme.setText(frame.zone, view.zone)
        Theme.setText(frame.line, view.line)
        frame.line:SetTextColor(unpack(view.tone))
        local quote = view.on and view.quote or view.note and not view.held and view.note or ""
        Theme.setText(frame.quote, quote)
        local y = HEADER + 32
        if quote ~= "" then
            y = y + math.ceil(frame.quote:GetStringHeight() or 14) + 10
        end
        frame.send:ClearAllPoints()
        frame.send:SetPoint("TOPLEFT", PAD, -y)
        setSend(frame.send, view, view.button)
        y = y + 28
        local timed = view.on and view.fraction < 1
        frame.track:SetShown(timed)
        if timed then
            frame.track:ClearAllPoints()
            frame.track:SetPoint("TOPLEFT", PAD, -(y + 9))
            Theme.setProgress(frame.track, view.fraction, Looks.width - 2 * PAD)
            y = y + 14
        end
        frame:SetHeight(y + PAD)
    end
    return frame
end

--- One line; the text is in the hint of the button.
function Looks.bar(parent, actions)
    local frame = ground(parent)
    frame:SetHeight(38)
    local handle = CreateFrame("Button", nil, frame)
    handle:SetAllPoints()
    local badge = Theme.icon(handle, "announcements", 18, colors.goldTitle)
    badge:SetPoint("LEFT", 9, 0)
    local over = CreateFrame("Frame", nil, frame)
    over:SetAllPoints()
    over:SetFrameLevel((handle:GetFrameLevel() or 1) + 2)
    local leave = leaveButton(over, actions, 24)
    leave:SetPoint("RIGHT", -7, 0)
    local tune = gear(over, actions, 24)
    tune:SetPoint("RIGHT", leave, "LEFT", -4, 0)
    frame.send = Theme.actionButton(over, "primary", "", 52, actions.send, 24)
    frame.send:SetPoint("RIGHT", tune, "LEFT", -4, 0)
    frame.zone = Theme.text(over, "meta", colors.text)
    frame.zone:SetPoint("TOPLEFT", 35, -5)
    frame.zone:SetPoint("RIGHT", frame.send, "LEFT", -6, 0)
    frame.zone:SetWordWrap(false)
    frame.line = Theme.text(over, "meta", colors.secondary)
    frame.line:SetPoint("TOPLEFT", 35, -19)
    frame.line:SetPoint("RIGHT", frame.send, "LEFT", -6, 0)
    frame.line:SetWordWrap(false)
    frame.fill = Theme.rectangle(over, colors.success, "OVERLAY")
    frame.fill:SetPoint("BOTTOMLEFT", 1, 1)
    frame.fill:SetHeight(3)
    frame.leave, frame.tune, frame.handle = leave, tune, handle
    function frame.show(_, view)
        Theme.setText(frame.zone, view.zone)
        Theme.setText(frame.line, view.short)
        frame.line:SetTextColor(unpack(view.on and view.tone or colors.secondary))
        setSend(frame.send, view, view.buttonShort)
        local timed = view.on and view.fraction < 1
        frame.fill:SetShown(timed)
        if timed then
            frame.fill:SetWidth(math.max(1, (Looks.width - 2) * view.fraction))
        end
    end
    return frame
end

local SIZE = 62
-- Seconds of a breath of the ring.
local PULSE = 1.6

-- Ready: a smooth ring around the button that breathes, with a soft halo.
local function readyRing(frame)
    local ready = CreateFrame("Frame", nil, frame)
    ready:SetAllPoints()
    ready:SetFrameLevel(frame:GetFrameLevel() or 1)
    local halo = Theme.disc(ready, SIZE + 12, colors.goldTitle, "BACKGROUND", 0)
    halo:SetPoint("CENTER")
    local ring = Theme.disc(ready, SIZE, colors.goldTitle, "BACKGROUND", 1)
    ring:SetPoint("CENTER")
    local phase = 0
    local function breathe(_, elapsed)
        phase = (phase + elapsed) % PULSE
        local light = 0.5 + 0.5 * math.cos(phase / PULSE * 2 * math.pi)
        ring:SetAlpha(0.45 + 0.55 * light)
        halo:SetAlpha(0.3 * light)
    end
    breathe(nil, 0)
    ready:SetScript("OnUpdate", breathe)
    ready:Hide()
    return ready
end

-- While the zone waits, a whole ring that fills as the time goes by. The client
-- draws it: the button on top leaves only its edge in sight. Returns the ring and
-- follow(left, total, now), which starts it or hides it.
local function waitRing(frame, level)
    local wait = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
    wait:SetAllPoints()
    wait:SetFrameLevel(level)
    wait:SetSwipeTexture(Theme.discTexture)
    wait:SetSwipeColor(unpack(dull))
    wait:SetDrawEdge(false)
    wait:SetDrawBling(false)
    wait:SetHideCountdownNumbers(true)
    wait:SetReverse(true)
    -- Addons that write the seconds over every cooldown leave this one alone.
    wait.noCooldownCount = true
    wait:EnableMouse(false)
    wait:Hide()
    local ends, lasts
    return wait,
        function(left, total, now)
            wait:SetShown(left ~= nil)
            if not left then
                ends = nil
                return
            end
            -- The clock of the server goes by whole seconds: only a real change
            -- starts the ring again, so that it runs smoothly.
            if not ends or lasts ~= total or math.abs(now + left - ends) > 1.5 then
                ends, lasts = now + left, total
                wait:SetCooldown(ends - total, total)
            end
        end
end

--- The smallest: a click sends, the words are in the hint.
function Looks.round(parent, actions)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(SIZE, SIZE)
    local control = CreateFrame("Button", nil, frame)
    control:SetSize(SIZE - 12, SIZE - 12)
    control:SetPoint("CENTER")
    Theme.disc(control, SIZE - 10, colors.frame, "BORDER", 0):SetPoint("CENTER")
    Theme.disc(control, SIZE - 14, colors.railSolid, "BORDER", 1):SetPoint("CENTER")
    local glow = Theme.disc(control, SIZE - 14, colors.hover, "HIGHLIGHT")
    glow:SetPoint("CENTER")
    frame.icon = Theme.icon(control, "announcements", 28, colors.goldTitle)
    frame.icon:SetPoint("CENTER")
    -- The handle too: a disabled button would neither be dragged nor say why it
    -- waits, and the click that ends a drag sends nothing.
    control:SetScript("OnMouseDown", function()
        frame.moved = nil
    end)
    control:SetScript("OnClick", function()
        if frame.on and not frame.moved then
            actions.send()
        end
    end)
    local level = frame:GetFrameLevel() or 1
    frame.ready = readyRing(frame)
    local wait, follow = waitRing(frame, level + 1)
    local track = Theme.disc(frame, SIZE, dull, "BACKGROUND")
    track:SetPoint("CENTER")
    track:SetAlpha(0.22)
    frame.wait, frame.track = wait, track
    control:SetFrameLevel(level + 2)
    local over = CreateFrame("Frame", nil, frame)
    over:SetAllPoints()
    over:SetFrameLevel((control:GetFrameLevel() or 1) + 3)
    local function small(name, tip, fill, action, point, x, y)
        local button = CreateFrame("Button", nil, over)
        button:SetSize(20, 20)
        button:SetPoint("CENTER", over, point, x, y)
        Theme.disc(button, 20, colors.frame, "BORDER", 0):SetPoint("CENTER")
        Theme.disc(button, 17, fill, "BORDER", 1):SetPoint("CENTER")
        Theme.icon(button, name, 11, colors.goldBright):SetPoint("CENTER")
        button:SetScript("OnClick", function()
            action(button)
        end)
        Theme.hint(button, tip)
        return button
    end
    frame.leave = small(
        "close",
        L.recruit.leaveCampaign,
        Theme.buttonStyles.red.fill,
        actions.leave,
        "TOPRIGHT",
        -4,
        -5
    )
    frame.tune = small("options", L.recruit.settings, colors.railSolid, actions.tune, "BOTTOMRIGHT", -4, 5)
    frame.send, frame.handle = control, control
    function frame.show(_, view)
        frame.icon:SetAlpha(view.on and 1 or 0.4)
        frame.on = view.on
        glow:SetAlpha(view.on and 1 or 0)
        frame.ready:SetShown(view.on)
        track:SetShown(not view.on)
        follow(not view.on and view.now and view.left or nil, view.total, view.now)
    end
    return frame
end
