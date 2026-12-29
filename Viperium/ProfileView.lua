local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Profile, Directory = addon.Profile, addon.MemberDirectory
local colors, display, setText = Theme.colors, Widgets.display, Theme.setText

-- The profile of a member: who they are, what they wear, their professions
-- and, behind the segments, the full lists.
local ProfileView = {}
ProfileView.__index = ProfileView
addon.ProfileView = ProfileView

local segmentTop = 68
local lineHeight, columnGap, splitWidth = 32, 32, 600
local sections = {
    { "summary", L.profileSummary },
    { "equipment", L.profileOpenEquipment },
    { "talents", L.profileTalents },
    { "recipes", L.profileRecipes },
    { "training", L.profileTraining },
}
-- What the row of worn pieces leaves out.
local plainSlots = { ShirtSlot = true, TabardSlot = true }

local function line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    return text
end

function ProfileView.memberStatus(member)
    local age = member.lastOnline
    if not age then
        return L[member.presence]
    elseif age.unit == "recent" then
        return L.memberOfflineRecent
    end
    return L.memberOfflineAge[age.unit][age.value == 1 and 1 or 2]:format(age.value)
end

function ProfileView.presenceColor(member)
    if member.presence == "memberStatusOnline" then
        return colors.mint
    elseif member.presence == "memberStatusMobile" then
        return colors.sky
    end
    return colors.muted
end

local function observedLine(platform, observedAt, caption)
    if addon.isInteger(observedAt, 1, 4294967295) then
        local time = platform:read(platform.api.date, L.profileDateFormat, observedAt)
        if type(time) == "string" then
            return (caption or L.profileObserved):format(time)
        end
    end
end

local function provenance(saved, current, localLabel, cachedLabel, receivedLabel)
    return current and localLabel or saved and saved.syncedAt and receivedLabel or cachedLabel
end

function ProfileView.new(core, parent, openCrafting, openComparison)
    local self = setmetatable({ core = core, section = "summary" }, ProfileView)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    pane:Hide()
    self.pane = pane
    self:buildHeader(openCrafting, openComparison)
    self:buildSummary()
    self:buildList()
    return self
end

function ProfileView:buildHeader(openCrafting, openComparison)
    local pane, core = self.pane, self.core
    self.name = line(pane, "banner", colors.text)
    self.name:SetPoint("LEFT", pane, "TOPLEFT", 0, -16)
    self.bio = line(pane, "body", colors.secondary)
    self.bio:SetPoint("LEFT", pane, "TOPLEFT", 0, -46)
    self.status = line(pane, "body", colors.mint)
    self.status:SetPoint("LEFT", self.bio, "RIGHT", 0, 0)
    local api = core.platform.api
    local chat, party = api.ChatFrameUtil, api.C_PartyInfo
    local function action(text, width, method, online)
        return Theme.actionButton(pane, "secondary", text, width, function()
            local member = self.selected
            if
                member
                and core:verified()
                and member.guid ~= core.character
                and (not online or member.presence == "memberStatusOnline")
            then
                core.platform:read(method, member.target)
            end
        end, 34)
    end
    self.canContact = chat and type(chat.SendTell) == "function"
    self.canInvite = party and type(party.InviteUnit) == "function"
    self.order = Theme.actionButton(pane, "primary", L.craftPersonalWith, 150, function()
        local member = self.selected
        if addon.pageAvailable("crafting") and member and core.crafting:hasArtisanRecipes(member.guid) then
            openCrafting(member.guid)
        end
    end, 34)
    self.invite = action(L.profileInvite, 86, party and party.InviteUnit, true)
    self.contact = action(L.profileContact, 96, chat and chat.SendTell, false)
    self.segments = Theme.segmentedBar(pane, 32, function(key)
        if key ~= self.section then
            self:selectTab(key)
        end
    end)
    self.segments:SetPoint("TOPLEFT", 0, -segmentTop)
    self.compare = Theme.actionButton(pane, "secondary", L.upgradeCompare, 112, function()
        if addon.pageAvailable("upgrades") and self.selected and core:verified() then
            openComparison(self.selected.guid)
        end
    end, 32)
    self.compare:SetPoint("TOPRIGHT", 0, -segmentTop)
end

-- Places the buttons of the head from the right and gives the texts the rest.
function ProfileView:placeHeader(width)
    local right = 0
    for _, control in ipairs({ self.order, self.invite, self.contact }) do
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("TOPRIGHT", -right, -4)
            right = right + control:GetWidth() + 8
        end
    end
    local room = math.max(120, width - right - 12)
    self.name:SetWidth(room)
    local status = math.ceil(Theme.textWidth(self.status, 7)) + 2
    self.bio:SetWidth(math.max(60, math.min(math.ceil(Theme.textWidth(self.bio, 7)) + 2, room - status)))
end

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
            slot:SetScript("OnClick", function()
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
    local chooser = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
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
    local role = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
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

function ProfileView:buildList()
    local list = CreateFrame("Frame", nil, self.pane)
    list:SetPoint("TOPLEFT", 0, -segmentTop - 42)
    list:SetPoint("BOTTOMRIGHT")
    self.list = list
    self.listNote = line(list, "body", colors.text)
    self.listNote:SetPoint("LEFT", list, "TOPLEFT", 0, -16)
    self.listDate = line(list, "meta", colors.muted)
    self.listDate:SetPoint("TOPLEFT", 0, -32)
    self.listDate:SetPoint("RIGHT")
    self.vacant = addon.PageParts.notice(list, "members", 24)
    self.trainingModes = Theme.segmentedBar(list, 30, function(mode)
        self.trainingMode = mode
        self.table.scroll:SetVerticalScroll(0)
        self:render(self.selected, self.width)
    end)
    self.trainingModes:SetPoint("TOPRIGHT")
    self.trainingModes:set({ { "buy", L.trainingBuy }, { "known", L.trainingKnown } })
    self.table = addon.ListTable.new(list, {
        columns = {
            { key = "title", share = 3 },
            { key = "detail", share = 2, right = true, color = colors.muted },
        },
        headless = true,
        rowHeight = 40,
        lead = 44,
        build = function(row)
            Widgets.itemIcon(row, 28, 4)
        end,
        draw = function(row, entry)
            self:drawEntry(row, entry)
        end,
    })
    self.table.frame:SetPoint("BOTTOMRIGHT")
end

function ProfileView:clear()
    self.scroll:SetVerticalScroll(0)
    self.table.scroll:SetVerticalScroll(0)
    self.selected, self.settingsReady = nil, nil
    self.section = "summary"
    self.trainingMode = nil
    self.trainingProjection = nil
    self.recipeSource, self.recipeRows = nil, nil
    self.talentProjection = nil
end

function ProfileView:selectTab(section)
    self.section = section
    self.scroll:SetVerticalScroll(0)
    self.table.scroll:SetVerticalScroll(0)
    local member = self.selected
    local profiles = self.core.profiles
    if member and section == "talents" and member.guid == self.core.character then
        -- The client tells every change of the talents: they are asked for again
        -- only when their last reading was not whole.
        if profiles.buildStatus ~= "committed" then
            profiles:markProfileDirty("talents")
        end
    end
    self:render(member, self.width)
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
        slot.itemIcon:SetSize(size - 2, size - 2)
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
            local name = display(skill.name)
            local previous = skill.observedAt ~= profession.observedAt
            setText(row.name, previous and L.profilePreviousReading:format(name) or name)
            row.name:SetWidth(math.floor(width * 0.36))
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
            setText(row.note, table.concat(notes, " · "))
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

local function slotEntry(saved, slot)
    local item = saved.equipment[slot]
    local entry = { title = L.profileUnknown, detail = L.equipmentSlots[slot] }
    if type(item) == "table" then
        entry.observedAt = item.observedAt
        if item.id == false then
            entry.title = L.profileEmptySlot
        elseif Profile.id(item.id) then
            entry.item = item.id
            entry.link = type(item.link) == "string" and item.link or nil
            local title = entry.link and entry.link:match("|h%[(.-)%]|h")
            entry.title = title and display(addon.GameNames.item(title)) or L.profileItemID:format(item.id)
        end
    end
    return entry
end

local function equipment(saved, current)
    if not saved or type(saved.equipment) ~= "table" then
        return L.profileWaiting, {}
    end
    local entries = {}
    for index, slot in ipairs(Profile.slots) do
        entries[index] = slotEntry(saved, slot)
    end
    local source =
        provenance(saved, current, L.profileEquipment, L.profileSavedEquipment, L.profileReceivedEquipment)
    return source, entries
end

function ProfileView:talentEntries(saved)
    local talents = saved and saved.talents
    local combat = saved and saved.combat
    local skills = type(combat) == "table" and combat.skills
    local cache = self.talentProjection
    if cache and cache.talents == talents and cache.skills == skills then
        return cache.note, cache.entries
    end
    local entries = {}
    local valid = type(talents) == "table"
        and type(talents.values) == "table"
        and addon.isInteger(talents.group, 1, 2)
    if valid then
        for _, talent in ipairs(talents.values) do
            if
                type(talent) == "table"
                and addon.isInteger(talent.rank, 1, 255)
                and addon.isInteger(talent.entryID, 1, 4294967295)
            then
                entries[#entries + 1] = {
                    talent = talent,
                    detail = L.profileTalentRankOnly:format(talent.rank),
                    observedAt = talents.observedAt,
                }
            end
        end
    end
    for _, id in ipairs(Profile.weaponSkillIDs) do
        local skill = type(skills) == "table" and skills[id]
        if
            type(skill) == "table"
            and type(skill.name) == "string"
            and addon.isInteger(skill.rank, 0, 65535)
            and addon.isInteger(skill.maximum, skill.rank, 65535)
        then
            entries[#entries + 1] = {
                title = display(skill.name),
                detail = L.profileWeaponSkill:format(skill.rank, skill.maximum),
                observedAt = skill.observedAt,
            }
        end
    end
    local note = valid and L.profileTalentGroup:format(talents.group) or L.profileWaiting
    if valid and #talents.values == 0 then
        note = L.profileTalentsEmpty
    elseif not valid and #entries > 0 then
        note = L.profileWeaponSkills
    end
    self.talentProjection = { talents = talents, skills = skills, note = note, entries = entries }
    return note, entries
end

local function recipeYield(output, profession)
    if
        type(output) == "table"
        and addon.isInteger(output.minimum, 1, 65535)
        and addon.isInteger(output.maximum, output.minimum, 65535)
    then
        local count = output.minimum == output.maximum and tostring(output.minimum)
            or (tostring(output.minimum) .. "–" .. tostring(output.maximum))
        return L.profileRecipeYield:format(profession, count)
    end
    return profession
end

function ProfileView:recipes(saved, current)
    local recipes = saved and saved.recipes
    if type(recipes) ~= "table" then
        return current and L.profileRecipesPending or L.profileWaiting, {}
    end
    if self.recipeSource ~= recipes then
        local rows = {}
        for _, group in pairs(recipes) do
            if type(group) == "table" and type(group.name) == "string" and type(group.values) == "table" then
                for id, recipe in pairs(group.values) do
                    if Profile.id(id) and type(recipe) == "table" and type(recipe.name) == "string" then
                        local output = type(recipe.output) == "table" and recipe.output
                        local profession = display(group.name)
                        rows[#rows + 1] = {
                            id = id,
                            title = display(addon.GameNames.recipe(recipe.name)),
                            profession = profession,
                            detail = recipeYield(output, profession),
                            item = output and Profile.id(output.item),
                            observedAt = recipe.observedAt,
                        }
                    end
                end
            end
        end
        table.sort(rows, function(a, b)
            if a.profession ~= b.profession then
                return a.profession < b.profession
            elseif a.title ~= b.title then
                return a.title < b.title
            end
            return a.id < b.id
        end)
        self.recipeSource, self.recipeRows = recipes, rows
    end
    local rows = self.recipeRows
    return L.profileRecipeCount:format(#rows), rows
end

function ProfileView:trainingEntries(progress, mode)
    local money = progress and progress.money
    local book = progress and progress.spells
    local trainer = progress and progress.trainer
    local class, level = self.selected.classID, self.selected.level
    local cached = self.trainingProjection
    if
        not cached
        or cached.money ~= money
        or cached.book ~= book
        or cached.trainer ~= trainer
        or cached.mode ~= mode
        or cached.class ~= class
        or cached.level ~= level
    then
        local title, note, entries, sample, estimate =
            addon.ProfileTraining.entries(money, book, trainer, mode, class, level)
        cached = {
            money = money,
            book = book,
            trainer = trainer,
            mode = mode,
            class = class,
            level = level,
            title = title,
            note = note,
            entries = entries,
            sample = sample,
            estimate = estimate,
        }
        self.trainingProjection = cached
    end
    return cached
end

function ProfileView:drawEntry(row, entry)
    local platform = self.core.platform
    local name, icon = entry.title, entry.icon
    if entry.talent then
        local observed = addon.ProfileReader.talentName(platform, entry.talent)
        name = observed and display(observed) or L.profileTalentID:format(entry.talent.entryID)
    elseif entry.spell then
        local spells = platform.api.C_Spell
        local nativeName = spells and platform:read(spells.GetSpellName, entry.spell)
        name = Profile.validText(nativeName, 160) and display(nativeName) or name
        icon = spells and platform:read(spells.GetSpellTexture, entry.spell)
    end
    Widgets.setItem(row, entry.item, entry.link)
    if icon and not entry.item then
        row.itemIcon:SetTexture(icon)
        row.itemIcon:Show()
    end
    local quality = row.itemLink and self.section == "equipment" and Theme.itemQuality(entry.item)
    row:put("title", name, quality and Theme.qualityColor(quality) or colors.text)
    row:put("detail", entry.detail)
end

function ProfileView:renderList(saved, current, progress)
    local note, entries
    local training = self.section == "training"
    local lines = {}
    self.trainingModes:SetShown(training)
    if self.section == "equipment" then
        note, entries = equipment(saved, current)
    elseif self.section == "talents" then
        note, entries = self:talentEntries(saved)
    elseif training then
        local mode = self.trainingMode or "buy"
        self.trainingModes:select(mode)
        local projection = self:trainingEntries(progress, mode)
        note, entries = projection.title, projection.entries
        lines[1] = projection.note
        local trainer = projection.sample
        if trainer then
            lines[2] = L.trainingTrainerSample:format(trainer.level)
            lines[3] = observedLine(self.core.platform, trainer.observedAt)
        elseif projection.estimate then
            lines[2] = L.trainingCatalogueSample
        elseif not current then
            local money = projection.money
            lines[2] = observedLine(self.core.platform, type(money) == "table" and money.observedAt)
        end
    else
        note, entries = self:recipes(saved, current)
    end
    local observedAt = 0
    for _, entry in ipairs(entries) do
        if addon.isInteger(entry.observedAt, 1, 4294967295) then
            observedAt = math.max(observedAt, entry.observedAt)
        end
    end
    lines[#lines + 1] = observedLine(self.core.platform, observedAt)
    -- A section with nothing in it says so in the middle of the page.
    local vacant = #entries == 0 and not training
    setText(self.listNote, vacant and "" or note)
    self.vacant:say(vacant and note or nil, not current and L.profileVacantHint or nil)
    setText(self.listDate, table.concat(lines, " · "))
    self.table.frame:SetPoint("TOPLEFT", 0, -54)
    self.table:set(entries)
end

function ProfileView:render(member, width)
    self.selected, self.width = member, width
    if not member then
        setText(self.name, L.membersPending)
        setText(self.bio, "")
        setText(self.status, "")
        for _, control in ipairs({
            self.summary,
            self.list,
            self.contact,
            self.invite,
            self.order,
            self.compare,
            self.segments,
        }) do
            control:Hide()
        end
        self:placeHeader(width)
        return
    end
    local core = self.core
    local saved = core.profiles:memberProfile(member.guid)
    local current = member.guid == core.character
    local progress = core.private:progression(member.guid)
    local canReadTraining = current or progress ~= nil
    if not canReadTraining and self.section == "training" then
        self.section = "summary"
    end
    local shown = {}
    for _, section in ipairs(sections) do
        if section[1] ~= "training" or canReadTraining then
            shown[#shown + 1] = section
        end
    end
    self.segments:Show()
    self.segments:set(shown)
    self.segments:select(self.section)
    local race = addon.RosterReader.raceName(core.platform, member)
    local details = {
        member.className
                and L.profileClassLevel:format(display(member.className), tostring(member.level or L.none))
            or L.profileLevelShort:format(member.level or L.none),
    }
    if race then
        details[#details + 1] = display(race)
    end
    setText(self.name, display(member.target))
    self.name:SetTextColor(unpack(Theme.classColor(member.classID)))
    setText(self.bio, table.concat(details, " · ") .. " · ")
    setText(self.status, ProfileView.memberStatus(member))
    self.status:SetTextColor(unpack(ProfileView.presenceColor(member)))
    self.contact:SetShown(not current)
    self.contact:SetEnabled(not not self.canContact)
    self.invite:SetShown(not current)
    self.invite:SetEnabled(
        self.canInvite
                and member.presence == "memberStatusOnline"
                and not core.platform:inOwnGroup(member.guid)
            or false
    )
    self.order:SetShown(
        addon.pageAvailable("crafting") and not current and core.crafting:hasArtisanRecipes(member.guid)
            or false
    )
    self:placeHeader(width)
    local summary = self.section == "summary"
    self.summary:SetShown(summary)
    self.list:SetShown(not summary)
    self.compare:SetShown(
        addon.pageAvailable("upgrades")
            and self.section == "equipment"
            and type(saved and saved.equipment) == "table"
    )
    if summary then
        self:renderSummary(member, saved, current, width - 14)
    else
        self:renderList(saved, current, progress)
    end
end
