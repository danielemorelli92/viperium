-- Per me over rings, trinkets, weapons and the ranged slot: the scan of the
-- catalogue pool with the real comparison engine. Item reads and the
-- evidence stamp are synthetic; the slot choice, the pairing, the hand
-- rules and the trained weapon filter are the addon's.
return function(runtime, ui)
    local core, U, S = ui.core, runtime.Upgrade, runtime.UpgradeSuggestions
    local service, reader, catalogue = core.upgrades, runtime.RewardEquipmentReader, runtime.DungeonCatalogue
    local member = assert(core.roster.members[core.character])
    assert(not core.profiles.equipmentComparisonPending, "fixture requires committed equipment")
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

    -- Weapon subclasses (Enum.ItemWeaponSubclass) and their skill lines.
    local AXE1H, MACE1H, MACE2H, SWORD1H, SWORD2H, STAFF = 0, 4, 5, 7, 8, 10
    local BOW, GUN, CROSSBOW = 2, 3, 18
    local items, facts, nextID = {}, {}, 960000
    local function gear(invType, stats, options)
        nextID = nextID + 1
        options = options or {}
        local id = options.id or nextID
        local weapon = options.subclass ~= nil
        local item = {
            id = id,
            name = options.name or ("Fixture " .. id),
            link = "item:" .. id .. ":0",
            identity = "item:" .. id .. ":0",
            invType = invType,
            stats = stats or {},
            eligible = true,
            eligibility = { value = true, state = "known" },
            minLevel = options.minLevel or 40,
            unique = options.unique == true,
            observedAt = 1800000000,
            itemLevel = 50,
            weapon = weapon,
            armor = not weapon,
            class = weapon and 2 or 4,
            subclass = options.subclass or 0,
            effects = options.effects,
        }
        items[id] = item
        facts[id] = { invType = invType, class = item.class, subclass = item.subclass }
        return item
    end
    local function idOf(input)
        return tonumber(input) or type(input) == "string" and tonumber(input:match("item:(%d+)"))
    end
    local source = { key = "fixture:quest", kind = "quest", state = "ready", name = "Fixture" }

    -- One character at a time: its equipment, context and catalogue by slot.
    local current
    local function scan()
        preserve(service, {
            "revision",
            "personalRevision",
            "loadoutRevision",
            "bagRevision",
            "inventoryItemObservation",
            "inventoryMemo",
            "inventoryPendingReads",
            "budget",
        })
        local state
        for step = 1, 400 do
            state = S.inventory(service, state, step, true, nil)
            if not state.worker then
                break
            end
        end
        assert(state and not state.worker and state.rows, "the Per me scan did not finish")
        return state.rows, state
    end
    -- The items listed in a slot group, by ID, with their comparison.
    local function listed(rows, slot)
        local found = {}
        for _, variant in ipairs(rows.pilot and rows.pilot[slot] and rows.pilot[slot].cache or {}) do
            found[variant.comparison.item.id] = variant.comparison
        end
        return found
    end
    local function everywhere(rows, id)
        local slots = {}
        for slot, group in pairs(rows.pilot or {}) do
            for _, variant in ipairs(group.cache) do
                if variant.comparison.item.id == id then
                    slots[#slots + 1] = slot
                end
            end
        end
        return slots
    end

    local ok, err = pcall(function()
        local empty = { containers = {} }
        swap(core.private, "record", function()
            return { bags = empty, bank = empty }
        end)
        swap(core.activities, "snapshot", function()
            return nil, false
        end)
        swap(reader, "neckCandidates", function()
            return {}
        end)
        swap(reader, "headCandidates", function()
            return {}
        end)
        swap(reader, "shoulderCandidates", function()
            return {}
        end)
        swap(reader, "catalogueCandidate", function(slot)
            local ids = current.catalogue[slot]
            if not ids then
                return nil
            end
            local rows = {}
            for _, id in ipairs(ids) do
                rows[#rows + 1] = { id = id, sources = { current.sources and current.sources[id] or source } }
            end
            return nil, nil, {}, rows
        end)
        local itemFacts = catalogue.itemFacts
        swap(catalogue, "itemFacts", function(platform, id)
            return facts[id] or itemFacts(platform, id)
        end)
        swap(service, "loadout", function()
            return {
                equipment = current.equipment,
                own = true,
                level = member.level,
                context = current.context,
            }
        end)
        swap(service, "resolve", function(_, input)
            local item = items[idOf(input)]
            if item then
                return item
            end
            return nil, "upgradeInput"
        end)
        -- The real engine; the evidence of a complete comparison is stamped
        -- observed, an incomplete one stays partial.
        swap(service, "measure", function(self, input, loadout)
            local item = items[idOf(input)]
            if not item then
                return nil, "upgradeInput"
            end
            local result = U.compare(item, loadout.equipment, loadout.context)
            if not result then
                return nil, "upgradeNotComparable", item
            end
            self:stampPersonalResult(result, loadout)
            result.dataConfidence = result.deltaPartial and "partial" or "observed"
            result.partial = result.deltaPartial
            return result, nil, item
        end)
        swap(member, "level", 49)
        local function context(classID, skills, dualWield)
            swap(member, "classID", classID)
            local value = assert(
                U.context(
                    { classID = classID, level = 49 },
                    { buildStatus = "committed", combat = { role = "DAMAGER", skills = skills } },
                    nil,
                    dualWield
                )
            )
            value.remoteHands = false
            value.temporaryHands = { MainHandSlot = "inactive", SecondaryHandSlot = "inactive" }
            return value
        end
        local function trained(...)
            local skills = {}
            for _, id in ipairs({ ... }) do
                skills[id] = { name = "Skill " .. id, rank = 200, maximum = 245 }
            end
            return skills
        end

        -- Level-49 Feral Druid with a worn staff: a better staff and a better
        -- two-hand mace from the pool are suggested, a two-hand sword (not
        -- trainable) and a mace kind not trained are never measured.
        local wornStaff = gear("INVTYPE_2HWEAPON", { weaponDps = 30, agility = 10 }, { subclass = STAFF })
        local staff = gear("INVTYPE_2HWEAPON", { weaponDps = 40, agility = 12 }, { subclass = STAFF })
        local weakStaff = gear("INVTYPE_2HWEAPON", { weaponDps = 20 }, { subclass = STAFF })
        local mace = gear("INVTYPE_2HWEAPON", { weaponDps = 38, agility = 14 }, { subclass = MACE2H })
        local sword = gear("INVTYPE_2HWEAPON", { weaponDps = 60, agility = 30 }, { subclass = SWORD2H })
        local oneHand = gear("INVTYPE_WEAPON", { weaponDps = 45, agility = 20 }, { subclass = MACE1H })
        local holdable = gear("INVTYPE_HOLDABLE", { agility = 20 })
        local farHigh = gear("INVTYPE_2HWEAPON", { weaponDps = 70 }, { subclass = STAFF, minLevel = 55 })
        current = {
            equipment = { MainHandSlot = wornStaff, SecondaryHandSlot = false },
            context = context(11, trained(136, 160, 54)),
            catalogue = {
                MainHandSlot = { staff.id, weakStaff.id, mace.id, sword.id, oneHand.id, farHigh.id },
                SecondaryHandSlot = { holdable.id, oneHand.id },
            },
        }
        local rows = scan()
        local main = listed(rows, "MainHandSlot")
        assert(main[staff.id] and main[staff.id].delta > 0, "the better staff is not suggested")
        assert(main[mace.id], "the better two-hand mace is not suggested")
        assert(not main[weakStaff.id], "a worse staff is suggested")
        assert(not main[farHigh.id], "a staff above the level is suggested")
        assert(#everywhere(rows, sword.id) == 0, "a sword is suggested to a druid")
        assert((rows.untrained or 0) >= 1, "the sword was not left out as untrained")
        assert(rows.aboveLevel == 1)
        -- A one-hander against the worn two-hander compares with the main hand
        -- alone; the off hand is not compared while the two-hander covers it.
        assert(main[oneHand.id] and main[oneHand.id].slot == "MainHandSlot")
        assert(#everywhere(rows, oneHand.id) == 1 and #everywhere(rows, holdable.id) == 0)
        assert(not (rows.pilot and rows.pilot.SecondaryHandSlot), "off hand compared under a two-hander")
        -- Without the two-hand mace skill the mace is left out as well.
        current.context = context(11, trained(136, 54))
        rows = scan()
        assert(listed(rows, "MainHandSlot")[staff.id])
        assert(#everywhere(rows, mace.id) == 0, "an untrained mace kind is suggested")

        -- The worn piece is in the catalogue too: against itself there is no
        -- comparison, and a place without better pieces is not an unread one.
        current = {
            equipment = { MainHandSlot = wornStaff, SecondaryHandSlot = false },
            context = context(11, trained(136)),
            catalogue = { MainHandSlot = { wornStaff.id } },
        }
        assert(scan().pilot.MainHandSlot.state == "upgradePilotNoGain")
        current.catalogue.MainHandSlot = { wornStaff.id, weakStaff.id }
        assert(scan().pilot.MainHandSlot.state == "upgradePilotNoGain")
        -- A piece the client did not answer for stays unread.
        current.catalogue.MainHandSlot = { wornStaff.id, 999999 }
        local unread = scan().pilot.MainHandSlot
        assert(unread.state == "rewardComparisonIncomplete" and unread.settled)

        -- Rings and trinkets: a candidate replaces the weaker of the pair and
        -- is listed once; the worn ring itself is skipped; a trinket whose
        -- only effect the scoring cannot value is no upgrade.
        local strongRing = gear("INVTYPE_FINGER", { agility = 10 })
        local weakRing = gear("INVTYPE_FINGER", { agility = 2 })
        local ring = gear("INVTYPE_FINGER", { agility = 6 })
        local wornAgain = gear(
            "INVTYPE_FINGER",
            { agility = 10 },
            { id = strongRing.id + 100000, unique = true }
        )
        items[wornAgain.id], facts[wornAgain.id] = nil, nil
        wornAgain.id = strongRing.id
        local copyID = strongRing.id
        local wornTrinket = gear("INVTYPE_TRINKET", { stamina = 5 })
        local useOnly = gear("INVTYPE_TRINKET", {}, {
            effects = { { kind = "trigger", trigger = "onUse", text = "Use: fixture", source = "tooltip" } },
        })
        local statUse = gear("INVTYPE_TRINKET", { agility = 12 }, {
            effects = { { kind = "trigger", trigger = "onUse", text = "Use: fixture", source = "tooltip" } },
        })
        local plain = gear("INVTYPE_TRINKET", { agility = 8 })
        current = {
            equipment = {
                Finger0Slot = strongRing,
                Finger1Slot = weakRing,
                Trinket0Slot = wornTrinket,
                Trinket1Slot = false,
            },
            context = context(11, trained(136)),
            catalogue = {
                Finger0Slot = { ring.id, copyID },
                Finger1Slot = { ring.id, copyID },
                Trinket0Slot = { useOnly.id, statUse.id, plain.id },
                Trinket1Slot = { useOnly.id, statUse.id, plain.id },
            },
        }
        -- The catalogue copy of the worn ring is the same item: unique-equipped.
        items[copyID] = wornAgain
        rows = scan()
        local rings = everywhere(rows, ring.id)
        assert(#rings == 1 and rings[1] == "Finger1Slot", "the ring is not compared with the weaker one")
        assert(listed(rows, "Finger1Slot")[ring.id].replace[1] == "Finger1Slot")
        assert(#everywhere(rows, copyID) == 0 and rows.alreadyWorn == 1, "the worn ring is suggested again")
        local trinkets = everywhere(rows, plain.id)
        assert(#trinkets == 1 and trinkets[1] == "Trinket1Slot", "the empty trinket slot is not preferred")
        assert(#everywhere(rows, useOnly.id) == 0, "an unvalued Use: trinket is suggested")
        assert(#everywhere(rows, statUse.id) == 0, "a partial Use: trinket is a confirmed upgrade")
        -- Its stats alone are a likely gain: an estimate, marked as such.
        local estimates = {}
        for _, group in pairs(rows.pilot) do
            for _, option in ipairs(group.verificationOptions or {}) do
                estimates[option.id] = option.comparison
            end
        end
        assert(estimates[statUse.id] and estimates[statUse.id].effectPartial)
        assert(not estimates[useOnly.id])
        items[copyID] = strongRing
        -- One that is not unique would go beside the worn one, in place of the
        -- weaker ring: it is not advised either.
        rows = scan()
        assert(#everywhere(rows, copyID) == 0 and rows.alreadyWorn == 1, "a second worn ring is suggested")
        assert(#everywhere(rows, ring.id) == 1, "the other ring is no longer suggested")

        -- The worn piece read with less than the catalogue says of it (its
        -- enchanted link, an effect still without text) is the same piece.
        local wornChest = gear("INVTYPE_CHEST", { agility = 4 })
        local fullChest = runtime.copy(wornChest)
        wornChest.identity = "item:" .. wornChest.id .. ":1891:::::::::::11"
        fullChest.stats = { agility = 9 }
        items[fullChest.id] = fullChest
        current = {
            equipment = { ChestSlot = wornChest },
            context = context(11, trained(136)),
            catalogue = { ChestSlot = { fullChest.id } },
        }
        rows = scan()
        assert(#everywhere(rows, fullChest.id) == 0, "the worn chest is suggested over itself")
        assert(rows.pilot.ChestSlot.settled, "the worn chest counts as not compared")

        -- Warrior: a one-hander goes in the weaker hand when dual wielding, a
        -- shield replaces the off hand, a two-hander replaces the pair.
        local wornMain = gear("INVTYPE_WEAPON", { weaponDps = 30, strength = 10 }, { subclass = SWORD1H })
        local wornOff = gear("INVTYPE_WEAPON", { weaponDps = 12 }, { subclass = SWORD1H })
        local axe = gear("INVTYPE_WEAPON", { weaponDps = 20, strength = 2 }, { subclass = AXE1H })
        local great = gear("INVTYPE_2HWEAPON", { weaponDps = 60, strength = 30 }, { subclass = SWORD2H })
        local shield = gear("INVTYPE_SHIELD", { stamina = 20, strength = 20, armor = 1500 })
        current = {
            equipment = { MainHandSlot = wornMain, SecondaryHandSlot = wornOff },
            context = context(1, trained(43, 44, 55), true),
            catalogue = {
                MainHandSlot = { axe.id, great.id },
                SecondaryHandSlot = { axe.id },
            },
        }
        rows = scan()
        local hands = everywhere(rows, axe.id)
        assert(#hands == 1 and hands[1] == "SecondaryHandSlot", "the one-hander is not an off-hand upgrade")
        local pair = listed(rows, "MainHandSlot")[great.id]
        assert(pair and #pair.replace == 2, "the two-hander is not compared with the pair")
        -- Without dual wield the one-hander is only a main-hand candidate and
        -- a better shield replaces the worn one.
        local wornShield = gear("INVTYPE_SHIELD", { stamina = 2, armor = 300 })
        current.context = context(1, trained(43, 44, 55), false)
        current.equipment = { MainHandSlot = wornMain, SecondaryHandSlot = wornShield }
        current.catalogue = { MainHandSlot = { axe.id }, SecondaryHandSlot = { axe.id, shield.id } }
        rows = scan()
        assert(listed(rows, "SecondaryHandSlot")[shield.id], "the shield is not compared with the off hand")
        assert(#everywhere(rows, axe.id) == 0 or listed(rows, "MainHandSlot")[axe.id])
        assert(not listed(rows, "SecondaryHandSlot")[axe.id], "an off-hand weapon without dual wield")

        -- Hunter: a better gun replaces the bow; an untrained crossbow is left out.
        local bow = gear("INVTYPE_RANGED", { weaponDps = 15 }, { subclass = BOW })
        local gun = gear("INVTYPE_RANGEDRIGHT", { weaponDps = 22, agility = 4 }, { subclass = GUN })
        local crossbow = gear("INVTYPE_RANGED", { weaponDps = 40 }, { subclass = CROSSBOW })
        current = {
            equipment = { RangedSlot = bow },
            context = context(3, trained(45, 46)),
            catalogue = { RangedSlot = { gun.id, crossbow.id } },
        }
        rows = scan()
        assert(listed(rows, "RangedSlot")[gun.id], "the better gun is not suggested")
        assert(#everywhere(rows, crossbow.id) == 0 and rows.untrained == 1, "an untrained crossbow")

        -- Twenty better cloaks in the dungeons do not hide the one a merchant
        -- sells, which is less work than any of them.
        local cloaks, sources = {}, {}
        for index = 1, 21 do
            local cloak = gear("INVTYPE_CLOAK", { agility = 60 - index })
            cloaks[index] = cloak.id
            sources[cloak.id] = index < 21
                    and { key = "dungeon:maraudon:boss:" .. index, kind = "dungeon", dungeon = "maraudon" }
                or { key = "world:v1:" .. cloak.id, kind = "vendor", letter = "v", number = 1 }
        end
        current = {
            equipment = { BackSlot = gear("INVTYPE_CLOAK", { agility = 1 }) },
            context = context(11, trained(136)),
            catalogue = { BackSlot = cloaks },
            sources = sources,
        }
        local view, found, state = ui.upgrades, scan()
        preserve(view, { "pilotProjection", "pilotKinds", "pilotKind" })
        view.pilotProjection = nil
        swap(view, "screen", "personal")
        swap(view, "listOpen", nil)
        swap(view, "manualSelection", nil)
        swap(view, "inventory", state)
        local pages = view:personalPilotPages({
            inventory = found,
            pilot = found.pilot,
            owned = {},
            acquire = {},
            pages = {},
        })
        local offered, merchant = 0, false
        for _, page in ipairs(pages) do
            for _, entry in ipairs(page) do
                if entry.comparisonResult then
                    offered = offered + 1
                    merchant = merchant or entry.comparisonResult.item.id == cloaks[21]
                end
            end
        end
        assert(offered == 15 and merchant, "the merchant's cloak never reached the board")
    end)
    for i = #restore, 1, -1 do
        restore[i]()
    end
    assert(ok, err)
end
