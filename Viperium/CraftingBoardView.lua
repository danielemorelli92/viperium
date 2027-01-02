local _, addon = ...
-- Artigianato › Ordini: what the artisan has to make, what the player asked
-- for, every order in sight and, for the officers, the register. A click opens
-- an order in place, with its materials and what can be done.
local L, Theme, Parts = addon.L, addon.Theme, addon.PageParts
local Order, Table = addon.Order, addon.ListTable
local colors = Theme.colors
local display = addon.Widgets.display
local line = Theme.textLine

local Board = {}
Board.__index = Board
addon.CraftingBoardView = Board

local bandHeight, rowHeight = 104, 48
local stripHeight, buttonHeight, buttonWidth = 58, 30, 178
local steps = { open = 1, assigned = 2, materials = 2, working = 3, shipped = 4, partial = 4, completed = 5 }
Board.steps = steps

-- Chip of an order state: style and short caption.
function Board.stateChip(view, order, now)
    local service, state = view.service, Order.state(order, now)
    if service:incompatible(order, now) then
        return "grey", L.craftIncompatibleShort
    end
    local pending = service:pendingFor(order)
    if pending and pending.action == "claim" then
        return "sky", L.craftPendingShort
    elseif state == "open" and service:publicClaim(order, now) then
        return "sky", L.craftPendingShort
    elseif order.service and (state == "shipped" or state == "partial") then
        return "sky", L.craftStateChips.confirm
    end
    local style = ({
        open = "gold",
        assigned = "sky",
        materials = "red",
        working = "sky",
        shipped = "sky",
        partial = "sky",
        completed = "green",
    })[state] or "grey"
    return style, L.craftStateChips[state] or L.craftStates[state]
end

local stateColors = {
    gold = colors.goldTitle,
    green = colors.mint,
    sky = colors.mint,
    red = colors.dangerText,
    grey = colors.muted,
}

--- How the materials of an order stand: what was promised while it waits for
--- an artisan, what the artisan holds once somebody took it.
function Board.materialState(order)
    local needed, promised, held = 0, 0, Order.materialBalance(order)
    for _, material in ipairs(order.materials) do
        needed = needed + material.needed
        promised = promised + material.promised
    end
    if needed == 0 then
        return L.craftMaterialsNone, false
    elseif held >= needed then
        return L.craftMaterialsAll, true
    elseif order.assignee and promised > 0 then
        return L.craftMaterialsArrived:format(held, promised), held >= promised
    elseif promised >= needed then
        return L.craftMaterialsGiven, true
    elseif promised > 0 then
        return L.craftMaterialsPart, false
    end
    return L.craftMaterialsMaker, false
end

local function key(order)
    return order.owner .. ":" .. order.id
end

function Board.new(view, pane)
    local self = setmetatable({ owner = view, pane = pane, buttons = {}, materials = {}, facts = {} }, Board)
    self:buildBand()
    self.filters = Theme.segmentedBar(pane, 32, function(filter)
        view.filter, self.opened = filter, nil
        self:toTop()
        view:refresh()
    end)
    self.filters:SetPoint("TOPLEFT", 0, -bandHeight - 12)
    self.profile = Theme.actionButton(pane, "secondary", "", 170, function()
        view:openShellTab("registration")
    end, 32)
    self.profile:SetPoint("TOPRIGHT", 0, -bandHeight - 12)
    self.who = line(pane, "body", colors.muted)
    self.who:SetPoint("RIGHT", self.profile, "LEFT", -14, 0)
    self.who:SetPoint("LEFT", self.filters, "RIGHT", 14, 0)
    self.who:SetJustifyH("RIGHT")
    self:buildDetail()
    self.table = Table.new(pane, {
        rowHeight = rowHeight,
        lead = 60,
        columns = {
            { key = "item", caption = L.craftColumnItem, share = 34 },
            { key = "who", caption = L.craftColumnBoth, share = 20 },
            { key = "materials", caption = L.craftCreateMaterials, share = 24, from = 640 },
            { key = "state", caption = L.craftColumnState, share = 22 },
            { key = "due", caption = L.craftCreateDuration, width = 88, color = colors.secondary },
        },
        build = function(row)
            row.item = Theme.itemSlot(row, 34)
            row.item:SetPoint("LEFT", 12, 0)
        end,
        draw = function(row, order)
            self:drawOrder(row, order)
        end,
        onClick = function(order)
            view:selectListing(order)
        end,
        detail = self.detail,
        openDetail = function(order, width)
            return self:drawDetail(order, width)
        end,
    })
    self.register = Table.new(pane, {
        rowHeight = rowHeight,
        lead = 60,
        columns = {
            { key = "item", caption = L.craftColumnItem, share = 32 },
            { key = "artisan", caption = L.craftFactArtisan, share = 19 },
            { key = "owner", caption = L.craftFactRequester, share = 19 },
            { key = "state", caption = L.craftColumnOutcome, share = 20 },
            { key = "at", caption = L.craftColumnDate, width = 96, color = colors.secondary, from = 600 },
        },
        build = function(row)
            row.item = Theme.itemSlot(row, 34)
            row.item:SetPoint("LEFT", 12, 0)
        end,
        draw = function(row, order)
            self:drawRecord(row, order)
        end,
        onClick = function(order)
            view:selectOrder(order)
        end,
    })
    self.empty = Parts.notice(pane, "crafting", bandHeight + 52)
    self:buildStrip()
    return self
end

function Board:buildBand()
    local view = self.owner
    local band = Parts.band(self.pane, view.core, bandHeight, 0.4)
    band:SetPoint("TOPLEFT")
    band:SetPoint("TOPRIGHT")
    band:show(addon.Art.picture("BannerCrafting"))
    local top = band.top
    local title = line(top, "banner", colors.goldBright)
    title:SetPoint("TOPLEFT", 18, -20)
    title:SetText(L.craftBoardTitle)
    self.create = Theme.actionButton(top, "primary", L.craftNew, 130, function()
        view:openShellTab("catalog")
    end, 32)
    self.create:SetPoint("BOTTOMRIGHT", -16, 14)
    self.totals = line(top, "body", colors.railText)
    self.totals:SetPoint("BOTTOMLEFT", 18, 20)
    self.totals:SetPoint("RIGHT", self.create, "LEFT", -12, 0)
end

-- Under the list of who made no registration: orders to make are for artisans.
function Board:buildStrip()
    local strip = CreateFrame("Frame", nil, self.pane)
    strip:SetPoint("BOTTOMLEFT", 0, 20)
    strip:SetPoint("BOTTOMRIGHT", 0, 20)
    strip:SetHeight(stripHeight)
    Theme.roundGround(strip, colors.surface)
    local title = line(strip, "body", colors.text)
    title:SetPoint("TOPLEFT", 16, -11)
    title:SetText(L.craftStripTitle)
    local hint = line(strip, "meta", colors.muted)
    hint:SetPoint("TOPLEFT", 16, -33)
    hint:SetPoint("RIGHT", -12, 0)
    hint:SetText(L.craftStripHint)
    self.strip = strip
end

function Board:buildDetail()
    local view = self.owner
    local detail = CreateFrame("Frame", nil, self.pane)
    Theme.roundGround(detail, colors.surface)
    self.detail = detail
    self.materialsTitle = line(detail, "panel", colors.goldTitle)
    self.materialsTitle:SetText(L.craftCreateMaterials)
    self.materialsNote = Theme.text(detail, "meta", colors.muted)
    self.materialsNote:SetWordWrap(true)
    self.factsTitle = line(detail, "panel", colors.goldTitle)
    self.factsTitle:SetText(L.craftDetailsTitle)
    self.notes = Theme.text(detail, "body", colors.text)
    self.notes:SetWordWrap(true)
    for index = 1, 5 do
        self.buttons[index] = Theme.actionButton(
            detail,
            index == 1 and "primary" or "secondary",
            "",
            buttonWidth,
            function(control)
                control.run()
            end,
            buttonHeight
        )
    end
    self.confirm = Parts.confirm(view.pane)
end

-- Orders of the current filter. "Da fare" gathers what the player can take
-- (compatible public orders), personal orders addressed to them and their
-- open work as artisan.
function Board:orders()
    local view = self.owner
    local service, core = view.service, view.core
    local audits = view:canViewAudit()
    local now, own = core.platform:serverTime(), core.character
    local profile = core.profiles:localProfile(own)
    local lists = { forMe = {}, mine = {}, all = {}, audit = {} }
    self.matching = {}
    local open = 0
    for _, row in ipairs(service:list()) do
        if audits and Order.recorded(row, own) then
            lists.audit[#lists.audit + 1] = row
        end
        if Order.boardVisible(row, own, now) and not Order.faded(row, now) then
            local matching = profile
                and row.owner ~= own
                and Order.state(row, now) == "open"
                and not service:publicClaim(row, now)
                and service:eligible(own, row, profile)
            self.matching[row] = matching or nil
            open = open + (Order.open(row, now) and 1 or 0)
            lists.all[#lists.all + 1] = row
            if row.owner == own then
                lists.mine[#lists.mine + 1] = row
            elseif matching or row.target == own or (row.assignee == own and Order.open(row, now)) then
                lists.forMe[#lists.forMe + 1] = row
            end
        end
    end
    return lists, open, audits
end

function Board:toTop()
    self.table.scroll:SetVerticalScroll(0)
    self.register.scroll:SetVerticalScroll(0)
end

--- What the player can look at, and how many orders each has; `lists` and how many
--- are open come from orders().
function Board:listed(lists, audits)
    local view = self.owner
    -- Only who takes orders has something to make.
    local makes = #self:registrations() > 0 or #lists.forMe > 0
    if view.filter == "audit" and not audits or view.filter == "forMe" and not makes then
        view.filter = makes and "forMe" or "mine"
    end
    return makes
end

local function counted(caption, count)
    return count > 0 and L.craftCounted:format(caption, count) or caption
end

-- The professions the player takes orders for, by name.
function Board:registrations()
    local core, service = self.owner.core, self.owner.service
    local profile = core.profiles:localProfile(core.character)
    local names = {}
    for _, skill in ipairs(profile and profile.professions and profile.professions.values or {}) do
        if service:registered(core.character, skill.id) then
            names[#names + 1] = display(addon.GameNames.profession(skill.name))
        end
    end
    return names
end

--- How many artisans, recipes and open orders the guild has.
function Board:totalsLine(open)
    local view = self.owner
    local artisans = 0
    for guid in pairs(view.core.roster.members) do
        artisans = artisans + (view.service:isArtisan(guid) and 1 or 0)
    end
    local parts = { L.craftArtisans[artisans == 1 and 1 or 2]:format(artisans) }
    local recipes = view.catalog:known()
    if recipes and recipes > 0 then
        parts[#parts + 1] = L.craftRecipes[recipes == 1 and 1 or 2]:format(recipes)
    end
    parts[#parts + 1] = L.craftOpenOrders[open == 1 and 1 or 2]:format(open)
    return table.concat(parts, " · ")
end

function Board:refresh()
    local view = self.owner
    local lists, open, audits = self:orders()
    local names = self:registrations()
    local artisan = #names > 0
    local items = {}
    local makes = self:listed(lists, audits)
    if makes then
        items[1] = { "forMe", counted(L.craftForMe, #lists.forMe) }
    end
    items[#items + 1] = { "mine", counted(L.craftMineShort, #lists.mine) }
    items[#items + 1] = { "all", L.craftAllShort }
    if audits then
        items[#items + 1] = { "audit", L.craftAuditShort }
    end
    local filter = view.filter
    self.filters:set(items)
    self.filters:select(filter)
    Theme.setText(self.totals, self:totalsLine(open))

    local caption = artisan and L.craftProfile or L.craftRegister
    self.profile:SetText(caption)
    Theme.setText(self.profile.label, caption)
    self.profile:SetWidth(math.ceil(Theme.textWidth(self.profile.label, 8)) + 28)
    Theme.setText(self.who, artisan and L.craftYouMake:format(table.concat(names, ", ")) or L.craftKnowOne)
    local spare = (self.width or 700) - self.filters:GetWidth() - self.profile:GetWidth() - 28
    self.who:SetShown(spare >= Theme.textWidth(self.who, 8))

    local rows = lists[filter]
    local register = filter == "audit"
    self.strip:SetShown(not makes and not register)
    for _, list in ipairs({ self.table, self.register }) do
        local shown = list == (register and self.register or self.table) and #rows > 0
        list.frame:SetShown(shown)
        list.frame:ClearAllPoints()
        list.frame:SetPoint("TOPLEFT", 0, -bandHeight - 52)
        list.frame:SetPoint("BOTTOMRIGHT", 0, self.strip:IsShown() and stripHeight + 30 or 20)
    end
    self.empty:SetPoint("BOTTOMRIGHT", -16, self.strip:IsShown() and stripHeight + 30 or 20)
    self.empty:say(
        #rows == 0 and (L.craftEmptyFilters[filter] or L.craftEmpty) or nil,
        filter ~= "audit" and L.craftEmptyHint or nil
    )
    self.now = view.core.platform:serverTime()
    if register then
        self.register:set(rows)
        return
    end
    Theme.setText(
        self.table.captions.who,
        filter == "forMe" and L.craftFactRequester
            or filter == "mine" and L.craftFactArtisan
            or L.craftColumnBoth
    )
    self.table:set(rows, function(order)
        return self.opened == key(order)
    end)
end

function Board:drawTitle(row, order)
    local color = Theme.setItemSlot(row.item, order.item ~= 0 and order.item or nil, order.variant)
    row:put("item", self:titleOf(order), order.service and Theme.qualityColor(4) or color)
end

--- The other side of an order: the artisan of what the player asked, else who
--- asked for it.
function Board.party(view, order)
    if order.owner ~= view.core.character then
        return display(view:name(order.owner)), colors.text
    elseif order.assignee then
        return display(view:name(order.assignee)), colors.text
    elseif order.target then
        return display(view:name(order.target)), colors.muted
    end
    return L.craftAnybody, colors.muted
end

--- How an order stands for the player, and its color.
function Board:stateOf(order)
    local view = self.owner
    local style, caption = Board.stateChip(view, order, self.now)
    if order.assignee == view.core.character and (style == "sky" or style == "red") then
        caption = L.craftYours:format(caption)
    elseif self.matching[order] and view.filter ~= "forMe" then
        caption, style = L.craftCanMake, "green"
    end
    return caption, stateColors[style]
end

--- The name of what is ordered, with how many.
function Board:titleOf(order)
    local title = display(self.owner:orderTitle(order))
    if not order.service and order.quantity > 1 then
        title = L.craftOrderQuantity:format(title, order.quantity)
    end
    return title
end

--- Who gives the materials, in words.
function Board:givenBy(order)
    local promised = 0
    for _, material in ipairs(order.materials) do
        promised = promised + material.promised
    end
    return #order.materials == 0 and L.craftMaterialsUnlisted
        or promised == 0 and L.craftMaterialsByMaker
        or order.owner == self.owner.core.character and L.craftMaterialsByYou
        or L.craftMaterialsByOwner:format(display(self.owner:name(order.owner)))
end

function Board:drawOrder(row, order)
    local view, now = self.owner, self.now
    self:drawTitle(row, order)
    row:put("who", Board.party(view, order))
    local materials, ready = Board.materialState(order)
    row:put("materials", materials, ready and colors.mint or colors.secondary)
    row:put("state", self:stateOf(order))
    row:put("due", Order.open(order, now) and view:remaining(Order.workUntil(order) - now) or "")
end

function Board:drawRecord(row, order)
    local view = self.owner
    self:drawTitle(row, order)
    local artisan = order.assignee or order.target
    row:put("artisan", artisan and display(view:name(artisan)) or L.craftNobody)
    row:put("owner", display(view:name(order.owner)))
    local style, caption = Board.stateChip(view, order, self.now)
    row:put("state", caption, stateColors[style])
    row:put("at", addon.CalendarWords.dayMonth(order.created, self.now))
end

--- What the player can do from the open row, the first the next step.
function Board:actions(order)
    local view = self.owner
    local own, now = view.core.character, self.now
    local list = {}
    local step = view:nextStep(order)
    if step then
        list[1] = {
            step.caption,
            function()
                view:runStep(order, step, true)
            end,
        }
    end
    local other = order.owner == own and order.assignee or order.owner
    if other and other ~= own and view.core.platform.api.ChatFrameUtil then
        list[#list + 1] = {
            L.craftWriteTo:format(display(view:name(other))),
            function()
                view:contactParty(order)
            end,
        }
    end
    if order.owner == own and Order.open(order, now) then
        list[#list + 1] = {
            L.craftActionNames.extend,
            function()
                view:run("extend", Order.defaultDuration, order)
            end,
        }
    end
    for _, action in ipairs((view:otherActions(order, step and step.action))) do
        if action == "cancel" or action == "release" then
            list[#list + 1] = {
                view:actionName(order, action),
                function()
                    self:askBefore(order, action)
                end,
            }
        end
    end
    list[#list + 1] = {
        L.craftWholeOrder,
        function()
            view:selectOrder(order)
        end,
    }
    return list, step ~= nil
end

function Board:askBefore(order, action)
    local view = self.owner
    local caption = view:actionName(order, action)
    self.confirm:ask({
        title = display(view:orderTitle(order)),
        text = L.craftAsk[action] or L.craftAsk.cancel,
        actions = {
            {
                caption,
                "red",
                function()
                    view:run(action, nil, order)
                end,
            },
        },
    })
end

function Board:materialRow(index)
    local row = self.materials[index]
    if not row then
        row = CreateFrame("Frame", nil, self.detail)
        row:SetHeight(21)
        row.count = line(row, "body", colors.text)
        row.count:SetPoint("RIGHT")
        row.name = line(row, "body", colors.text)
        row.name:SetPoint("LEFT")
        row.name:SetPoint("RIGHT", row.count, "LEFT", -8, 0)
        self.materials[index] = row
    end
    return row
end

function Board:fact(index)
    local row = self.facts[index]
    if not row then
        row = CreateFrame("Frame", nil, self.detail)
        row:SetHeight(21)
        row.key = line(row, "body", colors.muted)
        row.key:SetPoint("LEFT")
        row.value = line(row, "body", colors.text)
        row.value:SetPoint("RIGHT")
        row.value:SetPoint("LEFT", row.key, "RIGHT", 8, 0)
        row.value:SetJustifyH("RIGHT")
        self.facts[index] = row
    end
    return row
end

-- The three columns of an open row start here; each function returns where its own
-- one ends.
local detailTop = 4

-- The materials: what arrived once taken, what is promised before.
local function drawMaterials(self, order, left, width)
    local view = self.owner
    local y = detailTop
    self.materialsTitle:ClearAllPoints()
    self.materialsTitle:SetPoint("TOPLEFT", left, -y)
    y = y + 26
    for index, material in ipairs(order.materials) do
        local row = self:materialRow(index)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", left, -y)
        row:SetWidth(width)
        local have = order.assignee and Order.held(material) or material.promised
        Theme.setText(row.name, display(view:itemName(material.item)))
        Theme.setText(row.count, L.goalsOf:format(have, material.needed))
        row.count:SetTextColor(unpack(have >= material.needed and colors.mint or colors.text))
        row:Show()
        y = y + 21
    end
    for index = #order.materials + 1, #self.materials do
        self.materials[index]:Hide()
    end
    self.materialsNote:SetWidth(width)
    self.materialsNote:ClearAllPoints()
    self.materialsNote:SetPoint("TOPLEFT", left, -y - 3)
    Theme.setText(self.materialsNote, self:givenBy(order))
    return y + 3 + (self.materialsNote:GetStringHeight() or 14)
end

local function drawFacts(self, order, left, width)
    local view, y = self.owner, detailTop
    self.factsTitle:ClearAllPoints()
    self.factsTitle:SetPoint("TOPLEFT", left, -y)
    y = y + 26
    local facts = {
        { L.craftCreateMethod, order.service and L.craftServiceMethod or L.craftMethods[order.method] },
        { L.craftColumnKind, order.target and L.craftPersonal or L.craftPublic },
    }
    if view.filter == "all" and order.assignee and order.owner ~= view.core.character then
        facts[#facts + 1] = { L.craftFactArtisan, display(view:name(order.assignee)) }
    end
    for index, fact in ipairs(facts) do
        local row = self:fact(index)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", left, -y)
        row:SetWidth(width)
        Theme.setText(row.key, fact[1])
        Theme.setText(row.value, fact[2])
        row:Show()
        y = y + 21
    end
    for index = #facts + 1, #self.facts do
        self.facts[index]:Hide()
    end
    self.notes:SetShown(order.notes ~= "")
    if order.notes ~= "" then
        self.notes:SetWidth(width)
        self.notes:ClearAllPoints()
        self.notes:SetPoint("TOPLEFT", left, -y - 4)
        Theme.setText(self.notes, L.craftQuoted:format(display(order.notes)))
        y = y + 4 + (self.notes:GetStringHeight() or 16)
    end
    return y
end

-- The first button is the green one: only the next step takes it.
local function drawActions(self, order, left)
    local actions, primary = self:actions(order)
    local y, used = detailTop, primary and 1 or 2
    for _, action in ipairs(actions) do
        local control = self.buttons[used]
        if control then
            control:SetText(action[1])
            Theme.setText(control.label, action[1])
            control.run = action[2]
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", left, -y)
            control:Show()
            y, used = y + buttonHeight + 6, used + 1
        end
    end
    if not primary then
        self.buttons[1]:Hide()
    end
    for index = used, #self.buttons do
        self.buttons[index]:Hide()
    end
    return y
end

--- Fills what an open row shows and returns its height.
function Board:drawDetail(order, width)
    local left, gap = 60, 28
    local actionsAt = width - buttonWidth - 14
    local column = math.floor((actionsAt - left - 2 * gap) / 2)
    local materials = drawMaterials(self, order, left, column)
    local facts = drawFacts(self, order, left + column + gap, column)
    local actions = drawActions(self, order, actionsAt)
    return math.ceil(math.max(materials, facts, actions)) + 14
end

function Board:resize(width)
    self.width = width
    if self.pane:IsShown() and self.owner.core:verified() then
        self:refresh()
    end
end

--- Opens an order in its row, or closes the open one.
function Board:toggle(order)
    local id = key(order)
    self.opened = self.opened ~= id and id or nil
    self:refresh()
    self.table:reveal()
end

--- Shows an order chosen elsewhere, in the list that holds it.
function Board:preview(order)
    local view = self.owner
    local lists = self:orders()
    self.opened = key(order)
    if view.filter ~= "mine" then
        view.filter = "forMe"
    end
    local held = false
    for _, row in ipairs(lists[view.filter]) do
        held = held or key(row) == self.opened
    end
    if not held then
        view.filter = "all"
    end
    self:refresh()
    self.table:reveal()
end
