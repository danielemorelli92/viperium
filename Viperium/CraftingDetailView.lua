-- Order detail, actions and audit history panes of the crafting view.
local _, addon = ...
local L, Order, Audit, Theme = addon.L, addon.Order, addon.OrderAudit, addon.Theme
local colors = Theme.colors
local button, display, printLine = addon.Widgets.button, addon.Widgets.display, addon.Widgets.printLine
local Names = addon.NameCatalog
local View = addon.CraftingView
local ui = View.ui
local edit, control, card = ui.edit, ui.control, ui.card
local historyPageSize = 8

function View:canViewAudit()
    if not self.core.rosterStaleAt then
        self.auditViewGuild = self.core.guild
        self.auditViewAllowed = self.service:canModerate(self.core.character)
    end
    return self.auditViewGuild == self.core.guild and self.auditViewAllowed == true
end

function View:selectOrder(order)
    if not addon.pageAvailable("crafting") then
        return
    end
    self.selected = { owner = order.owner, id = order.id }
    self.historyBody:SetText("")
    self.historyNext:Hide()
    self.reference:ClearFocus()
    self.quantity:SetText("")
    self.selectedMaterial = nil
    self.detailPage = 1
    self.service:request(order)
    self:show("detail")
end

function View:run(action, argument)
    local key = self.selected
    local order = key and self.service:get(key.owner, key.id)
    if not order then
        return
    end
    if action == "public" and not self.confirmPublic then
        self.confirmPublic = true
        printLine(L.craftConfirmPublic)
        self.status:SetText(L.craftConfirmPublic)
        return
    end
    self.confirmPublic = nil
    local quantity = argument or tonumber(self.quantity:GetText())
    local row = self.selectedMaterial
    local status = self.service:act(order, action, quantity, row)
    if status == "craftSaved" or status == "craftAwaiting" then
        self.quantity:SetText("")
        self.selectedMaterial = nil
    end
    self:setStatus(status)
    self:refresh()
end

function View:orderMenu(menu)
    if not self.core:verified() or not self.selected then
        return
    end
    local order = self.service:get(self.selected.owner, self.selected.id)
    if not order then
        return
    end
    local now = self.core.platform:serverTime()
    local owner, artisan = order.owner == self.core.character, order.assignee == self.core.character
    local function add(action, available)
        if available then
            menu:CreateButton(self:actionName(order, action), function()
                self:run(action)
            end)
        end
    end
    local function extendMenu()
        local extend = menu:CreateButton(L.craftActionNames.extend)
        for index, label in ipairs(L.craftDurations) do
            extend:CreateButton(label, function()
                self:run("extend", index)
            end)
        end
    end
    if not self.service:pendingFor(order) then
        for _, option in ipairs(self.service:deliverySuggestions(order)) do
            local source = L.craftObservationMethods[option.source]
            local label = option.row > 0
                    and L.craftConfirmMaterialObservation:format(
                        self:actionName(order, option.action),
                        option.quantity,
                        option.row,
                        source
                    )
                or L.craftConfirmObservation:format(
                    self:actionName(order, option.action),
                    option.quantity,
                    source
                )
            menu:CreateButton(label, function()
                self:setStatus(self.service:confirmDelivery(order, option))
                self:refresh()
            end)
        end
    end
    if self.service:canDraft(order) then
        menu:CreateButton(L.craftDraftMail, function()
            self:setStatus(self.service:draftMail(order))
        end)
    end
    if Order.open(order, now) then
        add(
            "claim",
            not owner and order.status == "open" and self.service:eligible(self.core.character, order)
        )
        add("confirm", owner and self.service:candidate(order) ~= nil)
        add("wait", artisan)
        add("work", artisan)
        add("release", artisan and order.sent == 0 and order.received == 0)
        add("sent", artisan)
        add("material", artisan and #order.materials > 0)
        local manages = owner or (not order.target and self.service:canModerate(self.core.character))
        if manages then
            extendMenu()
            if order.sent == 0 and order.received == 0 and not order.service then
                local method = menu:CreateButton(L.craftActionNames.method)
                for index = 0, 2 do
                    if order.method ~= index then
                        method:CreateButton(L.craftMethods[index], function()
                            self:run("method", index)
                        end)
                    end
                end
            end
        end
        add("public", owner and order.target and order.status == "open")
        add("cancel", owner)
        add("moderate", not owner and not order.target and self.service:canModerate(self.core.character))
    end
    if owner and Order.revivable(order, now) then
        extendMenu()
    end
    add("receive", owner and Order.receivable(order, now))
    add("refund", owner and Order.materialBalance(order) > 0)
    add("returned", artisan and order.sent > order.received)
end

function View:buildDetail(detail, history)
    local detailPanel = card(detail)
    detailPanel:SetPoint("TOPLEFT", 0, -39)
    detailPanel:SetPoint("BOTTOMRIGHT", 0, 110)
    self.detailRole = Theme.label(detailPanel, "GameFontHighlightSmall", colors.mint)
    self.detailRole:SetPoint("TOPLEFT", 12, -9)
    self.detailTitle = Theme.label(detailPanel, "GameFontNormalLarge", colors.text)
    self.detailTitle:SetPoint("TOPLEFT", 12, -24)
    self.detailTitle:SetPoint("TOPRIGHT", -161, -24)
    self.detailTitle:SetWordWrap(false)
    self.detailPrimary = Theme.primaryButton(detailPanel, L.craftTakeOrder, 144, function()
        local order = self.selected and self.service:get(self.selected.owner, self.selected.id)
        if order then
            if self.detailAction == "claim" then
                self:run("claim")
            elseif self.detailAction == "mail" then
                self:setStatus(self.service:draftMail(order))
                self:refresh()
            end
        end
    end)
    self.detailPrimary:SetPoint("TOPRIGHT", -10, -9)
    self.detailBody = Theme.label(detailPanel, "GameFontHighlight", colors.text)
    self.detailBody:SetPoint("TOPLEFT", 12, -48)
    self.detailBody:SetPoint("BOTTOMRIGHT", -12, 8)
    self.detailBody:SetJustifyV("TOP")
    local footer = CreateFrame("Frame", nil, detail)
    footer:SetPoint("BOTTOMLEFT", 0, 11)
    footer:SetPoint("BOTTOMRIGHT", 0, 11)
    footer:SetHeight(91)
    self.detailNext = control(footer, L.craftMoreDetails, 118, 0, -2, function()
        self.detailPage = self.detailPage % self.detailPages + 1
        self:refresh()
    end)
    self.historyButton = control(footer, L.craftHistory, 145, 128, -2, function()
        local selection = self.selected
        local order = selection and self.service:get(selection.owner, selection.id)
        if order and order.owner ~= self.core.character then
            self:setStatus(Audit.request(self.service, order))
        end
        self:show("history")
    end)
    local historyPanel = card(history)
    historyPanel:SetPoint("TOPLEFT", 0, -39)
    historyPanel:SetPoint("BOTTOMRIGHT", 0, 49)
    self.historyBody = Theme.label(historyPanel, "GameFontHighlight", colors.text)
    self.historyBody:SetPoint("TOPLEFT", 12, -10)
    self.historyBody:SetPoint("BOTTOMRIGHT", -12, 8)
    self.historyBody:SetJustifyV("TOP")
    self.historyNext = button(history, L.craftMoreDetails, 118, function()
        self.page = self.page % self.historyPages + 1
        self:refresh()
    end)
    self.historyNext:SetPoint("BOTTOMRIGHT")
    local closeHistory = button(history, L.craftBack, 94, function()
        self:show("detail")
    end)
    closeHistory:SetPoint("BOTTOMLEFT")
    self.historyRetry = button(history, L.craftAuditRefresh, 144, function()
        local key = self.selected
        local order = key and self.service:get(key.owner, key.id)
        if order then
            self:setStatus(Audit.request(self.service, order))
            self:refresh()
        end
    end)
    self.historyRetry:SetPoint("BOTTOMRIGHT", -126, 0)
    self.copyReference = control(footer, L.craftCopyReference, 140, 280, -2, function()
        local selection = self.selected
        local order = selection and self.service:get(selection.owner, selection.id)
        if order and self.canCopyReference then
            self.copyingReference = true
            self.copyReference:Hide()
            self.reference:SetText("VM-" .. order.id)
            self.reference:Show()
            self.reference:SetFocus()
            self.reference:HighlightText()
        end
    end)
    local reference = CreateFrame("EditBox", nil, footer, "InputBoxTemplate")
    reference:SetPoint("TOPLEFT", 284, -3)
    reference:SetSize(132, 22)
    reference:SetAutoFocus(false)
    reference:SetMaxLetters(19)
    reference:SetScript("OnEscapePressed", reference.ClearFocus)
    reference:SetScript("OnEnterPressed", reference.ClearFocus)
    reference:SetScript("OnEditFocusLost", function()
        self.copyingReference = nil
        reference:Hide()
        self.copyReference:SetShown(self.canCopyReference)
    end)
    self.reference = reference
    reference:Hide()
    self.quantity = edit(footer, L.craftAmountInput, 65, 0, -37, 5)
    self.material = control(footer, L.craftMaterialInput, 137, 82, -50, function()
        local key = self.selected
        local order = key and self.service:get(key.owner, key.id)
        local choices = {}
        for index, row in ipairs(order and order.materials or {}) do
            choices[#choices + 1] = {
                id = row.item,
                item = true,
                name = self:itemName(row.item),
                index = index,
            }
        end
        self.picker:open(L.craftMaterialInput, function(query)
            return Names.results(choices, query)
        end, function(row)
            self.selectedMaterial = row.index
            self:refresh()
        end)
    end)
    local actions = CreateFrame("DropdownButton", nil, footer, "WowStyle1DropdownTemplate")
    actions:SetPoint("TOPLEFT", 225, -50)
    actions:SetSize(135, 22)
    actions:SetDefaultText(L.craftActions)
    actions:SetupMenu(function(_, menu)
        self:orderMenu(menu)
    end)
    local closeDetail = button(footer, L.craftBack, 85, function()
        self:show("board")
    end)
    closeDetail:SetPoint("TOPRIGHT", 0, -50)
end

function View:refreshDetail()
    local selection = self.selected
    local order = selection and self.service:get(selection.owner, selection.id)
    if not order or not self.core.roster.members[order.owner] then
        self:show("board")
        return
    end
    local now = self.core.platform:serverTime()
    local state = Order.state(order, now)
    local owner, artisan = order.owner == self.core.character, order.assignee == self.core.character
    local candidate = owner and self.service:candidate(order)
    local pending = self.service:pendingFor(order)
    Theme.setText(
        self.detailRole,
        owner and L.craftAsRequester or artisan and L.craftAsArtisan or L.craftBoard
    )
    Theme.setText(
        self.detailTitle,
        L.craftOrderRow:format(display(self:orderTitle(order)), order.quantity, L.craftStates[state])
    )
    local canClaim = not owner
        and not pending
        and state == "open"
        and self.service:eligible(self.core.character, order)
        and not self.service:publicClaim(order, now)
    self.detailAction = canClaim and "claim" or artisan and self.service:canDraft(order) and "mail" or nil
    self.detailPrimary:SetShown(self.detailAction ~= nil)
    Theme.setText(self.detailPrimary, self.detailAction == "mail" and L.craftDraftMail or L.craftTakeOrder)
    local lines = {}
    if owner then
        lines[#lines + 1] = (order.service and L.craftServiceAmounts or L.craftAmounts):format(
            order.sent,
            order.received,
            order.quantity
        )
    else
        lines[#lines + 1] = L.craftIssuer:format(display(self:name(order.owner)))
    end
    if order.assignee then
        if not artisan then
            lines[#lines + 1] = L.craftAssignee:format(display(self:name(order.assignee)))
        end
        if self.service:incompatible(order, now) then
            lines[#lines + 1] = L.craftIncompatible
        elseif Order.open(order, now) and not self.service:eligible(order.assignee, order) then
            lines[#lines + 1] = L.craftNoEligibility
        end
    elseif candidate then
        lines[#lines + 1] = L.craftProvisional:format(display(self:name(candidate)))
    elseif pending then
        lines[#lines + 1] = pending.action == "claim" and L.craftPendingClaim or L.craftAwaiting
    elseif order.target then
        lines[#lines + 1] = L.craftTarget:format(display(self:name(order.target)))
        if self.service:incompatible(order, now) then
            lines[#lines + 1] = L.craftIncompatible
        end
    end
    lines[#lines + 1] =
        L.craftMethodLine:format(order.service and L.craftServiceMethod or L.craftMethods[order.method])
    if order.service and Order.open(order, now) and (owner or artisan) then
        lines[#lines + 1] = L.craftServiceHint
    end
    if not order.service and order.sent > order.received and order.lastAction == "sent" then
        lines[#lines + 1] = L.craftDispatchedAt:format(addon.CalendarDate.formatRome(order.changed))
    end
    if Order.open(order, now) then
        lines[#lines + 1] = L.craftDue:format(addon.CalendarDate.formatRome(Order.workUntil(order)))
    elseif owner and Order.revivable(order, now) then
        lines[#lines + 1] = L.craftExpiredExtend
    end
    if order.notes ~= "" then
        lines[#lines + 1] = L.craftOrderNote:format(display(order.notes))
    end
    if #order.materials > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = artisan and L.craftArtisanMaterials or L.craftRequesterMaterials
    end
    for _, row in ipairs(order.materials) do
        lines[#lines + 1] = L.craftMaterialRow:format(
            display(self:itemName(row.item)),
            row.promised,
            row.needed,
            row.received,
            row.returned
        )
    end
    local material = self.selectedMaterial and order.materials[self.selectedMaterial]
    self.material:SetShown(#order.materials > 0)
    Theme.setText(self.material, material and display(self:itemName(material.item)) or L.craftMaterialInput)
    if
        (state == "cancelled" or state == "expired" or not order.assignee)
        and Order.materialBalance(order) > 0
    then
        lines[#lines + 1] = L.craftMaterialsOutstanding:format(
            Order.materialBalance(order),
            display(self:name(order.materialHolder))
        )
    end
    self.canCopyReference = order.assignee
            and (order.assignee == self.core.character or order.owner == self.core.character)
        or order.materialHolder == self.core.character
    if not self.canCopyReference and self.copyingReference then
        self.reference:ClearFocus()
    end
    self.copyReference:SetShown(self.canCopyReference and not self.copyingReference)
    self.reference:SetShown(self.canCopyReference and self.copyingReference == true)
    local outcome = self.service:deliveryOutcome(order)
    if pending and pending.evidence then
        lines[#lines + 1] = L.craftEvidencePending
    elseif outcome then
        lines[#lines + 1] = L.craftEvidenceOutcomes[outcome]
    end
    if #self.service:deliverySuggestions(order) > 0 then
        lines[#lines + 1] = L.craftObservation
    end
    local ownHistory = order.owner == self.core.character
        and (#(order.history or {}) > 0 or #(order.auditHistory or {}) > 0)
    self.historyButton:SetShown(ownHistory or (not order.target and self:canViewAudit()))
    if order.lastAction then
        lines[#lines + 1] = L.craftEvidence:format(self:actionName(order, order.lastAction))
    end
    self.detailPages = math.max(1, math.ceil(#lines / 9))
    self.detailPage = math.min(self.detailPage, self.detailPages)
    self.detailNext:SetShown(self.detailPages > 1)
    local from = (self.detailPage - 1) * 9 + 1
    self.detailBody:SetText(table.concat(lines, "\n", from, math.min(from + 8, #lines)))
end

function View:refreshHistory()
    local selection = self.selected
    local order = selection and self.service:get(selection.owner, selection.id)
    if not order then
        self:show("board")
        return
    end
    if self.core.rosterStaleAt then
        self.historyRetry:Hide()
        return
    end
    local entries, status = Audit.entries(self.service, order)
    if status == "unavailable" then
        self:show("detail")
        return
    end
    self.historyRetry:SetShown(order.owner ~= self.core.character and status == "craftAuditRetry")
    if not entries then
        self.historyNext:Hide()
        self.historyBody:SetText(L[status])
        return
    end
    self.historyPages = math.max(1, math.ceil(#entries / historyPageSize))
    self.page = math.min(self.page, self.historyPages)
    local lines = { #entries > 0 and L.craftHistory or L.craftAuditEmpty }
    local first = #entries - (self.page - 1) * historyPageSize
    for index = first, math.max(1, first - historyPageSize + 1), -1 do
        local entry = entries[index]
        local action = self:actionName(order, entry.action)
        local material = order.materials[entry.row]
        if material then
            action = action .. " · " .. display(self:itemName(material.item))
        end
        lines[#lines + 1] = L.craftHistoryRow:format(
            date(L.profileDateFormat, entry.at),
            display(self:name(entry.actor)),
            action,
            entry.quantity,
            L.craftObservationMethods[entry.source]
        )
    end
    self.historyBody:SetText(table.concat(lines, "\n"))
    self.historyNext:SetShown(self.historyPages > 1)
end
