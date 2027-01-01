local _, addon = ...
local L, Theme, Art = addon.L, addon.Theme, addon.Art
local colors = Theme.colors
local Detail = {}
Detail.__index = Detail
addon.ReputationDetailView = Detail

-- One reputation over the whole Reputazioni page: its picture, the line of the
-- standings with the points to each and, below, the chapters. The first one
-- has the steps and what they open (ReputationDetailOverview.lua); the others go
-- deeper, drawn as cards from ReputationJourney (ReputationDetailCards.lua).
-- `Detail.ui` holds what the three share.
local gap = 14
local heroHeight, rankHeight, tabsHeight = 124, 62, 30
-- A short window keeps more room for the chapter.
local heroShort, shortPage = 84, 500
local chapters = { "overview", "path", "quests", "sources", "tips", "people", "rewards" }

local function height(text, fallback)
    return math.ceil(text:GetStringHeight() or fallback)
end

local function joined(parts)
    return #parts > 0 and table.concat(parts, " · ") or nil
end

local function standingName(rank)
    return addon.HomeAdvice.standingName(rank)
end

Detail.ui = {
    height = height,
    joined = joined,
    pad = 12,
    standingName = standingName,
    -- From this width on the page has two columns.
    twoColumns = 700,
}

-- One standing on the line: a dot, its name and the points still missing.
local function station(parent)
    local mark = CreateFrame("Frame", nil, parent)
    mark:SetHeight(rankHeight)
    mark.fill = Theme.roundGround(mark, colors.surface)
    mark.ring = Theme.disc(mark, 14, colors.gold, "ARTWORK", 1)
    mark.ring:SetPoint("TOP", 0, -8)
    mark.disc = Theme.disc(mark, 10, colors.content, "ARTWORK", 2)
    mark.disc:SetPoint("CENTER", mark.ring)
    mark.track = Theme.rectangle(mark, colors.dividerStrong, "BORDER")
    mark.track:SetHeight(2)
    mark.done = Theme.rectangle(mark, colors.gold, "ARTWORK")
    mark.done:SetHeight(2)
    mark.name = Theme.text(mark, "panel", colors.goldTitle)
    mark.name:SetPoint("TOP", 0, -26)
    mark.name:SetWordWrap(false)
    mark.name:SetJustifyH("CENTER")
    mark.points = Theme.text(mark, "meta", colors.secondary)
    mark.points:SetPoint("TOP", 0, -44)
    mark.points:SetWordWrap(false)
    mark.points:SetJustifyH("CENTER")
    return mark
end

function Detail.new(core, parent, openMap)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    pane:Hide()
    local self = setmetatable({
        core = core,
        pane = pane,
        openMap = openMap,
        chapter = "overview",
        cards = {},
        strips = {},
        stations = {},
        rewardRows = {},
        unnamed = {},
    }, Detail)
    local banner = Art.banner(pane, core.platform, Theme.hex("#0A0F0D"), true)
    local inset = Theme.pictureInset()
    banner:SetPoint("TOPLEFT", inset, -inset)
    banner:SetPoint("TOPRIGHT", -inset, -inset)
    banner:SetHeight(heroHeight - 2 * inset)
    self.banner = banner
    local caption = CreateFrame("Frame", nil, pane)
    caption:SetPoint("TOPLEFT")
    caption:SetPoint("TOPRIGHT")
    caption:SetHeight(heroHeight)
    caption:SetFrameLevel(banner.canvas:GetFrameLevel() + 2)
    Theme.roundLine(caption, colors.divider)
    self.name = Theme.text(caption, "banner", colors.goldBright)
    self.name:SetPoint("BOTTOMLEFT", 18, 34)
    self.name:SetWordWrap(false)
    self.summary = Theme.text(caption, "body", colors.railText)
    self.summary:SetPoint("BOTTOMLEFT", 18, 14)
    self.summary:SetWordWrap(false)
    if self.name.SetShadowOffset then
        self.name:SetShadowColor(0, 0, 0, 1)
        self.name:SetShadowOffset(0, -2)
        self.summary:SetShadowColor(0, 0, 0, 1)
        self.summary:SetShadowOffset(0, -1)
    end
    self.follow = addon.FollowButton.new(caption, core)
    -- Beside the name: the sentence under it takes the whole width.
    self.follow:SetPoint("BOTTOMRIGHT", -14, 38)
    self.ranks = CreateFrame("Frame", nil, pane)
    self.ranks:SetPoint("TOPLEFT", banner, "BOTTOMLEFT", 0, -10)
    self.ranks:SetPoint("TOPRIGHT", banner, "BOTTOMRIGHT", 0, -10)
    self.ranks:SetHeight(rankHeight)
    self.tabs = Theme.segmentedBar(pane, tabsHeight, function(key)
        self:show(key)
    end)
    self.tabs:SetPoint("TOPLEFT", self.ranks, "BOTTOMLEFT", 0, -gap)
    self.info = Theme.text(pane, "body", colors.muted)
    self.info:SetPoint("LEFT", self.tabs, "RIGHT", 14, 0)
    self.info:SetWordWrap(false)
    local body = CreateFrame("Frame", nil, pane)
    body:SetPoint("TOPLEFT", self.tabs, "BOTTOMLEFT", 0, -gap)
    body:SetPoint("BOTTOMRIGHT")
    self.body = body
    self.scroll = CreateFrame("ScrollFrame", nil, body, "UIPanelScrollFrameTemplate")
    self.scroll:SetPoint("TOPLEFT")
    self.scroll:SetPoint("BOTTOMRIGHT", -20, 0)
    self.content = CreateFrame("Frame", nil, self.scroll)
    self.content:SetSize(1, 1)
    self.scroll:SetScrollChild(self.content)
    Theme.styleScrollBar(self.scroll)
    self.note = Theme.text(self.content, "meta", colors.muted)
    self.note:SetWordWrap(true)
    self.overview = CreateFrame("Frame", nil, self.content)
    self.overview:SetPoint("TOPLEFT")
    self.steps = addon.StepList.new(self.overview)
    self.stepsTitle = Theme.text(self.overview, "panel", colors.goldTitle)
    self.stepsTitle:SetText(L.reputationStepsTitle)
    self.stepsMeta = Theme.text(self.overview, "meta", colors.muted)
    self.stepsMeta:SetPoint("LEFT", self.stepsTitle, "RIGHT", 10, 0)
    self.rewardsTitle = Theme.text(self.overview, "panel", colors.goldTitle)
    self.rewardsTitle:SetWordWrap(false)
    self.vendor = Theme.text(self.overview, "meta", colors.secondary)
    self.vendor:SetWordWrap(true)
    self.vendorMap = Theme.actionButton(self.overview, "secondary", L.reputationVendorMap, 150, function()
        openMap(self.status.faction.vendor)
    end, 28)
    self.vendorMap:SetWidth(math.ceil(Theme.textWidth(self.vendorMap.label, 7)) + 28)
    self.allRewards = Theme.link(self.overview, "", function()
        self:show("rewards")
    end)
    self.rewards = addon.ReputationRewards.new(core, body, 0, openMap)
    return self
end

--- Opens a chapter from its top.
function Detail:show(key)
    self.chapter = key
    self.scroll:SetVerticalScroll(0)
    if self.status then
        self:draw(self.status, self.context)
    end
end

--- Back to the first chapter, for another reputation.
function Detail:reset()
    self.chapter = "overview"
    self.scroll:SetVerticalScroll(0)
    self.rewards:reset()
end

function Detail:mapped(source)
    local world = addon.WorldMap
    return source and source.map and world and world.available(self.core.platform) == true and source or nil
end

function Detail:zone(source)
    return source.map and addon.NameCatalog.zoneName(self.core.platform, source.map) or nil
end

function Detail:drawChapter()
    local rewards, overview = self.chapter == "rewards", self.chapter == "overview"
    self.tabs:select(self.chapter)
    self.scroll:SetShown(not rewards)
    self.rewards.pane:SetShown(rewards)
    self.overview:SetShown(overview)
    if rewards then
        self.rewards:draw(self.status, self.context)
        return
    end
    local width = math.max(1, math.floor(self.scroll:GetWidth() or 0))
    local items, note = {}, nil
    if not overview then
        note = self.chapterCards[self.chapter](self, function(item)
            items[#items + 1] = item
        end)
    end
    local y = self:drawCards(items, overview and self:drawOverview(width) or 0, width)
    if not note or note == "" then
        note = (overview or self.chapter == "path" or self.chapter == "sources") and L.reputationBase or ""
    end
    self.note:ClearAllPoints()
    self.note:SetPoint("TOPLEFT", 2, -(y + 4))
    self.note:SetWidth(width - 4)
    Theme.setText(self.note, note)
    self.content:SetSize(width, y + 4 + height(self.note, 12) + 4)
    local bar = self.scroll.ScrollBar
    if bar and bar.SetShown then
        bar:SetShown(self.content:GetHeight() > (self.scroll:GetHeight() or 0) + 1)
    end
end

-- What the chapter holds, beside the tabs.
function Detail:chapterInfo()
    local status, context = self.status, self.context
    local id = status.faction.id
    local journey, info = addon.ReputationJourney, L.reputationChapterInfo
    local data = journey.get(id)
    if self.chapter == "path" then
        local phases = journey.phases(status)
        for index, row in ipairs(phases) do
            if row.state == "now" then
                return info.path:format(index, #phases)
            end
        end
        return info.pathDone
    elseif self.chapter == "quests" then
        local totals = journey.totals(id, status.rank, context)
        return #data.quests > 0 and info.quests:format(totals.done, totals.count) or info.noQuests
    elseif self.chapter == "sources" then
        return #data.sources > 0 and info.sources:format(#data.sources) or info.noSources
    end
    return ""
end

-- The line of the standings, from the current one (Neutral at most) to Exalted.
function Detail:drawRanks(width)
    local status, floors = self.status, addon.ReputationGuide.floors
    local first = math.min(4, status.rank)
    local count = 8 - first + 1
    local wide = width / count
    for index = 1, math.max(count, #self.stations) do
        local mark = self.stations[index] or station(self.ranks)
        self.stations[index] = mark
        mark:SetShown(index <= count)
        if index <= count then
            local rank = first + index - 1
            local reached, here = rank <= status.rank, rank == status.rank
            mark:ClearAllPoints()
            mark:SetPoint("TOPLEFT", math.floor((index - 1) * wide), 0)
            mark:SetWidth(math.floor(wide))
            local goal = rank == status.target
            mark.fill:SetShown(here or goal)
            mark.fill:SetColorTexture(unpack(goal and colors.selected or colors.surface))
            mark.fill:SetAlpha(goal and 0.45 or 1)
            mark.ring:SetVertexColor(unpack(goal and colors.successText or colors.gold))
            mark.disc:SetShown(not reached)
            for _, line in ipairs({ mark.track, mark.done }) do
                line:ClearAllPoints()
                line:SetPoint("LEFT", mark.ring, "RIGHT", 4, 0)
            end
            mark.track:SetShown(index < count)
            mark.track:SetWidth(math.max(1, wide - 22))
            local share = rank < status.rank and 1 or here and status.known and status.progress or 0
            mark.done:SetShown(index < count and share > 0)
            mark.done:SetWidth(math.max(1, (wide - 22) * share))
            mark.name:SetWidth(math.max(1, wide - 6))
            mark.points:SetWidth(math.max(1, wide - 6))
            mark.name:SetTextColor(unpack((reached or goal) and colors.goldBright or colors.muted))
            Theme.setText(mark.name, standingName(rank))
            Theme.setText(
                mark.points,
                here and (status.known and L.reputationHere or L.reputationUnknown)
                    or reached and ""
                    or L.reputationIn:format(addon.HomeAdvice.number(floors[rank] - status.standing))
            )
        end
    end
end

-- The captions of the chapters, the short ones where the row is too narrow.
function Detail:drawTabs(width)
    for _, short in ipairs({ false, true }) do
        local items = {}
        for index, key in ipairs(chapters) do
            items[index] = { key, short and L.reputationChaptersShort[key] or L.reputationChapters[key] }
        end
        self.tabs:set(items)
        if self.tabs:GetWidth() <= width then
            return
        end
    end
end

function Detail:draw(status, context)
    self.status, self.context = status, context
    local faction = status.faction
    local width = self.pane:GetWidth() or 0
    local file = Art.reputationFile(faction.id)
    if not (self.banner.subject and self.banner.subject.file == file) then
        self.banner:set({ file = file })
    end
    Theme.setText(self.name, faction.name)
    Theme.setText(self.summary, L.reputationGuide[faction.id].summary)
    self.name:SetWidth(math.max(1, width - 170))
    self.summary:SetWidth(math.max(1, width - 36))
    addon.FollowButton.set(self.follow, addon.Guides.id("reputation", faction.id))
    self.banner:SetHeight((self.pane:GetHeight() or 0) < shortPage and heroShort or heroHeight)
    self:drawRanks(width)
    self:drawTabs(width)
    Theme.setText(self.info, self:chapterInfo())
    self.info:SetShown(width - self.tabs:GetWidth() > 140)
    self:drawChapter()
end
