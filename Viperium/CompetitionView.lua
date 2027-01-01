local _, addon = ...
-- The page Gare, one class in several files that load in the order of
-- Viperium.toc. Here are what its screens share (`View.ui` holds the helpers)
-- and which one is open; then come the cards of the races, the open race, its
-- standings, the screens of who manages it, the history, the form and its points.
local L, Widget, Model = addon.L, addon.Widgets, addon.CompetitionModel
local Theme, PageParts = addon.Theme, addon.PageParts
local colors, sizes = Theme.colors, Theme.sizes
local View = {}
View.__index = View
addon.CompetitionView = View

local function button(parent, title, width, x, y, action)
    local control = Widget.button(parent, title, width, action)
    control:SetPoint("TOPLEFT", x, y)
    return control
end

-- A caption and its input; the input is created right after its caption.
local function field(parent, text, x, y, width, limit)
    local caption = Theme.caption(parent, text)
    caption:SetPoint("TOPLEFT", x, y)
    local input = Theme.input(parent, width or 120, limit, 26)
    input:SetPoint("TOPLEFT", x, y - 17)
    if not width then
        input:SetPoint("TOPRIGHT", -4, y - 17)
    end
    input.viperiumCaption = caption
    return input
end

-- Moves a captioned input; the form lays its fields out on every refresh.
local function place(input, x, y, width)
    input.viperiumCaption:ClearAllPoints()
    input.viperiumCaption:SetPoint("TOPLEFT", x, y)
    input:ClearAllPoints()
    input:SetPoint("TOPLEFT", x, y - 18)
    input:SetSize(width, 30)
end

local function panel(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    return frame
end

local function values(fields)
    local result = {}
    for key, control in pairs(fields) do
        result[key] = addon.trim(control:GetText() or "")
    end
    return result
end

local function enrolled(count)
    return count == 1 and L.competitionPlayersOne or L.competitionPlayers:format(count)
end

View.ui = {
    button = button,
    field = field,
    place = place,
    panel = panel,
    values = values,
    enrolled = enrolled,
}

--- `class` is the page of who plays with the joystick, made on this one.
function View.new(core, parent, heading, class)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    pane:SetPoint(
        "BOTTOMRIGHT",
        parent,
        "BOTTOMRIGHT",
        -(sizes.padX + sizes.frame),
        sizes.padBottom + sizes.frame
    )
    local self = setmetatable({
        core = core,
        service = core.competitions,
        parent = parent,
        pane = pane,
        screen = "board",
        page = 1,
        team = 1,
    }, class or View)
    self.picker = addon.NamePicker.new(pane)
    self.rules = addon.CompetitionRuleDraft.new(core)
    self.dates = addon.DatePicker.new(pane, core.platform)
    self:buildBoard()
    self.confirm = PageParts.confirm(pane)
    self.status = Theme.text(pane, "meta", colors.goldTitle)
    self.status:SetPoint("BOTTOMLEFT")
    self.status:SetPoint("BOTTOMRIGHT")
    self.status:SetWordWrap(false)
    pane:HookScript("OnSizeChanged", function()
        if pane:IsVisible() then
            self:refresh()
        end
    end)
    return self
end

PageParts.lazy(View, {
    form = "buildForm",
    lootRules = "buildLootRules",
    detail = "buildDetail",
    score = "buildScore",
    results = "buildResults",
    unfinished = "buildUnfinished",
    final = "buildFinal",
    history = "buildHistory",
    historyReprice = "buildHistoryReprice",
    fishingLoot = "buildFishingLoot",
    adjustment = "buildAdjustment",
})

function View:buildFishingLoot()
    self.fishingLoot = addon.FishingLootView.new(self, self.pane)
end

function View:buildAdjustment()
    self.adjustment = addon.AdjustmentView.new(self.core, self.pane, "C", function(status)
        self.adjustment:close()
        self:show(self.historyEntry and "history" or "detail", status)
    end)
end

--- The room of the page, in whole units.
function View:size()
    local width, height = PageParts.size(self)
    return math.floor(width), math.floor(height)
end

function View:show(screen, message)
    self.picker:close()
    self.dates:close()
    self.confirm:Hide()
    if self.adjustment then
        self.adjustment:close()
    end
    self.screen, self.message, self.page = screen, message, 1
    self:refresh()
end

--- A click on the open competition: `run` gets its record. Somebody may delete
--- it for the whole guild before the page is drawn again.
function View:onRecord(run)
    return function()
        local record = self.service:get(self.key)
        if record then
            run(record)
        else
            self:refresh()
        end
    end
end

function View:open(key)
    self.key, self.team = key, 1
    self:show("detail")
end

function View:back(parent, screen)
    local link = Theme.backLink(parent, L.calendarBack, function()
        self:show(screen)
    end)
    link:SetPoint("TOPLEFT")
    return link
end

function View:pages(parent, y)
    local previous = button(parent, "‹", 30, 0, y, function()
        self.page = self.page - 1
        self:refresh()
    end)
    local more = button(parent, "›", 30, 34, y, function()
        self.page = self.page + 1
        self:refresh()
    end)
    local count = Theme.text(parent, "meta", colors.muted)
    count:SetPoint("LEFT", more, "RIGHT", 8, 0)
    return { prev = previous, next = more, count = count }
end

-- The page controls in the lower right corner of a panel.
function View:pagesAtFoot(panelBody)
    local controls = self:pages(panelBody, 0)
    controls.next:ClearAllPoints()
    controls.next:SetPoint("BOTTOMRIGHT")
    controls.prev:ClearAllPoints()
    controls.prev:SetPoint("RIGHT", controls.next, "LEFT", -4, 0)
    controls.count:ClearAllPoints()
    controls.count:SetPoint("RIGHT", controls.prev, "LEFT", -8, 0)
    return controls
end

--- Shows the open page of `rows`; returns how many come before it.
function View:paginate(rows, size, controls)
    local page, before = PageParts.turnPages(controls, self.page, #rows, size)
    self.page = page
    return before
end

function View:openAdjustment(key)
    self:need("adjustment")
    self.adjustment:open(key)
    self:show("adjustment")
end

-- Rows of `height` between `top` and the foot of a panel; with more entries
-- than that the page controls take the foot.
function View:rowsThatFit(entries, limit, top, height)
    local _, page = self:size()
    local room = page - 34 - 22 - sizes.panelHeader - 2 * sizes.panelPadding - top
    local size = math.floor(room / height)
    if entries > size then
        size = math.floor((room - 34) / height)
    end
    return math.max(1, math.min(limit, size))
end

function View:member(guid)
    local member = self.core.roster.members[guid]
    return Widget.memberName(member)
end

-- The organizer seals after the end; who manages the races of the guild may
-- seal a public competition left unsealed (owner, 2026-12-24). Only
-- the organizer holds a hidden ledger before the seal.
function View:sealable(record, at)
    local me, event = self.core.character, record.event
    return event.owner == me
        or (
            self.core.policy:displayManagesRaces()
            and not event.hidden
            and at >= Model.finish(event) + Model.reconciliation
        )
end

-- The zone line of a competition: a battleground competition covers every
-- battleground or one battleground instance instead of a map.
function View:zoneName(zone, kind)
    if kind == Model.battleground then
        return zone == Model.anyBattleground and L.competitionAnyBattleground
            or L.competitionBattlegrounds[zone]
            or L.pickerUnknownZone
    end
    return addon.NameCatalog.zoneName(self.core.platform, zone) or L.pickerUnknownZone
end

-- What draws each screen: the ones that show the open race, which leave when it
-- is no longer there, and the ones that stand by themselves.
local raceScreens = {
    detail = "refreshDetail",
    unfinished = "refreshUnfinished",
    results = "refreshResults",
    score = "refreshScore",
    final = "refreshFinal",
}
local ownScreens = {
    form = "refreshForm",
    lootRules = "refreshLootRules",
    history = "refreshHistory",
    historyReprice = "refreshHistoryReprice",
}

--- `quiet` marks the refresh of every half second. The pages of the loot are
--- always drawn again: it shows what their search has found meanwhile.
function View:refresh(quiet)
    local at = self.core.platform:serverTime()
    local ready = at ~= nil and self.service:ready()
    local searching = self.screen == "lootRules" or self.screen == "fishingLoot"
    if PageParts.settled(self, ready and at, quiet and not searching) then
        return
    end
    if self.character ~= self.core.character then
        self.character, self.screen, self.key, self.historyEntry = self.core.character, "board", nil, nil
        self.repriceDraft = nil
    end
    local record = ready and self.key and self.service:get(self.key)
    if ready and not record and raceScreens[self.screen] then
        self.screen = "board"
    end
    if ready and (self.screen == "board" or self.screen == "detail") then
        -- An open race stays under the cards; without one the board picks it.
        self:refreshBoard(at)
        record = self.key and self.service:get(self.key)
        self.board:Show()
    else
        self.board:Hide()
    end
    self:showBuilt(ready and self.screen or nil)
    if ready then
        self.service:touch()
        if raceScreens[self.screen] then
            self[raceScreens[self.screen]](self, record, at)
        elseif ownScreens[self.screen] then
            self[ownScreens[self.screen]](self)
        elseif self.screen == "fishingLoot" then
            self.fishingLoot:refresh()
        elseif self.screen == "adjustment" and not self.adjustment:refresh(self:size()) then
            self:show(self.historyEntry and "history" or "board")
            return
        end
        self.rules:requestNames()
    end
    self.status:SetText(ready and (L[self.message] or "") or L.unavailable)
end
