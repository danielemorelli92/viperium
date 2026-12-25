local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local View = {}
local coverHeight = 104
View.__index = View
addon.ReputationView = View

-- Progressione › Reputazioni: the reputations worth raising now on the left;
-- on the right the next step for the chosen one and, on their own page
-- (ReputationRewards), all its rewards. The complete guide opens over both
-- (ReputationDetailView).
local rowHeight, sectionHeight, rewardHeight = 50, 26, 36
local groups = { "now", "later", "complete" }
local captions = { now = "reputationNow", later = "reputationLater", complete = "reputationComplete" }
local readEvery, tabsHeight = 5, 28
-- The guide lists the first rewards; the rest are one click away.
local rewardLimit = 6

local function listRow(parent, onClick)
    local row = Theme.surface(parent, onClick)
    row:SetHeight(rowHeight)
    row.lip:Hide()
    row.name = Theme.text(row, "body", colors.text)
    row.picture = row:CreateTexture(nil, "ARTWORK")
    row.picture:SetSize(38, 38)
    row.picture:SetPoint("LEFT", 6, 0)
    row.name:SetPoint("TOPLEFT", 54, -8)
    row.name:SetPoint("RIGHT", -10, 0)
    row.name:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("TOPLEFT", 54, -26)
    row.meta:SetPoint("RIGHT", -10, 0)
    row.meta:SetWordWrap(false)
    return row
end

-- The one thing to do now, in a gold frame with its place on the map.
local function nextCard(parent, onMap)
    local card = Theme.plate(parent)
    Theme.setOutline(card.edges, colors.gold)
    card.map = Theme.iconButton(card, "search", L.reputationMap, 24, function()
        onMap(card.source)
    end)
    card.map:SetPoint("TOPRIGHT", -8, -8)
    card.text = Theme.text(card, "body", colors.text)
    card.text:SetPoint("TOPLEFT", 12, -10)
    card.text:SetWordWrap(true)
    card.meta = Theme.text(card, "meta", colors.goldBright)
    card.meta:SetPoint("TOPLEFT", card.text, "BOTTOMLEFT", 0, -5)
    card.meta:SetWordWrap(true)
    return card
end

local function rewardRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(rewardHeight)
    Theme.divider(row)
    addon.Widgets.itemIcon(row, 26, 0)
    -- The name over its standing and requirement, so a narrow column keeps
    -- both readable.
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 36, -3)
    row.name:SetPoint("RIGHT", -2, 0)
    row.name:SetWordWrap(false)
    row.right = Theme.text(row, "meta", colors.muted)
    row.right:SetPoint("TOPLEFT", 36, -19)
    row.right:SetPoint("RIGHT", -2, 0)
    row.right:SetWordWrap(false)
    return row
end

function View.new(core, frame, heading)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -sizes.padX, 18)
    local self = setmetatable({
        core = core,
        pane = pane,
        listRows = {},
        strips = {},
        rewards = {},
        requested = {},
    }, View)
    local list, content = Theme.scrollPanel(pane, L.reputations)
    list:SetPoint("TOPLEFT")
    list:SetPoint("BOTTOMLEFT")
    list:SetWidth(290)
    Theme.styleScrollBar(list.scroll)
    self.list, self.listContent = list, content
    local detail, body = Theme.scrollPanel(pane, "")
    detail:SetPoint("TOPLEFT", list, "TOPRIGHT", sizes.gap, 0)
    detail:SetPoint("BOTTOMRIGHT")
    Theme.styleScrollBar(detail.scroll)
    self.detail, self.body = detail, body
    -- Guide and rewards of the chosen reputation, under one switch.
    self.tab = "guide"
    self.tabs = Theme.segmented(detail.body, {
        { "guide", L.reputationGuideTab },
        { "rewards", L.reputationRewardsTab },
    }, function(key)
        self:show(key)
    end, 28)
    self.tabs:SetPoint("TOPLEFT")
    self.tabs.select("guide")
    detail.scroll:ClearAllPoints()
    detail.scroll:SetPoint("TOPLEFT", 0, -(tabsHeight + 10))
    detail.scroll:SetPoint("BOTTOMRIGHT", -20, 0)
    self.rewardsPage = addon.ReputationRewards.new(core, detail.body, tabsHeight + 10, function(source)
        self:openMap(source)
    end)
    for _, group in ipairs(groups) do
        self.strips[group] = Theme.section(content, L[captions[group]])
    end
    -- The faction's picture behind its name and summary.
    self.cover = addon.Art.banner(body, core.platform, Theme.hex("#19261F"), true)
    self.cover:SetPoint("TOPLEFT")
    self.cover:SetPoint("TOPRIGHT")
    self.cover:SetHeight(coverHeight)
    -- The faction's name and summary lie on its picture.
    local caption = CreateFrame("Frame", nil, self.cover)
    caption:SetAllPoints()
    caption:SetFrameLevel(self.cover.canvas:GetFrameLevel() + 2)
    self.coverTitle = Theme.text(caption, "page", colors.goldTitle)
    self.coverTitle:SetPoint("TOPLEFT", 14, -14)
    self.coverTitle:SetPoint("RIGHT", -14, 0)
    self.coverTitle:SetWordWrap(false)
    self.coverSummary = Theme.text(caption, "body", colors.secondary)
    self.coverSummary:SetPoint("TOPLEFT", self.coverTitle, "BOTTOMLEFT", 0, -6)
    self.coverSummary:SetWordWrap(true)
    self.standing = Theme.text(body, "body", colors.goldBright)
    self.points = Theme.text(body, "meta", colors.muted)
    self.points:SetJustifyH("RIGHT")
    self.bar = Theme.progress(body, 10, colors.success)
    self.goal = Theme.text(body, "meta", colors.successText)
    self.goal:SetWordWrap(false)
    self.stepsStrip = Theme.section(body, L.reputationNextStep)
    self.next = nextCard(body, function(source)
        self:openMap(source)
    end)
    self.quests = Theme.text(body, "meta", colors.secondary)
    self.quests:SetWordWrap(true)
    self.openGuide = Theme.actionButton(body, "primary", L.reputationOpenGuide, 180, function()
        self:openDetail()
    end, 34)
    self.rewardsStrip = Theme.section(body, L.reputationRewards)
    self.vendorMap = Theme.iconButton(self.rewardsStrip, "search", L.reputationMap, 22, function()
        self:openMap(self.vendor)
    end)
    self.vendorMap:SetPoint("RIGHT", -2, 0)
    self.allRewards = Theme.link(body, "", function()
        self:show("rewards")
    end)
    self.note = Theme.text(body, "meta", colors.muted)
    self.note:SetText(L.reputationBase)
    self.note:SetWordWrap(true)
    self.guide = addon.ReputationDetailView.new(core, pane, function()
        self:closeDetail()
    end, function(source)
        self:openMap(source)
    end)
    pane:SetScript("OnSizeChanged", function(_, width)
        if type(width) == "number" and width > 0 then
            list:SetWidth(math.max(210, math.min(290, math.floor(width * 0.34))))
            if self.rows then
                self:refresh(true)
            end
        end
    end)
    return self
end

local function mapReady(platform)
    return addon.WorldMap ~= nil and addon.WorldMap.available(platform) == true
end

function View:openMap(source)
    if not source or not source.map or not mapReady(self.core.platform) then
        return
    end
    local quest = source.quest or source.questID
    if quest then
        addon.Navigation.openQuestPlace(self.core.platform, quest, source, nil, source.npc)
    else
        addon.WorldMap.open(self.core.platform, source.map, source.x, source.y)
    end
end

--- Switches between the guide and the rewards; the choice stays while
--- browsing the list.
function View:show(tab)
    self.tab = tab
    self.tabs.select(tab)
    self:refresh(true)
end

--- Opens the complete guide of the chosen reputation over the whole page.
function View:openDetail()
    self.open = true
    self.guide:reset()
    self:refresh(true)
end

function View:closeDetail()
    self.open = false
    self:refresh(true)
end

--- Opens one reputation, as the Home suggestions do.
function View:select(id)
    if addon.ReputationGuide.faction(id) then
        self.open = false
        self.selected = id
        self.rewardsPage:reset()
        self.detail.scroll:SetVerticalScroll(0)
        self:refresh(true)
    end
end

--- Opens one reward in the Ricompense tab.
function View:selectReward(id, reward)
    self:select(id)
    self.tab = "rewards"
    self.tabs.select("rewards")
    self.rewardsPage:choose(reward)
    self:refresh(true)
end

-- The client's own item name; asks for it once when it is not cached yet.
function View:itemName(id)
    local platform = self.core.platform
    local name = addon.NameCatalog.itemName(platform, id)
    if not name and not self.requested[id] then
        self.requested[id] = true
        local items = platform.api.C_Item
        platform:read(items and items.RequestLoadItemDataByID, id)
    end
    return name
end

function View:drawList(width)
    local y, used = 0, 0
    for _, group in ipairs(groups) do
        local strip, first = self.strips[group], true
        strip:Hide()
        for _, status in ipairs(self.rows) do
            if status.state == group then
                if first then
                    first = false
                    strip:ClearAllPoints()
                    strip:SetPoint("TOPLEFT", 0, -y)
                    strip:SetWidth(width)
                    strip:Show()
                    y = y + sectionHeight
                end
                used = used + 1
                local row = self.listRows[used]
                if not row then
                    row = listRow(self.listContent, function(control)
                        self:select(control.factionID)
                    end)
                    self.listRows[used] = row
                end
                row.factionID = status.faction.id
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                row:SetWidth(width)
                row:Show()
                y = y + rowHeight
                local chosen = status.faction.id == self.selected
                row.fill:SetColorTexture(unpack(chosen and colors.selected or { 0, 0, 0, 0 }))
                row.name:SetTextColor(unpack(group == "now" and colors.text or colors.secondary))
                Theme.setText(row.name, status.faction.name)
                addon.Art.thumbnail(row.picture, addon.Art.reputationFile(status.faction.id))
                row.picture:SetAlpha(group == "now" and 1 or 0.65)
                local early = self.context.level < status.faction.low
                Theme.setText(
                    row.meta,
                    early and L.reputationFromLevel:format(status.faction.low)
                        or addon.HomeAdvice.reputationMeta(status)
                )
            end
        end
    end
    for index = used + 1, #self.listRows do
        self.listRows[index]:Hide()
    end
    self.listContent:SetSize(width, math.max(1, y))
end

local function stepMeta(entry)
    local step, parts = entry.step, {}
    if entry.state == "locked" then
        if step.from and step.from > 1 then
            parts[#parts + 1] = L.reputationStepFrom:format(addon.HomeAdvice.standingName(step.from))
        end
        if step.level then
            parts[#parts + 1] = L.reputationStepLevel:format(step.level)
        end
    end
    if entry.gain then
        parts[#parts + 1] = "+" .. addon.HomeAdvice.number(entry.gain)
    end
    if step.quest or step.once or step.quests then
        parts[#parts + 1] = L.reputationOnce
    elseif entry.count and entry.count > 1 then
        parts[#parts + 1] = L.reputationTimes:format(entry.count)
    end
    return table.concat(parts, " · ")
end

-- The next step, the quests done and the way into the complete guide.
function View:drawNext(status, width, y)
    local entry, card = status.step, self.next
    local x = 0
    card:SetShown(entry ~= nil)
    if entry then
        local mapped = entry.step.map ~= nil and mapReady(self.core.platform)
        card.source = entry.step
        card.map:SetShown(mapped)
        local inner = math.max(1, width - 24 - (mapped and 28 or 0))
        card.text:SetWidth(inner)
        card.meta:SetWidth(inner)
        Theme.setText(card.text, L.reputationGuide[status.faction.id].steps[entry.index])
        Theme.setText(card.meta, stepMeta(entry))
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", x, -y)
        card:SetWidth(width)
        local height = 10 + (card.text:GetStringHeight() or 14) + 5 + (card.meta:GetStringHeight() or 12) + 12
        card:SetHeight(math.max(44, height))
        y = y + card:GetHeight() + 10
    end
    local _, totals = addon.ReputationJourney.quests(status.faction.id, status.rank, self.context)
    self.quests:SetShown(totals.count > 0)
    if totals.count > 0 then
        self.quests:ClearAllPoints()
        self.quests:SetPoint("TOPLEFT", x, -y)
        self.quests:SetWidth(width)
        Theme.setText(
            self.quests,
            totals.points > 0
                    and L.reputationQuestsLeft:format(
                        totals.done,
                        totals.count,
                        addon.HomeAdvice.number(totals.points)
                    )
                or L.reputationQuestsAll
        )
        y = y + (self.quests:GetStringHeight() or 12) + 10
    end
    self.openGuide:ClearAllPoints()
    self.openGuide:SetPoint("TOPLEFT", x, -y)
    self.openGuide:SetWidth(math.min(width, 200))
    return y + 34
end

-- The next rewards for the character, the closest reaction first; without
-- any, the ones already earned.
function View:drawRewards(status, width, y, x)
    x = x or 0
    local guide = addon.ReputationGuide
    local sections = guide.rewardSections(status.faction, self.context, true)
    local rows = {}
    for _, ahead in ipairs({ true, false }) do
        for _, section in ipairs(sections) do
            for _, row in ipairs(section.rows) do
                local earned = status.known and status.rank >= row.reward.rank
                if earned ~= ahead and section.rank and #rows < rewardLimit then
                    rows[#rows + 1] = row
                end
            end
        end
    end
    for index, entry in ipairs(rows) do
        local reward = entry.reward
        local row = self.rewards[index]
        if not row then
            row = rewardRow(self.body)
            self.rewards[index] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", x, -y)
        row:SetWidth(width)
        row:Show()
        y = y + rewardHeight
        addon.Widgets.setItem(row, entry.item)
        local name = self:itemName(entry.item)
        Theme.setText(row.name, name and addon.Widgets.display(name) or L.reputationItemLoading)
        row.name:SetTextColor(
            unpack(name and Theme.qualityColor(Theme.itemQuality(entry.item)) or colors.muted)
        )
        local parts = { addon.ReputationRewards.missing(entry, self.context) }
        parts[#parts + 1] = addon.HomeAdvice.standingName(reward.rank)
        Theme.setText(row.right, table.concat(parts, " · "))
        local earned = status.known and status.rank >= reward.rank
        row.right:SetTextColor(unpack(earned and colors.successText or colors.muted))
    end
    for index = #rows + 1, #self.rewards do
        self.rewards[index]:Hide()
    end
    self.allRewards:ClearAllPoints()
    self.allRewards:SetPoint("TOPLEFT", self.body, "TOPLEFT", x, -(y + 6))
    Theme.setLink(self.allRewards, L.reputationAllRewards:format(#status.faction.rewards))
    return y + 32
end

function View:drawDetail(status, width)
    local faction = status.faction
    local advice = addon.HomeAdvice
    Theme.setText(self.detail.title, faction.name)
    Theme.setText(self.detail.count, faction.pvp and L.reputationPvp or "")
    local rewards = self.tab == "rewards"
    self.detail.scroll:SetShown(not rewards)
    self.rewardsPage.pane:SetShown(rewards)
    if rewards then
        self.rewardsPage:draw(status, self.context)
        return
    end
    local file = addon.Art.reputationFile(faction.id)
    if not (self.cover.subject and self.cover.subject.file == file) then
        self.cover:set({ file = file })
    end
    Theme.setText(self.coverTitle, faction.name)
    -- Beside the subject of the picture, which sits at two thirds of it.
    self.coverSummary:SetWidth(math.floor(width * 0.52))
    self.coverSummary:SetShown(width >= 360)
    Theme.setText(self.coverSummary, L.reputationGuide[faction.id].summary)
    local y = coverHeight + 12
    local function place(region, right)
        region:ClearAllPoints()
        region:SetPoint(
            right and "TOPRIGHT" or "TOPLEFT",
            self.body,
            right and "TOPRIGHT" or "TOPLEFT",
            0,
            -y
        )
    end
    place(self.standing)
    place(self.points, true)
    Theme.setText(self.standing, status.known and advice.standingName(status.rank) or L.reputationUnknown)
    Theme.setText(
        self.points,
        status.known
                and status.size
                and L.reputationProgress:format(advice.number(status.current), advice.number(status.size))
            or ""
    )
    y = y + 20
    place(self.bar)
    self.bar:SetWidth(width)
    Theme.setProgress(self.bar, status.complete and 1 or status.known and status.progress or 0, width)
    y = y + 16
    place(self.goal)
    self.goal:SetWidth(width)
    Theme.setText(
        self.goal,
        status.complete and L.reputationAll
            or status.target and L.reputationNext:format(
                L.reputationMissing:format(advice.number(status.missing), advice.standingName(status.target))
            )
            or L.reputationNoRewards
    )
    y = y + 26
    -- What to do and the rewards side by side on a wide pane.
    local split = width >= 480
    local stepsWidth = split and math.floor(width * 0.56) or width
    local rewardsX = split and stepsWidth + 16 or 0
    local rewardsWidth = split and width - rewardsX or width
    local sectionTop = y
    place(self.stepsStrip)
    self.stepsStrip:SetWidth(stepsWidth)
    local stepsEnd = self:drawNext(status, stepsWidth, y + sectionHeight + 10)
    if not split then
        y = stepsEnd + 14
    end
    self.rewardsStrip:ClearAllPoints()
    self.rewardsStrip:SetPoint("TOPLEFT", self.body, "TOPLEFT", rewardsX, -y)
    self.rewardsStrip:SetWidth(rewardsWidth)
    self.vendor = faction.vendor
    -- A narrow rewards column names the vendor in the note under it.
    local vendor = L.reputationVendor:format(addon.GameNames.npc(faction.vendor.npc))
    Theme.setText(self.rewardsStrip.meta, split and "" or vendor)
    Theme.setText(self.note, split and vendor .. "\n" .. L.reputationBase or L.reputationBase)
    self.vendorMap:SetShown(faction.vendor.map ~= nil and mapReady(self.core.platform))
    y = self:drawRewards(status, rewardsWidth, y + sectionHeight, rewardsX)
    y = math.max(y, split and stepsEnd or 0, sectionTop) + 12
    place(self.note)
    self.note:SetWidth(width)
    y = y + (self.note:GetStringHeight() or 12)
    self.body:SetSize(width, math.max(1, y))
end

function View:refresh(force)
    local core = self.core
    local at = core.platform:serverTime() or 0
    if not force and self.owner == core.character and at < (self.nextRead or 0) then
        return
    end
    if self.owner ~= core.character then
        self.owner, self.selected = core.character, nil
        self.open = false
        self.rewardsPage:reset()
    end
    self.nextRead = at + readEvery
    local rows, context = addon.ReputationGuide.read(core)
    local open = rows ~= nil and self.open == true
    self.detail:SetShown(rows ~= nil and not open)
    self.list:SetShown(rows ~= nil and not open)
    self.guide.pane:SetShown(open)
    if not rows then
        return
    end
    self.rows, self.context = rows, context
    local chosen
    for _, status in ipairs(rows) do
        if status.faction.id == self.selected then
            chosen = status
        end
    end
    chosen = chosen or rows[1]
    self.selected = chosen.faction.id
    if open then
        self.guide:draw(chosen, context)
        return
    end
    self:drawList(math.max(1, math.floor(self.list.scroll:GetWidth() or 0)))
    self:drawDetail(chosen, math.max(1, math.floor(self.detail.scroll:GetWidth() or 0)))
end
