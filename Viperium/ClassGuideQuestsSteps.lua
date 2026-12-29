local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Quests, Map = Theme.colors, addon.ClassGuideQuests, addon.ClassGuideQuestsMap
local Blocks, Diagram, View = addon.GuideBlocks, addon.DungeonGuideDiagram, addon.ClassGuideView

-- The steps of the guide of a class quest: each is a card with who gives it,
-- what to do, what it asks for and the names that open the map. The steps done
-- are closed until they are clicked.
local stateColors =
    { done = colors.success, offer = colors.gold, active = colors.gold, ready = colors.success }
local stateChips = { done = "green", offer = "gold", active = "gold", ready = "green" }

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
        pieces[#pieces + 1] = text:sub(at, name.first - 1)
        pieces[#pieces + 1] = View.questLink(card, name.place, name.name)
        at = name.last + 1
    end
    pieces[#pieces + 1] = text:sub(at)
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

local function newStep(self)
    return function(parent)
        local card = CreateFrame("Button", nil, parent)
        card.fill = Theme.rectangle(card, colors.surface)
        card.fill:SetAllPoints()
        card.edges = Theme.outline(card, colors.divider)
        card.edge = Theme.rectangle(card, colors.gold, "ARTWORK")
        card.edge:SetPoint("TOPLEFT")
        card.edge:SetPoint("BOTTOMLEFT")
        card.edge:SetWidth(3)
        Theme.disc(card, 28, colors.frame, "BORDER", 0):SetPoint("TOPLEFT", 12, -8)
        card.disc = Theme.disc(card, 24, colors.backdrop, "BORDER", 1)
        card.disc:SetPoint("TOPLEFT", 14, -10)
        card.number = Theme.text(card, "body", colors.goldTitle)
        card.number:SetPoint("CENTER", card, "TOPLEFT", 26, -22)
        card.check = Theme.icon(card, "check", 14, colors.text)
        card.check:SetPoint("CENTER", card, "TOPLEFT", 26, -22)
        card.chip = Theme.chip(card, "grey")
        card.name = Theme.text(card, "body", colors.goldTitle)
        card.name:SetPoint("TOPLEFT", 52, -14)
        card.name:SetWordWrap(false)
        card.go = Theme.actionButton(card, "primary", L.planMap, 76, function()
            self:openQuestMap(card.quest)
        end, 24)
        card.go:SetPoint("TOPRIGHT", -10, -9)
        card.words = newWords(self, card)
        card.facts, card.lines, card.icons, card.links = {}, {}, {}, {}
        card.face = addon.BossPortrait.new(card, 52)
        card:SetScript("OnClick", function(control)
            if control.closes then
                self.questOpen[control.index] = not self.questOpen[control.index] or nil
                self:layoutPanel()
            end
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

local function newStepIcon(card)
    local tile = CreateFrame("Button", nil, card)
    tile.back = Theme.rectangle(tile, colors.frame, "BORDER")
    tile.back:SetSize(30, 30)
    tile.back:SetPoint("LEFT")
    Widgets.itemIcon(tile, 28, 1)
    tile.itemIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    tile.name = Theme.text(tile, "meta", colors.text)
    tile.name:SetPoint("LEFT", 38, 0)
    tile.name:SetWordWrap(false)
    Theme.hint(tile, function(control)
        return control.spellName
    end)
    tile:SetHeight(30)
    return tile
end

-- What the step asks for and the abilities to use, as icons with a name.
function View:questStepIcons(card, step, y, width)
    local used, x = 0, 0
    local function add(name, set)
        used = used + 1
        local tile = card.icons[used] or newStepIcon(card)
        card.icons[used] = tile
        tile.itemLink, tile.spellName = nil, nil
        set(tile)
        Theme.setText(tile.name, name)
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
        local name = self:questItem(item[1])
        add(item[2] > 1 and L.classQuestCount:format(item[2], name) or name, function(tile)
            Widgets.setItem(tile, item[1])
        end)
    end
    for _, spell in ipairs(step.spells or {}) do
        local name, texture = Quests.spell(self.core.platform, self.classID, spell)
        add(name, function(tile)
            tile.spellName = name
            tile.itemIcon:SetTexture(texture)
        end)
    end
    for index = used + 1, #card.icons do
        card.icons[index]:Hide()
    end
    return used > 0 and y + 38 or y
end

function View:questStep(row, index)
    local blocks, step, reading = self.blocks, row.steps[index], row.reading.states[index]
    local card, width = blocks:block("questStep", newStep(self)), blocks.width
    local state = reading.state
    local mapped, done = Quests.open[state] == true, state == "done"
    card.quest, card.index, card.closes = reading.quest, index, done
    local full = not done or self.questOpen[index]
    card.fill:SetColorTexture(unpack(mapped and colors.panelHeader or colors.surface))
    Theme.setOutline(card.edges, mapped and colors.selectedEdge or colors.divider)
    card.edge:SetColorTexture(unpack(stateColors[state] or colors.divider))
    card.disc:SetVertexColor(unpack(done and colors.emerald or colors.backdrop))
    Theme.setText(card.number, done and "" or tostring(index))
    card.check:SetShown(done)
    local caption = state == "level" and L.classGuideFrom:format(math.max(row.chain.level, step.level or 0))
        or L.classQuestStates[state]
    Theme.setChip(card.chip, stateChips[state] or "grey", caption)
    card.chip:ClearAllPoints()
    card.chip:SetPoint("TOPRIGHT", mapped and -94 or -10, -12)
    card.go:SetShown(mapped)
    local room = width - 52 - 12
    card.name:SetWidth(math.max(60, room - card.chip:GetWidth() - (mapped and 90 or 4)))
    Theme.setText(card.name, self:questName(step, reading.quest))
    card.name:SetTextColor(unpack(done and colors.muted or colors.goldTitle))
    local face = full and step.boss and addon.DungeonData.bossPortraits[step.boss]
    card.face:SetShown(face ~= nil and face ~= false)
    if face then
        addon.BossPortrait.set(card.face, self.core.platform, {
            kind = "boss",
            portrait = face,
            level = addon.DungeonData.bossLevels[step.boss],
        })
        card.face:ClearAllPoints()
        card.face:SetPoint("TOPRIGHT", -14, -44)
        room = room - 68
    end
    local y, facts, lines = 40, 0, 0
    if full then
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
        tell(L.classQuestFrom, self:questGivers(step, card))
        tell(L.classQuestTo, self:questWhere(addon.QuestPlaces.finish(reading.quest), card))
        local group = step.group or nil
        tell(
            L.classQuestWho,
            step.dungeon
                    and L.classQuestInside:format(
                        Widgets.display(addon.DungeonCatalogue.name(self.core.platform, step.dungeon))
                    )
                or group and L.classQuestGroups[group]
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
        if face then
            y = math.max(y, 106)
        end
        y = y + 6
    else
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
    local height = full and y or 44
    card:SetSize(width, height)
    blocks.y = blocks.y + height + 6
end
