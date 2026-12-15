local action = ...

local function openView(page, View, ctx)
    local button = assert(ctx.activeControl(page))
    local refresh, view = View.refresh
    View.refresh = function(self, ...)
        view = self
        return refresh(self, ...)
    end
    button.scripts.OnClick(button)
    View.refresh = refresh
    assert(view and ctx.shown(view.pane))
    return view
end

local function openEquipmentView(ctx)
    local equipment = assert(ctx.activeControl(ctx.runtime.L.upgrades))
    if equipment.enabled then
        equipment.scripts.OnClick(equipment)
    end
    return openView(ctx.runtime.L.upgradeSlotSources, ctx.runtime.RewardEquipmentView, ctx)
end

local function radios(widget)
    local entries, count = {}, 0
    widget.menuGenerator(widget, {
        CreateRadio = function(_, label, selected, choose, value)
            assert(entries[value] == nil)
            count = count + 1
            entries[value] = {
                label = label,
                selected = function() return selected(value) end,
                click = function() choose(value) end,
            }
        end,
    })
    return entries, count
end

local function activeHands(ctx)
    local r, equal = ctx.runtime, ctx.equal
    local upgrade, oldRefresh = r.UpgradeView, r.UpgradeView.refresh
    local view
    upgrade.refresh = function(self, ...)
        view = self
        return oldRefresh(self, ...)
    end
    local equipment = assert(ctx.activeControl(r.L.upgrades))
    equipment.scripts.OnClick(equipment)
    assert(view and ctx.shown(view.pane))
    local core, service = view.core, view.core.upgrades
    local loadout, measure, resolve, record = service.loadout, service.measure, service.resolve, core.private.record
    local link = "item:5970:0"
    local alternate = "item:5970:1"
    local item = { id = 5970, identity = link, link = link, name = "Serpent Gloves", invType = "INVTYPE_HAND" }
    local other = { id = 5970, identity = alternate, link = alternate, name = item.name, invType = item.invType }
    local back = { id = 6449, identity = "item:6449:0", link = "item:6449:0",
        name = "Glowing Lizardscale Cloak", invType = "INVTYPE_CLOAK" }
    local twoSlots, sevenSlots = false, false
    local reader = r.RewardEquipmentReader
    local catalogue, neckCatalogue = reader.catalogueCandidate, reader.neckCandidates
    local headCatalogue, shoulderCatalogue = reader.headCandidates, reader.shoulderCandidates
    reader.neckCandidates = function() return {} end
    reader.headCandidates = function() return {} end
    reader.shoulderCandidates = function() return {} end
    local extra = {}
    local equipped = {}
    for _, slot in ipairs({ "WristSlot", "ChestSlot", "WaistSlot", "LegsSlot", "FeetSlot" }) do
        local id, invType = catalogue(slot)
        local extraLink = "item:" .. id .. ":0"
        local candidate = { id = id, invType = invType, link = extraLink, identity = extraLink,
            name = "Fixture " .. slot, slot = slot }
        extra[id], extra[extraLink], equipped[slot] = candidate, candidate, false
    end
    r.RewardEquipmentReader.catalogueCandidate = function(slot)
        if slot == "HandsSlot" or slot == "BackSlot" and twoSlots or sevenSlots then
            return catalogue(slot)
        end
    end
    local counters = { loadouts = 0, measures = 0, reads = 0 }
    local phase = "normal"
    local oldHands = { id = 77711, name = "Fixture equipped gloves" }
    local oldBack = { id = 77712, name = "Fixture equipped cloak" }
    equipped.HandsSlot, equipped.BackSlot = oldHands, oldBack
    local bags = { containers = { { slots = { { id = 5970, link = link } } } } }
    local bank
    core.private.record = function() return { bags = bags, bank = bank } end
    service.loadout = function(self, member, mode, observed)
        if not observed then
            return loadout(self, member, mode, observed)
        end
        counters.loadouts = counters.loadouts + 1
        return {
            own = true, personalOwner = core.character, personalRevision = self.personalRevision or 0,
            context = { buildStatus = "committed" }, equipment = equipped,
        }
    end
    service.resolve = function(self, input, ...)
        if input == 5970 or input == 6449 or type(input) == "number" and extra[input] then
            counters.reads = counters.reads + 1
        end
        if extra[input] then return extra[input] end
        if input == 5970 or input == link then return item end
        if input == back.id or input == back.link then return back end
        return resolve(self, input, ...)
    end
    service.measure = function(self, input, set, manual)
        if not extra[input] and input ~= link and input ~= alternate and input ~= 5970
            and input ~= back.link and input ~= back.id
        then
            return measure(self, input, set, manual)
        end
        counters.measures = counters.measures + 1
        if phase == "loading" or phase == "seven" and extra[input] and extra[input].slot == "WristSlot" then
            return nil, "upgradeLoading"
        end
        if phase == "late" then
            self:dirty(true)
        end
        local candidate = extra[input]
            or (input == back.link or input == back.id) and back or input == alternate and other or item
        local slot = candidate.slot or (candidate == back and "BackSlot" or "HandsSlot")
        local delta = candidate.fixtureDelta or (phase == "seven" and slot == "ChestSlot" and -1 or 2)
        return {
            item = candidate, slot = slot,
            replacementSlots = { slot }, comparisonMetric = "score",
            contractVersion = 1, dataConfidence = "observed", delta = delta, deltaRaw = delta,
            baselineScore = 10, candidateScore = 10 + delta, personalOwner = set.personalOwner,
            personalRevision = set.personalRevision, deltaPartial = phase == "partial",
            partial = phase == "legacy-partial" or phase == "back-partial" and candidate == back,
        }
    end
    view.inventory, view.lastRevision = nil, nil
    view:refresh()
    local row = view.rows[2]
    local function visibleGloves()
        local count = 0
        for _, widget in ipairs(view.rows) do
            if ctx.shown(widget.control) and widget.title:GetText():find("Serpent Gloves", 1, true) then
                count = count + 1
            end
        end
        return count
    end
    local function checkBuildMenu()
        assert(ctx.shown(view.pilotBuildMenu))
        local options, titles = {}, {}
        view.pilotBuildMenu.menuGenerator(view.pilotBuildMenu, {
            CreateRadio = function(_, label, selected, choose, value)
                options[#options + 1] = { label = label, selected = selected, choose = choose, value = value }
            end,
            CreateTitle = function(_, label)
                titles[#titles + 1] = label
            end,
        })
        local L = r.L
        local member = assert(core.roster.members[core.character])
        local expected, unavailable = {}, {}
        local function specific(id)
            local key, label = "model:" .. id, L.upgradeManualModelNames[id]
            if r.Upgrade.manualContext(member, key) then
                expected[key] = label
            else
                unavailable[L.upgradeManualUnavailable:format(label)] = true
            end
        end
        if member.classID == r.DruidUpgrade.classID then
            specific("feralBear")
            specific("feralCat")
        elseif member.classID == r.PaladinUpgrade.classID then
            specific("retribution")
        end
        for _, id in ipairs({ "TANK", "HEALER", "physical", "caster" }) do
            expected["generic:" .. id] = L.upgradeManualGeneric:format(L.upgradeModes[id])
        end
        local titleSet = {}
        for _, title in ipairs(titles) do
            assert(not titleSet[title], "duplicate build menu title: " .. title)
            titleSet[title] = true
        end
        for _, title in ipairs({ L.upgradeDetectedBuilds, L.upgradePreviousBuildUnavailable,
            L.upgradePreviousBuildLiveChecks, L.upgradeManualProfiles, L.upgradeManualGenericProfiles,
            L.upgradeManualCoverage, L.upgradeManualEligibility }) do
            assert(titleSet[title], title)
        end
        for title in pairs(unavailable) do assert(titleSet[title], title) end
        local auto, seen = nil, {}
        for _, option in ipairs(options) do
            assert(not seen[option.value], "duplicate build option: " .. option.value)
            seen[option.value] = true
            if option.value == "auto" then
                auto = option
                equal(option.label, view:automaticCaption())
                assert(option.selected(option.value))
            else
                equal(option.label, assert(expected[option.value], "unexpected profile: " .. option.value))
                assert(not option.selected(option.value))
                expected[option.value] = nil
            end
        end
        assert(auto and not next(expected) and not view.manualSelection)

        local saved, inventory, projection = view.personalProjection, view.inventory, view.pilotProjection
        local visible, page, kind = view.visible, view.page, view.pilotKind
        local caption, tip = view.pilotBuildMenu:GetText(), view.tip:GetText()
        local function rowState(widget)
            return { ctx.shown(widget.control), ctx.shown(widget.heading), ctx.shown(widget.action),
                widget.title:GetText(), widget.detail:GetText(), widget.replaces:GetText(),
                widget.heading:GetText(), widget.action:GetText(), widget.action.enabled,
                widget.action.scripts.OnClick, widget.control.scripts.OnClick }
        end
        local before = {}
        for index, widget in ipairs(view.rows) do before[index] = rowState(widget) end
        local loads, reads, measures = counters.loadouts, counters.reads, counters.measures
        local platform, nativeReads = core.platform, 0
        local originalRead, rawRead = platform.read, rawget(platform, "read")
        platform.read = function(self, ...)
            nativeReads = nativeReads + 1
            return originalRead(self, ...)
        end
        local ok, err = pcall(auto.choose, "auto")
        platform.read = rawRead
        if not ok then error(err, 0) end
        equal(nativeReads, 0)
        assert(not view.manualSelection and auto.selected("auto"))
        equal(view.personalProjection, saved)
        equal(view.inventory, inventory)
        equal(view.pilotProjection, projection)
        equal(view.visible, visible)
        equal(view.page, page)
        equal(view.pilotKind, kind)
        equal(view.pilotBuildMenu:GetText(), caption)
        equal(view.tip:GetText(), tip)
        for index, widget in ipairs(view.rows) do
            local after = rowState(widget)
            for field = 1, 11 do equal(after[field], before[index][field]) end
        end
        equal(counters.loadouts, loads)
        equal(counters.reads, reads)
        equal(counters.measures, measures)
    end
    assert(ctx.shown(row.control))
    checkBuildMenu()
    equal(visibleGloves(), 1)
    equal(view.rows[1].heading:GetText(), r.L.upgradePilotCurrent:format(r.L.equipmentSlots.HandsSlot, oldHands.name))
    assert(row.title:GetText():find("Serpent Gloves", 1, true))
    assert(row.detail:GetText():find(r.L.upgradePilotSourceKinds.bags, 1, true))
    assert(row.detail:GetText():find("Wailing Caverns", 1, true))
    equal(counters.loadouts, 1)
    equal(counters.measures, 1)
    local menu = radios(view.pilotSourceMenu)
    menu.dungeon.click()
    assert(not row.detail:GetText():find(r.L.upgradePilotSourceKinds.bags, 1, true))
    assert(row.detail:GetText():find("Wailing Caverns", 1, true))
    equal(counters.loadouts, 1)
    equal(counters.measures, 1)
    ctx.fire("ACTIVE_TALENT_GROUP_CHANGED")
    assert(not ctx.shown(row.control) or not row.title:GetText():find("Serpent Gloves", 1, true))
    phase = "partial"
    view:refresh()
    assert(not ctx.shown(row.control) or not row.title:GetText():find("Serpent Gloves", 1, true))
    equal(counters.measures, 2)
    phase = "normal"
    bags = { containers = {} }
    ctx.fire("BAG_UPDATE_DELAYED")
    view:refresh()
    assert(ctx.shown(row.control) and row.title:GetText():find("Serpent Gloves", 1, true))
    assert(not row.detail:GetText():find(r.L.upgradePilotSourceKinds.bags, 1, true))
    assert(row.detail:GetText():find("Wailing Caverns", 1, true))
    phase = "late"
    ctx.fire("ACTIVE_TALENT_GROUP_CHANGED")
    view:refresh()
    assert(not ctx.shown(row.control) or not row.title:GetText():find("Serpent Gloves", 1, true))
    equal(counters.measures, 4)

    phase = "normal"
    bags = { containers = { { slots = { { id = 5970 } } } } }
    ctx.fire("BAG_UPDATE_DELAYED")
    view:refresh()
    local legacy = assert(view.inventory.rows[1])
    equal(legacy.input, 5970)
    equal(legacy.kind, "bags")
    equal(view.personalProjection.owned[1], legacy)
    local sources = assert(view.inventory.rows.pilot.HandsSlot.cache[1]).sources
    equal(#sources, 1)
    equal(sources[1].kind, "dungeon")
    equal(counters.measures, 5)
    equal(visibleGloves(), 2)
    local idOnlyMenu = radios(view.pilotSourceMenu)
    idOnlyMenu[false].click()
    equal(visibleGloves(), 2)
    assert(not row.detail:GetText():find(r.L.upgradePilotSourceKinds.bags, 1, true))
    idOnlyMenu.bags.click()
    equal(visibleGloves(), 1)
    equal(view.visible[2], legacy)
    idOnlyMenu.dungeon.click()
    equal(visibleGloves(), 1)
    equal(counters.measures, 5)

    phase = "legacy-partial"
    ctx.fire("ACTIVE_TALENT_GROUP_CHANGED")
    view:refresh()
    equal(visibleGloves(), 1)
    assert(view.visible[2] == view.personalProjection.owned[1] and not view.visible[2].pilotSources)
    equal(counters.measures, 6)

    phase = "loading"
    bags = { containers = {} }
    ctx.fire("BAG_UPDATE_DELAYED")
    view:refresh()
    local retry = assert(view.inventory.retry)
    assert(view.inventory.rows.pending)
    assert(not ctx.shown(row.control) or not row.title:GetText():find("Serpent Gloves", 1, true))
    equal(counters.measures, 7)
    phase = "normal"
    view:readPersonal(service, retry - 1)
    view:refreshList()
    equal(view.inventory.retry, retry)
    equal(counters.measures, 7)
    view:readPersonal(service, retry)
    view:refreshList()
    equal(view.inventory.retry, nil)
    equal(counters.measures, 8)
    assert(ctx.shown(row.control) and row.title:GetText():find("Serpent Gloves", 1, true))

    bags = { containers = { { slots = { { id = 5970, link = alternate } } } } }
    ctx.fire("BAG_UPDATE_DELAYED")
    view:refresh()
    equal(visibleGloves(), 2)
    equal(counters.measures, 10)

    twoSlots, phase = true, "normal"
    bags = { containers = { { slots = { { id = 5970, link = link }, { id = back.id } } } } }
    counters.loadouts, counters.reads, counters.measures = 0, 0, 0
    ctx.fire("BAG_UPDATE_DELAYED")
    view:refresh()
    local both = radios(view.pilotSourceMenu)
    both[false].click()
    equal(view.rows[1].heading:GetText(), r.L.upgradePilotCurrent:format(r.L.equipmentSlots.HandsSlot, oldHands.name))
    equal(view.rows[3].heading:GetText(), r.L.upgradePilotCurrent:format(r.L.equipmentSlots.BackSlot, oldBack.name))
    assert(ctx.shown(view.rows[4].control) and view.rows[4].title:GetText():find(back.name, 1, true))
    assert(view.rows[4].detail:GetText():find("Wailing Caverns", 1, true))
    assert(not view.rows[4].detail:GetText():find(r.L.upgradePilotSourceKinds.bags, 1, true))
    equal(view.personalProjection.owned[2].input, back.id)
    local function visibleCloaks()
        local count = 0
        for _, widget in ipairs(view.rows) do
            if ctx.shown(widget.control) and widget.title:GetText():find(back.name, 1, true) then
                count = count + 1
            end
        end
        return count
    end
    equal(visibleGloves(), 1)
    equal(visibleCloaks(), 1)
    equal(counters.loadouts, 1)
    equal(counters.reads, 2)
    equal(counters.measures, 2)
    both.bags.click()
    equal(visibleCloaks(), 1)
    equal(visibleGloves(), 1)
    both[false].click()
    equal(visibleCloaks(), 1)
    equal(visibleGloves(), 1)
    equal(counters.loadouts, 1)
    equal(counters.reads, 2)
    equal(counters.measures, 2)
    phase = "back-partial"
    ctx.fire("ACTIVE_TALENT_GROUP_CHANGED")
    equal(visibleGloves(), 0)
    assert(not ctx.shown(view.rows[4].control))
    view:refresh()
    equal(visibleGloves(), 1)
    equal(visibleCloaks(), 1)
    assert(view.visible[4] and view.visible[4].input == back.id and not view.visible[4].pilotSources)
    equal(counters.loadouts, 2)
    equal(counters.reads, 4)
    equal(counters.measures, 4)

    sevenSlots, phase = true, "seven"
    bags = { containers = { { slots = { { id = item.id, link = item.link } } } } }
    counters.loadouts, counters.reads, counters.measures = 0, 0, 0
    ctx.fire("BAG_UPDATE_DELAYED")
    view:refresh()
    local function finishBlocks(clock)
        local blocks = 0
        while view.inventory.worker do
            blocks = blocks + 1
            assert(blocks <= 4)
            view:readPersonal(service, clock)
        end
        view:refreshList()
        return blocks
    end
    assert(finishBlocks(core.platform:time()) > 0)
    local sevenRetry = assert(view.inventory.retry)
    equal(counters.loadouts, 1)
    equal(counters.reads, 7)
    equal(counters.measures, 7)
    assert(ctx.shown(view.next) and view.next.enabled)
    view.next.scripts.OnClick(view.next)
    equal(view.rows[1].heading:GetText(), r.L.upgradePilotCurrent:format(r.L.equipmentSlots.WaistSlot, r.L.rewardEmptySlot))
    equal(view.rows[3].heading:GetText(), r.L.upgradePilotCurrent:format(r.L.equipmentSlots.LegsSlot, r.L.rewardEmptySlot))
    view.next.scripts.OnClick(view.next)
    equal(view.rows[1].heading:GetText(), r.L.upgradePilotCurrent:format(r.L.equipmentSlots.FeetSlot, r.L.rewardEmptySlot))
    local wristNote = r.L.upgradePilotCurrent:format(r.L.equipmentSlots.WristSlot, r.L.rewardEmptySlot)
        .. " · " .. r.L.rewardComparisonIncomplete
    local chestNote = r.L.upgradePilotCurrent:format(r.L.equipmentSlots.ChestSlot, r.L.rewardEmptySlot)
        .. " · " .. r.L.upgradePilotNoGain
    local seenNotes = {}
    while true do
        for _, row in ipairs(view.rows) do
            if ctx.shown(row.heading) then
                local label = row.heading:GetText()
                if label == wristNote or label == chestNote then
                    seenNotes[label] = (seenNotes[label] or 0) + 1
                end
            end
        end
        if not (ctx.shown(view.next) and view.next.enabled) then break end
        assert(view.page < 8, "pagination failed to advance")
        view.next.scripts.OnClick(view.next)
    end
    equal(seenNotes[wristNote], 1)
    equal(seenNotes[chestNote], 1)
    while view.page > 1 do view.previous.scripts.OnClick(view.previous) end
    equal(visibleGloves(), 1)
    equal(visibleCloaks(), 1)
    local fullMenu = radios(view.pilotSourceMenu)
    fullMenu.bags.click()
    equal(visibleGloves(), 1)
    equal(visibleCloaks(), 0)
    fullMenu[false].click()
    equal(visibleCloaks(), 1)
    equal(counters.loadouts, 1)
    equal(counters.reads, 7)
    equal(counters.measures, 7)

    phase = "normal"
    view:readPersonal(service, sevenRetry - 1)
    equal(counters.measures, 7)
    view:readPersonal(service, sevenRetry)
    assert(finishBlocks(sevenRetry) > 0)
    equal(view.inventory.retry, nil)
    equal(counters.loadouts, 2)
    equal(counters.reads, 14)
    equal(counters.measures, 14)
    view.next.scripts.OnClick(view.next)
    equal(view.rows[1].heading:GetText(), r.L.upgradePilotCurrent:format(r.L.equipmentSlots.WristSlot, r.L.rewardEmptySlot))
    assert(ctx.shown(view.rows[2].control))
    r.RewardEquipmentReader.catalogueCandidate = catalogue

    reader.neckCandidates = neckCatalogue
    reader.catalogueCandidate = function() end
    local env = ctx.env
    local oldLog, oldCount, oldChoice, oldReady = env.C_QuestLog, env.GetNumQuestLogChoices,
        env.GetQuestLogChoiceInfo, env.HaveQuestRewardData
    local questReady, questActive = true, true
    env.C_QuestLog = setmetatable({
        IsOnQuest = function(id)
            if id == 94972 then return questActive end
            return oldLog and oldLog.IsOnQuest and oldLog.IsOnQuest(id)
        end,
        ReadyForTurnIn = function(id)
            if id == 94972 then return questReady end
            return oldLog and oldLog.ReadyForTurnIn and oldLog.ReadyForTurnIn(id)
        end,
    }, { __index = oldLog })
    env.HaveQuestRewardData = function(id) return id == 94972 end
    env.GetNumQuestLogChoices = function(id) return id == 94972 and 1 or 0 end
    env.GetQuestLogChoiceInfo = function(index, id)
        equal(index, 1)
        equal(id, 94972)
        return "Test choice", nil, nil, nil, true, 279859
    end
    for id, name in pairs({
        [7722] = "Fixture dungeon neck",
        [279859] = "Fixture quest neck",
        [19491] = "Fixture Darkmoon neck",
    }) do
        local neckLink = "item:" .. id .. ":0"
        local candidate = { id = id, invType = "INVTYPE_NECK", link = neckLink, identity = neckLink,
            name = name, slot = "NeckSlot" }
        extra[id], extra[neckLink] = candidate, candidate
    end
    local neckMeasure = service.measure
    service.measure = function(self, input, set, manual)
        local result, reason, candidate = neckMeasure(self, input, set, manual)
        if result and result.item == extra[19491] then
            result.partial = phase ~= "darkmoon-complete"
        end
        return result, reason, candidate
    end
    equipped.NeckSlot = { name = "Fixture equipped neck" }
    bags = { containers = {} }
    counters.loadouts, counters.reads, counters.measures = 0, 0, 0
    view.page = 1
    ctx.fire("BAG_UPDATE_DELAYED")
    ctx.tick()
    local function visibleItem(name)
        local count = 0
        for _, widget in ipairs(view.rows) do
            if ctx.shown(widget.control) and widget.title:GetText():find(name, 1, true) then
                count = count + 1
            end
        end
        return count
    end
    equal(view.rows[1].heading:GetText(),
        r.L.upgradePilotCurrent:format(r.L.equipmentSlots.NeckSlot, equipped.NeckSlot.name))
    equal(visibleItem("Fixture dungeon neck"), 1)
    equal(visibleItem("Fixture quest neck"), 1)
    equal(visibleItem("Fixture Darkmoon neck"), 0)
    equal(counters.loadouts, 1)
    equal(counters.reads, 3)
    equal(counters.measures, 3)
    local neckMenu = radios(view.pilotSourceMenu)
    neckMenu.quest.click()
    equal(visibleItem("Fixture quest neck"), 1)
    equal(visibleItem("Fixture dungeon neck"), 0)
    neckMenu[false].click()
    equal(visibleItem("Fixture dungeon neck"), 1)
    equal(counters.loadouts, 1)
    equal(counters.reads, 3)
    equal(counters.measures, 3)
    local activitySnapshot, openSource = core.activities.snapshot, view.openSource
    local legacyQuest = { id = 94972, name = "Fixture legacy quest", kind = "quest" }
    for _, variant in ipairs(view.inventory.rows.pilot.NeckSlot.cache) do
        local result = variant.comparison
        if result and result.item == extra[279859] then
            legacyQuest.alternateReward = {
                id = result.item.id, slot = result.slot, delta = result.delta,
                comparisonResult = result,
            }
            legacyQuest.reward = { id = 99302, name = "Fixture primary quest reward", delta = 20 }
        end
    end
    assert(legacyQuest.alternateReward)
    legacyQuest.rewards = { choice = { 99302, 279859 } }
    local firstQuest = { id = 9, kind = "quest", name = "Fixture first quest" }
    local activity = { quests = { firstQuest, legacyQuest }, dungeons = {}, hasJournal = true }
    local previousActivity, previousJob, previousRead = core.activities.result, core.activities.job, core.activities.nextRead
    local previousOwner, previousLevel = core.activities.owner, core.activities.level
    local previousRevision, previousPublishedRevision =
        core.activities.recommendationRevision, core.activities.publishedRecommendationRevision
    core.activities.snapshot = function(self)
        self.owner, self.level = core.character, core.groups:level()
        if self.result ~= activity then
            self.publishedRecommendationRevision = self.recommendationRevision or 0
            activity.all = {}
            for _, rows in ipairs({ activity.quests, activity.dungeons }) do
                for _, row in ipairs(rows) do activity.all[#activity.all + 1] = row end
            end
        end
        self.result, self.job, self.nextRead = activity, nil, nil
        return activity
    end
    local opened
    view.openSource = function(source) opened = source end
    ctx.fire("QUEST_LOG_UPDATE")
    ctx.tick()
    view:readPersonal(service, core.platform:time())
    view:refreshList()
    equal(visibleItem("Fixture quest neck"), 1)
    local function checkQuestAction(expected)
        for _, widget in ipairs(view.rows) do
            if ctx.shown(widget.control) and widget.title:GetText():find("Fixture quest neck", 1, true) then
                assert(ctx.shown(widget.action), "Unified quest row must retain its existing action")
                opened = nil
                widget.action.scripts.OnClick(widget.action)
                equal(opened, expected)
                return
            end
        end
        error("Unified quest row is missing")
    end
    checkQuestAction(legacyQuest)
    local mergedSources = radios(view.pilotSourceMenu)
    mergedSources.quest.click()
    equal(visibleItem("Fixture quest neck"), 1)
    checkQuestAction(legacyQuest)

    questReady = false
    checkQuestAction(nil)
    questReady = true
    do
        local exactQuest, refreshQuest = nil, r.ActivitiesView.refresh
        r.ActivitiesView.refresh = function(self, ...)
            exactQuest = self
            return refreshQuest(self, ...)
        end
        local interceptQuest = view.openSource
        view.openSource = openSource
        checkQuestAction(nil)
        assert(exactQuest and ctx.shown(exactQuest.pane))
        equal(exactQuest.selected, legacyQuest)
        equal(exactQuest.selected.reward.id, 99302)
        local questBack = assert(ctx.activeControl(r.L.upgrades))
        questBack.scripts.OnClick(questBack)
        assert(ctx.shown(view.pane))
        equal(view.pilotKind, "quest")
        view.openSource, r.ActivitiesView.refresh = interceptQuest, refreshQuest
    end

    mergedSources.dungeon.click()
    equal(visibleItem("Fixture quest neck"), 0)
    mergedSources[false].click()
    equal(visibleItem("Fixture quest neck"), 1)
    equal(counters.measures, 3)
    local dungeonResult
    for _, variant in ipairs(view.inventory.rows.pilot.NeckSlot.cache) do
        if variant.comparison and variant.comparison.item == extra[7722] then
            dungeonResult = variant.comparison
        end
    end
    assert(dungeonResult)
    local function dungeon(id, dungeonKey, name, result)
        return { id = id, dungeonKey = dungeonKey, name = name, kind = "dungeon", loot = { upgrades = {
            { id = result.item.id, slot = result.slot, delta = result.delta, comparisonResult = result },
        } } }
    end
    local cathedral = dungeon(1001, "scarletCathedral", "Fixture cathedral", dungeonResult)
    activity = { quests = activity.quests, dungeons = { cathedral } }
    ctx.fire("QUEST_LOG_UPDATE")
    ctx.tick()
    view:readPersonal(service, core.platform:time())
    view:refreshList()
    local function dungeonRows()
        local rows = {}
        for _, page in ipairs(view:personalPilotPages(view.personalProjection)) do
            for _, entry in ipairs(page) do
                local comparison = entry.comparisonResult or entry.comparison
                if comparison and comparison.item.id == 7722 then
                    rows[#rows + 1] = entry
                end
            end
        end
        return rows
    end
    local rows = dungeonRows()
    equal(#rows, 1)
    equal(rows[1].source, cathedral)
    equal(rows[1].pilotSources[1].state, "unknown")

    local otherDungeon = dungeon(1002, "wailingCaverns", "Fixture second dungeon", dungeonResult)
    local otherResult, otherItem = {}, {}
    for key, value in pairs(dungeonResult) do otherResult[key] = value end
    for key, value in pairs(dungeonResult.item) do otherItem[key] = value end
    otherItem.identity, otherItem.link, otherItem.name = "item:7722:1", "item:7722:1", "Fixture other variant"
    otherResult.item = otherItem
    local otherVariant = dungeon(1001, "scarletCathedral", "Fixture cathedral", otherResult)
    activity = { quests = activity.quests, dungeons = { otherDungeon, otherVariant, cathedral } }
    view:readPersonal(service, core.platform:time())
    view:refreshList()
    local dungeonMenu = radios(view.pilotSourceMenu)
    dungeonMenu.dungeon.click()

    local function chooseSource(matches)
        assert(ctx.shown(view.picker.pane))
        for index, choice in ipairs(view.picker.matches) do
            if matches(choice.action) then
                local control = assert(view.picker.rows[index])
                control.scripts.OnClick(control)
                return
            end
        end
        error("Expected source choice missing")
    end

    local function checkDungeonActions()
        local reached = {}
        local pages = view:personalPilotPages(view.personalProjection)
        view.page = 1
        view:refreshList()
        for page = 1, #pages do
            for index, widget in ipairs(view.rows) do
                local entry = view.visible[index]
                if entry and entry.comparisonResult and entry.comparisonResult.item.id == 7722 then
                    assert(ctx.shown(widget.action), "Dungeon route lost its original action")
                    if entry.sourceChoices and #entry.sourceChoices > 1 then
                        for _, choice in ipairs(entry.sourceChoices) do
                            local target = choice.action.source
                            opened = nil
                            widget.action.scripts.OnClick(widget.action)
                            chooseSource(function(action) return action.source == target end)
                            equal(opened, target)
                            reached[opened] = entry
                        end
                    else
                        opened = nil
                        widget.action.scripts.OnClick(widget.action)
                        equal(opened, entry.source)
                        reached[opened] = entry
                    end
                end
            end
            if page < #pages then view.next.scripts.OnClick(view.next) end
        end
        equal(#dungeonRows(), 2)
        equal(reached[cathedral].comparisonResult, dungeonResult)
        equal(reached[otherDungeon].comparisonResult, dungeonResult)
        equal(reached[otherVariant].comparisonResult, otherResult)
    end
    checkDungeonActions()
    dungeonMenu[false].click()
    checkDungeonActions()
    equal(counters.measures, 3)

    local unknownResult = {}
    for key, value in pairs(dungeonResult) do unknownResult[key] = value end
    unknownResult.item = { id = 7733, name = "Fixture unidentified variant" }
    local unknownDungeon = dungeon(1003, "scholomance", "Fixture unidentified dungeon", unknownResult)
    local guildRows, artisanRows = {}, {}
    for _, owner in ipairs({ "FixtureA", "FixtureB" }) do
        guildRows[#guildRows + 1] = {
            comparison = dungeonResult, member = owner,
            listing = { owner = owner, id = 7722, variant = dungeonResult.item.link },
        }
        artisanRows[#artisanRows + 1] = {
            comparison = dungeonResult, guid = owner, member = owner, item = 7722, profession = 165, recipe = 10507,
        }
    end
    local gear, offersChunk = core.gearOffers, service.offersChunk
    local options, outbox = gear.options, gear.outbox
    gear.outbox = gear.outbox or {}
    gear.options = function() return { rows = guildRows } end
    service.offersChunk = function() return nil, artisanRows, 0 end
    view.personalOffersRevision = nil
    activity = { quests = activity.quests, dungeons = { cathedral, cathedral, otherDungeon, otherVariant, unknownDungeon } }
    local beforeLoads, beforeReads, beforeMeasures = counters.loadouts, counters.reads, counters.measures
    view:readPersonal(service, core.platform:time())
    local saved = view.personalProjection
    local groups = saved.sourceGroups
    local function sourcesFor(rows, item)
        for _, group in ipairs(rows) do
            if group.comparison.item == item then
                return group.routes
            end
        end
        return {}
    end
    local sources = sourcesFor(groups, dungeonResult.item)
    equal(#sources, 6)
    equal(#sourcesFor(groups, otherItem), 1)
    equal(#sourcesFor(groups, unknownResult.item), 0)
    local unknownAcquired
    for _, entry in ipairs(saved.acquire) do
        if entry.source == unknownDungeon then unknownAcquired = true end
    end
    assert(unknownAcquired, "An unidentified variant must keep its legacy entry")
    local byKey = {}
    for _, route in ipairs(sources) do byKey[route.key] = route end
    local cathedralRoute = assert(byKey["dungeon:scarletCathedral"])
    equal(cathedralRoute.action.source, cathedral)
    equal(cathedralRoute.state, "unknown")
    assert(#cathedralRoute.evidence > 0)
    equal(byKey["dungeon:wailingCaverns"].action.source, otherDungeon)
    for index, owner in ipairs({ "FixtureA", "FixtureB" }) do
        equal(byKey["guild:" .. owner .. "/7722"].action.gearListing, guildRows[index].listing)
        equal(byKey["artisan:" .. owner .. "/165/10507/7722"].action.offer, artisanRows[index])
    end

    local projectSources = r.UpgradeSuggestions.projectSources
    equal(#sourcesFor(projectSources(groups, "dungeon"), dungeonResult.item), 2)
    equal(#sourcesFor(projectSources(groups, "guild"), dungeonResult.item), 2)
    equal(#sourcesFor(projectSources(groups, "dungeon"), otherItem), 1)
    equal(#sourcesFor(projectSources(groups, "guild"), otherItem), 0)
    equal(projectSources(groups), groups)
    equal(#sourcesFor(groups, dungeonResult.item), 6)
    equal(view.personalProjection, saved)
    equal(counters.loadouts, beforeLoads)
    equal(counters.reads, beforeReads)
    equal(counters.measures, beforeMeasures)

    local function openDungeonChoices()
        view.page = 1
        view:refreshList()
        for index, entry in pairs(view.visible) do
            if entry.pilotSources and entry.comparisonResult == dungeonResult then
                local button = view.rows[index].action
                assert(ctx.shown(button))
                button.scripts.OnClick(button)
                assert(ctx.shown(view.picker.pane))
                return
            end
        end
        error("Grouped dungeon row is missing")
    end
    openDungeonChoices()
    view:readPersonal(service, core.platform:time())
    view:refreshList()
    equal(view.personalProjection, saved)
    core.activities.nextRead = core.platform:time() + 15
    opened = nil
    chooseSource(function(action) return action.source == otherDungeon end)
    core.activities.nextRead = nil
    equal(opened, otherDungeon)

    local filters = radios(view.pilotSourceMenu)
    equal(#dungeonRows(), 2)
    filters.dungeon.click()
    equal(#dungeonRows(), 2)
    filters.guild.click()
    equal(#dungeonRows(), 1)
    openDungeonChoices()
    equal(#view.picker.matches, 2)
    local find, chat = gear.find, env.ChatFrameUtil
    local contacts, listingRevoked = {}, false
    local members = core.roster.members
    members.FixtureA, members.FixtureB = { target = "Fixture A" }, { target = "Fixture B" }
    gear.find = function(_, owner, id)
        equal(id, 7722)
        if owner == "FixtureA" and not listingRevoked then return guildRows[1].listing end
        if owner == "FixtureB" then return guildRows[2].listing end
    end
    env.ChatFrameUtil = { SendTell = function(target) contacts[#contacts + 1] = target end }
    chooseSource(function(action) return action.gearListing == guildRows[2].listing end)
    equal(contacts[1], "Fixture B")
    openDungeonChoices()
    listingRevoked = true
    chooseSource(function(action) return action.gearListing == guildRows[1].listing end)
    equal(#contacts, 1)
    gear.find, env.ChatFrameUtil = find, chat
    members.FixtureA, members.FixtureB = nil, nil
    filters[false].click()

    openDungeonChoices()
    filters.quest.click()
    equal(#dungeonRows(), 0)
    opened = nil
    chooseSource(function(action) return action.source == cathedral end)
    equal(opened, nil)
    filters[false].click()

    openDungeonChoices()
    ctx.fire("QUEST_LOG_UPDATE")
    assert(core.activities.nextRead)
    -- A worker can consume the deadline before it publishes a new snapshot.
    core.activities.nextRead = nil
    opened = nil
    chooseSource(function(action) return action.source == cathedral end)
    equal(opened, nil)
    view:readPersonal(service, core.platform:time())

    local canOrder, openOrder = service.canOrder, view.openOrder
    local requested, ordered, revoked = 0, 0, false
    service.canOrder = function(_, offer)
        equal(offer, artisanRows[1])
        requested = requested + 1
        return not revoked
    end
    view.openOrder = function(offer)
        equal(offer, artisanRows[1])
        ordered = ordered + 1
    end
    openDungeonChoices()
    equal(requested, 0)
    chooseSource(function(action) return action.offer == artisanRows[1] end)
    equal(ordered, 1)
    openDungeonChoices()
    revoked = true
    chooseSource(function(action) return action.offer == artisanRows[1] end)
    equal(requested, 2)
    equal(ordered, 1)
    equal(counters.loadouts, beforeLoads)
    equal(counters.reads, beforeReads)
    equal(counters.measures, beforeMeasures)
    service.canOrder, view.openOrder = canOrder, openOrder

    -- Cathedral still advertises the best necklace in Attività. The second
    -- already scored necklace contributes an exact route only to Per me.
    local winner = { id = 79999, slot = "NeckSlot", delta = 9 }
    local measured = 0
    local function evaluateLoot()
        return r.DungeonLoot.evaluate({ dungeonResult.item.id, winner.id }, function(id)
            measured = measured + 1
            if id == winner.id then return winner, "Fixture shortlist winner" end
            return dungeonResult, dungeonResult.item.name
        end, function() end, true)
    end
    local alternateDestination = dungeon(1001, "scarletCathedral", "Fixture exact cathedral", dungeonResult)
    alternateDestination.loot = evaluateLoot()
    alternateDestination.quests, alternateDestination.preparation = {}, {}
    otherDungeon.quests, otherDungeon.preparation = {}, {}
    equal(measured, 2)
    equal(#alternateDestination.loot.upgrades, 1)
    equal(alternateDestination.loot.upgrades[1].id, winner.id)
    equal(alternateDestination.loot.alternatives[1].comparisonResult, dungeonResult)
    local previousActivitySnapshot = activity
    activity = { quests = activity.quests, dungeons = { otherDungeon, alternateDestination }, hasDungeons = true }
    view:readPersonal(service, core.platform:time())
    view:refreshList()
    local exactFilter = radios(view.pilotSourceMenu)
    exactFilter.dungeon.click()
    local openedActivity
    local activityView, refreshActivity = r.ActivitiesView, r.ActivitiesView.refresh
    activityView.refresh = function(self, ...)
        openedActivity = self
        return refreshActivity(self, ...)
    end
    local interceptedSource = view.openSource
    view.openSource = openSource
    openDungeonChoices()
    chooseSource(function(action) return action.source == alternateDestination end)
    assert(openedActivity and ctx.shown(openedActivity.pane))
    equal(openedActivity.selected, alternateDestination)
    equal(openedActivity.selected.loot.upgrades[1].id, winner.id)

    -- Once the chosen instance disappears, the exact route must not display
    -- the first available activity.
    local withDestination = activity
    activity = { quests = activity.quests, dungeons = { otherDungeon }, hasDungeons = true }
    openedActivity:refresh()
    equal(openedActivity.selected, nil)
    activity = withDestination
    local equipmentTab = assert(ctx.activeControl(r.L.upgrades))
    equipmentTab.scripts.OnClick(equipmentTab)
    assert(ctx.shown(view.pane))
    equal(view.pilotKind, "dungeon")
    openDungeonChoices()
    core.activities:invalidate()
    chooseSource(function(action) return action.source == alternateDestination end)
    assert(ctx.shown(view.pane))
    equal(view.pilotKind, "dungeon")
    equal(counters.loadouts, beforeLoads)
    equal(counters.reads, beforeReads)
    equal(counters.measures, beforeMeasures)

    activityView.refresh, view.openSource = refreshActivity, interceptedSource
    activity = previousActivitySnapshot
    view:readPersonal(service, core.platform:time())
    view:refreshList()
    radios(view.pilotSourceMenu)[false].click()

    local function clickLegacy(target)
        view.page = 1
        view:refreshList()
        local pages = view:personalPilotPages(view.personalProjection)
        for page = 1, #pages do
            for index, entry in pairs(view.visible) do
                if entry.source == target and not entry.pilotSources then
                    local button = view.rows[index].action
                    assert(ctx.shown(button))
                    opened = nil
                    button.scripts.OnClick(button)
                    equal(opened, target)
                    return
                end
            end
            if page < #pages then view.next.scripts.OnClick(view.next) end
        end
        error("Legacy action without coverage was suppressed")
    end
    clickLegacy(unknownDungeon)

    -- Force the existing three-result cap to exclude the catalogue choker.
    -- Only the cached proposals change; the legacy dungeon actions must survive.
    local inventoryRows = view.inventory.rows
    local cappedRows, cappedPilot, cappedCache = {}, {}, {}
    for key, value in pairs(inventoryRows) do cappedRows[key] = value end
    for slot, group in pairs(inventoryRows.pilot) do cappedPilot[slot] = group end
    for _, variant in ipairs(cappedPilot.NeckSlot.cache) do cappedCache[#cappedCache + 1] = variant end
    for index = 1, 3 do
        local result, item = {}, {}
        for key, value in pairs(dungeonResult) do result[key] = value end
        for key, value in pairs(dungeonResult.item) do item[key] = value end
        item.id, item.identity, item.link = 9900 + index, "item:" .. (9900 + index), "item:" .. (9900 + index)
        result.item, result.delta, result.deltaRaw = item, 100 + index, 100 + index
        local cache = r.RewardEquipment.buildCache({
            { key = item.identity, item = item.link, name = item.name,
                source = { key = "bags", kind = "bags", state = "ready" } },
        }, function() return result end, function() return true end)
        cappedCache[#cappedCache + 1] = assert(cache[1])
    end
    cappedPilot.NeckSlot = { cache = cappedCache, equipped = equipped.NeckSlot }
    cappedRows.pilot = cappedPilot
    view.inventory.rows = cappedRows
    view:readPersonal(service, core.platform:time())
    view:refreshList()
    clickLegacy(cathedral)
    clickLegacy(otherDungeon)
    equal(counters.loadouts, beforeLoads)
    equal(counters.reads, beforeReads)
    equal(counters.measures, beforeMeasures)
    view.inventory.rows = inventoryRows

    gear.options, gear.outbox, service.offersChunk = options, outbox, offersChunk
    view.personalOffersRevision, view.personalOffers = nil, nil
    core.activities.snapshot, view.openSource = activitySnapshot, openSource
    core.activities.result, core.activities.job, core.activities.nextRead =
        previousActivity, previousJob, previousRead
    core.activities.owner, core.activities.level = previousOwner, previousLevel
    core.activities.recommendationRevision, core.activities.publishedRecommendationRevision =
        previousRevision, previousPublishedRevision
    view:readPersonal(service, core.platform:time())
    view:refreshList()
    ctx.fire("QUEST_LOG_UPDATE")
    ctx.tick()
    equal(counters.measures, 3)
    ctx.fire("QUEST_TURNED_IN", 94972, 0, 0)
    equal(visibleItem("Fixture quest neck"), 0)
    ctx.tick()
    equal(visibleItem("Fixture quest neck"), 0)
    equal(visibleItem("Fixture dungeon neck"), 1)
    equal(counters.loadouts, 2)
    equal(counters.reads, 5)
    equal(counters.measures, 5)

    local questItem = extra[279859]
    bags = { containers = { { slots = { { id = questItem.id, link = questItem.link } } } } }
    ctx.fire("BAG_UPDATE_DELAYED")
    ctx.tick()
    equal(visibleItem(questItem.name), 1)
    assert(not radios(view.pilotSourceMenu).quest)
    local owned = assert(view.personalProjection.owned[1])
    equal(owned.input, questItem.link)

    questActive, questReady = nil, nil
    ctx.fire("QUEST_LOG_UPDATE")
    equal(core.rewardTurnIns[94972], core.character)
    questActive, questReady = false, false
    ctx.fire("QUEST_LOG_UPDATE")
    equal(core.rewardTurnIns[94972], nil)
    equal(visibleItem(questItem.name), 1)
    assert(not radios(view.pilotSourceMenu).quest)

    phase = "darkmoon-complete"
    ctx.fire("BAG_UPDATE_DELAYED")
    ctx.tick()
    equal(visibleItem("Fixture Darkmoon neck"), 1)
    local event = assert(radios(view.pilotSourceMenu).event)
    local beforeFilter = counters.measures
    event.click()
    equal(visibleItem("Fixture Darkmoon neck"), 1)
    for _, widget in ipairs(view.rows) do
        if ctx.shown(widget.control) and widget.title:GetText():find("Fixture Darkmoon neck", 1, true) then
            assert(widget.replaces:GetText():find(r.L.rewardSourceState.unknown, 1, true))
        end
    end
    equal(counters.measures, beforeFilter)

    reader.neckCandidates = function() return {} end
    reader.headCandidates, reader.shoulderCandidates = headCatalogue, shoulderCatalogue
    bags = { containers = {} }
    local questItems = { [93848] = 275737, [2904] = 9536 }
    local shoulderQuests = { [93848] = true, [2904] = true }
    local hermitRewardsReady, shoulderChoiceReads = false, 0
    local baseLog = env.C_QuestLog
    env.C_QuestLog = setmetatable({
        IsOnQuest = function(id)
            if questItems[id] then return shoulderQuests[id] end
            return baseLog.IsOnQuest(id)
        end,
        ReadyForTurnIn = function(id)
            if questItems[id] then return shoulderQuests[id] end
            return baseLog.ReadyForTurnIn(id)
        end,
    }, { __index = baseLog })
    env.HaveQuestRewardData = function(id)
        return questItems[id] ~= nil and (id ~= 93848 or hermitRewardsReady)
    end
    env.GetNumQuestLogChoices = function(id) return questItems[id] and 1 or 0 end
    env.GetQuestLogChoiceInfo = function(index, id)
        equal(index, 1)
        shoulderChoiceReads = shoulderChoiceReads + 1
        return "Test choice", nil, nil, nil, true, questItems[id]
    end
    for _, fixture in ipairs({
        { 274609, "INVTYPE_HEAD", "HeadSlot", "Fixture dungeon head" },
        { 5404, "INVTYPE_SHOULDER", "ShoulderSlot", "Fixture dungeon shoulders" },
        { 275737, "INVTYPE_SHOULDER", "ShoulderSlot", "Fixture Hermit shoulders" },
        { 9536, "INVTYPE_SHOULDER", "ShoulderSlot", "Fixture Fairywing shoulders" },
    }) do
        local id, invType, slot, name = unpack(fixture)
        local candidateLink = "item:" .. id .. ":0"
        local candidate = { id = id, invType = invType, slot = slot, name = name,
            link = candidateLink, identity = candidateLink }
        extra[id], extra[candidateLink] = candidate, candidate
        equipped[slot] = false
    end
    counters.loadouts, counters.reads, counters.measures = 0, 0, 0
    ctx.fire("BAG_UPDATE_DELAYED")
    ctx.tick()
    finishBlocks(core.platform:time())
    equal(visibleItem("Fixture dungeon head"), 1)
    equal(visibleItem("Fixture Hermit shoulders"), 0)
    equal(visibleItem("Fixture Fairywing shoulders"), 1)
    hermitRewardsReady = true
    ctx.fire("QUEST_LOG_UPDATE")
    ctx.tick()
    finishBlocks(core.platform:time())
    equal(visibleItem("Fixture Hermit shoulders"), 1)
    equal(visibleItem("Fixture Fairywing shoulders"), 1)
    view.next.scripts.OnClick(view.next)
    equal(visibleItem("Fixture dungeon shoulders"), 1)
    equal(counters.loadouts, 2)
    equal(counters.reads, 7)
    equal(counters.measures, 7)
    local choicesBeforeFilter = shoulderChoiceReads
    local shoulderMenu = radios(view.pilotSourceMenu)
    shoulderMenu.quest.click()
    equal(visibleItem("Fixture Hermit shoulders"), 1)
    equal(visibleItem("Fixture Fairywing shoulders"), 1)
    equal(visibleItem("Fixture dungeon shoulders"), 0)
    shoulderMenu[false].click()
    equal(counters.measures, 7)
    equal(shoulderChoiceReads, choicesBeforeFilter)

    ctx.fire("QUEST_TURNED_IN", 93848, 0, 0)
    equal(visibleItem("Fixture Hermit shoulders"), 0)
    ctx.tick()
    finishBlocks(core.platform:time())
    view.page = 1
    view:refreshList()
    equal(visibleItem("Fixture dungeon head"), 1)
    equal(visibleItem("Fixture Hermit shoulders"), 0)
    equal(visibleItem("Fixture Fairywing shoulders"), 1)
    equal(visibleItem("Fixture dungeon shoulders"), 1)
    ctx.fire("QUEST_TURNED_IN", 2904, 0, 0)
    ctx.tick()
    finishBlocks(core.platform:time())
    equal(visibleItem("Fixture Fairywing shoulders"), 0)
    equal(visibleItem("Fixture dungeon shoulders"), 1)
    equal(counters.loadouts, 4)
    equal(counters.measures, 12)
    shoulderQuests[93848], shoulderQuests[2904] = false, false
    ctx.fire("QUEST_LOG_UPDATE")
    equal(core.rewardTurnIns[93848], nil)
    equal(core.rewardTurnIns[2904], nil)
    local necklace = extra[7722]
    local candidates = { { id = necklace.id, sources = r.RewardEquipmentReader.dungeonSources(
        "scarletCathedral", necklace.id, "unknown") } }
    local slots = { { id = necklace.id, link = necklace.link } }
    for index = 1, 3 do
        local id = 9910 + index
        local variant = "item:" .. id .. ":0"
        local candidate = { id = id, link = variant, identity = variant, name = "Fixture higher necklace " .. index,
            slot = "NeckSlot", invType = "INVTYPE_NECK", fixtureDelta = 10 + index }
        extra[id], extra[variant] = candidate, candidate
        candidates[#candidates + 1] = { id = id }
        slots[#slots + 1] = { id = id, link = variant }
    end
    reader.neckCandidates = function() return candidates end
    reader.headCandidates, reader.shoulderCandidates = function() return {} end, function() return {} end
    local bankAt = core.platform:serverTime() - 90
    bags = { containers = { { slots = slots } } }
    bank = { containers = { { slots = slots } }, observedAt = bankAt }
    counters.loadouts, counters.reads, counters.measures = 0, 0, 0
    ctx.fire("BAG_UPDATE_DELAYED")
    ctx.tick()
    finishBlocks(core.platform:time())
    local function inventoryLines()
        local lines = {}
        view.page = 1
        view:refreshList()
        local pages = view:personalPilotPages(view.personalProjection)
        for page = 1, #pages do
            for index, entry in pairs(view.visible) do
                local result = entry.comparisonResult or entry.comparison
                if result and result.item.id == necklace.id then
                    local widget = view.rows[index]
                    assert(ctx.shown(widget.control))
                    lines[#lines + 1] = { entry = entry, text = widget.detail:GetText() }
                end
            end
            if page < #pages then view.next.scripts.OnClick(view.next) end
        end
        return lines
    end
    local function legacyInventory(lines, kind)
        local match
        for _, line in ipairs(lines) do
            if line.entry.kind == kind then
                assert(not match)
                match = line
            end
        end
        return assert(match, "An inventory observation disappeared at the three-result cap")
    end
    local bankCaption = r.L.upgradeBankCopy:format(r.CalendarDate.formatRome(bankAt))
    local lines = inventoryLines()
    equal(#lines, 2)
    equal(legacyInventory(lines, "bags").entry.input, necklace.link)
    equal(legacyInventory(lines, "bank").entry.observedAt, bankAt)
    assert(legacyInventory(lines, "bank").text:find(bankCaption, 1, true))
    local inventoryMenu = radios(view.pilotSourceMenu)
    inventoryMenu.bags.click()
    lines = inventoryLines()
    equal(#lines, 1)
    equal(legacyInventory(lines, "bags").entry.input, necklace.link)
    inventoryMenu.bank.click()
    lines = inventoryLines()
    equal(#lines, 1)
    assert(lines[1].entry.pilotSources and lines[1].text:find(bankCaption, 1, true))
    inventoryMenu[false].click()
    equal(#inventoryLines(), 2)
    equal(counters.loadouts, 1)
    equal(counters.reads, 4)
    equal(counters.measures, 4)

    local function grouped(lines)
        local match
        for _, line in ipairs(lines) do
            if line.entry.pilotSources then
                assert(not match)
                match = line
            end
        end
        return assert(match)
    end
    reader.neckCandidates = function() return { candidates[1] } end
    bags = { containers = { { slots = { slots[1] } } } }
    bank = { containers = { { slots = { slots[1] } } }, observedAt = bankAt }
    counters.loadouts, counters.reads, counters.measures = 0, 0, 0
    ctx.fire("BAG_UPDATE_DELAYED")
    ctx.tick()
    finishBlocks(core.platform:time())
    lines = inventoryLines()
    equal(#lines, 1)
    assert(grouped(lines).text:find(r.L.upgradePilotSourceKinds.bags, 1, true))
    assert(grouped(lines).text:find(bankCaption, 1, true))
    equal(counters.loadouts, 1)
    equal(counters.reads, 1)
    equal(counters.measures, 1)

    bags = { containers = { { slots = {
        { id = necklace.id },
        { id = otherItem.id, link = otherItem.link },
    } } } }
    bank = nil
    extra[otherItem.link] = otherItem
    counters.loadouts, counters.reads, counters.measures = 0, 0, 0
    ctx.fire("BAG_UPDATE_DELAYED")
    ctx.tick()
    finishBlocks(core.platform:time())
    lines = inventoryLines()
    equal(#lines, 3)
    assert(not grouped(lines).text:find(r.L.upgradePilotSourceKinds.bags, 1, true))
    inventoryMenu = radios(view.pilotSourceMenu)
    inventoryMenu.bags.click()
    lines = inventoryLines()
    equal(#lines, 2)
    local inputs = {}
    for _, line in ipairs(lines) do
        assert(not line.entry.pilotSources)
        inputs[line.entry.input] = true
    end
    assert(inputs[necklace.id] and inputs[otherItem.link])
    inventoryMenu[false].click()
    equal(#inventoryLines(), 3)
    equal(counters.loadouts, 1)
    equal(counters.reads, 1)
    equal(counters.measures, 2)

    do
        -- Exercise the shared source evidence from the real Per me row tooltip.
        local localProfile, canReadCrafts = core.profiles.localProfile, r.RewardRecipeMaterials.canReadCrafts
        local reputation, tooltipAddLine = env.C_Reputation, env.GameTooltip.AddLine
        local sourceReads, tooltipLines = 0, {}
        local leatherworker = { professions = { values = { { id = 165, name = "Leatherworking" } } } }
        core.profiles.localProfile = function(self, owner)
            local profile = localProfile(self, owner)
            if owner == core.character then
                return leatherworker
            end
            return profile
        end
        r.RewardRecipeMaterials.canReadCrafts = function(_, id)
            if id == 165 then
                sourceReads = sourceReads + 1
                return true
            end
            return canReadCrafts(_, id)
        end
        env.C_Reputation = {
            GetFactionDataByID = function(id)
                if id == 577 then sourceReads = sourceReads + 1 end
            end,
        }
        env.GameTooltip.AddLine = function(_, line) tooltipLines[#tooltipLines + 1] = line end

        for id, name in pairs({ [8176] = "Nightscape Headband", [274756] = "Fixture Everlook head" }) do
            local link = "item:" .. id .. ":0"
            local candidate = { id = id, link = link, identity = link, name = name, slot = "HeadSlot", invType = "INVTYPE_HEAD" }
            extra[id], extra[link] = candidate, candidate
        end
        local headWithSources = headCatalogue
        reader.headCandidates = headWithSources
        reader.neckCandidates, reader.shoulderCandidates = function() return {} end, function() return {} end
        bags, bank = nil, nil
        ctx.fire("BAG_UPDATE_DELAYED")
        ctx.tick()
        finishBlocks(core.platform:time())
        local function readHeadTooltip(item)
            for index, entry in pairs(view.visible) do
                if entry.comparisonResult and entry.comparisonResult.item == item then
                    local control = view.rows[index].control
                    tooltipLines = {}
                    control.scripts.OnEnter(control)
                    local text = table.concat(tooltipLines, "\n")
                    control.scripts.OnLeave(control)
                    return text
                end
            end
            error("Expected head recommendation is not visible")
        end
        local sourceMenu = radios(view.pilotSourceMenu)
        local beforeSourceReads, beforeSourceMeasures = sourceReads, counters.measures
        sourceMenu.craft.click()
        local craftTooltip = readHeadTooltip(extra[8176])
        assert(craftTooltip:find(r.L.rewardCraftRequirementsUnknown, 1, true))
        assert(craftTooltip:find(r.L.rewardOpenProfession:format("Leatherworking"), 1, true))
        sourceMenu.reputation.click()
        local everlookTooltip = readHeadTooltip(extra[274756])
        assert(everlookTooltip:find(r.L.rewardEverlookUnknown, 1, true))
        assert(everlookTooltip:find(r.L.rewardEverlookObservedOffer, 1, true))
        sourceMenu[false].click()
        equal(sourceReads, beforeSourceReads)
        equal(counters.measures, beforeSourceMeasures)
        core.profiles.localProfile, r.RewardRecipeMaterials.canReadCrafts = localProfile, canReadCrafts
        env.C_Reputation, env.GameTooltip.AddLine = reputation, tooltipAddLine
    end

    -- Exercise the real Main transition and the profile commit path, with
    -- native build evidence and comparator results controlled at their seams.
    local profiles = core.profiles
    local profile = assert(profiles:localProfile(core.character))
    local oldTalents, oldCombat = profile.talents, profile.combat
    local oldBuild, oldStatus, oldTransition = profiles.buildSnapshot, profiles.buildStatus, profiles.buildTransition
    local oldDue, oldStarted = profiles.due, profiles.started
    local readBuild = r.ProfileReader.build
    local activeGroup, staged, inactiveReads, writes = 1, false, 0, 0
    local oldActiveGroup, oldSetGroup, oldClassTalents =
        env.GetActiveSpecGroup, env.SetActiveTalentGroup, env.C_ClassTalents
    env.GetActiveSpecGroup = function() return activeGroup end
    env.SetActiveTalentGroup = function() writes = writes + 1 end
    env.C_ClassTalents = setmetatable({
        LoadConfig = function() writes = writes + 1 end,
        GetConfigIDsBySpecID = function() inactiveReads = inactiveReads + 1; return { 202 } end,
    }, { __index = oldClassTalents })
    r.ProfileReader.build = function(platform, at)
        local group = platform:read(platform.api.GetActiveSpecGroup)
        if staged then return nil, nil, "changed" end
        local config = group == 1 and 101 or 202
        return { group = group, configID = config, observedAt = at },
            { specialization = config, role = "DAMAGER", observedAt = at }, "committed"
    end
    profiles.due, profiles.started = {}, true
    local lateResults, delivered = {}, {}
    local previousMeasure = service.measure
    service.measure = function(self, input, ...)
        local late = lateResults[input]
        if late then
            delivered[#delivered + 1] = late
            return late
        end
        local result, issue, candidate = previousMeasure(self, input, ...)
        if result and result.item == item then
            local snapshot = assert(profiles.buildSnapshot)
            local delta = snapshot.talents.group == 1 and 10 or 25
            result.delta, result.deltaRaw, result.candidateScore = delta, delta, 10 + delta
        end
        return result, issue, candidate
    end
    reader.catalogueCandidate = function(slot)
        if slot == "HandsSlot" then return catalogue(slot) end
    end
    reader.neckCandidates, reader.headCandidates, reader.shoulderCandidates =
        function() return {} end, function() return {} end, function() return {} end
    bags, bank = nil, nil

    local function commitBuild()
        profiles:refreshProfile(assert(profiles.due.combat))
        assert(profiles.buildSnapshot and not profiles.buildTransition)
        view:refresh()
        finishBlocks(core.platform:time())
        equal(view.pilotBuildMenu:GetText(), r.L.upgradeAutomaticBuildUnknown)
        checkBuildMenu()
        equal(view.rows[2].title:GetText(), r.ComparisonPresentation.gain(
            view.inventory.rows.pilot.HandsSlot.cache[1].comparison) .. " · " .. item.name)
        return assert(view.inventory.rows.pilot.HandsSlot.cache[1].comparison)
    end
    local function checkBuildPending()
        assert(profiles.buildTransition and not profiles.buildSnapshot)
        assert(not ctx.shown(view.rows[2].control))
        equal(view.tip:GetText(), r.L.upgradeActiveBuildUpdating)
        checkBuildMenu()
    end
    ctx.fire("ACTIVE_TALENT_GROUP_CHANGED")
    local a1 = commitBuild()
    equal(a1.delta, 10)
    equal(profiles.buildSnapshot.talents.configID, 101)

    activeGroup, staged = 2, true
    ctx.fire("ACTIVE_TALENT_GROUP_CHANGED")
    checkBuildPending()
    profiles:refreshProfile(assert(profiles.due.combat))
    view:refresh()
    checkBuildPending()
    staged = false
    ctx.fire("PLAYER_TALENT_UPDATE")
    local b1 = commitBuild()
    equal(b1.delta, 25)
    equal(profiles.buildSnapshot.talents.configID, 202)

    activeGroup = 1
    ctx.fire("ACTIVE_TALENT_GROUP_CHANGED")
    checkBuildPending()
    local a2 = commitBuild()
    equal(a2.delta, a1.delta)
    assert(a1.personalRevision < b1.personalRevision and b1.personalRevision < a2.personalRevision)

    local function delayed(result, id, name)
        local copy, candidate = {}, {}
        for key, value in pairs(result) do copy[key] = value end
        for key, value in pairs(result.item) do candidate[key] = value end
        local variant = "item:" .. id .. ":0"
        candidate.id, candidate.identity, candidate.link, candidate.name = id, variant, variant, name
        candidate.invType, candidate.slot = "INVTYPE_NECK", "NeckSlot"
        copy.item, copy.slot, copy.replacementSlots = candidate, candidate.slot, { candidate.slot }
        extra[id], lateResults[variant] = candidate, copy
        return copy
    end
    local lateA = delayed(a1, 9931, "Fixture old A1")
    local lateB = delayed(b1, 9932, "Fixture old B1")
    local buildActivitySnapshot = core.activities.snapshot
    local staleActivity = { quests = {}, dungeons = {
        dungeon(9931, "scholomance", "Fixture late dungeon", lateA),
    } }
    core.activities.snapshot = function() return staleActivity end
    reader.neckCandidates = function()
        return {
            { id = lateA.item.id, sources = { { key = "oldA", kind = "dungeon", state = "unknown" } } },
            { id = lateB.item.id, sources = { { key = "oldB", kind = "dungeon", state = "unknown" } } },
        }
    end
    view:pilotSourcesChanged()
    view:refresh()
    finishBlocks(core.platform:time())
    equal(#delivered, 2)
    equal(delivered[1], lateA)
    equal(delivered[2], lateB)
    equal(#view.inventory.rows.pilot.NeckSlot.cache, 0)
    local published = view.inventory.rows.pilot.HandsSlot.cache[1].comparison
    equal(published.personalRevision, a2.personalRevision)
    equal(published.delta, a2.delta)
    assert(view.pilotProjection.saved == view.personalProjection)
    equal(visibleItem("Fixture old A1"), 0)
    equal(visibleItem("Fixture old B1"), 0)
    equal(#view.personalProjection.acquire, 0)
    local equipmentPending = profiles.equipmentComparisonPending
    profiles.equipmentComparisonPending = true
    checkBuildMenu()
    profiles.equipmentComparisonPending = equipmentPending
    core.activities.snapshot = buildActivitySnapshot
    equal(inactiveReads, 0)
    equal(writes, 0)

    profile.talents, profile.combat = oldTalents, oldCombat
    profiles.buildSnapshot, profiles.buildStatus, profiles.buildTransition = oldBuild, oldStatus, oldTransition
    profiles.due, profiles.started = oldDue, oldStarted
    env.GetActiveSpecGroup, env.SetActiveTalentGroup, env.C_ClassTalents = oldActiveGroup, oldSetGroup, oldClassTalents
    r.ProfileReader.build, service.measure = readBuild, previousMeasure
    reader.neckCandidates = neckCatalogue
    reader.headCandidates, reader.shoulderCandidates = headCatalogue, shoulderCatalogue

    env.C_QuestLog, env.GetNumQuestLogChoices, env.GetQuestLogChoiceInfo, env.HaveQuestRewardData =
        oldLog, oldCount, oldChoice, oldReady
    reader.catalogueCandidate = catalogue
    service.loadout, service.measure, service.resolve, core.private.record = loadout, measure, resolve, record
    upgrade.refresh = oldRefresh
    view.inventory, view.lastRevision = nil, nil
    view:refresh()
end

local function equipment(ctx)
    local r, equal = ctx.runtime, ctx.equal
    local reader = r.RewardEquipmentReader
    local view = openEquipmentView(ctx)
    local original = reader.pilotHead
    local calls, measurements = 0, 0
    reader.pilotHead = function()
        calls = calls + 1
        local cache = r.RewardEquipment.buildCache({
            {
                key = "test-head", item = 1001, name = "Fixture helmet",
                source = { key = "dungeon", kind = "dungeon", state = "unknown", name = "Fixture dungeon",
                    detail = "Fixture dungeon requirements" },
            },
            {
                key = "test-head", item = 1001, name = "Fixture helmet",
                source = { key = "quest", kind = "quest", state = "ready", name = "Fixture quest",
                    effort = "low", effortReason = "Fixture quest ready to deliver" },
            },
        }, function(item)
            equal(item, 1001)
            measurements = measurements + 1
            return { slot = "HeadSlot", delta = 2, comparisonMetric = "score", dataConfidence = "observed" }
        end, function() return true end)
        local p = r.RewardEquipment.project(cache)
        p.cache, p.current = cache, false
        return p
    end
    local slots, count = radios(view.slotPicker)
    equal(count, 17)
    assert(slots.HeadSlot and slots.WristSlot)
    if slots.HeadSlot.selected() then
        local reload = assert(ctx.activeControl(r.L.rewardRefresh))
        reload.scripts.OnClick(reload)
    else
        slots.HeadSlot.click()
    end
    equal(calls, 1)
    assert(view.picker.enabled)
    local allText = view.body:GetText()
    assert(allText:find("Fixture quest", 1, true) < allText:find("Fixture dungeon", 1, true))
    assert(allText:find(r.L.rewardEffort.low, 1, true))
    assert(allText:find(r.L.rewardSourceState.unknown, 1, true))
    assert(allText:find(r.L.rewardUnknownEffort, 1, true))
    assert(allText:find("Fixture dungeon requirements", 1, true))
    local kinds = radios(view.picker)
    kinds.dungeon.click()
    assert(kinds.dungeon.selected())
    local dungeonText = view.body:GetText()
    assert(not dungeonText:find("Fixture quest", 1, true))
    assert(not dungeonText:find(r.L.rewardEffort.low, 1, true))
    assert(dungeonText:find(r.L.rewardUnknownEffort, 1, true))
    kinds[false].click()
    equal(view.body:GetText(), allText)
    equal(calls, 1)
    equal(measurements, 1)
    slots.Trinket0Slot.click()
    assert(slots.Trinket0Slot.selected() and not view.picker.enabled)
    equal(view.body:GetText(), r.L.rewardSlotNotCovered)
    equal(view.picker.defaultText, r.L.rewardEquipmentSource:format(r.L.rewardEquipmentAllSources))
    equal(calls, 1)

    -- Drive the real strict reader from the slot menu, varying only service evidence.
    local core = view.core
    local service = core.upgrades
    local oldResolve, oldLoadout = service.resolve, service.loadout
    local oldMeasure, oldCurrent = service.measure, service.currentPersonalResult
    local function expectEquipmentSource(slot, id, invType, name, bossID, bossName)
        local identity = tostring(id)
        local item = { invType = invType, link = "item:" .. identity, identity = identity, name = name }
        local loadout = { context = {}, equipment = { [slot] = false } }
        local measured = { slot = slot, comparisonMetric = "score", dataConfidence = "observed", delta = 2 }
        local outcome = "positive"
        service.resolve = function(_, candidateID)
            equal(candidateID, id)
            return item
        end
        service.loadout = function()
            return loadout
        end
        service.measure = function(_, link)
            equal(link, item.link)
            if outcome == "ineligible" then
                return nil, "upgradeArmorMismatch", { eligibility = { state = "known", value = false } }
            end
            measured.partial = outcome == "partial"
            return measured
        end
        service.currentPersonalResult = function(_, comparison)
            return comparison == measured
        end
        slots[slot].click()
        assert(slots[slot].selected() and view.picker.enabled)
        local candidate = assert(view.result.verify[1])
        equal(candidate.state, "unknown")
        equal(candidate.comparison, measured)
        equal(candidate.sources[1].key, "dungeon:wailingCaverns:boss:" .. bossID)
        equal(candidate.sources[1].data.drop, "possible")
        local text = view.body:GetText()
        assert(text:find(name, 1, true))
        assert(text:find(bossName, 1, true))
        assert(text:find(r.L.rewardSourceState.unknown, 1, true))
        local refresh = assert(ctx.activeControl(r.L.rewardRefresh))
        outcome = "partial"
        refresh.scripts.OnClick(refresh)
        equal(view.body:GetText():find(r.L.rewardComparisonIncomplete, 1, true) ~= nil, true)
        equal(#view.result.cache, 0)
        outcome = "ineligible"
        refresh.scripts.OnClick(refresh)
        equal(view.body:GetText():find(r.L.rewardNoConfirmed, 1, true) ~= nil, true)
        equal(#view.result.cache, 0)
    end
    expectEquipmentSource("HandsSlot", 5970, "INVTYPE_HAND", "Serpent Gloves", 3673, "Lord Serpentis")
    expectEquipmentSource("BackSlot", 6449, "INVTYPE_CLOAK", "Glowing Lizardscale Cloak", 3674, "Skum")
    service.resolve, service.loadout = oldResolve, oldLoadout
    service.measure, service.currentPersonalResult = oldMeasure, oldCurrent

    local supported = { HeadSlot=true, NeckSlot=true, ShoulderSlot=true, ChestSlot=true,
        FeetSlot=true, WaistSlot=true, LegsSlot=true, WristSlot=true, HandsSlot=true, BackSlot=true }
    local total = 0
    for slot, entry in pairs(slots) do
        if slot ~= "HeadSlot" then
            entry.click()
            assert(entry.selected(), slot)
            equal(view.body:GetText() ~= r.L.rewardSlotNotCovered, supported[slot] == true)
        end
        if supported[slot] then total = total + 1 end
    end
    equal(total, 10)
    slots.HeadSlot.click()
    equal(calls, 2)
    assert(slots.HeadSlot.selected() and view.picker.enabled)
    kinds = radios(view.picker)
    assert(kinds[false].selected())
    equal(view.body:GetText(), allText)
    reader.pilotHead = original
end

local function neckQuest(ctx)
    local r, env, equal = ctx.runtime, ctx.env, ctx.equal
    local view = openEquipmentView(ctx)
    local service = view.core.upgrades
    local oldResolve, oldLoadout = service.resolve, service.loadout
    local oldMeasure, oldCurrent = service.measure, service.currentPersonalResult
    local oldLog, oldRewardData = env.C_QuestLog, env.HaveQuestRewardData
    local oldCount, oldChoice = env.GetNumQuestLogChoices, env.GetQuestLogChoiceInfo

    local active, ready, rewardData = true, false, false
    local choice, usable = 279860, false
    local item = { invType = "INVTYPE_NECK", link = "item:279859", identity = "279859", name = "Indoctrinated Choker" }
    local measured = { slot = "NeckSlot", comparisonMetric = "score", dataConfidence = "observed", delta = 3 }
    local itemReads = 0

    env.C_QuestLog = setmetatable({
        IsOnQuest = function(id)
            if id == 94972 then return active end
            return oldLog and oldLog.IsOnQuest and oldLog.IsOnQuest(id)
        end,
        ReadyForTurnIn = function(id)
            if id == 94972 then return ready end
            return oldLog and oldLog.ReadyForTurnIn and oldLog.ReadyForTurnIn(id)
        end,
    }, { __index = oldLog })
    env.HaveQuestRewardData = function(id)
        if id == 94972 then return rewardData end
    end
    env.GetNumQuestLogChoices = function(id)
        if id == 94972 then return 1 end
    end
    env.GetQuestLogChoiceInfo = function(index, id)
        if index == 1 and id == 94972 then
            return "Fixture reward", nil, nil, nil, usable, choice
        end
    end
    service.resolve = function(_, id)
        if id == 279859 then
            itemReads = itemReads + 1
            return item
        end
    end
    service.loadout = function()
        return { context = {}, equipment = { NeckSlot = false } }
    end
    service.measure = function(_, link)
        equal(link, item.link)
        return measured
    end
    service.currentPersonalResult = function(_, comparison)
        return comparison == measured
    end

    local function step(event, ...)
        ctx.fire(event, ...)
        ctx.world.now = ctx.world.now + 1
        ctx.tick()
    end
    local function has(text)
        return view.body:GetText():find(text, 1, true) ~= nil
    end
    local function absent()
        assert(not has(item.name))
        equal(#view.result.cache, 0)
    end

    if view.slot ~= "NeckSlot" then radios(view.slotPicker).NeckSlot.click() end
    step("QUEST_LOG_UPDATE")
    absent()
    ready = true
    step("QUEST_LOG_UPDATE")
    absent()
    rewardData, usable = true, true
    step("QUEST_LOG_UPDATE") -- Only the other choice is visible.
    absent()
    choice, usable = 279859, false
    step("QUEST_LOG_UPDATE")
    absent()
    equal(itemReads, 0)

    usable = true
    step("QUEST_DATA_LOAD_RESULT", 94972, false)
    absent()
    step("QUEST_DATA_LOAD_RESULT", 94972, true)
    assert(has(item.name) and has(r.L.rewardTwilightQuest) and has(r.L.rewardSourceState.ready))
    local source = assert(view.result.cache[1].sources[1])
    equal(source.key, "quest:94972:279859")
    equal(source.state, "ready")
    local quest = assert(radios(view.picker).quest)
    quest.click()
    assert(quest.selected())
    measured.partial = true
    step("QUEST_LOG_UPDATE")
    absent()
    assert(has(r.L.rewardComparisonIncomplete))
    measured.partial = false
    step("QUEST_LOG_UPDATE")
    assert(has(item.name))
    active, ready = false, false
    step("QUEST_TURNED_IN", 94972, 0, 0)
    absent()
    assert(view.slot == "NeckSlot" and not view.picker.enabled)
    step("QUEST_DATA_LOAD_RESULT", 94972, true)
    absent()

    service.resolve, service.loadout = oldResolve, oldLoadout
    service.measure, service.currentPersonalResult = oldMeasure, oldCurrent
    env.C_QuestLog, env.HaveQuestRewardData = oldLog, oldRewardData
    env.GetNumQuestLogChoices, env.GetQuestLogChoiceInfo = oldCount, oldChoice
end

local function equipmentObservation(ctx)
    local r, equal = ctx.runtime, ctx.equal
    local reader = r.RewardEquipmentReader
    local oldPilot, oldRow = reader.pilotHead, ctx.player.equipment.HeadSlot
    reader.pilotHead = function(core, trace)
        -- The fixed, empty candidate set isolates observation from loot data.
        return reader.head(core, {}, trace)
    end
    local view = openEquipmentView(ctx)
    if view.slot ~= "HeadSlot" then
        local slots = radios(view.slotPicker)
        slots.HeadSlot.click()
    end
    local core = view.core
    local link = "|Hitem:11|h[Elmo sostitutivo]|h"
    local service = core.upgrades
    local oldResolve = service.resolve
    service.resolve = function(self, observed, ...)
        if observed == link then
            return { id=11, link=link, name="Elmo sostitutivo" }
        end
        return oldResolve(self, observed, ...)
    end
    local function step(row)
        ctx.player.equipment.HeadSlot = row
        ctx.fire("PLAYER_EQUIPMENT_CHANGED", 1, row ~= nil)
        ctx.world.now = ctx.world.now + 1
        ctx.tick()
    end
    local function shows(label)
        local text = view.body:GetText()
        assert(text:find(r.L.rewardCurrent:format(label), 1, true), text)
        assert(text:find(r.L.rewardNoConfirmed, 1, true), text)
        assert(not view.picker.enabled)
    end
    step({ id=11, link=link })
    assert(view.result and type(view.result.current)=="table", tostring(view.reason) .. " | " .. view.body:GetText() .. " | pending: " .. tostring(core.profiles.equipmentComparisonPending))
    shows(view.result.current.name)
    step(nil)
    equal(view.result.current, false)
    shows(r.L.rewardEmptySlot)
    step({id=11})
    equal(view.result, nil)
    equal(view.reason, "upgradeLoading")
    assert(core.profiles.equipmentComparisonPending)
    equal(view.body:GetText(), r.L.upgradeLoading)
    assert(not view.picker.enabled)
    assert(not view.body:GetText():find("Elmo sostitutivo", 1, true))
    ctx.player.equipment.HeadSlot.link = link
    ctx.fire("GET_ITEM_INFO_RECEIVED", 11, true)
    ctx.world.now = ctx.world.now + 1
    ctx.tick()
    assert(view.result and type(view.result.current)=="table")
    shows(view.result.current.name)
    reader.pilotHead = oldPilot
    service.resolve = oldResolve
    step(oldRow)
end

local function professions(ctx)
    local r, equal, env = ctx.runtime, ctx.equal, ctx.env
    local View = r.RewardRecipeMaterialsView
    local view = openView(r.L.rewardRecipeMaterials, View, ctx)
    local core = view.core
    local originalProfile = core.profiles.localProfile
    local originalItem, originalFaction = env.C_Item, env.UnitFactionGroup
    local originalOwner, originalRecipes = core.activities.professionOwner, core.activities.professionRecipes
    local member = assert(core.roster.members[core.character])
    local originalLevel = member.level
    local profile = { professions = { values = {
        { id=165, name="Leatherworking", rank=205, maximum=225 },
        { id=393, name="Skinning", rank=225, maximum=225 },
    } } }
    core.profiles.localProfile = function(self, owner)
        if owner == core.character then return profile end
        return originalProfile(self, owner)
    end
    core.activities.professionOwner = core.character
    local capture = { rank=205, maximum=225, recipes={{
        id=10507, item=8176, name="Nightscape Headband", difficulty="optimal",
        skillUpConfirmed=true, gates="clear", materials={
            {quantity=5,options={{id=4304}}}, {quantity=2,options={{id=4291}}},
        },
    }} }
    core.activities.professionRecipes = { [165] = capture }
    member.level = 41
    env.UnitFactionGroup = function(unit)
        if unit == "player" then return "Horde" end
        if originalFaction then return originalFaction(unit) end
    end
    local inView, reads, thick = false, 0, 3
    local item = {}
    for k,v in pairs(originalItem or {}) do item[k] = v end
    item.GetItemCount = function(id, bank, ...)
        if id == 4304 or id == 4291 then
            if inView then
                equal(bank, false)
                reads = reads + 1
            end
            if id == 4304 then return thick end
            return 1
        end
        local old = originalItem and originalItem.GetItemCount
        if old then return old(id, bank, ...) end
    end
    env.C_Item = item
    local refresh = View.refresh
    View.refresh = function(self, force)
        inView = self == view
        local value = refresh(self, force)
        inView = false
        return value
    end
    local function step()
        ctx.world.now = ctx.world.now + 1
        ctx.tick()
    end
    local function includes(text)
        return view.body:GetText():find(text, 1, true) ~= nil
    end
    ctx.fire("BAG_UPDATE_DELAYED")
    step()
    for _,tab in ipairs(view.tabs) do
        if tab.skillID == 165 and view.selectedSkill ~= 165 then
            tab.scripts.OnClick(tab)
        end
    end
    assert(includes("Thick Leather: 3/5") and includes("Silken Thread: 1/2"))
    assert(includes(r.L.rewardLeatherworkingThickFeralas))
    equal(view.capture, capture)
    local before, revision = reads, core.upgrades.bagRevision
    thick = nil
    ctx.fire("BAG_UPDATE_DELAYED")
    step()
    equal(core.upgrades.bagRevision, revision + 1)
    equal(view.capture, capture)
    equal(reads - before, 2)
    assert(includes("Silken Thread: 1/2") and includes(r.L.rewardProfessionStretchStockIncomplete))
    assert(not includes("Thick Leather:") and not includes(r.L.rewardLeatherworkingThickFeralas))
    before = reads
    step()
    equal(reads, before)
    View.refresh = refresh
    member.level = originalLevel
    env.C_Item, env.UnitFactionGroup = originalItem, originalFaction
    core.profiles.localProfile = originalProfile
    core.activities.professionOwner, core.activities.professionRecipes = originalOwner, originalRecipes
end

local function accessExperience(ctx)
    local r, equal, env = ctx.runtime, ctx.equal, ctx.env
    local oldLevel, oldFaction, oldLog, oldItems = env.UnitLevel, env.UnitFactionGroup, env.C_QuestLog, env.C_Item
    local level, faction, active, key, onyxia = 59, "Horde", true, 0, false
    env.UnitLevel = function() return level end
    env.UnitFactionGroup = function() return faction end
    local log, items = {}, {}
    for k,v in pairs(oldLog or {}) do log[k]=v end
    for k,v in pairs(oldItems or {}) do items[k]=v end
    log.IsOnQuest = function(id)
        if id==93680 then return active end
        if id==98325 then return onyxia end
        return false
    end
    log.ReadyForTurnIn = function() return false end
    items.GetItemCount = function(id, bank, ...)
        if id==277507 then
            equal(bank, false)
            return key
        end
        if id==16309 then return 0 end
        if oldItems and oldItems.GetItemCount then
            return oldItems.GetItemCount(id, bank, ...)
        end
    end
    env.C_QuestLog, env.C_Item = log, items
    local function step(event)
        ctx.fire(event)
        ctx.world.now = ctx.world.now + 1
        ctx.tick()
    end
    local function goal(page)
        for _,w in ipairs(ctx.widgets) do
            if w.rewardGoal==page and ctx.shown(w) then return w end
        end
    end
    local function includes(view,text)
        return view.body:GetText():find(text,1,true) ~= nil
    end
    step("QUEST_LOG_UPDATE")
    assert(not goal("rewardAccess") and goal("rewardExperience"))
    onyxia = true
    step("QUEST_LOG_UPDATE")
    assert(goal("rewardAccess"))
    onyxia = false
    step("QUEST_LOG_UPDATE")
    assert(not goal("rewardAccess"))
    local view = openView(r.L.rewardAccess, r.RewardAccessView, ctx)
    view.dalaran.scripts.OnClick(view.dalaran)
    assert(view.target=="dalaran" and ctx.shown(view.pane))
    assert(includes(view, r.L.accessDalaranGate) and includes(view, r.L.accessDalaranGateAlternatives))
    assert(includes(view, r.L.accessDalaranKeyMissing))
    assert(not includes(view, r.L.accessState.locked) and not includes(view, r.L.accessState.ready))
    local ongoing = r.L.accessActiveStep:format("Key to the City")
    local turnIn = r.L.accessTurnInStep:format("Key to the City")
    local last = r.L.accessDalaranLastQuest:format("Key to the City")
    assert(includes(view, ongoing) and not includes(view, turnIn))
    active = nil
    step("QUEST_LOG_UPDATE")
    assert(includes(view, last) and not includes(view, ongoing) and not includes(view, turnIn))
    active = false
    step("QUEST_LOG_UPDATE")
    assert(not includes(view, last))
    active = true
    step("QUEST_LOG_UPDATE")
    assert(includes(view, ongoing))
    key = 1
    step("BAG_UPDATE_DELAYED")
    assert(includes(view, r.L.accessDalaranKeyFound) and includes(view, r.L.accessDalaranGate))
    key = nil
    step("BAG_UPDATE_DELAYED")
    assert(includes(view, r.L.accessDalaranKeyUnknown) and not includes(view, r.L.accessDalaranKeyMissing))
    ctx.overview.scripts.OnClick(ctx.overview)
    assert(not goal("rewardAccess") and goal("rewardExperience"))
    level = 60
    step("PLAYER_LEVEL_UP")
    assert(not goal("rewardExperience"))
    assert(ctx.activeControl(r.L.rewardAccess) and ctx.activeControl(r.L.rewardExperience))
    assert(goal("rewardEquipment") and goal("rewardRecipeMaterials"))
    env.UnitLevel, env.UnitFactionGroup, env.C_QuestLog, env.C_Item = oldLevel, oldFaction, oldLog, oldItems
    step("QUEST_LOG_UPDATE")
end

if action == "access-experience" then
    return accessExperience
end

if action == "neck-quest" then
    return neckQuest
end

if action == "equipment-active-hands" then
    return activeHands
end

if action == "equipment-observation" then
    return equipmentObservation
end

if action == "equipment" then
    return equipment
end
assert(action == "professions")
return professions
