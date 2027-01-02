local _, addon = ...
local Theme, Stage = addon.Theme, addon.GamepadStage

-- What a page of the mouse says, under the head of a page of the joystick: what it
-- is about with its picture, the chapters in the bar or under the head, the golden
-- button in the corner. The page below keeps drawing its chapters as it does for
-- the mouse, a third larger, without its own head and without the bars at the side
-- of what scrolls. `undress` gives it back as it was.
local Cover = {}
Cover.__index = Cover
addon.PadCover = Cover

local ground, fadeHeight, foot = Theme.hex("#141B18"), 46, 62

--- What scrolls in the page: the bar is not seen, and the last lines fade when
--- others follow.
function Cover:scrolls(...)
    for _, scroll in ipairs({ ... }) do
        local over = CreateFrame("Frame", nil, self.sheet.pane)
        over:SetPoint("BOTTOMLEFT", scroll)
        over:SetPoint("BOTTOMRIGHT", scroll)
        over:SetHeight(fadeHeight)
        over:SetFrameLevel((self.sheet.pane:GetFrameLevel() or 1) + 40)
        local fade = over:CreateTexture(nil, "OVERLAY")
        fade:SetAllPoints()
        Theme.gradient(fade, ground, { ground[1], ground[2], ground[3], 0 })
        self.faded[#self.faded + 1] = { scroll = scroll, over = over }
        scroll:HookScript("OnVerticalScroll", function()
            self:fade()
        end)
    end
end

function Cover:fade()
    for _, entry in ipairs(self.faded) do
        local scroll = entry.scroll
        local child = scroll:GetScrollChild()
        local below = (child and child:GetHeight() or 0)
            - (scroll:GetVerticalScroll() or 0)
            - (scroll:GetHeight() or 0)
        entry.over:SetShown(self.dressed == true and scroll:IsVisible() and below > 6)
    end
end

local function bars(self, alpha)
    for _, entry in ipairs(self.faded) do
        local bar = entry.scroll.ScrollBar
        if type(bar) == "table" and bar.SetAlpha then
            bar:SetAlpha(alpha)
        end
    end
end

--- data = { title, text, about, subject, fraction, chapters, chapter, gold = {
--- caption, run } }. Returns whether the room of the page changed: what is in it is
--- to be drawn again.
function Cover:dress(data)
    local sheet, page, zoom = self.sheet, self.page, Stage.zoom
    sheet:measure()
    if not sheet.width then
        return false
    end
    if not self.dressed then
        -- Over the picture of the head, which reaches under its first lines.
        self.dressed, self.level = true, page:GetFrameLevel() or 1
        page:SetFrameLevel(self.level + 4)
    end
    sheet.pane:Show()
    local top = sheet:head(data)
    self.bar:SetShown(data.fraction ~= nil)
    if data.fraction then
        self.bar:SetPoint("TOPLEFT", 0, -top)
        Theme.setProgress(self.bar, data.fraction, self.barWidth)
        top = top + 20
    end
    sheet.chapters:set(data.chapters or {}, data.chapter)
    if self.under and #(data.chapters or {}) > 1 then
        sheet.chapters:SetPoint("TOPLEFT", sheet.pane, "TOPLEFT", 0, -top)
        top = top + 54
    end
    sheet:answer(data.gold and data.gold[1], data.gold and data.gold[2])
    page:SetScale(zoom)
    page:ClearAllPoints()
    page:SetPoint("TOPLEFT", sheet.pane, "TOPLEFT", 0, -top / zoom)
    page:SetPoint("BOTTOMRIGHT", sheet.pane, "BOTTOMRIGHT", 0, (data.gold and foot or 6) / zoom)
    bars(self, 0)
    self:fade()
    local room = ("%d %d %d"):format(sheet.width, sheet.height, top)
    local changed = room ~= self.room
    self.room = room
    return changed
end

--- The page is that of the mouse again, where it was.
function Cover:undress()
    if self.dressed then
        self.dressed, self.room = nil, nil
        self.sheet.pane:Hide()
        self.page:SetScale(1)
        self.page:SetFrameLevel(self.level)
        self.page:ClearAllPoints()
        for _, point in ipairs(self.points) do
            self.page:SetPoint(unpack(point))
        end
        bars(self, 1)
    end
end

--- `page` is the pane of the page of the mouse; `under` puts its chapters under the
--- head, where the tabs of the window have the bar.
function Cover.new(core, frame, heading, page, onChapter, under)
    local sheet = addon.PadSheet.new(core, frame, heading, onChapter, function()
        return false
    end)
    sheet.scroll:Hide()
    sheet.fade:Hide()
    sheet.pane:Hide()
    local self = setmetatable({
        core = core,
        sheet = sheet,
        page = page,
        under = under,
        points = {},
        faded = {},
        barWidth = 420,
    }, Cover)
    for index = 1, page:GetNumPoints() do
        self.points[index] = { page:GetPoint(index) }
    end
    if under then
        sheet.chapters:ClearAllPoints()
    end
    self.bar = Theme.progress(sheet.pane, 10)
    self.bar:SetWidth(self.barWidth)
    self.bar:Hide()
    return self
end
