local _, addon = ...
-- Ricette: the page itself, its four tabs, its filters and its refresh. The list
-- is drawn in RecipeExchangeListView, the card of a recipe in
-- RecipeExchangeCardView.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Model = addon.RecipeExchangeModel
local colors, sizes = Theme.colors, Theme.sizes
local View = {}
View.__index = View
addon.RecipeExchangeView = View

-- What the three files share.
local ui = {}
View.ui = ui

-- The caption of each state of a listing.
ui.states = {
    open = "recipeOpen",
    cancelled = "recipeCancelled",
    learned = "recipeLearned",
    acquired = "recipeAcquired",
}

function ui.nameOf(recipe)
    return recipe.name and Widgets.display(addon.GameNames.item(recipe.name)) or L.pickerUnknownItem
end

-- How many days a listing can last; 0 has no end.
local durations = { 7, 14, 30, 60, 90, 0 }
ui.durations = durations
local defaultDuration = 2

local tabs = {
    { "missing", "recipeMissing" },
    { "bags", "recipeBags" },
    { "W", "recipeWishes" },
    { "O", "recipeOffers" },
}

function View.new(core, parent, heading)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -sizes.padX, sizes.frame + sizes.padBottom)
    local self = setmetatable({
        core = core,
        recipes = core.recipes,
        pane = pane,
        mode = "missing",
        page = 1,
        rows = {},
        capacity = 6,
        expanded = {},
        -- Lowest skill first until a column caption is clicked.
        sort = { field = "skill", descending = false },
    }, View)
    self.modes = Theme.segmentedBar(pane, 34, function(mode)
        self.mode, self.page, self.selection, self.status = mode, 1, nil, nil
        self.search:SetText("")
        self:refresh()
    end)
    self.modes:SetPoint("TOPLEFT")
    local items = {}
    for index, entry in ipairs(tabs) do
        items[index] = { entry[1], L[entry[2]] }
    end
    self.modes:set(items)
    self.search = Theme.textField(pane, 180, L.recipeSearch, 80)
    self.search:SetPoint("TOPRIGHT")
    self.search:HookScript("OnTextChanged", function(field, typed)
        if Theme.typed(field, typed) then
            self.page, self.status = 1, nil
            self:refresh()
        end
    end)
    self.skills = addon.ChoiceList.dropdown(pane)
    self.skills:SetPoint("RIGHT", self.search, "LEFT", -10, 0)
    self.skills:SetSize(170, 30)
    self.skills:SetupMenu(function(_, menu)
        for _, skill in ipairs(self.professions or {}) do
            menu:CreateRadio(Widgets.display(addon.GameNames.profession(skill.name)), function(id)
                return id == self.profession
            end, function(id)
                self.profession, self.page, self.status = id, 1, nil
                self:refresh()
            end, skill.id)
        end
    end)
    self.skills:SetDefaultText(L.recipeChooseProfession)
    self:buildTable(pane)
    self:buildSide(pane)
    self.statusText = Theme.text(pane, "meta", colors.goldTitle)
    self.statusText:SetPoint("BOTTOMLEFT", 0, 2)
    self.statusText:SetPoint("BOTTOMRIGHT", -140, 2)
    self.statusText:SetWordWrap(false)
    -- Ricette mancanti before any read of the profession window: one click
    -- opens it (the client needs the player's click), the read is saved and
    -- the window closes again.
    self.openSkill = Theme.actionButton(pane, "secondary", "", 120, function()
        self:openProfession()
    end, 22)
    self.openSkill:SetPoint("BOTTOMLEFT")
    self.openSkill:Hide()
    pane:HookScript("OnSizeChanged", function(_, width, height)
        if width > 0 and height > 0 then
            self:layout(width, height)
            self:refresh()
        end
    end)
    self:layout(pane:GetWidth() or 600, pane:GetHeight() or 400)
    return self
end

function View:layout(width, height)
    self.wide = width >= 700
    -- The profession and search controls drop to a second line when the
    -- mode switch leaves them no room.
    local stacked = (self.modes:GetWidth() or 450) + 10 + 170 + 10 + 180 > width
    local top = stacked and 88 or 48
    self.listTop = top
    self.skills:ClearAllPoints()
    self.search:ClearAllPoints()
    self.search:SetPoint("TOPRIGHT", 0, stacked and -42 or 0)
    if stacked then
        self.skills:SetPoint("TOPLEFT", 0, -44)
        self.search:SetPoint("TOPLEFT", self.skills, "TOPRIGHT", 10, 2)
    else
        self.search:SetWidth(180)
        self.skills:SetPoint("RIGHT", self.search, "LEFT", -10, 0)
    end
    self.list:SetPoint("TOPLEFT", 0, -top)
    self.capacity =
        math.max(1, math.min(#self.rows, math.floor((height - top - 22 - sizes.tableHeader - 2) / sizes.row)))
    self:layoutColumns(width)
end

function View:statusOf(status)
    self.status = status
    self:refresh()
end

function View:whisper(owner, item)
    local core = self.core
    local member = core:verified() and owner and core.roster.members[owner]
    local chat = core.platform.api.ChatFrameUtil
    if member and chat then
        item = item and addon.DeliveryReader.itemInfo(core.platform, item)
        addon.GameWindows.whisper(core.platform, member.target, nil, { kind = "offer", item = item })
    end
end

function View:act(entry)
    if not entry or not self.core:verified() then
        return
    end
    if not entry.location and entry.offer then
        self:whisper(entry.offer.owner, entry.recipe and entry.recipe.item)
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

function View:refresh()
    local at = self.core.platform:serverTime()
    local ready = at ~= nil and self.recipes.registered and self.core:verified()
    local detail = ready and self.selection ~= nil
    if detail or not ready then
        self.loading:set(nil)
    end
    self.modes:select(self.mode)
    for _, control in pairs(self.modes.buttons) do
        control:SetEnabled(ready)
    end
    -- On a wide page the detail is a card beside the list; on a narrow one it
    -- replaces the list.
    local side = detail and self.wide
    local listShown = ready and (not detail or side)
    self.list:SetShown(listShown or not ready)
    local taken = self:placeCard(detail, side)
    self.list:SetPoint("BOTTOMRIGHT", -taken, 22)
    self:fitColumns((self.pane:GetWidth() or 600) - taken)
    self.modes:SetShown(not detail or side)
    self.skills:SetShown(listShown and self.mode == "missing")
    self.search:SetShown(listShown)
    if not listShown then
        self:hideRows()
    end
    if not ready then
        if self.core.state ~= "authorized" then
            self.selection, self.status, self.skill, self.profession = nil, nil, nil, nil
        end
        self.body:say(L.unavailable)
    else
        if not self.nextRecovery or at >= self.nextRecovery then
            self.nextRecovery = at + 300
            self.recipes:touch()
        end
        if listShown then
            self:refreshList(at)
            local caption = self.skill and Widgets.display(addon.GameNames.profession(self.skill.name))
                or L.recipeChooseProfession
            if self.skillCaption ~= caption then
                self.skillCaption = caption
                self.skills:SetDefaultText(caption)
            end
        end
        if detail then
            self:refreshCard(at, side)
        end
    end
    Theme.setText(self.statusText, ready and (self.status and L[self.status] or self.listNote) or "")
    self:refreshOpenSkill(listShown and self.mode == "missing")
end

-- The "Apri <professione>" button of a checklist that lacks the learned
-- recipes; the status line moves to its right while it shows.
function View:refreshOpenSkill(shown)
    local skill = shown and self.listStatus == "recipeLearnedUnknown" and self.skill
    local control = self.openSkill
    control:SetShown(skill and true or false)
    self.statusText:ClearAllPoints()
    if skill then
        local caption = L.recipeOpenProfession:format(Widgets.display(addon.GameNames.profession(skill.name)))
        Theme.setText(control.label, caption)
        control:SetWidth(math.ceil(Theme.textWidth(control.label, 7)) + 28)
        self.statusText:SetPoint("LEFT", control, "RIGHT", 10, 0)
    else
        self.statusText:SetPoint("BOTTOMLEFT", 0, 2)
    end
    self.statusText:SetPoint("BOTTOMRIGHT", -140, 2)
end

function View:openProfession()
    local skill = self.skill
    if skill and not self.recipes:openProfession(skill.id) then
        self.status = "recipeOpenFailed"
    end
    self:refresh()
end
