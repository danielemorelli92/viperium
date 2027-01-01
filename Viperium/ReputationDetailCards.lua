local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, Detail = Theme.colors, addon.ReputationDetailView
local ui = Detail.ui
local height, joined, standingName = ui.height, ui.joined, ui.standingName
local pad, twoColumns = ui.pad, ui.twoColumns

-- The quests of a reputation as cards, by what can be done now, from
-- ReputationJourney.
local sectionHeight, cardGap, cardTop = 26, 5, 8

-- One quest: its name with the points on the right, what it asks for and, when
-- it has a place, the button of its map.
local function createCard(parent, openMap)
    local card = Theme.plate(parent)
    card.check = Theme.icon(card, "check", 16, colors.successText)
    card.check:SetPoint("TOPLEFT", pad, -9)
    card.title = Theme.text(card, "body", colors.text)
    card.title:SetWordWrap(true)
    card.right = Theme.text(card, "body", colors.goldBright)
    card.right:SetJustifyH("RIGHT")
    card.right:SetWordWrap(false)
    card.meta = Theme.text(card, "meta", colors.muted)
    card.meta:SetWordWrap(true)
    card.map = Theme.iconButton(card, "search", L.reputationMap, 24, function()
        openMap(card.source)
    end)
    card.map:SetPoint("TOPRIGHT", -8, -cardTop)
    return card
end

--- Hands the quests to `add`, and returns the line over them.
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
            if state == "locked" and quest.id and context.level >= (quest.level or 1) then
                local first = addon.QuestNeeds.waits(self.core.platform, quest.id)
                parts[#parts + 1] = first and L.dungeonQuestFirst:format(first) or nil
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
            done = state == "done",
            source = state ~= "done" and self:mapped(quest) and {
                questID = addon.ReputationJourney.questId(quest, context.level),
                npc = quest.npc,
                map = quest.map,
                x = quest.x,
                y = quest.y,
            } or nil,
        })
    end
    if #rows == 0 then
        return L.reputationQuestNone
    elseif totals.count == 0 then
        return ""
    end
    local left = totals.points > 0 and L.reputationQuestPoints:format(addon.HomeAdvice.number(totals.points))
    return joined({ L.reputationQuestsDone:format(totals.done, totals.count), left or nil })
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
    Theme.setOutline(card.edges, colors.divider)
    card.check:SetShown(item.done)
    card.map:SetShown(item.source ~= nil)
    local left = item.done and pad + 24 or pad + 2
    local mapWidth = item.source and 32 or 0
    -- The figure keeps its own width; the title wraps beside it.
    Theme.setText(card.right, item.right or "")
    card.right:SetTextColor(unpack(item.done and colors.muted or colors.goldBright))
    card.right:ClearAllPoints()
    card.right:SetPoint("TOPRIGHT", -(pad + mapWidth), -cardTop)
    local figure = item.right and math.ceil(Theme.textWidth(card.right, 7)) + 10 or 0
    local inner = width - left - pad - mapWidth
    Theme.setText(card.title, item.title)
    card.title:SetTextColor(unpack(item.done and colors.muted or colors.text))
    card.title:ClearAllPoints()
    card.title:SetPoint("TOPLEFT", left, -cardTop)
    card.title:SetWidth(math.max(1, inner - figure))
    local bottom = cardTop + height(card.title, 14)
    card.meta:SetShown(item.meta ~= nil)
    if item.meta then
        Theme.setText(card.meta, item.meta)
        card.meta:ClearAllPoints()
        card.meta:SetPoint("TOPLEFT", left, -(bottom + 3))
        card.meta:SetWidth(math.max(1, inner))
        bottom = bottom + 3 + height(card.meta, 12)
    end
    card:SetHeight(bottom + cardTop + 1)
    card:Show()
    return y + card:GetHeight() + cardGap
end

-- Draws the cards and the section strips from `top` on and returns the bottom.
-- Two columns where there is room, each card in the shorter one.
function Detail:drawCards(items, top, width)
    local columns = width >= twoColumns and 2 or 1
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
