local _, addon = ...
local L, Widgets = addon.L, addon.Widgets
local Model = addon.RecipeExchangeModel
local Catalog, Picker = addon.NameCatalog, addon.NamePicker
local View = {}
View.__index = View
addon.RecipeExchangeView = View

local durations = { 7, 14, 30, 60, 90, 0 }
local states = {
    open = "recipeOpen",
    cancelled = "recipeCancelled",
    learned = "recipeLearned",
    acquired = "recipeAcquired",
}

local function button(parent, label, width, x, y, handler)
    local control = Widgets.button(parent, label, width, handler)
    control:SetPoint("TOPLEFT", x, y)
    return control
end

local function label(parent, y)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", 0, y)
    text:SetPoint("TOPRIGHT", -4, y)
    text:SetJustifyH("LEFT")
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
        { core = core, recipes = core.recipes, pane = pane, mode = "bags", page = 1, duration = 2 },
        View
    )
    self.picker = Picker.new(pane)
    self.tabs = {}
    for index, entry in ipairs({
        { "bags", L.recipeBags },
        { "W", L.recipeWishes },
        { "O", L.recipeOffers },
    }) do
        self.tabs[entry[1]] = button(pane, entry[2], 122, (index - 1) * 128, 0, function()
            self.mode, self.page, self.selection, self.status = entry[1], 1, nil, nil
            self:refresh()
        end)
    end
    self.bank = label(pane, -32)
    self.body = label(pane, -82)
    self.statusText = label(pane, -302)

    self.search = button(pane, L.recipeSearch, 160, 0, -60, function()
        local seeds = {}
        for _, row in ipairs(self.recipes:find(self.mode)) do
            local item = row.item or (row.recipe and row.recipe.item)
            if item then
                seeds[#seeds + 1] = item
            end
        end
        self.picker:open(L.recipeSearch, function(query)
            local rows, issue = Catalog.items(core, query, seeds)
            if not rows then
                return nil, issue
            end
            local recipes = {}
            for _, row in ipairs(rows) do
                if Catalog.isRecipe(core.platform, row.id) ~= false then
                    recipes[#recipes + 1] = row
                end
            end
            return recipes
        end, function(row)
            self.recipes:itemChanged(row.id)
            self:open(row.id)
        end, nil, L.pickerItemsEmpty)
    end)

    self.durationButton = button(pane, "", 120, 0, -195, function()
        self.duration = self.duration % #durations + 1
        self:refresh()
    end)
    self.want = button(pane, L.recipeCreateWish, 145, 128, -195, function()
        self.status = self.recipes:publish("W", self.selection.item, durations[self.duration])
        self:refresh()
    end)
    self.offer = button(pane, L.recipeCreateOffer, 145, 280, -195, function()
        self.status = self.recipes:publish("O", self.selection.item, 7)
        self:refresh()
    end)
    self.cancel = button(pane, L.recipeCancel, 127, 280, -195, function()
        self.status = self.recipes:cancel(self.current)
        self:refresh()
    end)
    self.back = button(pane, L.recipeBack, 120, 0, -60, function()
        self.selection, self.status = nil, nil
        self:refresh()
    end)
    self.candidateText = label(pane, -223)
    self.candidatePage = button(pane, L.recipeMoreCandidates, 148, 277, -269, function()
        self.candidateOffset = self.candidateOffset + 3
        self:refresh()
    end)

    self.rows = {}
    for index = 1, 6 do
        self.rows[index] = button(pane, "", 426, 0, -91 - (index - 1) * 27, function()
            local entry = self.visible[index]
            if entry then
                self:open(entry.recipe.item, entry.owner, entry.row)
            end
        end)
        Widgets.span(self.rows[index], pane, 0, -91 - (index - 1) * 27, 4)
    end
    self.previous = button(pane, L.membersPrevious, 92, 0, -266, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.next = button(pane, L.membersNext, 92, 185, -266, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.sharing = button(pane, "", 145, 281, -266, function()
        self.recipes:toggleFinds()
        self:refresh()
    end)
    self.pageLabel = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.pageLabel:SetPoint("TOPLEFT", 116, -271)
    return self
end

function View:open(item, owner, row)
    self.status = nil
    if not item then
        self.status = "recipeEnterItem"
    else
        self.selection = { item = item, owner = owner, key = row and Model.key(row.kind, row.spell) }
        self.candidateOffset, self.candidateItem, self.candidates = 0, nil, nil
    end
    self:refresh()
end

function View:date(at)
    return self.core.platform:read(self.core.platform.api.date, L.profileDateFormat, at) or L.none
end

function View:setView(ready)
    local detail = ready and self.selection ~= nil
    local listing = ready and not detail
    self.search:SetShown(listing)
    self.back:SetShown(detail)
    self.body:SetShown(ready)
    self.durationButton:Hide()
    self.want:Hide()
    self.offer:Hide()
    self.cancel:Hide()
    self.candidateText:Hide()
    self.candidatePage:Hide()
    self.pageLabel:Hide()
    self.sharing:Hide()
    self.previous:Hide()
    self.next:Hide()
    for _, row in ipairs(self.rows) do
        row:Hide()
    end
    for mode, tab in pairs(self.tabs) do
        tab:SetEnabled(ready and (detail or mode ~= self.mode))
    end
end

function View:refreshList()
    local entries = self.recipes:find(self.mode)
    if self.mode == "bags" then
        self.sharing:SetText(L.recipeShareFinds:format(self.recipes:shareFinds() and L.yes or L.no))
        self.sharing:Show()
    end
    local pages = math.max(1, math.ceil(#entries / #self.rows))
    self.page = math.min(math.max(self.page, 1), pages)
    self.visible = {}
    self.body:SetText(#entries == 0 and L.recipeEmpty or "")
    for index, buttonRow in ipairs(self.rows) do
        local entry = entries[(self.page - 1) * #self.rows + index]
        if entry then
            local text = nameOf(entry.recipe)
            if entry.row then
                local status = entry.active and states.open
                    or (entry.row.state == "open" and "recipeExpired" or states[entry.row.state])
                text = L.recipeListRow:format(text, Widgets.display(entry.name or L.none), L[status])
            elseif entry.acquired then
                text = L.recipeNewRow:format(text)
            end
            self.visible[index] = entry
            buttonRow:SetText(text)
            buttonRow:Show()
        end
    end
    if pages > 1 then
        self.previous:SetEnabled(self.page > 1)
        self.next:SetEnabled(self.page < pages)
        self.pageLabel:SetText(("%d / %d"):format(self.page, pages))
        self.previous:Show()
        self.next:Show()
        self.pageLabel:Show()
    end
end

function View:refreshDetail(at)
    local current = self.selection
    local recipe, reason = self.recipes:metadataFor(current.item)
    if not recipe then
        self.body:SetText(L[reason == "other" and "recipeNotRecipe" or "recipeUnknown"])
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
    local rows = current.owner and self.recipes:rows(current.owner)
    self.current = rows and rows[current.key]
    local row = self.current
    if row then
        local member = self.core.roster.members[current.owner]
        lines[#lines + 1] = L.recipeOwner:format(Widgets.display(member and member.target or L.none))
        local status = Model.active(row, at) and states.open
            or (row.state == "open" and "recipeExpired" or states[row.state])
        lines[#lines + 1] = L.recipeState:format(L[status])
        lines[#lines + 1] = row.expires == 0 and L.recipeNoExpiry
            or L.recipeUntil:format(self:date(row.expires))
    end
    local bags = self.recipes:inventory("bags")
    local inBags = bags.items[recipe.item]
    if inBags and not bags.available[recipe.item] then
        lines[#lines + 1] = L.recipeOfferBound
    end
    self.body:SetText(table.concat(lines, "\n"))

    local cancellable = row and current.owner == self.core.character and Model.active(row, at)
    local days = durations[self.duration]
    self.durationButton:SetText(days == 0 and L.recipeNoExpiry or L.recipeDays:format(days))
    self.durationButton:SetShown(not cancellable)
    self.want:SetShown(not cancellable)
    self.cancel:SetShown(cancellable == true)
    self.offer:SetShown(not cancellable and inBags ~= nil)
    self.offer:SetEnabled(bags.available[recipe.item] == true)

    if inBags then
        if self.candidateItem ~= current.item or at >= self.candidateAt + 3 then
            self.candidateItem, self.candidateAt = current.item, at
            self.candidates = self.recipes:candidates(recipe)
        end
        local candidates = self.candidates
        if self.candidateOffset >= #candidates then
            self.candidateOffset = 0
        end
        local names = { #candidates == 0 and L.recipeNoCandidates or L.recipeCandidates }
        for index = self.candidateOffset + 1, math.min(self.candidateOffset + 3, #candidates) do
            local candidate = candidates[index]
            names[#names + 1] = L.recipeCandidateRow:format(
                Widgets.display(candidate.name or L.none),
                candidate.rank or L.none,
                L["recipeTier" .. candidate.tier],
                candidate.evidence and L[candidate.evidence] or ""
            )
        end
        self.candidateText:SetText(table.concat(names, "\n"))
        self.candidateText:Show()
        self.candidatePage:SetShown(#candidates > 3)
    end
end

function View:refresh()
    local at = self.core.platform:serverTime()
    local ready = at ~= nil and self.recipes.registered and self.core:verified()
    self:setView(ready)
    if not ready then
        self.bank:SetText(L.unavailable)
        self.statusText:SetText("")
        if self.core.state ~= "authorized" then
            self.selection, self.status, self.candidates = nil, nil, nil
            self.picker:close()
        end
        return
    end
    self.recipes:touch()
    local bankStatus, scannedAt = self.recipes:bankStatus()
    self.bank:SetText(L[bankStatus]:format(scannedAt and self:date(scannedAt) or ""))
    if self.selection then
        self:refreshDetail(at)
    else
        self:refreshList()
    end
    self.statusText:SetText(self.status and L[self.status] or "")
end
