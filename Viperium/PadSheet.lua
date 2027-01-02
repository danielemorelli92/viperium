local _, addon = ...
local Theme, Parts, Portrait = addon.Theme, addon.PadParts, addon.BossPortrait
local colors, line = Theme.colors, Parts.line

-- One thing on the whole screen, for who plays with the joystick: what it is on
-- top, its chapters in the bar and, under them, the one shown. Only that part
-- scrolls. The page fills `content`, whose units are larger than those of the
-- window, so that what it shares with the mouse can be read from further away.
local Sheet = { zoom = 1.35 }
Sheet.__index = Sheet
addon.PadSheet = Sheet

local faceSize, smallFace = 104, 46
local artHeight, footHeight = 300, 62
local ground = Theme.hex("#141B18")

local function buildHead(self)
    local pane, platform = self.pane, self.core.platform
    -- Far behind: the figures of the picture are not who the sheet is about.
    self.art = addon.Art.banner(pane, platform, ground, true, 0.6)
    -- Over the stone of the window: on the same level the game draws it under.
    self.art:SetFrameLevel((self.frame:GetFrameLevel() or 1) + 1)
    self.art:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", 0, addon.GamepadStage.top)
    self.art:SetHeight(artHeight)
    local fade = self.art.canvas:CreateTexture(nil, "OVERLAY", nil, 2)
    fade:SetPoint("BOTTOMLEFT")
    fade:SetPoint("BOTTOMRIGHT")
    fade:SetHeight(artHeight * 0.5)
    Theme.gradient(fade, ground, { ground[1], ground[2], ground[3], 0 })
    self.title = line(pane, "padHero", colors.goldBright)
    self.text = line(pane, "padHead", colors.secondary)
    self.about = line(pane, "padHead", colors.text)
    self.about:SetWordWrap(true)
    self.gold = Parts.signed(pane, "primary", "PAD3", function()
        self.onGold()
    end)
end

-- The one shown between the one before and the one after, each beside the button
-- that turns to it.
local function buildFaces(self, onTurn)
    local bar = CreateFrame("Frame", nil, self.pane)
    bar:SetPoint("TOPLEFT")
    bar:SetHeight(faceSize)
    bar.views, bar.far, bar.padSigned = true, true, true
    function bar.turn(step)
        return onTurn(step)
    end
    bar.signs = { Parts.sign(bar, "PADLTRIGGER"), Parts.sign(bar, "PADRTRIGGER") }
    bar.signs[1]:SetPoint("LEFT")
    bar.signs[2]:SetPoint("RIGHT")
    bar.faces = {}
    for index, size in ipairs({ smallFace, faceSize, smallFace }) do
        local face = Portrait.new(bar, size)
        local badge = addon.DungeonRoute.glyph(bar, size)
        for _, token in ipairs({ face, badge }) do
            if index == 3 then
                token:SetPoint("RIGHT", -Parts.picture - 10, 0)
            else
                token:SetPoint("LEFT", Parts.picture + 10 + (index - 1) * (smallFace + 14), 0)
            end
        end
        bar.faces[index] = { face, badge }
    end
    self.faces = bar
end

--- What the sheet is about: { title, color, text, about, subject, before, stop,
--- after }, the last three being stops of DungeonRoute, or nil for a sheet without faces.
--- Returns the height it takes.
function Sheet:head(data)
    local platform, width = self.core.platform, self.width
    local left, room = 0, math.floor(width * 0.62)
    self.faces:SetShown(data.stop ~= nil)
    if data.stop then
        left = Parts.picture + 10 + smallFace + 14 + faceSize + 22
        self.faces:SetWidth(room)
        for index, stop in ipairs({ data.before, data.stop, data.after }) do
            local pair = self.faces.faces[index]
            addon.DungeonRoute.setToken(pair[1], pair[2], platform, stop)
            if index ~= 2 then
                pair[1].badge:Hide()
            end
        end
        for _, sign in ipairs(self.faces.signs) do
            sign.draw(platform)
        end
        room = room - left - smallFace - Parts.picture - 30
    end
    for region, written in pairs({ [self.title] = data.title, [self.text] = data.text or "" }) do
        region:SetWidth(room)
        Theme.fitText(region, written, region.style, room)
    end
    -- Without faces what it is stands beside the name, when both fit in one line.
    local beside = not data.stop and (data.text or "") ~= ""
    local wide = math.ceil(Theme.textWidth(self.title, 14)) + 18
    beside = beside and wide + math.ceil(Theme.textWidth(self.text, 8)) <= room
    self.title:SetTextColor(unpack(data.color or colors.goldBright))
    self.title:SetPoint("TOPLEFT", left, data.stop and -18 or -6)
    self.text:SetPoint("TOPLEFT", beside and wide or left, data.stop and -64 or beside and -22 or -52)
    local top = data.stop and faceSize + 12
        or (beside or (data.text or "") == "") and (data.about and 58 or 68)
        or 86
    self.about:SetWidth(width)
    Theme.setText(self.about, data.about or "")
    self.about:SetPoint("TOPLEFT", 0, -top)
    if data.about then
        top = top + math.max(20, math.ceil(self.about:GetStringHeight() or 0)) + 16
    end
    self.art:SetWidth(math.floor(width * 0.7))
    if data.subject and self.art.subject ~= data.subject then
        self.art:set(data.subject)
    end
    return top
end

--- The golden button in the corner, or none.
function Sheet:answer(caption, run)
    self.onGold = run
    Parts.write(self.core.platform, self.gold, caption)
end

--- The room of the chapter, from `top` down to the golden button if there is one,
--- or to the other buttons the page `keeps` at the foot.
function Sheet:place(top, keeps)
    local foot = (keeps or self.gold:IsShown()) and footHeight or 12
    self.scroll:SetPoint("TOPLEFT", -6, -top)
    self.scroll:SetPoint("BOTTOMRIGHT", 6, foot)
    self.room = (self.pane:GetHeight() or 0) - top - foot
end

--- The size of what was drawn in `content`, in its own units.
function Sheet:sized(width, height)
    self.content:SetSize(math.max(1, width), math.max(1, height))
    self.holder:SetSize(self.width + 12, math.max(1, height * self.zoom))
    self:more()
end

-- Without a bar at its side, the last lines fade when others follow.
function Sheet:more()
    local below = (self.holder:GetHeight() or 0) - (self.scroll:GetVerticalScroll() or 0) - (self.room or 0)
    self.fade:SetShown(below > 6)
end

function Sheet:top()
    self.scroll:SetVerticalScroll(0)
end

--- How wide the page is now; true when it changed.
function Sheet:measure()
    local width, height = math.floor(self.pane:GetWidth() or 0), math.floor(self.pane:GetHeight() or 0)
    if width < 2 or width == self.width and height == self.height then
        return false
    end
    self.width, self.height = width, height
    return true
end

--- onChapter(key) when LB or RB turn, onTurn(1 or -1) when LT or RT do.
function Sheet.new(core, frame, title, onChapter, onTurn)
    local pane = Parts.pane(frame, title)
    pane:SetFrameLevel((frame:GetFrameLevel() or 1) + 8)
    local self = setmetatable({ core = core, frame = frame, pane = pane }, Sheet)
    buildHead(self)
    buildFaces(self, onTurn)
    self.gold:SetPoint("BOTTOMRIGHT", 0, 10)
    self.chapters = Parts.chapters(pane, core.platform, onChapter)
    local scroll = CreateFrame("ScrollFrame", nil, pane)
    local holder = CreateFrame("Frame", nil, scroll)
    holder:SetSize(1, 1)
    scroll:SetScrollChild(holder)
    local content = CreateFrame("Frame", nil, holder)
    content:SetScale(Sheet.zoom)
    content:SetPoint("TOPLEFT", 6 / Sheet.zoom, 0)
    self.scroll, self.holder, self.content = scroll, holder, content
    local over = CreateFrame("Frame", nil, pane)
    over:SetPoint("BOTTOMLEFT", scroll)
    over:SetPoint("BOTTOMRIGHT", scroll)
    over:SetHeight(46)
    over:SetFrameLevel((pane:GetFrameLevel() or 1) + 12)
    self.fade = over:CreateTexture(nil, "OVERLAY")
    self.fade:SetAllPoints()
    Theme.gradient(self.fade, ground, { ground[1], ground[2], ground[3], 0 })
    scroll:HookScript("OnVerticalScroll", function()
        self:more()
    end)
    return self
end
