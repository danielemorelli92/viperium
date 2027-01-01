local _, addon = ...
local L, Theme, display = addon.L, addon.Theme, addon.Widgets.display
local Mouse, Board, Catalogue = addon.CraftingView, addon.CraftingBoardView, addon.CraftingCatalogView
local Order, Parts, Names = addon.Order, addon.PadParts, addon.GameNames
local colors = Theme.colors

-- Artigianato with the joystick: the orders and what can be ordered are two lists
-- with their sheet, turned by LT and RT. What is read, and what can be done with
-- an order, are of the two lists of the mouse. The page of an order, that of a recipe
-- and the profile of the artisan are in PadOrder.lua.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadCrafting = View

local function picture(profession)
    return {
        file = profession and addon.Art.professionPicture(profession) or addon.Art.picture("BannerCrafting"),
    }
end

-- The orders -----------------------------------------------------------------------

local Orders = setmetatable({}, { __index = Board })
Orders.__index = Orders

function Orders.new(view, pane)
    local self = setmetatable({ owner = view, pane = pane, buttons = {} }, Orders)
    self.list = addon.PadList.new(view.core, pane, function(filter)
        view.filter = filter
        view:refresh()
    end)
    self.create = Parts.hidden(pane, function()
        view:openShellTab("catalog")
    end)
    -- What the scene of the mouse has for more than its next step.
    for index = 1, 5 do
        self.buttons[index] = Parts.hidden(pane, function()
            local rest = self:rest()
            if rest[index] then
                rest[index][2]()
            end
        end)
    end
    self.confirm = addon.PageParts.confirm(view.pane)
    return self
end

-- What the chosen order allows beyond its next step, which is of X, and beyond its
-- page, which is of A.
function Orders:rest()
    local entry, rest = self.list.shown, {}
    if entry and entry.order then
        local actions, step = self:actions(entry.order)
        for index = step and 2 or 1, #actions - 1 do
            rest[#rest + 1] = actions[index]
        end
    end
    return rest
end

function Orders:more()
    local more = { { L.craftNew, self.create } }
    for index, action in ipairs(self:rest()) do
        more[#more + 1] = { action[1], self.buttons[index], own = true }
    end
    return more
end

function Orders.resize() end

--- An order chosen elsewhere opens on its page; B leads back to the list.
function Orders:preview(order)
    self.owner:selectOrder(order)
end

local function materialRows(view, order)
    local rows = {}
    for index, material in ipairs(order.materials) do
        local have = order.assignee and Order.held(material) or material.promised
        rows[index] = {
            tonumber(material.item),
            display(view:itemName(material.item)),
            L.padCrafting[order.assignee and "arrived" or "promised"]:format(have, material.needed),
            have >= material.needed and colors.mint or colors.text,
        }
    end
    return rows
end

function Orders:sheetOf(order, register)
    local view = self.owner
    local own = view.core.character
    local facts = {}
    local function add(name, value)
        if value and value ~= "" then
            facts[#facts + 1] = { name, value }
        end
    end
    if register or order.owner ~= own then
        add(L.craftFactRequester, display(view:name(order.owner)))
    end
    if register or order.assignee or order.owner == own then
        add(
            L.craftFactArtisan,
            order.assignee and display(view:name(order.assignee))
                or order.target and display(view:name(order.target))
                or register and L.craftNobody
                or L.craftAnybody
        )
    end
    add(L.craftCreateMaterials, self:givenBy(order))
    add(L.craftCreateMethod, order.service and L.craftServiceMethod or L.craftMethods[order.method])
    add(L.craftColumnKind, order.target and L.craftPersonal or L.craftPublic)
    if Order.open(order, self.now) then
        add(L.craftCreateDuration, view:remaining(Order.workUntil(order) - self.now))
    end
    if register then
        add(L.craftColumnDate, addon.CalendarWords.dayMonth(order.created, self.now))
    end
    local step = not register and view:nextStep(order)
    local state = self:stateOf(order)
    return {
        title = self:titleOf(order),
        color = self.colorOf(order),
        text = state,
        subject = picture(order.profession),
        note = step and step.text or order.notes ~= "" and L.craftQuoted:format(display(order.notes)) or nil,
        facts = facts,
        parts = order.materials[1] and { { L.craftCreateMaterials, materialRows(view, order) } } or nil,
    }
end

function Orders.colorOf(order)
    return Theme.qualityColor(order.service and 4 or Theme.itemQuality(tonumber(order.item)))
end

function Orders:entryOf(order, register)
    local view = self.owner
    local actions, step = self:actions(order)
    local item = not order.service and tonumber(order.item) or nil
    local state = self:stateOf(order)
    local who = register and display(view:name(order.owner)) or Board.party(view, order)
    return {
        key = order.owner .. ":" .. order.id,
        order = order,
        name = self:titleOf(order),
        color = self.colorOf(order),
        text = who .. " · " .. state,
        value = register and addon.CalendarWords.dayMonth(order.created, self.now)
            or Order.open(order, self.now) and view:remaining(Order.workUntil(order) - self.now)
            or nil,
        item = item,
        icon = not item and "crafting" or nil,
        open = function()
            view:selectOrder(order)
        end,
        primary = step and not register and actions[1] or nil,
        sheet = function()
            return self:sheetOf(order, register)
        end,
    }
end

-- What stays at the foot of the list, also when no order is in it.
function Orders:always(filter, empty, open)
    local view = self.owner
    local entries = {
        {
            key = "new",
            extra = true,
            name = L.craftNew,
            text = L.padCrafting.ask,
            icon = "crafting",
            verb = L.padCrafting.choose,
            open = function()
                view:openShellTab("catalog")
            end,
            sheet = function()
                return {
                    title = L.craftNew,
                    text = self:totalsLine(open),
                    subject = picture(),
                    note = empty and (L.craftEmptyFilters[filter] or L.craftEmpty) .. " " .. L.craftEmptyHint
                        or L.craftEmptyHint,
                }
            end,
        },
    }
    if #self:registrations() == 0 then
        entries[2] = {
            key = "register",
            extra = true,
            name = L.craftRegister,
            text = L.craftKnowOne,
            icon = "members",
            open = function()
                view:openShellTab("registration")
            end,
            sheet = function()
                return {
                    title = L.craftRegister,
                    text = L.craftKnowOne,
                    subject = picture(),
                    note = L.craftStripTitle .. ". " .. L.craftStripHint,
                }
            end,
        }
    end
    return entries
end

function Orders:refresh()
    local view = self.owner
    local lists, open, audits = self:orders()
    self.now = view.core.platform:serverTime()
    local names = {}
    if self:listed(lists, audits) then
        names[1] = { "forMe", L.craftForMe, #lists.forMe }
    end
    names[#names + 1] = { "mine", L.craftMineShort, #lists.mine }
    names[#names + 1] = { "all", L.craftAllShort, #lists.all }
    if audits then
        names[#names + 1] = { "audit", L.craftAuditShort, #lists.audit }
    end
    local filter, entries = view.filter, {}
    for index, order in ipairs(lists[filter]) do
        entries[index] = {
            key = order.owner .. ":" .. order.id,
            make = function()
                return self:entryOf(order, filter == "audit")
            end,
        }
    end
    for _, entry in ipairs(filter ~= "audit" and self:always(filter, not entries[1], open) or {}) do
        entries[#entries + 1] = entry
    end
    self.list:set(names, filter, entries, not entries[1] and L.craftEmpty or nil)
end

-- What can be ordered ----------------------------------------------------------------

local Recipes = setmetatable({}, { __index = Catalogue })
Recipes.__index = Recipes

function Recipes.new(view, pane)
    local self = setmetatable({
        owner = view,
        pane = pane,
        query = "",
        retryAt = 0,
        useful = {},
        offersAt = 0,
    }, Recipes)
    self.board = addon.PadList.new(view.core, pane, function(key)
        self:turn(key)
        self:refresh()
    end)
    -- Never seen: its words come from the letters (Letters.lua).
    self.search = Theme.textField(pane, 200, L.craftSearchHint, 150)
    self.search:Hide()
    self.search.letterTitle = L.craftSearchHint
    local function changed(field)
        local query = addon.trim(field:GetText())
        if query ~= self.query then
            self.query = query
            self:find()
            self:turn("all")
            self:refresh()
        end
    end
    self.search.wrote = changed
    self.search:HookScript("OnTextChanged", changed)
    self.write = Parts.hidden(pane, function()
        addon.GamepadPage.write(self.search)
    end)
    self.clear = Parts.hidden(pane, function()
        self.search:SetText("")
    end)
    self.driver = CreateFrame("Frame", nil, view.pane)
    self.driver:SetScript("OnUpdate", function()
        if self:advance() and pane:IsVisible() then
            self:refresh()
        end
    end)
    return self
end

-- «Utili a te», every recipe, or those of a profession.
function Recipes:turn(key)
    self.usefulOnly = key == "useful" or nil
    self.profession = type(key) == "number" and key or nil
end

function Recipes:toTop()
    self.board.table.scroll:SetVerticalScroll(0)
end

function Recipes.resize() end

function Recipes:more()
    local more = { { L.craftSearchHint, self.write } }
    if self.query ~= "" then
        more[2] = { L.padCrafting.clear, self.clear }
    end
    return more
end

function Recipes:sheetOf(row, color)
    local view, facts, rows = self.owner, {}, {}
    local worth = self.useful[row.item or 0]
    if worth then
        facts[1] = { L.craftColumnWorth, addon.ComparisonPresentation.brief(worth) }
    end
    facts[#facts + 1] = { L.craftColumnMakers, self:makerNames(row) }
    facts[#facts + 1] = { L.padCrafting.profession, display(Names.profession(row.professionName)) }
    for _, ingredient in ipairs(row.output and row.output.materials or {}) do
        local option = ingredient.options[1]
        if option and not option.currency then
            rows[#rows + 1] = {
                option.id,
                L.craftOrderQuantity:format(display(view:itemName(option.id)), ingredient.quantity),
            }
        end
    end
    return {
        title = display(Names.recipe(row.name)),
        color = color,
        text = Catalogue.kindLine(view.core, row),
        subject = picture(row.profession),
        facts = facts,
        parts = rows[1] and { { L.craftCreateMaterials, rows } } or nil,
    }
end

function Recipes:entryOf(row)
    local view = self.owner
    local worth = self.useful[row.item or 0]
    local color = Theme.qualityColor(row.service and 4 or Theme.itemQuality(row.item))
    local function order()
        view:order(row)
    end
    -- While an order waits for another recipe, the one chosen goes straight to it.
    local changing = view.changing
    return {
        name = display(Names.recipe(row.name)),
        color = color,
        text = Catalogue.kindLine(view.core, row) .. " · " .. self:makerNames(row),
        value = worth and addon.ComparisonPresentation.brief(worth) or nil,
        item = row.item,
        icon = not row.item and "crafting" or nil,
        verb = changing and L.padCrafting.choose or nil,
        open = changing and order or function()
            view:selectListing(row)
        end,
        primary = not changing and view.service:hasSupplier(row) and { L.helpOrder, order } or nil,
        sheet = function()
            return self:sheetOf(row, color)
        end,
    }
end

-- The entries of the rows in sight. The list is drawn twice a second and can be
-- of a thousand recipes: they stay until the rows, or what they are for, change.
function Recipes:entries(rows)
    local changing = self.owner.changing or false
    if self.made and self.made.rows == rows and self.made.changing == changing then
        for _, entry in ipairs(self.made) do
            entry.make = entry.again -- the names that the client was still loading
        end
        return self.made
    end
    local made = { rows = rows, changing = changing }
    for index, row in ipairs(rows) do
        local function make()
            return self:entryOf(row)
        end
        made[index] = {
            key = row.profession .. "/" .. row.recipe .. "/" .. (row.item or "service"),
            make = make,
            again = make,
        }
    end
    self.made = made
    return made
end

function Recipes:refresh()
    self:advance()
    local rows, _, useful = self:rows()
    if self.named ~= self.list or not self.groups then
        self.named, self.groups = self.list, (Catalogue.professionsOf(self.list or {}))
    end
    local all = self.query ~= "" and L.craftQuoted:format(display(self.query)) or L.craftEverything
    local names = { { "all", all, self.list and #self.list }, { "useful", L.craftUseful, useful } }
    for _, group in ipairs(#self.groups > 1 and self.groups or {}) do
        names[#names + 1] = { group.id, display(group.name), group.count }
    end
    local message
    if #rows == 0 then
        local loading = self.scan or not self.list or (self.pending or 0) > 0
        message = loading and L.craftMissing
            or self.failed and L.craftReadFailed
            or self.query ~= "" and L.craftNoRecipe
            or self.usefulOnly and L.craftNothingUseful
            or L.craftNoArtisanRecipe
    end
    self.board:set(
        names,
        self.usefulOnly and "useful" or self.profession or "all",
        self:entries(rows),
        message
    )
end

-- The page ---------------------------------------------------------------------------

function View:buildLists()
    self.board = Orders.new(self, self.groups.board)
    self.catalog = Recipes.new(self, self.groups.catalog)
end

function View:selectOrder(order)
    self:setStatus(nil)
    Mouse.selectOrder(self, order)
    self.board.list:point(order.owner .. ":" .. order.id)
end

--- What «Altro» offers over the two lists.
function View:more()
    if self.screen == "create" then
        return self:orderMore()
    end
    local more = self.screenMore[self.screen]
    if more then
        return more(self)
    end
    local list = self.groups[self.screen] and self[self.screen]
    return list and list.more and list:more() or {}
end

function View:refresh()
    Mouse.refresh(self)
    local stage, form = addon.GamepadStage, self.screen == "create"
    if stage.suit(self, self.screen ~= "materials") then
        addon.PadForm.over(self.pane):SetScale(stage.zoom / self.pane:GetScale())
        Mouse.refresh(self)
    end
    -- The form says it beside its golden button, the page of an order among its words.
    self.status:SetAlpha((form or self.screen == "detail") and 0 or 1)
end

function View.new(core, frame, heading, openUpgrade)
    local self = Mouse.new(core, frame, heading, openUpgrade, View)
    if self then
        self.parent = frame
        self.pane:SetPoint("BOTTOMRIGHT", -addon.GamepadStage.margin, 0)
        addon.PadForm.over(self.pane, self.picker.pane)
        self.status:SetPoint("BOTTOMLEFT", 0, 4)
        self.status:SetPoint("BOTTOMRIGHT", self.pane, "BOTTOM", -120, 4)
        self.status:SetJustifyH("LEFT")
        self.board.confirm:SetScale(addon.GamepadStage.zoom)
    end
    return self
end
