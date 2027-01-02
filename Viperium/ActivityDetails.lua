local _, addon = ...
-- What the advice says of an expedition or of a quest, in panels: whether it is time to
-- look for a group, the quests in the order they are done, the loot worth getting. The
-- second half of the file draws them.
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

local function line(rows, title, detail, item)
    rows[#rows + 1] = { title = title, detail = detail, item = item }
end

local function zone(platform, id)
    local name = id and Names.zoneName(platform, id)
    return name and Widgets.display(name)
end

local function reward(rows, item, source, service)
    local slot = item.slot and L.equipmentSlots[item.slot]
    -- The gain alone; model labels stay in the comparison.
    local p, result = addon.ComparisonPresentation, item.comparisonResult
    local score = result and p.personalStale(result, service) and L.comparisonUpdating
        or p.worth(result or item)
    line(
        rows,
        item.name and Widgets.display(addon.GameNames.item(item.name)),
        addon.joined(source, score, slot, p.buildNote(result)),
        item.id
    )
    rows[#rows].link = result and result.item.link
end

local function questSections(platform, row, sections, service)
    local state = row.ready and L.activityTurnIn
        or row.source == "map" and L.activityMapOffer
        or row.source == "chain" and L.activityChainOffer
        or (row.source == "npc" or row.source == "catalogue") and row.npc and L.activityCatalogueOffer:format(
            Widgets.display(addon.GameNames.npc(row.npc))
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
                row.xp and L.activityXP:format(addon.grouped(row.xp)),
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

--- What a quest gives, as rows { title?, detail, item? }.
function Details.rewards(platform, row, service)
    local sections = {}
    questSections(platform, row, sections, service)
    for _, part in ipairs(sections) do
        if part.caption == L.activityDetailRewards then
            return part.rows
        end
    end
    return {}
end

-- Steps of a chain shown before "Mostra gli altri N passi".
local stepsShown = 3

local function dungeonName(platform, key)
    return key and Widgets.display(Catalogue.name(platform, key))
end

-- What to do now for a quest, and where: take it, do it or hand it in.
local function planText(platform, entry)
    local where = addon.DungeonQuests.where(platform, entry)
    local text
    if entry.stage == "ready" then
        text = where ~= "" and L.planHandIn:format(where) or L.activityTurnIn
    elseif entry.stage == "active" then
        text = where ~= "" and L.planDoing:format(where) or L.activityDetailInJournal
    elseif entry.within then
        text = L.planTakeInside:format(Widgets.display(addon.GameNames.npc(entry.npc)))
    else
        text = where ~= "" and L.planTake:format(where) or L.planTakeUnknown
    end
    return addon.joined(
        entry.needs and L.dungeonQuestFirst:format(entry.needs[1].title),
        text,
        not entry.stage and entry.npc and addon.QuestLead.hidden(entry.id, entry.npc) or nil,
        entry.dungeon and L.planElsewhere:format(dungeonName(platform, entry.dungeon)),
        entry.minimum and L.specialFromLevel:format(entry.minimum),
        entry.xp and L.activityXP:format(addon.grouped(entry.xp))
    )
end

-- Quests of an expedition in the order they are played: the prequests, the
-- quests to take, the ones to do inside, the ones to hand in, and what comes
-- later. `state` colors the row's edge.
local function questPanels(platform, row, sections, expanded)
    local plan = row.plan or addon.DungeonPlan.with(nil, row)
    local function panel(caption, count, state)
        local rows = section(sections, caption, "quest", count)
        sections[#sections].column, sections[#sections].state = 1, state
        return rows
    end
    local function add(rows, state, entry, detail, guided)
        rows[#rows + 1] = {
            title = Widgets.display(entry.name),
            detail = detail,
            state = state,
            quest = entry.stage and entry.id,
            place = guided and entry or nil,
            guided = guided,
            objectives = entry.objectives,
            questID = entry.id,
        }
        return rows[#rows]
    end
    local function chain(rows, job)
        local names, steps = {}, {}
        for _, goal in ipairs(job.goals) do
            names[#names + 1] = Widgets.display(goal.name)
        end
        -- What can be done now comes first.
        for _, now in ipairs({ true, false }) do
            for _, entry in ipairs(job.steps) do
                if (entry.now == true) == now then
                    steps[#steps + 1] = entry
                end
            end
        end
        for _, goal in ipairs(job.goals) do
            steps[#steps + 1] = goal
        end
        rows[#rows + 1] = {
            heading = true,
            title = #names > 0 and table.concat(names, ", ") or L.planChainUnknown,
            detail = job.done > 0 and L.planDone:format(job.done, job.done + #steps) or nil,
            value = #steps == 1 and L.planStepOne or L.planSteps:format(#steps),
            soft = true,
        }
        local key = steps[1].id
        local open = expanded[key] or #steps <= stepsShown + 1
        for index = 1, open and #steps or stepsShown do
            local entry = steps[index]
            local state = entry.now and (entry.stage or "offer") or "waiting"
            local text = planText(platform, entry)
            if index > #job.steps and not entry.outside and not entry.within then
                text = addon.joined(text, L.planThenInside)
            end
            add(rows, state, entry, text, entry.now == true).number = job.done + index
        end
        if #steps > stepsShown + 1 then
            rows[#rows + 1] = {
                title = open and L.planLess or L.planMore:format(#steps - stepsShown),
                toggle = key,
            }
        end
    end
    if #plan.groups > 0 then
        local rows = panel(L.planPrequests, plan.steps, "offer")
        for _, job in ipairs(plan.groups) do
            chain(rows, job)
        end
    end
    if #plan.pickup > 0 then
        local rows = panel(L.planPickup, #plan.pickup, "offer")
        for _, entry in ipairs(plan.pickup) do
            local text = addon.joined(planText(platform, entry), entry.outside and L.planOutside)
            add(rows, entry.needs and "waiting" or "offer", entry, text, not entry.needs)
        end
    end
    if #plan.inside + #plan.found > 0 then
        local rows = panel(L.planInside, #plan.inside + #plan.found, "active")
        for _, entry in ipairs(plan.inside) do
            local text = entry.outside and planText(platform, entry)
            add(rows, "active", entry, text or not entry.objectives and L.activityDetailInJournal or nil)
        end
        for _, entry in ipairs(plan.found) do
            add(rows, "offer", entry, planText(platform, entry))
        end
    end
    if #plan.deliver > 0 then
        local rows = panel(L.activityQuestsReady, #plan.deliver, "ready")
        for _, entry in ipairs(plan.deliver) do
            add(rows, "ready", entry, planText(platform, entry), true)
        end
    end
    if #plan.later > 0 then
        local rows = panel(L.planLater, #plan.later, "waiting")
        for _, entry in ipairs(plan.later) do
            local after = entry.after and L.planAfter:format(Widgets.display(entry.after))
            local before = entry.before
                and (entry.before == 1 and L.planPrequestOne or L.planPrequestCount:format(entry.before))
            add(rows, "waiting", entry, after or addon.joined(planText(platform, entry), before))
        end
    end
    if #sections == 0 then
        line(panel(L.experienceQuests), L.activityDetailDungeonQuestEmpty)
    end
    return plan
end

-- The answer to "can I look for a group?": what is missing, in one line.
local function readiness(plan)
    local missing = {}
    if plan.steps > 0 then
        missing[#missing + 1] = plan.steps == 1 and L.planPrequestOne
            or L.planPrequestCount:format(plan.steps)
    end
    local take = #plan.pickup + plan.unlocks
    if take > 0 then
        missing[#missing + 1] = take == 1 and L.planPickupOne or L.planPickupCount:format(take)
    end
    if #missing == 0 and #plan.inside + #plan.found == 0 then
        return nil
    end
    return {
        ready = #missing == 0,
        title = #missing == 0 and L.planReady or L.planBefore,
        detail = #missing == 0 and (#plan.inside > 0 and L.planReadyHint or L.planReadyInside)
            or L.planMissing:format(table.concat(missing, L.planAnd)),
        count = plan.total > 0 and L.planProgress:format(plan.taken, plan.total) or "",
        part = plan.total > 0 and plan.taken / plan.total or 1,
    }
end

-- Items shown before "Mostra gli altri N".
local lootShown = 8
local qualityColors = { [2] = Theme.hex("#4FD84A"), [3] = Theme.hex("#6FA8F5"), [4] = Theme.hex("#C07BF0") }

local function lootValue(item, service)
    local p, result = addon.ComparisonPresentation, item.comparisonResult
    if
        result
        and result.manualSelection == nil
        and item.kind ~= "role"
        and p.personalStale(result, service)
    then
        return L.comparisonUpdating
    end
    return p.brief(item)
end

local function lootPanel(row, sections, service, expanded)
    local loot = row.loot
    -- Snapshots without the full list carry the best item of each slot.
    local items = loot and (loot.useful or loot.upgrades) or {}
    local caption = loot and loot.build and L.activityLootFor:format(Widgets.display(loot.build))
        or L.activityLootForYou
    local rows = section(sections, caption, "dungeon", #items > 0 and #items or nil)
    sections[#sections].column = 2
    local open = expanded.loot or #items <= lootShown + 1
    for index = 1, open and #items or lootShown do
        local item = items[index]
        local sources = {}
        for _, source in ipairs(Catalogue.sources(row.dungeonKey, item.id)) do
            sources[#sources + 1] = Widgets.display(Catalogue.sourceName(source))
        end
        local result = item.comparisonResult
        rows[#rows + 1] = {
            title = item.name and Widgets.display(addon.GameNames.item(item.name)),
            detail = addon.joined(table.concat(sources, ", "), item.slot and L.equipmentSlots[item.slot]),
            item = item.id,
            link = result and result.item and result.item.link,
            value = lootValue(item, service),
            note = addon.DungeonLoot.note(item, loot.dual),
            source = Catalogue.sources(row.dungeonKey, item.id)[1],
            soft = addon.DungeonLoot.soft(item),
        }
    end
    if #items > lootShown + 1 then
        rows[#rows + 1] = {
            title = open and L.activityLootLess or L.activityLootMore:format(#items - lootShown),
            toggle = "loot",
        }
    end
    local status
    if row.lootReading or (loot and loot.pending) then
        status = L.activityLootLoading
    elseif loot and loot.noEquipment then
        status = L.activityLootNoEquipment
    elseif loot and #items == 0 then
        status = L.activityLootEmpty
    elseif not loot then
        status = Catalogue.drops(row.dungeonKey) and L.activityDetailLootBrowse or nil
    end
    if status then
        line(rows, status)
    end
end

-- What the bosses have for the player, and the reward of a quest.
local function lootRows(row, sections, service, expanded)
    lootPanel(row, sections, service, expanded)
    if row.reward then
        local rewards = section(sections, L.activityDetailQuestReward, "upgrades")
        sections[#sections].column = 2
        reward(rewards, row.reward, row.rewardQuest and Widgets.display(row.rewardQuest), service)
    end
end

local function dungeonSections(platform, row, sections, service, expanded)
    local plan = questPanels(platform, row, sections, expanded)
    lootRows(row, sections, service, expanded)
    return readiness(plan)
end

local function makeText(parent, style, color, x, y)
    local text = Theme.text(parent, style, color)
    text:SetPoint("TOPLEFT", x, y)
    text:SetPoint("TOPRIGHT", -10, y)
    text:SetWordWrap(true)
    return text
end

-- Leads to where the quest is taken, done or handed in.
local function openPlace(platform, entry)
    local npc = entry.start and entry.start.npc
    addon.Navigation.openQuestPlace(
        platform,
        entry.id,
        entry.start,
        nil,
        npc and Widgets.display(addon.GameNames.npc(npc))
    )
end

local function makeLine(details, panel)
    local platform = details.platform
    local button = CreateFrame("Button", nil, panel)
    button.tint = Theme.rectangle(button, colors.selectedFill or colors.panelHeader, "BACKGROUND")
    button.tint:SetAllPoints()
    button.tint:SetAlpha(0.45)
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
    Theme.roundLine(button.iconEdge, { 0, 0, 0, 1 }, 20)
    button.main = makeText(button, "body", colors.text, 8, -6)
    button.sub = makeText(button, "meta", colors.muted, 8, -22)
    -- Left edge, right-aligned value and its note: quests and loot.
    button.edge = Theme.rectangle(button, colors.success, "ARTWORK")
    button.edge:SetPoint("TOPLEFT", 0, 0)
    button.edge:SetPoint("BOTTOMLEFT", 0, 0)
    button.edge:SetWidth(3)
    button.value = Theme.text(button, "body", colors.successText)
    button.value:SetPoint("TOPRIGHT", -10, -7)
    button.value:SetJustifyH("RIGHT")
    button.note = Theme.text(button, "meta", colors.muted)
    button.note:SetPoint("TOPRIGHT", -10, -24)
    button.note:SetJustifyH("RIGHT")
    button.number = Theme.text(button, "panel", colors.gold)
    button.number:SetPoint("TOPLEFT", 8, -7)
    button.number:SetWidth(24)
    button.number:SetJustifyH("CENTER")
    button.guide = Theme.actionButton(button, "secondary", L.planMap, 64, function()
        if button.place and not platform:inCombat() then
            openPlace(platform, button.place)
        end
    end, 24)
    button.guide:SetPoint("TOPRIGHT", -8, -7)
    button.objectives = {}
    Widgets.setItemClick(button, function(self)
        if self.toggle then
            details:expand(self.toggle)
        elseif self.source then
            details.openSource(self.source, self.itemID)
        elseif self.page then
            details.openQuest(self.page)
        elseif platform:inCombat() then
            return
        elseif self.quest then
            addon.Navigation.openQuest(platform, self.quest)
        elseif self.place then
            openPlace(platform, self.place)
        end
    end)
    button:HookScript("OnEnter", function(self)
        if self.source and GameTooltip and self.itemLink then
            GameTooltip:AddLine(L.dungeonLootSourceHint, unpack(colors.goldTitle))
            GameTooltip:Show()
            return
        end
        local hint = self.page and L.dungeonQuestHint
            or self.quest and L.activityOpenQuest
            or self.place and L.activityOpenMap
        if hint and GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(hint)
            GameTooltip:Show()
        end
    end)
    return button
end

-- One line per objective, as the game words it (in Italian with QuestIT),
-- with a bar when it counts.
local function placeObjectives(control, questID, objectives, y, width, inset)
    for index, objective in ipairs(objectives or {}) do
        local row = control.objectives[index]
        if not row then
            row = CreateFrame("Frame", nil, control)
            row.text = Theme.text(row, "meta", colors.secondary)
            row.text:SetPoint("TOPLEFT", 0, 0)
            row.text:SetPoint("TOPRIGHT", 0, 0)
            row.text:SetWordWrap(true)
            row.bar = Theme.progress(row, 5, colors.gold)
            control.objectives[index] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", inset, -y)
        row:SetPoint("TOPRIGHT", -10, -y)
        row.text:SetTextColor(unpack(objective.done and colors.successText or colors.secondary))
        Theme.setText(
            row.text,
            (objective.done and "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t " or "")
                .. Widgets.display(addon.GameNames.objective(questID, objective.text))
        )
        local height = math.max(12, row.text:GetStringHeight() or 0)
        local bar = not objective.done and objective.need and objective.need > 1
        row.bar:SetShown(bar == true)
        if bar then
            row.bar:ClearAllPoints()
            row.bar:SetPoint("TOPLEFT", 0, -height - 3)
            row.bar:SetPoint("TOPRIGHT", 0, -height - 3)
            Theme.setProgress(row.bar, objective.have / objective.need, width - inset - 10)
            height = height + 9
        end
        row:SetHeight(height)
        row:Show()
        y = y + height + 4
    end
    for index = #(objectives or {}) + 1, #control.objectives do
        control.objectives[index]:Hide()
    end
    return y
end

local stateColors =
    { ready = colors.success, active = colors.gold, offer = colors.info, waiting = colors.divider }

function Details.new(parent, platform, personalService)
    return setmetatable({
        parent = parent,
        platform = platform,
        panels = {},
        sections = {},
        requested = {},
        expanded = {},
        personalService = personalService,
    }, Details)
end

function Details:set(row)
    local sections, platform = {}, self.platform
    local service = self.personalService and self.personalService()
    self.readiness = nil
    if row.kind == "quest" then
        questSections(platform, row, sections, service)
    else
        self.readiness = dungeonSections(platform, row, sections, service, self.expanded)
    end
    self.row, self.sections = row, sections
end

--- The loot of an expedition alone, over the whole width: every piece for the
--- player. With `openSource` a click opens the boss that has it.
function Details:setLoot(row)
    local service = self.personalService and self.personalService()
    self.row, self.sections, self.readiness, self.single = row, {}, nil, true
    self.expanded.loot = true
    lootRows(row, self.sections, service, self.expanded)
    -- Everything is in sight: nothing to fold.
    local rows = self.sections[1].rows
    if rows[#rows].toggle then
        rows[#rows] = nil
    end
end

--- Only the answer to "can I look for a group?", of this plan.
function Details:setReadiness(plan)
    self.row, self.sections, self.readiness = nil, {}, readiness(plan)
end

-- Shows or folds the later steps of a chain.
function Details:expand(key)
    self.expanded[key] = not self.expanded[key] or nil
    self:set(self.row)
    self:arrange(self.width)
    if self.changed then
        self.changed()
    end
end

local headerHeight, columnGap = 30, 12

local function makePanel(parent, content)
    local panel = CreateFrame("Frame", nil, parent)
    panel.rows = {}
    local header = CreateFrame("Frame", nil, panel)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(headerHeight)
    Theme.line(header, "BOTTOM", colors.divider)
    panel.icon = Theme.icon(header, content.icon, 16, colors.gold)
    panel.icon:SetPoint("LEFT")
    panel.title = Theme.text(header, "panel", colors.goldTitle)
    panel.title:SetPoint("LEFT", 24, 0)
    panel.title:SetPoint("RIGHT", -40, 0)
    panel.title:SetWordWrap(false)
    panel.count = Theme.text(header, "meta", colors.text)
    panel.count:SetPoint("RIGHT", -10, 0)
    panel.count:SetJustifyH("RIGHT")
    return panel
end

-- The strip over the panels: whether it is time to look for a group.
function Details:placeReadiness(width)
    local state, strip = self.readiness, self.strip
    if not state then
        if strip then
            strip:Hide()
        end
        return 0
    end
    if not strip then
        strip = Theme.plate(self.parent)
        strip:SetPoint("TOPLEFT", 0, 0)
        strip.edge = Theme.rectangle(strip, colors.gold, "ARTWORK")
        Theme.sideMark(strip.edge, strip)
        strip.edge:SetWidth(4)
        strip.title = Theme.text(strip, "panel", colors.goldTitle)
        strip.title:SetPoint("TOPLEFT", 16, -10)
        strip.count = Theme.text(strip, "body", colors.text)
        strip.count:SetPoint("TOPRIGHT", -14, -11)
        strip.count:SetJustifyH("RIGHT")
        strip.detail = makeText(strip, "body", colors.secondary, 16, -30)
        strip.bar = Theme.progress(strip, 6, colors.gold)
        self.strip = strip
    end
    local color = state.ready and colors.success or colors.gold
    strip:SetWidth(width)
    strip.edge:SetColorTexture(unpack(color))
    strip.title:SetTextColor(unpack(state.ready and colors.successText or colors.goldTitle))
    Theme.setText(strip.title, state.title)
    Theme.setText(strip.count, state.count)
    Theme.setText(strip.detail, state.detail)
    local height = 34 + math.max(14, strip.detail:GetStringHeight() or 0)
    strip.bar:ClearAllPoints()
    strip.bar:SetPoint("TOPLEFT", 16, -height)
    strip.bar:SetPoint("TOPRIGHT", -14, -height)
    Theme.setProgress(strip.bar, state.part, width - 30)
    height = height + 16
    strip:SetHeight(height)
    strip:Show()
    return height + columnGap
end

-- What a click on a row opens: the quest, where it is, its page, or the rows that
-- are folded.
function Details:bind(control, entry)
    local platform, api = self.platform, self.platform.api
    control.quest = entry.quest
            and type(api.QuestMapFrame_OpenToQuestDetails) == "function"
            and platform:read(api.C_QuestLog and api.C_QuestLog.IsOnQuest, entry.quest) == true
            and entry.quest
        or nil
    control.place = entry.place and addon.WorldMap.available(platform) and entry.place or nil
    control.toggle = entry.toggle
    control.source, control.itemID = self.openSource and entry.source or nil, entry.item
    control.page = self.openQuest and self.row.dungeonKey and entry.questID or nil
    control:EnableMouse(
        entry.item ~= nil
            or control.quest ~= nil
            or control.place ~= nil
            or control.toggle ~= nil
            or control.page ~= nil
    )
end

-- The name of an item, asked of the client once when it is not there yet.
function Details:itemTitle(entry)
    local platform, api = self.platform, self.platform.api
    local name = Names.itemName(platform, entry.item)
    if not name and self.requested[entry.item] == nil then
        self.requested[entry.item] = true
        platform:read(api.C_Item and api.C_Item.RequestLoadItemDataByID, entry.item)
    end
    return name and Widgets.display(name) or entry.title or L.activityLootItemLoading
end

-- A text on the right of a row, and the space it takes from those on its left.
local function side(text, shown)
    text:SetShown(shown ~= nil and shown ~= false)
    Theme.setText(text, shown or "")
    return shown and math.ceil(Theme.textWidth(text, 6)) + 10 or 0
end

-- The colours of a row, by the quality of its item and the state of its quest.
function Details:paint(control, entry)
    local api, waiting = self.platform.api, entry.state == "waiting"
    control.tint:SetShown(entry.heading == true)
    control.edge:SetShown(entry.state ~= nil)
    if entry.state then
        control.edge:SetColorTexture(unpack(stateColors[entry.state]))
    end
    control.value:SetTextColor(unpack(entry.soft and colors.goldTitle or colors.successText))
    local quality = entry.item
        and self.platform:read(api.C_Item and api.C_Item.GetItemQualityByID, entry.link or entry.item)
    local plain = (entry.heading or entry.toggle) and colors.goldTitle
        or waiting and colors.muted
        or colors.text
    control.main:SetTextColor(unpack(qualityColors[quality] or plain))
    control.number:SetTextColor(unpack(waiting and colors.muted or colors.gold))
end

-- Writes a row, `width` wide: the title, what is on its right, the detail and the
-- objectives. Returns its height.
function Details:fill(control, entry, width)
    Widgets.setItem(control, entry.item, entry.link)
    control.iconEdge:SetShown(entry.item ~= nil)
    self:bind(control, entry)
    self:paint(control, entry)
    control.guide:SetShown(control.place ~= nil)
    control.number:SetShown(entry.number ~= nil)
    Theme.setText(control.number, entry.number and tostring(entry.number) or "")
    local title = entry.title
    if entry.item then
        title = self:itemTitle(entry)
    end
    local inset = entry.item and 44 or entry.number and 38 or entry.state and 12 or 10
    local valueWidth, noteWidth = side(control.value, entry.value), side(control.note, entry.note)
    if control.place then
        valueWidth, noteWidth = 72, 72
    end
    Theme.setText(control.main, title or entry.detail or "")
    control.main:ClearAllPoints()
    control.main:SetPoint("TOPLEFT", inset, -7)
    control.main:SetPoint("TOPRIGHT", -10 - valueWidth, -7)
    control.sub:ClearAllPoints()
    control.sub:SetPoint("TOPRIGHT", -10 - noteWidth, 0)
    local height = math.max(14, control.main:GetStringHeight() or 0) + 12
    local detail = title and entry.detail
    if detail then
        Theme.setText(control.sub, detail)
        control.sub:SetPoint("TOPLEFT", inset, -height + 3)
        height = height + math.max(12, control.sub:GetStringHeight() or 0) + 3
    end
    control.sub:SetShown(detail ~= nil and detail ~= false and detail ~= "")
    if entry.objectives then
        height = placeObjectives(control, entry.questID, entry.objectives, height - 2, width, inset) + 4
    else
        placeObjectives(control, nil, nil, 0, 0, 0)
    end
    return math.max(height, entry.item and 40 or Theme.sizes.row)
end

-- Draws a section in its panel; returns the height of the panel.
function Details:fillPanel(panel, content, width)
    Theme.setIcon(panel.icon, content.icon, colors.gold)
    Theme.setText(panel.title, content.caption)
    Theme.setText(panel.count, content.count and tostring(content.count) or "")
    local tint = content.state ~= "waiting" and stateColors[content.state]
    panel.count:SetTextColor(unpack(tint or colors.text))
    panel:SetWidth(width)
    panel:Show()
    local y = headerHeight + 2
    for index, entry in ipairs(content.rows) do
        local control = panel.rows[index] or makeLine(self, panel)
        panel.rows[index] = control
        Widgets.span(control, panel, 1, -y, 1)
        local height = self:fill(control, entry, width)
        control:SetHeight(height)
        control.rule:SetShown(index < #content.rows)
        control:Show()
        y = y + height
    end
    for index = #content.rows + 1, #panel.rows do
        panel.rows[index]:Hide()
    end
    panel:SetHeight(y + 4)
    return y + 4
end

-- Sections are panels with a header strip; on a wide page they fill two
-- columns, each panel going to the shorter one.
function Details:arrange(width)
    if not width or width < 2 then
        return
    end
    self.width = width
    self.parent:SetWidth(width)
    local columns = width >= 560 and not self.single and #self.sections > 1 and 2 or 1
    local columnWidth = math.floor((width - columnGap * (columns - 1)) / columns)
    local top = self:placeReadiness(width)
    self.top = top
    local heights = { top, top }
    for index, content in ipairs(self.sections) do
        local panel = self.panels[index] or makePanel(self.parent, content)
        self.panels[index] = panel
        local height = self:fillPanel(panel, content, columnWidth)
        local column = columns == 2 and (content.column or heights[2] < heights[1] and 2) or 1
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
    local frame = addon.Art.banner(parent, platform)
    frame:SetPoint("RIGHT", -10, 0)
    frame:SetSize(frameWidth or 141, frameHeight or 72)
    local set = frame.set
    function frame.set(_, row)
        local key = row.dungeonKey
        set(frame, {
            dungeonKey = key,
            map = row.map or (row.activity and row.activity.mapID),
            zone = addon.Art.instanceZone(key),
            icon = row.kind == "dungeon" and "dungeon" or "quest",
        })
    end
    return frame
end
