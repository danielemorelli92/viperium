local _, addon = ...
-- Equipaggiamento: what a click does. The comparison of an item, its detail
-- beside the list, the source of a row, the offers of gear.
local L, Theme = addon.L, addon.Theme
local Catalog, Suggestions = addon.NameCatalog, addon.UpgradeSuggestions
local View = addon.UpgradeView
local ui = View.ui
local personalRowCurrent, sourceChoice = ui.personalRowCurrent, ui.sourceChoice

-- A narrow pane shrinks the role menu so it stays inside the window.
function View:fitModeMenu()
    local width = self.pane:GetWidth() or 0
    local room = width - (self.modeLeft or 231) - 4
    self.modeMenu:SetWidth(width > 0 and math.max(110, math.min(161, room)) or 161)
end

function View:offerGear()
    local gear = self.core.gearOffers
    if self.gearDraft then
        self.gearStatus = gear:change(self.gearDraft.link)
        if self.gearStatus == "gearOfferPublished" then
            self.gearDraft = nil
        end
        self:refresh()
        return
    end
    self.picker:open(L.gearOfferChoose, function(query)
        return gear:choices(query)
    end, function(row)
        self.gearDraft, self.gearStatus = row, nil
        self:refresh()
    end, nil, L.gearOfferBagEmpty)
end

function View:actOnGear(row)
    local core = self.core
    local at = core.platform:serverTime()
    if not at or not core:verified() or core.gearOffers:find(row.owner, row.id, at) ~= row then
        return
    end
    if row.owner == core.character then
        self.gearStatus = core.gearOffers:change(row.variant, true)
        self:load("gear")
    else
        local member = core.roster.members[row.owner]
        local chat = core.platform.api.ChatFrameUtil
        if member and chat then
            core.platform:read(chat.SendTell, member.target)
        end
    end
end

function View:chooseItem()
    local seeds = {}
    for _, craft in ipairs(self.core.upgrades.crafted) do
        seeds[#seeds + 1] = craft.id
    end
    self.picker:open(L.pickerItem, function(query)
        return Catalog.items(self.core, query, seeds)
    end, function(row)
        self:compare(row.link or row.id, nil, self.recipient)
    end, nil, L.pickerItemsEmpty)
end

function View:drop()
    if not self.core:verified() then
        return false
    end
    local platform = self.core.platform
    local item = addon.UpgradeReader.cursorItem(platform)
    if not item then
        return false
    end
    platform:read(platform.api.ClearCursor)
    self:compare(item, nil, self.recipient)
    return true
end

function View:compare(
    input,
    offer,
    recipient,
    origin,
    gearListing,
    selectedResult,
    recipientSnapshot,
    selection,
    journalOrigin
)
    if not addon.pageAvailable("upgrades") then
        return
    end
    self.journalOrigin = journalOrigin
    self.query, self.offer, self.recipient, self.origin =
        addon.trim(tostring(input or "")), offer, recipient, origin
    self.mode, self.effectsOpen = nil, nil
    self.compareSelection = selection
    self.selectedResult = selectedResult
    self.recipientSnapshot = recipientSnapshot
    self.gearListing = gearListing
    self.compareUntil = (self.core.platform:time() or 0) + 12
    self.comparison.pane:SetVerticalScroll(0)
    self:load("compare")
end

function View:journalAlternativeCurrent(entry, snapshot)
    local core = self.core
    local result = entry and entry.comparisonResult
    local log = core.platform.api.C_QuestLog

    return entry
        and entry.journalAlternative
        and entry.source
        and core:verified()
        and result
        and addon.Upgrade.isRecommendation(result)
        and core.upgrades:currentPersonalResult(result) == true
        and core.activities:currentRecommendation(snapshot, entry.source)
        and log
        and core.platform:read(log.IsOnQuest, entry.source.id) == true
end

function View:comparePersonalEntry(entry)
    local journalOrigin

    if entry.journalAlternative then
        local saved = self.personalProjection
        if not saved or not self:journalAlternativeCurrent(entry, saved.activity) then
            return
        end
        journalOrigin = { entry = entry, snapshot = saved.activity }
    end

    self:compare(
        entry.input,
        entry.offer,
        nil,
        entry.source,
        entry.gearListing,
        entry.comparisonResult or entry.comparison,
        nil,
        self.manualSelection,
        journalOrigin
    )
end

function View:openEntry(entry)
    if not entry or entry.section or entry.cached then
        return
    end
    if self.screen == "personal" then
        if
            self.manualSelection
            and (
                not Suggestions.activePilotCurrent(self.core.upgrades, self.inventory)
                or not self.core.upgrades:currentPersonalResult(
                    entry.comparisonResult or entry.comparison,
                    self.manualSelection
                )
            )
        then
            return
        end
        local result = entry.comparisonResult or entry.comparison
        if self.activeSlotPilot and result and result.contractVersion == 1 and self.personalProjection then
            if self:openPersonalDetail(entry) then
                self:placeDetail()
                self:coverList()
            end
        else
            self:comparePersonalEntry(entry)
        end
    elseif self.screen == "gear" then
        self:compare(entry.listing.variant, nil, nil, nil, entry.listing, entry.comparison)
    elseif self.screen == "offers" then
        self:compare(entry.comparison.item.link or entry.item, entry, nil, nil, nil, entry.comparison)
    elseif self.screen == "crafts" then
        self.recipientItem = entry
        self:load("recipients")
    elseif self.screen == "recipients" then
        local input = self.recipientItem.link
        local result = self.core.upgrades:recipientComparison(input, entry)
        if result then
            self:compare(input, nil, entry, nil, nil, result, true)
        else
            self:refresh()
        end
    end
end

function View:openEntrySource(entry)
    if not entry then
        return
    end
    if entry.sourceChoices then
        return self:choosePersonalSource(entry)
    end
    if self.screen == "personal" and not personalRowCurrent(self, entry) then
        return
    end
    if entry.listing or entry.gearListing then
        self:actOnGear(entry.listing or entry.gearListing)
    elseif entry.source then
        if entry.journalAlternative then
            local saved = self.personalProjection
            if saved and self:journalAlternativeCurrent(entry, saved.activity) then
                self.openSource(entry.source, saved.activity)
            end
        else
            self.openSource(entry.source)
        end
    elseif entry.offer and self.core.upgrades:canOrder(entry.offer) then
        self.openOrder(entry.offer)
    else
        self:openEntry(entry)
    end
end

function View:personalSourceCurrent(entry, saved, kind, projection)
    local core = self.core
    if
        not entry
        or not core:verified()
        or self.screen ~= "personal"
        or not self.pane:IsShown()
        or self.pane.IsVisible and not self.pane:IsVisible()
        or self.personalProjection ~= saved
        or self.pilotKind ~= kind
        or self.pilotProjection ~= projection
        or not Suggestions.activePilotCurrent(core.upgrades, self.inventory)
    then
        return false
    end
    for _, row in pairs(self.visible or {}) do
        if row == entry then
            return true
        end
    end
    -- A row scrolled off the screen is still one of the list.
    for _, page in ipairs(projection and projection.pages or {}) do
        for _, row in ipairs(page) do
            if row == entry then
                return true
            end
        end
    end
    -- The action of a source group header acts for its first row.
    return self.groupEntries ~= nil and self.groupEntries[entry] == true
end

function View:dispatchPersonalSource(entry, choice, saved, kind, projection)
    if not choice or not self:personalSourceCurrent(entry, saved, kind, projection) then
        return
    end
    local core, action = self.core, choice.action
    if action.journalAlternative and not self:journalAlternativeCurrent(action, saved.activity) then
        return
    end
    if action.gearListing then
        self:actOnGear(action.gearListing)
    elseif action.offer then
        if core.upgrades:canOrder(action.offer) then
            self.openOrder(action.offer)
        end
    elseif
        action.source
        and core.activities:currentRecommendation(saved.activity, action.source)
        and (not choice.questID or addon.RewardEquipmentReader.rewardQuestAvailable(core, choice.questID))
    then
        self.openSource(action.source, saved.activity)
    end
end

-- Opens the item detail on `entry`. While a pass runs the detail of a row
-- the player picks shows as updating (no action) until the pass publishes;
-- `strict` (the automatic pick of a wide pane) opens only a current one.
function View:openPersonalDetail(entry, strict)
    local saved, kind, projection = self.personalProjection, self.pilotKind, self.pilotProjection
    local scan, service, selection = self.inventory, self.core.upgrades, self.manualSelection
    local result = entry.comparisonResult or entry.comparison
    local function current(e, s, r)
        return e == entry
            and s == saved
            and r == result
            and (e.comparisonResult or e.comparison) == r
            and self.core.upgrades == service
            and self.inventory == scan
            and scan ~= nil
            and not scan.worker
            and not self.initial
            and type(scan.rows) == "table"
            and saved.inventory == scan.rows
            and saved.selection == selection
            and scan.selection == selection
            and self.manualSelection == selection
            and self:personalSourceCurrent(entry, saved, kind, projection)
            and service:currentPersonalResult(r, selection) == true
    end
    local function visibleChoice(route)
        if selection or not route or not route.action then
            return
        end
        for _, choice in ipairs(entry.sourceChoices or {}) do
            if choice.route == route and choice.action == route.action then
                return choice
            end
        end
        if not entry.sourceChoices and route.action == entry and (not kind or kind == route.kind) then
            return sourceChoice(route)
        end
    end
    local function canShow(e, s, r)
        return e == entry
            and s == saved
            and r == result
            and (e.comparisonResult or e.comparison) == r
            and self.personalProjection == saved
            and self.core.upgrades == service
            and self.inventory == scan
            and scan ~= nil
            and not self.initial
            and saved.selection == selection
            and self.manualSelection == selection
            and (
                personalRowCurrent(self, e)
                or self:refreshingList(saved) and r.personalOwner == self.core.character
            )
    end
    if not current(entry, saved, result) and (strict or not canShow(entry, saved, result)) then
        return false
    end
    if not self.itemDetail then
        self.itemDetail = addon.UpgradeItemDetailView.new(self.core.platform, self.pane)
    end
    local detail = self.itemDetail
    detail.platform = self.core.platform
    local callbacks = {
        isCurrent = current,
        canShow = not strict and canShow or nil,
        canRoute = function(route)
            return visibleChoice(route) ~= nil
        end,
        onRoute = function(route, e, s, r)
            if not current(e, s, r) then
                return
            end
            self:dispatchPersonalSource(entry, visibleChoice(route), saved, kind, projection)
        end,
        onCompare = function(e, s, r)
            if not current(e, s, r) then
                return
            end
            self.itemDetail:close()
            self:comparePersonalEntry(entry)
        end,
        rolePercents = function(_, r)
            return self:rolePercents(r)
        end,
        describe = function(id, source)
            return addon.ItemSources.describe(self.core, id, source)
        end,
        places = addon.ItemSources.places,
        openPlace = function(how, map)
            addon.ItemSources.open(self.core, how, map)
        end,
        onBack = function()
            if self.covered then
                self.covered = nil
                self:refresh()
            end
        end,
    }
    -- The same item from a list made again: the panel takes the new row and
    -- is drawn again only when what it shows changed.
    if detail.pane:IsShown() and detail:rebind(entry, saved, callbacks) then
        return true
    end
    return detail:open(entry, saved, callbacks)
end

function View:choosePersonalSource(entry)
    local choices = entry.sourceChoices
    local saved, kind, projection = self.personalProjection, self.pilotKind, self.pilotProjection
    local function choose(choice)
        self:dispatchPersonalSource(entry, choice, saved, kind, projection)
    end
    if #choices == 1 then
        choose(choices[1])
    else
        self.picker:open(L.upgradeChooseSource, function(query)
            local matches = {}
            query = query:lower()
            for _, choice in ipairs(choices) do
                if choice.name:lower():find(query, 1, true) then
                    matches[#matches + 1] = choice
                end
            end
            return matches
        end, choose)
    end
end

function View:renderComparison()
    local hasEffects = self.effects and #self.effects > 0
    local issue = self.issue
    if
        issue == "upgradeLoading"
        and not self.recipientSnapshot
        and (self.core.platform:time() or 0) >= (self.compareUntil or 0)
    then
        issue = "upgradeItemUnreadable"
    end
    -- The verdict compares roles only for your own character.
    self.comparison.roles = self.result
        and not self.recipient
        and not self.recipientSnapshot
        and self:rolePercents(self.result)
    self.comparison:render(
        self.result,
        self.candidate,
        issue,
        self.recipient,
        self.effectsOpen and self.effects
    )
    self.effectButton:SetShown(hasEffects == true)
    Theme.setText(self.effectButton, self.effectsOpen and L.upgradeHideEffects or L.upgradeEffects)
end
