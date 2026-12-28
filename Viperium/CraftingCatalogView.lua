local _, addon = ...
local L, Theme, Parts = addon.L, addon.Theme, addon.PageParts
local Catalog, Table = addon.CraftCatalog, addon.ListTable
local colors = Theme.colors
local display = addon.Widgets.display

-- Artigianato › Cosa si può ordinare: every recipe the artisans of the guild
-- share, with what it is worth to the player, its materials and who makes it.
-- The same list chooses the recipe of a new order.
local List = {}
List.__index = List
addon.CraftingCatalogView = List

local headHeight, chipTop, rowHeight, chipHeight = 32, 44, 50, 28

local function line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    return text
end

function List.new(view, pane)
    local self = setmetatable({
        owner = view,
        pane = pane,
        query = "",
        chips = {},
        retryAt = 0,
        useful = {},
        offersAt = 0,
    }, List)
    self.title = line(pane, "bar", colors.goldTitle)
    self.title:SetPoint("TOPLEFT", 0, -6)
    self.hint = line(pane, "body", colors.muted)
    self.hint:SetPoint("LEFT", self.title, "RIGHT", 12, -1)
    self.scope = Theme.segmentedBar(pane, headHeight, function(scope)
        self.usefulOnly = scope == "useful"
        self:toTop()
        self:refresh()
    end)
    self.scope:SetPoint("TOPRIGHT")
    self.search = Theme.textField(pane, 200, L.craftSearchHint, 150)
    self.search:SetHeight(headHeight)
    self.search:SetPoint("RIGHT", self.scope, "LEFT", -10, 0)
    self.hint:SetPoint("RIGHT", self.search, "LEFT", -10, 0)
    self.search:SetScript("OnEnterPressed", function(field)
        field:ClearFocus()
    end)
    self.search:HookScript("OnTextChanged", function(field)
        local query = addon.trim(field:GetText())
        if query ~= self.query then
            self.query = query
            self:restart()
            self:toTop()
            self:refresh()
        end
    end)
    self.table = Table.new(pane, {
        rowHeight = rowHeight,
        lead = 56,
        trail = 104,
        columns = {
            { key = "item", caption = L.craftColumnItem, share = 34, meta = true },
            { key = "worth", caption = L.craftColumnWorth, width = 62, right = true, color = colors.mint },
            {
                key = "materials",
                caption = L.craftCreateMaterials,
                share = 38,
                from = 700,
                color = colors.secondary,
            },
            { key = "makers", caption = L.craftColumnMakers, share = 26 },
        },
        build = function(row)
            row.item = Theme.itemSlot(row, 36)
            row.item:SetPoint("LEFT", 8, 0)
            row.item:SetScript("OnClick", function()
                view:selectListing(row.entry)
            end)
            row.order = Theme.actionButton(row, "secondary", "", 88, function()
                if view.screen == "choose" then
                    view:selectListing(row.entry)
                else
                    view:openForm(row.entry)
                end
            end, 30)
            row.order:SetPoint("RIGHT", -4, 0)
        end,
        draw = function(row, entry)
            self:drawRecipe(row, entry)
        end,
        onClick = function(entry)
            view:selectListing(entry)
        end,
    })
    self.note = line(pane, "meta", colors.muted)
    self.note:SetPoint("BOTTOMLEFT", 0, 20)
    self.note:SetText(L.craftWorthNote)
    self.loader = addon.LoadingView.new(pane)
    self.loader.pane:SetPoint("TOPLEFT", 0, -chipTop - 40)
    self.loader.pane:SetPoint("TOPRIGHT", 0, -chipTop - 40)
    self.loader.pane:SetHeight(108)
    self.empty = Parts.notice(pane, "crafting", chipTop + 30)
    -- The reading goes on while any page of Artigianato is open.
    self.driver = CreateFrame("Frame", nil, view.pane)
    self.driver:SetScript("OnUpdate", function()
        if self:advance() and pane:IsVisible() then
            self:refresh()
        end
    end)
    return self
end

function List:toTop()
    self.table.scroll:SetVerticalScroll(0)
end

function List:restart()
    self.scan, self.list, self.pending, self.retryAt, self.failed = nil, nil, nil, 0, nil
end

--- `guid` limits the list to the recipes of one artisan.
function List:reset(guid)
    self.guid, self.profession, self.usefulOnly = guid, nil, nil
    self.query = ""
    self.search:SetText("")
    self:restart()
    self:toTop()
end

--- How many recipes the guild can make, once they have been counted.
function List:known()
    return self.total
end

-- Reads the profiles of the artisans a slice at a time; true when the list is
-- new.
function List:readRecipes()
    local core, service = self.owner.core, self.owner.service
    local clock = core.platform:time()
    if not clock or not core:verified() then
        return false
    end
    local guild, roster, revision = core.guild, core.roster, service.catalogueRevision
    if guild ~= self.guild then
        self.guild, self.total = guild, nil
        self:restart()
    end
    if not self.scan then
        local old = not self.list
            or self.revision ~= revision
            or self.roster ~= roster
            or (self.pending or 0) > 0
        if not old or clock < self.retryAt then
            return false
        end
        self.whole = self.guid == nil and self.query == ""
        self.scan = Catalog.start(service, self.query, self.guid, { combine = true, own = true })
        self.revision, self.roster, self.nextStep = revision, roster, clock
    end
    if clock < self.nextStep then
        return false
    end
    self.nextStep = clock + 0.04
    local ok, rows, pending = coroutine.resume(self.scan)
    if ok and coroutine.status(self.scan) ~= "dead" then
        return false
    end
    self.scan, self.retryAt, self.failed = nil, clock + 6, not ok
    if ok then
        self.list, self.pending = rows, pending
        self.total = self.whole and #rows or self.total
    elseif addon.DebugLog then
        addon.DebugLog.capture(rows, true)
    end
    return true
end

-- What each item is worth to the player, from the offers of Equipaggiamento.
function List:readWorth()
    local core = self.owner.core
    local upgrades = core.upgrades
    if not upgrades or not self.pane:IsVisible() then
        return false
    end
    local clock = core.platform:time() or 0
    if not self.offers then
        local current = self.worthOf == core.character and self.worthRevision == upgrades.revision
        if clock < self.offersAt or current and (self.worthPending or 0) == 0 then
            return false
        end
        self.worthOf, self.worthRevision = core.character, upgrades.revision
    end
    local rows, pending
    self.offers, rows, pending = upgrades:offersChunk(self.offers, false)
    if self.offers then
        return false
    end
    self.offersAt, self.worthPending, self.useful = clock + 5, pending, {}
    for _, offer in ipairs(rows) do
        local result = offer.comparison
        if
            result
            and (result.delta or 0) > 0
            and addon.ComparisonPresentation.metric(result) ~= "capacity"
            and result.delta > (self.useful[offer.item] or 0)
        then
            self.useful[offer.item] = result.delta
        end
    end
    return true
end

function List:advance()
    local read = self:readRecipes()
    return self:readWorth() or read
end

-- The recipes in sight, what helps the player first, and those of each
-- profession.
function List:rows()
    local rows, professions, byID, useful = {}, {}, {}, 0
    for _, row in ipairs(self.list or {}) do
        local worth = self.useful[row.item or 0]
        useful = useful + (worth and 1 or 0)
        if not self.usefulOnly or worth then
            local group = byID[row.profession]
            if not group then
                group = { id = row.profession, name = row.professionName, count = 0 }
                byID[row.profession], professions[#professions + 1] = group, group
            end
            group.count = group.count + 1
            rows[#rows + 1] = row
        end
    end
    table.sort(professions, function(a, b)
        return a.name < b.name or a.name == b.name and a.id < b.id
    end)
    if self.profession and not byID[self.profession] then
        self.profession = nil
    end
    local kept = {}
    for index, row in ipairs(rows) do
        if not self.profession or row.profession == self.profession then
            kept[#kept + 1] = { row = row, worth = self.useful[row.item or 0] or 0, index = index }
        end
    end
    table.sort(kept, function(a, b)
        if a.worth ~= b.worth then
            return a.worth > b.worth
        end
        return a.index < b.index
    end)
    for index, entry in ipairs(kept) do
        kept[index] = entry.row
    end
    return kept, professions, useful
end

function List:drawChips(professions, width)
    local entries = { { name = L.craftAnyProfession } }
    for _, group in ipairs(professions) do
        entries[#entries + 1] = group
    end
    local x, y, shown = 0, 0, #professions > 1
    for index, group in ipairs(entries) do
        local chip = self.chips[index]
        if not chip then
            chip = Theme.button(self.pane, "", 60, chipHeight, function(control)
                self.profession = control.profession
                self:toTop()
                self:refresh()
            end, true)
            chip.edge:Hide()
            chip.lip:Hide()
            chip.edges = Theme.outline(chip, colors.frame)
            Theme.buttonFont(chip, "body")
            self.chips[index] = chip
        end
        chip.profession = group.id
        local caption = group.count and L.craftCounted:format(display(group.name), group.count) or group.name
        chip:SetText(caption)
        Theme.setText(chip.label, caption)
        local size = math.ceil(Theme.textWidth(chip.label, 7)) + 22
        if x > 0 and x + size > width then
            x, y = 0, y + chipHeight + 4
        end
        chip:SetWidth(size)
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", x, -chipTop - y)
        x = x + size + 4
        local chosen = group.id == self.profession
        chip.fill:SetColorTexture(unpack(chosen and colors.selected or { 0, 0, 0, 0 }))
        chip.label:SetTextColor(unpack(chosen and colors.selectedText or colors.secondary))
        Theme.showOutline(chip.edges, chosen)
        chip:SetShown(shown)
    end
    for index = #entries + 1, #self.chips do
        self.chips[index]:Hide()
    end
    return shown and y + chipHeight + 8 or 0
end

function List:refresh()
    local view = self.owner
    local choosing = view.screen == "choose"
    self:advance()
    local rows, professions, useful = self:rows()
    if addon.DebugLog and #rows > 0 then
        local capture = view.core.platform.api.ViperiumTestReport
        if capture and capture ~= self.loggedCatalogue then
            self.loggedCatalogue = capture
            addon.DebugLog.event("craft_catalogue_ready")
        end
    end
    local width = self.width or 700
    Theme.setText(self.title, choosing and L.craftChooseRecipe or L.navigationTabs["crafting#catalog"])
    Theme.setText(self.hint, self.guid and display(view:name(self.guid)) or L.craftFromArtisans)
    self.scope:set({ { "useful", L.craftUseful }, { "all", L.craftEverything } })
    self.scope:select(self.usefulOnly and "useful" or "all")
    self.search:SetWidth(math.max(120, math.min(220, math.floor(width * 0.22))))
    self.hint:SetShown(width >= 760)
    local top = chipTop + self:drawChips(professions, width)
    local loading = #rows == 0 and (self.scan or not self.list or (self.pending or 0) > 0)
    self.loader:set(loading and L.craftMissing or nil)
    local empty
    if #rows == 0 and not loading then
        empty = self.failed and L.craftReadFailed
            or self.usefulOnly and L.craftNothingUseful
            or self.query ~= "" and L.craftNoRecipe
            or L.craftNoArtisanRecipe
    end
    self.empty:say(empty)
    self.note:SetShown(useful > 0 and #rows > 0)
    self.table.frame:ClearAllPoints()
    self.table.frame:SetPoint("TOPLEFT", 0, -top)
    self.table.frame:SetPoint("BOTTOMRIGHT", 0, self.note:IsShown() and 42 or 20)
    self.table.frame:SetShown(#rows > 0)
    self.table:set(rows)
end

-- "Polsi · Pelle", or the profession of what is not worn.
local function kindLine(core, row)
    if row.service then
        return L.craftServiceLabel
    end
    local items = core.platform.api.C_Item
    local native = items and items.GetItemInfoInstant
    local ok, _, _, subtype, place = pcall(native or tostring, row.item)
    subtype, place = ok and core.platform:plain(subtype) or nil, ok and core.platform:plain(place) or nil
    local worn = type(place) == "string" and place ~= "" and _G[place]
    if type(worn) ~= "string" then
        return display(row.professionName)
    end
    return type(subtype) == "string" and L.craftKindLine:format(worn, display(subtype)) or worn
end

function List:makerNames(row)
    local own, names = self.owner.core.character, {}
    for _, maker in ipairs(row.makers or {}) do
        if maker.guid == own then
            names[#names + 1] = L.craftYou
        else
            table.insert(names, 1, display(maker.name))
        end
    end
    if #names > 2 then
        return L.craftArtisanCount:format(#names)
    end
    return table.concat(names, L.craftAnd)
end

function List:materialLine(row)
    local list = {}
    for _, ingredient in ipairs(row.output and row.output.materials or {}) do
        local option = ingredient.options[1]
        if option and not option.currency then
            list[#list + 1] =
                L.craftRecipeReagentShort:format(ingredient.quantity, display(self.owner:itemName(option.id)))
        end
    end
    return table.concat(list, ", ")
end

function List:drawRecipe(row, entry)
    local view = self.owner
    local color = Theme.setItemSlot(row.item, entry.item, entry.variant)
    local worth = self.useful[entry.item or 0]
    row:put(
        "item",
        display(addon.GameNames.recipe(entry.name)),
        entry.service and Theme.qualityColor(4) or color,
        kindLine(view.core, entry)
    )
    row:put("worth", worth and addon.EquipmentBoard.points(worth) or "")
    row:put("materials", self:materialLine(entry))
    row:put("makers", self:makerNames(entry))
    local choosing = view.screen == "choose"
    local caption = choosing and L.craftChoose or L.helpOrder
    row.order:SetText(caption)
    Theme.setText(row.order.label, caption)
    row.order:SetShown(choosing or view.service:hasSupplier(entry))
end

function List:resize(width)
    self.width = width
    if self.pane:IsShown() and self.owner.core:verified() then
        self:refresh()
    end
end
