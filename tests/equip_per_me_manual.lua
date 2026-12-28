return function(runtime, ui, fire)
    local core, U, S = ui.core, runtime.Upgrade, runtime.UpgradeSuggestions
    local L, service, profiles = runtime.L, core.upgrades, core.profiles
    local reader, native = runtime.RewardEquipmentReader, runtime.UpgradeReader
    local member = assert(core.roster.members[core.character])
    local view = assert(ui.upgrades, "run after equip_per_me_r2")
    local catalogueItem
    local restore = {}
    local function swap(object, key, value)
        local old = rawget(object, key)
        restore[#restore + 1] = function()
            object[key] = old
        end
        object[key] = value
    end
    local function preserve(object, keys)
        for _, key in ipairs(keys) do
            swap(object, key, rawget(object, key))
        end
    end
    local function navigate()
        local tab = assert(ui.tabs.upgrades)
        tab.scripts.OnClick(tab)
        assert(ui.page == "upgrades" and ui.upgrades == view and view.screen == "personal")
        assert(view:onBoard(), "the menu opens the worn pieces")
        -- These checks read the rows of the full list.
        view:showLists()
    end
    local function menu()
        local rows, titles = {}, {}
        local widget = assert(view.pilotBuildMenu)
        widget.menuGenerator(widget, {
            CreateTitle = function(_, label)
                titles[label] = true
            end,
            CreateRadio = function(_, label, selected, choose, value)
                assert(not rows[value], "duplicate profile")
                rows[value] = {
                    label = label,
                    selected = function()
                        return selected(value)
                    end,
                    click = function()
                        choose(value)
                    end,
                }
            end,
        })
        return rows, titles
    end
    local function drain()
        for _ = 1, 64 do
            if view.inventory and not view.inventory.worker and view.personalProjection then
                break
            end
            view:read()
            view:refreshList()
        end
        assert(
            view.inventory and not view.inventory.worker and view.inventory.rows and view.personalProjection
        )
        view:refresh()
    end
    local function ownedResult(id)
        for _, row in ipairs(view.personalProjection.owned) do
            if row.id == id then
                return assert(row.comparison)
            end
        end
        error("missing owned manual estimate")
    end
    local function catalogueResult(id)
        local group = assert(view.inventory.rows.pilot and view.inventory.rows.pilot.NeckSlot)
        for _, row in ipairs(group.cache) do
            if row.comparison and row.comparison.item.id == id then
                return row.comparison
            end
        end
        error("automatic catalogue result missing")
    end
    local function checkVisibleResult(result)
        local pages = view.pilotProjection and view.pilotProjection.pages or view.personalProjection.pages
        for _, page in ipairs(pages) do
            for _, row in ipairs(page) do
                if not row.section and (row.comparisonResult or row.comparison) == result then
                    return
                end
            end
        end
        error("manual estimate not projected by the real Per me UI")
    end
    -- A profile chosen by hand scores the catalogue as the automatic build
    -- does, with its own estimates: no automatic row, no activity route.
    local function manualCatalogueResult(id, selection)
        local group = assert(view.inventory.rows.pilot and view.inventory.rows.pilot.NeckSlot)
        for _, row in ipairs(group.cache) do
            if row.comparison and row.comparison.item.id == id then
                assert(S.manualEstimate(service, row.comparison, selection))
                return row.comparison
            end
        end
        error("manual catalogue estimate missing")
    end
    -- The other sources of the automatic build, scored for the profile:
    -- a journal quest reward, an artisan offer and a guild listing.
    local function acquireResult(kind, id, selection)
        for _, row in ipairs(view.personalProjection.acquire) do
            local result = row.comparisonResult or row.comparison
            if row.kind == kind and row.id == id then
                assert(S.manualEstimate(service, result, selection), kind .. " row is not a manual estimate")
                return result
            end
        end
        error("manual " .. kind .. " estimate missing")
    end
    local function assertManualIsolation()
        local rows = assert(view.inventory.rows)
        assert(#rows == 0 and type(rows.manualEstimates) == "table" and type(rows.manualAcquire) == "table")
        assert(not view.personalProjection.sourceGroups)
        assert(not rows.equipment and not rows.roles and not rows.pilotDiagnostic)
        local estimate = manualCatalogueResult(catalogueItem.id, view.manualSelection)
        checkVisibleResult(estimate)
    end
    local ok, err = pcall(function()
        -- Reuse a real source record from the catalogue; only item stats are synthetic.
        local catalogueFixture
        for _, candidate in ipairs(reader.neckCandidates(core) or {}) do
            if candidate.sources and #candidate.sources > 0 then
                catalogueFixture = candidate
                break
            end
        end
        assert(catalogueFixture, "fixture requires an existing Neck catalogue source")
        local catalogueSources = {}
        for _, source in ipairs(catalogueFixture.sources) do
            local copy = {}
            for k, v in pairs(source) do
                copy[k] = v
            end
            catalogueSources[#catalogueSources + 1] = copy
        end
        swap(member, "classID", runtime.DruidUpgrade.classID)
        preserve(service, {
            "revision",
            "personalRevision",
            "loadoutRevision",
            "bagRevision",
            "temporaryCache",
            "ratingLevel",
            "ratingFactors",
            "inventoryItemObservation",
            "budget",
            "items",
            "itemAliases",
            "cachedCount",
        })
        preserve(profiles, {
            "buildSnapshot",
            "buildStatus",
            "buildTransition",
            "equipmentComparisonPending",
            "due",
            "started",
            "announcementAt",
        })
        profiles.started, profiles.due, profiles.equipmentComparisonPending = true, {}, nil
        local at = assert(core.platform:serverTime())
        local A = { values = {}, group = 1, configID = 101, observedAt = at }
        local B = { values = {}, group = 2, configID = 102, observedAt = at }
        local combatA = {
            role = "TANK",
            primary = 2,
            skills = { sentinel = 1 },
            armor = { sentinel = 2 },
            observedAt = at,
        }
        local combatB = {
            role = "DAMAGER",
            primary = 2,
            skills = { sentinel = 3 },
            armor = { sentinel = 4 },
            observedAt = at,
        }
        local profile = { equipment = { NeckSlot = { id = false, observedAt = at } } }
        local function commit(talents, combat)
            profile.talents, profile.combat = talents, combat
            profiles.buildSnapshot, profiles.buildStatus, profiles.buildTransition =
                { talents = talents, combat = combat }, "committed", nil
            service:dirty(true)
        end
        -- Stub only the already-recognized active talent evidence, not the weights,
        -- registry, context construction, service, canonical comparator or projection.
        local scale = runtime.DruidUpgrade.scale
        swap(runtime.DruidUpgrade, "scale", function(role, talents, mode)
            if talents == A.values or talents == B.values then
                return "feralCat"
            end
            return scale(role, talents, mode)
        end)
        local originalProfile = profiles.localProfile
        swap(profiles, "localProfile", function(self, guid, ...)
            if guid == core.character then
                return profile
            end
            return originalProfile(self, guid, ...)
        end)
        local bear = assert(
            U.manualContext(member, "model:feralBear"),
            "real Bear model needs a zero-observed-rank context"
        )
        local cat = assert(
            U.manualContext(member, "model:feralCat"),
            "real Cat model needs a zero-observed-rank context"
        )
        assert(not U.manualContext(member, "model:retribution"))
        local stats = {
            stamina = 10,
            agility = 7,
            strength = 5,
            intellect = 3,
            spirit = 19,
            armor = 11,
            attackPower = 13,
            feralAttackPower = 17,
        }
        local function expected(context)
            local sum = 0
            for key, value in pairs(stats) do
                sum = sum + value * (context.weights[key] or 0)
            end
            return sum
        end
        if math.abs(expected(bear) - expected(cat)) < 1e-8 then
            for key in pairs(stats) do
                if (bear.weights[key] or 0) ~= (cat.weights[key] or 0) then
                    stats[key] = stats[key] + 1
                    break
                end
            end
        end
        local deltaA, deltaB = expected(bear), expected(cat)
        assert(
            deltaA > 0 and deltaB > 0 and math.abs(deltaA - deltaB) > 1e-8,
            "flat-stat fixture must distinguish real models"
        )
        local function item(id)
            local link = "item:" .. id .. ":0:0:0:0:0:0:0"
            local parsedID, identity = runtime.Order.item(link)
            assert(parsedID == id and identity, "fixture requires an exact variant")
            local data = {}
            for key, value in pairs(stats) do
                data[key] = { state = "known", value = value, unit = "points" }
            end
            return {
                id = id,
                name = "Manual fixture " .. id,
                identity = identity,
                link = link,
                invType = "INVTYPE_NECK",
                minLevel = 1,
                itemLevel = 10,
                stats = stats,
                statData = data,
                metadata = { set = { state = "known" } },
                permanentEnchant = { state = "known", value = 0 },
                unique = false,
                partial = false,
                partialStats = false,
            }
        end
        local bagItem = item(900501)
        catalogueItem = item(catalogueFixture.id)
        assert(bagItem.id ~= catalogueItem.id)
        local questItem, offerItem, guildItem = item(900503), item(900504), item(900505)
        offerItem.transferable = true
        local items = {
            [bagItem.id] = bagItem,
            [catalogueItem.id] = catalogueItem,
            [questItem.id] = questItem,
            [offerItem.id] = offerItem,
            [guildItem.id] = guildItem,
        }
        swap(service, "resolve", function(_, input)
            local id = tonumber(input) or type(input) == "string" and tonumber(input:match("item:(%d+)"))
            return items[id], "upgradeNotComparable"
        end)
        swap(native, "player", function()
            return true, { state = "known", value = true }
        end)
        local record = {
            bags = {
                observedAt = at,
                containers = {
                    {
                        slots = {
                            { id = bagItem.id, link = bagItem.link },
                        },
                    },
                },
            },
            bank = { observedAt = at, containers = {} },
        }
        swap(core.private, "record", function()
            return record
        end)
        -- The piece in the bags is worth as much as the one of the catalogue:
        -- here both are compared with the worn one (tests/owned_gear.lua).
        swap(runtime.OwnedGear, "best", function(_, loadout)
            return loadout
        end)
        swap(reader, "headCandidates", function()
            return nil
        end)
        swap(reader, "shoulderCandidates", function()
            return nil
        end)
        swap(reader, "catalogueCandidate", function()
            return nil
        end)
        local catalogueReads, cacheCalls = 0, 0
        swap(reader, "neckCandidates", function()
            catalogueReads = catalogueReads + 1
            return { { id = catalogueItem.id, sources = catalogueSources } }
        end)
        local realCache = runtime.RewardEquipment.buildCache
        swap(runtime.RewardEquipment, "buildCache", function(...)
            cacheCalls = cacheCalls + 1
            return realCache(...)
        end)
        local activityReads, offerReads, gearReads = 0, 0, 0
        local questRow = {
            id = 990001,
            name = "Manual fixture quest",
            kind = "quest",
            rewards = { choice = { questItem.id } },
        }
        local activityResult = { quests = {}, dungeons = {}, rewardQuests = { questRow } }
        swap(core.activities, "result", nil)
        swap(core.activities, "snapshot", function(self)
            activityReads = activityReads + 1
            -- The automatic build saw no gain in the quest: it is listed in
            -- rewardQuests only.
            self.result = activityResult
            return activityResult, false
        end)
        -- An artisan with one eligible recipe and a guild listing, both
        -- from another member of the roster.
        local other
        for guid in pairs(core.roster.members) do
            if guid ~= core.character then
                other = guid
                break
            end
        end
        assert(other, "fixture requires another roster member")
        local artisanProfile = {
            recipes = {
                [164] = {
                    values = {
                        [990002] = {
                            name = "Manual fixture recipe",
                            output = {
                                item = offerItem.id,
                                minimum = 1,
                                maximum = 1,
                                requirementsKnown = true,
                            },
                        },
                    },
                },
            },
        }
        swap(core, "visibleMembers", function()
            return { core.roster.members[other] }
        end)
        swap(core.crafting, "isArtisan", function(_, guid)
            return guid == other
        end)
        swap(core.crafting, "eligible", function(_, guid)
            return guid == other
        end)
        local memberProfile = profiles.memberProfile
        swap(profiles, "memberProfile", function(self, guid, ...)
            if guid == other then
                return artisanProfile
            end
            return memberProfile(self, guid, ...)
        end)
        local listing =
            { owner = other, id = guildItem.id, variant = guildItem.link, state = "A", expires = at + 3600 }
        local listings = { listing }
        swap(core.gearOffers, "outbox", core.gearOffers.outbox or {})
        swap(core.gearOffers, "list", function()
            return listings
        end)
        swap(core.activities, "invalidate", function() end)
        swap(service, "offersChunk", function()
            offerReads = offerReads + 1
            return nil, {}, 0
        end)
        swap(core.gearOffers, "options", function()
            gearReads = gearReads + 1
            return { rows = {} }
        end)
        swap(service, "requestRecipients", function() end)
        local api = core.platform.api
        local mutations, inactiveReads, activeInputs = 0, 0, 0
        local function forbidden(object, key, which)
            if not object then
                return
            end
            swap(object, key, function()
                if which == "mutation" then
                    mutations = mutations + 1
                else
                    inactiveReads = inactiveReads + 1
                end
                error("unexpected native call: " .. key)
            end)
        end
        for _, key in ipairs({ "SetActiveSpecGroup", "SetSpecialization", "LearnTalent", "LearnTalents" }) do
            forbidden(api, key, "mutation")
        end
        for _, key in ipairs({ "SetActiveSpecGroup", "SetSpecialization" }) do
            forbidden(api.C_SpecializationInfo, key, "mutation")
        end
        for _, key in ipairs({
            "PurchaseRank",
            "RefundRank",
            "SetSelection",
            "CommitConfig",
            "RollbackConfig",
            "ResetTree",
        }) do
            forbidden(api.C_Traits, key, "mutation")
        end
        for _, key in ipairs({ "GetCombatConfigIDForSpecGroup", "GetNumSpecGroups" }) do
            forbidden(api.C_SpecializationInfo, key, "getter")
        end
        -- The level and the client rating conversions are the character's,
        -- not the build's (3.1.0): a manual profile may read them. Talent and
        -- specialization getters stay forbidden.
        local read = core.platform.read
        local blocked = {}
        for _, fn in pairs({
            api.C_SpecializationInfo and api.C_SpecializationInfo.GetActiveSpecGroup,
            api.C_Traits and api.C_Traits.GetNodeInfo,
        }) do
            if type(fn) == "function" then
                blocked[fn] = true
            end
        end
        swap(core.platform, "read", function(self, fn, ...)
            if view.manualSelection and blocked[fn] then
                activeInputs = activeInputs + 1
                error("active native input used by manual mode")
            end
            return read(self, fn, ...)
        end)
        local lastLoadout, realLoadout = nil, service.loadout
        swap(service, "loadout", function(self, ...)
            local loadout = realLoadout(self, ...)
            lastLoadout = loadout
            if loadout and loadout.manualSelection then
                local context = assert(loadout.context)
                assert(context.buildStatus == "manual" and context.simulation and not context.talentsObserved)
                assert(
                    not context.buildIdentity.group
                        and not context.buildIdentity.configID
                        and not context.buildIdentity.specialization
                )
                assert(
                    #context.buildIdentity.talents == 0
                        and not next(context.skills)
                        and not next(context.armor)
                )
                -- Dual wield and the rating conversions are the character's,
                -- as for the automatic build.
                assert(
                    (context.dualWield == nil or type(context.dualWield) == "boolean")
                        and (context.ratingFactors == nil or loadout.ratingCache == service.ratingFactors)
                        and context.combatObservedAt == nil
                )
            end
            return loadout
        end)
        commit(A, combatA)
        view:clearPersonalSelection()
        navigate()
        drain()
        local old = item(900502)
        assert(not items[old.id])
        old.stats, old.statData = {}, {}
        for key, value in pairs(stats) do
            local amount = math.floor(value / 2)
            old.stats[key] = amount
            old.statData[key] = { state = "known", value = amount, unit = "points" }
        end
        items[old.id] = old
        local function observeNeck(link, observedAt)
            runtime.Profile.observeEquipment(profile, {
                NeckSlot = { id = old.id, link = link, observedAt = observedAt },
            }, observedAt)
            service:dirty(true)
            view:refresh()
            drain()
        end
        observeNeck(old.link, at - 1)
        local known = catalogueResult(catalogueItem.id)
        assert(known.dataConfidence == "observed" and known.delta > 0)
        checkVisibleResult(known)
        observeNeck(nil, at)
        assert(profile.equipment.NeckSlot.pendingLink and profile.equipment.NeckSlot.link == old.link)
        assert(
            not profiles.equipmentComparisonPending,
            "initial/partial profile read is not a global transition"
        )
        local group = assert(view.inventory.rows.pilot.NeckSlot)
        assert(#group.cache == 0, "retained equipped link must not confirm a Per me recommendation")
        assert(group.state == "rewardComparisonIncomplete")
        for _, page in ipairs(view.pilotProjection.pages) do
            for _, row in ipairs(page) do
                local result = row.comparisonResult or row.comparison
                assert(
                    not result or result.item.id ~= catalogueItem.id and result.item.id ~= bagItem.id,
                    "pending equipped link must not publish the candidate through another row"
                )
            end
        end
        local partial = assert(service:measure(catalogueItem.link, lastLoadout, false))
        assert(
            partial.delta > 0
                and partial.deltaPartial
                and partial.partial
                and partial.dataConfidence == "partial"
        )
        assert(partial.equipped.NeckSlot.observedAt == at - 1)
        local attributed = false
        for _, reason in ipairs(partial.unknownReasons) do
            attributed = attributed or reason == "itemPartial:NeckSlot"
        end
        assert(attributed and not U.isRecommendation(partial))
        assert(lastLoadout.pendingEquippedLinks == 1)
        assert(view.inventory.rows.pilotDiagnostic.pendingEquippedLinks == 1)
        assert(not service:currentPersonalResult(known))
        assert(not old.partial and old.observedAt == nil, "cached item must remain unchanged")
        observeNeck(old.link, at)
        local recovered = catalogueResult(catalogueItem.id)
        assert(recovered.dataConfidence == "observed" and recovered.delta == known.delta)
        assert(lastLoadout.pendingEquippedLinks == 0)
        assert(view.inventory.rows.pilotDiagnostic.pendingEquippedLinks == 0)
        profile.equipment.NeckSlot = { id = false, observedAt = at }
        service:dirty(true)
        view:refresh()
        drain()
        local rows, titles = menu()
        assert(
            rows.auto.selected()
                and rows.auto.label == L.upgradeAutomaticNamed:format(L.upgradeManualModelNames.feralBear)
        )
        assert(view.pilotBuildMenu.defaultText == rows.auto.label)
        assert(titles[L.upgradeChooseBuild] and titles[L.upgradeChooseRole])
        assert(rows["model:feralBear"] and rows["model:feralCat"] and not rows["model:retribution"])
        local beforeActivity, beforeOffers, beforeGear = activityReads, offerReads, gearReads
        local automaticCacheCalls, automaticCatalogueReads = cacheCalls, catalogueReads
        assert(catalogueResult(catalogueItem.id).dataConfidence == "observed")
        rows["model:feralBear"].click()
        drain()
        local first, firstSelection = ownedResult(bagItem.id), assert(view.manualSelection)
        assert(first.modelId == "feralBear" and math.abs(first.delta - deltaA) < 1e-8)
        assert(
            first.simulation
                and first.dataConfidence ~= "observed"
                and S.manualEstimate(service, first, firstSelection)
        )
        assert(not service:currentPersonalResult(first))
        checkVisibleResult(first)
        local clicked
        for index, entry in pairs(view.visible) do
            if not entry.section and (entry.comparisonResult or entry.comparison) == first then
                local control = assert(view.rows[index].control)
                control.scripts.OnClick(control)
                clicked = true
                break
            end
        end
        assert(clicked)
        local detail = assert(view.itemDetail)
        assert(view.screen == "personal" and detail.pane:IsShown() and detail.result == first)
        -- The estimate still says where the copy is: in the bags.
        assert(detail.link == first.item.link and detail.howTitle:IsShown())
        assert(
            detail.gainCaption:GetText():find(L.upgradeDetailForChosen, 1, true) == 1
                and detail.compare:IsEnabled()
        )
        detail.compare.scripts.OnClick(detail.compare)
        assert(not detail.pane:IsShown())
        assert(clicked and view.screen == "compare" and view.result == first)
        assert(view.compareSelection == firstSelection and view.result.simulation)
        assert(not view.orderable)
        -- The path in the bar leads back from a comparison; the list with
        -- its rows is one click further.
        assert(not view.backButton:IsShown() and not view.compareButton:IsShown())
        view:shellPath()[1].open()
        view:showLists()
        drain()
        assert(view.screen == "personal" and view.manualSelection == firstSelection)
        assertManualIsolation()
        for _, row in ipairs({ { "quest", questItem }, { "artisan", offerItem }, { "guild", guildItem } }) do
            local result = acquireResult(row[1], row[2].id, firstSelection)
            assert(result.modelId == "feralBear" and math.abs(result.delta - deltaA) < 1e-8)
            checkVisibleResult(result)
        end
        assert(activityReads > beforeActivity, "the activity snapshot stays current in manual mode")
        assert(cacheCalls > automaticCacheCalls)
        assert(catalogueReads > automaticCatalogueReads)
        local bearEstimate = manualCatalogueResult(catalogueItem.id, firstSelection)
        assert(bearEstimate.modelId == "feralBear" and math.abs(bearEstimate.delta - deltaA) < 1e-8)
        local rejected = runtime.RewardEquipment.buildCache({
            {
                key = first.item.identity,
                item = first.item.link,
                source = { key = "bags", kind = "bags", state = "ready" },
            },
        }, function()
            return first
        end, function()
            return true
        end)
        assert(#rejected == 1 and rejected[1].verify and not rejected[1].comparison)
        local projection = runtime.RewardEquipment.project(rejected)
        assert(not next(projection.slots) and #projection.verify == 1)
        rows = menu()
        assert(rows["model:feralBear"].selected() and not rows.auto.selected())
        assert(
            view.pilotBuildMenu.defaultText
                == L.upgradeManualNamed:format(L.upgradeManualModelNames.feralBear)
        )
        rows["model:feralCat"].click()
        drain()
        local second, secondSelection = ownedResult(bagItem.id), assert(view.manualSelection)
        assert(second.modelId == "feralCat" and math.abs(second.delta - deltaB) < 1e-8)
        assert(not service:currentPersonalResult(first, secondSelection))
        assert(view.inventory.selection == secondSelection and firstSelection ~= secondSelection)
        assertManualIsolation()
        local catEstimate = manualCatalogueResult(catalogueItem.id, secondSelection)
        assert(catEstimate.modelId == "feralCat" and math.abs(catEstimate.delta - deltaB) < 1e-8)
        assert(not service:currentPersonalResult(bearEstimate, secondSelection))
        for _, row in ipairs({ { "quest", questItem }, { "artisan", offerItem }, { "guild", guildItem } }) do
            local result = acquireResult(row[1], row[2].id, secondSelection)
            assert(result.modelId == "feralCat" and math.abs(result.delta - deltaB) < 1e-8)
        end
        -- Offers and listings are scored by the profile's own pass: the
        -- automatic offer and guild scans are not read.
        assert(offerReads == beforeOffers and gearReads == beforeGear)
        -- Retain the manual choice across a real profile-invalidation entry point;
        -- commit B synthetically, without calling any inactive or mutating native API.
        fire("ACTIVE_TALENT_GROUP_CHANGED")
        view:refresh()
        -- The list waits for the new build: its rows stay as updating.
        assert(view.manualSelection == secondSelection)
        assert(not view.personalProjection or view:refreshingList(view.personalProjection))
        assert(not service:currentPersonalResult(second, secondSelection))
        rows = menu()
        assert(rows.auto.label == L.upgradeAutomaticBuildUnknown and rows["model:feralCat"].selected())
        commit(B, combatB)
        view:refresh()
        drain()
        local after = ownedResult(bagItem.id)
        assert(after.modelId == "feralCat" and math.abs(after.delta - deltaB) < 1e-8)
        assert(view.manualSelection == secondSelection and lastLoadout.manualSelection == secondSelection)
        assertManualIsolation()
        rows = menu()
        assert(rows.auto.label == L.upgradeAutomaticNamed:format(L.upgradeManualModelNames.feralCat))
        acquireResult("quest", questItem.id, secondSelection)
        assert(offerReads == beforeOffers and gearReads == beforeGear)
        rows.auto.click()
        drain()
        assert(
            not view.manualSelection
                and not view.inventory.selection
                and lastLoadout.context.buildStatus == "committed"
        )
        assert(not service:currentPersonalResult(after))
        assert(view.inventory.rows.manualEstimates == nil)
        local automatic = catalogueResult(catalogueItem.id)
        assert(not automatic.simulation and automatic.dataConfidence == "observed")
        assert(
            view.pilotBuildMenu.defaultText
                == L.upgradeAutomaticNamed:format(L.upgradeManualModelNames.feralCat)
        )
        assert(loadfile("tests/upgrade_item_detail_main_smoke.lua"))()(runtime, ui, automatic)
        -- Class-only registry: no foreign specific models, generic simulations clearly separate.
        member.classID = runtime.PaladinUpgrade.classID
        profiles.buildSnapshot = nil
        rows = menu()
        assert(rows["model:retribution"] and not rows["model:feralBear"] and not rows["model:feralCat"])
        member.classID = 1
        rows, titles = menu()
        assert(not rows["model:retribution"] and not rows["model:feralBear"] and not rows["model:feralCat"])
        assert(rows["model:warriorArms"] and rows["model:warriorFury"] and rows["model:warriorProtection"])
        assert(not rows["model:mageFire"] and not rows["model:rogueCombat"])
        assert(titles[L.upgradeChooseBuild] and titles[L.upgradeChooseRole])
        for _, key in ipairs({ "TANK", "HEALER", "physical", "caster" }) do
            assert(rows["generic:" .. key])
        end
        assert(mutations == 0 and inactiveReads == 0 and activeInputs == 0)
    end)
    for i = #restore, 1, -1 do
        restore[i]()
    end
    view:clearPersonalSelection()
    view.compareSelection, view.autoSnapshot, view.autoName = nil, nil, nil
    view.lastRevision = nil
    if not ok then
        error(err, 0)
    end
end
