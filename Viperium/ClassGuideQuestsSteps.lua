local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Quests, Map = Theme.colors, addon.ClassGuideQuests, addon.ClassGuideQuestsMap
local Blocks, Diagram, View = addon.GuideBlocks, addon.DungeonGuideDiagram, addon.ClassGuideView

-- The steps of the guide of a class quest, a line each. The one to do now is
-- open: who gives it, what to do, what it asks for, the names that open the map
-- and its own map. A click opens another in its place.
local stateColors = {
    done = colors.successText,
    offer = colors.goldTitle,
    active = colors.goldTitle,
    ready = colors.successText,
}

-- A name that opens the map: a link of the client inside the sentence, so that
-- it wraps with the words around it.
local linkColor = ("|cff%02x%02x%02x"):format(
    math.floor(Map.linkColor[1] * 255 + 0.5),
    math.floor(Map.linkColor[2] * 255 + 0.5),
    math.floor(Map.linkColor[3] * 255 + 0.5)
)

function View.questLink(card, place, name)
    card.links[#card.links + 1] = { place = place, name = name }
    return ("%s|Haddon:Viperium:%d|h%s|h|r"):format(linkColor, #card.links, name)
end

-- A sentence of the step with its names as links.
local function linked(card, step, text)
    local pieces, at = {}, 1
    for _, name in ipairs(Quests.named(step, text)) do
        pieces[#pieces + 1] = Quests.shown(text:sub(at, name.first - 1))
        pieces[#pieces + 1] = View.questLink(card, name.place, Quests.shown(name.name))
        at = name.last + 1
    end
    pieces[#pieces + 1] = Quests.shown(text:sub(at))
    return table.concat(pieces)
end

-- The words of a step stand on a frame of their own, which hears the links and
-- leaves every other click to the card.
local function newWords(self, card)
    local words = CreateFrame("Frame", nil, card)
    words:SetAllPoints()
    if words.SetHyperlinksEnabled then
        words:SetHyperlinksEnabled(true)
        local function target(data)
            return card.links[tonumber(tostring(data):match("(%d+)$"))]
        end
        words:SetScript("OnHyperlinkClick", function(_, data)
            local row = target(data)
            if row then
                Map.open(self.core.platform, row.place, row.name)
            end
        end)
        words:SetScript("OnHyperlinkEnter", function(_, data)
            local row = target(data)
            if row then
                local zone = self:questZoneName(row.place.map)
                Theme.showTooltip(words, row.name, { zone, L.classQuestMarkOpen }, "ANCHOR_CURSOR")
            end
        end)
        words:SetScript("OnHyperlinkLeave", Theme.hideTooltip)
    end
    return words
end

-- One step is open at a time. The line that was clicked stays where it is on
-- the screen, whatever closes above it.
function View:toggleStep(card)
    local current = self:currentQuest().reading.current
    if card.open then
        self.questOpen = 0
    else
        self.questOpen = card.index ~= current and card.index or nil
    end
    self.questZone = nil
    local before = card.top
    self:layoutPanel()
    self.scroll:SetVerticalScroll(math.max(0, (self.scroll:GetVerticalScroll() or 0) + card.top - before))
end

local function newStep(self)
    return function(parent)
        local card = CreateFrame("Button", nil, parent)
        card.fill, card.edges = Theme.roundBox(card, colors.surface, colors.divider)
        Theme.disc(card, 28, colors.frame, "BORDER", 0):SetPoint("TOPLEFT", 12, -8)
        card.disc = Theme.disc(card, 24, colors.backdrop, "BORDER", 1)
        card.disc:SetPoint("TOPLEFT", 14, -10)
        card.number = Theme.text(card, "body", colors.goldTitle)
        card.number:SetPoint("CENTER", card, "TOPLEFT", 26, -22)
        card.check = Theme.icon(card, "check", 14, colors.text)
        card.check:SetPoint("CENTER", card, "TOPLEFT", 26, -22)
        card.arrow = Theme.icon(card, "right", 13)
        card.arrow:SetPoint("CENTER", card, "TOPRIGHT", -20, -22)
        card.note = Theme.text(card, "meta", colors.muted)
        card.name = Theme.text(card, "body", colors.goldTitle)
        card.name:SetPoint("TOPLEFT", 52, -14)
        card.name:SetWordWrap(false)
        card.go = Theme.actionButton(card, "primary", L.planMap, 76, function()
            self:openQuestMap(card.quest, card.step)
        end, 24)
        card.go:SetPoint("TOPRIGHT", -38, -10)
        card.words = newWords(self, card)
        card.facts, card.lines, card.icons, card.links = {}, {}, {}, {}
        card.face = addon.BossPortrait.new(card, 52)
        card:SetScript("OnClick", function(control)
            self:toggleStep(control)
        end)
        return card
    end
end

-- "Prendi da   Uzzek · The Barrens", from `left` on
local function fact(card, index, name, value, y, width, left)
    local row = card.facts[index]
    if not row then
        row = {
            name = Theme.text(card, "meta", colors.muted),
            value = Theme.text(card.words, "meta", colors.text),
        }
        row.value:SetWordWrap(true)
        card.facts[index] = row
    end
    row.name:ClearAllPoints()
    row.name:SetPoint("TOPLEFT", left, -y)
    row.value:ClearAllPoints()
    row.value:SetPoint("TOPLEFT", left + 90, -y)
    row.value:SetWidth(width - left - 38)
    Theme.setText(row.name, name)
    Theme.setText(row.value, value)
    row.name:Show()
    row.value:Show()
    return y + Blocks.height(row.value, 13) + 4
end

-- A sentence, with a sign before it when it is a part, a danger or a way out.
local function sentence(card, index, text, y, width, glyph, color)
    local row = card.lines[index]
    if not row then
        row =
            { glyph = card:CreateTexture(nil, "ARTWORK"), text = Theme.text(card.words, "body", colors.text) }
        row.glyph:SetSize(16, 16)
        row.text:SetWordWrap(true)
        card.lines[index] = row
    end
    local left = glyph and 74 or 52
    row.glyph:SetShown(glyph ~= nil)
    if glyph then
        Diagram.glyph(row.glyph, glyph, color)
        row.glyph:ClearAllPoints()
        row.glyph:SetPoint("TOPLEFT", 52, -y)
    end
    row.text:ClearAllPoints()
    row.text:SetPoint("TOPLEFT", left, -y)
    row.text:SetWidth(width - left + 52)
    row.text:SetTextColor(unpack(glyph and color ~= colors.gold and color or colors.text))
    Theme.setText(row.text, text)
    row.text:Show()
    return y + Blocks.height(row.text, 15) + 6
end

-- What the step asks for and the abilities to use, as icons with a name.
function View:questStepIcons(card, step, y, width)
    local used, x = 0, 0
    local function add(row, count)
        used = used + 1
        local tile = card.icons[used] or View.newQuestIcon(card)
        card.icons[used] = tile
        local name = self:setQuestIcon(tile, row)
        Theme.setText(tile.name, count and count > 1 and L.classQuestCount:format(count, name) or name)
        local room = math.min(width, 38 + math.ceil(Theme.textWidth(tile.name, 6)) + 14)
        if x > 0 and x + room > width then
            x, y = 0, y + 36
        end
        tile.name:SetWidth(room - 40)
        tile:SetWidth(room)
        tile:ClearAllPoints()
        tile:SetPoint("TOPLEFT", 52 + x, -y)
        tile:Show()
        x = x + room
    end
    for _, item in ipairs(step.items or {}) do
        add({ item = item[1] }, item[2])
    end
    for _, spell in ipairs(step.spells or {}) do
        add({ spell = spell })
    end
    for index = used + 1, #card.icons do
        card.icons[index]:Hide()
    end
    return used > 0 and y + 38 or y
end

-- Its line: the number or the check, the name, how it stands and the map.
local function drawLine(self, card, row, index, width)
    local step, reading = row.steps[index], row.reading.states[index]
    local state, full, done = reading.state, card.open, reading.state == "done"
    local mapped = full and Quests.open[state] == true
    card.fill:SetColorTexture(unpack(full and colors.panelHeader or colors.surface))
    Theme.setOutline(card.edges, full and colors.selectedEdge or colors.divider)
    card.disc:SetVertexColor(unpack(done and colors.emerald or colors.backdrop))
    Theme.setText(card.number, done and "" or tostring(index))
    card.check:SetShown(done)
    Theme.setIcon(card.arrow, full and "down" or "right")
    card.go:SetShown(mapped)
    -- One gold button: the step to do now.
    Theme.styleButton(card.go, index == row.reading.current and "primary" or "secondary")
    local caption = state == "level" and L.classGuideFrom:format(math.max(row.chain.level, step.level or 0))
        or state ~= "waiting" and L.classQuestStates[state]
        or ""
    local right = mapped and 124 or 38
    Theme.setText(card.note, caption)
    card.note:SetTextColor(unpack(stateColors[state] or colors.muted))
    card.note:ClearAllPoints()
    card.note:SetPoint("RIGHT", card, "TOPRIGHT", -right, -22)
    card.name:SetWidth(math.max(60, width - 52 - right - math.ceil(Theme.textWidth(card.note, 6)) - 12))
    Theme.fitText(card.name, self:questName(step, reading.quest), "body")
    card.name:SetTextColor(
        unpack(done and not full and colors.muted or full and colors.goldTitle or colors.text)
    )
end

-- The boss of the step at the right of its words; true when there is a portrait.
local function drawFace(self, card, boss)
    local face = boss and addon.DungeonData.bossPortraits[boss]
    card.face:SetShown(face and true or false)
    if not face then
        return false
    end
    addon.BossPortrait.set(card.face, self.core.platform, {
        kind = "boss",
        portrait = face,
        level = addon.DungeonData.bossLevels[boss],
    })
    card.face:ClearAllPoints()
    card.face:SetPoint("TOPRIGHT", -14, -44)
    return true
end

-- What the open step says under its line, from who gives it to its map; returns
-- the height of the card and how many facts and sentences it has.
local function drawWords(self, card, step, reading, width)
    local state, faced = reading.state, drawFace(self, card, step.boss)
    local room = width - 52 - 12 - (faced and 68 or 0)
    local y, facts, lines = 40, 0, 0
    card.links = {}
    local function say(text, glyph, color)
        lines = lines + 1
        y = sentence(card, lines, text, y, room, glyph, color)
    end
    local function tell(name, value, left)
        if value then
            facts = facts + 1
            y = fact(card, facts, name, value, y, room, left or 52)
        end
    end
    local function answer(notes, left)
        local before = facts
        for _, key in ipairs(Quests.answers) do
            tell(L.classQuestAnswers[key], notes[key] and linked(card, step, notes[key]), left)
        end
        y = facts > before and y + 4 or y
    end
    -- A quest in the journal has only to be handed in.
    if state ~= "active" and state ~= "ready" then
        tell(L.classQuestFrom, self:questGivers(step, card))
    end
    tell(
        L.classQuestTo,
        reading.quest and self:questWhere(addon.QuestPlaces.finish(reading.quest), card) or nil
    )
    local dungeon = step.dungeon and addon.DungeonCatalogue.name(self.core.platform, step.dungeon)
    tell(
        L.classQuestWho,
        dungeon and L.classQuestInside:format(Widgets.display(dungeon))
            or step.group and L.classQuestGroups[step.group]
    )
    y = y + 4
    say(linked(card, step, step[3]))
    answer(step)
    for _, part in ipairs(Quests.parts(step)) do
        say(linked(card, step, part[1]), "arrow", colors.gold)
        answer(part, 74)
    end
    y = self:questStepIcons(card, step, y, room)
    if step.warn then
        say(linked(card, step, step.warn), "watch", Theme.chipStyles.red[3])
    end
    if step.lost then
        say(L.classQuestLost:format(linked(card, step, step.lost)), "arrow", colors.info)
    end
    if faced then
        y = math.max(y, 106)
    end
    local left = width >= 520 and 52 or 12
    y = self:questMap(card, step, reading, left, y + 4, width - left - 14) + 4
    return y, facts, lines
end

--- One step of the quest: its line, and the rest when it is the open one.
function View:questStep(row, index)
    local blocks, step, reading = self.blocks, row.steps[index], row.reading.states[index]
    local card, width = blocks:block("questStep", newStep(self)), blocks.width
    card.quest, card.step, card.index, card.top = reading.quest, step, index, blocks.y
    card.open = index == (self.questOpen or row.reading.current)
    drawLine(self, card, row, index, width)
    local height, facts, lines = 44, 0, 0
    if card.open then
        height, facts, lines = drawWords(self, card, step, reading, width)
    else
        card.face:Hide()
        View.hideQuestMap(card)
        for _, icon in ipairs(card.icons) do
            icon:Hide()
        end
    end
    for position = facts + 1, #card.facts do
        card.facts[position].name:Hide()
        card.facts[position].value:Hide()
    end
    for position = lines + 1, #card.lines do
        card.lines[position].glyph:Hide()
        card.lines[position].text:Hide()
    end
    card:SetSize(width, height)
    blocks.y = blocks.y + height + 6
end
