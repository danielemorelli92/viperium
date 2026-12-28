return function(runtime, ui, result)
    local core, S, P, L = ui.core, runtime.UpgradeSuggestions, runtime.ComparisonPresentation, runtime.L
    local view, service = assert(ui.upgrades), core.upgrades
    assert(view.screen == "personal" and view.activeSlotPilot and view.pane:IsVisible())
    -- The docked detail belongs to the full list.
    view:showLists()
    assert(not view.manualSelection and result.contractVersion == 1 and not result.simulation)
    assert(runtime.Upgrade.isRecommendation(result) and service:currentPersonalResult(result))
    assert(S.activePilotCurrent(service, view.inventory) and not view.inventory.worker)
    local function eq(a, b)
        assert(a == b, tostring(a) .. " ~= " .. tostring(b))
    end
    local function copy(t)
        local out = {}
        for k, v in pairs(t) do
            out[k] = v
        end
        return out
    end
    local function click(control)
        assert(control and control.scripts.OnClick)
        control.scripts.OnClick(control)
    end
    local originalView, restore = copy(view), {}
    local function swap(object, key, value)
        local old = rawget(object, key)
        restore[#restore + 1] = function()
            object[key] = old
        end
        object[key] = value
    end
    local calls, opened = 0, {}
    local allowed, questAvailable = true, true
    local ok, err = pcall(function()
        local id, variant = runtime.Order.item(result.item.link)
        eq(id, result.item.id)
        eq(variant, result.item.identity)
        assert(variant)
        local otherLink = ("item:%d:7:0:0:0:0:0:0"):format(id)
        local otherID, otherVariant = runtime.Order.item(otherLink)
        eq(otherID, id)
        assert(otherVariant and otherVariant ~= variant)
        local function evidence(kind, key, data)
            data.kind = kind
            return { key = key, kind = kind, state = "unknown", data = data }
        end
        local ev1 = evidence("dungeon", "dungeon:detailFixtureA", { dungeon = "detailFixtureA" })
        local ev2 = evidence("dungeon", "dungeon:detailFixtureB", { dungeon = "detailFixtureB" })
        local questID = 900002
        local questKey = ("quest:%d:%d"):format(questID, id)
        local evq = evidence("quest", questKey, { questID = questID })
        local inv = {
            pilot = {
                [result.slot] = {
                    equipped = false,
                    cache = {
                        { comparison = result, sources = { ev1, ev2, evq } },
                    },
                },
            },
        }
        inv[1] = { id = id, kind = "bank", input = result.item.link, comparison = result }
        local function reward()
            return {
                id = id,
                comparisonResult = result,
                delta = result.delta,
                slot = result.slot,
                metric = result.comparisonMetric,
            }
        end
        local quest = { id = questID, kind = "quest", name = "Fixture quest", reward = reward() }
        local function dungeon(key)
            return { dungeonKey = key, name = key, kind = "dungeon", loot = { upgrades = { reward() } } }
        end
        local activity =
            { quests = { quest }, dungeons = { dungeon("detailFixtureA"), dungeon("detailFixtureB") } }
        local _, _, groups = S.merge(inv, activity, {}, {}, function(r)
            return service:currentPersonalResult(r)
        end, true)
        eq(#groups, 1)
        eq(groups[1].comparison, result)
        local routes = {}
        for _, route in ipairs(groups[1].routes) do
            routes[route.key] = route
        end
        local d1, d2, q = assert(routes[ev1.key]), assert(routes[ev2.key]), assert(routes[questKey])
        assert(routes.bank and d1.action and d2.action and q.action)
        -- Identity-only adversarial group: no fabricated score, eligibility, or requirements.
        groups[#groups + 1] = {
            comparison = {
                item = { id = id, identity = otherVariant, link = otherLink },
                slot = result.slot,
                comparisonMetric = result.comparisonMetric,
            },
            routes = {
                {
                    key = "dungeon:wrongVariant",
                    kind = "dungeon",
                    state = "unknown",
                    evidence = { evidence("dungeon", "dungeon:wrongVariant", { dungeon = "wrongVariant" }) },
                },
            },
        }
        local function choice(route, rewardQuestID)
            return {
                route = route,
                action = route.action,
                name = route.action.source.name,
                questID = rewardQuestID,
            }
        end
        local scan = copy(view.inventory)
        scan.rows = inv
        local saved = {
            inventory = inv,
            activity = activity,
            sourceGroups = groups,
            pilot = inv.pilot,
            owned = {},
            acquire = {},
            build = scan.build,
        }
        local entry = {
            input = result.item.link,
            comparisonResult = result,
            pilotSources = {},
            sourceChoices = { choice(d1), choice(d2) },
        }
        local pages =
            { { { section = "Fixture first page" } }, { { section = L.equipmentSlots[result.slot] }, entry } }
        saved.pages = pages
        view.inventory, view.personalProjection, view.page = scan, saved, 2
        view.pilotKind, view.pilotKinds = "dungeon", { dungeon = true, quest = true }
        view.pilotProjection = { saved = saved, kind = "dungeon", pages = pages }
        view.initial, view.pending = nil, 0
        for _, key in ipairs({ "measure", "resolve", "loadout", "compare" }) do
            swap(service, key, function()
                calls = calls + 1
                error("unexpected comparison work: " .. key)
            end)
        end
        swap(core.activities, "currentRecommendation", function(_, snapshot, source)
            eq(snapshot, activity)
            return allowed
                and (source == quest or source == activity.dungeons[1] or source == activity.dungeons[2])
        end)
        swap(runtime.RewardEquipmentReader, "rewardQuestAvailable", function(c, questId)
            eq(c, core)
            eq(questId, questID)
            return questAvailable
        end)
        swap(view, "openSource", function(source, snapshot)
            eq(snapshot, activity)
            opened[#opened + 1] = source
        end)
        view:refreshList()
        -- One scrolling list: the entry, then the heading without rows.
        eq(view.visible[2], entry)
        click(view.rows[2].control)
        local panel = assert(view.itemDetail)
        assert(panel.pane:IsVisible() and panel.compare:IsEnabled())
        eq(panel.result, result)
        eq(panel.link, result.item.link)
        eq(panel.pane:GetFrameLevel(), view.pane:GetFrameLevel() + 10)
        eq(panel.gain:GetText(), P.percent(result) or (P.gain(result)))
        assert(panel.why:GetText():find(L.upgradeDetailInstead:format(P.replaced(result)), 1, true))
        local function detailRows()
            local rows, count = {}, 0
            for _, row in ipairs(panel.rows) do
                if row.frame:IsShown() then
                    rows[row.route.key] = row
                    count = count + 1
                end
            end
            eq(count, 4)
            assert(not rows["dungeon:wrongVariant"])
            return rows
        end
        local rows = detailRows()
        assert(rows[d1.key].action:IsEnabled() and rows[d2.key].action:IsEnabled())
        assert(not rows[q.key].action:IsEnabled() and not rows.bank.action:IsEnabled())
        -- Unknown prerequisites are left out instead of spelled as unknown.
        assert(rows[d1.key].body:GetText() ~= "")
        assert(not rows[d1.key].body:GetText():find(L.upgradeDetailRequirements, 1, true))
        swap(panel.scroll, "width", rawget(panel.scroll, "width"))
        panel.scroll:SetWidth(280)
        panel.scroll.scripts.OnSizeChanged(panel.scroll, 280)
        eq(panel.content:GetWidth(), 280)
        assert(panel.content:GetHeight() > panel.band:GetHeight())
        local tip = assert(core.platform.api.GameTooltip)
        panel.header.scripts.OnEnter(panel.header)
        eq(tip.link, result.item.link)
        assert(tip:IsOwned(panel.header))
        panel.header.scripts.OnLeave(panel.header)
        assert(not tip:IsOwned(panel.header))
        click(rows[q.key].action)
        eq(#opened, 0)
        click(rows[d1.key].action)
        eq(opened[1], activity.dungeons[1])
        allowed = false
        click(rows[d2.key].action)
        eq(#opened, 1)
        allowed = true
        click(panel.back)
        assert(not panel.pane:IsShown())
        -- The whole list fits: it stays scrolled to the top.
        eq(view.page, 1)
        eq(view.pilotKind, "dungeon")
        eq(view.personalProjection, saved)
        eq(view.visible[2], entry)
        view.pilotKind = "quest"
        view.pilotProjection = { saved = saved, kind = "quest", pages = pages }
        entry.sourceChoices = { choice(q, questID) }
        view:refreshList()
        click(view.rows[2].control)
        rows = detailRows()
        assert(rows[q.key].action:IsEnabled())
        questAvailable = false
        click(rows[q.key].action)
        eq(#opened, 1)
        questAvailable = true
        click(rows[q.key].action)
        eq(opened[2], quest)
        click(panel.back)
        questAvailable = false
        click(view.rows[2].action)
        eq(#opened, 2)
        click(view.rows[2].control)
        rows = detailRows()
        scan.pilotSourcesStale = true
        view:retirePilotIfStale()
        assert(panel.stale and not panel.compare:IsEnabled() and not rows[q.key].action:IsEnabled())
        click(rows[q.key].action)
        click(panel.compare)
        eq(#opened, 2)
        eq(view.screen, "personal")
        click(panel.back)
        assert(not panel.pane:IsShown())
        scan.pilotSourcesStale = nil
        view.page, view.pilotKind = 2, "quest"
        view.pilotProjection = { saved = saved, kind = "quest", pages = pages }
        view:refreshList()
        click(view.rows[2].control)
        assert(panel.compare:IsEnabled())
        click(panel.compare)
        eq(view.screen, "compare")
        eq(view.result, result)
        eq(view.query, entry.input)
        assert(not panel.pane:IsShown())
        eq(calls, 0)
    end)
    if view.itemDetail then
        view.itemDetail:close()
    end
    for i = #restore, 1, -1 do
        restore[i]()
    end
    for key in pairs(view) do
        if originalView[key] == nil then
            view[key] = nil
        end
    end
    for key, value in pairs(originalView) do
        view[key] = value
    end
    if not ok then
        error(err, 0)
    end
    view:refresh()
    eq(view.screen, "personal")
    eq(view.personalProjection, originalView.personalProjection)
end
