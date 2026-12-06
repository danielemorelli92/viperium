local _, addon = ...
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local Catalog, Picker, Suggestions = addon.NameCatalog, addon.NamePicker, addon.UpgradeSuggestions
local colors = Theme.colors
local View = { pageSize = 6 }
View.__index = View
addon.UpgradeView = View

local roles = { "auto", "TANK", "HEALER", "physical", "caster" }

local function button(parent, caption, width, x, y, handler)
    local control = Widgets.button(parent, caption, width, handler)
    control:SetPoint("TOPLEFT", x, y)
    return control
end

local function section(screen)
    return (screen == "compare" or screen == "personal") and screen or "guild"
end

function View.new(core, parent, heading, order, openSource)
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
        tabs = {},
    }, View)
    for index, tab in ipairs({
        { "personal", L.upgradeForMe },
        { "compare", L.upgradeCompare },
        { "gear", L.upgradeGuild },
    }) do
        local control = Theme.tab(pane, tab[2], 116, function()
            self:load(tab[1])
        end)
        control:SetPoint("TOPLEFT", (index - 1) * 123, 0)
        self.tabs[section(tab[1])] = control
    end
    self.guildGear = button(pane, L.gearOffers, 81, 0, -32, function()
        self:load("gear")
    end)
    self.guildOffers = button(pane, L.upgradeArtisans, 123, 87, -32, function()
        self:load("offers")
    end)
    self.guildCrafts = button(pane, L.upgradeRecent, 115, 216, -32, function()
        self:load("crafts")
    end)
    self.gearAction = Theme.primaryButton(pane, L.gearOfferChoose, 112, function()
        self:offerGear()
    end)
    self.gearAction:SetPoint("TOPRIGHT", -4, -28)
    self.gearAction:SetHeight(27)
    self.gearCancel = Widgets.button(pane, L.recipeCancel, 95, function()
        self.gearDraft, self.gearStatus = nil, nil
        self:refresh()
    end)
    self.gearCancel:SetPoint("BOTTOMRIGHT", -4, 3)
    self.loading = addon.LoadingView.new(pane)
    self.loading.pane:SetPoint("TOPLEFT", 0, -65)
    self.loading.pane:SetPoint("TOPRIGHT", -5, -65)
    self.loading.pane:SetHeight(108)
    self.tip = Theme.label(pane, "GameFontHighlight", colors.muted)
    self.tip:SetPoint("TOPLEFT", 2, -60)
    self.tip:SetPoint("TOPRIGHT", -3, -60)
    self.tip:SetJustifyV("TOP")
    self.picker = Picker.new(pane)
    self.compareButton = button(pane, L.upgradePickOrDrop, 222, 0, -33, function()
        if not self:drop() then
            self:chooseItem()
        end
    end)
    self.compareButton:SetScript("OnReceiveDrag", function()
        self:drop()
    end)
    self.modeMenu = Picker.dropdown(pane, L.upgradeModes.auto, 161, 231, -33, function(_, menu)
        for _, mode in ipairs(roles) do
            menu:CreateRadio(L.upgradeModes[mode], function(value)
                return (self.mode or "auto") == value
            end, function(value)
                self.mode = value ~= "auto" and value or nil
                self.lastRevision = nil
                self:refresh()
            end, mode)
        end
    end)
    self.comparison = addon.UpgradeComparisonView.new(core.platform, pane)
    self.orderButton = Theme.primaryButton(pane, L.craftPersonalWith, 150, function()
        if self.offer and self.core.upgrades:canOrder(self.offer) then
            self.openOrder(self.offer)
        end
    end)
    self.orderButton:SetPoint("BOTTOMRIGHT", -3, 0)
    self.effectButton = Widgets.button(pane, L.upgradeEffects, 145, function()
        self.effectsOpen = not self.effectsOpen
        self:renderComparison()
    end)
    self.effectButton:SetPoint("BOTTOMLEFT", 0, 3)
    self.sourceButton = Widgets.button(pane, "", 145, function()
        if self.origin then
            self.openSource(self.origin)
        elseif self.gearListing then
            self:actOnGear(self.gearListing)
        end
    end)
    self.sourceButton:SetPoint("BOTTOMLEFT", 151, 3)

    self.rows = {}
    for index = 1, self.pageSize do
        local y = -82 - (index - 1) * 31
        local control = Theme.button(pane, "", 330, 27, function()
            self:openEntry(self.visible[index])
        end)
        Widgets.itemIcon(control, 26, 8)
        control.itemIcon:Hide()
        local action = Widgets.button(pane, "", 124, function()
            self:openEntrySource(self.visible[index])
        end)
        action:SetPoint("TOPRIGHT", -4, y - 1)
        local headingRow = Theme.label(pane, "GameFontNormalLarge", colors.gold)
        headingRow:SetPoint("TOPLEFT", 3, y - 4)
        local title = Theme.label(control, "GameFontNormal", colors.text)
        title:SetPoint("TOPLEFT", 43, -2)
        title:SetPoint("TOPRIGHT", -8, -2)
        title:SetWordWrap(false)
        local detail = Theme.label(control, "GameFontHighlightSmall", colors.muted)
        detail:SetPoint("TOPLEFT", 43, -15)
        detail:SetPoint("TOPRIGHT", -8, -15)
        detail:SetWordWrap(false)
        local replaces = Theme.label(control, "GameFontHighlightSmall", colors.muted)
        replaces:SetPoint("TOPLEFT", 43, -27)
        replaces:SetPoint("TOPRIGHT", -8, -27)
        replaces:SetWordWrap(false)
        self.rows[index] = {
            control = control,
            action = action,
            heading = headingRow,
            title = title,
            detail = detail,
            replaces = replaces,
            top = y,
        }
    end
    self.previous = Widgets.button(pane, L.membersPrevious, 91, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.previous:SetPoint("BOTTOMLEFT", 0, 3)
    self.next = Widgets.button(pane, L.membersNext, 91, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.next:SetPoint("BOTTOMLEFT", 186, 3)
    self.count = Theme.label(pane, "GameFontHighlightSmall", colors.muted)
    self.count:SetPoint("BOTTOMLEFT", 108, 10)
    return self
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

function View:load(screen)
    if screen ~= self.screen then
        self.entries, self.offerScan, self.pending, self.initial = nil, nil, nil, nil
    end
    self.screen, self.page, self.lastRevision, self.nextRefresh = screen, 1, nil, nil
    self.picker:close()
    self:refresh()
end

function View:compare(input, offer, recipient, origin, gearListing)
    self.query, self.offer, self.recipient, self.origin =
        addon.trim(tostring(input or "")), offer, recipient, origin
    self.mode, self.effectsOpen = nil, nil
    self.gearListing = gearListing
    self.compareUntil = (self.core.platform:time() or 0) + 12
    self.comparison.pane:SetVerticalScroll(0)
    self:load("compare")
end

function View:openEntry(entry)
    if not entry or entry.section then
        return
    end
    if self.screen == "personal" then
        self:compare(entry.input, entry.offer, nil, entry.source, entry.gearListing)
    elseif self.screen == "gear" then
        self:compare(entry.listing.variant, nil, nil, nil, entry.listing)
    elseif self.screen == "offers" then
        self:compare(entry.item, entry)
    elseif self.screen == "crafts" then
        self.recipientItem = entry
        self:load("recipients")
    else
        self:compare(self.recipientItem.link, nil, entry)
    end
end

function View:openEntrySource(entry)
    if not entry then
        return
    end
    if entry.listing or entry.gearListing then
        self:actOnGear(entry.listing or entry.gearListing)
    elseif entry.source then
        self.openSource(entry.source)
    elseif entry.offer and self.core.upgrades:canOrder(entry.offer) then
        self.openOrder(entry.offer)
    else
        self:openEntry(entry)
    end
end

local function sourceCaption(source)
    return source.kind == "quest" and L.upgradeViewQuest or L.upgradeViewDungeon
end

local function personalPages(owned, acquire, size)
    local pages, page = {}, {}
    local function append(caption, rows)
        if #rows == 0 then
            return
        end
        if #page >= size - 1 then
            page = {}
        end
        for index, row in ipairs(rows) do
            if #page == size then
                page = {}
            end
            if index == 1 or #page == 0 then
                if #page == 0 then
                    pages[#pages + 1] = page
                end
                page[#page + 1] = { section = caption }
            end
            page[#page + 1] = row
        end
    end
    append(L.upgradeAvailableNow, owned)
    append(L.upgradeToAcquire, acquire)
    return pages
end

function View:readPersonal(service, now)
    self.inventory = Suggestions.inventory(service, self.inventory, now)
    local activity, activityLoading = self.core.activities:snapshot()
    local gear, at = self.core.gearOffers, self.core.platform:serverTime()
    if at and gear.outbox then
        self.gearScan = gear:options(self.gearScan, at)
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
    local inventory, offers = self.inventory.rows, self.personalOffers
    local shared = self.gearScan and self.gearScan.rows
    local saved = self.personalProjection
    local scanning = self.inventory.worker
        or activityLoading
        or self.personalOfferScan
        or self.gearScan and self.gearScan.worker
    self.initial = not saved and scanning and L.upgradePersonalReading or nil
    if
        not self.initial
        and (
            not saved
            or saved.inventory ~= inventory
            or saved.activity ~= activity
            or saved.offers ~= offers
            or saved.shared ~= shared
        )
    then
        local owned, acquire = Suggestions.merge(inventory, activity, offers, shared)
        saved = {
            inventory = inventory,
            activity = activity,
            offers = offers,
            shared = shared,
            pages = personalPages(owned, acquire, self.pageSize - 1),
        }
        self.personalProjection = saved
    end
    self.pending = (scanning or self.inventory.retry or self.personalOffersRetry) and 1 or 0
    self.nextRefresh = now + (scanning and 0.5 or 2)
end

function View:read()
    local service = self.core.upgrades
    self.source = service
    self.lastRevision, self.lastBagRevision = service.revision, service.bagRevision
    local now = self.core.platform:time() or 0
    self.nextRefresh = now + 4
    self.initial = nil
    if self.screen == "personal" then
        self:readPersonal(service, now)
    elseif self.screen == "compare" then
        self.result, self.issue, self.candidate, self.effects = nil, nil, nil, nil
        if self.query and self.query ~= "" then
            self.result, self.issue, self.candidate =
                service:compare(self.query, self.recipient and self.recipient.guid, self.mode)
        end
        if self.result and self.result.metric ~= "capacity" then
            self.effects = self.comparison:effects(self.result)
        end
        self.orderable = self.offer and self.result and service:canOrder(self.offer)
        self:renderComparison()
    elseif self.screen == "gear" then
        local gear, at = self.core.gearOffers, self.core.platform:serverTime()
        if at and gear.outbox then
            gear:touch(now)
            self.gearScan = gear:options(self.gearScan, at)
            if self.gearScan.rows then
                self.entries = self.gearScan.rows
            end
        end
        local scanning = self.gearScan and self.gearScan.worker
        local waiting = now < (gear.waitUntil or 0) and #(self.entries or {}) == 0
        self.initial = ((scanning and not self.entries) or waiting) and L.gearOffersReading or nil
        self.pending = (scanning or waiting or self.gearScan and self.gearScan.pending) and 1 or 0
        self.nextRefresh = now + ((scanning or waiting) and 0.5 or 2)
    elseif self.screen == "offers" then
        local rows, pending
        self.offerScan, rows, pending = service:offersChunk(self.offerScan)
        if rows then
            self.entries, self.pending = rows, pending
        else
            self.pending = 1
            self.initial = not self.entries and L.upgradeLoading or nil
            self.nextRefresh = now + 0.5
        end
    elseif self.screen == "recipients" then
        local pending
        self.entries, pending = service:recipientStatus(self.recipientItem.link)
        self.pending = pending and 1 or 0
        self.nextRefresh = now + 0.5
    else
        self.entries = service.crafted
    end
end

function View:renderComparison()
    local hasEffects = self.effects and #self.effects > 0
    local issue = self.issue
    if issue == "upgradeLoading" and (self.core.platform:time() or 0) >= (self.compareUntil or 0) then
        issue = "upgradeItemUnreadable"
    end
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

local function personalText(entry)
    local result = entry.comparison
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
    local slot = result.metric == "capacity" and L.upgradeBagSlot
        or L.equipmentSlots[result.slot]
        or L.upgradeUnknownSlot
    local change = (result.metric == "capacity" and L.upgradeCapacityGain or L.upgradePointGain):format(
        result.delta
    )
    if result.partial then
        change = change .. " · " .. L.activityEstimate
    end
    local previous = {}
    for _, name in ipairs(result.previous or {}) do
        previous[#previous + 1] = Widgets.display(name)
    end
    local replaced = #previous > 0 and table.concat(previous, " + ")
        or result.previous and L.upgradeEmptySlot
        or L.upgradeUnknownSlot
    return Widgets.display(result.item.name) .. " · " .. change,
        slot .. " · " .. source,
        L.upgradeReplaces:format(replaced)
end

function View:entryText(entry)
    local result = entry.comparison
    if self.screen == "gear" then
        local name = entry.item and Widgets.display(entry.item.name) or L.pickerUnknownItem
        if entry.own then
            return L.gearOwnRow:format(name)
        end
        local format = result.metric == "capacity" and L.upgradeBagOfferRow or L.upgradeOfferRow
        return format:format(name, Widgets.display(entry.member), result.delta)
    elseif self.screen == "offers" then
        local format = result.metric == "capacity" and L.upgradeBagOfferRow or L.upgradeOfferRow
        return format:format(Widgets.display(result.item.name), Widgets.display(entry.member), result.delta)
    elseif self.screen == "recipients" then
        return L.upgradeRecipientRow:format(
            Widgets.display(entry.member),
            result.gearLevel and ("%.0f"):format(result.gearLevel) or L.none,
            result.delta
        )
    end
    local item = self.source:resolve(entry.link, false)
    return Widgets.display(item and item.name or L.pickerUnknownItem)
end

function View:refreshList()
    local entries, size = self.entries or {}, self.pageSize
    local personal = self.screen == "personal"
    local pageRows = personal and self.personalProjection and self.personalProjection.pages
    local pages = math.max(1, pageRows and #pageRows or math.ceil(#entries / size))
    self.page = math.max(1, math.min(self.page, pages))
    local offset = pageRows and 0 or (self.page - 1) * size
    if pageRows then
        entries = pageRows[self.page] or {}
    end
    if self.initial then
        entries = {}
    end
    self.visible = {}
    local loading = (self.pending or 0) > 0
    local caption = L.upgradeListTitles[self.screen] or L.upgradePersonalIntro
    if loading then
        caption = personal and L.upgradePersonalReading or L.upgradeLoading
    elseif #entries == 0 then
        caption = personal and L.upgradePersonalEmpty or L.upgradeEmpty
    end
    if self.screen == "gear" then
        caption = not self.core.gearOffers.outbox and L.gearOffersUnavailable
            or self.gearStatus and L[self.gearStatus]
            or self.gearDraft and L.gearOfferConfirm:format(Widgets.display(self.gearDraft.name))
            or #entries == 0 and not loading and L.gearOffersEmpty
            or caption
    end
    Theme.setText(self.tip, self.initial and "" or caption)
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    self.previous:SetShown(pages > 1 and not self.initial)
    self.next:SetShown(pages > 1 and not self.initial)
    self.count:SetShown(pages > 1 and not self.initial)
    Theme.setText(self.count, L.membersPage:format(self.page, pages))
    for index, row in ipairs(self.rows) do
        local top = -82 - (index - 1) * (personal and 42 or 31)
        if row.top ~= top or row.personal ~= personal then
            row.top, row.inset, row.personal = top, nil, personal
            row.heading:SetPoint("TOPLEFT", 3, top - 4)
            row.action:SetPoint("TOPRIGHT", -4, top - 2)
            row.control:SetHeight(personal and 38 or 27)
        end
        local entry = entries[offset + index]
        self.visible[index] = entry
        local isEntry = entry ~= nil and not entry.section
        local item = personal and isEntry and entry.comparison.item or nil
        if row.iconItem ~= item then
            row.iconItem = item
            Widgets.setItem(row.control, item and item.id, item and item.link)
        end
        row.heading:SetShown(entry ~= nil and not isEntry)
        row.control:SetShown(isEntry)
        local action = isEntry
            and (
                entry.listing and (entry.own and L.recipeCancel or L.recipeContact)
                or personal
                    and (entry.gearListing and L.recipeContact or entry.source and sourceCaption(entry.source) or entry.offer and L.craftPersonalWith)
            )
        row.action:SetShown(not not action)
        if isEntry then
            local inset = action and 134 or 4
            if row.inset ~= inset then
                Widgets.span(row.control, self.pane, 0, row.top, inset)
                row.inset = inset
            end
            row.control.label:SetShown(not personal)
            row.title:SetShown(personal)
            row.detail:SetShown(personal)
            row.replaces:SetShown(personal)
            if personal then
                local title, detail, replaces = personalText(entry)
                Theme.setText(row.title, title)
                Theme.setText(row.detail, detail)
                Theme.setText(row.replaces, replaces)
            else
                Theme.setText(row.control, self:entryText(entry))
            end
            if action then
                Theme.setText(row.action, action)
            end
        elseif entry then
            Theme.setText(row.heading, entry.section)
        end
    end
end

function View:refresh()
    local service = self.core.upgrades
    if self.source and self.source ~= service then
        self.inventory, self.personalOfferScan, self.personalOffers, self.personalProjection =
            nil, nil, nil, nil
        self.personalOffersRevision, self.personalOffersRetry = nil, nil
        self.offerScan, self.query, self.recipient, self.offer, self.origin = nil, nil, nil, nil, nil
        self.gearScan, self.gearDraft, self.gearListing, self.gearStatus = nil, nil, nil, nil
        self.screen, self.page = "personal", 1
    end
    local ready = self.core:verified()
    local compare, guild = ready and self.screen == "compare", ready and section(self.screen) == "guild"
    local gear = ready and self.screen == "gear"
    local now = self.core.platform:time() or 0
    for name, tab in pairs(self.tabs) do
        local selected = name == section(self.screen)
        tab:SetEnabled(ready and not selected)
        Theme.selectTab(tab, selected)
    end
    self.guildOffers:SetShown(guild)
    self.guildCrafts:SetShown(guild)
    self.guildGear:SetShown(guild)
    self.guildGear:SetEnabled(not gear)
    self.gearAction:SetShown(gear and self.core.gearOffers.outbox ~= nil)
    self.gearCancel:SetShown(gear and self.gearDraft ~= nil)
    Theme.setText(self.gearAction, self.gearDraft and L.gearOfferPublish or L.gearOfferChoose)
    self.guildOffers:SetEnabled(self.screen ~= "offers")
    self.guildCrafts:SetEnabled(self.screen ~= "crafts")
    self.compareButton:SetShown(compare)
    self.tip:SetShown(not compare)
    self.comparison.pane:SetShown(compare)
    if not ready then
        Theme.setText(self.tip, L.craftWaitingRoster)
    else
        local bagChanged = self.lastBagRevision ~= service.bagRevision
        local due = now >= (self.nextRefresh or 0)
        local bagPage = self.screen == "personal"
            or self.screen == "offers"
            or (compare and self.query ~= nil)
        if
            self.source ~= service
            or self.lastRevision ~= service.revision
            or (bagChanged and bagPage)
            or (
                due
                and (
                    self.screen == "personal"
                    or gear
                    or ((self.pending or 0) > 0 and not compare)
                    or (
                        compare
                        and (self.issue == "upgradeLoading" or self.result and self.result.item.weapon)
                    )
                )
            )
        then
            self:read()
        end
    end
    local compareReading = compare and self.issue == "upgradeLoading" and now < (self.compareUntil or 0)
    self.comparison.pane:SetShown(compare and not compareReading)
    self.loading:set(compareReading and L.upgradeLoading or ready and not compare and self.initial or nil)
    self.modeMenu:SetShown(
        compare
            and self.query ~= nil
            and self.query ~= ""
            and (not self.result or self.result.metric ~= "capacity")
    )
    Picker.caption(self.modeMenu, L.upgradeModes[self.mode or "auto"])
    self.orderButton:SetShown(compare and self.orderable == true)
    self.effectButton:SetShown(compare and self.effects ~= nil and #self.effects > 0)
    local listing = self.gearListing
    local at = listing and self.core.platform:serverTime()
    local liveListing = compare and at and self.core.gearOffers:find(listing.owner, listing.id, at) == listing
    self.sourceButton:SetShown(compare and (self.origin ~= nil or liveListing == true))
    if compare and self.origin then
        Theme.setText(self.sourceButton, sourceCaption(self.origin))
    elseif liveListing then
        Theme.setText(
            self.sourceButton,
            listing.owner == self.core.character and L.recipeCancel or L.recipeContact
        )
    end
    if ready and not compare then
        self:refreshList()
    else
        self.previous:Hide()
        self.next:Hide()
        self.count:Hide()
        for _, row in ipairs(self.rows) do
            row.control:Hide()
            row.heading:Hide()
            row.action:Hide()
        end
    end
end
