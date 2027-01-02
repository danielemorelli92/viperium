local _, addon = ...
local Theme = addon.Theme
local colors = Theme.colors

-- The window on the whole screen, while it has the joystick: no menu on the
-- left, no buttons in the bar, only the page between its name and the line of
-- the buttons. Who plays so sits further away, and the wheel takes the place of
-- the menu. With the mouse the window stays as the player left it.
--
-- Everything that says how large it is stands here. Lengths in units of the
-- window: the screen is always `height` of them high, whatever its pixels.
local Stage = {
    height = 790,
    top = 10, -- over the bar
    foot = 52, -- the line of the buttons
    margin = 44, -- left and right of a page
    widest = 1600, -- on a wider screen the page stays in the middle
    sign = 26, -- the pictures of the buttons
    zoom = 1.35, -- what is the same as with the mouse, for who sits further away
    look = 0.5, -- seconds between two looks at a question of the client
    patience = 120, -- how long the page waits for its answer
}
addon.GamepadStage = Stage

-- What the game asks the player needs the joystick, and the page would be over
-- it: every question that comes without being looked for. The page comes back
-- with the answer only after those that leave the player where they were: after
-- the others they are in a fight, or somewhere else.
local asked = {
    PARTY_INVITE_REQUEST = "back",
    GROUP_INVITE_CONFIRMATION = "back", -- somebody wants to join the group
    LFG_ROLE_CHECK_SHOW = "back",
    ROLE_POLL_BEGIN = "back",
    START_LOOT_ROLL = "back",
    QUEST_DETAIL = "back", -- shared by a companion
    QUEST_ACCEPT_CONFIRM = "back",
    TRADE_SHOW = "back",
    LFG_PROPOSAL_SHOW = "away",
    READY_CHECK = "away",
    CONFIRM_SUMMON = "away",
    RESURRECT_REQUEST = "away",
    DUEL_REQUESTED = "away",
    DUEL_TO_THE_DEATH_REQUESTED = "away",
    PLAYER_DEAD = "away",
    -- A group of the list answers: only its invitation waits for something.
    LFG_LIST_APPLICATION_STATUS_UPDATED = function(_, status)
        return status == "invited" and "back"
    end,
}

-- Where the client asks them: the page comes back once none of them is there.
local questions = {
    "TradeFrame",
    "QuestFrame",
    "RolePollPopup",
    "LFDRoleCheckPopup",
    "LFGInvitePopup",
    "LFGListInviteDialog",
    "GamepadGroupLootRollFrame", -- in place of the four of the mouse
    "GroupLootFrame1",
    "GroupLootFrame2",
    "GroupLootFrame3",
    "GroupLootFrame4",
    "StaticPopup1",
    "StaticPopup2",
    "StaticPopup3",
    "StaticPopup4",
}

local function asking(platform)
    for _, name in ipairs(questions) do
        local frame = platform.api[name]
        if type(frame) == "table" and frame.IsShown and frame:IsShown() then
            return true
        end
    end
    return false
end

-- Looks twice a second for the answer. The page stays away when the question is
-- not where it is looked for, and when the player went on to something else: a
-- fight, the wheel, a page opened meanwhile, or no answer for two minutes.
local function await(ui, ears)
    local waited, since, seen = 0, 0, false
    ears:SetScript("OnUpdate", function(_, elapsed)
        waited, since = waited + elapsed, since + elapsed
        if since < Stage.look then
            return
        end
        since = 0
        local wheel, platform = addon.GamepadWheel, ui.core.platform
        local over = platform:inCombat() or wheel.mode ~= nil or ui:onScreen() or waited > Stage.patience
        if not over and asking(platform) then
            seen = true
            return
        end
        ears:SetScript("OnUpdate", nil)
        if seen and not over and wheel.active then
            wheel.take()
        end
    end)
end

-- The stone behind the page and the line, and the emblem in place of the menu.
local function build(ui)
    local frame = ui.frame
    local ground = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    ground:SetColorTexture(colors.window[1], colors.window[2], colors.window[3], 1)
    ground:SetPoint("TOPLEFT", UIParent)
    ground:SetPoint("BOTTOMRIGHT", UIParent)
    local emblem = ui.titleBar:CreateTexture(nil, "ARTWORK")
    emblem:SetTexture(addon.Art.addonFile("Emblem"))
    emblem:SetSize(36, 36)
    emblem:SetPoint("LEFT", Stage.margin - Theme.sizes.frame, 0)
    local ears = CreateFrame("Frame")
    ears:SetScript("OnEvent", function(_, event, ...)
        local after = asked[event]
        if type(after) == "function" then
            after = after(...)
        end
        if after then
            frame:Hide()
        end
        if after == "back" then
            await(ui, ears)
        end
    end)
    return { ground = ground, emblem = emblem, ears = ears }
end

-- The parts of the window that belong to the mouse.
local function dress(ui, staged)
    -- What was walked with the other one is no way back for this one.
    addon.GamepadTrail.clear()
    local parts = ui.stageParts
    -- Over the picture of the page, which begins at the top of the screen.
    ui.titleBar:SetFrameLevel((ui.frame:GetFrameLevel() or 1) + (staged and 12 or 1))
    parts.ground:SetShown(staged)
    parts.emblem:SetShown(staged)
    ui.frame.raised:SetShown(not staged)
    ui.scales:SetShown(not staged)
    for _, region in ipairs(ui.barGround) do
        region:SetShown(not staged)
    end
    for _, name in ipairs({ "closeButton", "noticeButton", "searchButton", "settingsButton", "resizeHandle" }) do
        ui[name]:SetShown(not staged)
    end
    Theme.font(ui.heading, staged and "page" or "bar")
    ui.barStart = staged and Stage.margin + 44 or nil
    ui.heading:SetPoint("LEFT", ui.barStart or 20, 0)
end

--- Whether a page shows what was made for the joystick or a part of the mouse,
--- which is larger here. Returns whether that changed: it is to be drawn again.
function Stage.suit(view, own)
    local scale = own and 1 or Stage.zoom
    local changed = view.pane:GetScale() ~= scale
    view.signed = own
    if changed then
        view.pane:SetScale(scale)
    end
    return changed
end

--- The size of the window on the screen there is now (UI:applyWindowBounds).
function Stage.fit(ui)
    local frame, screen = ui.frame, UIParent
    local scale = screen:GetHeight() / Stage.height
    local width = math.min(Stage.widest, screen:GetWidth() / scale)
    frame:SetScale(scale)
    frame:SetResizeBounds(1, 1, width, Stage.height)
    frame:SetSize(width, Stage.height - Stage.top - Stage.foot)
    frame:ClearAllPoints()
    frame:SetPoint("TOP", screen, "TOP", 0, -Stage.top)
end

--- The window takes the whole screen. It is drawn by who calls.
function Stage.open(ui)
    if ui.stage then
        return Stage.fit(ui)
    end
    local frame = ui.frame
    ui.stageParts = ui.stageParts or build(ui)
    ui.stage = { point = { frame:GetPoint(1) }, strata = frame:GetFrameStrata() }
    frame:SetClampedToScreen(false)
    -- Under the questions of the client, which wait for an answer.
    frame:SetFrameStrata("HIGH")
    for event in pairs(asked) do
        pcall(ui.stageParts.ears.RegisterEvent, ui.stageParts.ears, event)
    end
    dress(ui, true)
    ui.rail:Hide()
    Stage.fit(ui)
    addon.NoticeCard.onPage(frame:GetScale())
    ui:applyRail()
    Theme.refreshLines()
end

--- The window is as with the mouse again.
function Stage.close(ui)
    local stage, frame = ui.stage, ui.frame
    if not stage then
        return
    end
    ui.stage = nil
    addon.PadMap.close()
    ui.stageParts.ears:UnregisterAllEvents()
    addon.NoticeCard.onPage(nil)
    frame:SetScale(1)
    frame:SetFrameStrata(stage.strata)
    frame:SetClampedToScreen(true)
    frame:ClearAllPoints()
    frame:SetPoint(unpack(stage.point))
    dress(ui, false)
    ui.rail:Show()
    ui:applyWindowBounds()
    ui:applyRail()
    Theme.refreshLines()
end
