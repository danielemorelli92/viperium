local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, Quests, Map = Theme.colors, addon.ClassGuideQuests, addon.ClassGuideQuestsMap
local Blocks, View, display = addon.GuideBlocks, addon.ClassGuideView, addon.Widgets.display

-- The top of the guide of a class quest: what to do now, with its map button,
-- and the map of one step at a time (ClassGuideQuestsMap.lua draws it).

--- Opens the game's map where the quest leads now.
function View:openQuestMap(quest)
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
            self:openQuestMap(card.quest)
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
    local mapped = state and Quests.open[state.state]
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
