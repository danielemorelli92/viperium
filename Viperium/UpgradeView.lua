local _, addon = ...
-- Equipaggiamento: the page itself and its refresh. Its controls are in
-- UpgradeControls.lua, its lists in UpgradeList.lua, the first look in
-- UpgradeBoard.lua.
local L, Theme = addon.L, addon.Theme
local Picker = addon.NamePicker
local P = addon.ComparisonPresentation
local View = addon.UpgradeView
local personalMember, sourceCaption = View.ui.personalMember, View.ui.sourceCaption

function View.new(core, parent, heading, order, openSource, activeSlotPilot, go)
    if not addon.pageAvailable("upgrades") then
        return
    end
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -9)
    pane:SetPoint("BOTTOMRIGHT", -22, 16)
    local self = setmetatable({
        core = core,
        pane = pane,
        screen = "personal",
        page = 1,
        openOrder = order,
        openSource = openSource,
        activeSlotPilot = activeSlotPilot == true,
        go = go,
    }, View)
    -- The automatic scan of the login preload, when it ran.
    self.inventory = self.activeSlotPilot and core.upgrades:takePreloadScan() or nil
    -- What the preload read is shown at once, even before its pass is over.
    self.preloadHandover = self.inventory ~= nil or nil
    self:addStrip()
    self:addTable()
    if self.activeSlotPilot then
        self:addMenus()
    end
    self:addComparison()
    if self.activeSlotPilot and go then
        self:addBoard()
    end
    -- The scan of the player's list works a slice every frame while it runs, not
    -- only on the half-second refresh; the list is drawn again when a pass ends.
    pane:SetScript("OnUpdate", function()
        self:pumpPersonal()
    end)
    pane:HookScript("OnSizeChanged", function()
        self:fitModeMenu()
        if self.core:verified() and self.screen ~= "compare" then
            self:redrawList()
        end
    end)
    pane:HookScript("OnHide", function()
        local service = self.core.upgrades
        if service.requestRecipients then
            service:requestRecipients(nil)
        end
    end)
    return self
end

function View:load(screen, deferRefresh)
    if not addon.pageAvailable("upgrades") then
        return
    end
    if self.itemDetail then
        self.itemDetail:close()
    end
    if screen ~= self.screen then
        self.entries, self.offerScan, self.pending, self.initial = nil, nil, nil, nil
    end
    if screen ~= "compare" then
        self.journalOrigin = nil
        if self.screen == "compare" then
            self.query, self.offer, self.recipient, self.origin = nil, nil, nil, nil
            self.recipientSnapshot, self.gearListing, self.mode, self.effectsOpen = nil, nil, nil, nil
            self.result, self.issue, self.candidate, self.effects, self.orderable = nil, nil, nil, nil, nil
        end
        self.selectedResult, self.compareSelection = nil, nil
    end
    if self.screen ~= screen then
        self.guideID = nil
    end
    self.screen, self.page, self.lastRevision, self.nextRefresh = screen, 1, nil, nil
    self.picker:close()
    if not deferRefresh then
        self:refresh()
    end
end

-- Another character or another service: nothing of what was read holds.
local function forgetReading(self)
    self:clearPersonalSelection()
    self.compareSelection, self.autoSnapshot, self.autoName = nil, nil, nil
    self.inventory, self.personalOfferScan, self.personalOffers, self.personalProjection = nil, nil, nil, nil
    self.personalOffersRevision, self.personalOffersRetry = nil, nil
    self.offerScan, self.query, self.recipient, self.offer, self.origin = nil, nil, nil, nil, nil
    self.selectedResult, self.recipientSnapshot = nil, nil
    self.gearScan, self.gearDraft, self.gearListing, self.gearStatus = nil, nil, nil, nil
    self.screen, self.page = "personal", 1
end

-- A profile chosen by hand is of one character and class.
local function checkSelection(self)
    local selection = self.manualSelection
    local member = selection and personalMember(self.core)
    if
        selection
        and (not member or selection.owner ~= self.core.character or selection.classID ~= member.classID)
    then
        self:clearPersonalSelection()
        self.compareSelection = nil
        if self.screen == "compare" then
            self.screen = "personal"
        end
    end
end

-- The gear of the members is asked for only while the page shows who could use
-- an item.
local function askRecipients(self, ready)
    local service = self.core.upgrades
    if not service.requestRecipients then
        return
    end
    local open = ready and self.pane:IsShown() and (not self.pane.IsVisible or self.pane:IsVisible())
    service:requestRecipients(
        open
                and (self.screen == "recipients" and self.recipientItem.link or self.screen == "compare" and self.recipientSnapshot and self.query)
            or nil
    )
end

-- The controls over the content, by the list or the comparison on screen.
local function placeControls(self, now)
    local compare = now.compare
    local back = self.screen == "recipients"
        or self.screen == "crafts"
        or compare and (self.recipient ~= nil or (self.query or "") ~= "")
    -- The bar leads back from a comparison; choosing an item by hand is off for
    -- now (DECISIONS.md), so the numbers start at the top.
    local plain = compare and self.board ~= nil
    self.backButton:SetShown(now.ready and back and not plain or false)
    self.compareButton:ClearAllPoints()
    self.compareButton:SetPoint("TOPLEFT", back and 104 or 0, -42)
    self.modeMenu:ClearAllPoints()
    self.modeLeft = plain and 0 or (back and 104 or 0) + 231
    self.modeMenu:SetPoint("TOPLEFT", self.modeLeft, plain and -4 or -44)
    if self.comparisonTop ~= plain then
        self.comparisonTop = plain
        self.comparison.pane:SetPoint("TOPLEFT", 0, plain and -40 or -80)
    end
    self:fitModeMenu()
    self.gearAction:SetShown(now.gear and self.core.gearOffers.outbox ~= nil)
    self.gearCancel:SetShown(now.gear and self.gearDraft ~= nil)
    Theme.setText(self.gearAction, self.gearDraft and L.gearOfferPublish or L.gearOfferChoose)
    self.compareButton:SetShown(compare and not now.empty and not plain)
    self.dropArea:SetShown(now.empty)
    self.tip:SetShown(not compare)
    self.table:SetShown(not compare)
    self.comparison.pane:SetShown(compare)
end

-- Whether the gear of a member that a row or the comparison shows is too old.
local function recipientExpired(self, compare)
    local service = self.core.upgrades
    local input = self.screen == "recipients"
            and self.entries
            and #self.entries > 0
            and self.recipientItem.link
        or compare and self.recipientSnapshot and self.result and self.query
    return input and not service:recipientCurrent(service.recipientResults[input], input)
end

-- What is read again on its own, now and then, while the page is open.
local function repeats(self, now)
    if not now.compare then
        return self.screen == "personal" or now.gear or self.screen == "recipients" or (self.pending or 0) > 0
    end
    return self.recipientSnapshot or self.issue == "upgradeLoading" or self.result and self.result.item.weapon
end

local function readIfNeeded(self, now)
    local service = self.core.upgrades
    local usesBags = self.screen == "personal"
        or self.screen == "offers"
        or now.gear
        or now.compare and self.query ~= nil
    if
        self.source ~= service
        or self.lastRevision ~= service.revision
        or self.lastOwner ~= self.core.character
        or usesBags and self.lastBagRevision ~= service.bagRevision
        or recipientExpired(self, now.compare)
        or now.time >= (self.nextRefresh or 0) and repeats(self, now)
    then
        self:read()
    end
end

local function refreshComparison(self, now)
    local compare = now.compare
    local reading = compare
        and self.issue == "upgradeLoading"
        and (self.recipientSnapshot or now.time < (self.compareUntil or 0))
    self.comparison.pane:SetShown(compare and not reading and not now.empty)
    self.loading:set(reading and L.upgradeLoading or now.ready and not compare and self.initial or nil)
    self.modeMenu:SetShown(
        compare
            and not self.recipientSnapshot
            and self.query ~= nil
            and self.query ~= ""
            and (not self.result or P.metric(self.result) ~= "capacity")
    )
    self.modeMenu:SetEnabled(not self.compareSelection)
    Picker.caption(
        self.modeMenu,
        self.compareSelection and L.upgradeManualNamed:format(self.compareSelection.name)
            or L.upgradeModes[self.mode or "auto"]
    )
    self.orderButton:SetShown(compare and self.orderable == true)
    self.effectButton:SetShown(compare and self.effects ~= nil and #self.effects > 0)
    local listing = self.gearListing
    local at = listing and self.core.platform:serverTime()
    local offered = compare and at and self.core.gearOffers:find(listing.owner, listing.id, at) == listing
    self.sourceButton:SetShown(compare and (self.origin ~= nil or offered == true))
    if compare and self.origin then
        Theme.setText(self.sourceButton, sourceCaption(self.origin))
    elseif offered then
        Theme.setText(
            self.sourceButton,
            listing.owner == self.core.character and L.recipeCancel or L.recipeContact
        )
    end
end

local function refreshBuildMenu(self, ready)
    local menu = self.pilotBuildMenu
    if not menu then
        return
    end
    local caption = ready and self:manualCaption() or L.upgradeAutomaticPlain
    if menu.selection ~= caption and GameTooltip and GameTooltip:IsOwned(menu) then
        GameTooltip:Hide()
    end
    Picker.caption(menu, caption)
    menu:SetShown(ready and self.screen == "personal")
    if not ready or self.screen ~= "personal" then
        self.pilotSourceMenu:Hide()
    end
end

-- A comparison, or a guild not read yet: no list and no first look.
local function clearList(self)
    if self.itemDetail then
        self.itemDetail:close()
    end
    self.groupingBar:Hide()
    self.groupingLabel:Hide()
    if self.detailEmpty then
        self.detailEmpty:Hide()
    end
    for _, row in ipairs(self.rows) do
        row.control:Hide()
        row.heading:Hide()
        row.band:Hide()
        row.headingHit:Hide()
        row.action:Hide()
        row.groupAction:Hide()
    end
end

function View:refresh()
    if not addon.pageAvailable("upgrades") then
        return
    end
    if self.source and self.source ~= self.core.upgrades then
        forgetReading(self)
    end
    local ready = self.core:verified()
    if ready then
        checkSelection(self)
    end
    askRecipients(self, ready)
    local compare = ready and self.screen == "compare"
    local now = {
        time = self.core.platform:time() or 0,
        ready = ready,
        compare = compare,
        gear = ready and self.screen == "gear",
        -- A comparison without an item to compare.
        empty = compare and (self.query or "") == "" and not self.recipient,
    }
    self:refreshChips(ready)
    placeControls(self, now)
    if ready then
        readIfNeeded(self, now)
    else
        Theme.setText(self.tip, L.craftWaitingRoster)
    end
    refreshComparison(self, now)
    local board = ready and self:onBoard()
    if self.board and not board then
        self.board.frame:Hide()
        self.guide.frame:Hide()
    end
    refreshBuildMenu(self, ready)
    if board then
        self:refreshFirstLook()
    elseif ready and not compare then
        self:refreshList()
    else
        clearList(self)
    end
end
