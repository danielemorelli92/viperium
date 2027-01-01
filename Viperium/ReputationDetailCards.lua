local _, addon = ...
local L, Theme, Art = addon.L, addon.Theme, addon.Art
local colors, Detail = Theme.colors, addon.ReputationDetailView
local ui = Detail.ui
local height, joined, standingName = ui.height, ui.joined, ui.standingName
local pad, twoColumns = ui.pad, ui.twoColumns

-- The chapters of a reputation after the first one: what their cards say, from
-- ReputationJourney, and how the cards are drawn.
local sectionHeight, cardGap, lineHeight = 26, 8, 26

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
    return "Interface\\Icons\\" .. name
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
    local totals = journey.totals(status.faction.id, status.rank, context)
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
        local whole = width - left - pad - 20
        local room = whole - 8 - Theme.textWidth(line.right, 6)
        Theme.fitText(line.name, entry.text, "meta", math.max(1, room))
        -- Too long for one line: what is needed goes under the count.
        local under = entry.right ~= nil and Theme.textWidth(line.name, 6) > room
        if under then
            Theme.fitText(line.name, entry.text, "meta", whole)
        end
        line:SetHeight(under and 2 * lineHeight - 8 or lineHeight)
        line.name:ClearAllPoints()
        line.right:ClearAllPoints()
        line.name:SetPoint(under and "TOPLEFT" or "LEFT", 10, under and -7 or 0)
        line.right:SetPoint(under and "BOTTOMRIGHT" or "RIGHT", -10, under and 7 or 0)
        line.name:SetPoint(
            "RIGHT",
            under and line or line.right,
            under and "RIGHT" or "LEFT",
            under and -10 or -8,
            0
        )
        line:Show()
        bottom = bottom + 4 + line:GetHeight()
    end
    for position = #lines + 1, #card.lines do
        card.lines[position]:Hide()
    end
    local total = math.max(bottom + top + 1, item.icon and 34 + 2 * pad or 0)
    card:SetHeight(total)
    card:Show()
    return y + total + (item.tight and 5 or cardGap)
end

-- Draws the cards and the section strips from `top` on and returns the bottom.
-- Two columns where there is room, each card in the shorter one; the stretches
-- of the path stay in their order.
function Detail:drawCards(items, top, width)
    local columns = width >= twoColumns and self.chapter ~= "path" and 2 or 1
    local wide = math.floor((width - (columns - 1) * cardGap) / columns)
    local ends = { top, columns == 2 and 0 or math.huge }
    local cards, strips = 0, 0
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
    return columns == 2 and math.max(ends[1], ends[2]) or ends[1]
end

-- Each chapter hands its cards to `add` and returns the note under them.
Detail.chapterCards = {
    path = Detail.pathCards,
    quests = Detail.questCards,
    sources = Detail.sourceCards,
    tips = Detail.tipCards,
    people = Detail.peopleCards,
}
