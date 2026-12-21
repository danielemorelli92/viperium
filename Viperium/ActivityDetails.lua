local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Catalogue, Names = addon.DungeonCatalogue, addon.NameCatalog
local colors = Theme.colors
local Details = {}
Details.__index = Details
addon.ActivityDetails = Details

local function section(sections, caption, icon, count)
    local rows = {}
    sections[#sections + 1] = { caption = caption, icon = icon, rows = rows, count = count }
    return rows
end

local function line(rows, title, detail, item, quest, map)
    rows[#rows + 1] = { title = title, detail = detail, item = item, quest = quest, map = map }
end

local function join(...)
    local parts = {}
    for index = 1, select("#", ...) do
        local part = select(index, ...)
        if part and part ~= "" then
            parts[#parts + 1] = part
        end
    end
    return table.concat(parts, " · ")
end

local function zone(platform, id)
    local name = id and Names.zoneName(platform, id)
    return name and Widgets.display(name)
end

local function zoneSections(platform, row, sections)
    local stats = section(sections, L.activityDetailZone, "activities")
    if row.active + row.available > 0 then
        line(stats, L.activityZoneWork:format(row.active, row.available))
    elseif row.potential == 0 then
        line(stats, L.activityZoneUnknown)
    end
    if row.potential > 0 then
        line(
            stats,
            L.activityZonePossible:format(row.potential),
            row.potentialWork > 0 and L.activityZoneObjectives:format(row.potentialWork)
        )
    end
    local places = {}
    for id in pairs(row.remoteStarts) do
        local name = zone(platform, id)
        if name then
            places[#places + 1] = name
        end
    end
    table.sort(places)
    if #places > 0 then
        line(stats, L.activityZoneSources:format(table.concat(places, ", ")))
    end
    if row.readyCount > 0 then
        line(stats, L.activityZoneReady:format(row.readyCount), row.xp and L.activityXP:format(row.xp))
    end
    if #row.examples > 0 then
        local examples = section(sections, L.activityDetailExamples, "quest")
        for _, example in ipairs(row.examples) do
            local start = example.catalogued and example.start ~= row.map and zone(platform, example.start)
            line(
                examples,
                Widgets.display(example.name),
                start and L.activityDetailPickup:format(start),
                nil,
                not example.catalogued and example.id
            )
        end
    end
end

local function professionSections(platform, row, sections)
    local target, place = row.source, zone(platform, row.map)
    if target then
        local steps = section(sections, L.activityDetailNext, "quest")
        local location = join(place, target.x and ("%.1f, %.1f"):format(target.x, target.y))
        line(
            steps,
            L.activityRankNPC:format(Widgets.display(target.npc)),
            join(location, row.locked and L.activityRankLevel:format(row.requiredLevel))
        )
        if target.estimate then
            line(steps, L.activityRankTrainerEstimate)
        end
        if row.nextQuest then
            local follow = section(sections, L.activityDetailFollow, "quest")
            line(follow, Widgets.display(row.nextQuest), L.activityDetailAcceptRank)
        else
            local objectives = not row.ready and L.activityRankObjectives[target.quest]
            if objectives then
                line(steps, objectives)
            end
            if target.item then
                line(steps, nil, L.activityRankBook, target.item)
            end
            if target.materials and not row.ready then
                local supplies = section(sections, L.activityDetailSupplies, "crafting")
                for _, material in ipairs(target.materials) do
                    line(supplies, nil, L.activityDetailQuantity:format(material[2]), material[1])
                end
            end
        end
    elseif row.kind == "gather" then
        local gathering = section(sections, L.activityDetailNext, "activities")
        line(
            gathering,
            place and L.activityGather:format(place)
                or row.profession.id == 356 and L.activityGatherFishing
                or L.activityUnavailable
        )
    elseif row.options and #row.options > 0 then
        for _, option in ipairs(row.options) do
            local recipe = option.recipe
            local supplies = section(sections, L.activityCraftTitle, "crafting")
            line(
                supplies,
                Widgets.display(recipe.name),
                L.activityCraftDifficulty[recipe.difficulty],
                recipe.item
            )
            for _, material in ipairs(option.materials) do
                local availability = not material.missing and L.activityDetailStockUnknown
                    or material.missing == 0 and L.activityDetailInBag
                    or L.activityDetailMissing:format(material.missing)
                line(
                    supplies,
                    nil,
                    join(L.activityDetailQuantity:format(material.need), availability),
                    material.id
                )
            end
        end
        if row.farm and place then
            local farm = section(sections, L.activityDetailFarm, "activities")
            local alternative = zone(platform, row.farm.alternative)
            line(
                farm,
                nil,
                join(L.activityDetailQuantity:format(row.farm.quantity), place, alternative),
                row.farm.item
            )
        end
    else
        line(section(sections, L.activityDetailNext, "crafting"), L.activityCraftRead)
    end
end

local function reward(rows, item, source, service)
    local slot = item.slot and L.equipmentSlots[item.slot]
    local score = item.delta and L.activityDetailGain:format(item.delta)
    if item.comparisonResult then
        local p = addon.ComparisonPresentation
        if p.personalStale(item.comparisonResult, service) then
            score = L.comparisonUpdating
        else
            local labels = p.labels(item.comparisonResult)
            table.insert(labels, 1, (p.gain(item.comparisonResult)))
            score = table.concat(labels, " · ")
        end
    end
    line(
        rows,
        item.name and Widgets.display(item.name),
        join(source, score, slot, item.partial and L.activityEstimate),
        item.id
    )
    rows[#rows].link = item.comparisonResult and item.comparisonResult.item.link
end

local function questSections(platform, row, sections, service)
    local state = row.ready and L.activityTurnIn
        or row.source == "map" and L.activityMapOffer
        or row.source == "chain" and L.activityChainOffer
        or (row.source == "npc" or row.source == "catalogue") and row.npc and L.activityCatalogueOffer:format(
            Widgets.display(row.npc)
        )
        or row.source == "npc" and L.activityNpcOfferUnknown
        or not row.source and L.activityDetailInJournal
    local place = row.area and Widgets.display(row.area) or zone(platform, row.map)
    if state or place or row.dungeon then
        local route = section(sections, L.activityDetailNext, "quest")
        if state or place then
            line(route, state or place, state and place)
        end
        if row.dungeon then
            line(
                route,
                (row.chain and L.activityChainDungeon or L.activityQuestDungeon):format(
                    Widgets.display(row.dungeon.name)
                )
            )
        end
    end
    local items = row.rewards or {}
    if row.reward or row.xp or row.unlock or row.futureUnlock or next(items) then
        local rewards = section(sections, L.activityDetailRewards, "upgrades")
        if row.xp or row.unlock or row.futureUnlock then
            line(
                rewards,
                row.xp and L.activityXP:format(row.xp),
                row.unlock and L.activityUnlock:format(Widgets.display(row.unlock))
                    or row.futureUnlock
                        and L.activityChainUnlock:format(Widgets.display(row.futureUnlock))
            )
        end
        if row.reward then
            reward(
                rewards,
                row.reward,
                row.reward.choice and L.activityDetailChoice or L.activityDetailGuaranteed,
                service
            )
        end
        for _, kind in ipairs({ "reward", "choice" }) do
            for _, id in ipairs(items[kind] or {}) do
                if not row.reward or row.reward.id ~= id then
                    line(
                        rewards,
                        nil,
                        kind == "choice" and L.activityDetailChoice or L.activityDetailGuaranteed,
                        id
                    )
                end
            end
        end
    end
end

local function questLocation(platform, entry)
    return join(entry.npc and Widgets.display(entry.npc), zone(platform, entry.map))
end

local function dungeonSections(platform, row, sections, service)
    if #row.quests > 0 then
        local quests = section(sections, L.activityDetailInJournal, "quest", #row.quests)
        for _, entry in ipairs(row.quests) do
            line(quests, Widgets.display(entry.name), nil, nil, entry.id)
        end
    end
    for _, chain in ipairs({ false, true }) do
        local quests
        for _, entry in ipairs(row.preparation) do
            if entry.chain == chain then
                quests = quests
                    or section(
                        sections,
                        chain and L.activityDetailChains or L.activityDetailPickupTitle,
                        "quest"
                    )
                local steps = {}
                for _, name in ipairs(entry.steps or {}) do
                    steps[#steps + 1] = Widgets.display(name)
                end
                local nextQuest = #steps > 0 and L.activityDetailChainNext:format(table.concat(steps, " / "))
                line(
                    quests,
                    Widgets.display(entry.name),
                    join(questLocation(platform, entry), nextQuest),
                    nil,
                    not entry.source and entry.id,
                    entry.source and entry.map
                )
            end
        end
    end
    if #sections == 0 then
        line(section(sections, L.activityFilters.quests, "quest"), L.activityDetailDungeonQuestEmpty)
    end
    if row.reward then
        local rewards = section(sections, L.activityDetailRewards, "upgrades")
        reward(rewards, row.reward, row.rewardQuest and Widgets.display(row.rewardQuest), service)
    end
    -- Loot that improves the character, grouped by boss or other source.
    local loot, groups, order = row.loot and row.loot.upgrades or {}, {}, {}
    for _, item in ipairs(loot) do
        local sources = Catalogue.sources(row.dungeonKey, item.id)
        local first = sources[1] or false
        if not groups[first] then
            groups[first] = {}
            order[#order + 1] = first
        end
        local others = {}
        for index = 2, #sources do
            others[#others + 1] = Widgets.display(Catalogue.sourceName(sources[index]))
        end
        table.insert(groups[first], { item = item, others = table.concat(others, ", ") })
    end
    local rows
    for _, group in ipairs(order) do
        local caption = group
                and join(
                    Widgets.display(Catalogue.sourceName(group)),
                    group.name and L.activityLootSources[group.kind]
                )
            or L.activityOpenLoot
        rows = section(sections, caption, "dungeon", #groups[group])
        for _, entry in ipairs(groups[group]) do
            reward(rows, entry.item, entry.others, service)
        end
    end
    local status
    if row.lootReading or (row.loot and row.loot.pending) then
        status = L.activityLootLoading
    elseif row.loot and row.loot.noEquipment then
        status = L.activityLootNoEquipment
    elseif row.loot and #loot == 0 then
        status = L.activityLootEmpty
    elseif not row.loot then
        status = Catalogue.drops(row.dungeonKey) and L.activityDetailLootBrowse or L.activityLootUncatalogued
    end
    if status then
        line(rows or section(sections, L.activityOpenLoot, "dungeon"), status)
    end
end

local function makeText(parent, style, color, x, y)
    local text = Theme.text(parent, style, color)
    text:SetPoint("TOPLEFT", x, y)
    text:SetPoint("TOPRIGHT", -10, y)
    text:SetWordWrap(true)
    return text
end

local function makeLine(panel, platform)
    local button = CreateFrame("Button", nil, panel)
    local highlight = Theme.rectangle(button, colors.hover, "HIGHLIGHT")
    highlight:SetAllPoints()
    button:SetHighlightTexture(highlight, "BLEND")
    button.rule = Theme.line(button, "BOTTOM", colors.divider)
    Widgets.itemIcon(button, 26, 8)
    button.itemIcon:ClearAllPoints()
    button.itemIcon:SetPoint("TOPLEFT", 8, -6)
    button.iconEdge = CreateFrame("Frame", nil, button)
    button.iconEdge:SetPoint("TOPLEFT", button.itemIcon, "TOPLEFT", -1, 1)
    button.iconEdge:SetPoint("BOTTOMRIGHT", button.itemIcon, "BOTTOMRIGHT", 1, -1)
    Theme.outline(button.iconEdge, { 0, 0, 0, 1 })
    button.main = makeText(button, "body", colors.text, 8, -6)
    button.sub = makeText(button, "meta", colors.muted, 8, -22)
    button:SetScript("OnClick", function(self)
        if platform:inCombat() then
            return
        end
        if self.quest then
            platform:read(platform.api.QuestMapFrame_OpenToQuestDetails, self.quest)
        elseif self.map then
            local api = platform.api
            platform:read(api.OpenWorldMap or (api.C_Map and api.C_Map.OpenWorldMap), self.map)
        end
    end)
    button:HookScript("OnEnter", function(self)
        local hint = self.quest and L.activityOpenQuest or self.map and L.activityOpenMap
        if hint and GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(hint)
            GameTooltip:Show()
        end
    end)
    return button
end

function Details.new(parent, platform, personalService)
    return setmetatable({
        parent = parent,
        platform = platform,
        panels = {},
        sections = {},
        requested = {},
        personalService = personalService,
    }, Details)
end

function Details:set(row)
    local sections, platform = {}, self.platform
    local service = self.personalService and self.personalService()
    if row.kind == "zone" then
        zoneSections(platform, row, sections)
    elseif row.family == "profession" then
        professionSections(platform, row, sections)
    elseif row.kind == "quest" then
        questSections(platform, row, sections, service)
    else
        dungeonSections(platform, row, sections, service)
    end
    self.sections = sections
end

local headerHeight, columnGap = 30, 12

local function makePanel(parent, content)
    local panel = Theme.plate(parent)
    panel.rows = {}
    local header = CreateFrame("Frame", nil, panel)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(headerHeight)
    Theme.rectangle(header, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    panel.icon = Theme.icon(header, content.icon, 16, colors.gold)
    panel.icon:SetPoint("LEFT", 10, 0)
    panel.title = Theme.text(header, "panel", colors.goldTitle)
    panel.title:SetPoint("LEFT", 32, 0)
    panel.title:SetPoint("RIGHT", -40, 0)
    panel.title:SetWordWrap(false)
    panel.count = Theme.text(header, "meta", colors.text)
    panel.count:SetPoint("RIGHT", -10, 0)
    panel.count:SetJustifyH("RIGHT")
    return panel
end

-- Sections are panels with a header strip; on a wide page they fill two
-- columns, each panel going to the shorter one.
function Details:arrange(width)
    if not width or width < 2 then
        return
    end
    self.parent:SetWidth(width)
    local columns = width >= 560 and #self.sections > 1 and 2 or 1
    local columnWidth = math.floor((width - columnGap * (columns - 1)) / columns)
    local heights, platform = { 0, 0 }, self.platform
    for index, content in ipairs(self.sections) do
        local panel = self.panels[index] or makePanel(self.parent, content)
        self.panels[index] = panel
        Theme.setIcon(panel.icon, content.icon, colors.gold)
        Theme.setText(panel.title, content.caption)
        Theme.setText(panel.count, content.count and tostring(content.count) or "")
        panel:SetWidth(columnWidth)
        panel:Show()
        local y = headerHeight + 2
        for rowIndex, entry in ipairs(content.rows) do
            local control = panel.rows[rowIndex] or makeLine(panel, platform)
            panel.rows[rowIndex] = control
            Widgets.span(control, panel, 1, -y, 1)
            Widgets.setItem(control, entry.item, entry.link)
            control.iconEdge:SetShown(entry.item ~= nil)
            local api = platform.api
            control.quest = entry.quest
                    and type(api.QuestMapFrame_OpenToQuestDetails) == "function"
                    and platform:read(api.C_QuestLog and api.C_QuestLog.IsOnQuest, entry.quest) == true
                    and entry.quest
                or nil
            control.map = entry.map
                    and type(api.OpenWorldMap or (api.C_Map and api.C_Map.OpenWorldMap)) == "function"
                    and entry.map
                or nil
            control:EnableMouse(entry.item ~= nil or control.quest ~= nil or control.map ~= nil)
            local title = entry.title
            if entry.item then
                local name = Names.itemName(platform, entry.item)
                if not name and self.requested[entry.item] == nil then
                    self.requested[entry.item] = true
                    platform:read(api.C_Item and api.C_Item.RequestLoadItemDataByID, entry.item)
                end
                title = name and Widgets.display(name) or title or L.activityLootItemLoading
            end
            local inset = entry.item and 44 or 10
            Theme.setText(control.main, title or entry.detail or "")
            control.main:SetPoint("TOPLEFT", inset, -7)
            local height = math.max(14, control.main:GetStringHeight() or 0) + 12
            local detail = title and entry.detail
            if detail then
                Theme.setText(control.sub, detail)
                control.sub:SetPoint("TOPLEFT", inset, -height + 3)
                height = height + math.max(12, control.sub:GetStringHeight() or 0) + 3
            end
            control.sub:SetShown(detail ~= nil and detail ~= false and detail ~= "")
            height = math.max(height, entry.item and 40 or Theme.sizes.row)
            control:SetHeight(height)
            control.rule:SetShown(rowIndex < #content.rows)
            control:Show()
            y = y + height
        end
        for rowIndex = #content.rows + 1, #panel.rows do
            panel.rows[rowIndex]:Hide()
        end
        local height = y + 4
        panel:SetHeight(height)
        local column = columns == 2 and heights[2] < heights[1] and 2 or 1
        panel:ClearAllPoints()
        panel:SetPoint(
            "TOPLEFT",
            self.parent,
            "TOPLEFT",
            (column - 1) * (columnWidth + columnGap),
            -heights[column]
        )
        heights[column] = heights[column] + height + columnGap
    end
    for index = #self.sections + 1, #self.panels do
        self.panels[index]:Hide()
    end
    self.parent:SetHeight(math.max(1, math.max(heights[1], heights[2])))
end

function Details.artwork(parent, platform, frameWidth, frameHeight)
    frameWidth, frameHeight = frameWidth or 141, frameHeight or 72
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("RIGHT", -10, 0)
    frame:SetSize(frameWidth, frameHeight)
    local tiles = {}
    local illustration = frame:CreateTexture(nil, "ARTWORK")
    illustration:SetAllPoints()
    illustration:SetTexture("Interface\\AddOns\\Viperium\\DrownedCity.tga")
    local fallback = Theme.icon(frame, "activities", 56, colors.gold)
    fallback:SetPoint("CENTER")
    fallback:SetAlpha(0.35)

    function frame.set(_, row)
        for _, texture in ipairs(tiles) do
            texture:Hide()
        end
        local custom = row.dungeonKey == "drownedCity"
        illustration:SetShown(custom)
        fallback:SetShown(not custom)
        Theme.setIcon(
            fallback,
            row.profession and "crafting" or row.kind == "dungeon" and "dungeon" or "quest",
            colors.gold
        )
        local map = row.map or (row.activity and row.activity.mapID)
        local api = platform.api.C_Map
        if custom or not map or not api then
            return
        end
        local layers = platform:read(api.GetMapArtLayers, map)
        local layer = type(layers) == "table" and layers[1]
        if
            type(layer) ~= "table"
            or not addon.isInteger(layer.tileWidth, 1, 8192)
            or not addon.isInteger(layer.tileHeight, 1, 8192)
            or not addon.isInteger(layer.layerWidth, 1, 32768)
            or not addon.isInteger(layer.layerHeight, 1, 32768)
        then
            return
        end
        local columns = math.ceil(layer.layerWidth / layer.tileWidth)
        local rows = math.ceil(layer.layerHeight / layer.tileHeight)
        if columns * rows > 16 then
            return
        end
        local files = platform:read(api.GetMapArtLayerTextures, map, 1)
        if type(files) ~= "table" or #files < columns * rows then
            return
        end
        local scale = math.min(frameWidth / layer.layerWidth, frameHeight / layer.layerHeight)
        local left = (frameWidth - scale * layer.layerWidth) / 2
        local top = (frameHeight - scale * layer.layerHeight) / 2
        for index = 1, columns * rows do
            local texture = tiles[index] or frame:CreateTexture(nil, "ARTWORK")
            tiles[index] = texture
            local x = ((index - 1) % columns) * layer.tileWidth
            local y = math.floor((index - 1) / columns) * layer.tileHeight
            local width = math.min(layer.tileWidth, layer.layerWidth - x)
            local height = math.min(layer.tileHeight, layer.layerHeight - y)
            texture:SetTexture(files[index])
            texture:SetTexCoord(0, width / layer.tileWidth, 0, height / layer.tileHeight)
            texture:ClearAllPoints()
            texture:SetPoint("TOPLEFT", left + x * scale, -top - y * scale)
            texture:SetSize(width * scale, height * scale)
            texture:SetAlpha(0.82)
            texture:Show()
        end
        fallback:Hide()
    end
    return frame
end
