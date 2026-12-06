local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Catalog = addon.RecipeExchangeModel, addon.NameCatalog
local View = {}
View.__index = View
addon.RecipeExchangeView = View

local states = {
    open = "recipeOpen",
    cancelled = "recipeCancelled",
    learned = "recipeLearned",
    acquired = "recipeAcquired",
}
local tabs = {
    { "missing", "recipeMissing" },
    { "bags", "recipeBags" },
    { "W", "recipeWishes" },
    { "O", "recipeOffers" },
}
local durations = { 7, 14, 30, 60, 90, 0 }
local defaultDuration = 2

local function button(parent, caption, width, x, y, onClick)
    local control = Widgets.button(parent, caption, width, onClick)
    control:SetPoint("TOPLEFT", x, y)
    return control
end

local function label(parent, y)
    local text = Theme.label(parent, "GameFontHighlight")
    text:SetPoint("TOPLEFT", 0, y)
    text:SetPoint("TOPRIGHT", -4, y)
    text:SetJustifyV("TOP")
    return text
end

local function nameOf(recipe)
    return recipe.name and Widgets.display(recipe.name) or L.pickerUnknownItem
end

function View.new(core, parent, heading)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -9)
    pane:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -22, 10)
    local self = setmetatable(
        { core = core, recipes = core.recipes, pane = pane, mode = "missing", page = 1, tabs = {}, rows = {} },
        View
    )
    for index, entry in ipairs(tabs) do
        local mode = entry[1]
        local tab = Theme.tab(pane, L[entry[2]], 105, function()
            self.mode, self.page, self.selection, self.status = mode, 1, nil, nil
            self.search:SetText("")
            self:refresh()
        end)
        tab:SetPoint("TOPLEFT", (index - 1) * 112, 0)
        self.tabs[mode] = tab
    end
    self.skills = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
    self.skills:SetPoint("TOPLEFT", 0, -36)
    self.skills:SetSize(170, 23)
    self.skills:SetupMenu(function(_, menu)
        for _, skill in ipairs(self.professions or {}) do
            menu:CreateRadio(Widgets.display(skill.name), function(id)
                return id == self.profession
            end, function(id)
                self.profession, self.page, self.status = id, 1, nil
                self:refresh()
            end, skill.id)
        end
    end)
    self.skills:SetDefaultText(L.recipeChooseProfession)
    self.searchLabel = Theme.label(pane, "GameFontHighlightSmall", Theme.colors.muted)
    self.searchLabel:SetPoint("TOPLEFT", 186, -43)
    self.searchLabel:SetText(L.recipeSearch)
    self.search = CreateFrame("EditBox", nil, pane, "InputBoxTemplate")
    self.search:SetHeight(22)
    self.search:SetPoint("TOPLEFT", 246, -36)
    self.search:SetPoint("TOPRIGHT", -3, -36)
    self.search:SetAutoFocus(false)
    self.search:SetMaxLetters(80)
    self.search:SetScript("OnTextChanged", function(_, userInput)
        if userInput then
            self.page, self.status = 1, nil
            self:refresh()
        end
    end)
    self.search:SetScript("OnEscapePressed", function(box)
        box:ClearFocus()
    end)
    self:buildRows(pane)
    self.body = label(pane, -70)
    self.loading = addon.LoadingView.new(pane)
    self.loading.pane:SetPoint("TOPLEFT", 0, -70)
    self.loading.pane:SetPoint("TOPRIGHT", 0, -70)
    self.loading.pane:SetHeight(108)
    self.statusText = label(pane, -288)
    self.back = button(pane, L.recipeBack, 120, 0, -34, function()
        self.selection, self.status = nil, nil
        self:refresh()
    end)
    self.durationButton = button(pane, "", 120, 0, -239, function()
        self.duration = self.duration % #durations + 1
        self:refresh()
    end)
    self.request = button(pane, L.recipeCreateWish, 120, 128, -239, function()
        self:statusOf(self.recipes:publish("W", self.selection.item, durations[self.duration]))
    end)
    self.offer = button(pane, L.recipeCreateOffer, 134, 0, -239, function()
        self:statusOf(self.recipes:publish("O", self.selection.item, 7))
    end)
    self.contact = button(pane, L.recipeContact, 108, 143, -239, function()
        self:whisper(self.contactOwner)
    end)
    self.cancel = button(pane, L.recipeCancel, 105, 259, -239, function()
        self:statusOf(self.recipes:cancel(self.current))
    end)
    self.candidatePage = button(pane, L.recipeMoreCandidates, 140, 0, -266, function()
        self.candidateOffset = self.candidateOffset + 3
        self:refresh()
    end)
    return self
end

function View:buildRows(pane)
    for index = 1, 6 do
        local y = -93 - (index - 1) * 27
        local control = Theme.button(pane, "", 300, 24, function()
            local entry = self.visible[index]
            self:open(entry.recipe.item, entry.owner, entry.row, self.mode == "missing")
        end)
        Widgets.itemIcon(control, 19, 5)
        control.label:SetPoint("TOPLEFT", 31, 0)
        local action = Widgets.button(pane, "", 108, function()
            self:act(self.visible[index])
        end)
        action:SetPoint("TOPRIGHT", -2, y)
        self.rows[index] = { control = control, action = action, y = y }
    end
    self.previous = button(pane, L.membersPrevious, 92, 0, -260, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.next = button(pane, L.membersNext, 92, 185, -260, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.pageLabel = Theme.label(pane, "GameFontHighlight", Theme.colors.muted)
    self.pageLabel:SetPoint("TOPLEFT", 116, -265)
end

function View:statusOf(status)
    self.status = status
    self:refresh()
end

function View:whisper(owner)
    local core = self.core
    local member = core:verified() and owner and core.roster.members[owner]
    local chat = core.platform.api.ChatFrameUtil
    if member and chat then
        core.platform:read(chat.SendTell, member.target)
    end
end

function View:act(entry)
    if not entry or not self.core:verified() then
        return
    end
    if not entry.location and entry.offer then
        self:whisper(entry.offer.owner)
    elseif entry.wish then
        self:statusOf(self.recipes:cancel(entry.wish))
    elseif not entry.location and entry.recipe.transferable ~= false then
        self:statusOf(self.recipes:publish("W", entry.recipe.item, durations[defaultDuration]))
    end
end

function View:open(item, owner, row, fromChecklist)
    self.status = nil
    self.selection = {
        item = item,
        owner = owner,
        key = row and Model.key(row.kind, row.spell),
        fromChecklist = fromChecklist,
    }
    self.candidateOffset, self.candidateItem, self.candidates, self.duration = 0, nil, nil, defaultDuration
    self:refresh()
end

function View:missing(at)
    self.professions = self.recipes.checklist:professions(at)
    self.skill = self.professions[1]
    for _, skill in ipairs(self.professions) do
        if skill.id == self.profession then
            self.skill = skill
            break
        end
    end
    self.profession = self.skill and self.skill.id
    return self.recipes.checklist:rows(self.skill, at)
end

local function listingText(entry)
    local title = nameOf(entry.recipe)
    if entry.row then
        local status = entry.active and states.open
            or entry.row.state == "open" and "recipeExpired"
            or states[entry.row.state]
        return L.recipeListRow:format(title, Widgets.display(entry.name or L.none), L[status])
    elseif entry.acquired then
        return L.recipeNewRow:format(title)
    end
    return title
end

local function missingText(entry)
    local recipe = entry.recipe
    local title = recipe.rank and L.recipeMissingRank:format(nameOf(recipe), recipe.rank) or nameOf(recipe)
    local status = entry.location and L[entry.location]
        or entry.offer and L.recipeHasOffer:format(Widgets.display(entry.offer.name or L.none))
        or entry.wish and L.recipeYouWant
        or recipe.transferable == false and L.recipePersonalOnly
        or L.recipeNoOffer
    return title .. " · " .. status
end

function View:refreshList(at)
    local missing = self.mode == "missing"
    local entries, status, initial
    if missing then
        entries, status, initial = self:missing(at)
    else
        entries, status = self.recipes:find(self.mode), "recipeEmpty"
    end
    self.loading:set(initial and L.recipeCatalogReading or nil)
    if initial then
        entries, status = {}, nil
    end
    local query = Catalog.key(self.search:GetText())
    if query ~= "" then
        local cache = self.filtered
        if not cache or cache.source ~= entries or cache.query ~= query then
            local filtered = {}
            for _, entry in ipairs(entries) do
                if Catalog.key(entry.recipe.name):find(query, 1, true) then
                    filtered[#filtered + 1] = entry
                end
            end
            cache = { source = entries, query = query, rows = filtered }
            self.filtered = cache
        end
        entries = cache.rows
    end
    local pageSize = #self.rows
    local pages = math.max(1, math.ceil(#entries / pageSize))
    self.page = math.max(1, math.min(self.page, pages))
    self.visible = {}
    local message = (#entries == 0 and query ~= "" and (not status or status == "recipeEmpty"))
            and L.recipeSearchEmpty
        or status and (#entries == 0 or missing) and L[status]
        or ""
    Theme.setText(self.body, initial and "" or message)
    for index, widgets in ipairs(self.rows) do
        local entry = entries[(self.page - 1) * pageSize + index]
        local action
        if entry then
            self.visible[index] = entry
            Widgets.setItem(widgets.control, entry.recipe.item)
            if missing then
                action = not entry.location and entry.offer and L.recipeContact
                    or entry.wish and L.recipeCancel
                    or not entry.location and entry.recipe.transferable ~= false and L.recipeCreateWish
            end
            Theme.setText(widgets.control, missing and missingText(entry) or listingText(entry))
            local dim = missing and not entry.offer and not entry.wish and not entry.location
            widgets.control.label:SetTextColor(unpack(dim and Theme.colors.muted or Theme.colors.text))
            local right = action and 117 or 2
            if widgets.right ~= right then
                Widgets.span(widgets.control, self.pane, 0, widgets.y, right)
                widgets.right = right
            end
            if action then
                Theme.setText(widgets.action, action)
            end
        end
        widgets.control:SetShown(entry ~= nil)
        widgets.action:SetShown(not not action)
    end
    for _, widget in ipairs({ self.previous, self.next, self.pageLabel }) do
        widget:SetShown(pages > 1)
    end
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    Theme.setText(self.pageLabel, ("%d / %d"):format(self.page, pages))
end

function View:refreshDetail(at)
    local selection = self.selection
    local recipe, problem = self.recipes:metadataFor(selection.item)
    if not recipe then
        Theme.setText(self.body, L[problem == "other" and "recipeNotRecipe" or "recipeUnknown"])
        return
    end
    local lines = { nameOf(recipe), L.recipeSkill:format(recipe.rank or L.none) }
    if recipe.professionName then
        lines[#lines + 1] = L.recipeProfession:format(Widgets.display(recipe.professionName))
    end
    if recipe.level then
        lines[#lines + 1] = L.recipeLevel:format(recipe.level)
    end
    if recipe.restricted then
        lines[#lines + 1] = L.recipeRestricted
    end
    if recipe.transferable == false then
        lines[#lines + 1] = L.recipePersonalOnly
    end
    local bags, bank = self.recipes:inventory("bags"), self.recipes:inventory("bank")
    local owned = bags.recipes[recipe.spell] and "recipeInBags"
        or bank.recipes[recipe.spell] and "recipeInBank"
    if owned then
        lines[#lines + 1] = L[owned]
        if owned == "recipeInBank" then
            local status, scannedAt = self.recipes:bankStatus()
            lines[#lines + 1] = L[status]:format(scannedAt and self:date(scannedAt) or "")
        end
    end
    local records = selection.owner and self.recipes:rows(selection.owner)
    local row = records and records[selection.key]
    self.current, self.contactOwner = row, nil
    if row then
        local member = self.core.roster.members[selection.owner]
        local status = Model.active(row, at) and states.open
            or row.state == "open" and "recipeExpired"
            or states[row.state]
        lines[#lines + 1] = L.recipeListRow:format(
            L[status],
            Widgets.display(member and member.target or L.none),
            row.expires == 0 and L.recipeNoExpiry or L.recipeUntil:format(self:date(row.expires))
        )
        if Model.active(row, at) then
            if selection.owner == self.core.character then
                self.cancel:Show()
            else
                self.contactOwner = selection.owner
            end
        end
    elseif selection.fromChecklist then
        for _, entry in ipairs(self:missing(at)) do
            if entry.recipe.spell == recipe.spell then
                if entry.wish then
                    self.current = entry.wish
                    self.cancel:Show()
                    lines[#lines + 1] = L.recipeYouWant
                elseif not owned and not entry.offer and recipe.transferable ~= false then
                    local days = durations[self.duration]
                    Theme.setText(
                        self.durationButton,
                        days == 0 and L.recipeNoExpiry or L.recipeDays:format(days)
                    )
                    self.durationButton:Show()
                    self.request:Show()
                end
                for index = 1, math.min(3, #(entry.holders or {})) do
                    local holder = entry.holders[index]
                    self.contactOwner = self.contactOwner or holder.owner
                    lines[#lines + 1] = L.recipeHasOffer:format(Widgets.display(holder.name or L.none))
                end
                break
            end
        end
    end
    self.contact:SetShown(self.contactOwner ~= nil)
    local inBags = bags.items[recipe.item]
    self.offer:SetShown(inBags ~= nil and not (row and row.kind == "O" and self.cancel:IsShown()))
    self.offer:SetEnabled(bags.available[recipe.item] == true)
    if inBags and not bags.available[recipe.item] then
        lines[#lines + 1] = L.recipeOfferBound
    end
    if inBags then
        self:appendCandidates(recipe, lines, at)
    end
    Theme.setText(self.body, table.concat(lines, "\n"))
end

function View:date(at)
    return self.core.platform:read(self.core.platform.api.date, L.profileDateFormat, at) or L.none
end

function View:appendCandidates(recipe, lines, at)
    if self.candidateItem ~= recipe.item or at >= self.candidateAt + 3 then
        self.candidateItem, self.candidateAt = recipe.item, at
        self.candidates = self.recipes:candidates(recipe)
    end
    if self.candidateOffset >= #self.candidates then
        self.candidateOffset = 0
    end
    if #self.candidates > 0 then
        lines[#lines + 1] = L.recipeCandidates
        for index = self.candidateOffset + 1, math.min(self.candidateOffset + 3, #self.candidates) do
            local candidate = self.candidates[index]
            lines[#lines + 1] = L.recipeCandidateRow:format(
                Widgets.display(candidate.name or L.none),
                candidate.rank or L.none,
                L["recipeTier" .. candidate.tier],
                candidate.evidence and L[candidate.evidence] or ""
            )
        end
    end
    self.candidatePage:SetShown(#self.candidates > 3)
end

function View:refresh()
    local at = self.core.platform:serverTime()
    local ready = at ~= nil and self.recipes.registered and self.core:verified()
    local detail = ready and self.selection ~= nil
    if detail or not ready then
        self.loading:set(nil)
    end
    for mode, tab in pairs(self.tabs) do
        tab:SetEnabled(ready and (detail or self.mode ~= mode))
        Theme.selectTab(tab, self.mode == mode)
    end
    self.back:SetShown(detail)
    self.skills:SetShown(ready and not detail and self.mode == "missing")
    self.search:SetShown(ready and not detail)
    self.searchLabel:SetShown(ready and not detail)
    for _, control in ipairs({
        self.offer,
        self.contact,
        self.cancel,
        self.candidatePage,
        self.request,
        self.durationButton,
    }) do
        control:Hide()
    end
    if not ready or detail then
        for _, row in ipairs(self.rows) do
            row.control:Hide()
            row.action:Hide()
        end
        self.previous:Hide()
        self.next:Hide()
        self.pageLabel:Hide()
    end
    if not ready then
        if self.core.state ~= "authorized" then
            self.selection, self.status, self.skill, self.profession = nil, nil, nil, nil
        end
        Theme.setText(self.body, L.unavailable)
    else
        if not self.nextRecovery or at >= self.nextRecovery then
            self.nextRecovery = at + 300
            self.recipes:touch()
        end
        if detail then
            self:refreshDetail(at)
        else
            self:refreshList(at)
            local caption = self.skill and Widgets.display(self.skill.name) or L.recipeChooseProfession
            if self.skillCaption ~= caption then
                self.skillCaption = caption
                self.skills:SetDefaultText(caption)
            end
        end
    end
    Theme.setText(self.statusText, ready and self.status and L[self.status] or "")
end
