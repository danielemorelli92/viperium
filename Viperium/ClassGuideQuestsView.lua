local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Quests, Map = Theme.colors, addon.ClassGuideQuests, addon.ClassGuideQuestsMap
local Blocks, Diagram, Pictures = addon.GuideBlocks, addon.DungeonGuideDiagram, addon.GuidePictures
-- Guida di classe › Missioni: on the left the class quests by level, on the
-- right the guide of the chosen one: what to do now, what it gives, what to
-- bring, the map and every step. It is a mode of ClassGuideView, which owns
-- the page and its column of blocks.
local View = addon.ClassGuideView

local rowHeight, rowGap = 54, 5
local iconSize = 36
local open = { offer = true, active = true, ready = true }
local stateColors =
    { done = colors.success, offer = colors.gold, active = colors.gold, ready = colors.success }
local stateChips = { done = "green", offer = "gold", active = "gold", ready = "green" }

local function display(text)
    return Widgets.display(text)
end

-- The player's race; nil shows every way.
function View:race()
    local member = self:member()
    return member and member.raceID
end

function View:hasQuests()
    return #Quests.list(self.classID, self:race()) > 0
end

-- Where a step leads now. In progress it is the objective still to do, which
-- its map button opens too.
function View:questGoal(state)
    if state.state == "active" then
        return (addon.Navigation.questPlace(self.core.platform, state.quest))
    end
    return addon.QuestPlaces[state.state == "ready" and "finish" or "start"](state.quest)
end

-- Reads the journal again: rows of Quests.list with the way the player is on
-- (or chose), its progress and a mark that changes with it.
function View:readQuests()
    local platform, rows, marks = self.core.platform, Quests.list(self.classID, self:race()), {}
    local before = {}
    for _, row in ipairs(self.quests or {}) do
        before[row.chain.id] = row
    end
    for index, row in ipairs(rows) do
        local best
        for number, path in ipairs(row.paths) do
            local states, done, current = Quests.progress(platform, row.chain, path.steps, self.level)
            local at = states[current or 1].state
            local weight = done + ((at == "active" or at == "ready") and 0.5 or 0)
            path.reading = { states = states, done = done, current = current }
            if not best or weight > best.weight then
                best = { number = number, weight = weight }
            end
        end
        local old = before[row.chain.id]
        row.picked = old and old.picked
        row.way = row.picked or best.number
        rows[index] = row
        self.sizeOfQuest(row)
        -- A step in progress moves to another zone when an objective ends.
        local now = row.reading.states[row.reading.current]
        local goal = now and now.state == "active" and self:questGoal(now)
        marks[index] = row.mark .. (goal and goal.map or "")
    end
    self.quests = rows
    local mark = table.concat(marks, "|")
    local changed = mark ~= self.questMark
    self.questMark = mark
    return changed
end

-- What the list and the page need of the chosen way.
function View.sizeOfQuest(row)
    local path = row.paths[row.way]
    row.steps, row.reading = path.steps, path.reading
    local mark = {}
    for index, state in ipairs(row.reading.states) do
        mark[index] = state.state:sub(1, 2) .. state.quest
    end
    row.mark = table.concat(mark, ",")
end

-- The quest to open on: the one under way, the next to do, or the first.
function View:firstQuest()
    local offered
    for _, row in ipairs(self.quests) do
        local current = row.reading.current
        local state = current and row.reading.states[current].state
        if state == "active" or state == "ready" or state == "offer" and row.reading.done > 0 then
            return row.chain.id
        end
        offered = offered or state == "offer" and row.chain.id
    end
    return offered or self.quests[1] and self.quests[1].chain.id
end

function View:currentQuest()
    for _, row in ipairs(self.quests or {}) do
        if row.chain.id == self.quest then
            return row
        end
    end
end

--- Opens the guide of a class quest; without one, or with one no guide has,
--- the list on the quest to do now.
function View:openQuest(id)
    if not self.classID or not self:hasQuests() then
        return
    end
    self:showQuests()
    local row, way = Quests.find(self.classID, self:race(), id)
    if row then
        self:chooseQuest(row.chain.id, way)
    end
end

function View:showQuests()
    self.questMode = true
    self:tabChanged()
    self:readQuests()
    self.quest = self:currentQuest() and self.quest or self:firstQuest()
    self.questZone, self.questMapStep = nil, nil
    self.scroll:SetVerticalScroll(0)
    self:rearrange()
end

function View:chooseQuest(id, way)
    self.quest, self.questZone, self.questMapStep, self.questOpen = id, nil, nil, {}
    local row = self:currentQuest()
    if row and way and way ~= row.way then
        row.way, row.picked = way, way
        self.sizeOfQuest(row)
    end
    self.scroll:SetVerticalScroll(0)
    self:layoutList()
    self:layoutPanel()
end

-- The list -----------------------------------------------------------------------

local function newRow(self)
    local row = Theme.surface(self.listScroll.content, function(control)
        self:chooseQuest(control.quest)
    end)
    row:SetHeight(rowHeight)
    row.edge:Hide()
    row.lip:Hide()
    row.edges = Theme.outline(row, colors.divider)
    row.icon = Pictures.picture(row, 34)
    row.icon:EnableMouse(false)
    row.icon:SetPoint("LEFT", 10, 0)
    row.badge = CreateFrame("Frame", nil, row.icon)
    row.badge:SetSize(18, 18)
    row.badge:SetPoint("CENTER", row.icon, "BOTTOMRIGHT", -1, 1)
    Theme.disc(row.badge, 18, colors.emerald, "BORDER", 0):SetPoint("CENTER")
    Theme.icon(row.badge, "check", 12, colors.text):SetPoint("CENTER")
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 56, -10)
    row.name:SetPoint("RIGHT", -8, 0)
    row.name:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("TOPLEFT", 56, -29)
    row.meta:SetPoint("RIGHT", -8, 0)
    row.meta:SetWordWrap(false)
    row:HookScript("OnEnter", function(control)
        -- The names of the long ones are cut in the list.
        Theme.showTooltip(control, control.name:GetText(), { control.meta:GetText() })
    end)
    row:HookScript("OnLeave", Theme.hideTooltip)
    return row
end

function View:questIcon(icon)
    if icon.item then
        return Widgets.itemTexture(icon.item) or 134400
    end
    return (select(2, Quests.spell(self.core.platform, self.classID, icon.spell)))
end

local function questMeta(row)
    local current, chain = row.reading.current, row.chain
    local state = current and row.reading.states[current].state
    if not current then
        return L.classQuestLevel:format(chain.level) .. " · " .. L.classQuestStates.done, colors.successText
    elseif state == "ready" then
        return L.classQuestStates.ready, colors.successText
    elseif state == "active" or row.reading.done > 0 then
        return L.classQuestAt:format(current, #row.steps), colors.goldTitle
    elseif state == "level" then
        return L.classGuideFrom:format(chain.level), colors.muted
    end
    return L.classQuestLevel:format(chain.level) .. " · " .. L.classQuestStates.offer, colors.goldTitle
end

function View:layoutQuestList()
    local y = 6
    self.questRows = self.questRows or {}
    for index, entry in ipairs(self.quests) do
        local row = self.questRows[index] or newRow(self)
        self.questRows[index] = row
        local chosen = entry.chain.id == self.quest
        row.quest = entry.chain.id
        row:SetWidth(self.rowWidth)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 6, -y)
        row.fill:SetColorTexture(unpack(chosen and colors.selected or colors.surface))
        Theme.setOutline(row.edges, chosen and colors.selectedEdge or colors.divider)
        row.icon.texture:SetTexture(self:questIcon(entry.chain.icon))
        row.badge:SetShown(entry.reading.current == nil)
        local meta, color = questMeta(entry)
        Theme.setText(row.name, entry.chain.name)
        row.name:SetTextColor(unpack(chosen and colors.selectedText or colors.text))
        Theme.setText(row.meta, meta)
        row.meta:SetTextColor(unpack(color))
        row.icon.texture:SetAlpha(color == colors.muted and 0.5 or 1)
        row.name:SetShown(not self.compact)
        row.meta:SetShown(not self.compact)
        row:Show()
        y = y + rowHeight + rowGap
    end
    for index = #self.quests + 1, #self.questRows do
        self.questRows[index]:Hide()
    end
    self.listScroll.content:SetSize(self.rowWidth + 6, y)
end

function View:hideQuestList()
    for _, row in ipairs(self.questRows or {}) do
        row:Hide()
    end
end

--- "3 su 9 fatte", for the band.
function View:questSummary()
    local done = 0
    for _, row in ipairs(self.quests or {}) do
        done = done + (row.reading.current and 0 or 1)
    end
    return L.classQuestSummary:format(done, #(self.quests or {}))
end

-- Blocks of the guide ---------------------------------------------------------------

local function newTiles(parent)
    local pane = CreateFrame("Frame", nil, parent)
    pane.tiles = {}
    return pane
end

local function newTile(parent)
    local tile = CreateFrame("Button", nil, parent)
    Theme.rectangle(tile, colors.surface):SetAllPoints()
    Theme.outline(tile, colors.divider)
    tile.back = Theme.rectangle(tile, colors.frame, "BORDER")
    tile.back:SetSize(iconSize + 4, iconSize + 4)
    tile.back:SetPoint("TOPLEFT", 8, -8)
    Widgets.itemIcon(tile, iconSize, 0)
    tile.itemIcon:ClearAllPoints()
    tile.itemIcon:SetPoint("CENTER", tile.back)
    tile.itemIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    tile.count = Theme.text(tile, "chip", colors.text, "OVERLAY")
    tile.count:SetPoint("BOTTOMRIGHT", tile.itemIcon, -2, 2)
    tile.name = Theme.text(tile, "body", colors.goldTitle)
    tile.name:SetPoint("TOPLEFT", 58, -9)
    tile.name:SetWordWrap(false)
    tile.text = Theme.text(tile, "meta", colors.secondary)
    tile.text:SetPoint("TOPLEFT", 58, -28)
    tile.text:SetWordWrap(true)
    return tile
end

-- Spells and items with a name and a line, two in a row where they fit:
-- { spell or item, text, count }.
function View:questTiles(rows)
    local blocks = self.blocks
    local pane, width = blocks:block("questTiles", newTiles), blocks.width
    local columns = width >= 520 and #rows > 1 and 2 or 1
    local cell = math.floor((width - (columns - 1) * 8) / columns)
    local y, tallest = 0, 0
    for index, row in ipairs(rows) do
        local tile = pane.tiles[index] or newTile(pane)
        pane.tiles[index] = tile
        local column = (index - 1) % columns
        if column == 0 and index > 1 then
            y, tallest = y + tallest + 6, 0
        end
        tile.name:SetWidth(cell - 66)
        tile.text:SetWidth(cell - 66)
        if row.item then
            Theme.setText(tile.name, self:questItem(row.item))
            Widgets.setItem(tile, row.item)
        else
            local name, texture = row.name or L.classQuestOther, row.icon and self:questIcon(row.icon)
            if row.spell then
                name, texture = Quests.spell(self.core.platform, self.classID, row.spell)
            end
            Theme.setText(tile.name, name)
            tile.itemLink = nil
            tile.itemIcon:SetTexture(texture)
        end
        Theme.setText(tile.count, row.count and row.count > 1 and tostring(row.count) or "")
        Theme.setText(tile.text, row[1] or "")
        local height = math.max(iconSize + 20, 28 + Blocks.height(tile.text, 13) + 10)
        tile:SetSize(cell, height)
        tile:ClearAllPoints()
        tile:SetPoint("TOPLEFT", column * (cell + 8), -y)
        tile:Show()
        tallest = math.max(tallest, height)
    end
    for index = #rows + 1, #pane.tiles do
        pane.tiles[index]:Hide()
    end
    pane:SetSize(width, y + tallest)
    blocks.y = blocks.y + y + tallest + 8
end

-- The name of an item; itemInfoUpdated draws again when it arrives.
function View:questItem(id)
    local name = addon.NameCatalog.itemName(self.core.platform, id)
    self.missing = self.missing or {}
    self.missing[id] = not name or nil
    return display(name or L.classGuideItemLoading)
end

function View:questName(step, id)
    local name = addon.NameCatalog.questName(self.core.platform, id)
    return display(name or addon.GameNames.quest(id, step[2]))
end

-- "Uzzek · The Barrens", for a place of QuestPlaces.
-- With the card of a step, the name is a link to the place.
function View:questWhere(place, card)
    if not place then
        return nil
    end
    local parts = {}
    local name = place.npc and display(addon.GameNames.npc(place.npc))
    if name and card and place.map and place.x then
        name = self.questLink(card, place, name)
    end
    parts[1] = name or nil
    parts[#parts + 1] = self:questZoneName(place.map)
    return #parts > 0 and table.concat(parts, " · ") or nil
end

function View:questZoneName(map)
    local name = map and (addon.NameCatalog.zoneName(self.core.platform, map) or L.rewardProfessionZones[map])
    return name and display(name) or nil
end

-- Who gives a step: every person of the quests that lead to the same place.
function View:questGivers(step, card)
    local names, seen = {}, {}
    for _, id in ipairs(Quests.ids(step)) do
        local place = addon.QuestPlaces.start(id)
        local where = self:questWhere(place)
        if where and not seen[where] and #names < 3 then
            seen[where], names[#names + 1] = true, self:questWhere(place, card)
        end
    end
    return #names > 0 and table.concat(names, L.classQuestOr) or nil
end

local function openMap(self, quest)
    local platform = self.core.platform
    if not platform:inCombat() then
        local start = addon.QuestPlaces.start(quest)
        local npc = start and start.npc
        addon.Navigation.openQuestPlace(
            platform,
            quest,
            start,
            nil,
            npc and display(addon.GameNames.npc(npc))
        )
    end
end

local function newNow(self)
    return function(parent)
        local card = CreateFrame("Frame", nil, parent)
        Theme.rectangle(card, colors.panelHeader):SetAllPoints()
        Theme.outline(card, colors.selectedEdge)
        card.caption = Theme.text(card, "label", colors.gold)
        card.caption:SetPoint("TOPLEFT", 14, -10)
        card.name = Theme.text(card, "panel", colors.goldBright)
        card.name:SetPoint("TOPLEFT", 14, -26)
        card.name:SetWordWrap(false)
        card.where = Theme.text(card, "body", colors.text)
        card.where:SetPoint("TOPLEFT", 14, -48)
        card.where:SetWordWrap(true)
        card.bar = Theme.progress(card, 6)
        card.go = Theme.actionButton(card, "primary", L.planMap, 84, function()
            openMap(self, card.quest)
        end, 30)
        card.go:SetPoint("TOPRIGHT", -14, -18)
        return card
    end
end

-- What to do now, on top: the step, where and how far the quest is.
function View:questNow(row)
    local blocks, reading = self.blocks, row.reading
    local card, width = blocks:block("questNow", newNow(self)), blocks.width
    local index = reading.current
    local state = index and reading.states[index]
    local mapped = state and open[state.state]
    card:SetWidth(width)
    card.name:SetWidth(width - (mapped and 126 or 28))
    card.where:SetWidth(width - (mapped and 126 or 28))
    card.go:SetShown(mapped)
    local text
    if not index then
        Theme.setText(card.caption, L.classQuestStates.done)
        Theme.setText(card.name, row.chain.name)
        text = L.classQuestFinished
    elseif not mapped then
        local step = row.steps[index]
        Theme.setText(card.caption, L.classQuestLater)
        Theme.setText(card.name, L.classGuideFrom:format(math.max(row.chain.level, step.level or 0)))
        text = L.classQuestLaterText:format(self:questGivers(step) or self:questName(step, state.quest))
    else
        local step = row.steps[index]
        card.quest = state.quest
        Theme.setText(card.caption, L.classQuestNow:format(index, #row.steps))
        Theme.setText(card.name, self:questName(step, state.quest))
        local where = state.state == "offer" and self:questGivers(step)
            or self:questWhere(self:questGoal(state))
        text = L.classQuestNowText[state.state]
        text = where and text[1]:format(where) or text[2]
    end
    Theme.setText(card.where, text)
    local y = 48 + Blocks.height(card.where, 15) + 10
    card.bar:ClearAllPoints()
    card.bar:SetPoint("TOPLEFT", 14, -y)
    card.bar:SetWidth(width - 28)
    Theme.setProgress(card.bar, reading.done / #row.steps, width - 28, colors.success)
    card:SetHeight(y + 18)
    blocks.y = blocks.y + y + 18 + 10
end

local function newZones(self)
    return function(parent)
        local pane = CreateFrame("Frame", nil, parent)
        pane.chips = {}
        pane.pick = function(control)
            self.questZone = control.zone
            self:layoutPanel()
        end
        return pane
    end
end

-- The name of a place of Quests.places, as the map and its list say it.
function View:questPlaceName(step, place)
    if place.dungeon and step.dungeon then
        return L.classQuestEntrance:format(
            display(addon.DungeonCatalogue.name(self.core.platform, step.dungeon))
        )
    end
    if not place.name then
        return place.kind == "work" and L.classQuestWork
            or place.kind == "finish" and L.classQuestGive
            or L.classQuestTake
    end
    return display(addon.GameNames.npc(place.name))
end

local function newMapSteps(self)
    return function(parent)
        local pane = CreateFrame("Frame", nil, parent)
        pane.title = Theme.text(pane, "meta", colors.goldTitle)
        pane.title:SetPoint("TOPLEFT", 0, -5)
        pane.name = Theme.text(pane, "body", colors.text)
        pane.name:SetPoint("TOPLEFT", 0, -22)
        pane.name:SetWordWrap(false)
        local function turn(caption, by)
            return Theme.actionButton(pane, "secondary", caption, 92, function()
                self.questMapStep, self.questZone = pane.step + by, nil
                self:layoutPanel()
            end, 24)
        end
        pane.after = turn(L.classQuestMapAfter, 1)
        pane.after:SetPoint("TOPRIGHT", 0, -6)
        pane.before = turn(L.classQuestMapBefore, -1)
        pane.before:SetPoint("RIGHT", pane.after, "LEFT", -6, 0)
        return pane
    end
end

local function zoneOf(zones, map)
    for _, zone in ipairs(zones) do
        if zone.map == map then
            return zone
        end
    end
end

-- The map of one step, a zone at a time: at first the step to do now, in the
-- zone where it goes on. The numbers are the places, named under the map.
function View:questMap(row)
    local blocks, count = self.blocks, #row.steps
    local index = math.max(1, math.min(count, self.questMapStep or row.reading.current or 1))
    local step, state = row.steps[index], row.reading.states[index]
    local head = blocks:block("questMapSteps", newMapSteps(self))
    head.step = index
    head:SetSize(blocks.width, 42)
    Theme.setText(head.title, count > 1 and L.classQuestMapStep:format(index, count) or L.classQuestMap)
    Theme.setText(head.name, self:questName(step, state.quest))
    head.name:SetWidth(blocks.width - (count > 1 and 204 or 0))
    head.before:SetShown(count > 1)
    head.after:SetShown(count > 1)
    head.before:SetEnabled(index > 1)
    head.after:SetEnabled(index < count)
    blocks.y = blocks.y + 46
    local zones = Map.zones(Quests.places(step))
    if #zones == 0 then
        return
    end
    local place = self:questGoal(state)
    local chosen = zoneOf(zones, self.questZone) or place and zoneOf(zones, place.map)
    if not chosen and state.state == "active" then
        -- The mark of the client can be on a map that the step does not list.
        place = addon.QuestPlaces.work(state.quest)
        chosen = place and zoneOf(zones, place.map)
    end
    chosen = chosen or zones[1]
    if #zones > 1 then
        local pane = blocks:block("questZones", newZones(self))
        for number, zone in ipairs(zones) do
            local chip = pane.chips[number]
            if not chip then
                chip = Theme.filterChip(pane, "", 80, pane.pick, 24)
                pane.chips[number] = chip
            end
            chip.zone = zone.map
            local name = self:questZoneName(zone.map) or L.classQuestZone:format(number)
            Theme.setText(chip.label, name)
            chip:SetWidth(math.ceil(Theme.textWidth(chip.label, 7)) + 22)
            Theme.selectFilterChip(chip, zone == chosen)
            chip:Show()
        end
        for number = #zones + 1, #pane.chips do
            pane.chips[number]:Hide()
        end
        local height = addon.PageParts.flowChips(pane.chips, 0, 0, blocks.width) + 4
        pane:SetSize(blocks.width, height)
        blocks.y = blocks.y + height + 6
    end
    local pane = blocks:block("questMap", function(parent)
        return Map.new(parent).pane
    end)
    self.questMapPane = pane.map
    local height = pane.map:set(self.core.platform, chosen, function(spot)
        return self:questPlaceName(step, spot)
    end, blocks.width)
    blocks.y = blocks.y + height + 6
    blocks:text(L.classQuestMapLegend, true)
end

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
            openMap(self, card.quest)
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
    tile:HookScript("OnEnter", function(control)
        if control.spellName then
            Theme.showTooltip(control, control.spellName)
        end
    end)
    tile:HookScript("OnLeave", Theme.hideTooltip)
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
    local mapped, done = open[state] == true, state == "done"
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
                        display(addon.DungeonCatalogue.name(self.core.platform, step.dungeon))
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

-- The way through a quest, when the player can choose.
function View:questWays(row)
    if #row.paths < 2 then
        return
    end
    self.blocks:title(L.classQuestWays)
    local bar = self.blocks:block("questWays", function(parent)
        return Theme.segmentedBar(parent, 30, function(way)
            self:chooseQuest(self.quest, way)
        end)
    end)
    local items = {}
    for index, path in ipairs(row.paths) do
        items[index] = { index, path.name or L.classQuestWay:format(index) }
    end
    bar:set(items)
    bar:select(row.way)
    self.blocks.y = self.blocks.y + 40
end

function View:layoutQuestPanel()
    local row, blocks = self:currentQuest(), self.blocks
    if not row then
        return
    end
    self.questOpen = self.questOpen or {}
    local chain = row.chain
    Theme.setText(self.title, chain.name)
    Theme.setText(
        self.meta,
        table.concat({
            L.classQuestLevel:format(chain.level),
            L.classQuestGroups[chain.group],
            #row.steps == 1 and L.classQuestLengthOne or L.classQuestLength:format(#row.steps),
        }, " · ")
    )
    self.missing = nil
    blocks:begin(self.bodyWidth)
    self:questNow(row)
    blocks:text(chain.about)
    self:questWays(row)
    local always, choice = {}, {}
    for _, reward in ipairs(Quests.rewards(chain, self:race())) do
        local list = reward.choice and choice or always
        list[#list + 1] = reward
    end
    if #always > 0 then
        blocks:title(L.classQuestRewards)
        self:questTiles(always)
    end
    if #choice > 0 then
        blocks:title(L.classQuestChoice)
        self:questTiles(choice)
    end
    if chain.bring then
        blocks:title(L.classQuestBring)
        self:questTiles(chain.bring)
    end
    self:questMap(row)
    blocks:title(L.classQuestSteps)
    for index = 1, #row.steps do
        self:questStep(row, index)
    end
    if chain.tips then
        blocks:title(L.classQuestTips)
        for _, tip in ipairs(chain.tips) do
            blocks:step(tip, nil, "watch", colors.goldTitle)
        end
    end
    blocks:text(L.classQuestSource, true)
    blocks:finish()
end
