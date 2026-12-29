local _, addon = ...
-- Ricette: the card of a recipe, with where it is found, what is known of the
-- copies in the guild and the buttons for the listings.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model, Sources = addon.RecipeExchangeModel, addon.RecipeSources
local colors, sizes = Theme.colors, Theme.sizes
local moment = addon.CalendarWords.shortMoment
local View = addon.RecipeExchangeView
local ui = View.ui
local durations, nameOf, states = ui.durations, ui.nameOf, ui.states

-- The width of the card beside the list.
local sideWidth = 250

function View:buildSide(pane)
    local side = Theme.panel(pane, "")
    side:SetPoint("TOPRIGHT", 0, -48)
    side:SetPoint("BOTTOMRIGHT", 0, 22)
    self.side = side
    local body = side.body
    self.back = Theme.link(body, L.recipeBackShort, function()
        self.selection, self.status = nil, nil
        self:refresh()
    end)
    self.back:SetPoint("TOPLEFT")
    self.detailItem = Theme.itemSlot(body, 36)
    self.detailItem:SetPoint("TOPLEFT", 0, -28)
    self.detailName = Theme.text(body, "body", colors.text)
    self.detailName:SetPoint("TOPLEFT", 46, -30)
    self.detailName:SetPoint("TOPRIGHT", 0, -30)
    self.detailName:SetWordWrap(false)
    self.detailMeta = Theme.text(body, "meta", colors.muted)
    self.detailMeta:SetPoint("TOPLEFT", 46, -48)
    self.detailMeta:SetPoint("TOPRIGHT", 0, -48)
    self.detailMeta:SetWordWrap(false)
    self.detailFacts = addon.Facts.new(body)
    local function action(kind, caption, onClick)
        local control = Theme.actionButton(body, kind, caption, 200, onClick, 32)
        control:SetPoint("LEFT")
        control:SetPoint("RIGHT")
        return control
    end
    self.contact = action("primary", L.recipeContact, function()
        self:whisper(self.contactOwner)
    end)
    self.request = action("secondary", L.recipeCreateWish, function()
        self:statusOf(self.recipes:publish("W", self.selection.item, durations[self.duration]))
    end)
    self.durationButton = action("secondary", "", function()
        self.duration = self.duration % #durations + 1
        self:refresh()
    end)
    self.offer = action("secondary", L.recipeCreateOffer, function()
        self:statusOf(self.recipes:publish("O", self.selection.item, 7))
    end)
    self.cancel = action("red", L.recipeCancel, function()
        self:statusOf(self.recipes:cancel(self.current))
    end)
    self.candidatePage = Theme.link(body, L.recipeMoreCandidates, function()
        self.candidateOffset = self.candidateOffset + 3
        self:refresh()
    end)
    self.sideButtons = { self.contact, self.request, self.durationButton, self.offer, self.cancel }
end

-- The profession with the skill that it asks for, and the level.
local function metaOf(recipe)
    local meta = {}
    if recipe.professionName then
        meta[#meta + 1] = recipe.rank
                and L.recipeRequires:format(Widgets.display(recipe.professionName), recipe.rank)
            or Widgets.display(recipe.professionName)
    elseif recipe.rank then
        meta[#meta + 1] = L.recipeSkill:format(recipe.rank)
    end
    if recipe.level then
        meta[#meta + 1] = L.recipeLevel:format(recipe.level)
    end
    return table.concat(meta, " · ")
end

-- What holds for every copy of the recipe, and where this character has one.
local function addOwned(self, recipe, lines)
    if recipe.restricted then
        lines[#lines + 1] = L.recipeRestricted
    end
    if recipe.transferable == false then
        lines[#lines + 1] = L.recipePersonalOnly
    end
    local bags, bank = self.recipes:inventory("bags"), self.recipes:inventory("bank")
    local mailbox = self.recipes:inventory("mailbox")
    local owned = bags.recipes[recipe.spell] and "recipeInBags"
        or bank.recipes[recipe.spell] and "recipeInBank"
        or mailbox.recipes[recipe.spell] and "recipeInMail"
    if owned then
        lines[#lines + 1] = L[owned]
        if owned == "recipeInBank" then
            local status, scannedAt = self.recipes:bankStatus()
            lines[#lines + 1] =
                L[status]:format(scannedAt and moment(scannedAt, self.core.platform:serverTime()) or "")
        end
    end
    return owned
end

-- The listing that was opened: its state, who made it and until when.
local function addListing(self, row, at, lines)
    local owner, active = self.selection.owner, Model.active(row, at)
    local member = self.core.roster.members[owner]
    local status = active and states.open or row.state == "open" and "recipeExpired" or states[row.state]
    lines[#lines + 1] = {
        L[status],
        Widgets.display(member and member.target or L.none),
        detail = row.expires == 0 and L.recipeNoExpiry or L.recipeUntil:format(moment(row.expires, at)),
    }
    if active and owner == self.core.character then
        self.cancel:Show()
    elseif active then
        self.contactOwner = owner
    end
end

-- A recipe opened from the missing ones: the own request, or the button that
-- makes one, and who in the guild has a copy.
local function addMissing(self, entry, recipe, owned, lines)
    if entry.wish then
        self.current = entry.wish
        self.cancel:Show()
        lines[#lines + 1] = L.recipeYouWant
    elseif not owned and not entry.offer and recipe.transferable ~= false then
        local days = durations[self.duration]
        local caption = days == 0 and L.recipeNoExpiry or L.recipeDays:format(days)
        self.durationButton:SetText(caption)
        Theme.setText(self.durationButton.label, caption)
        self.durationButton:Show()
        self.request:Show()
    end
    local holders = entry.holders or {}
    if #holders > 0 then
        lines[#lines + 1] = { title = L.recipeInGuild }
    end
    for index = 1, math.min(3, #holders) do
        local holder = holders[index]
        self.contactOwner = self.contactOwner or holder.owner
        lines[#lines + 1] = L.recipeHasOffer:format(Widgets.display(holder.name or L.none))
    end
end

local function drawContact(self)
    self.contact:SetShown(self.contactOwner ~= nil)
    if self.contactOwner then
        local member = self.core.roster.members[self.contactOwner]
        local caption = member and member.target and L.recipeAskFrom:format(Widgets.display(member.target))
            or L.recipeContact
        self.contact:SetText(caption)
        Theme.setText(self.contact.label, caption)
    end
end

-- A copy in the bags can be offered: the button, and who could use it.
local function drawOffer(self, recipe, row, at, lines)
    local bags = self.recipes:inventory("bags")
    local inBags = bags.items[recipe.item]
    self.offer:SetShown(inBags ~= nil and not (row and row.kind == "O" and self.cancel:IsShown()))
    Theme.allow(self.offer, bags.available[recipe.item] == true, L.recipeOfferBound)
    if inBags and not bags.available[recipe.item] then
        lines[#lines + 1] = L.recipeOfferBound
    end
    if inBags then
        self:appendCandidates(recipe, lines, at)
    end
end

-- Where it is found first, then what is known of the copies.
local function factsOf(sources, lines)
    local facts = {}
    for _, group in ipairs({ { L.recipeSourcesTitle, sources }, { L.recipeStatusTitle, lines } }) do
        local first = group[2][1]
        if first and not (type(first) == "table" and first.title) then
            facts[#facts + 1] = { title = group[1] }
        end
        for _, fact in ipairs(group[2]) do
            facts[#facts + 1] = fact
        end
    end
    return facts
end

function View:refreshDetail(at)
    local selection = self.selection
    local recipe, problem = self.recipes:metadataFor(selection.item)
    local color = Theme.setItemSlot(self.detailItem, selection.item)
    if not recipe then
        self.side.title:SetText("")
        Theme.setText(self.detailName, "")
        Theme.setText(self.detailMeta, "")
        self.detailFacts:setFacts({ L[problem == "other" and "recipeNotRecipe" or "recipeUnknown"] })
        return
    end
    self.side.title:SetText(nameOf(recipe))
    Theme.setText(self.detailName, nameOf(recipe))
    self.detailName:SetTextColor(unpack(color))
    Theme.setText(self.detailMeta, metaOf(recipe))
    local sources, lines = {}, {}
    for _, source in ipairs(Sources.all(recipe, self.core)) do
        sources[#sources + 1] = Sources.fact(source)
    end
    local owned = addOwned(self, recipe, lines)
    local records = selection.owner and self.recipes:rows(selection.owner)
    local row = records and records[selection.key]
    self.current, self.contactOwner = row, nil
    if row then
        addListing(self, row, at, lines)
    elseif selection.fromChecklist then
        for _, entry in ipairs(self:missing(at)) do
            if entry.recipe.spell == recipe.spell then
                addMissing(self, entry, recipe, owned, lines)
                break
            end
        end
    end
    drawContact(self)
    drawOffer(self, recipe, row, at, lines)
    self.detailFacts:setFacts(factsOf(sources, lines))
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
        lines[#lines + 1] = { title = L.recipeCandidates }
        for index = self.candidateOffset + 1, math.min(self.candidateOffset + 3, #self.candidates) do
            local candidate = self.candidates[index]
            lines[#lines + 1] = {
                Widgets.display(candidate.name or L.none),
                L.recipeCandidateRow:format(candidate.rank or L.none, L["recipeTier" .. candidate.tier]),
                detail = candidate.evidence and L[candidate.evidence] or nil,
            }
        end
    end
    self.candidatePage:SetShown(#self.candidates > 3)
end

-- Stack the visible side buttons from the bottom of the card; when it takes
-- the whole page they go two by two and leave the height to the facts.
local function stackButtons(self)
    local shown = {}
    for _, control in ipairs(self.sideButtons) do
        if control:IsShown() then
            shown[#shown + 1] = control
        end
    end
    local width = (self.side:GetWidth() or 0) - 24
    local columns = width >= 420 and 2 or 1
    local rows = math.ceil(#shown / columns)
    for index, control in ipairs(shown) do
        local row, column = math.floor((index - 1) / columns), (index - 1) % columns
        local y = (rows - 1 - row) * 38
        control:ClearAllPoints()
        if columns == 1 then
            control:SetPoint("BOTTOMLEFT", 0, y)
            control:SetPoint("BOTTOMRIGHT", 0, y)
        else
            control:SetPoint("BOTTOMLEFT", column * (width + 8) / 2, y)
            control:SetWidth((width - 8) / 2)
        end
    end
    local y = rows * 38
    self.candidatePage:ClearAllPoints()
    self.candidatePage:SetPoint("BOTTOMLEFT", 0, y + 4)
end

-- Beside the list the card begins with it; over the whole page it also takes the
-- room of the filters. Returns the width that the list gives up.
function View:placeCard(shown, beside)
    self.side:SetWidth(beside and sideWidth or (self.pane:GetWidth() or 600))
    self.side:SetShown(shown)
    self.side:SetPoint("TOPRIGHT", 0, beside and -self.listTop or 0)
    self.back:SetShown(shown and not beside)
    self.detailItem:SetPoint("TOPLEFT", 0, beside and 0 or -28)
    self.detailName:SetPoint("TOPLEFT", 46, beside and -2 or -30)
    self.detailName:SetPoint("TOPRIGHT", 0, beside and -2 or -30)
    self.detailMeta:SetPoint("TOPLEFT", 46, beside and -20 or -48)
    self.detailMeta:SetPoint("TOPRIGHT", 0, beside and -20 or -48)
    self.detailFacts:ClearAllPoints()
    self.detailFacts:SetPoint("TOPLEFT", 0, beside and -50 or -78)
    for _, control in ipairs(self.sideButtons) do
        control:Hide()
    end
    self.candidatePage:Hide()
    return beside and sideWidth + sizes.gap or 0
end

function View:refreshCard(at, beside)
    self:refreshDetail(at)
    self.detailFacts:arrange((beside and sideWidth or self.pane:GetWidth() or 600) - 2 * sizes.panelPadding)
    stackButtons(self)
end
