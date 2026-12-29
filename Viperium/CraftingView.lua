local _, addon = ...
-- Artigianato: the page with its screens (the orders, the catalogue, the form of
-- an order, the page of one, the profile of the artisan), which one is shown and
-- what they share. Each screen is in a file of its own.
local L, Order, Theme = addon.L, addon.Order, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes
local display = addon.Widgets.display
local Picker = addon.NamePicker
local View = {}
View.__index = View
addon.CraftingView = View
-- Side cards and two-column layouts need this much page width.
View.sideWidth = 700

local function text(parent, style, color)
    return Theme.text(parent, style or "body", color)
end

-- One line of text, cut where the room ends.
local function line(parent, style, color)
    local label = Theme.text(parent, style, color)
    label:SetWordWrap(false)
    return label
end

-- A small uppercase caption above a field or a section.
local function caption(parent, value)
    local label = Theme.text(parent, "label", colors.muted)
    label:SetText(value)
    return label
end

local function group(parent)
    local section = CreateFrame("Frame", nil, parent)
    section:SetAllPoints()
    return section
end

View.ui = { text = text, line = line, caption = caption }

function View.new(core, parent, heading, openUpgrade)
    if not addon.pageAvailable("crafting") then
        return
    end
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -sizes.padX, sizes.frame + sizes.padBottom)
    local self = setmetatable({
        core = core,
        service = core.crafting,
        openUpgrade = openUpgrade,
        pane = pane,
        heading = heading,
        screen = "board",
        page = 1,
        filter = "forMe",
        duration = Order.defaultDuration,
        method = 0,
    }, View)
    self.picker = Picker.new(pane)
    self:build()
    local initialWidth, initialHeight = pane:GetWidth(), pane:GetHeight()
    self:layout(
        initialWidth and initialWidth > 0 and initialWidth or 465,
        initialHeight and initialHeight > 0 and initialHeight or 355
    )
    pane:HookScript("OnSizeChanged", function(_, width, height)
        if width > 0 and height > 0 then
            self:layout(width, height)
        end
    end)
    return self
end

function View:show(screen, page)
    if not addon.pageAvailable("crafting") then
        return
    end
    self.picker:close()
    self.screen, self.page, self.confirmPublic = screen, page or 1, nil
    self:refresh()
end

--- The tabs of the shell: the orders, what can be ordered and the profile.
--- Nil is the first one, the orders with their forms and details.
function View:shellTab()
    local screen = self.screen
    local listed = screen == "catalog" or screen == "recipe" or screen == "registration"
    return listed and (screen == "recipe" and "catalog" or screen) or nil
end

function View:openShellTab(screen)
    if screen == "catalog" then
        self.catalog:reset()
    end
    self:show(screen or "board")
end

--- The way back from what opens inside a tab.
function View:shellPath()
    local screen = self.screen
    local function step(name, target)
        return {
            text = name,
            open = target and function()
                self.materialEditItem = nil
                self:show(target)
            end,
        }
    end
    local orders = step(L.navigationTabs.crafting, "board")
    local browse = {
        text = L.navigationTabs["crafting#catalog"],
        open = function()
            self:openShellTab("catalog")
        end,
    }
    if screen == "detail" then
        local order = self:selectedOrder()
        return order and { orders, step(L.craftOrderOf:format(display(self:name(order.owner)))) }
    elseif screen == "create" then
        return { orders, step(L.craftNew) }
    elseif screen == "materials" then
        return { orders, step(L.craftNew, "create"), step(L.craftCreateMaterials) }
    elseif screen == "choose" then
        local form = self.recipeReturn == "create" and step(L.craftNew, "create") or step(L.craftNew)
        return { orders, form }
    elseif screen == "recipe" and self.selectedRecipe then
        browse.open = function()
            self:show("catalog")
        end
        return { browse, step(display(addon.GameNames.recipe(self.selectedRecipe.name))) }
    elseif screen == "catalog" and self.catalog.guid then
        return { browse, step(display(self:name(self.catalog.guid))) }
    end
end

-- Back to the orders; the shell refreshes the page right after.
function View:leaveTab()
    self.screen, self.page, self.confirmPublic = "board", 1, nil
    self.status:SetText("")
end

function View:itemName(id)
    local value = addon.DeliveryReader.itemInfo(self.core.platform, id)
    return addon.GameNames.item(value) or L.pickerUnknownItem
end

function View:orderTitle(order)
    if order.service then
        local name = addon.GameNames.recipe(self.service:recipeName(order))
        return L.craftServiceName:format(name or L.craftServiceUnknown:format(order.recipe))
    end
    return self:itemName(order.item)
end

function View.actionName(_, order, action)
    return order and order.service and L.craftServiceActionNames[action] or L.craftActionNames[action]
end

function View:name(guid)
    local member = guid and self.core.roster.members[guid]
    return member and member.target or L.none
end

function View:selectListing(row)
    if not row then
        return
    end
    if self.screen == "choose" then
        if self.recipeReturn == "create" then
            self:applyRecipe(row, true)
            self:show("create")
        else
            self:openForm(row)
        end
    elseif self.screen == "catalog" then
        self.selectedRecipe = row
        self:show("recipe")
    else
        self.board:toggle(row)
    end
end

function View:forMember(guid)
    if not addon.pageAvailable("crafting") then
        return
    end
    self.catalog:reset(guid)
    self:show("catalog")
end

function View:setStatus(key)
    self.status:SetText(L[key] or "")
end

function View:layout(width, height)
    self.width, self.height = width, height
    self.wide = width >= View.sideWidth
    self:layoutDraft(width)
    self:layoutDetail(width)
    self.board:resize(width)
    self.catalog:resize(width)
end

function View:build()
    local pane = self.pane
    self.status = Theme.text(pane, "meta", colors.goldTitle)
    self.status:SetPoint("BOTTOMLEFT", 0, 2)
    self.status:SetPoint("BOTTOMRIGHT", -200, 2)
    self.status:SetWordWrap(false)
    self.groups = { board = group(pane), catalog = group(pane) }
    self.board = addon.CraftingBoardView.new(self, self.groups.board)
    self.catalog = addon.CraftingCatalogView.new(self, self.groups.catalog)
    self.waiting = text(pane, "body", colors.muted)
    self.waiting:SetPoint("TOPLEFT", 0, -4)
    self.waiting:SetText(L.craftWaitingRoster)
end

-- Every screen but the two lists is built, and laid out, when it is first needed.
local builders = {
    create = { "buildDraft", "layoutDraft" },
    materials = { "buildMaterials" },
    detail = { "buildDetail", "layoutDetail" },
    recipe = { "buildRecipe" },
    registration = { "buildRegistration" },
}

function View:need(screen)
    local steps = builders[screen]
    if not steps or self.groups[screen] then
        return
    end
    local pane = group(self.pane)
    self.groups[screen] = pane
    self[steps[1]](self, pane)
    if steps[2] and self.width then
        self[steps[2]](self, self.width)
    end
end

function View:refresh()
    if not addon.pageAvailable("crafting") then
        return
    end
    local ready = self.core:verified()
    self.waiting:SetShown(not ready)
    if ready then
        self:need(self.screen)
    end
    local screen = self.screen
    local shown = screen == "choose" and "catalog" or screen
    for name, section in pairs(self.groups) do
        section:SetShown(ready and name == shown)
    end
    if self.onTab then
        self.onTab()
    end
    if not ready then
        return
    end
    self.service:touch()
    if screen == "board" then
        self.board:refresh()
    elseif shown == "catalog" then
        self.catalog:refresh()
    elseif self.screen == "create" then
        self:refreshCreate()
    elseif self.screen == "materials" then
        self:refreshMaterials()
    elseif self.screen == "detail" then
        self:refreshDetail()
    elseif self.screen == "registration" then
        self:refreshRegistration()
    elseif self.screen == "recipe" then
        self:refreshRecipe()
    end
end
