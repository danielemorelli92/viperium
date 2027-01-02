local _, addon = ...
-- "Indietro" at the start of the bar: one place for the way back of every inner
-- page. It goes to the page one came from, else out of what is open inside the
-- page, by its own link or a step up the path of the bar. The menu and the tabs
-- are a new beginning. The joystick has B for the same (GamepadTrail).
local L = addon.L
local Theme, Trail, UI = addon.Theme, addon.GamepadTrail, addon.UI
local Shell = addon.Shell

local height, left, gap, glyphRoom = 30, 14, 16, 44
-- Under this width of the bar only the arrow is there.
local narrow = 800

function UI:buildBack(bar)
    local button = Theme.actionButton(bar, "secondary", L.calendarBack, 112, function()
        self:goBack()
    end, height)
    button:SetPoint("LEFT", left, 0)
    button.glyph = Theme.icon(button, "left", 14, Theme.colors.goldTitle)
    button.label:ClearAllPoints()
    button.label:SetPoint("LEFT", 31, 0)
    Theme.hint(button, function()
        return button.leads and L.shellBackTo:format(button.leads) or L.calendarBack
    end)
    button:Hide()
    self.backButton = button
    -- A page that opens or closes something inside tells it with its link.
    Theme.backChanged = function()
        if self.frame:IsVisible() and not self.stage and self:innerLink() ~= self.barLink then
            self:refreshBar()
        end
    end
end

local function within(frame, root)
    while frame and frame ~= root do
        frame = frame:GetParent()
    end
    return frame ~= nil
end

--- The link back that the open page shows, the one on top when there are more.
--- The bar takes the place of those that stand over a whole page.
function UI:innerLink()
    local found
    for _, link in ipairs(Theme.backLinks) do
        local shown = link.page and link:GetParent() or link
        if link.page and within(link, self.frame) then
            Theme.hideBack(link, not self.stage)
        end
        if shown:IsVisible() and not link.off and within(link, self.frame) then
            if not found or link:GetFrameLevel() >= found:GetFrameLevel() then
                found = link
            end
        end
    end
    return found
end

-- The step of the path that the page on screen was opened from.
local function above(path)
    for index = path and #path - 1 or 0, 1, -1 do
        if path[index].open then
            return path[index]
        end
    end
end

--- Shows the button when there is a way back; the bar begins after it.
function UI:refreshBack(path, width)
    local button = self.backButton
    self.path = path
    self.barLink, self.barLead = nil, nil
    local link = self:innerLink()
    if self.stage then
        button:Hide()
        return
    end
    self.barLink = link
    Trail.settle(self, link, self.core.platform:time())
    local step, up = Trail.last(self, link), above(path)
    button:SetShown(step ~= nil or link ~= nil or up ~= nil)
    if not button:IsShown() then
        return
    end
    button.leads = step and step.name or not link and up and up.text or nil
    local short = width > 0 and width < narrow
    button.label:SetShown(not short)
    button.glyph:ClearAllPoints()
    button.glyph:SetPoint(short and "CENTER" or "LEFT", short and 0 or 11, 0)
    button:SetWidth(short and 36 or math.ceil(Theme.textWidth(button.label, 8)) + glyphRoom)
    self.barLead = left + button:GetWidth() + gap
end

--- Opens a step of the path, or one beside it: going there is not a page more to
--- come back from.
function UI:goUp(open)
    self.goingUp = true
    open()
    self.goingUp = nil
    self:refreshBar()
end

--- Out of what is open inside the page, by its own link.
function UI:leaveInner()
    local link = self:innerLink()
    if link then
        self:goUp(function()
            link:GetScript("OnClick")(link, "LeftButton")
        end)
    end
end

function UI:goBack()
    local link = self:innerLink()
    if Trail.last(self, link) then
        Trail.back(self)
        return self:refreshBar()
    end
    local up = above(self.path)
    if link then
        self:leaveInner()
    elseif up then
        self:goUp(up.open)
    end
end

--- What the menu and the tabs open is a new beginning.
function UI:beginAt(open)
    open()
    Trail.clear()
    self:refreshBar()
end

-- The words of a page in the hint: what is open in it, else its tab.
local function nameOf(ui, page)
    local path = ui.path
    return path and path[#path].text or Shell.tabCaption(page) or Shell.caption(Shell.groupOf(page))
end

--- Called before another page opens; gives what `walked` needs, or nil when there
--- is no page on screen to come back to.
function UI:leaving()
    if self.stage then
        return nil
    elseif not self:onScreen() or not self:hasPage(self.page) then
        Trail.clear()
        return nil
    end
    Trail.look(self)
    return { page = self.page, name = nameOf(self, self.page) }
end

--- Called when the page that a link led to is open.
function UI:walked(from)
    if from and from.page ~= self.page then
        Trail.walk(self, from, self.goingUp, self.core.platform:time())
        self:refreshBar()
    end
end
