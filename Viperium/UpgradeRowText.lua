local _, addon = ...
-- Equipaggiamento: what a row of the lists says, which item it is and whether
-- its comparison is still the current one.
local L, Widgets = addon.L, addon.Widgets
local P = addon.ComparisonPresentation
local View = addon.UpgradeView
local ui = View.ui
local personalMember = ui.personalMember

local function sourceKindCaption(kind)
    return L.upgradePilotSourceKinds[kind == "artisan" and "craft" or kind]
end

local function personalRowCurrent(view, entry)
    local result = entry and (entry.comparisonResult or entry.comparison)
    return not result
        or (result.personalRevision == nil and not view.manualSelection)
        or view.core.upgrades:currentPersonalResult(result, view.manualSelection)
end

-- The selection is the item and its slot, not the row: a list made again
-- has new rows for the same items.
local function sameItem(a, b)
    if type(a) ~= "table" or type(b) ~= "table" or type(a.item) ~= "table" or type(b.item) ~= "table" then
        return false
    end
    if a.slot ~= b.slot or a.item.id ~= b.item.id then
        return false
    end
    if a.item.identity and b.item.identity then
        return a.item.identity == b.item.identity
    end
    return a.item.link == b.item.link
end

-- A row of a page by what it shows, to find it again in a list made again.
local function entryIdentity(entry)
    if not entry then
        return nil
    end
    if entry.section then
        return "#" .. tostring(entry.section)
    end
    local result = entry.comparisonResult or entry.comparison
    local item = result and result.item or entry.cached
    if type(item) ~= "table" then
        return nil
    end
    return tostring(item.identity or item.link or item.id)
        .. "@"
        .. tostring(result and result.slot or entry.cached and entry.cached.slot)
end

local function sourceCaption(source)
    return source.kind == "quest" and L.upgradeViewQuest or L.upgradeViewDungeon
end

local function actionCaption(entry)
    return entry.gearListing and L.recipeContact
        or entry.source and sourceCaption(entry.source)
        or entry.offer and L.craftPersonalWith
end

local function sourceChoice(route)
    local action = route.action
    if not action then
        return
    end
    if action.gearListing and action.member then
        return { name = L.upgradeContactSource:format(action.member), action = action }
    elseif action.offer and action.offer.member then
        return {
            name = L.upgradeArtisanSource:format(action.offer.member, action.offer.recipe),
            action = action,
        }
    elseif route.kind == "dungeon" and action.source and action.source.name then
        return { name = action.source.name, action = action }
    elseif route.kind == "quest" and action.source and action.source.name then
        if action.journalAlternative and action.comparisonResult then
            return { name = action.source.name, action = action }
        end
        -- Only the catalogue quests with a verified choice and a turn-in veto
        -- can take the guarded shortcut from the grouped equipment row.
        for _, evidence in ipairs(route.evidence) do
            if evidence.data and evidence.data.questID == action.source.id then
                return { name = action.source.name, action = action, questID = action.source.id }
            end
        end
    end
end

-- The gain percentage of the same item for each role the class can fill
-- (World of Tools' Gear+ shows one per spec), from the role contexts the
-- scan prepared: opening the detail never starts a service comparison.
function View:rolePercents(result)
    local rows = self.inventory and self.inventory.rows
    local contexts = rows and rows.roles
    local member = personalMember(self.core)
    if not contexts or not member or self.manualSelection or type(result.item) ~= "table" then
        return nil
    end
    -- The detail is opened again at every refresh of the page: the
    -- percentages of a result are kept while the scan's role contexts stand.
    self.rolePercentCache = self.rolePercentCache or setmetatable({}, { __mode = "k" })
    local cached = self.rolePercentCache[result]
    if cached and cached.contexts == contexts and cached.equipment == rows.equipment then
        return cached.percents
    end
    local labels = member.classID == 11 and L.upgradeRoleDruid or L.upgradeRoleShort
    local percents = {}
    self.rolePercentCache[result] = { contexts = contexts, equipment = rows.equipment, percents = percents }
    for _, role in ipairs(contexts) do
        local equipment = role.equipment or rows.equipment
        local ok, other =
            pcall(addon.Upgrade.compare, result.item, equipment, role.context, nil, nil, nil, true)
        if ok and other and other.slot == result.slot and type(other.gainPercent) == "number" then
            percents[#percents + 1] = {
                label = labels[role.mode],
                percent = other.gainPercent,
                mode = role.mode,
                classID = member.classID,
            }
        end
    end
    return percents
end

-- The gain column: the score delta to one decimal, or the bag capacity.
local function compactGain(result)
    local percent = P.percent(result)
    if percent then
        return percent
    end
    if P.metric(result) == "score" then
        return (P.number(result.contractVersion and result.deltaRaw or result.delta, 1, true))
    end
    return (P.gain(result))
end

local function gainValue(result)
    local raw = result and (result.contractVersion and result.deltaRaw or result.delta)
    return type(raw) == "number" and raw == raw and raw or -math.huge
end

local function slotCaption(result)
    return P.metric(result) == "capacity" and L.upgradeBagSlot
        or L.equipmentSlots[result.slot]
        or L.upgradeUnknownSlot
end

local function itemName(result)
    return result.item.name and Widgets.display(addon.GameNames.item(result.item.name)) or L.pickerUnknownItem
end

-- The model and profile labels stay in the comparison and in Diagnostica.
local function buildLabel(labels, result)
    -- With two builds, the builds the item improves ("Gatto e Cura").
    local note = P.buildNote and P.buildNote(result)
    if note then
        labels[#labels + 1] = note
    end
    return labels
end

-- Where the piece comes from, in a few words: the boss, or what ItemSources
-- says of the first source outside the dungeons.
local function sourceBrief(core, entry)
    local result = entry.comparisonResult or entry.comparison
    local id = result and result.item and result.item.id
    for _, route in ipairs(id and entry.pilotSources or {}) do
        local data = type(route.data) == "table" and route.data or {}
        local text = data.dungeon and data.name and Widgets.display(addon.GameNames.source(data))
            or addon.ItemSources.brief(core, id, data)
        if text and text ~= "" then
            return text
        end
    end
end

local function personalText(entry, service, selection)
    local cached = entry.cached
    if cached then
        return cached.name, cached.detail, cached.replaces, cached.slot, cached.gain
    end
    local result = entry.comparisonResult or entry.comparison
    if entry.pilotSources then
        local labels, shownKinds, sourceDetails = {}, {}, {}
        for _, route in ipairs(entry.pilotSources) do
            shownKinds[route.kind] = true
            local kind = L.upgradePilotSourceKinds[route.kind]
            if route.kind == "dungeon" then
                local instance = addon.DungeonData.instances[route.data.dungeon]
                kind = instance and instance.names[1] or kind
            elseif route.kind == "bank" then
                local at = route.data.observedAt
                kind = at and L.upgradeBankCopy:format(addon.CalendarDate.formatRome(at))
                    or L.upgradeBankUncertain
            end
            if kind then
                labels[#labels + 1] = Widgets.display(kind)
            end
            if route.kind ~= "bags" and route.kind ~= "bank" then
                local origin = addon.GameNames.source(route.data)
                sourceDetails[#sourceDetails + 1] = {
                    Widgets.display(origin or kind or ""),
                    L.rewardSourceState[route.state]
                        .. (L.rewardEffort[route.effort] and " · " .. L.rewardEffort[route.effort] or ""),
                }
                for _, text in ipairs(addon.RewardEquipmentView.sourceLines(route)) do
                    sourceDetails[#sourceDetails + 1] = text
                end
            end
        end
        for _, choice in ipairs(entry.sourceChoices or {}) do
            local kind = choice.route.kind
            if not shownKinds[kind] then
                labels[#labels + 1] = sourceKindCaption(kind)
                shownKinds[kind] = true
            end
        end
        if
            selection and not service:currentPersonalResult(result, selection)
            or not selection and P.personalStale(result, service)
        then
            return L.comparisonUpdating .. " · " .. itemName(result),
                table.concat(labels, " · "),
                "",
                slotCaption(result),
                ""
        end
        buildLabel(labels, result)
        return Widgets.display(addon.GameNames.item(result.item.name)),
            table.concat(labels, " · "),
            P.replaced(result),
            slotCaption(result),
            compactGain(result),
            #sourceDetails > 0 and sourceDetails or nil
    end
    local source
    if entry.source then
        source = Widgets.display(entry.source.name)
    elseif entry.offer then
        source = Widgets.display(entry.offer.member)
    elseif entry.member then
        source = L.gearOfferedBy:format(Widgets.display(entry.member))
    elseif entry.kind == "bank" then
        source = entry.observedAt
                and L.upgradeBankCopy:format(addon.CalendarDate.formatRome(entry.observedAt))
            or L.upgradeBankUncertain
    else
        source = L.upgradeBagCopy
    end
    if
        (entry.comparisonResult or entry.offer or entry.gearListing or result.personalRevision ~= nil)
        and (
            selection and not service:currentPersonalResult(result, selection)
            or not selection and P.personalStale(result, service)
        )
    then
        return L.comparisonUpdating .. " · " .. itemName(result), source, "", slotCaption(result), ""
    end
    return itemName(result),
        table.concat(buildLabel({ source }, result), " · "),
        P.replaced(result),
        slotCaption(result),
        compactGain(result)
end

-- A row of the other lists as table cells: title, meta, replaced, slot, gain.
function View:entryText(entry)
    local result = entry.comparison
    if self.screen == "gear" or self.screen == "offers" then
        local gear = self.screen == "gear"
        local name = gear
                and (entry.item and Widgets.display(addon.GameNames.item(entry.item.name)) or L.pickerUnknownItem)
            or Widgets.display(addon.GameNames.item(result.item.name))
        if gear and entry.own then
            return L.gearOwnRow:format(name), "", "", "", ""
        end
        if P.personalStale(result, self.core.upgrades) then
            return L.comparisonUpdating .. " · " .. name,
                Widgets.display(entry.member),
                "",
                slotCaption(result),
                ""
        end
        return name,
            table.concat(buildLabel({ Widgets.display(entry.member) }, result), " · "),
            P.replaced(result),
            slotCaption(result),
            compactGain(result)
    elseif self.screen == "recipients" then
        local parts = {}
        if entry.rankLevel ~= nil then
            parts[#parts + 1] = L.upgradeRecipientLevel:format(entry.rankLevel)
            if entry.rankMethod == "relative" then
                parts[#parts + 1] = L.upgradeRecipientRelative
                parts[#parts + 1] =
                    L.upgradeRecipientPercent:format(P.number(entry.rankRelative * 100, 2, true))
            end
        end
        return Widgets.display(entry.member), table.concat(parts, " · "), "", "", ""
    end
    local item = self.source:resolve(entry.link, false)
    return Widgets.display(item and addon.GameNames.item(item.name) or L.pickerUnknownItem), "", "", "", ""
end

local function samePilotComparison(existing, comparison)
    local identity = comparison.item and comparison.item.identity
    return identity
        and existing
        and existing.item
        and existing.item.identity == identity
        and existing.slot == comparison.slot
        and P.metric(existing) == P.metric(comparison)
end

local function personalSourceKey(result)
    return ("%s/%s/%s"):format(result.item.identity, result.slot, result.comparisonMetric)
end

local function sameDisplayedComparison(existing, result)
    return samePilotComparison(existing, result)
        and P.gain(existing) == P.gain(result)
        and P.replaced(existing) == P.replaced(result)
        and table.concat(P.labels(existing), "\n") == table.concat(P.labels(result), "\n")
end

local function verificationDuplicate(pilot, entry)
    local result = entry.comparisonResult or entry.comparison
    if
        not result
        or result.contractVersion ~= 1
        or result.comparisonMetric ~= "score"
        or result.simulation
        or not result.item
        or not (result.partial or result.deltaPartial or result.dataConfidence ~= "observed")
    then
        return false
    end
    local group = pilot[result.slot]
    return group and group.verificationIndex and group.verificationIndex[result.item.identity] ~= nil
end

local function updatingPersonalTitle(entry)
    local result = entry.comparisonResult or entry.comparison
    return L.comparisonUpdating
        .. " · "
        .. (
            result.item.name and Widgets.display(addon.GameNames.item(result.item.name))
            or L.pickerUnknownItem
        )
end

local function rowActionCaption(entry, personal)
    return entry.listing and (entry.own and L.recipeCancel or L.recipeContact)
        or personal and (entry.sourceChoices and (#entry.sourceChoices > 1 and L.upgradeChooseSource or actionCaption(
            entry.sourceChoices[1].action
        )) or actionCaption(entry))
        or nil
end

-- The source a personal row is grouped under in "Per fonte": its key, its
-- caption and its kind.
local function entrySourceGroup(entry)
    if entry.cached then
        return entry.cached.groupKey, entry.cached.groupCaption, entry.cached.groupKind
    end
    local action = entry
    if entry.sourceChoices and entry.sourceChoices[1] then
        action = entry.sourceChoices[1].action or entry
    end
    if action.gearListing or entry.gearListing then
        return "guild", L.upgradeSources.guild, "guild"
    elseif action.offer or entry.offer then
        return "artisan", L.upgradeSources.artisan, "artisan"
    end
    local source = action.source or entry.source
    if type(source) == "table" and type(source.name) == "string" then
        if source.kind == "quest" then
            return "quest", L.upgradeSources.quest, "quest"
        end
        return "dungeon:" .. source.name, Widgets.display(source.name), "dungeon"
    end
    for _, route in ipairs(entry.pilotSources or {}) do
        local instance = route.kind == "dungeon"
            and type(route.data) == "table"
            and addon.DungeonData.instances[route.data.dungeon]
        if instance and instance.names[1] then
            return "dungeon:" .. instance.names[1], Widgets.display(instance.names[1]), "dungeon"
        end
    end
    local route = entry.pilotSources and entry.pilotSources[1]
    local kind = route and route.kind or entry.kind
    if kind and L.upgradeSources[kind] then
        return kind, L.upgradeSources[kind], kind
    end
    return "other", L.upgradeSources.other, "other"
end

ui.buildLabel = buildLabel
ui.compactGain = compactGain
ui.entryIdentity = entryIdentity
ui.entrySourceGroup = entrySourceGroup
ui.gainValue = gainValue
ui.personalRowCurrent = personalRowCurrent
ui.personalSourceKey = personalSourceKey
ui.personalText = personalText
ui.rowActionCaption = rowActionCaption
ui.sameDisplayedComparison = sameDisplayedComparison
ui.sameItem = sameItem
ui.sourceBrief = sourceBrief
ui.sourceCaption = sourceCaption
ui.sourceChoice = sourceChoice
ui.sourceKindCaption = sourceKindCaption
ui.updatingPersonalTitle = updatingPersonalTitle
ui.verificationDuplicate = verificationDuplicate
