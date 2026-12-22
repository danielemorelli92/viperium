return function(runtime, ui, world, fire, tick)
    assert(type(world.now) == "number" and type(fire) == "function" and type(tick) == "function")
    local core, S = ui.core, runtime.UpgradeSuggestions
    local service, reader = core.upgrades, runtime.RewardEquipmentReader
    assert(runtime.debugBuild and runtime.DebugLog and core:ready() and core:verified())
    assert(not core.profiles.equipmentComparisonPending, "fixture requires committed equipment")
    assert(ui.frame and not ui.upgrades, "use a fresh Main fixture before opening upgrades")
    local log = runtime.DebugLog
    local function contains(text, token)
        assert(text:find(token, 1, true), "missing: " .. token)
    end
    local function slotLine(text, slot)
        return assert(text:match("PM " .. slot .. " | [^\n]+"), "missing slot " .. slot)
    end
    local function navigate(page)
        local tab = assert(ui.tabs[page])
        tab.scripts.OnClick(tab)
        assert(ui.page == page)
    end
    local calls = { loadout = 0, resolve = 0, measure = 0, legacy = 0, native = 0, read = 0, record = 0 }
    local sectionCalls, sectionDepth = 0, 0
    local costKeys = { "loadout", "resolve", "measure", "native", "read", "record" }
    local restore = {}
    local function swap(object, key, value)
        local old = rawget(object, key)
        restore[#restore + 1] = function()
            object[key] = old
        end
        object[key] = value
    end
    local legacyReportPrefix
    local function capture()
        local legacyBefore, sectionBefore = calls.legacy, sectionCalls
        local button = assert(ui.equipCheckButton)
        assert(button:IsShown())
        button.scripts.OnClick(button)
        assert(log.window and log.window:IsShown() and log.edit)
        assert(calls.legacy == legacyBefore + 1, "expected exactly one legacy check")
        assert(sectionCalls == sectionBefore + 1, "expected exactly one Per me section")
        local text = assert(log.edit:GetText())
        local marker = "\nEquipaggiamento · Per me\n"
        local boundary = assert(text:find(marker, 1, true))
        assert(not text:find(marker, boundary + #marker, true), "duplicate Per me section")
        local legacy, personal = text:sub(1, boundary - 1), text:sub(boundary + 1)
        -- The 2.31 line appends the farming and local test summaries after
        -- this section; they are checked elsewhere.
        local farming = assert(personal:find("\nFARMING | ", 1, true), "missing farming section")
        assert(personal:find("\nCOLLAUDO_LOCALE | ", farming, true), "missing local test summary")
        personal = personal:sub(1, farming - 1)
        contains(legacy, "Diagnostica locale | Viperium ")
        contains(legacy, "Equip ShoulderSlot |")
        contains(legacy, "Equip NeckSlot |")
        contains(legacy, "PROF_SKILL 165 |")
        contains(legacy, "PROF_SKILL 393 |")
        contains(legacy, "PROF_RECIPES 165 |")
        assert(
            legacy:sub(1, #legacyReportPrefix) == legacyReportPrefix,
            "legacy output changed during export"
        )
        return personal
    end
    local function assertSlots(text, absent)
        local count = 0
        for _ in text:gmatch("\nPM [^\n]+") do
            count = count + 1
        end
        assert(count == #S.pilotSlots and count == 17, "expected exactly seventeen pilot slots")
        for _, slot in ipairs(S.pilotSlots) do
            local line = slotLine(text, slot)
            if absent then
                assert(line == "PM " .. slot .. " | not_captured")
            end
        end
    end
    local function assertPrivate(text)
        for _, secret in ipairs({
            "EQUIPPED_PRIVATE_SENTINEL",
            "CANDIDATE_PRIVATE_SENTINEL",
            "PROFILE_PRIVATE_SENTINEL",
            "PRIVATE_REASON_SENTINEL",
            "OWNER_PRIVATE_SENTINEL",
            "987654321",
            "987654322",
            "987654323",
            "profileID=",
            "configID=",
            "config=",
            " | id=",
            "item:",
        }) do
            assert(not text:find(secret, 1, true), "leaked: " .. secret)
        end
        for i = 1, #S.pilotSlots do
            for _, base in ipairs({ 900000, 910000 }) do
                assert(not text:find(tostring(base + i), 1, true), "leaked item ID")
            end
        end
    end
    local oldResolve, oldMeasure = service.resolve, service.measure
    local types = {
        HandsSlot = "INVTYPE_HAND",
        BackSlot = "INVTYPE_CLOAK",
        NeckSlot = "INVTYPE_NECK",
        HeadSlot = "INVTYPE_HEAD",
        ShoulderSlot = "INVTYPE_SHOULDER",
        WristSlot = "INVTYPE_WRIST",
        ChestSlot = "INVTYPE_CHEST",
        WaistSlot = "INVTYPE_WAIST",
        LegsSlot = "INVTYPE_LEGS",
        FeetSlot = "INVTYPE_FEET",
        Finger0Slot = "INVTYPE_FINGER",
        Finger1Slot = "INVTYPE_FINGER",
        Trinket0Slot = "INVTYPE_TRINKET",
        Trinket1Slot = "INVTYPE_TRINKET",
        MainHandSlot = "INVTYPE_WEAPONMAINHAND",
        SecondaryHandSlot = "INVTYPE_WEAPONOFFHAND",
        RangedSlot = "INVTYPE_RANGED",
    }
    local items, slots, equipment, candidates = {}, {}, {}, {}
    local source = { key = "fixture:quest", kind = "quest", state = "ready" }
    for i, slot in ipairs(S.pilotSlots) do
        local id = 900000 + i
        local link = "item:" .. id .. ":0"
        items[id] = {
            id = id,
            name = "CANDIDATE_PRIVATE_SENTINEL",
            link = link,
            identity = link,
            invType = types[slot],
        }
        slots[id] = slot
        candidates[slot] = { id = id, sources = { source } }
        equipment[slot] =
            { id = 910000 + i, name = "EQUIPPED_PRIVATE_SENTINEL", link = "item:" .. (910000 + i) .. ":0" }
    end
    equipment.WristSlot = false
    equipment.FeetSlot = nil
    local function entry(slot)
        local candidate = candidates[slot]
        if slot == "HeadSlot" then
            return { candidate, candidate }
        end
        return { candidate }
    end
    local function idOf(input)
        return tonumber(input) or type(input) == "string" and tonumber(input:match("item:(%d+)"))
    end
    local ok, err = pcall(function()
        local originalLegacy = runtime.RewardEquipmentView.appendEquipmentChecks
        swap(runtime.RewardEquipmentView, "appendEquipmentChecks", function(coreArg, lines)
            calls.legacy = calls.legacy + 1
            originalLegacy(coreArg, lines)
            legacyReportPrefix = table.concat(lines, "\n")
        end)
        local function guardSection(object, key)
            local original = assert(object[key])
            swap(object, key, function(...)
                local outer = sectionDepth == 0
                local before = {}
                if outer then
                    sectionCalls = sectionCalls + 1
                    for _, cost in ipairs(costKeys) do
                        before[cost] = calls[cost]
                    end
                end
                sectionDepth = sectionDepth + 1
                original(...)
                sectionDepth = sectionDepth - 1
                if outer then
                    for _, cost in ipairs(costKeys) do
                        assert(calls[cost] == before[cost], "Per me diagnostic cost: " .. cost)
                    end
                end
            end)
        end
        guardSection(runtime.UpgradeView, "appendPersonalDiagnostic")
        guardSection(S, "appendPilotDiagnostic")
        local empty = { bags = { containers = {} }, bank = { containers = {} } }
        local private, identity = core.private, assert(core.identity)
        assert(identity.guid == core.character and runtime.isGUID(core.character))
        assert(runtime.isInteger(identity.region, 1, 100))
        local settings = assert(private.settings)
        local records = {}
        for k, v in pairs(settings.privateCharacters or {}) do
            records[k] = v
        end
        local recordKey = ("%d:%s"):format(identity.region, core.character)
        records[recordKey] = empty
        swap(settings, "privateCharacters", records)
        swap(private, "sessionRecord", empty)
        swap(private, "due", {})
        swap(private, "bankOpen", false)
        local originalRecord = private.record
        swap(private, "record", function(self, ...)
            calls.record = calls.record + 1
            return originalRecord(self, ...)
        end)
        assert(private:record() == empty, "fixture identity must bind to actual private map")
        local originalRead = core.platform.read
        swap(core.platform, "read", function(self, ...)
            calls.read = calls.read + 1
            return originalRead(self, ...)
        end)
        local originalProfile = core.profiles.localProfile
        local profile = assert(originalProfile(core.profiles, core.character))
        local observedProfile, profileEquipment = {}, {}
        for k, v in pairs(profile) do
            observedProfile[k] = v
        end
        for k, v in pairs(profile.equipment or {}) do
            profileEquipment[k] = v
        end
        profileEquipment.HeadSlot =
            { id = 987654322, name = "PROFILE_PRIVATE_SENTINEL", link = "item:987654322:0" }
        observedProfile.equipment = profileEquipment
        swap(core.profiles, "localProfile", function(self, owner, ...)
            if owner == core.character then
                return observedProfile
            end
            return originalProfile(self, owner, ...)
        end)
        swap(core.activities, "snapshot", function()
            return nil, false
        end)
        swap(core.gearOffers, "options", function()
            return { rows = {} }
        end)
        swap(service, "offersChunk", function()
            return nil, {}, 0
        end)
        local api = core.platform.api
        local function countNative(object, key)
            if object and type(object[key]) == "function" then
                local original = object[key]
                swap(object, key, function(...)
                    calls.native = calls.native + 1
                    return original(...)
                end)
            end
        end
        for _, key in ipairs({ "GetInventoryItemID", "GetInventoryItemLink" }) do
            countNative(api, key)
        end
        for _, key in ipairs({
            "GetItemInfo",
            "GetItemStats",
            "GetItemUniquenessByID",
            "RequestLoadItemDataByID",
        }) do
            countNative(api.C_Item, key)
        end
        countNative(api.C_TooltipInfo, "GetHyperlink")
        countNative(api.C_PlayerInfo, "CanUseItem")
        countNative(api.C_PaperDollInfo, "GetInventorySlotInfo")
        swap(service, "loadout", function()
            calls.loadout = calls.loadout + 1
            return {
                equipment = equipment,
                own = true,
                level = core.roster.members[core.character].level,
                pendingEquippedLinks = 1,
                context = {
                    buildStatus = "committed",
                    inferred = false,
                    modelKind = "specific",
                    buildIdentity = {
                        classID = 11,
                        specialization = 1,
                        group = 987654323,
                        configID = 987654321,
                        owner = "OWNER_PRIVATE_SENTINEL",
                    },
                },
            }
        end)
        swap(reader, "headCandidates", function()
            return entry("HeadSlot")
        end)
        swap(reader, "neckCandidates", function()
            return entry("NeckSlot")
        end)
        swap(reader, "shoulderCandidates", function()
            return entry("ShoulderSlot")
        end)
        swap(reader, "catalogueCandidate", function(slot)
            return candidates[slot].id, types[slot], { source }
        end)
        swap(service, "resolve", function(self, input, ...)
            calls.resolve = calls.resolve + 1
            local item = items[idOf(input)]
            if item then
                return item
            end
            return oldResolve(self, input, ...)
        end)
        swap(service, "measure", function(self, input, loadout, ...)
            calls.measure = calls.measure + 1
            local id = idOf(input)
            local item, slot = items[id], slots[id]
            if not item then
                return oldMeasure(self, input, loadout, ...)
            end
            if slot == "HandsSlot" then
                return nil, "upgradeLoading"
            end
            if slot == "BackSlot" then
                return nil
            end
            if slot == "ShoulderSlot" then
                return nil, "upgradeNotComparable"
            end
            local reasons = slot == "HeadSlot"
                    and {
                        "setIdentityUnverified:candidate",
                        "setIdentityUnverified:candidate",
                        "setIdentityUnverified:HeadSlot",
                        "statProjectionPartial:candidate",
                        "enchantInclusionUnverified:HeadSlot",
                        "itemPartial:HeadSlot",
                        "enchantInclusionUnverified:PRIVATE_REASON_SENTINEL",
                        "PRIVATE_REASON_SENTINEL:secret",
                    }
                or slot == "NeckSlot" and { "genericInputsInferredOrIncomplete" }
                or nil
            local complete = slot == "ChestSlot"
            if complete then
                reasons = { "modelNotCalibrated", "modelInferred" }
            end
            return {
                item = item,
                slot = slot,
                comparisonMetric = "score",
                delta = complete and 0 or 10,
                replace = { slot },
                equipped = { [slot] = loadout.equipment[slot] },
                personalOwner = core.character,
                personalRevision = service.personalRevision or 0,
                dataConfidence = complete and "observed" or "partial",
                partial = not complete,
                unknownReasons = reasons,
            },
                "upgradeNotComparable"
        end)
        navigate("diagnostics")
        local text = capture()
        local window = log.window
        local absent = { "Equipaggiamento · Per me", "snapshot=not_captured" }
        for _, slot in ipairs(S.pilotSlots) do
            absent[#absent + 1] = "PM " .. slot .. " | not_captured"
        end
        assert(text == table.concat(absent, "\n"), "unexpected absent-cache section")
        assertSlots(text, true)
        assertPrivate(text)
        navigate("upgrades")
        local view = assert(ui.upgrades)
        assert(view.screen == "personal")
        for _ = 1, 64 do
            if
                view.inventory
                and not view.inventory.worker
                and view.pilotProjection
                and view.pilotProjection.diagnostic
            then
                break
            end
            view:read()
            view:refreshList()
        end
        assert(view.inventory and not view.inventory.worker)
        assert(view.pilotProjection and #view.pilotProjection.pages >= 2)
        assert(view.page == 1, "fixture must not visit later pages")
        local L, W = runtime.L, runtime.Widgets
        local function expectedHeading(slot, name)
            return L.upgradePilotCurrent:format(L.equipmentSlots[slot], W.display(name))
                .. " · "
                .. L.rewardComparisonIncomplete
        end
        local headHeading = expectedHeading("HeadSlot", equipment.HeadSlot.name)
        local visibleHead = false
        for _, row in ipairs(view.rows) do
            if row.heading:IsShown() and row.heading:GetText() == headHeading then
                assert(not row.control:IsShown() and not row.action:IsShown())
                visibleHead = true
            end
        end
        assert(visibleHead, "known equipped heading must be visible without an option")
        local expected = {
            [expectedHeading("HeadSlot", equipment.HeadSlot.name)] = false,
            [expectedHeading("WristSlot", L.rewardEmptySlot)] = false,
            [expectedHeading("FeetSlot", L.rewardUnknownItem)] = false,
        }
        for _, page in ipairs(view.pilotProjection.pages) do
            for _, row in ipairs(page) do
                if row.section and expected[row.section] ~= nil then
                    expected[row.section] = true
                end
            end
        end
        for heading, found in pairs(expected) do
            assert(found, "missing heading: " .. heading)
        end
        navigate("diagnostics")
        text = capture()
        assert(log.window == window, "copy window not reused")
        contains(text, "snapshot=captured")
        contains(text, "inventory=current")
        contains(text, "inferred=false")
        contains(text, "pendingEquippedLinks=1")
        contains(text, "pages=" .. #view.pilotProjection.pages)
        assertSlots(text, false)
        assertPrivate(text)
        local head = slotLine(text, "HeadSlot")
        contains(head, "equipped=known | catalogue=present")
        contains(head, "group=rewardComparisonIncomplete | currentUI=shown_no_options")
        contains(
            head,
            "total=1 | attempted=1 | reused=0 | evaluated=1 | discarded=0 | positive=0 | incomplete=1"
        )
        local headGroup = assert(view.inventory.rows.pilot.HeadSlot)
        assert(
            headGroup.diagnosticSeen == nil and headGroup.diagnostic == nil,
            "diagnostic dedup keys must not survive publication"
        )
        contains(head, "setIdentityUnverified=1")
        assert(not head:find("setIdentityUnverified=2", 1, true))
        contains(
            head,
            "resultPresent=1 | noResult=0 | notCompared=0 | noResultReasons=not_applicable | noResultReasonMissing=0"
        )
        contains(
            head,
            "candidateReasons=setIdentityUnverified=1,statProjectionPartial=1 | equippedReasons=setIdentityUnverified=1,enchantInclusionUnverified=1,itemPartial=1 | unattributedReasons=enchantInclusionUnverified=1"
        )
        assert(not head:find("upgradeNotComparable", 1, true), "success return label is not a failure")
        local chest = slotLine(text, "ChestSlot")
        contains(chest, "evaluated=1 | discarded=1 | positive=0 | incomplete=0")
        contains(chest, "resultPresent=1 | noResult=0 | notCompared=0")
        contains(
            chest,
            "candidateReasons=none_recorded | equippedReasons=none_recorded | unattributedReasons=none_recorded"
        )
        assert(not chest:find("upgradeNotComparable", 1, true))
        local shoulder = slotLine(text, "ShoulderSlot")
        contains(
            shoulder,
            "resultPresent=0 | noResult=1 | notCompared=0 | noResultReasons=upgradeNotComparable=1 | noResultReasonMissing=0"
        )
        contains(
            shoulder,
            "candidateReasons=not_captured | equippedReasons=not_captured | unattributedReasons=not_captured"
        )
        contains(slotLine(text, "HandsSlot"), "noResultReasons=upgradeLoading=1")
        contains(
            slotLine(text, "BackSlot"),
            "noResult=1 | notCompared=0 | noResultReasons=not_captured | noResultReasonMissing=1"
        )
        contains(slotLine(text, "FeetSlot"), "resultPresent=0 | noResult=0 | notCompared=1")
        contains(slotLine(text, "NeckSlot"), "genericInputsInferredOrIncomplete=1")
        contains(slotLine(text, "HandsSlot"), "upgradeLoading=1")
        contains(slotLine(text, "BackSlot"), "evaluated=0")
        contains(slotLine(text, "BackSlot"), "evidence=not_captured | reasons=not_captured")
        contains(slotLine(text, "WristSlot"), "equipped=empty")
        contains(slotLine(text, "FeetSlot"), "equipped=unknown")
        contains(slotLine(text, "FeetSlot"), "equippedMissing=1")
        local scan = assert(view.inventory)
        local previousBank = empty.bank
        assert(scan.diagnosticInventoryBound and scan.bank == previousBank and scan.bags == empty.bags)
        local revisions = { "revision", "personalRevision", "loadoutRevision", "bagRevision" }
        local before = {}
        for _, key in ipairs(revisions) do
            before[key] = service[key]
        end
        fire("BANKFRAME_OPENED")
        fire("PLAYERBANKSLOTS_CHANGED")
        world.now = world.now + 1
        tick()
        assert(
            type(empty.bank) == "table" and empty.bank ~= previousBank,
            "fixture must publish a new observed bank snapshot through Main/Private:tick"
        )
        assert(
            view.inventory == scan and scan.bank == previousBank,
            "diagnostic must still refer to the old scan"
        )
        for _, key in ipairs(revisions) do
            assert(service[key] == before[key], "unexpected comparator revision change: " .. key)
        end
        assert(
            S.activePilotCurrent(service, scan, observedProfile, true),
            "fixture must isolate inventory freshness from the pre-R2 checks"
        )
        text = capture()
        assert(log.window == window)
        contains(text, "snapshot=stale")
        contains(text, "inventory=changed")
        assertSlots(text, true)
        assertPrivate(text)
        assert(not text:find("setIdentityUnverified=1", 1, true))
        assert(not text:find("pendingEquippedLinks=", 1, true))
        for _, key in ipairs(revisions) do
            assert(service[key] == before[key], "export changed comparator revision: " .. key)
        end
        navigate("upgrades")
        for _ = 1, 64 do
            if
                view.inventory ~= scan
                and view.inventory
                and not view.inventory.worker
                and view.pilotProjection
                and view.pilotProjection.diagnostic
            then
                break
            end
            view:read()
            view:refreshList()
        end
        assert(view.inventory ~= scan and view.inventory.bank == empty.bank and not view.inventory.worker)
        navigate("diagnostics")
        local fresh = assert(view.inventory)
        text = capture()
        contains(text, "snapshot=captured")
        contains(text, "inventory=current")
        local freshRevisions = {}
        for _, key in ipairs(revisions) do
            freshRevisions[key] = service[key]
        end
        local replacement = { bags = empty.bags, bank = empty.bank }
        records[recordKey] = replacement
        assert(private.sessionRecord == empty and private:record() == replacement)
        assert(view.inventory == fresh and fresh.bags == replacement.bags and fresh.bank == replacement.bank)
        text = capture()
        contains(text, "snapshot=stale")
        contains(text, "inventory=changed")
        assertSlots(text, true)
        assertPrivate(text)
        for _, key in ipairs(revisions) do
            assert(service[key] == freshRevisions[key])
        end
        private.sessionRecord = replacement
        text = capture()
        contains(text, "snapshot=stale")
        contains(text, "inventory=changed")
        assertSlots(text, true)
        assertPrivate(text)
        records[recordKey] = nil
        text = capture()
        contains(text, "snapshot=not_captured")
        contains(text, "inventory=not_captured")
        assertSlots(text, true)
        assertPrivate(text)
        records[recordKey] = empty
        private.sessionRecord = empty
        service:dirty(true)
        text = capture()
        contains(text, "snapshot=stale")
        contains(text, "inventory=current")
        assertSlots(text, true)
        assertPrivate(text)
        assert(not text:find("setIdentityUnverified=1", 1, true))
        assert(not text:find("pendingEquippedLinks=", 1, true))
    end)
    for i = #restore, 1, -1 do
        restore[i]()
    end
    if ui.upgrades then
        local view = ui.upgrades
        view.inventory, view.personalProjection, view.pilotProjection = nil, nil, nil
        view.lastRevision = nil
        service.inventoryItemObservation = nil
    end
    if not ok then
        error(err, 0)
    end
end
