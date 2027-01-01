local _, addon = ...
-- The column beside an order: what happened to it, who takes part in it, and the
-- buttons of the other actions.
local L, Audit, Theme = addon.L, addon.OrderAudit, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes
local display = addon.Widgets.display
local moment = addon.CalendarWords.shortMoment
local View = addon.CraftingView
local ui = View.ui

local timelineRows = 6
local redActions = { release = true, cancel = true, moderate = true }

-- These record an amount: they go through the box of the next step.
local countedActions = { sent = true, receive = true, material = true, refund = true, returned = true }

local function buildTimeline(self, body)
    self.timeline = {}
    for index = 1, timelineRows do
        local row = CreateFrame("Frame", nil, body)
        row:SetHeight(36)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 38)
        row:SetPoint("TOPRIGHT", 0, -(index - 1) * 38)
        row.dot = Theme.rectangle(row, colors.gold, "ARTWORK")
        row.dot:SetSize(8, 8)
        row.dot:SetPoint("TOPLEFT", 0, -4)
        row.title = ui.text(row, "meta", colors.text)
        row.title:SetPoint("TOPLEFT", 16, 0)
        row.title:SetPoint("TOPRIGHT", 0, 0)
        row.title:SetWordWrap(false)
        row.when = ui.text(row, "meta", Theme.hex("#9FAD9C"))
        row.when:SetPoint("TOPLEFT", 16, -16)
        row.when:SetPoint("TOPRIGHT", 0, -16)
        row.when:SetWordWrap(false)
        self.timeline[index] = row
    end
    self.historyRetry = Theme.link(body, L.craftAuditRefresh, function()
        local order = self:selectedOrder()
        if order then
            self:setStatus(Audit.request(self.service, order))
            self:refresh()
        end
    end)
    self.historyRetry:SetPoint("TOPLEFT", 0, 0)
end

-- The deadline and the way of delivery are chosen from a menu.
local function buildMenus(self, actions)
    self.extendMenu = addon.ChoiceList.dropdown(actions)
    self.extendMenu:SetSize(110, 26)
    self.extendMenu:SetDefaultText(L.craftActionNames.extend)
    self.extendMenu:SetupMenu(function(_, menu)
        for index, label in ipairs(L.craftDurations) do
            menu:CreateButton(label, function()
                self:run("extend", index)
            end)
        end
    end)
    self.methodMenu = addon.ChoiceList.dropdown(actions)
    self.methodMenu:SetSize(110, 26)
    self.methodMenu:SetDefaultText(L.craftCreateMethod)
    self.methodMenu:SetupMenu(function(_, menu)
        local order = self:selectedOrder()
        for index = 0, 2 do
            if order and order.method ~= index then
                menu:CreateButton(L.craftMethods[index], function()
                    self:run("method", index)
                end)
            end
        end
    end)
end

-- The reference for the mail: the button gives its place to a field to copy
-- from, until the field loses the focus.
local function buildReference(self, actions)
    self.copyReference = Theme.actionButton(actions, "secondary", L.craftCopyReference, 120, function()
        local order = self:selectedOrder()
        if order and self.canCopyReference then
            self.copyingReference = true
            self.copyReference:Hide()
            self.reference:SetText("VM-" .. order.id)
            self.reference:Show()
            Theme.focus(self.reference)
            self.reference:HighlightText()
        end
    end, 30)
    local reference = Theme.textField(actions, 120, "", 19)
    reference:SetHeight(30)
    reference:SetScript("OnEditFocusLost", function()
        self.copyingReference = nil
        reference:Hide()
        self.copyReference:SetShown(self.canCopyReference)
    end)
    reference:Hide()
    self.reference = reference
end

function View:buildHistory(body)
    buildTimeline(self, body)
    -- Facts above the action buttons, bottom-aligned.
    local actions = CreateFrame("Frame", nil, body)
    actions:SetPoint("BOTTOMLEFT")
    actions:SetPoint("BOTTOMRIGHT")
    actions:SetHeight(30)
    self.actionArea = actions
    self.actionButtons = {}
    buildMenus(self, actions)
    buildReference(self, actions)
    self.contact = Theme.actionButton(actions, "secondary", L.profileContact, 96, function()
        local order = self:selectedOrder()
        if order then
            self:contactParty(order)
        end
    end, 30)
    self.facts = {}
    for index = 1, 4 do
        local key = ui.text(body, "meta", colors.muted)
        local value = ui.text(body, "meta", colors.text)
        value:SetJustifyH("RIGHT")
        value:SetWordWrap(false)
        self.facts[index] = { key = key, value = value }
    end
end

local function actionButton(self, index)
    local control = self.actionButtons[index]
    if not control then
        control = Theme.actionButton(self.actionArea, "secondary", "", 100, function(button)
            local action = button.action
            if action == "mail" then
                local order = self:selectedOrder()
                if order then
                    self:setStatus(self.service:draftMail(order))
                    self:refresh()
                end
            elseif countedActions[action] then
                self:choose(action)
            else
                self:run(action)
            end
        end, 30)
        self.actionButtons[index] = control
    end
    return control
end

-- What happened to the order, the newest first; without the record of the
-- actions, the last one that is known. The second value says why it is missing.
local function eventsOf(self, order)
    local entries, status = Audit.entries(self.service, order)
    local rows, now = {}, self.core.platform:serverTime()
    if entries then
        for index = #entries, 1, -1 do
            local entry = entries[index]
            local action = self:actionName(order, entry.action)
            local material = order.materials[entry.row]
            if material then
                action = action .. " · " .. display(self:itemName(material.item))
            end
            rows[#rows + 1] = {
                title = L.craftTimelineRow:format(display(self:name(entry.actor)), action, entry.quantity),
                when = moment(entry.at, now) .. " · " .. L.craftObservationMethods[entry.source],
            }
        end
    elseif order.lastAction then
        rows[#rows + 1] = {
            title = L.craftEvidence:format(self:actionName(order, order.lastAction)),
            when = moment(order.changed, now),
        }
    end
    rows[#rows + 1] = {
        title = L.craftTimelineCreated:format(display(self:name(order.owner))),
        when = moment(order.created, now),
    }
    return rows, status
end

-- Who takes part, how it is delivered, the notes: caption and value.
local function factsOf(self, order)
    local facts = {
        { L.craftFactRequester, display(self:name(order.owner)) },
    }
    if order.assignee then
        facts[#facts + 1] = { L.craftFactArtisan, display(self:name(order.assignee)) }
    elseif order.target then
        facts[#facts + 1] = { L.craftFactTarget, display(self:name(order.target)) }
    end
    facts[#facts + 1] =
        { L.craftCreateMethod, order.service and L.craftServiceMethod or L.craftMethods[order.method] }
    if order.notes ~= "" then
        facts[#facts + 1] = { L.craftFactNotes, L.craftQuoted:format(display(order.notes)) }
    end
    return facts
end

View.eventsOf, View.factsOf, View.countedActions = eventsOf, factsOf, countedActions

local function addActionButtons(self, order, actions, controls)
    for index, action in ipairs(actions) do
        local control = actionButton(self, index)
        control.action = action
        local caption = action == "mail" and L.craftDraftMail or self:actionName(order, action)
        control:SetText(caption)
        Theme.setText(control.label, caption)
        Theme.styleButton(control, redActions[action] and "red" or "secondary")
        control:SetWidth(
            math.min(self.historyWidth or 246, math.ceil(Theme.textWidth(control.label, 7)) + 24)
        )
        controls[#controls + 1] = control
    end
    for index = #actions + 1, #self.actionButtons do
        self.actionButtons[index]:Hide()
    end
end

local function addReference(self, order, controls)
    local me = self.core.character
    self.canCopyReference = order.assignee and (order.assignee == me or order.owner == me)
        or order.materialHolder == me
    if not self.canCopyReference and self.copyingReference then
        self.reference:ClearFocus()
    end
    self.copyReference:SetShown(self.canCopyReference and not self.copyingReference)
    self.reference:SetShown(self.canCopyReference and self.copyingReference == true)
    if self.canCopyReference then
        controls[#controls + 1] = self.copyingReference and self.reference or self.copyReference
    end
end

-- The controls for an order, in the order of the page: whom to write to, the
-- actions but `primary`, which has its own button, the menus, the reference.
local function controlsOf(self, order, primary)
    local core, controls = self.core, {}
    local actions, extend, method = self:otherActions(order, primary)
    local other = order.owner == core.character and order.assignee or order.owner
    if other and other ~= core.character and core.platform.api.ChatFrameUtil then
        controls[#controls + 1] = self.contact
    end
    self.contact:SetShown(controls[1] == self.contact)
    addActionButtons(self, order, actions, controls)
    self.extendMenu:SetShown(extend)
    if extend then
        controls[#controls + 1] = self.extendMenu
    end
    self.methodMenu:SetShown(method)
    if method then
        controls[#controls + 1] = self.methodMenu
    end
    addReference(self, order, controls)
    return controls
end

-- One beside the other, on more lines when they do not fit. Returns the height.
local function wrapControls(controls, width)
    local x, line = 0, 0
    for _, control in ipairs(controls) do
        local w = control:GetWidth() or 100
        if x > 0 and x + w > width then
            x, line = 0, line + 1
        end
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", x, -line * 34)
        control:Show()
        x = x + w + 6
    end
    return #controls > 0 and (line + 1) * 34 or 0
end

-- The facts end above the actions; `top` is where the first one begins, from the
-- bottom of the column.
local function drawFacts(self, facts, top)
    for index, fact in ipairs(self.facts) do
        local row = facts[index]
        fact.key:SetShown(row ~= nil)
        fact.value:SetShown(row ~= nil)
        if row then
            local y = top - (index - 1) * 20
            fact.key:ClearAllPoints()
            fact.key:SetPoint("BOTTOMLEFT", self.actionArea, "BOTTOMLEFT", 0, y - 16)
            fact.value:ClearAllPoints()
            fact.value:SetPoint("BOTTOMRIGHT", self.actionArea, "BOTTOMRIGHT", 0, y - 16)
            fact.value:SetPoint("LEFT", fact.key, "RIGHT", 8, 0)
            Theme.setText(fact.key, row[1])
            Theme.setText(fact.value, row[2])
        end
    end
end

-- As many events as fit between `offset`, from the top, and the facts.
local function drawTimeline(self, rows, offset, factTop)
    local panelHeight = (self.historyPanel:GetHeight() or 300) - sizes.partHeader - sizes.partGap
    local fit = math.max(0, math.floor((panelHeight - factTop - offset - 10) / 38))
    for index, row in ipairs(self.timeline) do
        local entry = index <= fit and rows[index]
        row:SetShown(not not entry)
        if entry then
            row:SetPoint("TOPLEFT", 0, -offset - (index - 1) * 38)
            row:SetPoint("TOPRIGHT", 0, -offset - (index - 1) * 38)
            row.dot:SetColorTexture(unpack(index == 1 and colors.goldTitle or colors.gold))
            Theme.setText(row.title, entry.title)
            Theme.setText(row.when, entry.when)
        end
    end
end

function View:refreshHistory(order, primary)
    local core = self.core
    local rows, status = eventsOf(self, order)
    local retry = not core.rosterStaleAt and order.owner ~= core.character and status == "craftAuditRetry"
    self.historyRetry:SetShown(retry)
    local facts = factsOf(self, order)
    local height = wrapControls(controlsOf(self, order, primary), self.historyWidth or 246)
    self.actionArea:SetHeight(math.max(1, height))
    local factTop = height + #facts * 20 + 8
    drawFacts(self, facts, factTop)
    drawTimeline(self, rows, retry and 30 or 0, factTop)
end
