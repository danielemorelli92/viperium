-- Artigianato › Profilo artigiano: which professions take the orders of the
-- guild, the recipes read for them and what the guild asks most.
local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local display = addon.Widgets.display
local View = addon.CraftingView

-- The professions with recipes, the ones an order can be made with.
local ordered = {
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
local rowHeight, askedHeight, columnGap = 46, 42, 40
local mostAsked = 3

local function line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    return text
end

local function title(parent, text)
    local label = line(parent, "bar", colors.goldTitle)
    label:SetText(text)
    return label
end

local function buildSkill(self, index)
    local row = CreateFrame("Frame", nil, self.profileScroll.content)
    row:SetHeight(rowHeight)
    Theme.line(row, "BOTTOM", colors.divider)
    row.name = line(row, "body", colors.text)
    row.name:SetPoint("LEFT", 4, 0)
    row.name:SetWidth(150)
    row.rank = line(row, "body", colors.muted)
    row.rank:SetPoint("LEFT", 162, 0)
    row.rank:SetWidth(92)
    row.toggle = Theme.toggle(row, function(on)
        if row.skill then
            self:setStatus(self.service:setRegistration(row.skill, on))
        end
        self:refresh()
    end)
    row.toggle:SetPoint("RIGHT", -4, 0)
    row.state = line(row, "body", colors.muted)
    row.state:SetPoint("RIGHT", row.toggle, "LEFT", -10, 0)
    row.read = Theme.actionButton(row, "secondary", L.craftReadRecipes, 170, function()
        self.core.recipes:openProfession(row.skill)
    end, 30)
    row.note = line(row, "body", colors.muted)
    row.note:SetPoint("LEFT", 266, 0)
    self.regRows[index] = row
    return row
end

function View:buildRegistration(pane)
    self.profileTitle = title(pane, L.craftOwnProfile)
    self.profileTitle:SetPoint("TOPLEFT", 0, -4)
    self.profileWho = line(pane, "body", colors.muted)
    self.profileWho:SetPoint("LEFT", self.profileTitle, "RIGHT", 12, -1)
    self.profileScroll = addon.Widgets.scrollFrame(pane)
    self.profileScroll:ClearAllPoints()
    self.profileScroll:SetPoint("TOPLEFT", 0, -40)
    self.profileScroll:SetPoint("BOTTOMRIGHT", -14, 20)
    local content = self.profileScroll.content
    local strip = CreateFrame("Frame", nil, content)
    strip:SetHeight(60)
    strip:SetPoint("TOPLEFT")
    Theme.rectangle(strip, colors.surface):SetAllPoints()
    strip.title = line(strip, "body", colors.text)
    strip.title:SetPoint("TOPLEFT", 16, -12)
    strip.title:SetText(L.craftAccept)
    strip.hint = line(strip, "meta", colors.muted)
    strip.hint:SetPoint("TOPLEFT", 16, -34)
    strip.hint:SetPoint("RIGHT", -100, 0)
    strip.answer = line(strip, "body", colors.text)
    strip.answer:SetPoint("RIGHT", -16, 0)
    strip.answer:SetWidth(20)
    strip.toggle = Theme.toggle(strip, function(on)
        self:acceptOrders(on)
    end)
    strip.toggle:SetPoint("RIGHT", strip.answer, "LEFT", -10, 0)
    self.acceptStrip = strip
    self.regRows, self.askedRows, self.howRows = {}, {}, {}
    self.skillsTitle = title(content, L.craftSkills)
    self.registrationEmpty = Theme.text(content, "body", colors.muted)
    self.registrationEmpty:SetWordWrap(true)
    self.registrationEmpty:SetText(L.craftNoProfession)
    self.askedTitle = title(content, L.craftAsked)
    self.askedEmpty = Theme.text(content, "body", colors.muted)
    self.askedEmpty:SetWordWrap(true)
    self.askedEmpty:SetText(L.craftAskedNone)
    self.howTitle = title(content, L.craftHow)
    for index, text in ipairs(L.craftHowSteps) do
        local row = CreateFrame("Frame", nil, content)
        row.ring = Theme.disc(row, 26, colors.gold, "ARTWORK", 0)
        row.ring:SetPoint("TOPLEFT")
        row.disc = Theme.disc(row, 23, colors.content, "ARTWORK", 1)
        row.disc:SetPoint("CENTER", row.ring)
        row.number = Theme.text(row, "body", colors.goldTitle)
        row.number:SetPoint("CENTER", row.ring)
        row.number:SetText(tostring(index))
        row.line = Theme.text(row, "body", colors.text)
        row.line:SetPoint("TOPLEFT", 38, -5)
        row.line:SetWordWrap(true)
        row.line:SetText(text)
        self.howRows[index] = row
    end
    self.profileScroll:HookScript("OnSizeChanged", function()
        if pane:IsVisible() then
            self:refreshRegistration()
        end
    end)
end

local function skillsOf(core)
    local profile = core.profiles:localProfile(core.character)
    return profile and profile.professions and profile.professions.values or {}, profile
end

--- One switch for every profession that can take orders.
function View:acceptOrders(on)
    local status = "craftNoProfession"
    for _, skill in ipairs((skillsOf(self.core))) do
        local active = self.service:registered(self.core.character, skill.id)
        if active and not on or on and ordered[skill.id] and not active then
            status = self.service:setRegistration(skill.id, on)
        end
    end
    self:setStatus(status)
    self:refresh()
end

local function recipesOf(profile, id)
    local group = profile and profile.recipes and profile.recipes[id]
    return type(group) == "table" and type(group.values) == "table" and group.values or nil
end

local function count(values)
    local total = 0
    for _ in pairs(values or {}) do
        total = total + 1
    end
    return total
end

-- The recipes the player knows that the public orders ask most.
function View:mostAsked(profile)
    local byRecipe, rows = {}, {}
    for _, order in ipairs(self.service:list()) do
        local values = order.recipe and not order.target and recipesOf(profile, order.profession)
        if values and values[order.recipe] and order.owner ~= self.core.character then
            local row = byRecipe[order.recipe]
            if not row then
                row = { order = order, count = 0 }
                byRecipe[order.recipe], rows[#rows + 1] = row, row
            end
            row.count = row.count + 1
        end
    end
    table.sort(rows, function(a, b)
        if a.count ~= b.count then
            return a.count > b.count
        end
        return a.order.recipe < b.order.recipe
    end)
    return rows
end

function View:askedRow(index)
    local row = self.askedRows[index]
    if not row then
        row = CreateFrame("Frame", nil, self.profileScroll.content)
        row:SetHeight(askedHeight)
        Theme.line(row, "BOTTOM", colors.divider)
        row.item = Theme.itemSlot(row, 30)
        row.item:SetPoint("LEFT")
        row.count = line(row, "body", colors.muted)
        row.count:SetPoint("RIGHT", -4, 0)
        row.name = line(row, "body", colors.text)
        row.name:SetPoint("LEFT", 42, 0)
        row.name:SetPoint("RIGHT", row.count, "LEFT", -8, 0)
        self.askedRows[index] = row
    end
    return row
end

function View:drawSkill(row, skill, profile)
    local active = self.service:registered(self.core.character, skill.id)
    local takes, known = ordered[skill.id], recipesOf(profile, skill.id)
    row.skill = skill.id
    Theme.setText(row.name, display(skill.name))
    local maximum = addon.isInteger(skill.maximum, 1, 65535) and skill.maximum
    local rank = addon.isInteger(skill.rank, 0, maximum or 65535) and skill.rank
    Theme.setText(row.rank, rank and maximum and L.goalsOf:format(rank, maximum) or "")
    local recipes = count(known)
    Theme.setText(
        row.note,
        not takes and L.craftNoOrders
            or not known and L.craftRecipesUnread
            or L.craftRecipes[recipes == 1 and 1 or 2]:format(recipes)
    )
    row.note:SetTextColor(unpack(takes and not known and colors.goldTitle or colors.muted))
    -- A profession without recipes never gets an order: only what was
    -- registered in the past can still be withdrawn.
    local switch = takes or active
    row.toggle:SetShown(switch == true)
    row.state:SetShown(switch == true)
    row.toggle:SetChecked(active)
    Theme.setText(row.state, active and L.craftRegistered or L.craftNotRegistered)
    row.state:SetTextColor(unpack(active and colors.mint or colors.muted))
    local wide = (self.width or 700) >= 760
    row.read:SetShown(takes == true and (wide or not known))
    row.read:ClearAllPoints()
    row.read:SetPoint("RIGHT", row.state, "LEFT", -16, 0)
    row.state:SetShown(switch == true)
    row.note:SetShown(wide or not row.read:IsShown())
    row.note:SetPoint(
        "RIGHT",
        row.read:IsShown() and row.read or row.state,
        row.read:IsShown() and "LEFT" or "RIGHT",
        -10,
        0
    )
    row:Show()
end

function View:refreshRegistration()
    local core, service = self.core, self.service
    local skills, profile = skillsOf(core)
    local width = self.profileScroll:GetWidth() or 0
    if width <= 0 then
        width = 680
    end
    self.profileScroll.content:SetWidth(width)
    local member = core.roster.members[core.character]
    local name = display(member and member.target or L.none)
    Theme.setText(
        self.profileWho,
        member and member.level and L.craftProfileWho:format(name, member.level) or name
    )
    local able, active = false, false
    for _, skill in ipairs(skills) do
        able = able or ordered[skill.id] == true
        active = active or service:registered(core.character, skill.id)
    end
    local strip = self.acceptStrip
    strip:SetWidth(width)
    strip.toggle:SetChecked(active)
    strip.toggle:SetEnabled(able or active)
    strip.toggle:SetAlpha((able or active) and 1 or 0.4)
    Theme.setText(strip.answer, active and L.craftYes or L.craftNo)
    Theme.setText(strip.hint, active and L.craftAcceptOn or able and L.craftAcceptOff or L.craftAcceptNone)

    local y = 60 + 20
    local function place(control, x, height, size)
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", x, -y)
        if size then
            control:SetWidth(size)
        end
        y = y + height
    end
    place(self.skillsTitle, 0, 28)
    for index, skill in ipairs(skills) do
        local row = self.regRows[index] or buildSkill(self, index)
        self:drawSkill(row, skill, profile)
        place(row, 0, rowHeight, width)
    end
    for index = #skills + 1, #self.regRows do
        self.regRows[index]:Hide()
    end
    self.registrationEmpty:SetShown(#skills == 0)
    if #skills == 0 then
        place(self.registrationEmpty, 0, 24, width)
    end

    local two = width >= 640
    local column = two and math.floor((width - columnGap) / 2) or width
    y = y + 22
    local top = y
    place(self.askedTitle, 0, 30)
    local asked = self:mostAsked(profile)
    for index = 1, math.min(mostAsked, #asked) do
        local row, entry = self:askedRow(index), asked[index]
        local order = entry.order
        local color = Theme.setItemSlot(row.item, order.item ~= 0 and order.item or nil, order.variant)
        Theme.setText(row.name, display(self:orderTitle(order)))
        row.name:SetTextColor(unpack(order.service and Theme.qualityColor(4) or color))
        Theme.setText(row.count, L.craftOrders[entry.count == 1 and 1 or 2]:format(entry.count))
        place(row, 0, askedHeight, column)
        row:Show()
    end
    for index = math.min(mostAsked, #asked) + 1, #self.askedRows do
        self.askedRows[index]:Hide()
    end
    self.askedEmpty:SetShown(#asked == 0)
    if #asked == 0 then
        place(self.askedEmpty, 0, 0, column)
        y = y + (self.askedEmpty:GetStringHeight() or 16)
    end
    local bottom = y
    y = two and top or y + 22
    local x = two and column + columnGap or 0
    place(self.howTitle, x, 32)
    for _, row in ipairs(self.howRows) do
        row.line:SetWidth(column - 40)
        local height = math.max(34, (row.line:GetStringHeight() or 16) + 16)
        row:SetHeight(height)
        place(row, x, height, column)
    end
    addon.Widgets.fitScroll(self.profileScroll, math.max(bottom, y) + 8)
end
