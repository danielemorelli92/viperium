local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, number = Theme.colors, addon.grouped
local View = {}
View.__index = View
addon.RewardExperienceView = View

-- Missioni, in four chapters: the round of a zone (QuestTourPage.lua), the quests
-- for a group (QuestTourGroup.lua), all of them on two columns and what to leave
-- to make room in the journal (QuestTourSpace.lua). In the third
-- a pressed quest opens on the right half, with its rewards and its actions.
-- RewardExperienceRows.lua has the words of the rows, RewardExperienceQuest.lua
-- the open quest; `View.ui` holds what the three share.
local Parts = addon.PageParts
local rowHeight, rowGap = 54, 28
local evidenceStyles = {
    turnIn = { "green", colors.success },
    active = { "gold", colors.gold },
    offer = { "sky", colors.info },
}

-- The signs of the game: what is to take, what is under way and what is to hand in.
local signs = {
    offer = { "Interface\\GossipFrame\\AvailableQuestIcon" },
    active = { "Interface\\GossipFrame\\ActiveQuestIcon", true },
    turnIn = { "Interface\\GossipFrame\\ActiveQuestIcon" },
}

local function navigation()
    return addon.Navigation
end

local function inCombat(platform)
    return type(platform.inCombat) == "function" and platform:inCombat() == true
end

local function canOpenMap(platform)
    return navigation() ~= nil and navigation().canOpenMap(platform)
end

local function questState(row)
    if row.ready then
        return "turnIn"
    end
    return row.source and "offer" or "active"
end

View.ui = {
    canOpenMap = canOpenMap,
    evidenceStyles = evidenceStyles,
    inCombat = inCombat,
    navigation = navigation,
    number = number,
    questState = questState,
    signs = signs,
}

function View.new(core, frame, heading, _, openUpgrade)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -sizes.padX, 18)
    local self = setmetatable({
        core = core,
        pane = pane,
        rows = {},
        chapter = "tour",
        openUpgrade = openUpgrade,
    }, View)
    self.strip = Parts.chapters(pane, function(chapter)
        self:choose(chapter)
    end)
    self.strip:SetPoint("TOPLEFT")
    self.strip:SetPoint("TOPRIGHT")
    -- The level, beside the chapters: how far the next one is under the pointer.
    local level = CreateFrame("Frame", nil, self.strip)
    level:SetSize(90, 20)
    level:EnableMouse(true)
    level.text = Theme.text(level, "body", colors.muted)
    level.text:SetPoint("RIGHT")
    Theme.hint(level, function()
        return self.percent, self.percent and { self.exactXP }
    end)
    self.level, self.strip.side = level, level
    self.body = CreateFrame("Frame", nil, pane)
    self.body:SetPoint("TOPLEFT", self.strip, "BOTTOMLEFT", 0, -sizes.gap)
    self.body:SetPoint("BOTTOMRIGHT")
    self.list = CreateFrame("Frame", nil, self.body)
    self.list:SetAllPoints()
    self.tour = addon.QuestTourPage.new(self, self.body)
    self.group = addon.QuestTourGroup.new(self, self.body)
    self.space = addon.QuestTourSpace.new(self, self.body)

    local scroll = CreateFrame("ScrollFrame", nil, self.list, "UIPanelScrollFrameTemplate")
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    scroll.content = content
    self.scroll, self.content = scroll, content
    self.message = Theme.text(content, "body", colors.muted)
    self.message:SetPoint("TOPLEFT", 0, -10)
    self.message:SetPoint("RIGHT", -12, 0)
    self.message:SetWordWrap(true)

    pane:HookScript("OnSizeChanged", function()
        if self.fresh then
            self:refresh(true)
        end
    end)
    return self
end

--- Opens a chapter: "tour", "group", "all" or "space".
function View:choose(chapter)
    if chapter == self.chapter then
        return
    end
    self.chapter, self.exactRecommendation, self.selectedQuest = chapter, nil, nil
    if chapter == "tour" then
        self.questLink = nil
    end
    self:refresh(true)
end

-- Places the list and the open quest.
function View:arrange()
    local list = self.list
    local width = list:GetWidth() or 0
    if type(width) ~= "number" or width < 2 then
        width = 760
    end
    local open = self.selectedQuest ~= nil
    local half = math.floor((width - rowGap) / 2)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT")
    if open then
        self.scroll:SetPoint("BOTTOMRIGHT", list, "BOTTOMLEFT", half - 14, 0)
    else
        self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    end
    self.questPanel:ClearAllPoints()
    self.questPanel:SetPoint("TOPLEFT", half + rowGap, 0)
    self.questPanel:SetPoint("BOTTOMRIGHT")
    self.questPanel:SetShown(open)
    self.columns = open and 1 or 2
    self.width = math.max(1, (open and half or width) - 18)
    self.content:SetWidth(self.width)
end

function View:row(index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = Theme.tableRow(self.content, function(control)
        if control.quest then
            local same = self.selectedQuest and self.selectedQuest.id == control.quest.id
            self.exactRecommendation = nil
            self.selectedQuest = not same and control.quest or nil
            self:refresh(true, true)
        end
    end)
    row:SetHeight(rowHeight)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(22, 22)
    row.icon:SetPoint("LEFT", 6, 0)
    row.xp = Theme.text(row, "body", colors.successText)
    row.xp:SetPoint("TOPRIGHT", -8, -9)
    row.xp:SetJustifyH("RIGHT")
    row.state = Theme.text(row, "meta", colors.muted)
    row.state:SetPoint("BOTTOMRIGHT", -8, 9)
    row.state:SetJustifyH("RIGHT")
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 40, -9)
    row.name:SetPoint("RIGHT", row.xp, "LEFT", -8, 0)
    row.name:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("BOTTOMLEFT", 40, 9)
    row.meta:SetPoint("RIGHT", row.state, "LEFT", -8, 0)
    row.meta:SetWordWrap(false)
    self.rows[index] = row
    return row
end

-- A quest: its name and who gives it, then what it is worth and its state.
function View:fill(entries)
    local columns = self.columns
    local width = columns == 1 and self.width or math.floor((self.width - rowGap) / 2)
    for index, entry in ipairs(entries) do
        local row = self:row(index)
        local column = (index - 1) % columns
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", column * (width + rowGap), -math.floor((index - 1) / columns) * rowHeight)
        row:SetWidth(width)
        local style = evidenceStyles[entry.evidence] or evidenceStyles.offer
        local sign = signs[entry.evidence] or signs.offer
        row.icon:SetTexture(sign[1])
        if row.icon.SetDesaturated then
            row.icon:SetDesaturated(sign[2] == true)
        end
        Theme.setText(row.state, entry.state)
        row.state:SetTextColor(unpack(style[2]))
        Theme.setText(row.xp, entry.xp or "")
        Theme.fitText(row.name, entry.name, "body", width - 56 - Theme.textWidth(row.xp))
        Theme.fitText(row.meta, entry.meta or "", "meta", width - 56 - Theme.textWidth(row.state, 6))
        row.quest = entry.quest
        row:EnableMouse(entry.quest ~= nil)
        Theme.selectRow(row, entry.quest ~= nil and entry.quest == self.selectedQuest)
        row:Show()
    end
    for index = #entries + 1, #self.rows do
        self.rows[index]:Hide()
    end
    return math.ceil(#entries / columns) * rowHeight
end

--- The list as text, one quest per line ("name · state · XP · pickup").
function View:detailText()
    return self.text or ""
end

function View:refreshLevel()
    local platform = self.core.platform
    local api = platform.api
    local level = platform:read(api.UnitLevel, "player")
    local current = api.UnitXP and platform:read(api.UnitXP, "player")
    local maximum = api.UnitXPMax and platform:read(api.UnitXPMax, "player")
    local known = addon.isInteger(level, 1, 255)
    Theme.setText(self.level.text, known and L.tours.level:format(level) or "")
    self.level:SetWidth(math.max(1, math.ceil(Theme.textWidth(self.level.text, 7))))
    self.percent, self.exactXP = nil, nil
    if known and level < 60 and type(current) == "number" and type(maximum) == "number" and maximum > 0 then
        self.percent = L.experiencePercent:format(math.floor(current / maximum * 100), level + 1)
        self.exactXP = L.experienceBar:format(number(current), number(maximum))
    end
end

-- Opens one quest of the current recommendations; a missing quest shows
-- nothing rather than another one (exact links from Equipaggiamento).
function View:selectExactRecommendation(target)
    if target.kind ~= "quest" or target.id == nil then
        return false
    end
    self.chapter, self.exactRecommendation, self.selectedQuest, self.questLink = "all", target, nil, true
    return true
end

-- Opens a zone or a quest named by a Home tile or an older link; "zones" are
-- those to choose from.
function View:showRecommendation(target)
    self.exactRecommendation = nil
    if target.kind == "zone" or target.kind == "zones" then
        self.chapter, self.questLink, self.selectedQuest = "tour", nil, nil
        self.tour:open(target.kind == "zone" and target.id or nil)
    elseif target.kind == "quest" then
        self.chapter, self.selectedQuest, self.questLink = "all", target, true
        local snapshot = self.core.activities:snapshot()
        for _, row in ipairs(snapshot and snapshot.quests or {}) do
            if row.id == target.id then
                self.selectedQuest = row
                break
            end
        end
    end
    self:refresh(true)
end

-- The open quest: an exact link or the previous choice, else none.
function View:openedQuest(entries)
    local exact, selected = self.exactRecommendation, nil
    for _, entry in ipairs(entries) do
        local row = entry.quest
        if row then
            if exact and row.kind == exact.kind and row.id == exact.id then
                selected = row
            elseif not exact and self.selectedQuest and row.id == self.selectedQuest.id then
                selected = row
            end
        end
    end
    return selected
end

-- The names of the chapters, with how many quests they hold.
function View:refreshStrip(snapshot)
    local names = L.tours.chapters
    local group = #self.group:missions()
    local all = #(snapshot and snapshot.quests or {})
    self.strip:set({
        { "tour", names.tour },
        { "group", names.group, group > 0 and group or nil },
        { "all", names.all, all > 0 and all or nil },
        { "space", names.space, self.space:badge() },
    }, self.chapter)
    local width = self.pane:GetWidth() or 0
    self.strip:arrange(width > 1 and width or 760)
end

function View:refresh(force, keepScroll)
    local snapshot, loading = self.core.activities:snapshot()
    local fighting = inCombat(self.core.platform)
    local tours = self.core.tours
    if
        not force
        and self.snapshot == snapshot
        and self.loading == loading
        and self.drawnChapter == self.chapter
        and self.fighting == fighting
        and self.drawnTour == tours.version
    then
        return
    end
    self.fresh = true
    self.snapshot, self.loading, self.drawnChapter = snapshot, loading, self.chapter
    self.fighting, self.drawnTour = fighting, tours.version
    if not self.questPanel then
        self:makeQuestPanel()
    end
    self:refreshLevel()
    self:refreshStrip(snapshot)
    self.tour.frame:SetShown(self.chapter == "tour")
    self.group.frame:SetShown(self.chapter == "group")
    self.space.frame:SetShown(self.chapter == "space")
    self.list:SetShown(self.chapter == "all")
    if self.chapter == "all" then
        self:refreshList(snapshot, loading, force, keepScroll)
    else
        self[self.chapter]:draw()
    end
end

function View:refreshList(snapshot, loading, force, keepScroll)
    local entries, lines, message
    if loading and not snapshot then
        entries, lines, message = {}, {}, L.activityReading
    else
        entries, lines, message = self:questList(snapshot)
    end
    local selected = self:openedQuest(entries)
    self.selectedQuest = selected
    self:arrange()
    local height = self:fill(entries)
    self.message:SetShown(message ~= nil)
    Theme.setText(self.message, message or "")
    self.text = message or table.concat(lines, "\n")
    addon.Widgets.fitScroll(self.scroll, height + (message and 40 or 0))
    if force and not keepScroll then
        self.scroll:SetVerticalScroll(0)
    end
    self:refreshQuest(selected, force)
end
