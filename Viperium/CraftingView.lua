local _, addon = ...
local L, Order, Theme = addon.L, addon.Order, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes
local display = addon.Widgets.display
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
local gathering = { [182] = true, [186] = true, [393] = true }
local secondary = { [129] = true, [185] = true, [356] = true }
-- Side cards and two-column layouts need this much page width.
View.sideWidth = 700

local function text(parent, style, color)
    return Theme.text(parent, style or "body", color)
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

-- A breadcrumb row: "‹ Ordini" link, a slash and the current place.
local function breadcrumb(parent, onBack)
    local row = CreateFrame("Frame", nil, parent)
    row:SetPoint("TOPLEFT")
    row:SetPoint("TOPRIGHT")
    row:SetHeight(30)
    row.back = Theme.link(row, L.craftCrumbOrders, onBack)
    row.back:SetPoint("LEFT")
    row.slash = text(row, "body", Theme.hex("#5B665F"))
    row.slash:SetPoint("LEFT", row.back, "RIGHT", 6, 0)
    row.slash:SetText("/")
    row.place = text(row, "body", colors.text)
    row.place:SetPoint("LEFT", row.slash, "RIGHT", 8, 0)
    row.place:SetWordWrap(false)
    return row
end

-- The fixed order icon: every order wears the same seal, the item follows.
local function orderSeal(parent, size)
    local seal = Theme.slot(parent, size)
    seal:EnableMouse(false)
    seal.icon = Theme.icon(seal, "crafting", size - 8, colors.gold)
    seal.icon:SetPoint("CENTER")
    return seal
end

View.ui = { text = text, caption = caption, group = group, breadcrumb = breadcrumb, seal = orderSeal }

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

-- Back to the orders; the shell refreshes the page right after.
function View:leaveProfile()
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
        self.selectedRecipe, self.recipeListPage = row, self.page
        self:show("recipe")
    else
        self:previewOrder(row)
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
    self.width, self.height = width, height
    self.wide = width >= View.sideWidth
    self:layoutDraft(width)
    self:layoutRegistration(width)
    self:layoutDetail(width)
    self.board:resize(width, height)
end

function View:build()
    local pane = self.pane
    -- The artisan profile sits at the right end of the shell's tab strip.
    self.profileButton = Theme.button(pane, L.craftMyProfile, 200, 34, function()
        if self.screen ~= "registration" then
            self:show("registration")
        end
    end, true)
    Theme.styleButton(self.profileButton, "secondary")
    self.profileButton.fill:SetColorTexture(unpack(Theme.hex("#241F12")))
    self.profileButton.label:SetTextColor(unpack(Theme.chipStyles.gold[3]))
    self.profileButton.icon = Theme.icon(self.profileButton, "members", 16, colors.gold)
    self.profileButton.icon:SetPoint("LEFT", 12, 0)
    self.profileButton.label:SetPoint("TOPLEFT", 32, 0)
    self.profileButton:SetWidth(math.ceil(Theme.textWidth(self.profileButton.label, 7)) + 52)
    self.profileButton:SetPoint("BOTTOMRIGHT", self.heading, "TOPRIGHT", 0, 5)
    self.status = Theme.text(pane, "meta", colors.goldTitle)
    self.status:SetPoint("BOTTOMLEFT", 0, 2)
    self.status:SetPoint("BOTTOMRIGHT", -200, 2)
    self.status:SetWordWrap(false)
    self.groups = { board = group(pane) }
    self.board = addon.CraftingBoardView.new(self, self.groups.board)
    self.waiting = text(pane, "body", colors.muted)
    self.waiting:SetPoint("TOPLEFT", 0, -4)
    self.waiting:SetText(L.craftWaitingRoster)
end

-- Every screen but the board is built, and laid out, when it is first needed.
local builders = {
    create = { "buildDraft", "layoutDraft" },
    materials = { "buildMaterials" },
    detail = { "buildDetail", "layoutDetail" },
    recipe = { "buildRecipe" },
    registration = { "buildRegistration", "layoutRegistration" },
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

-- A switch: dark track with a knob, green when on.
local function switch(parent, onClick)
    local control = CreateFrame("Button", nil, parent)
    control:SetSize(40, 22)
    control.fill = Theme.rectangle(control, colors.content)
    control.fill:SetAllPoints()
    control.edges = Theme.outline(control, Theme.hex("#6B5A36"))
    control.knob = Theme.rectangle(control, Theme.hex("#6B7A70"), "ARTWORK")
    control.knob:SetSize(16, 16)
    control:SetScript("OnClick", onClick)
    return control
end

-- Client icons of the professions; others keep the order seal.
local professionIcons = {
    [129] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
    [164] = "Interface\\Icons\\Trade_BlackSmithing",
    [165] = "Interface\\Icons\\Trade_LeatherWorking",
    [171] = "Interface\\Icons\\Trade_Alchemy",
    [182] = "Interface\\Icons\\Spell_Nature_NatureTouchGrow",
    [185] = "Interface\\Icons\\INV_Misc_Food_15",
    [186] = "Interface\\Icons\\Trade_Mining",
    [197] = "Interface\\Icons\\Trade_Tailoring",
    [202] = "Interface\\Icons\\Trade_Engineering",
    [333] = "Interface\\Icons\\Trade_Engraving",
    [356] = "Interface\\Icons\\Trade_Fishing",
    [393] = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
}

local function setSwitch(control, on)
    control.on = on
    control.fill:SetColorTexture(unpack(on and Theme.chipStyles.green[1] or colors.content))
    Theme.setOutline(control.edges, on and colors.success or Theme.hex("#6B5A36"))
    control.knob:SetColorTexture(unpack(on and colors.successText or Theme.hex("#6B7A70")))
    control.knob:ClearAllPoints()
    control.knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
end

function View:buildRegistration(registration)
    local strip = Theme.plate(registration)
    strip:SetPoint("TOPLEFT")
    strip:SetPoint("TOPRIGHT")
    strip:SetHeight(48)
    self.registrationCount = text(strip, "panel", colors.goldBright)
    self.registrationCount:SetPoint("LEFT", 12, 0)
    self.registrationWho = text(strip, "meta", colors.muted)
    self.registrationWho:SetPoint("RIGHT", -12, 0)
    self.registrationWho:SetJustifyH("RIGHT")
    local scroll = CreateFrame("ScrollFrame", nil, registration, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -62)
    scroll:SetPoint("BOTTOMRIGHT", -25, 20)
    local professions = CreateFrame("Frame", nil, scroll)
    professions:SetSize(1, 1)
    scroll:SetScrollChild(professions)
    scroll:HookScript("OnSizeChanged", function(_, width)
        if width > 0 then
            professions:SetWidth(width)
            self:layoutRegistration()
        end
    end)
    self.registrationScroll, self.registrationList = scroll, professions
    self.regRows = {}
    for index = 1, 7 do
        local card = Theme.plate(professions)
        card:SetHeight(96)
        card.icon = orderSeal(card, 34)
        card.icon:SetPoint("TOPLEFT", 12, -12)
        card.icon.art = card.icon:CreateTexture(nil, "ARTWORK")
        card.icon.art:SetPoint("TOPLEFT", 2, -2)
        card.icon.art:SetPoint("BOTTOMRIGHT", -2, 2)
        card.icon.art:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        card.name = text(card, "body", colors.text)
        card.name:SetPoint("TOPLEFT", 56, -13)
        card.name:SetPoint("TOPRIGHT", -62, -13)
        card.name:SetWordWrap(false)
        card.kind = text(card, "meta", colors.muted)
        card.kind:SetPoint("TOPLEFT", 56, -31)
        card.kind:SetPoint("TOPRIGHT", -62, -31)
        card.kind:SetWordWrap(false)
        card.toggle = switch(card, function()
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
        card.toggle:SetPoint("TOPRIGHT", -12, -16)
        card.bar = Theme.progress(card, 7)
        card.bar:SetPoint("TOPLEFT", 12, -56)
        card.bar:SetPoint("TOPRIGHT", -84, -56)
        card.rank = text(card, "meta", colors.secondary)
        card.rank:SetPoint("LEFT", card.bar, "RIGHT", 8, 0)
        card.rank:SetWidth(64)
        card.meta = text(card, "meta", colors.secondary)
        card.meta:SetPoint("TOPLEFT", 12, -72)
        card.meta:SetPoint("TOPRIGHT", -12, -72)
        card.meta:SetWordWrap(false)
        -- Recipes not read yet: a gold hint box to open the profession.
        card.hint = CreateFrame("Frame", nil, card)
        card.hint:SetPoint("TOPLEFT", 12, -94)
        card.hint:SetPoint("TOPRIGHT", -12, -94)
        card.hint:SetHeight(28)
        Theme.rectangle(card.hint, Theme.hex("#3A3018", 0.35)):SetAllPoints()
        Theme.outline(card.hint, Theme.hex("#9C7F48"))
        card.hint.label = text(card.hint, "meta", Theme.chipStyles.gold[3])
        card.hint.label:SetPoint("LEFT", 10, 0)
        card.hint.label:SetPoint("RIGHT", -10, 0)
        card.hint.label:SetWordWrap(false)
        self.regRows[index] = card
    end
    self.registrationEmpty = text(professions, "body", colors.muted)
    self.registrationEmpty:SetPoint("TOPLEFT", 4, -2)
    self.registrationEmpty:SetPoint("TOPRIGHT", -4, -2)
    self.registrationEmpty:SetWordWrap(true)
    self.registrationEmpty:SetText(L.craftNoProfession)

    local guild = Theme.panel(registration, L.craftGuildView)
    guild:SetPoint("TOPRIGHT", 0, -62)
    guild:SetPoint("BOTTOMRIGHT", 0, 20)
    guild:SetWidth(270)
    self.registrationCard = guild
    local body = guild.body
    self.registrationAvatar = Theme.avatar(body, 38)
    self.registrationAvatar:SetPoint("TOPLEFT")
    self.registrationName = text(body, "body", colors.text)
    self.registrationName:SetPoint("TOPLEFT", 48, -2)
    self.registrationName:SetPoint("TOPRIGHT", 0, -2)
    self.registrationSkills = text(body, "meta", colors.muted)
    self.registrationSkills:SetPoint("TOPLEFT", 48, -21)
    self.registrationSkills:SetPoint("TOPRIGHT", 0, -21)
    self.registrationSkills:SetWordWrap(false)
    self.registrationTotals = text(body, "meta", colors.muted)
    self.registrationTotals:SetPoint("TOPLEFT", 0, -52)
    self.registrationTotals:SetPoint("TOPRIGHT", 0, -52)
    self.registrationTotals:SetWordWrap(true)
end

function View:layoutRegistration(width)
    width = width or self.width
    if not width or not self.regRows then
        return
    end
    local side = width >= View.sideWidth
    self.registrationCard:SetShown(side and self.screen == "registration")
    self.registrationScroll:SetPoint("BOTTOMRIGHT", side and -(270 + sizes.gap + 25) or -25, 20)
    local listWidth = self.registrationList:GetWidth() or 0
    if listWidth <= 1 then
        listWidth = width - (side and 270 + sizes.gap or 0) - 25
    end
    local columns = listWidth >= 520 and 2 or 1
    local cardWidth = math.floor((listWidth - (columns - 1) * 10) / columns)
    -- Cards on one line share the height of the tallest (a hint adds 32).
    local y, lineHeight = 0, 0
    for index, card in ipairs(self.regRows) do
        local column = (index - 1) % columns
        if column == 0 then
            y, lineHeight = y - lineHeight, 0
            for other = index, math.min(#self.regRows, index + columns - 1) do
                local row = self.regRows[other]
                lineHeight = math.max(lineHeight, row:IsShown() and row.hint:IsShown() and 138 or 106)
            end
        end
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", column * (cardWidth + 10), y)
        card:SetHeight(lineHeight - 10)
        card:SetWidth(cardWidth)
        card.barWidth = cardWidth - 96
    end
    self.registrationColumns, self.registrationHeight = columns, -y + lineHeight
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
    for name, section in pairs(self.groups) do
        if name ~= "board" then
            section:SetShown(ready and name == self.screen)
        end
    end
    local screen = self.screen
    local board = screen == "board" or screen == "catalog" or screen == "choose"
    self.groups.board:SetShown(ready and board)
    self.profileButton:SetShown(ready)
    local profile = screen == "registration"
    self.profileButton.fill:SetColorTexture(unpack(profile and colors.gold or Theme.hex("#241F12")))
    self.profileButton.label:SetTextColor(
        unpack(profile and Theme.hex("#1A140A") or Theme.chipStyles.gold[3])
    )
    self.profileButton.icon:SetVertexColor(unpack(profile and Theme.hex("#1A140A") or colors.gold))
    if self.pageTab and self.pane:IsShown() then
        Theme.selectTab(self.pageTab, not profile)
        self.pageTab:SetEnabled(profile)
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
    end
end

local function recipeCount(profile, id)
    local recipes = profile and profile.recipes and profile.recipes[id]
    local count = 0
    for _ in pairs(type(recipes) == "table" and type(recipes.values) == "table" and recipes.values or {}) do
        count = count + 1
    end
    return count
end

function View:refreshRegistration()
    local core = self.core
    local profile = core.profiles:localProfile(core.character)
    local skills = profile and profile.professions and profile.professions.values or {}
    self.registrationEmpty:SetShown(#skills == 0)
    local registered, recipes, summary = 0, 0, {}
    for index, card in ipairs(self.regRows) do
        local skill = skills[index]
        card.skill = skill and skill.id
        card:SetShown(skill ~= nil)
        if skill then
            local active = self.service:registered(core.character, skill.id)
            local known = recipeCount(profile, skill.id)
            local needsScan = recipeProfessions[skill.id] and not (profile.recipes or {})[skill.id]
            registered = registered + (active and 1 or 0)
            if active then
                recipes = recipes + known
                summary[#summary + 1] = L.craftSkillShort:format(display(skill.name), skill.rank or 0)
            end
            Theme.setOutline(card.edges, active and colors.success or colors.panelEdge)
            Theme.setText(card.name, display(skill.name))
            local kind = gathering[skill.id] and L.craftKindGathering
                or secondary[skill.id] and L.craftKindSecondary
                or L.craftKindProduction
            Theme.setText(
                card.kind,
                L.craftKindLine:format(
                    kind,
                    active and ("|cff7fcb9e" .. L.craftRegistered .. "|r") or L.craftNotRegistered
                )
            )
            setSwitch(card.toggle, active)
            local maximum = addon.isInteger(skill.maximum, 1, 65535) and skill.maximum or nil
            local rank = addon.isInteger(skill.rank, 0, maximum or 65535) and skill.rank or nil
            card.bar:SetShown(maximum ~= nil and rank ~= nil)
            card.rank:SetShown(maximum ~= nil and rank ~= nil)
            if maximum and rank then
                Theme.setProgress(card.bar, rank / maximum, card.barWidth)
                Theme.setText(card.rank, L.profileSkillProgress:format(rank, maximum))
            end
            local meta = needsScan and L.craftRecipesUnread
                or recipeProfessions[skill.id] and known > 0 and L.craftRecipeTotal:format(known)
                or not active and L.craftNotRegistered
                or ""
            Theme.setText(card.meta, meta)
            card.meta:SetTextColor(unpack(colors.secondary))
            card.hint:SetShown(needsScan == true)
            Theme.setText(card.hint.label, L.craftOpenInGame:format(display(skill.name)))
            local art = professionIcons[skill.id]
            card.icon.art:SetShown(art ~= nil)
            card.icon.icon:SetShown(art == nil)
            if art then
                card.icon.art:SetTexture(art)
            end
        end
    end
    self:layoutRegistration()
    self.registrationList:SetHeight(math.max(106, self.registrationHeight or 106))
    Theme.setText(self.registrationCount, L.craftRegisteredCount:format(registered, #skills))
    local member = core.roster.members[core.character]
    local name = member and member.target or L.none
    Theme.setText(
        self.registrationWho,
        member and member.level and L.craftProfileWho:format(display(name), member.level) or display(name)
    )
    Theme.setAvatar(self.registrationAvatar, name, Theme.classColor(member and member.classID))
    Theme.setText(self.registrationName, display(name))
    self.registrationName:SetTextColor(unpack(Theme.classColor(member and member.classID)))
    Theme.setText(
        self.registrationSkills,
        #summary > 0 and table.concat(summary, " · ") or L.craftNotRegistered
    )
    local completed = 0
    for _, order in ipairs(self.service:list()) do
        if order.assignee == core.character and order.status == "completed" then
            completed = completed + 1
        end
    end
    Theme.setText(self.registrationTotals, L.craftGuildTotals:format(recipes, completed))
end
