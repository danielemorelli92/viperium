local addon, env, makeWidget, equal = ...
local Upgrade, L = addon.Upgrade, addon.L
local at = 1800000000
local member = { classID = 1, level = 40 }
local profile = {
    buildStatus = "committed",
    combat = { role = "DAMAGER", primary = 1 },
    talents = { group = 1, configID = 100, observedAt = at, values = {} },
}
local function item(id, name, strength, level, slot)
    return {
        id = id,
        identity = tostring(id),
        link = "|Hitem:" .. id .. "|h[" .. name .. "]|h",
        name = name,
        invType = slot or "INVTYPE_CHEST",
        stats = { strength = strength },
        eligible = true,
        eligibility = { state = "known", value = true },
        minLevel = 1,
        unique = false,
        observedAt = at,
        itemLevel = level,
    }
end
local old = item(11, "Corazza attuale", 20, 200)
local function measured(delta, mode, empty, level)
    local candidate = item(13, "Corazza proposta", (empty and 0 or 20) + delta, level)
    local context = Upgrade.context(member, profile, 1, true, mode)
    local equipment = { ChestSlot = old }
    if empty then
        equipment.ChestSlot = false
        context.slotTimes = { ChestSlot = at }
    end
    local result = assert(Upgrade.compare(candidate, equipment, context))
    result.observationAge = 0
    Upgrade.completeEvidence(result, at)
    return result
end
local function bagResult(before, after, partial, missingName)
    return assert(Upgrade.comparisonResult({
        item = {
            id = 14,
            name = "Borsa proposta",
            bagKind = "regular",
            capacity = after,
            eligibility = { state = "known", value = true },
        },
        bag = {
            id = before > 0 and 15 or nil,
            name = before > 0 and not missingName and "Borsa attuale" or nil,
            size = before,
            ordinal = 1,
            used = before,
        },
        metric = "capacity",
        baseline = before,
        value = after,
        delta = after - before,
        deltaPartial = false,
        partial = partial,
    }, { level = 40, bagKind = "regular" }))
end
local function contains(text, expected)
    assert(text:find(expected, 1, true), ("expected %q in %q"):format(expected, text))
end
local function noSignedZero(text)
    -- Exclude ordinary fractions such as +0.01; match exact displayed zero.
    assert(not text:find("[+-]0%.00%f[^%d]"), text)
    assert(not text:find("[+-]0%f[^%d%.]"), text)
end
local function snapshot(value)
    if type(value) ~= "table" then
        return value
    end
    local result = {}
    for key, entry in pairs(value) do
        result[key] = snapshot(entry)
    end
    return result
end
local function unchanged(before, value)
    equal(type(before), type(value))
    if type(before) ~= "table" then
        equal(before, value)
        return
    end
    for key, entry in pairs(before) do
        unchanged(entry, rawget(value, key))
    end
    for key in pairs(value) do
        assert(rawget(before, key) ~= nil, "render added " .. tostring(key))
    end
end
local lazy = {
    "context",
    "buildId",
    "contextFingerprint",
    "provenance",
    "contributions",
    "setChanges",
    "unsupportedEffects",
}
local function noMaterialization(result)
    for _, key in ipairs(lazy) do
        equal(rawget(result, key), nil)
    end
    if result.partialAlternative then
        noMaterialization(result.partialAlternative)
    end
end

local service, comparisons, checks = { revision = 1, bagRevision = 1 }, 0, 0
local nextResult
service.compare = function()
    comparisons = comparisons + 1
    return assert(nextResult), nil, nextResult.item
end
service.canPresentOrder = function(_, _, result)
    checks = checks + 1
    assert(result and result.contractVersion == 1, "presentation tried to rescore an artisan offer")
    return true
end
local core = { platform = addon.Platform.new(env), upgrades = service, gearOffers = {} }
core.verified = function()
    return true
end
local parent = makeWidget()
local view = addon.UpgradeView.new(core, parent, makeWidget())
-- Inspect the actual summary color chosen by Comparison:render, not a helper-only model.
view.comparison.summary.SetTextColor = function(self, ...)
    self.tint = { ... }
end
local function render(result, expected, options)
    options = options or {}
    local original = snapshot(result)
    noMaterialization(result)
    view.screen, view.page = "personal", 1
    local entry = options.entry or { input = result.item.id, comparison = result, kind = "bags" }
    view.personalProjection = { pages = { { entry } } }
    view:refreshList()
    local row = view.rows[1]
    local title, detail, replaces = row.title:GetText(), row.detail:GetText(), row.replaces:GetText()
    -- The row is table cells: the item name, a meta line, the replaced item
    -- and the compact gain. Model labels stay in the comparison body, the
    -- row keeps only the partial estimate mark.
    if result.item.name then
        contains(title, result.item.name)
    end
    assert(row.gain:GetText() ~= "")
    noSignedZero(row.gain:GetText())
    if options.label == L.activityEstimate then
        contains(detail, options.label)
    elseif options.label then
        assert(not detail:find(options.label, 1, true), "model label in the row: " .. options.label)
    end
    if options.replaces then
        contains(replaces, options.replaces)
    end
    local before = comparisons
    -- Exercise the real row click, View:read, and Comparison:render methods.
    row.control.scripts.OnClick(row.control)
    equal(view.result, result)
    equal(comparisons, before)
    contains(view.comparison.summary:GetText(), expected)
    noSignedZero(view.comparison.summary:GetText())
    noSignedZero(view.comparison.body:GetText())
    if options.status then
        contains(view.comparison.summary:GetText(), options.status)
    end
    if options.current then
        equal(view.comparison.current.rows[1].name:GetText(), options.current)
    end
    if options.body then
        contains(view.comparison.body:GetText(), options.body)
    end
    if options.label then
        contains(view.comparison.body:GetText(), options.label)
    end
    if options.tint then
        equal(view.comparison.summary.tint[1], options.tint[1])
        equal(view.comparison.summary.tint[2], options.tint[2])
        equal(view.comparison.summary.tint[3], options.tint[3])
    end
    view:renderComparison()
    view:refresh()
    equal(view.result, result)
    equal(comparisons, before)
    noMaterialization(result)
    unchanged(original, result)
end

local positive = measured(2.344, nil, false, 1)
equal(positive.dataConfidence, "observed")
-- Deliberately conflicting legacy fields detect accidental use of the old
-- presentation contract. The measured canonical result remains unchanged.
positive.delta, positive.baseline, positive.value, positive.metric = -999, 999, 0, "capacity"
render(
    positive,
    "+2.34 punti",
    { status = L.upgradePositive, label = L.comparisonGeneric, tint = addon.Theme.colors.mint }
)
contains(view.comparison.summary:GetText(), "punteggio da 20.00 a 22.34")
contains(view.comparison.candidate.rows[1].detail:GetText(), L.pickerItemLevel:format(1))
contains(view.comparison.current.rows[1].detail:GetText(), L.pickerItemLevel:format(200))
contains(view.comparison.body:GetText(), L.comparisonBreakdown:format("+2.34", "0.00", "0.00"))
contains(view.comparison.body:GetText(), L.comparisonDataObserved)
contains(
    view.comparison.body:GetText(),
    L.comparisonModelVersion:format(tostring(positive.modelVersion), "40")
)
contains(view.comparison.body:GetText(), L.comparisonReferenceAt:format(addon.CalendarDate.formatRome(at)))
contains(view.comparison.body:GetText(), L.comparisonProfile)

render(measured(-2.344), "-2.34 punti", { status = L.upgradeNegative })
contains(view.comparison.candidate.rows[1].detail:GetText(), L.comparisonItemLevelUnknown)
render(measured(0), "0.00 punti", { status = L.upgradeEqual, tint = addon.Theme.colors.gold })
render(measured(0.0049), "0.00 punti · " .. L.comparisonTinyPositive, { status = L.comparisonTiny })
render(measured(-0.0049), "0.00 punti · " .. L.comparisonTinyNegative, { status = L.comparisonTiny })
render(measured(0.0051), "+0.01 punti", { status = L.upgradePositive })
render(measured(-0.0051), "-0.01 punti", { status = L.upgradeNegative })
render(measured(3, nil, true), "+3.00 punti", { current = L.upgradeEmptySlot, replaces = L.upgradeEmptySlot })

local unknown = measured(4)
unknown.equipped.ChestSlot, unknown.equippedIdentities.ChestSlot = nil, nil
unknown.itemLevels.slots.ChestSlot, unknown.dataConfidence = nil, "partial"
unknown.deltaRaw, unknown.baselineScore = nil, nil
unknown.unknownReasons = {
    "observationAgeUnknown",
    "enchantInclusionUnverified:candidate",
    "enchantInclusionUnverified:ChestSlot",
}
render(unknown, L.comparisonUnknown .. " punti", {
    current = L.upgradeUnknownSlot,
    replaces = L.upgradeUnknownSlot,
    status = L.upgradePartialScore,
    body = L.comparisonDataPartial,
    tint = addon.Theme.colors.gold,
})

contains(view.comparison.body:GetText(), L.comparisonAgeUnknown)
contains(view.comparison.body:GetText(), L.comparisonEnchantInclusionUnknown)
local simulated = measured(2, "physical")
render(simulated, "+2.00 punti", { label = L.comparisonSimulation:format(L.upgradeModes.physical) })
local incomplete = measured(3)
incomplete.deltaPartial, incomplete.partial, incomplete.dataConfidence = true, true, "partial"
incomplete.modelKind, incomplete.modelConfidence = "specific", "heuristic"
local alternative = measured(30)
alternative.slot, alternative.deltaPartial, alternative.effectPartial = "HeadSlot", true, true
alternative.dataConfidence = "partial"
incomplete.partialAlternative = alternative
render(incomplete, "+3.00 punti", {
    label = L.comparisonAlternative,
    status = L.upgradePartialScore,
    body = L.comparisonAlternativeDetail:format(L.equipmentSlots.HeadSlot, "+30.00 punti", "20.00", "50.00"),
    tint = addon.Theme.colors.gold,
})
contains(view.comparison.body:GetText(), L.comparisonHeuristic)
contains(view.comparison.body:GetText(), L.upgradeEffectUnknown)

local bag = bagResult(10, 14)
bag.metric, bag.delta, bag.baseline, bag.value = nil, -999, 999, 0
render(bag, "+4 posti", { status = L.comparisonCapacityPositive, current = "Borsa attuale" })
contains(view.comparison.summary:GetText(), "capienza da 10 a 14")
assert(not view.comparison.summary:GetText():find("punti", 1, true))
assert(not view.comparison.candidate.rows[1].detail:GetText():find("Livello oggetto", 1, true))
render(bagResult(14, 10), "-4 posti", { status = L.comparisonCapacityNegative, body = L.upgradeBagOccupied })
render(bagResult(10, 10), "0 posti", { status = L.comparisonEqualCapacity })
render(bagResult(0, 10, true), "+10 posti", {
    status = L.comparisonBagSearchPartial,
    label = L.activityEstimate,
    current = L.upgradeEmptySlot,
    replaces = L.upgradeEmptySlot,
    body = L.comparisonBagPartial,
})
render(
    bagResult(10, 12, false, true),
    "+2 posti",
    { current = L.pickerUnknownItem, replaces = L.pickerUnknownItem }
)

-- A quest/loot projection retains the same canonical object through merge.
local revisionService = addon.Upgrades.new({ character = "fixture" })
local reward = measured(5)
reward.item.link = "item:13:42"
revisionService:stampPersonalResult(reward, { own = true })
local legacy = {
    id = reward.item.id,
    name = reward.item.name,
    delta = reward.delta,
    slot = reward.slot,
    comparisonResult = reward,
}
local quest = { kind = "quest", id = 42, name = "Prova", reward = legacy }
local _, rows = addon.UpgradeSuggestions.merge(nil, { quests = { quest }, dungeons = {} })
equal(rows[1].comparisonResult, reward)
service.currentPersonalResult = function(_, result)
    return revisionService:currentPersonalResult(result)
end
render(reward, "+5.00 punti", { entry = rows[1] })

-- Keep the exact same published row and snapshot across invalidation.
local target, activityTarget
local highlights = addon.DashboardHighlights.new(parent, function(_, _, value)
    target = value
end, function() end, function()
    return revisionService
end)
local published = { all = { quest }, quests = { quest }, hasJournal = true }
local activityCore = {
    platform = core.platform,
    upgrades = revisionService,
    activities = {
        snapshot = function()
            return published
        end,
    },
    groups = {
        ready = function()
            return true
        end,
    },
}
-- Quest recommendations live in Progressione › Esperienza.
local activity = addon.RewardExperienceView.new(activityCore, parent, parent, nil, function(row, selectedItem)
    activityTarget = { row = row, item = selectedItem }
end)
activity.scroll:SetWidth(600)
activity:setMode("quests")
activity.questScroll:SetWidth(220)
local function renderPublished(expected)
    highlights:drawActivities(700, published.all)
    local tile = highlights.tiles[1]
    equal(tile.benefit:GetText():find(expected, 1, true) ~= nil, true)
    equal(tile.row, quest)
    equal(tile.reward, legacy)
    equal(tile.itemLink, reward.item.link)
    equal(tile.source:GetText(), quest.name)
    assert(tile.itemIcon:IsShown() and tile.compare:IsShown())
    tile.compare.scripts.OnClick(tile.compare)
    equal(target.result, reward)
    activity:refresh(true)
    equal(activity.selectedQuest, quest)
    local found
    for _, panel in ipairs(activity.details.panels) do
        for _, row in ipairs(panel.rows) do
            if row.itemLink == reward.item.link and row:IsShown() then
                contains(row.sub:GetText(), expected)
                contains(row.sub:GetText(), L.activityDetailGuaranteed)
                if expected == L.comparisonUpdating then
                    assert(not row.sub:GetText():find("+5.00", 1, true))
                end
                found = row
            end
        end
    end
    assert(found and found.itemIcon:IsShown())
    assert(activity.compare:IsShown())
    activity.compare.scripts.OnClick(activity.compare)
    equal(activityTarget.row, quest)
    equal(activityTarget.item, legacy)
    view.screen, view.page = "personal", 1
    view.personalProjection = { pages = { rows } }
    view:refreshList()
    local row = view.rows[1]
    if expected == L.comparisonUpdating then
        contains(row.title:GetText(), expected)
    else
        -- The gain column is the share of the whole worn score.
        equal(row.gain:GetText(), addon.ComparisonPresentation.percent(reward) or "+5.0")
    end
    contains(row.detail:GetText(), quest.name)
    equal(row.control.itemLink, reward.item.link)
    assert(row.control:IsShown() and row.action:IsShown())
    if expected == L.comparisonUpdating then
        assert(not row.gain:GetText():find("+5", 1, true))
        equal(row.replaces:GetText(), "")
    end
    return row
end
renderPublished("+5.00 punti")
assert(revisionService:currentPersonalResult(reward))
revisionService:dirty(true)
assert(not revisionService:currentPersonalResult(reward))
local staleRow = renderPublished(L.comparisonUpdating)
assert(not highlights.tiles[1].benefit:GetText():find("+5.00", 1, true))
local refreshed = measured(8)
refreshed.item.link = reward.item.link
revisionService:stampPersonalResult(refreshed, { own = true })
local variant = measured(9)
variant.item.link = "item:13:99"
revisionService:stampPersonalResult(variant, { own = true })
assert(variant.item.id == reward.item.id and variant.item.link ~= reward.item.link)
nextResult = refreshed
local before = comparisons
local compare = service.compare
service.compare = function(self, input, ...)
    equal(input, reward.item.link)
    return compare(self, input, ...)
end
staleRow.control.scripts.OnClick(staleRow.control)
equal(view.result, refreshed)
equal(comparisons, before + 1)
view:compare(target.result.item.link, nil, nil, target.source, nil, target.result)
equal(view.result, refreshed)
equal(comparisons, before + 2)
view:compare(
    activityTarget.item.comparisonResult.item.link,
    nil,
    nil,
    activityTarget.row,
    nil,
    activityTarget.item.comparisonResult
)
equal(view.result, refreshed)
equal(comparisons, before + 3)
service.compare = compare
noMaterialization(reward)
noMaterialization(refreshed)
noMaterialization(variant)
service.currentPersonalResult = nil

-- The artisan presentation reuses the result; order actions retain their
-- independent fresh gate in the real service (tested in upgrades.lua).
local offerResult = measured(6)
render(
    offerResult,
    "+6.00 punti",
    { entry = { input = offerResult.item.id, comparison = offerResult, offer = { member = "Artigiano" } } }
)
equal(checks, 1)
-- A legitimate service invalidation can provide a new result once, never a
-- second comparison for formatting. Subsequent refresh reuses it.
nextResult = measured(7)
service.revision = service.revision + 1
local beforeRefresh = comparisons
view:refresh()
equal(comparisons, beforeRefresh + 1)
equal(view.result, nextResult)
contains(view.comparison.summary:GetText(), "+7.00 punti")
view:refresh()
equal(comparisons, beforeRefresh + 1)
noMaterialization(nextResult)
view.comparison:render(nil, nil, "upgradeNotComparable")
assert(not view.comparison.summary:IsShown())
contains(view.comparison.body:GetText(), L.upgradeNotComparable)
-- U13-2: exercise the guild list widgets and their actual click callbacks.
local allowed, orders, authorizationChecks = false, 0, 0
service.canOrder = function()
    authorizationChecks = authorizationChecks + 1
    return allowed
end
view.openOrder = function()
    orders = orders + 1
end
service.currentPersonalResult = function(_, result)
    return revisionService:currentPersonalResult(result)
end
core.gearOffers.find = function(_, _, id)
    return core.gearOffers.fixtureListings[id]
end
for _, screen in ipairs({ "gear", "offers" }) do
    local first, second = measured(6), measured(9)
    first.item.link, second.item.link = "item:13:42", "item:13:99"
    revisionService:stampPersonalResult(first, { own = true })
    revisionService:stampPersonalResult(second, { own = true })
    local a = { owner = "other", id = 101, variant = first.item.link }
    local b = { owner = "other", id = 102, variant = second.item.link }
    core.gearOffers.fixtureListings = { [101] = a, [102] = b }
    local function entry(result, listing)
        return {
            item = screen == "gear" and result.item or result.item.id,
            listing = screen == "gear" and listing or nil,
            member = "Artigiano",
            comparison = result,
        }
    end
    view.screen, view.page = screen, 1
    view.entries = { entry(first, a), entry(second, b) }
    view:refreshList()
    equal(view.rows[1].gain:GetText(), addon.ComparisonPresentation.percent(first) or "+6.0")
    equal(view.rows[2].gain:GetText(), addon.ComparisonPresentation.percent(second) or "+9.0")
    contains(view.rows[1].detail:GetText(), "Artigiano")
    equal(view.rows[1].control.itemLink, first.item.link)
    equal(view.rows[2].control.itemLink, second.item.link)
    local calls = comparisons
    view.rows[1].control.scripts.OnClick(view.rows[1].control)
    equal(view.query, first.item.link)
    equal(view.result, first)
    equal(comparisons, calls)
    equal(orders, 0)
    if screen == "offers" then
        local checked = authorizationChecks
        view.orderButton.scripts.OnClick(view.orderButton)
        equal(authorizationChecks, checked + 1)
        equal(orders, 0)
    end
    revisionService:dirty(true)
    service.revision = service.revision + 1
    local fresh = measured(8)
    fresh.item.link = first.item.link
    revisionService:stampPersonalResult(fresh, { own = true })
    nextResult = fresh
    view:refresh()
    equal(view.result, fresh)
    equal(view.query, first.item.link)
    contains(view.comparison.summary:GetText(), "+8.00 punti")
    assert(not view.comparison.summary:GetText():find("+6.00", 1, true))
    equal(orders, 0)
    view.screen, view.page = screen, 1
    view.entries = { entry(first, a), entry(second, b) }
    view:refreshList()
    contains(view.rows[1].title:GetText(), L.comparisonUpdating)
    contains(view.rows[2].title:GetText(), L.comparisonUpdating)
    equal(view.rows[1].gain:GetText(), "")
    equal(view.rows[1].control.itemLink, first.item.link)
    equal(view.rows[2].control.itemLink, second.item.link)
    noMaterialization(first)
    noMaterialization(second)
end
-- R1: actual GearOffers service with a suspended scan and changing listing identity.
local offerCore = {
    character = "fixture",
    roster = { members = { fixture = { name = "Fixture" }, other = { name = "Other" } } },
    guild = { gearOffers = {} },
    upgrades = service,
}
local gearService = addon.GearOffers.new(offerCore)
service.loadout = function()
    return {}
end
service.measure = function(_, itemVariant)
    local result = measured(6)
    result.item.link = itemVariant
    revisionService:stampPersonalResult(result, { own = true })
    return result
end
service.loadoutBoth, service.measureBoth = service.loadout, service.measure
service.resolve = function(_, itemVariant)
    local result = measured(6)
    result.item.link = itemVariant
    return result.item
end
local now = core.platform:serverTime()
for i = 1, 15 do
    local listing = {
        owner = "other",
        id = i,
        variant = "item:" .. i .. ":42",
        state = "A",
        changed = now,
        expires = now + 60,
    }
    offerCore.guild.gearOffers["other/" .. i] = listing
end
local scan = gearService:options(nil, now)
assert(scan.worker and coroutine.status(scan.worker) == "suspended")
scan = gearService:options(scan, now)
equal(#scan.rows, 15)
local prior = scan.rows
core.gearOffers, core.character, core.roster = gearService, "fixture", offerCore.roster
gearService.outbox, gearService.nextProbe = {}, math.huge
view.screen, view.page, view.gearScan = "gear", 1, scan
view:read()
view:refreshList()
local clicked = view.visible[1]
view.rows[1].control.scripts.OnClick(view.rows[1].control)
equal(view.query, clicked.listing.variant)
equal(view.result, clicked.comparison)
assert(view.sourceButton:IsShown())
service.revision = service.revision + 1
scan = gearService:options(scan, now)
assert(scan.worker)
equal(scan.rows, prior)
-- Withdraw one listing during the suspended scan, leaving 14.
local removed = clicked.listing
removed.state = "X"
gearService.cache = nil
view:refresh()
assert(not view.sourceButton:IsShown())
view.sourceButton.scripts.OnClick(view.sourceButton)
view.screen, view.gearScan, view.entries = "gear", scan, prior
view:read()
scan = view.gearScan
assert(scan.worker)
equal(scan.rows, nil)
equal(view.entries, nil)
view:refreshList()
assert(not view.rows[1].control:IsShown())
scan = gearService:options(scan, now)
equal(#scan.rows, 14)
-- Expiration invalidates even without a revision change.
assert(removed.id ~= 2)
offerCore.guild.gearOffers["other/2"].expires = now + 1
gearService.cache = nil
scan = gearService:options(scan, now)
scan = gearService:options(scan, now)
scan = gearService:options(scan, now + 1)
assert(scan.worker)
equal(scan.rows, nil)
scan = gearService:options(scan, now + 1)
equal(#scan.rows, 13)
offerCore.character = "other"
scan = gearService:options(scan, now + 1)
assert(scan.worker)
equal(scan.rows, nil)
scan = gearService:options(scan, now + 1)
equal(#scan.rows, 13)
assert(scan.rows[1].own)
offerCore.roster = { members = { fixture = { name = "Fixture" } } }
scan = gearService:options(scan, now + 1)
equal(#scan.rows, 0)
equal(scan.owner, "other")
equal(scan.roster, offerCore.roster)
equal(scan.service, gearService)
equal(gearService:options(scan, now + 1), scan)
-- Actual detail action visibility and callback guard for a withdrawn listing.
core.gearOffers = gearService
core.character = "fixture"
offerCore.character = "fixture"
core.roster = offerCore.roster
view.screen = "compare"
view.gearListing = removed
view.origin = nil
view.offer = nil
view:refresh()
assert(not view.sourceButton:IsShown())
view.sourceButton.scripts.OnClick(view.sourceButton)
assert(not view.sourceButton:IsShown())
-- Inbox card -> actual UI notice handler -> actual upgrade view.
core.ready = function()
    return true
end
core.identity = { key = "fixture-guild" }
core.settings = {}
service.offersChunk = function()
    return nil, {}, 0
end
service.crafted = {}
local noticeUI = setmetatable({ core = core, tabs = { upgrades = true }, upgrades = view }, addon.UI)
noticeUI.refresh = function() end
parent:SetWidth(900)
local inbox = addon.InboxView.new(core, parent, makeWidget(), function(notice)
    noticeUI:openNotice(notice)
end)
-- The options that are on by default turn off and on again.
local optionSettings = core.settings
for _, name in ipairs({ "groupSounds", "eventPersistent" }) do
    local control = inbox[name].control
    for _, expected in ipairs({ false, true }) do
        control:SetChecked(expected)
        control.scripts.OnClick(control)
        equal(addon.Notifications.preferences(optionSettings)[name] ~= false, expected)
    end
end
local sent = 0
core.sendAddon = function()
    sent = sent + 1
    error("notice sent transport")
end
local noticeResult = measured(7)
noticeResult.item.link = "item:13:42"
revisionService:stampPersonalResult(noticeResult, { own = true })
local function clickNotice(key, entity)
    local stamp = assert(core.platform:serverTime())
    core.settings.notices =
        { fixture = { { key = key, entity = entity, at = stamp, guild = core.identity.key } } }
    inbox:refresh()
    local card = inbox.cards[1]
    assert(card.notice)
    card.scripts.OnClick(card)
end
local noticeComparisons = 0
service.compare = function(_, input)
    noticeComparisons = noticeComparisons + 1
    if input == "13" or input:match("^item:13:") then
        return noticeResult
    end
end
clickNotice("noticeRecipeUpgrade", "13")
equal(view.screen, "offers")
equal(noticeComparisons, 0)
clickNotice("noticeRecipeUpgrade", noticeResult.item.link)
equal(view.screen, "compare")
equal(view.query, noticeResult.item.link)
equal(view.result, noticeResult)
assert(not view.orderButton:IsShown() and not view.sourceButton:IsShown())
revisionService:dirty(true)
service.revision = service.revision + 1
local updated = measured(2)
updated.item.link = noticeResult.item.link
revisionService:stampPersonalResult(updated, { own = true })
noticeResult = updated
view:refresh()
equal(view.result, updated)
clickNotice("noticeRecipeUpgrade", noticeResult.item.link)
equal(view.result, updated)
clickNotice("noticeRecipeUpgrade", "item:13:99")
equal(view.screen, "offers")
clickNotice("noticeRecipeUpgrade", "999")
equal(view.screen, "offers")
clickNotice("noticeCraftOpportunity", "13")
equal(view.screen, "crafts")
local stamp = core.platform:serverTime()
core.settings.notices = {
    fixture = {
        { key = "noticeRecipeUpgrade", entity = noticeResult.item.link, at = stamp, guild = "other-guild" },
        {
            key = "noticeRecipeUpgrade",
            entity = noticeResult.item.link,
            at = stamp - 31 * 86400,
            guild = core.identity.key,
        },
    },
}
inbox:refresh()
assert(not inbox.cards[1].notice)
equal(sent, 0)
inbox.filter:SetText("")
inbox.markRead:SetText("")
inbox.pane:Hide()
parent:Hide()

-- Actual recipient list presentation: no cross-model point totals or stale gains.
local recipientResult = measured(15)
view.screen, view.page, view.initial, view.pending = "recipients", 1, nil, 0
view.entries = {
    {
        member = "Relative",
        comparison = recipientResult,
        rankLevel = 30,
        rankMethod = "relative",
        rankRelative = 0.15,
    },
    { member = "Evidence", comparison = recipientResult, rankLevel = 30, rankMethod = "evidence" },
    { member = "Unknown", comparison = recipientResult, rankMethod = "unclassified" },
}
view:refreshList()
local function recipientRow(index)
    local row = view.rows[index]
    return row.title:GetText() .. " · " .. row.detail:GetText() .. " · " .. row.gain:GetText()
end
contains(recipientRow(1), L.upgradeRecipientLevel:format(30))
contains(recipientRow(1), "+15.00%")
contains(recipientRow(2), L.upgradeRecipientEvidence)
assert(not recipientRow(2):find("+15", 1, true))
contains(recipientRow(3), L.upgradeRecipientUnclassified)
assert(not recipientRow(3):find("+15", 1, true))
noMaterialization(recipientResult)

-- Real recipient view and service snapshot gate, with simulated widget and item evidence.
local recipientService = addon.Upgrades.new(core)
core.upgrades = recipientService
local peer = { guid = "peer", target = "Receiver" }
core.visibleMembers = function()
    return { peer }
end
assert(not parent:IsVisible(), "the previous notification host must stay hidden")
local recipientHost = makeWidget()
local recipientView = addon.UpgradeView.new(core, recipientHost, makeWidget())
assert(recipientView.pane:IsShown() and recipientView.pane:IsVisible())
local exact = "item:13:42"
local otherExact = "item:13:99"
local recommended = measured(15)
recommended.item.link = exact
local otherRecommended = measured(22)
otherRecommended.item.link = otherExact
local function publish(input, result)
    local row = {
        guid = peer.guid,
        member = peer.target,
        comparison = result,
        rankLevel = 30,
        rankAge = 10,
        rankMethod = "evidence",
    }
    recipientService.recipientResults[input] = {
        owner = core.character,
        roster = core.roster,
        revision = recipientService.revision,
        input = input,
        untilAt = core.platform:time() + 15,
        rows = { row },
    }
end
publish(exact, recommended)
publish(otherExact, otherRecommended)
recipientService.compare = function()
    error("recipient click must not use a manual comparison")
end
local function clickRecipient(input, expected)
    recipientView.recipientItem = { link = input }
    recipientView:load("recipients")
    assert(recipientView.rows[1].control:IsShown())
    recipientView.rows[1].control.scripts.OnClick(recipientView.rows[1].control)
    equal(recipientView.screen, "compare")
    equal(recipientView.query, input)
    equal(recipientView.result, expected)
    assert(not recipientView.modeMenu:IsShown())
    assert(not recipientView.orderButton:IsShown())
    noMaterialization(expected)
end
clickRecipient(exact, recommended)
clickRecipient(otherExact, otherRecommended)
recipientService:dirty()
recipientView:refresh()
equal(recipientView.result, nil)
assert(not recipientView.comparison.pane:IsShown())
recipientView:load("recipients")
assert(not recipientView.rows[1].control:IsShown())
publish(otherExact, otherRecommended)
recipientView:load("recipients")
assert(recipientView.rows[1].control:IsShown())
recipientService.recipientResults[otherExact].untilAt = core.platform:time()
recipientView:refresh()
assert(not recipientView.rows[1].control:IsShown())
equal(sent, 0)

-- A refresh lease follows the visible recipient detail and stops on page/hide.
equal(recipientService.recipientRequest.input, otherExact)
recipientView:load("crafts")
equal(recipientService.recipientRequest, nil)
recipientView:load("recipients")
equal(recipientService.recipientRequest.input, otherExact)
recipientView.pane:Hide()
recipientView.pane.scripts.OnHide(recipientView.pane)
equal(recipientService.recipientRequest, nil)
recipientView:refresh()
equal(recipientService.recipientRequest, nil)
recipientView.pane:Show()
recipientView:refresh()
equal(recipientService.recipientRequest.input, otherExact)
equal(sent, 0)

recipientHost:Hide()
assert(recipientView.pane:IsShown() and not recipientView.pane:IsVisible())
recipientView:refresh()
equal(recipientService.recipientRequest, nil)
equal(sent, 0)
