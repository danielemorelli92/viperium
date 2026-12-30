local _, addon = ...
-- Equipaggiamento: the reading of the player's own list. One pass of the
-- catalogue scan, of the activities, of the offers and of the pieces of the
-- guild; when any of them brings something new the list is made again.
local L, Suggestions = addon.L, addon.UpgradeSuggestions
local View = addon.UpgradeView
local personalPages = View.ui.personalPages

-- Seconds the first list waits for the first pass of the scan and for the
-- secondary scans; past them the page shows what is there.
local firstListWait = 2

-- The scan waits for the new build; the last list stays, as updating.
local function awaitBuild(self, now)
    if not self:refreshingList(self.personalProjection) then
        self.inventory, self.personalProjection, self.pilotProjection = nil, nil, nil
    end
    self.initial, self.pending = nil, self.personalProjection and 1 or nil
    self.nextRefresh = now + 0.5
end

local function readActivities(self, reading)
    if reading.selection then
        -- The activity scan keeps its snapshot current; the pass for the
        -- profile scores the quest rewards of that snapshot itself.
        self.core.activities:snapshot()
        return
    end
    reading.activity, reading.activityLoading = self.core.activities:snapshot()
    local gear, at = self.core.gearOffers, self.core.platform:serverTime()
    self.gearScan = at and gear.outbox and gear:options(self.gearScan, at) or nil
    reading.shared = self.gearScan and self.gearScan.rows or nil
end

-- The recipes the artisans of the guild offer, read a few at a time.
local function readOffers(self, reading)
    local service, now = reading.service, reading.now
    if reading.selection then
        return
    end
    if
        self.personalOffersRevision ~= service.revision
        or self.personalOffersBags ~= service.bagRevision
        or self.personalOfferScan
        or now >= (self.personalOffersRetry or math.huge)
    then
        local offers, pending
        self.personalOfferScan, offers, pending = service:offersChunk(self.personalOfferScan, true)
        if offers then
            self.personalOffers = offers
            self.personalOffersRetry = pending > 0 and now + 8 or nil
        end
        self.personalOffersRevision, self.personalOffersBags = service.revision, service.bagRevision
    end
    reading.offers = self.personalOffers
end

-- The list on screen, unless it was made for another build or another choice.
local function keptList(self, reading)
    local saved, selection = self.personalProjection, reading.selection
    if
        self.activeSlotPilot
        and saved
        and (
            saved.build ~= reading.build
            or saved.selection ~= selection
            or selection and self.inventory.rows and saved.inventory ~= self.inventory.rows
        )
    then
        if saved.selection == selection and self:refreshingList(saved) then
            -- A new build or level with the rows of the last pass: the list is
            -- made again at once, without the wait of a first list.
            saved.outdated = true
        else
            self.personalProjection, self.pilotProjection, saved = nil, nil, nil
        end
    end
    return saved
end

-- The first list waits for the first pass of the scan, and for the activity,
-- offer and guild scans, for a moment only: past it (at once for a scan the
-- login preload handed over) the page shows what the pass has so far as a
-- provisional list, and the rest joins in place. A list on screen never goes
-- back to loading.
local function awaitFirstList(self, reading, saved)
    local selection, now = reading.selection, reading.now
    local secondary = reading.activityLoading
        or not selection and self.personalOfferScan
        or not selection and self.gearScan and self.gearScan.worker
    reading.scanning = self.inventory.worker or secondary
    if saved or not reading.scanning then
        self.readingSince = nil
    else
        self.readingSince = self.readingSince or now
    end
    local due = saved ~= nil
        or self.preloadHandover
        or self.readingSince ~= nil and now - self.readingSince >= firstListWait
    reading.inventory, reading.provisional = Suggestions.listRows(self.inventory, due)
    self.provisional = reading.provisional or nil
    local firstPass = self.inventory.worker and not reading.inventory
    self.initial = not saved and (firstPass or secondary and not due) and L.upgradePersonalReading or nil
    self.loadingReason = self.initial and (firstPass and "first_pass" or "secondary_scans") or nil
    self.snapshotPages = nil
    if self.initial and not selection then
        local snapshot = self:savedSnapshot()
        if snapshot then
            self.snapshotPages, self.initial = snapshot, nil
        end
    end
end

-- While the activity scan is due or runs again, its last rows made for the
-- current build stay (as updating) until its new snapshot replaces them. Rows
-- of an earlier build never return.
local function activityRefreshing(self, reading)
    local service = reading.service
    if reading.build ~= self.seenBuild then
        self.seenBuild, self.buildSince = reading.build, service.personalRevision or 0
    end
    if not reading.activityLoading and self.core.activities.nextRead == nil then
        return nil
    end
    local character, since = self.core.character, self.buildSince
    return function(result)
        return service:currentPersonalResult(result)
            or self.inventory.owner == character
                and result.personalOwner == character
                and type(result.personalRevision) == "number"
                and result.personalRevision >= since
    end
end

local function makeList(self, reading)
    local service, inventory, selection = reading.service, reading.inventory, reading.selection
    local owned, acquire, sourceGroups
    if selection then
        -- The catalogue groups by slot come from the scan (pilot); the copies in
        -- bags and bank are the items available now, and the quest rewards, offers
        -- and guild listings the items to get.
        owned, acquire = Suggestions.manualRows(service, inventory, selection)
    else
        owned, acquire, sourceGroups = Suggestions.merge(
            inventory,
            reading.activity,
            reading.offers,
            reading.shared,
            function(result)
                return service:currentPersonalResult(result)
            end,
            reading.build ~= nil,
            function(row)
                return self.core.activities:currentRecommendation(reading.activity, row)
            end,
            activityRefreshing(self, reading)
        )
    end
    return {
        inventory = inventory,
        provisional = reading.provisional or nil,
        read = reading.read,
        madeAt = reading.now,
        activity = reading.activity,
        offers = reading.offers,
        shared = reading.shared,
        pages = personalPages(owned, acquire, self.pageSize - 1),
        owned = owned,
        acquire = acquire,
        sourceGroups = sourceGroups,
        build = reading.build,
        selection = selection,
        pilot = inventory and inventory.pilot,
    }
end

-- A provisional list that read further, or whose offer, activity or guild scan
-- came back, is made again only when what the page shows changed (rows, order,
-- values as displayed). Its rows have no action until the pass publishes, which
-- always makes the list again.
local function showsTheSame(self, reading, saved, list)
    if not (reading.provisional and saved and saved.provisional) then
        return false
    elseif saved.outdated or saved.inventory ~= reading.inventory then
        return false
    end
    local shown = self.pilotProjection
    if self:listSignature(list) ~= self:listSignature(saved) then
        return false
    end
    self.pilotProjection = shown
    return true
end

local function updateList(self, reading, saved)
    local provisional, inventory = reading.provisional, reading.inventory
    -- A provisional list is the running pass's own table: it is made again as
    -- the pass reads on (at most once a second) and when the pass ends.
    reading.read = provisional and self.inventory.itemObservation.read or nil
    local grown = provisional
        and saved ~= nil
        and saved.read ~= reading.read
        and reading.now - (saved.madeAt or reading.now) >= 1
    if
        saved
        and not saved.outdated
        and not grown
        and (saved.provisional or false) == provisional
        and saved.inventory == inventory
        and saved.activity == reading.activity
        and saved.offers == reading.offers
        and saved.shared == reading.shared
    then
        return
    end
    local list = makeList(self, reading)
    if showsTheSame(self, reading, saved, list) then
        saved.activity, saved.offers, saved.shared = reading.activity, reading.offers, reading.shared
        if grown then
            saved.read, saved.madeAt = reading.read, reading.now
        end
        return
    end
    self.personalProjection = list
    self.preloadHandover = nil
end

function View:readPersonal(service, now)
    local profiles = self.activeSlotPilot and self.core.profiles
    if profiles and profiles.buildTransition then
        awaitBuild(self, now)
        return
    end
    local selection = self.manualSelection
    self.lastReadAt = now
    self.inventory = Suggestions.inventory(service, self.inventory, now, self.activeSlotPilot, selection)
    local reading = {
        service = service,
        now = now,
        selection = selection,
        build = profiles and profiles.buildSnapshot,
    }
    readActivities(self, reading)
    readOffers(self, reading)
    local saved = keptList(self, reading)
    awaitFirstList(self, reading, saved)
    if not self.initial then
        updateList(self, reading, saved)
    end
    local equipment = self.core.profiles and self.core.profiles.equipmentComparisonPending
    local busy = reading.scanning or equipment
    self.pending = (busy or self.inventory.retry or self.personalOffersRetry) and 1 or 0
    self.nextRefresh = now + (busy and 0.5 or 2)
end

--- The next slice of the scan, one for each frame the page is open.
function View:pumpPersonal()
    local scan, service = self.inventory, self.core.upgrades
    if self.passEnded then
        self.passEnded = nil
        self:refresh()
        return
    end
    if
        self.screen ~= "personal"
        or not scan
        or not scan.worker
        or self.source ~= service
        or not self.core:verified()
        or (self.activeSlotPilot and self.core.profiles.buildTransition)
    then
        return
    end
    local now = self.core.platform:time() or 0
    if scan.clock == now then
        return
    end
    self.inventory = Suggestions.inventory(service, scan, now, self.activeSlotPilot, self.manualSelection)
    if not self.inventory.worker then
        self.nextRefresh, self.passEnded = 0, true
    end
end
