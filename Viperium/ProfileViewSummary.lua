local _, addon = ...
-- The first section of a member's profile: the pieces worn, the professions, what
-- is known in short and, on one's own page, the choices about the character.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Profile, Directory = addon.Profile, addon.MemberDirectory
local colors, display, setText = Theme.colors, Widgets.display, Theme.setText
local ProfileView = addon.ProfileView
local segmentTop, line = ProfileView.ui.segmentTop, Theme.textLine
local observedLine = ProfileView.ui.observedLine

local lineHeight, columnGap, splitWidth = 32, 32, 600
-- What the row of worn pieces leaves out.
local plainSlots = { ShirtSlot = true, TabardSlot = true }

local function skillRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(lineHeight)
    Theme.line(row, "BOTTOM", colors.divider)
    row.name = line(row, "body", colors.text)
    row.name:SetPoint("LEFT")
    row.rank = line(row, "body", colors.secondary)
    row.rank:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
    row.note = line(row, "meta", colors.muted)
    row.note:SetPoint("RIGHT")
    row.note:SetPoint("LEFT", row.rank, "RIGHT", 8, 0)
    row.note:SetJustifyH("RIGHT")
    return row
end

local function factRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(lineHeight)
    Theme.line(row, "BOTTOM", colors.divider)
    row.name = line(row, "body", colors.secondary)
    row.name:SetPoint("LEFT")
    row.value = line(row, "body", colors.text)
    row.value:SetPoint("RIGHT")
    row.value:SetPoint("LEFT", row.name, "RIGHT", 12, 0)
    row.value:SetJustifyH("RIGHT")
    return row
end

function ProfileView:buildSummary()
    self.scroll = Widgets.scrollFrame(self.pane)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -segmentTop - 46)
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    self.summary = self.scroll
    local content = self.scroll.content
    self.content = content
    self.worn = CreateFrame("Frame", nil, content)
    self.worn:SetPoint("TOPLEFT")
    self.wornSlots = {}
    for _, key in ipairs(Profile.slots) do
        if not plainSlots[key] then
            local slot = Theme.itemSlot(self.worn, 36)
            slot.key = key
            Widgets.setItemClick(slot, function()
                self:selectTab("equipment")
            end)
            self.wornSlots[#self.wornSlots + 1] = slot
        end
    end
    self.professions = Theme.part(content, L.profileProfessionTitle)
    self.professionRows = {}
    self.professionNone = Theme.text(self.professions.body, "body", colors.secondary)
    self.professionNone:SetPoint("TOPLEFT", 0, -2)
    self.professionNone:SetPoint("RIGHT")
    self.professionNone:SetWordWrap(true)
    self.facts = Theme.part(content, L.profileInShort)
    self.factRows = {}
    self.settings = Theme.part(content, L.profileCharacterSettings)
    self.settings:SetHeight(72)
    self:buildCharacterSettings()
end

function ProfileView:buildCharacterSettings()
    local core, parent = self.core, self.settings.body
    local chooser = addon.ChoiceList.dropdown(parent)
    chooser:SetPoint("TOPLEFT")
    chooser:SetHeight(22)
    chooser:SetupMenu(function(_, menu)
        local me = core.character
        if not self.selected or self.selected.guid ~= me or not core.profiles:localProfile(me) then
            return
        end
        local role, main = core.profiles:characterLink(me)
        local function selected(guid)
            return (role and main.guid or false) == guid
        end
        local function selectMain(guid)
            if not core.profiles:setMainCharacter(guid) then
                Widgets.printLine(L.profileCharacterLinkUnavailable)
            end
            self:render(self.selected, self.width)
        end
        menu:CreateRadio(L.profileCharacterIndependent, selected, selectMain, false)
        if not main or role then
            menu:CreateRadio(L.profileCharacterMain, selected, selectMain, me)
        end
        if main and main.guid ~= me then
            menu:CreateRadio(
                L.profileCharacterAlt:format(display(main.target)),
                selected,
                selectMain,
                main.guid
            )
        elseif not main then
            for _, member in ipairs(core:visibleMembers() or {}) do
                if member.guid ~= me and core.profiles:localProfile(member.guid) then
                    menu:CreateRadio(
                        L.profileCharacterAlt:format(display(member.target)),
                        selected,
                        selectMain,
                        member.guid
                    )
                end
            end
        end
    end)
    local role = addon.ChoiceList.dropdown(parent)
    role:SetPoint("TOPRIGHT")
    role:SetHeight(22)
    role:SetupMenu(function(_, menu)
        local guid = self.selected and self.selected.guid
        local saved = guid == core.character and core.profiles:localProfile(guid)
        if not saved then
            return
        end
        local function declared()
            local combat = saved.combat
            return type(combat) == "table" and Profile.declaredRoles(combat) or 0
        end
        local function set(mask)
            core.profiles:setPreferredRoles(mask)
            self:render(self.selected, self.width)
        end
        menu:CreateRadio(L.profileAutomaticRole, function()
            return declared() == 0
        end, set, 0)
        -- One or more roles; without any the choice is automatic again.
        local function selected(bit)
            return math.floor(declared() / bit) % 2 == 1
        end
        local function toggle(bit)
            set(declared() + (selected(bit) and -bit or bit))
        end
        for _, value in ipairs(Profile.roleOrder) do
            menu:CreateCheckbox(L.combatRoles[value], selected, toggle, Profile.roleBits[value])
        end
    end)
    self.characterLinks, self.roleOverride = chooser, role
end

local function partHeight(rows)
    return Theme.sizes.partHeader + Theme.sizes.partGap + rows
end

-- The worn pieces in one row, as wide as the page allows.
function ProfileView:renderWorn(saved, width)
    local equipment = saved and type(saved.equipment) == "table" and saved.equipment
    self.worn:SetShown(equipment and true or false)
    if not equipment then
        return 0
    end
    local count, gap = #self.wornSlots, 6
    local size = math.min(40, math.floor((width + gap) / count) - gap)
    local perRow = count
    if size < 28 then
        size, perRow = 36, math.floor((width + gap) / (36 + gap))
    else
        gap = math.min(10, math.floor((width - count * size) / (count - 1)))
    end
    for index, slot in ipairs(self.wornSlots) do
        local item = equipment[slot.key]
        local id = type(item) == "table" and Profile.id(item.id) or nil
        slot:SetSize(size, size)
        local inside = size - 2 * Theme.pictureInset(size)
        slot.itemIcon:SetSize(inside, inside)
        slot:SetPoint(
            "TOPLEFT",
            (index - 1) % perRow * (size + gap),
            -math.floor((index - 1) / perRow) * (size + gap)
        )
        Theme.setItemSlot(slot, id, id and type(item.link) == "string" and item.link or nil)
    end
    local height = math.ceil(count / perRow) * (size + gap) - gap
    self.worn:SetSize(width, height)
    return height + 16
end

function ProfileView:renderProfessions(member, saved, current, width)
    local profession = saved and saved.professions
    local body = self.professions.body
    local count = 0
    for _, skill in ipairs(Directory.professionRows(saved)) do
        if
            type(skill) == "table"
            and type(skill.name) == "string"
            and addon.isInteger(skill.maximum, 1, 65535)
            and addon.isInteger(skill.rank, 0, skill.maximum)
        then
            count = count + 1
            local row = self.professionRows[count]
            if not row then
                row = skillRow(body)
                row:SetPoint("TOPLEFT", 0, -(count - 1) * lineHeight)
                row:SetPoint("RIGHT")
                self.professionRows[count] = row
            end
            local name = display(addon.GameNames.profession(skill.name))
            local previous = skill.observedAt ~= profession.observedAt
            setText(row.name, previous and L.profilePreviousReading:format(name) or name)
            row.name:SetWidth(math.floor(width * 0.3))
            setText(row.rank, L.profileSkillProgress:format(skill.rank, skill.maximum))
            local group = type(saved.recipes) == "table" and saved.recipes[skill.id]
            local known = 0
            for _ in pairs(type(group) == "table" and type(group.values) == "table" and group.values or {}) do
                known = known + 1
            end
            local notes = {}
            if known > 0 then
                notes[1] = known == 1 and L.profileOneRecipe or L.profileManyRecipes:format(known)
            end
            if addon.pageAvailable("crafting") and self.core.crafting:registered(member.guid, skill.id) then
                notes[#notes + 1] = L.profileArtisan
            end
            addon.Theme.fitText(row.note, table.concat(notes, " · "), "meta")
            row:Show()
        end
    end
    for index = count + 1, #self.professionRows do
        self.professionRows[index]:Hide()
    end
    self.professionNone:SetShown(count == 0)
    setText(
        self.professionNone,
        profession and L.profileNoProfessions or current and L.profileUnknown or L.profileWaiting
    )
    return partHeight(math.max(count * lineHeight, 40))
end

-- "In breve": one line for each thing known, nothing for the rest.
function ProfileView:renderFacts(member, saved)
    local core, rows = self.core, {}
    local function add(name, value)
        if value then
            rows[#rows + 1] = { name, value }
        end
    end
    local combat = saved and saved.combat
    local roles = Directory.combatRoles(saved)
    for index, value in ipairs(roles) do
        roles[index] = L.combatRoles[value]
    end
    add(L.profileFacts.role, roles[1] and table.concat(roles, ", "))
    add(
        L.profileFacts.talents,
        type(combat) == "table" and type(combat.name) == "string" and display(combat.name) or nil
    )
    add(L.profileFacts.rank, member.rankLabel and display(member.rankLabel) or L.memberRankUnknown)
    local link, main = core.profiles:characterLink(member.guid)
    if not link and saved and saved.syncedAt and type(saved.link) == "table" and core.roster then
        main = core.roster.members[saved.link.main]
        if main and main.target then
            link = main.guid == member.guid and "main" or "alt"
        end
    end
    add(
        L.profileFacts.character,
        link == "main" and L.profileCharacterMain
            or link == "alt" and L.profileCharacterAlt:format(display(main.target))
    )
    if member.presence == "memberStatusOffline" then
        add(L.profileFacts.logout, saved and observedLine(core.platform, saved.lastLogoutAt, "%s"))
    end
    local professions = saved and saved.professions
    add(
        L.profileFacts.updated,
        saved
            and (
                observedLine(core.platform, saved.syncedAt, "%s")
                or type(professions) == "table"
                    and observedLine(core.platform, professions.observedAt, "%s")
            )
    )
    for index, entry in ipairs(rows) do
        local row = self.factRows[index]
        if not row then
            row = factRow(self.facts.body)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * lineHeight)
            row:SetPoint("RIGHT")
            self.factRows[index] = row
        end
        setText(row.name, entry[1])
        setText(row.value, entry[2])
        row:Show()
    end
    for index = #rows + 1, #self.factRows do
        self.factRows[index]:Hide()
    end
    return partHeight(#rows * lineHeight)
end

function ProfileView:renderSummary(member, saved, current, width)
    self.content:SetWidth(width)
    local top = self:renderWorn(saved, width)
    local split = width >= splitWidth
    local column = split and math.floor((width - columnGap) / 2) or width
    local professions = self:renderProfessions(member, saved, current, column)
    local facts = self:renderFacts(member, saved)
    self.professions:SetPoint("TOPLEFT", 0, -top)
    self.professions:SetSize(column, professions)
    local factsTop = split and top or top + professions + 14
    self.facts:SetPoint("TOPLEFT", split and column + columnGap or 0, -factsTop)
    self.facts:SetSize(column, facts)
    local height = math.max(top + professions, factsTop + facts)
    self.settings:SetShown(current and saved ~= nil)
    if current and saved then
        self.settings:SetPoint("TOPLEFT", 0, -height - 16)
        self.settings:SetWidth(width)
        self.characterLinks:SetWidth(math.floor((width - 12) / 2))
        self.roleOverride:SetWidth(math.floor((width - 12) / 2))
        if not self.settingsReady then
            self.settingsReady = true
            self.characterLinks:GenerateMenu()
            self.roleOverride:GenerateMenu()
        end
        height = height + 88
    else
        self.settingsReady = nil
    end
    Widgets.fitScroll(self.scroll, height)
end
