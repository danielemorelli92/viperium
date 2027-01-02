local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, Quests, Map = Theme.colors, addon.ClassGuideQuests, addon.ClassGuideQuestsMap
local View, display = addon.ClassGuideView, Widgets.display

-- The parts around the steps of a class quest: its title with how far it is and
-- what it gives, what to bring and from where, and the map of the open step
-- (ClassGuideQuestsMap.lua draws it).

--- Opens the game's map where the quest leads now; a step without a quest, at
--- the first of its places.
function View:openQuestMap(quest, step)
    local platform = self.core.platform
    if not quest then
        local place = Quests.places(step)[1]
        Map.open(platform, place, self:questPlaceName(step, place))
    elseif not platform:inCombat() then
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

-- An item or an ability as a small picture, with its name beside it when it has
-- one. Items have the tooltip of the game, the others their name and `lines`.
function View.newQuestIcon(parent)
    local tile = CreateFrame("Button", nil, parent)
    Widgets.itemIcon(tile, 27, 1.5)
    tile.back = Theme.pictureEdge(tile, tile.itemIcon, colors.frame, 28)
    tile.itemIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    tile.name = Theme.text(tile, "meta", colors.text)
    tile.name:SetPoint("LEFT", 38, 0)
    tile.name:SetWordWrap(false)
    Theme.hint(tile, function(control)
        return control.said, control.lines
    end)
    tile:SetHeight(30)
    return tile
end

local function newStrip(parent)
    local pane = CreateFrame("Frame", nil, parent)
    pane.captions, pane.icons = {}, {}
    return pane
end

-- The picture of { spell or item, "why", count }; returns its name.
function View:setQuestIcon(tile, row)
    tile.itemLink, tile.itemNote, tile.said, tile.lines = nil, nil, nil, nil
    if row.item then
        tile.itemNote = row[1]
        Widgets.setItem(tile, row.item)
        return self:questItem(row.item)
    end
    local name, texture = row.name or L.classQuestOther, row.icon and self:questIcon(row.icon)
    if row.spell then
        name, texture = Quests.spell(self.core.platform, self.classID, row.spell)
    end
    tile.said, tile.lines = name, { row[1] }
    tile.itemIcon:SetTexture(texture)
    return name
end

-- Groups of pictures in a line, { caption, rows }, on more lines where `width`
-- ends. Returns the width and the height.
function View:questStrip(pane, groups, width)
    local x, y, widest, used = 0, 0, 0, 0
    local function place(region, room, height)
        if x > 0 and x + room > width then
            x, y = 0, y + 36
        end
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", x, -y - (30 - height) / 2)
        region:Show()
        x = x + room
        widest = math.max(widest, x)
    end
    for index, group in ipairs(groups) do
        local caption = pane.captions[index] or Theme.text(pane, "meta", colors.muted)
        pane.captions[index] = caption
        Theme.setText(caption, group[1])
        x = x > 0 and x + 8 or 0
        place(caption, math.ceil(Theme.textWidth(caption, 6)) + 10, 14)
        for _, row in ipairs(group[2]) do
            used = used + 1
            local tile = pane.icons[used] or View.newQuestIcon(pane)
            pane.icons[used] = tile
            self:setQuestIcon(tile, row)
            tile:SetWidth(30)
            place(tile, 36, 30)
        end
    end
    for index = #groups + 1, #pane.captions do
        pane.captions[index]:Hide()
    end
    for index = used + 1, #pane.icons do
        pane.icons[index]:Hide()
    end
    pane:SetSize(math.max(1, widest), y + 30)
    pane:Show()
    return widest, y + 30
end

-- "Livello 10 · Si fa da soli · passo 2 di 4".
local function about(row)
    local chain, current, count = row.chain, row.reading.current, #row.steps
    return table.concat({
        L.classQuestLevel:format(chain.level),
        L.classQuestGroups[chain.group],
        not current and L.classQuestFinished
            or count == 1 and L.classQuestLengthOne
            or L.classQuestStep:format(current, count),
    }, " · ")
end

-- The title over the steps: how far the quest is, and at the right the way
-- through it, when there is more than one, or what it gives. The rewards that
-- do not fit there are the first line under it.
function View:questHead(row)
    local head, width = self.head, self.bodyWidth
    if not self.questBar then
        self.questBar = Theme.progress(head, 4)
        self.questBar:SetPoint("BOTTOMLEFT", 12, 0)
        self.questStripUp = newStrip(head)
        -- Both end where the steps do; the last picture has 6 of room after it.
        self.questStripUp:SetPoint("TOPRIGHT", -30, -13)
        self.questWays = Theme.segmentedBar(head, 28, function(way)
            self:chooseQuest(self.quest, way)
        end)
        self.questWays:SetPoint("TOPRIGHT", -36, -13)
    end
    Theme.setText(self.title, row.chain.name)
    Theme.setText(self.meta, about(row))
    self.questBar:SetWidth(width)
    Theme.setProgress(self.questBar, row.reading.done / #row.steps, width, colors.success)
    local ways, free = self.questWays, width
    ways:SetShown(#row.paths > 1)
    if #row.paths > 1 then
        local items = {}
        for index, path in ipairs(row.paths) do
            items[index] = { index, path.name or L.classQuestWay:format(index) }
        end
        ways:set(items)
        ways:select(row.way)
        free = width - ways:GetWidth()
    end
    local always, choice = {}, {}
    for _, reward in ipairs(Quests.rewards(row.chain, self:race())) do
        local list = reward.choice and choice or always
        list[#list + 1] = reward
    end
    local groups = {}
    groups[1] = #always > 0 and { L.classQuestRewards, always } or nil
    groups[#groups + 1] = #choice > 0 and { L.classQuestChoice, choice } or nil
    local taken = self:questStrip(self.questStripUp, groups, 2000)
    local title = math.max(Theme.textWidth(self.title, 9), Theme.textWidth(self.meta, 6))
    local above = #row.paths < 2 and title + 24 + taken <= width
    self.questStripUp:SetShown(above)
    free = above and width - taken or free
    self.title:SetPoint("RIGHT", head, "LEFT", free, 0)
    self.meta:SetPoint("RIGHT", head, "LEFT", free, 0)
    if not above and #groups > 0 then
        self:questLine(groups)
    end
end

-- A strip of its own in the column.
function View:questLine(groups)
    local blocks = self.blocks
    local _, height = self:questStrip(blocks:block("questStrip", newStrip), groups, blocks.width)
    blocks.y = blocks.y + height + 10
end

local function newThing(parent)
    local tile = View.newQuestIcon(parent)
    tile.itemIcon:ClearAllPoints()
    tile.itemIcon:SetPoint("TOPLEFT", 1.5, -1.5)
    tile.name:ClearAllPoints()
    tile.name:SetPoint("TOPLEFT", 38, -1)
    tile.note = Theme.text(tile, "meta", colors.muted)
    tile.note:SetPoint("TOPLEFT", 38, -17)
    tile.note:SetWordWrap(true)
    return tile
end

--- What to bring, each thing with where it is found, in two columns when there
--- is the room.
function View:questBring(things)
    local blocks = self.blocks
    blocks:title(L.classQuestBring)
    local columns = blocks.width >= 560 and #things > 1 and 2 or 1
    blocks:grid(things, columns, 14, function(row)
        local tile, width = blocks:block("questThing", newThing), blocks.width
        local name = self:setQuestIcon(tile, row)
        if row.count and row.count > 1 then
            name = L.classQuestCount:format(row.count, name)
        end
        Theme.fitText(tile.name, name, "meta", width - 38)
        tile.note:SetWidth(width - 38)
        Theme.setText(tile.note, row[1])
        local height = math.max(30, 17 + addon.GuideBlocks.height(tile.note, 12))
        tile:SetSize(width, height)
        blocks.y = blocks.y + height + 8
    end)
    blocks.y = blocks.y + 2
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
    return display(Quests.shown(place.name))
end

local function zoneOf(zones, map)
    for _, zone in ipairs(zones) do
        if zone.map == map then
            return zone
        end
    end
end

-- The map of the open step under its words, a zone at a time: at first the one
-- where the quest goes on. The numbers are the places, named under the map.
-- Returns where it ends in the card.
function View:questMap(card, step, state, left, y, width)
    local zones = Map.zones(Quests.places(step))
    if #zones == 0 then
        View.hideQuestMap(card)
        return y
    end
    local place = self:questGoal(state)
    local chosen = zoneOf(zones, self.questZone) or place and zoneOf(zones, place.map)
    if not chosen and state.state == "active" then
        -- The mark of the client can be on a map that the step does not list.
        place = addon.QuestPlaces.work(state.quest)
        chosen = place and zoneOf(zones, place.map)
    end
    chosen = chosen or zones[1]
    card.zones = card.zones or newZones(self)(card)
    local pane = card.zones
    pane:SetShown(#zones > 1)
    if #zones > 1 then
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
        local height = addon.PageParts.flowChips(pane.chips, 0, 0, width) + 4
        pane:SetSize(width, height)
        pane:ClearAllPoints()
        pane:SetPoint("TOPLEFT", left, -y)
        y = y + height + 6
    end
    card.map = card.map or Map.new(card)
    self.questMapPane = card.map
    local height = card.map:set(self.core.platform, chosen, function(spot)
        return self:questPlaceName(step, spot)
    end, width)
    card.map.pane:ClearAllPoints()
    card.map.pane:SetPoint("TOPLEFT", left, -y)
    card.map.pane:Show()
    return y + height + 6
end

function View.hideQuestMap(card)
    if card.zones then
        card.zones:Hide()
    end
    if card.map then
        card.map.pane:Hide()
    end
end
