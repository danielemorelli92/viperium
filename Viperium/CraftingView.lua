local _, addon = ...
local L, Order, Theme = addon.L, addon.Order, addon.Theme
local colors = Theme.colors
local button, display = addon.Widgets.button, addon.Widgets.display
local Picker = addon.NamePicker
local View = {}
View.__index = View
addon.CraftingView = View
local recipeProfessions = {
    [129] = true,
    [164] = true,
    [165] = true,
    [171] = true,
    [185] = true,
    [186] = true,
    [197] = true,
    [202] = true,
    [333] = true,
}

local function text(parent, x, y, template)
    local label = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    label:SetPoint("TOPLEFT", x, y)
    label:SetJustifyH("LEFT")
    return label
end

local function edit(parent, label, width, x, y, limit)
    text(parent, x, y, "GameFontNormalSmall"):SetText(label)
    local field = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    field:SetPoint("TOPLEFT", x + 4, y - 14)
    if width then
        field:SetSize(width, 22)
    else
        field:SetHeight(22)
        field:SetPoint("TOPRIGHT", -4, y - 14)
    end
    field:SetAutoFocus(false)
    field:SetMaxLetters(limit)
    return field
end

local function control(parent, label, width, x, y, callback)
    local widget = button(parent, label, width, callback)
    widget:SetPoint("TOPLEFT", x, y)
    return widget
end

local function group(parent)
    local section = CreateFrame("Frame", nil, parent)
    section:SetAllPoints()
    return section
end

local function card(parent)
    local section = CreateFrame("Frame", nil, parent)
    Theme.rectangle(section, colors.surface):SetAllPoints()
    Theme.outline(section, colors.divider)
    return section
end

View.ui = { text = text, edit = edit, control = control, group = group, card = card }

function View.new(core, parent, heading, openUpgrade)
    if not addon.pageAvailable("crafting") then
        return
    end
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -8)
    pane:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -22, 16)
    local self = setmetatable({
        core = core,
        service = core.crafting,
        openUpgrade = openUpgrade,
        pane = pane,
        screen = "board",
        page = 1,
        filter = 1,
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

function View:itemName(id)
    local value = addon.DeliveryReader.itemInfo(self.core.platform, id)
    return value or L.pickerUnknownItem
end

function View:orderTitle(order)
    if order.service then
        local name = self.service:recipeName(order)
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
        self.selectedRecipe, self.recipeListPage = row, self.page
        self:show("recipe")
    else
        self:selectOrder(row)
    end
end

function View:forMember(guid)
    if not addon.pageAvailable("crafting") then
        return
    end
    self.board:reset(guid, false)
    self:show("catalog")
end

function View:setStatus(key)
    self.status:SetText(L[key] or "")
end

function View:layout(width, height)
    local split = width >= 640
    local details, options = self.draftDetails, self.draftOptions
    local left = split and math.floor(width * 0.53) or width
    local right = split and (width - left - 12) or width
    details:ClearAllPoints()
    details:SetPoint("TOPLEFT", 0, -39)
    details:SetSize(left, 127)
    options:ClearAllPoints()
    options:SetPoint("TOPLEFT", split and (left + 12) or 0, split and -39 or -176)
    options:SetSize(right, 127)
    local step = math.floor((right - 110) / 2)
    self.durationButton:SetWidth(step)
    self.methodButton:SetWidth(right - 100 - step)
    self.methodLabel:ClearAllPoints()
    self.methodLabel:SetPoint("TOPLEFT", 94 + step, -12)
    self.methodButton:ClearAllPoints()
    self.methodButton:SetPoint("TOPLEFT", 94 + step, -26)
    self.board:resize(height)
end

function View:build()
    local pane = self.pane
    local function tab(caption, width, x, callback)
        local widget = Theme.tab(pane, caption, width, callback)
        widget:SetPoint("TOPLEFT", x, 0)
        return widget
    end
    self.tabs = {
        board = tab(L.craftBoard, 97, 0, function()
            self:show("board")
        end),
        catalog = tab(L.craftCatalog, 134, 103, function()
            self:forMember()
        end),
        registration = tab(L.craftRegistration, 134, 243, function()
            self:show("registration")
        end),
    }
    local divider = Theme.rectangle(pane, colors.divider)
    divider:SetPoint("TOPLEFT", 0, -30)
    divider:SetPoint("TOPRIGHT", 0, -30)
    divider:SetHeight(1)
    self.status = Theme.label(pane, "GameFontHighlightSmall", colors.gold)
    self.status:SetPoint("BOTTOMLEFT", 100, 8)
    self.status:SetPoint("BOTTOMRIGHT", -154, 8)
    self.status:SetWordWrap(true)
    local list, create, detail, registration, recipe, history =
        group(pane), group(pane), group(pane), group(pane), group(pane), group(pane)
    self.groups = {
        board = list,
        create = create,
        detail = detail,
        registration = registration,
        recipe = recipe,
        history = history,
    }
    self.board = addon.CraftingBoardView.new(self, list)
    self:buildDraft(create)
    self.groups.materials = group(pane)
    self:buildMaterials(self.groups.materials)
    self:buildDetail(detail, history)
    self:buildRecipe(recipe)
    self:buildRegistration(registration)
    self.waiting = text(pane, 0, -48)
    self.waiting:SetText(L.craftWaitingRoster)
end

function View:buildRegistration(registration)
    local intro = Theme.label(registration, "GameFontHighlight", colors.muted)
    addon.Widgets.span(intro, registration, 4, -40, 4)
    intro:SetWordWrap(true)
    intro:SetText(L.craftRegistrationIntro)
    local scroll = CreateFrame("ScrollFrame", nil, registration, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", -4, -10)
    scroll:SetPoint("BOTTOMRIGHT", -25, 28)
    local professions = CreateFrame("Frame", nil, scroll)
    professions:SetSize(1, 1)
    scroll:SetScrollChild(professions)
    scroll:HookScript("OnSizeChanged", function(_, width)
        if width > 0 then
            professions:SetWidth(width)
        end
    end)
    self.registrationList = professions
    self.regRows = {}
    for index = 1, 7 do
        local offset = -(index - 1) * 39
        local row = card(professions)
        row:SetPoint("TOPLEFT", 0, offset)
        row:SetPoint("TOPRIGHT", 0, offset)
        row:SetHeight(35)
        local label = Theme.label(row, "GameFontHighlight", colors.text)
        label:SetPoint("LEFT", 12, 0)
        label:SetPoint("RIGHT", -158, 0)
        label:SetWordWrap(false)
        local hint = Theme.label(row, "GameFontHighlightSmall", colors.gold)
        hint:SetPoint("BOTTOMLEFT", 12, 4)
        hint:SetPoint("BOTTOMRIGHT", -158, 4)
        hint:SetWordWrap(false)
        hint:SetText(L.craftRegistrationScan)
        local toggle = button(row, "", 132, function()
            local skill = self.regRows[index].skill
            if skill then
                self:setStatus(
                    self.service:setRegistration(
                        skill,
                        not self.service:registered(self.core.character, skill)
                    )
                )
            end
            self:refresh()
        end)
        toggle:SetPoint("RIGHT", -8, 0)
        self.regRows[index] = { pane = row, label = label, hint = hint, toggle = toggle }
    end
    self.registrationEmpty = text(professions, 4, -2)
    self.registrationEmpty:SetPoint("TOPRIGHT", -4, -2)
    self.registrationEmpty:SetWordWrap(true)
    self.registrationEmpty:SetText(L.craftNoProfession)
end

function View:refresh()
    if not addon.pageAvailable("crafting") then
        return
    end
    local ready = self.core:verified()
    self.waiting:SetShown(not ready)
    for name, section in pairs(self.groups) do
        if name ~= "board" then
            section:SetShown(ready and name == self.screen)
        end
    end
    local screen = self.screen
    local board = screen == "board" or screen == "catalog" or screen == "choose"
    self.groups.board:SetShown(ready and board)
    local selected = screen == "registration" and "registration"
        or (screen == "catalog" or screen == "recipe") and "catalog"
        or "board"
    for key, tab in pairs(self.tabs) do
        Theme.selectTab(tab, key == selected)
        tab:SetEnabled(ready)
    end
    if not ready then
        return
    end
    self.service:touch()
    if board then
        self.board:refresh()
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
    elseif self.screen == "history" then
        self:refreshHistory()
    end
end

function View:refreshRegistration()
    local profile = self.core.profiles:localProfile(self.core.character)
    local skills = profile and profile.professions and profile.professions.values or {}
    self.registrationList:SetHeight(math.max(39, math.min(#skills, #self.regRows) * 39))
    self.registrationEmpty:SetShown(#skills == 0)
    for index, row in ipairs(self.regRows) do
        local skill = skills[index]
        row.skill = skill and skill.id
        row.pane:SetShown(skill ~= nil)
        if skill then
            local active = self.service:registered(self.core.character, skill.id)
            local needsScan = active and recipeProfessions[skill.id] and not (profile.recipes or {})[skill.id]
            row.hint:SetShown(needsScan == true)
            row.label:SetPoint("LEFT", 12, needsScan and 6 or 0)
            row.label:SetPoint("RIGHT", -158, needsScan and 6 or 0)
            row.label:SetText(
                L.craftRegistrationLine:format(
                    display(skill.name),
                    active and L.craftActive or L.craftInactive
                )
            )
            row.toggle:SetText(active and L.craftRegisterOff or L.craftRegisterOn)
        end
    end
end
