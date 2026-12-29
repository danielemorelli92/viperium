local _, addon = ...
local L, Theme, Art = addon.L, addon.Theme, addon.Art
local colors = Theme.colors
local Detail = {}
Detail.__index = Detail
addon.ReputationDetailView = Detail

-- One reputation over the whole Reputazioni page: its picture, the line of the
-- standings with the points to each and, below, the chapters. The first one
-- has the steps and what they open; the others go deeper, drawn as cards from
-- ReputationJourney.
local gap, pad = 14, 12
local heroHeight, rankHeight, tabsHeight = 124, 62, 30
-- A short window keeps more room for the chapter.
local heroShort, shortPage = 84, 500
local sectionHeight, cardGap, lineHeight = 26, 8, 26
-- From this width on the page has two columns.
local twoColumns, columnGap = 700, 24
local rewardHeight, rewardLimit = 40, 6

local icons = "Interface\\Icons\\"
local chapters = { "overview", "path", "quests", "sources", "tips", "people", "rewards" }
local sourceIcons = {
    kill = "INV_Sword_04",
    item = "INV_Misc_Bag_08",
    boss = "INV_Misc_Head_Dragon_01",
    quest = "INV_Misc_Book_08",
    pvp = "INV_BannerPVP_01",
}
local tipIcons = {
    warn = "INV_Misc_Bone_HumanSkull_01",
    bag = "INV_Misc_Bag_08",
    gold = "INV_Misc_Coin_01",
    time = "INV_Misc_PocketWatch_01",
    group = "INV_Misc_GroupLooking",
    map = "INV_Misc_Map_01",
    note = "INV_Misc_Note_01",
}

local function gameIcon(name)
    return icons .. name
end

local function height(text, fallback)
    return math.ceil(text:GetStringHeight() or fallback)
end

-- A reward the next standing opens; a click shows it among all of them.
local function rewardRow(parent, onClick)
    local row = Theme.surface(parent, onClick)
    row:SetHeight(rewardHeight)
    row.fill:SetColorTexture(0, 0, 0, 0)
    row.lip:Hide()
    row.edge:Hide()
    Theme.line(row, "BOTTOM", colors.divider)
    addon.Widgets.itemIcon(row, 28, 2)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 40, -4)
    row.name:SetPoint("RIGHT", -2, 0)
    row.name:SetWordWrap(false)
    row.right = Theme.text(row, "meta", colors.muted)
    row.right:SetPoint("TOPLEFT", 40, -21)
    row.right:SetPoint("RIGHT", -2, 0)
    row.right:SetWordWrap(false)
    return row
end

-- One standing on the line: a dot, its name and the points still missing.
local function station(parent)
    local mark = CreateFrame("Frame", nil, parent)
    mark:SetHeight(rankHeight)
    mark.fill = Theme.rectangle(mark, colors.surface)
    mark.fill:SetAllPoints()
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

-- One card of a chapter: an icon or a number, a title with a figure on its
-- right, the text, and lines that each may open the map or another chapter.
local function createCard(parent, openMap)
    local card = Theme.plate(parent)
    card.accent = Theme.rectangle(card, colors.gold, "ARTWORK")
    card.accent:SetPoint("TOPLEFT")
    card.accent:SetPoint("BOTTOMLEFT")
    card.accent:SetWidth(3)
    card.tile = Art.iconTile(card, 34)
    card.tile:SetPoint("TOPLEFT", pad, -pad)
    card.check = Theme.icon(card, "check", 16, colors.successText)
    card.check:SetPoint("TOPLEFT", pad, -9)
    card.title = Theme.text(card, "body", colors.text)
    card.title:SetWordWrap(true)
    card.right = Theme.text(card, "body", colors.goldBright)
    card.right:SetJustifyH("RIGHT")
    card.right:SetWordWrap(false)
    card.text = Theme.text(card, "meta", colors.secondary)
    card.text:SetWordWrap(true)
    card.text:SetSpacing(2)
    card.meta = Theme.text(card, "meta", colors.muted)
    card.meta:SetWordWrap(true)
    card.map = Theme.iconButton(card, "search", L.reputationMap, 24, function()
        openMap(card.source)
    end)
    card.lines = {}
    return card
end

local function createLine(card)
    local line = Theme.surface(card, function(control)
        if control.action then
            control.action()
        end
    end)
    line:SetHeight(lineHeight)
    line.lip:Hide()
    line.edge:Hide()
    line.fill:SetColorTexture(0.039, 0.059, 0.051, 0.45)
    line.name = Theme.text(line, "meta", colors.text)
    line.name:SetPoint("LEFT", 10, 0)
    line.name:SetWordWrap(false)
    line.right = Theme.text(line, "meta", colors.goldBright)
    line.right:SetPoint("RIGHT", -10, 0)
    line.right:SetJustifyH("RIGHT")
    line.right:SetWordWrap(false)
    line.name:SetPoint("RIGHT", line.right, "LEFT", -8, 0)
    return line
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
    banner:SetPoint("TOPLEFT")
    banner:SetPoint("TOPRIGHT")
    banner:SetHeight(heroHeight)
    self.banner = banner
    local caption = CreateFrame("Frame", nil, pane)
    caption:SetAllPoints(banner)
    caption:SetFrameLevel(banner.canvas:GetFrameLevel() + 2)
    Theme.outline(caption, colors.divider)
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
    self.follow:SetPoint("BOTTOMRIGHT", -14, 14)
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

local function joined(parts)
    return #parts > 0 and table.concat(parts, " · ") or nil
end

local function standingName(rank)
    return addon.HomeAdvice.standingName(rank)
end

-- "Ancora 30 volte per arrivare a Honored · 150 × Severed Legashi Horn"
local function remaining(source, status, phase)
    local count, items = addon.ReputationJourney.completions(source, status, phase)
    if not count or count < 1 then
        return nil
    end
    local number = addon.HomeAdvice.number
    local ends = standingName(math.min(phase.to, source.upTo or phase.to))
    local left = count == 1 and L.reputationSourceTimesOne:format(ends)
        or L.reputationSourceTimes:format(number(count), ends)
    return left,
        items and source.unit and L.reputationSourceItems:format(
            number(items),
            addon.GameNames.item(source.unit)
        ) or nil,
        count
end

function Detail:pathCards(add)
    local status, context = self.status, self.context
    local journey = addon.ReputationJourney
    local data, texts = journey.get(status.faction.id), L.reputationJourney[status.faction.id]
    local _, totals = journey.quests(status.faction.id, status.rank, context)
    for index, row in ipairs(journey.phases(status)) do
        local phase, now = row.phase, row.state == "now"
        local card = {
            title = texts.phases[index][1],
            right = L.reputationPhaseRange:format(standingName(phase.from), standingName(phase.to)),
            check = row.state == "done",
            muted = row.state == "done",
            accent = now,
        }
        if row.state ~= "done" then
            card.number = index
            card.text = texts.phases[index][2]
            card.lines = {}
            if now and totals.solo > 0 then
                card.lines[1] = {
                    text = L.reputationQuestsNow:format(totals.solo),
                    right = "+" .. addon.HomeAdvice.number(totals.soloPoints),
                    action = function()
                        self:show("quests")
                    end,
                }
            end
            for _, use in ipairs(phase.use) do
                local source = data.sources[use]
                local _, items, count = remaining(source, status, phase)
                if count then
                    card.lines[#card.lines + 1] = {
                        text = texts.sources[use][1],
                        right = joined({
                            count == 1 and L.reputationTimesShortOne
                                or L.reputationTimesShort:format(addon.HomeAdvice.number(count)),
                            items,
                        }),
                        action = function()
                            self:show("sources")
                        end,
                    }
                end
            end
        end
        add(card)
    end
end

function Detail:questCards(add)
    local status, context = self.status, self.context
    local rows, totals = addon.ReputationJourney.quests(status.faction.id, status.rank, context)
    local counts, previous = {}, nil
    for _, row in ipairs(rows) do
        counts[row.state] = (counts[row.state] or 0) + 1
    end
    for _, row in ipairs(rows) do
        local quest, state = row.quest, row.state
        if state ~= previous then
            previous = state
            add({ section = L.reputationQuestStates[state], count = counts[state] })
        end
        local parts = {}
        if state ~= "done" then
            if state == "locked" and quest.from and status.rank < quest.from then
                parts[#parts + 1] = L.reputationSourceFrom:format(standingName(quest.from))
            end
            if quest.level then
                parts[#parts + 1] = L.reputationQuestLevel:format(quest.level)
            end
            if quest.npc then
                parts[#parts + 1] = L.reputationQuestFrom:format(addon.GameNames.npc(quest.npc))
            end
            parts[#parts + 1] = self:zone(quest)
            if quest.group then
                parts[#parts + 1] = L.reputationQuestGroups[quest.group]
            end
        end
        add({
            title = addon.GameNames.quest(quest.id, quest.name),
            right = quest.gain and "+" .. addon.HomeAdvice.number(quest.gain) or nil,
            meta = joined(parts),
            check = state == "done",
            muted = state == "done",
            source = state ~= "done" and self:mapped(quest) and {
                questID = addon.ReputationJourney.questId(quest, context.level),
                npc = quest.npc,
                map = quest.map,
                x = quest.x,
                y = quest.y,
            } or nil,
            tight = true,
        })
    end
    local notes = {}
    if totals.points > 0 then
        notes[1] = L.reputationQuestPoints:format(addon.HomeAdvice.number(totals.points))
    end
    if #rows == 0 then
        notes[1] = L.reputationQuestNone
    end
    return table.concat(notes, "\n")
end

function Detail:sourceCards(add)
    local status, context = self.status, self.context
    local journey = addon.ReputationJourney
    local data, texts = journey.get(status.faction.id), L.reputationJourney[status.faction.id]
    local current
    for _, row in ipairs(journey.phases(status)) do
        current = current or row.state == "now" and row.phase or nil
    end
    for index, source in ipairs(data.sources) do
        local state = journey.sourceState(source, status.rank, context)
        local parts = {}
        if state == "done" then
            parts[1] = L.reputationSourceDone
        else
            if source.from and source.from > 1 then
                parts[#parts + 1] = L.reputationSourceFrom:format(standingName(source.from))
            end
            if source.level then
                parts[#parts + 1] = L.reputationSourceLevel:format(source.level)
            end
            if source.gain then
                parts[#parts + 1] = L.reputationSourceUpTo:format(standingName(source.upTo or 8))
            end
        end
        local lines = {}
        if state == "open" and current then
            local times, items = remaining(source, status, current)
            if times then
                lines[1] = { text = times, right = items }
            end
        end
        add({
            icon = sourceIcons[source.kind],
            title = texts.sources[index][1],
            right = source.gain and L.reputationSourceGain:format(addon.HomeAdvice.number(source.gain))
                or nil,
            text = texts.sources[index][2],
            meta = joined(parts),
            lines = lines,
            muted = state == "done",
            source = self:mapped(source),
        })
    end
    return #data.sources == 0 and L.reputationSourceNone or ""
end

function Detail:tipCards(add)
    for _, tip in ipairs(L.reputationJourney[self.status.faction.id].tips) do
        add({ icon = tipIcons[tip[1]], title = tip[2], text = tip[3] })
    end
end

function Detail:peopleCards(add)
    local id = self.status.faction.id
    local roles = L.reputationJourney[id].people
    for index, person in ipairs(addon.ReputationJourney.get(id).people) do
        local parts = { self:zone(person) }
        if person.x then
            parts[#parts + 1] = ("%.1f, %.1f"):format(person.x, person.y)
        end
        add({
            title = addon.GameNames.npc(person.npc),
            text = roles[index],
            meta = joined(parts),
            source = self:mapped(person),
        })
    end
end

function Detail:drawSection(item, index, y, width)
    local strip = self.strips[index]
    if not strip then
        strip = Theme.section(self.content, "")
        self.strips[index] = strip
    end
    strip:ClearAllPoints()
    strip:SetPoint("TOPLEFT", 0, -y)
    strip:SetWidth(width)
    Theme.setText(strip.label, item.section)
    Theme.setText(strip.meta, tostring(item.count))
    strip:Show()
    return y + sectionHeight + cardGap
end

function Detail:drawCard(item, index, y, width, x)
    local card = self.cards[index]
    if not card then
        card = createCard(self.content, self.openMap)
        self.cards[index] = card
    end
    card.source = item.source
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", x, -y)
    card:SetWidth(width)
    Theme.setOutline(card.edges, item.accent and colors.gold or colors.divider)
    card.accent:SetShown(item.accent == true)
    Art.setIconTile(card.tile, item.icon and gameIcon(item.icon) or nil)
    card.check:SetShown(item.check == true)
    card.map:SetShown(item.source ~= nil)
    local top = item.tight and 8 or pad - 2
    card.map:ClearAllPoints()
    card.map:SetPoint("TOPRIGHT", -8, -top)
    local left = item.icon and pad + 46 or item.check and pad + 24 or pad + 2
    local mapWidth = item.source and 32 or 0
    -- The figure keeps its own width; the title wraps beside it.
    Theme.setText(card.right, item.right or "")
    card.right:SetTextColor(unpack(item.muted and colors.muted or colors.goldBright))
    card.right:ClearAllPoints()
    card.right:SetPoint("TOPRIGHT", -(pad + mapWidth), -top)
    local figure = item.right and math.ceil(Theme.textWidth(card.right, 7)) + 10 or 0
    local inner = width - left - pad - mapWidth
    Theme.setText(card.title, item.title)
    card.title:SetTextColor(
        unpack(item.muted and colors.muted or item.accent and colors.goldTitle or colors.text)
    )
    card.title:ClearAllPoints()
    card.title:SetPoint("TOPLEFT", left, -top)
    card.title:SetWidth(math.max(1, inner - figure))
    local bottom = top + height(card.title, 14)
    local function block(region, value, before)
        region:SetShown(value ~= nil)
        Theme.setText(region, value or "")
        if value then
            region:ClearAllPoints()
            region:SetPoint("TOPLEFT", left, -(bottom + before))
            region:SetWidth(math.max(1, inner))
            bottom = bottom + before + height(region, 12)
        end
    end
    block(card.text, item.text, 5)
    block(card.meta, item.meta, item.text and 5 or 3)
    local lines = item.lines or {}
    if #lines > 0 then
        bottom = bottom + 4
    end
    for position, entry in ipairs(lines) do
        local line = card.lines[position]
        if not line then
            line = createLine(card)
            card.lines[position] = line
        end
        line.action = entry.action
        line:EnableMouse(entry.action ~= nil)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", left, -(bottom + 4))
        line:SetWidth(math.max(1, width - left - pad))
        Theme.setText(line.right, entry.right or "")
        Theme.setText(line.name, entry.text)
        line:Show()
        bottom = bottom + 4 + lineHeight
    end
    for position = #lines + 1, #card.lines do
        card.lines[position]:Hide()
    end
    local total = math.max(bottom + top + 1, item.icon and 34 + 2 * pad or 0)
    card:SetHeight(total)
    card:Show()
    return y + total + (item.tight and 5 or cardGap)
end

local builders = {
    path = Detail.pathCards,
    quests = Detail.questCards,
    sources = Detail.sourceCards,
    tips = Detail.tipCards,
    people = Detail.peopleCards,
}

-- What a step still asks for, then what it gives.
local function stepMeta(entry, status, context)
    local step, parts = entry.step, {}
    if entry.state == "locked" then
        if step.from and status.rank < step.from then
            parts[#parts + 1] = L.reputationStepFrom:format(standingName(step.from))
        end
        if step.level and context.level < step.level then
            parts[#parts + 1] = L.reputationStepLevel:format(step.level)
        end
    end
    if entry.gain then
        parts[#parts + 1] = L.reputationGainPoints:format(addon.HomeAdvice.number(entry.gain))
    end
    if step.quest or step.once or step.quests then
        parts[#parts + 1] = L.reputationOnce
    elseif entry.count and entry.count > 1 then
        parts[#parts + 1] = L.reputationTimes:format(entry.count)
    end
    return joined(parts)
end

-- The steps, each with its place; the open one that is worth doing now leads.
function Detail:drawSteps(width)
    local status, steps, chosen, done = self.status, {}, nil, 0
    local texts = L.reputationGuide[status.faction.id].steps
    for index, entry in ipairs(status.steps) do
        local now = status.step == entry
        chosen = now and index or chosen
        done = done + (entry.state == "done" and 1 or 0)
        steps[index] = {
            title = texts[index],
            meta = stepMeta(entry, status, self.context),
            state = entry.state == "done" and "done" or now and "current" or "todo",
            note = entry.state == "locked" and L.reputationLater or nil,
            buttons = now and self:mapped(entry.step) and {
                {
                    L.reputationMap,
                    function()
                        self.openMap(entry.step)
                    end,
                },
            } or nil,
        }
    end
    self.stepsTitle:ClearAllPoints()
    self.stepsTitle:SetPoint("TOPLEFT")
    local _, totals = addon.ReputationJourney.quests(status.faction.id, status.rank, self.context)
    Theme.setText(
        self.stepsMeta,
        totals.count == 0 and ""
            or totals.points > 0 and L.reputationQuestsLeft:format(
                totals.done,
                totals.count,
                addon.HomeAdvice.number(totals.points)
            )
            or L.reputationQuestsAll
    )
    self.stepsMeta:SetWidth(math.max(1, width - Theme.textWidth(self.stepsTitle, 9) - 14))
    self.stepsMeta:SetWordWrap(false)
    return self.steps:draw(steps, width, 0, 26, chosen or #steps + 1)
end

-- The next rewards for the character, the closest standing first; without any,
-- the ones already earned.
function Detail:drawRewards(left, top, width)
    local status, context = self.status, self.context
    local sections = addon.ReputationGuide.rewardSections(status.faction, context, true)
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
    self.rewardsTitle:ClearAllPoints()
    self.rewardsTitle:SetPoint("TOPLEFT", left, -top)
    self.rewardsTitle:SetWidth(width)
    Theme.setText(
        self.rewardsTitle,
        status.target and L.reputationOpens:format(standingName(status.target)) or L.reputationRewards
    )
    self.unnamed = {}
    local y = top + 24
    for index, entry in ipairs(rows) do
        local reward, row = entry.reward, self.rewardRows[index]
        if not row then
            row = rewardRow(self.overview, function(control)
                self:show("rewards")
                self.rewards:choose(control.reward)
            end)
            self.rewardRows[index] = row
        end
        row.reward = reward
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", left, -y)
        row:SetWidth(width)
        row:Show()
        y = y + rewardHeight
        addon.Widgets.setItem(row, entry.item)
        self.rewards:setName(row.name, entry.item)
        if not addon.NameCatalog.itemName(self.core.platform, entry.item) then
            self.unnamed[#self.unnamed + 1] = entry.item
        end
        local parts = { addon.ReputationRewards.missing(entry, context) }
        parts[#parts + 1] = standingName(reward.rank)
        Theme.setText(row.right, table.concat(parts, " · "))
        local earned = status.known and status.rank >= reward.rank
        row.right:SetTextColor(unpack(earned and colors.successText or colors.muted))
        addon.breathe()
    end
    for index = #rows + 1, #self.rewardRows do
        self.rewardRows[index]:Hide()
    end
    self.allRewards:ClearAllPoints()
    self.allRewards:SetPoint("TOPLEFT", left, -y - 8)
    Theme.setLink(self.allRewards, L.reputationAllRewards:format(#status.faction.rewards))
    local vendor = status.faction.vendor
    y = y + 34
    self.vendor:ClearAllPoints()
    self.vendor:SetPoint("TOPLEFT", left, -y)
    self.vendor:SetWidth(width)
    Theme.setText(self.vendor, L.reputationVendor:format(addon.GameNames.npc(vendor.npc)))
    y = y + height(self.vendor, 14) + 8
    self.vendorMap:SetShown(self:mapped(vendor) ~= nil)
    if self.vendorMap:IsShown() then
        self.vendorMap:ClearAllPoints()
        self.vendorMap:SetPoint("TOPLEFT", left, -y)
        y = y + 36
    end
    return y
end

function Detail:drawOverview(width)
    local across = width >= twoColumns
    local main = across and math.floor((width - columnGap) * 0.6) or width
    self.overview:SetWidth(width)
    local bottom = self:drawSteps(main)
    local left, top = across and main + columnGap or 0, across and 0 or bottom + 18
    bottom = math.max(bottom, self:drawRewards(left, top, across and width - left or width))
    self.overview:SetHeight(bottom)
    return bottom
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
        note = builders[self.chapter](self, function(item)
            items[#items + 1] = item
        end)
    end
    -- Two columns where there is room, each card in the shorter one; the
    -- stretches of the path stay in their order.
    local columns = width >= twoColumns and self.chapter ~= "path" and 2 or 1
    local wide = math.floor((width - (columns - 1) * cardGap) / columns)
    local ends = { 0, columns == 2 and 0 or math.huge }
    local cards, strips = 0, 0
    if overview then
        ends[1] = self:drawOverview(width)
    end
    for _, item in ipairs(items) do
        if item.section then
            strips = strips + 1
            local y = columns == 2 and math.max(ends[1], ends[2]) or ends[1]
            y = self:drawSection(item, strips, y, width)
            ends = { y, columns == 2 and y or math.huge }
        else
            cards = cards + 1
            local column = ends[2] < ends[1] and 2 or 1
            ends[column] = self:drawCard(item, cards, ends[column], wide, column == 2 and wide + cardGap or 0)
        end
    end
    for index = cards + 1, #self.cards do
        self.cards[index]:Hide()
    end
    for index = strips + 1, #self.strips do
        self.strips[index]:Hide()
    end
    local y = columns == 2 and math.max(ends[1], ends[2]) or ends[1]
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
        local _, totals = journey.quests(id, status.rank, context)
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
    self.summary:SetWidth(math.max(1, width - 170))
    addon.FollowButton.set(self.follow, addon.Guides.id("reputation", faction.id))
    self.banner:SetHeight((self.pane:GetHeight() or 0) < shortPage and heroShort or heroHeight)
    self:drawRanks(width)
    self:drawTabs(width)
    Theme.setText(self.info, self:chapterInfo())
    self.info:SetShown(width - self.tabs:GetWidth() > 140)
    self:drawChapter()
end
