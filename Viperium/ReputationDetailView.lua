local _, addon = ...
local L, Theme, Art = addon.L, addon.Theme, addon.Art
local colors = Theme.colors
local Detail = {}
Detail.__index = Detail
addon.ReputationDetailView = Detail

-- The complete guide of one reputation over the whole Reputazioni page: its
-- picture and standing on top, the chapters on the left and the chosen one
-- on the right, drawn as cards from ReputationJourney.
local backHeight, gap, pad = 30, 14, 12
local railWidth, railNarrow, narrowPage = 220, 46, 640
local entryHeight, entryFull = 56, 46
local sectionHeight, cardGap, lineHeight = 26, 8, 26

local icons = "Interface\\Icons\\"
local chapters = {
    { "path", "INV_Misc_Map_01" },
    { "quests", "INV_Misc_Book_08" },
    { "sources", "INV_Misc_Bag_08" },
    { "tips", "INV_Misc_Note_01" },
    { "people", "INV_Misc_GroupLooking" },
    { "rewards", "INV_Box_02" },
}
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

local function chapterEntry(parent, onClick)
    local row = Theme.surface(parent, onClick)
    row.lip:Hide()
    row.accent = Theme.rectangle(row, colors.gold, "ARTWORK")
    row.accent:SetPoint("TOPLEFT")
    row.accent:SetPoint("BOTTOMLEFT")
    row.accent:SetWidth(3)
    row.tile = Art.iconTile(row, 30)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetWordWrap(false)
    row.info = Theme.text(row, "meta", colors.muted)
    row.info:SetWordWrap(false)
    row:SetScript("OnEnter", function(button)
        if button.tooltip then
            Theme.showTooltip(button, button.tooltip, { button.info:GetText() })
        end
    end)
    row:SetScript("OnLeave", function()
        Theme.hideTooltip()
    end)
    return row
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

function Detail.new(core, parent, onBack, openMap)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    pane:Hide()
    local self = setmetatable({
        core = core,
        pane = pane,
        openMap = openMap,
        chapter = "path",
        entries = {},
        cards = {},
        strips = {},
    }, Detail)
    self.back = Theme.backLink(pane, L.reputations, onBack)
    self.back:SetPoint("TOPLEFT", 0, 0)

    local banner = Art.banner(pane, core.platform, Theme.hex("#0F1714"), true)
    banner:SetPoint("TOPLEFT", 0, -backHeight)
    banner:SetPoint("TOPRIGHT", 0, -backHeight)
    self.banner = banner
    local caption = CreateFrame("Frame", nil, banner)
    caption:SetAllPoints()
    caption:SetFrameLevel(banner.canvas:GetFrameLevel() + 2)
    Theme.outline(caption, colors.frame, 1, 0, "OVERLAY")
    self.name = Theme.text(caption, "page", colors.goldTitle)
    self.name:SetPoint("TOPLEFT", 16, -11)
    self.name:SetPoint("RIGHT", -16, 0)
    self.name:SetWordWrap(false)
    self.summary = Theme.text(caption, "body", colors.secondary)
    self.summary:SetPoint("TOPLEFT", 16, -39)
    self.summary:SetPoint("RIGHT", -16, 0)
    self.summary:SetWordWrap(false)
    self.bar = Theme.progress(caption, 10, colors.success)
    self.bar:SetPoint("BOTTOMLEFT", 16, 14)
    self.standing = Theme.text(caption, "body", colors.goldBright)
    self.standing:SetPoint("BOTTOMLEFT", self.bar, "TOPLEFT", 0, 6)
    self.points = Theme.text(caption, "meta", colors.secondary)
    self.points:SetPoint("BOTTOMRIGHT", self.bar, "TOPRIGHT", 0, 6)
    self.points:SetJustifyH("RIGHT")

    self.rail = Theme.plate(pane)
    self.rail:SetPoint("TOPLEFT", banner, "BOTTOMLEFT", 0, -gap)
    self.rail:SetPoint("BOTTOMLEFT")
    for index, chapter in ipairs(chapters) do
        local key = chapter[1]
        local row = chapterEntry(self.rail, function()
            self:show(key)
        end)
        row.key = key
        Art.setIconTile(row.tile, gameIcon(chapter[2]))
        Theme.setText(row.name, L.reputationChapters[key])
        self.entries[index] = row
    end

    local panel = Theme.panel(pane, "")
    panel:SetPoint("TOPLEFT", self.rail, "TOPRIGHT", gap, 0)
    panel:SetPoint("BOTTOMRIGHT")
    self.panel = panel
    self.scroll = CreateFrame("ScrollFrame", nil, panel.body, "UIPanelScrollFrameTemplate")
    self.scroll:SetPoint("TOPLEFT")
    self.scroll:SetPoint("BOTTOMRIGHT", -20, 0)
    self.content = CreateFrame("Frame", nil, self.scroll)
    self.content:SetSize(1, 1)
    self.scroll:SetScrollChild(self.content)
    Theme.styleScrollBar(self.scroll)
    self.note = Theme.text(self.content, "meta", colors.muted)
    self.note:SetWordWrap(true)
    self.rewards = addon.ReputationRewards.new(core, panel.body, 0, openMap)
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
    self.chapter = "path"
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
    local advice = addon.HomeAdvice
    local ends = math.min(phase.to, source.upTo or phase.to)
    return L.reputationSourceTimes:format(advice.number(count), standingName(ends)),
        items and source.unit and L.reputationSourceItems:format(
            advice.number(items),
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
                            L.reputationTimesShort:format(addon.HomeAdvice.number(count)),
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
                questID = quest.id,
                npc = quest.npc,
                map = quest.map,
                x = quest.x,
                y = quest.y,
            } or nil,
            tight = true,
        })
    end
    local data = addon.ReputationJourney.get(status.faction.id)
    local notes = {}
    if totals.points > 0 then
        notes[1] = L.reputationQuestPoints:format(addon.HomeAdvice.number(totals.points))
    end
    if #rows == 0 then
        notes[1] = L.reputationQuestNone
    end
    if data.partial then
        notes[#notes + 1] = L.reputationQuestPartial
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
    Theme.setText(strip.label, item.section:upper())
    Theme.setText(strip.meta, tostring(item.count))
    strip:Show()
    return y + sectionHeight + cardGap
end

function Detail:drawCard(item, index, y, width)
    local card = self.cards[index]
    if not card then
        card = createCard(self.content, self.openMap)
        self.cards[index] = card
    end
    card.source = item.source
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", 0, -y)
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

function Detail:drawChapter()
    local rewards = self.chapter == "rewards"
    Theme.setText(self.panel.title, L.reputationChapters[self.chapter])
    self.scroll:SetShown(not rewards)
    self.rewards.pane:SetShown(rewards)
    if rewards then
        self.rewards:draw(self.status, self.context)
        return
    end
    local items = {}
    local note = builders[self.chapter](self, function(item)
        items[#items + 1] = item
    end)
    local width = math.max(1, math.floor(self.scroll:GetWidth() or 0))
    local y, cards, strips = 0, 0, 0
    for _, item in ipairs(items) do
        if item.section then
            strips = strips + 1
            y = self:drawSection(item, strips, y, width)
        else
            cards = cards + 1
            y = self:drawCard(item, cards, y, width)
        end
    end
    for index = cards + 1, #self.cards do
        self.cards[index]:Hide()
    end
    for index = strips + 1, #self.strips do
        self.strips[index]:Hide()
    end
    if not note or note == "" then
        note = (self.chapter == "path" or self.chapter == "sources") and L.reputationBase or ""
    end
    self.note:ClearAllPoints()
    self.note:SetPoint("TOPLEFT", 2, -(y + 4))
    self.note:SetWidth(width - 4)
    Theme.setText(self.note, note)
    self.content:SetSize(width, y + 4 + height(self.note, 12) + 4)
end

-- What each chapter holds, under its name.
function Detail:infos()
    local status, context = self.status, self.context
    local id = status.faction.id
    local journey, info = addon.ReputationJourney, L.reputationChapterInfo
    local data = journey.get(id)
    local _, totals = journey.quests(id, status.rank, context)
    local phases, at = journey.phases(status), nil
    for index, row in ipairs(phases) do
        at = at or row.state == "now" and index or nil
    end
    local _, mine = addon.ReputationGuide.rewardSections(status.faction, context, true)
    return {
        path = at and info.path:format(at, #phases) or info.pathDone,
        quests = #data.quests > 0 and info.quests:format(totals.done, totals.count) or info.noQuests,
        sources = #data.sources > 0 and info.sources:format(#data.sources) or info.noSources,
        tips = info.tips:format(#L.reputationJourney[id].tips),
        people = info.people:format(#data.people),
        rewards = info.rewards:format(mine, #status.faction.rewards),
    }
end

function Detail:drawRail(narrow, space)
    self.rail:SetWidth(narrow and railNarrow or railWidth)
    local size = math.min(entryHeight, math.floor((space - 2) / #chapters))
    local infos = self:infos()
    for index, row in ipairs(self.entries) do
        local chosen = row.key == self.chapter
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 1, -(1 + (index - 1) * size))
        row:SetPoint("RIGHT", -1, 0)
        row:SetHeight(size)
        row.fill:SetColorTexture(unpack(chosen and colors.selected or { 0, 0, 0, 0 }))
        row.accent:SetShown(chosen)
        row.name:SetTextColor(unpack(chosen and colors.selectedText or colors.text))
        local tile = math.min(30, size - 6)
        row.tile:SetSize(tile, tile)
        row.tile:ClearAllPoints()
        row.tile:SetPoint("LEFT", narrow and (railNarrow - 2 - tile) / 2 or 12, 0)
        row.tooltip = narrow and L.reputationChapters[row.key] or nil
        row.name:SetShown(not narrow)
        row.info:SetShown(not narrow and size >= entryFull)
        Theme.setText(row.info, infos[row.key])
        local text = size >= entryFull and math.floor((size - 32) / 2) or math.floor((size - 14) / 2)
        for region, top in pairs({ [row.name] = text, [row.info] = text + 19 }) do
            region:ClearAllPoints()
            region:SetPoint("TOPLEFT", 54, -top)
            region:SetPoint("RIGHT", -6, 0)
        end
    end
end

function Detail:drawBanner(width, narrow)
    local status, advice = self.status, addon.HomeAdvice
    local faction = status.faction
    self.banner:SetHeight(narrow and 92 or math.max(104, math.min(130, math.floor(width / 7))))
    local file = Art.reputationFile(faction.id)
    if not (self.banner.subject and self.banner.subject.file == file) then
        self.banner:set({ file = file })
    end
    Theme.setText(self.name, faction.name)
    self.summary:SetShown(not narrow)
    Theme.setText(self.summary, L.reputationGuide[faction.id].summary)
    local bar = math.floor(math.min(420, width * 0.52))
    self.bar:SetWidth(bar)
    Theme.setProgress(self.bar, status.complete and 1 or status.known and status.progress or 0, bar)
    local text = status.known and standingName(status.rank) or L.reputationUnknown
    if status.known and status.size then
        text = text
            .. "  |cffb3bfb0"
            .. L.reputationProgress:format(advice.number(status.current), advice.number(status.size))
            .. "|r"
    end
    Theme.setText(self.standing, text)
    self.points:SetShown(not narrow)
    Theme.setText(
        self.points,
        status.target
                and L.reputationMissing:format(advice.number(status.missing), standingName(status.target))
            or ""
    )
end

function Detail:draw(status, context)
    self.status, self.context = status, context
    local width, tall = self.pane:GetWidth() or 0, self.pane:GetHeight() or 0
    local narrow = width < narrowPage
    Theme.setTrail(self.back, status.faction.name)
    self:drawBanner(width, narrow)
    self:drawRail(narrow, tall - backHeight - self.banner:GetHeight() - gap)
    self:drawChapter()
end
