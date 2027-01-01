local _, addon = ...
local L, Theme, Card = addon.L, addon.Theme, addon.PictureCard
local colors = Theme.colors
local View = {}
View.__index = View
addon.ReputationView = View

-- Reputazioni: a card for each faction, the useful ones first; a click opens
-- the page of one over the grid (ReputationDetailView).
local filters = { "useful", "started", "all" }
local readEvery, headHeight = 5, 44
local cardWidth, cardHeight, cardGap = 280, 140, 14
-- The page is made and drawn in slices, out of sight, and shown once two
-- frames in a row measure the same. It waits for the pictures and the names
-- on screen at most `patience` seconds; the loading panel comes after
-- `quietWait`, so a page that is ready does not flash it.
local jobKey, patience, quietWait = "reputationPage", 1.5, 0.15

function View.new(core, frame, heading)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -sizes.padX, 18)
    pane:Hide()
    -- What is still being drawn is there for the client to measure, unseen.
    local stage = CreateFrame("Frame", nil, pane)
    stage:SetAllPoints()
    stage:SetAlpha(0)
    local self = setmetatable({
        core = core,
        pane = pane,
        stage = stage,
        waited = 0,
        cards = {},
    }, View)
    local loading = addon.LoadingView.new(pane)
    loading.pane:SetAllPoints()
    loading.pane:SetFrameLevel(pane:GetFrameLevel() + 40)
    -- Nothing behind it can be clicked by mistake.
    loading.pane:EnableMouse(true)
    self.loading = loading
    self.watch = CreateFrame("Frame", nil, pane)
    return self
end

-- The controls of the page, a part at a time when Slices runs it.
function View:build()
    local core, pane = self.core, self.stage
    local grid = CreateFrame("Frame", nil, pane)
    grid:SetAllPoints()
    self.grid = grid
    self.title = Theme.text(grid, "bar", colors.goldTitle)
    self.title:SetPoint("TOPLEFT", 0, -6)
    self.title:SetText(L.reputationFactions)
    self.info = Theme.text(grid, "body", colors.muted)
    self.info:SetPoint("LEFT", self.title, "RIGHT", 12, -1)
    self.info:SetWordWrap(false)
    self.filters = Theme.segmentedBar(grid, 32, function(key)
        self:choose(key)
    end)
    self.filters:SetPoint("TOPRIGHT")
    addon.breathe()
    self.scroll = addon.Widgets.scrollFrame(grid)
    self.scroll:SetPoint("TOPLEFT", 0, -headHeight)
    self.content = self.scroll.content
    self.empty = Theme.text(self.content, "body", colors.secondary)
    self.empty:SetPoint("TOPLEFT", 0, -10)
    self.empty:SetWordWrap(true)
    self.guide = addon.ReputationDetailView.new(core, pane, function(source)
        self:openMap(source)
    end)
    self.rewardsPage = self.guide.rewards
    pane:SetScript("OnSizeChanged", function(_, width)
        if type(width) == "number" and width > 0 then
            -- Drawn at the next frame, when what hangs on the pane has moved.
            self:again()
        end
    end)
    self:again()
    addon.breathe()
end

--- Makes and draws the page out of sight, a slice at a time, so it is there
--- when it is opened. Without a frame driver it is done at once.
function View:prepare()
    if self.built or self.preparing or self.failed then
        return
    end
    self.preparing = true
    local function work()
        self:build()
        self:draw()
    end
    local function finish()
        self.built, self.preparing = true, nil
        local wanted = self.wanted
        self.wanted = nil
        if wanted and wanted.reward then
            self:selectReward(wanted.id, wanted.reward)
        elseif wanted then
            self:select(wanted.id)
        end
    end
    if self.core.slices then
        self.core.slices:run(jobKey, work, finish)
    else
        work()
        finish()
    end
end

--- Draws once more at the next frame: sizes read while the client is still
--- laying the page out may be the old ones.
function View:again()
    self.nextRead = 0
    if self.built and self.steady then
        self.watch:SetScript("OnUpdate", function(watch)
            watch:SetScript("OnUpdate", nil)
            self:refresh(true)
        end)
    end
end

local function pictureLoading(platform, texture)
    return texture.IsObjectLoaded ~= nil and platform:read(texture.IsObjectLoaded, texture) == false
end

-- Whether a picture or a name on screen has not arrived yet.
function View:incomplete()
    local platform = self.core.platform
    if self.selected then
        for _, id in ipairs(self.guide.unnamed) do
            if not addon.NameCatalog.itemName(platform, id) then
                return true
            end
        end
        return pictureLoading(platform, self.guide.band.art.picture)
    end
    local height = self.scroll:GetHeight() or 0
    for _, card in ipairs(self.cards) do
        if card:IsShown() and card.y < height and pictureLoading(platform, card.cover.picture) then
            return true
        end
    end
    return false
end

-- What the last drawing measured.
function View:measures()
    local guide = self.guide
    return table.concat({
        self.scroll:GetWidth() or 0,
        self.content:GetHeight() or 0,
        guide.scroll:GetWidth() or 0,
        guide.content:GetHeight() or 0,
    }, " ")
end

-- A frame of the wait, while the page is open and not shown yet.
function View:settle(elapsed)
    self.waited = self.waited + elapsed
    if self.waited >= quietWait then
        self.loading:set(L.reputationPageLoading)
    end
    if not self.built or not self.rows or self.waited < (self.hold or 0) then
        return
    end
    local late = self.waited >= patience
    if not late and self:incomplete() then
        return
    end
    self:draw()
    local measures = self.rows and self:measures()
    if not measures or measures ~= self.measured and self.waited < (self.hold or 0) + 2 * patience then
        self.measured = measures
        return
    end
    self.steady, self.hold = true, nil
    self.watch:SetScript("OnUpdate", nil)
    self.loading:set(nil)
    self.stage:SetAlpha(1)
end

--- Covers the page until it is ready, for `seconds` at least.
function View:reload(seconds)
    self.steady, self.measured, self.waited, self.hold = false, nil, 0, seconds
    self.stage:SetAlpha(0)
    self.watch:SetScript("OnUpdate", function(_, elapsed)
        self:settle(elapsed)
    end)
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
        addon.WorldMap.open(self.core.platform, source.map, source.x, source.y, source.npc)
    end
end

--- Opens a chapter of the reputation on screen.
function View:show(chapter)
    if self.built then
        self.guide:show(chapter)
    end
end

--- Filters the grid: useful, started or all.
function View:choose(filter)
    self.filter = filter
    self.scroll:SetVerticalScroll(0)
    self:refresh(true)
end

--- Opens one reputation, or the grid without an id. The chapter stays from
--- one reputation to the next.
function View:select(id)
    if not self.built then
        self.wanted = { id = id }
        return
    end
    if id and not addon.ReputationGuide.faction(id) then
        return
    end
    if not (id and self.selected) then
        self.guide:reset()
    end
    if id ~= self.selected then
        self.rewardsPage:reset()
        self.guide.scroll:SetVerticalScroll(0)
    end
    self.selected = id
    self:refresh(true)
    if self.onTab then
        self.onTab()
    end
end

--- Opens one reward among those of its reputation.
function View:selectReward(id, reward)
    if not self.built then
        self.wanted = { id = id, reward = reward }
        return
    end
    self:select(id)
    self.guide:show("rewards")
    self.rewardsPage:choose(reward)
    self:refresh(true)
end

--- The path in the bar: the grid, then the reputation with the others.
function View:shellPath()
    local chosen = self.selected and addon.ReputationGuide.faction(self.selected)
    if not chosen then
        return nil
    end
    return {
        {
            text = L.reputations,
            open = function()
                self:select(nil)
            end,
        },
        {
            text = chosen.name,
            menu = function()
                local rows = {}
                for _, status in ipairs(self.rows or {}) do
                    rows[#rows + 1] = {
                        text = status.faction.name,
                        info = status.known and addon.HomeAdvice.standingName(status.rank) or "",
                        selected = status.faction.id == self.selected,
                        open = function()
                            self:select(status.faction.id)
                        end,
                    }
                end
                return rows
            end,
        },
    }
end

local function matches(status, filter)
    if filter == "useful" then
        return status.state == "now"
    end
    return filter == "all" or addon.ReputationGuide.earned(status) ~= 0 and not status.complete
end

--- What the next standing gives and how far it is.
function View.cardInfo(status, level)
    local advice = addon.HomeAdvice
    if status.complete then
        return L.reputationCardDone
    elseif level < status.faction.low then
        return L.reputationFromLevel:format(status.faction.low)
    elseif not status.target then
        return L.reputationNoRewards
    end
    local count, name = #status.rewards, advice.standingName(status.target)
    return (count == 1 and L.reputationCardOne:format(name) or L.reputationCard:format(count, name))
        .. " · "
        .. L.reputationGainPoints:format(advice.number(status.missing))
end

--- The reputations of the filter, how many each filter has, and which one it is.
function View:listed()
    local rows, counts, chosen = {}, { useful = 0, started = 0, all = 0 }, self.filter
    for _, status in ipairs(self.rows) do
        for _, filter in ipairs(filters) do
            counts[filter] = counts[filter] + (matches(status, filter) and 1 or 0)
        end
    end
    -- Until the character picks one, the first filter that holds something.
    for _, filter in ipairs(filters) do
        chosen = chosen or counts[filter] > 0 and filter or nil
    end
    for _, status in ipairs(self.rows) do
        if matches(status, chosen) then
            rows[#rows + 1] = status
        end
    end
    return rows, counts, chosen
end

--- What a card says of the standing: its name, and how much of it is done. Some
--- start below Neutral: what counts is having moved from there.
function View.cardStanding(status)
    local begun = addon.ReputationGuide.earned(status) ~= 0
    return begun and addon.HomeAdvice.standingName(status.rank) or L.reputationUnknown,
        status.complete and 1 or begun and status.progress or 0
end

function View:drawGrid()
    local rows, counts, chosen = self:listed()
    self.shown = chosen
    self.filters:set({
        { "useful", L.reputationFilters.useful },
        { "started", L.reputationFilters.started },
        { "all", L.reputationFilters.all:format(counts.all) },
    })
    self.filters:select(chosen)
    Theme.setText(self.info, L.reputationUsefulCount:format(counts.useful))
    local total = self.grid:GetWidth() or 0
    self.info:SetShown(total > self.filters:GetWidth() + 380 and counts.useful > 0)
    local width = math.max(1, math.floor(self.scroll:GetWidth() or 0))
    local columns = math.max(1, math.floor((width + cardGap) / (cardWidth + cardGap)))
    local wide = math.floor((width - (columns - 1) * cardGap) / columns)
    for index, status in ipairs(rows) do
        local card = self.cards[index]
        if not card then
            card = Card.new(self.content, self.core.platform, function(control)
                self:select(control.data.id)
            end)
            self.cards[index] = card
        end
        local column, line = (index - 1) % columns, math.floor((index - 1) / columns)
        card.y = line * (cardHeight + cardGap)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", column * (wide + cardGap), -card.y)
        card:SetSize(wide, cardHeight)
        card:Show()
        local standing, fraction = View.cardStanding(status)
        Card.set(card, {
            id = status.faction.id,
            title = status.faction.name,
            info = View.cardInfo(status, self.context.level),
            count = standing,
            fraction = fraction,
            finished = status.complete,
            subject = { file = addon.Art.reputationFile(status.faction.id) },
        })
        addon.breathe()
    end
    for index = #rows + 1, #self.cards do
        self.cards[index]:Hide()
    end
    self.empty:SetShown(#rows == 0)
    self.empty:SetWidth(width)
    Theme.setText(self.empty, chosen == "useful" and L.reputationNoneUseful or L.reputationNoneStarted)
    self.content:SetWidth(width)
    addon.Widgets.fitScroll(
        self.scroll,
        math.max(40, math.ceil(#rows / columns) * (cardHeight + cardGap) - cardGap)
    )
end

function View:refresh(force)
    if not self.built then
        if self.preparing and self.core.slices and not self.core.slices:busy(jobKey) then
            -- The job ended in an error: UI closes the page for the session.
            self.preparing, self.failed = nil, true
        end
        self:prepare()
    end
    if self.steady == nil then
        self:reload()
    end
    if not self.built then
        return
    end
    local core = self.core
    local at = core.platform:serverTime() or 0
    if not force and self.owner == core.character and at < (self.nextRead or 0) then
        return
    end
    self:draw()
end

function View:draw()
    local core = self.core
    if self.owner ~= core.character then
        self.owner, self.selected, self.filter = core.character, nil, nil
        self.guide:reset()
        self.rewardsPage:reset()
    end
    local rows, context = addon.ReputationGuide.read(core)
    -- Without them the loading panel stays, and they are read at every refresh.
    self.nextRead = rows and (core.platform:serverTime() or 0) + readEvery or 0
    local chosen
    for _, status in ipairs(rows or {}) do
        if status.faction.id == self.selected then
            chosen = status
        end
    end
    self.grid:SetShown(rows ~= nil and not chosen)
    self.guide.pane:SetShown(chosen ~= nil)
    if not rows then
        return
    end
    addon.breathe()
    self.rows, self.context = rows, context
    if chosen then
        self.guide:draw(chosen, context)
    else
        self:drawGrid()
    end
end
