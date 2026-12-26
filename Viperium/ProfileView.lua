local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Profile = addon.Profile
local colors, display, setText = Theme.colors, Widgets.display, Theme.setText
local ProfileView = {}
ProfileView.__index = ProfileView
addon.ProfileView = ProfileView

local listPageSize = 10
local tabs = {
    { key = "summary", text = L.profileSummary, width = 82 },
    { key = "equipment", text = L.profileOpenEquipment, width = 117 },
    { key = "talents", text = L.profileTalents, width = 65 },
    { key = "recipes", text = L.profileRecipes, width = 65 },
    { key = "training", text = L.profileTraining, width = 100 },
}

local function label(parent, font, color, x, y, right)
    local text = Theme.label(parent, font, color)
    text:SetPoint("TOPLEFT", x, y)
    text:SetPoint("TOPRIGHT", -(right or x), y)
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

local function itemRow(parent)
    local row = Theme.surface(parent)
    row:SetHeight(39)
    Widgets.itemIcon(row, 25, 9)
    row.itemIcon:Hide()
    row.title = label(row, "GameFontHighlight", colors.text, 42, -6, 8)
    row.detail = label(row, "GameFontHighlightSmall", colors.muted, 42, -22, 8)
    return row
end

local function drawRow(row, title, detail, id, link, icon)
    local itemLink = id and (link or "item:" .. id)
    if row.itemLink ~= itemLink or row.spellIcon ~= icon then
        Widgets.setItem(row, id, link)
        row.spellIcon = icon
        if icon then
            row.itemIcon:SetTexture(icon)
            row.itemIcon:Show()
        end
    end
    local inset = (id or icon) and 42 or 10
    row.title:SetPoint("TOPLEFT", inset, -6)
    row.detail:SetPoint("TOPLEFT", inset, -22)
    setText(row.title, title)
    setText(row.detail, detail or "")
    row:Show()
end

function ProfileView.new(core, parent, back, openCrafting, openComparison)
    local self = setmetatable({ core = core, section = "summary", page = 1 }, ProfileView)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    pane:Hide()
    self.pane = pane
    self:buildHeader(back, openCrafting)
    local scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -146)
    scroll:SetPoint("BOTTOMRIGHT", -25, 37)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.scroll, self.content = scroll, content
    self:buildSummary()
    self:buildList()
    self.previous = Theme.iconButton(pane, "left", L.membersPrevious, 26, function()
        self:advance(-1)
    end)
    self.previous:SetPoint("BOTTOMLEFT")
    self.next = Theme.iconButton(pane, "right", L.membersNext, 26, function()
        self:advance(1)
    end)
    self.next:SetPoint("LEFT", self.previous, "RIGHT", 64, 0)
    self.counter = Theme.label(pane, "GameFontHighlightSmall", colors.text)
    self.counter:SetPoint("LEFT", self.previous, "RIGHT", 0, 0)
    self.counter:SetPoint("RIGHT", self.next, "LEFT", 0, 0)
    self.counter:SetJustifyH("CENTER")
    self.compare = Theme.actionButton(pane, "secondary", L.upgradeCompare, 112, function()
        if addon.pageAvailable("upgrades") and self.selected and core:verified() then
            openComparison(self.selected.guid)
        end
    end, 30)
    self.compare:SetPoint("BOTTOMRIGHT")
    return self
end

function ProfileView:buildHeader(back, openCrafting)
    local pane, core = self.pane, self.core
    local backButton = Theme.link(pane, L.membersBack, back)
    backButton:SetPoint("TOPLEFT", 0, -3)
    local api = core.platform.api
    local chat, party = api.ChatFrameUtil, api.C_PartyInfo
    local function action(text, width, method, online, kind)
        local control = Theme.actionButton(pane, kind or "secondary", text, width, function()
            local member = self.selected
            if
                member
                and core:verified()
                and member.guid ~= core.character
                and (not online or member.presence == "memberStatusOnline")
            then
                core.platform:read(method, member.target)
            end
        end, 30)
        return control
    end
    self.canContact = chat and type(chat.SendTell) == "function"
    self.canInvite = party and type(party.InviteUnit) == "function"
    self.invite = action(L.profileInvite, 86, party and party.InviteUnit, true)
    self.invite:SetPoint("TOPRIGHT")
    self.contact = action(L.profileContact, 96, chat and chat.SendTell, false, "primary")
    self.contact:SetPoint("RIGHT", self.invite, "LEFT", -6, 0)
    self.order = Theme.actionButton(pane, "secondary", L.craftPersonalWith, 150, function()
        local member = self.selected
        if addon.pageAvailable("crafting") and member and core.crafting:hasArtisanRecipes(member.guid) then
            openCrafting(member.guid)
        end
    end, 30)
    self.order:SetPoint("RIGHT", self.contact, "LEFT", -6, 0)

    local band = addon.PageParts.band(pane, core, 67)
    band:SetPoint("TOPLEFT", 0, -34)
    band:SetPoint("TOPRIGHT", 0, -34)
    band:show(addon.Art.picture("GuildFire"))
    self.band = band
    local hero = band.top
    self.avatar = Theme.roundAvatar(hero, 42)
    self.avatar:SetPoint("LEFT", 12, 0)
    self.name = label(hero, "GameFontNormalLarge", colors.text, 64, -13, 144)
    Theme.font(self.name, "panel")
    self.bio = label(hero, "GameFontHighlight", colors.railText, 64, -36, 144)
    self.status = label(hero, "GameFontHighlight", colors.mint, 0, -14, 11)
    self.status:SetPoint("TOPLEFT", hero, "TOPRIGHT", -139, -14)
    self.status:SetJustifyH("RIGHT")
    self.rank = label(hero, "GameFontHighlightSmall", colors.gold, 0, -37, 11)
    self.rank:SetPoint("TOPLEFT", hero, "TOPRIGHT", -139, -37)
    self.rank:SetJustifyH("RIGHT")
    self.tabs = {}
    local previous
    for _, tab in ipairs(tabs) do
        local key = tab.key
        local control = Theme.tab(pane, tab.text, tab.width, function()
            if key ~= self.section then
                self:selectTab(key)
            end
        end)
        if previous then
            control:SetPoint("LEFT", previous, "RIGHT", 5, 0)
        else
            control:SetPoint("TOPLEFT", 0, -109)
        end
        self.tabs[key], previous = control, control
    end
end

function ProfileView:buildSummary()
    local summary = CreateFrame("Frame", nil, self.content)
    summary:SetAllPoints()
    self.summary = summary
    local combat = Theme.plate(summary)
    self.combat = combat
    Theme.font(label(combat, "GameFontNormalLarge", colors.goldTitle, 11, -9), "panel")
        :SetText(L.profileCombat)
    self.specialization = label(combat, "GameFontHighlight", colors.text, 11, -35)
    self.role = label(combat, "GameFontHighlight", colors.muted, 11, -55)
    self.character = label(combat, "GameFontHighlightSmall", colors.muted, 11, -77)
    self.received = label(combat, "GameFontHighlightSmall", colors.muted, 11, -96)
    self.logout = label(combat, "GameFontHighlightSmall", colors.muted, 11, -114)
    local professions = Theme.plate(summary)
    self.professions = professions
    Theme.font(label(professions, "GameFontNormalLarge", colors.goldTitle, 11, -9), "panel")
        :SetText(L.profileProfessionTitle)
    self.professionSource = label(professions, "GameFontHighlightSmall", colors.muted, 11, -34)
    self.professionRows = {}
    self.professionDate = label(professions, "GameFontHighlightSmall", colors.muted, 11, -64)
    local settings = Theme.plate(summary)
    settings:SetHeight(72)
    Theme.font(label(settings, "GameFontNormal", colors.goldTitle, 10, -9), "panel")
        :SetText(L.profileCharacterSettings)
    self.settings = settings
    self:buildCharacterSettings()
end

function ProfileView:buildCharacterSettings()
    local core, parent = self.core, self.settings
    local chooser = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    chooser:SetPoint("TOPLEFT", 10, -36)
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
    role:SetPoint("TOPRIGHT", -10, -36)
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
    local list = CreateFrame("Frame", nil, self.content)
    list:SetAllPoints()
    self.list = list
    self.listTitle = label(list, "GameFontNormalLarge", colors.gold, 0, -3)
    self.listNote = label(list, "GameFontHighlightSmall", colors.muted, 0, -27)
    self.listNote:SetWordWrap(true)
    self.vacant = addon.PageParts.notice(list, "members", 24)
    self.listDate = label(list, "GameFontHighlightSmall", colors.muted, 0, -52)
    local function trainingTab(mode)
        self.trainingMode, self.page = mode, 1
        self.scroll:SetVerticalScroll(0)
        self:render(self.selected, self.width)
    end
    self.trainingBuy = Theme.tab(list, L.trainingBuy, 116, function()
        trainingTab("buy")
    end)
    self.trainingBuy:SetPoint("TOPLEFT", 0, -49)
    self.trainingKnown = Theme.tab(list, L.trainingKnown, 105, function()
        trainingTab("known")
    end)
    self.trainingKnown:SetPoint("LEFT", self.trainingBuy, "RIGHT", 5, 0)
    self.trainingSource = label(list, "GameFontHighlightSmall", colors.muted, 0, -83)
    self.trainingSource:SetWordWrap(true)
    self.rows = {}
    for index = 1, #addon.Profile.slots do
        self.rows[index] = itemRow(list)
    end
end

function ProfileView:clear()
    if self.selected or self.section ~= "summary" then
        self.scroll:SetVerticalScroll(0)
    end
    self.selected, self.settingsReady = nil, nil
    self.section, self.page = "summary", 1
    self.trainingMode = nil
    self.trainingProjection = nil
    self.recipeSource, self.recipeRows = nil, nil
    self.talentProjection = nil
end

function ProfileView:selectTab(section)
    self.section, self.page = section, 1
    self.scroll:SetVerticalScroll(0)
    local member = self.selected
    if member and section == "talents" and member.guid == self.core.character then
        self.core.profiles:markProfileDirty("talents")
    end
    self:render(member, self.width)
end

function ProfileView:advance(step)
    self.page = math.max(1, math.min(self.pages, self.page + step))
    self.scroll:SetVerticalScroll(0)
    self:render(self.selected, self.width)
end

function ProfileView:professionRow(index)
    local row = self.professionRows[index]
    if not row then
        row = CreateFrame("Frame", nil, self.professions)
        row:SetPoint("TOPLEFT", 11, -54 - (index - 1) * 28)
        row:SetPoint("TOPRIGHT", -11, -54 - (index - 1) * 28)
        row:SetHeight(25)
        row.name = label(row, "GameFontHighlight", colors.text, 0, 0, 75)
        row.rank = label(row, "GameFontHighlightSmall", colors.mint, 0, -1)
        row.rank:SetJustifyH("RIGHT")
        local track = Theme.rectangle(row, colors.rail)
        track:SetPoint("BOTTOMLEFT", 0, 4)
        track:SetPoint("BOTTOMRIGHT", 0, 4)
        track:SetHeight(3)
        row.fill = Theme.rectangle(row, colors.success, "ARTWORK")
        row.fill:SetPoint("LEFT", track, "LEFT")
        row.fill:SetHeight(3)
        self.professionRows[index] = row
    end
    return row
end

function ProfileView:renderProfessions(saved, current, width)
    local profession = saved and saved.professions
    local count = 0
    for _, skill in ipairs(addon.MemberDirectory.professionRows(saved)) do
        if
            type(skill) == "table"
            and type(skill.name) == "string"
            and addon.isInteger(skill.maximum, 1, 65535)
            and addon.isInteger(skill.rank, 0, skill.maximum)
        then
            count = count + 1
            local row = self:professionRow(count)
            local name = display(skill.name)
            local previous = skill.observedAt ~= profession.observedAt
            setText(row.name, previous and L.profilePreviousReading:format(name) or name)
            setText(row.rank, L.profileSkillProgress:format(skill.rank, skill.maximum))
            row.fill:SetWidth(math.max(1, (width - 22) * skill.rank / skill.maximum))
            row.fill:SetShown(skill.rank > 0)
            row:Show()
        end
    end
    for index = count + 1, #self.professionRows do
        self.professionRows[index]:Hide()
    end
    local source = count > 0
            and provenance(
                saved,
                current,
                L.profileProfessions,
                L.profileSavedProfessions,
                L.profileReceivedProfessions
            )
        or profession and L.profileNoProfessions
        or L.profileUnknown
    setText(self.professionSource, source)
    local stamp = profession and observedLine(self.core.platform, profession.observedAt)
    self.professionDate:SetShown(stamp ~= nil)
    setText(self.professionDate, stamp or "")
    local height = 60 + count * 28 + (stamp and 12 or 0)
    self.professionDate:SetPoint("TOPLEFT", 11, -(height - 20))
    self.professionDate:SetPoint("TOPRIGHT", -11, -(height - 20))
    self.professions:SetSize(width, height)
    return height
end

function ProfileView:renderSummary(member, saved, current, width)
    local core = self.core
    local combat = saved and saved.combat
    local roles = addon.MemberDirectory.combatRoles(saved)
    for index, value in ipairs(roles) do
        roles[index] = L.combatRoles[value]
    end
    local role = roles[1] and table.concat(roles, ", ")
    setText(
        self.specialization,
        type(combat) == "table" and type(combat.name) == "string" and display(combat.name) or L.profileUnknown
    )
    setText(self.role, role or "")
    local link, main = core.profiles:characterLink(member.guid)
    if not link and saved and saved.syncedAt and type(saved.link) == "table" and core.roster then
        main = core.roster.members[saved.link.main]
        if main and main.target then
            link = main.guid == member.guid and "main" or "alt"
        end
    end
    local character = link == "main" and L.profileCharacterMain
        or link == "alt" and L.profileCharacterAlt:format(display(main.target))
    local received = saved and observedLine(core.platform, saved.syncedAt, L.profileReceived)
    local logout = saved
        and member.presence == "memberStatusOffline"
        and observedLine(core.platform, saved.lastLogoutAt, L.profileLogout)
    local combatHeight = role and 80 or 60
    local function fact(widget, value)
        widget:SetPoint("TOPLEFT", 11, -(combatHeight - 2))
        widget:SetPoint("TOPRIGHT", -11, -(combatHeight - 2))
        widget:SetShown(not not value)
        setText(widget, value or "")
        if value then
            combatHeight = combatHeight + 17
        end
    end
    fact(self.character, character)
    fact(self.received, received)
    fact(self.logout, logout)

    local split = width >= 570
    local combatWidth = split and math.floor(width * 0.43) or width
    local professionsWidth = split and width - combatWidth - 10 or width
    self.combat:SetPoint("TOPLEFT", 0, 0)
    self.combat:SetSize(combatWidth, combatHeight)
    self.professions:SetPoint("TOPLEFT", split and combatWidth + 10 or 0, split and 0 or -combatHeight - 10)
    local professionsHeight = self:renderProfessions(saved, current, professionsWidth)
    local height = split and math.max(combatHeight, professionsHeight)
        or combatHeight + professionsHeight + 10
    self.settings:SetShown(current and saved ~= nil)
    if current and saved then
        self.settings:SetPoint("TOPLEFT", 0, -height - 10)
        self.settings:SetWidth(width)
        self.characterLinks:SetWidth(math.floor((width - 32) / 2))
        self.roleOverride:SetWidth(math.floor((width - 32) / 2))
        if not self.settingsReady then
            self.settingsReady = true
            self.characterLinks:GenerateMenu()
            self.roleOverride:GenerateMenu()
        end
        height = height + 82
    else
        self.settingsReady = nil
    end
    self.content:SetHeight(height + 2)
end

local function slotEntry(saved, slot)
    local item = saved.equipment[slot]
    local entry = { title = L.profileUnknown, detail = L.equipmentSlots[slot] }
    if type(item) == "table" then
        entry.observedAt = item.observedAt
        if item.id == false then
            entry.title = L.profileEmptySlot
        elseif addon.Profile.id(item.id) then
            entry.item = item.id
            entry.link = type(item.link) == "string" and item.link or nil
            local title = entry.link and entry.link:match("|h%[(.-)%]|h")
            entry.title = title and display(title) or L.profileItemID:format(item.id)
        end
    end
    return entry
end

local function equipment(saved, current)
    local title = L.profileOpenEquipment
    if not saved or type(saved.equipment) ~= "table" then
        return title, L.profileWaiting, {}, 1
    end
    local entries = {}
    for index, slot in ipairs(addon.Profile.slots) do
        entries[index] = slotEntry(saved, slot)
    end
    local source =
        provenance(saved, current, L.profileEquipment, L.profileSavedEquipment, L.profileReceivedEquipment)
    return title, source, entries, 1
end

function ProfileView:talentEntries(saved)
    local talents = saved and saved.talents
    local combat = saved and saved.combat
    local skills = type(combat) == "table" and combat.skills
    local cache = self.talentProjection
    if cache and cache.talents == talents and cache.skills == skills then
        return cache.note, cache.entries, cache.pages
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
    for _, id in ipairs(addon.Profile.weaponSkillIDs) do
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
    local pages = math.max(1, math.ceil(#entries / listPageSize))
    self.talentProjection =
        { talents = talents, skills = skills, note = note, entries = entries, pages = pages }
    return note, entries, pages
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
        return L.profileRecipes, current and L.profileRecipesPending or L.profileWaiting, {}, 1
    end
    if self.recipeSource ~= recipes then
        local rows = {}
        for _, group in pairs(recipes) do
            if type(group) == "table" and type(group.name) == "string" and type(group.values) == "table" then
                for id, recipe in pairs(group.values) do
                    if addon.Profile.id(id) and type(recipe) == "table" and type(recipe.name) == "string" then
                        local output = type(recipe.output) == "table" and recipe.output
                        local profession = display(group.name)
                        rows[#rows + 1] = {
                            id = id,
                            title = display(addon.GameNames.recipe(recipe.name)),
                            profession = profession,
                            detail = recipeYield(output, profession),
                            item = output and addon.Profile.id(output.item),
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
    return L.profileRecipes,
        L.profileRecipeCount:format(#rows),
        rows,
        math.max(1, math.ceil(#rows / listPageSize))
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

function ProfileView:renderList(saved, current, width, progress)
    local title, note, entries, pages
    local training = self.section == "training"
    local source
    self.trainingBuy:SetShown(training)
    self.trainingKnown:SetShown(training)
    if self.section == "equipment" then
        title, note, entries, pages = equipment(saved, current)
    elseif self.section == "talents" then
        title = L.profileTalents
        note, entries, pages = self:talentEntries(saved)
    elseif training then
        local mode = self.trainingMode or "buy"
        Theme.selectTab(self.trainingBuy, mode == "buy")
        Theme.selectTab(self.trainingKnown, mode == "known")
        local projection = self:trainingEntries(progress, mode)
        title, note, entries = projection.title, projection.note, projection.entries
        pages = math.max(1, math.ceil(#entries / listPageSize))
        local trainer = projection.sample
        if trainer then
            source = L.trainingTrainerSample:format(trainer.level)
            local stamp = observedLine(self.core.platform, trainer.observedAt)
            source = stamp and (source .. "\n" .. stamp) or source
        elseif projection.estimate then
            source = L.trainingCatalogueSample
        elseif not current then
            local money = projection.money
            source = observedLine(self.core.platform, type(money) == "table" and money.observedAt)
        end
    else
        title, note, entries, pages = self:recipes(saved, current)
    end
    self.trainingSource:SetShown(source ~= nil)
    setText(self.trainingSource, source or "")
    local top = training and (source and 117 or 83) or 49
    self.page = math.min(self.page, pages)
    local all = self.section == "equipment"
    local start = all and 1 or (self.page - 1) * listPageSize + 1
    local count = all and #entries or math.min(listPageSize, #entries - start + 1)
    local columns = width >= 570 and 2 or 1
    local size = math.floor((width - (columns - 1) * 8) / columns)
    local observedAt = 0
    for index, row in ipairs(self.rows) do
        local entry = index <= count and entries[start + index - 1] or nil
        if entry then
            row:SetWidth(size)
            row:SetPoint(
                "TOPLEFT",
                (index - 1) % columns * (size + 8),
                -top - math.floor((index - 1) / columns) * 43
            )
            local name, icon = entry.title, entry.icon
            if entry.talent then
                local talent = entry.talent
                local observed = addon.ProfileReader.talentName(self.core.platform, talent)
                name = observed and display(observed) or L.profileTalentID:format(talent.entryID)
            elseif entry.spell then
                local platform = self.core.platform
                local spells = platform.api.C_Spell
                local nativeName = spells and platform:read(spells.GetSpellName, entry.spell)
                name = addon.Profile.validText(nativeName, 160) and display(nativeName) or name
                icon = spells and platform:read(spells.GetSpellTexture, entry.spell)
            end
            drawRow(row, name, entry.detail, entry.item, entry.link, icon)
            if addon.isInteger(entry.observedAt, 1, 4294967295) then
                observedAt = math.max(observedAt, entry.observedAt)
            end
        else
            row:Hide()
        end
    end
    local height = top + math.ceil(count / columns) * 43
    local stamp = observedLine(self.core.platform, observedAt)
    setText(self.listTitle, title)
    -- A section with nothing in it says so in the middle of the page.
    local vacant = #entries == 0 and not training
    setText(self.listNote, vacant and "" or note)
    self.vacant:say(vacant and note or nil, not current and L.profileVacantHint or nil)
    if vacant then
        height = math.max(height, 200)
    end
    self.listDate:SetShown(stamp ~= nil)
    setText(self.listDate, stamp or "")
    self.listDate:SetPoint("TOPLEFT", 0, -height - 2)
    self.listDate:SetPoint("TOPRIGHT", 0, -height - 2)
    self.content:SetHeight(height + (stamp and 22 or 9))
    return pages
end

function ProfileView:render(member, width)
    self.selected, self.width = member, width
    if not member then
        setText(self.name, L.membersPending)
        setText(self.bio, "")
        setText(self.status, "")
        setText(self.rank, "")
        for _, control in ipairs({
            self.summary,
            self.list,
            self.contact,
            self.invite,
            self.order,
            self.compare,
            self.previous,
            self.next,
            self.counter,
        }) do
            control:Hide()
        end
        return
    end
    local core = self.core
    local saved = core.profiles:memberProfile(member.guid)
    local current = member.guid == core.character
    local progress = core.private:progression(member.guid)
    local canReadTraining = current or progress ~= nil
    self.tabs.training:SetShown(canReadTraining)
    if not canReadTraining and self.section == "training" then
        self.section, self.page = "summary", 1
    end
    local race = addon.RosterReader.raceName(core.platform, member)
    local details = { L.profileLevelShort:format(member.level or L.none) }
    if member.className then
        details[#details + 1] = display(member.className)
    end
    if race then
        details[#details + 1] = display(race)
    end
    setText(self.name, display(member.target))
    self.name:SetTextColor(unpack(Theme.classColor(member.classID)))
    Theme.setRoundAvatar(
        self.avatar,
        member.target,
        Theme.classColor(member.classID),
        member.presence == "memberStatusOnline"
    )
    addon.Art.setPortrait(self.avatar, member.classID)
    setText(self.bio, table.concat(details, " · "))
    setText(self.status, ProfileView.memberStatus(member))
    self.status:SetTextColor(unpack(ProfileView.presenceColor(member)))
    setText(self.rank, member.rankLabel and display(member.rankLabel) or L.memberRankUnknown)
    self.contact:SetShown(not current)
    self.contact:SetEnabled(not not self.canContact)
    self.invite:SetShown(not current)
    self.invite:SetEnabled(self.canInvite and member.presence == "memberStatusOnline" or false)
    self.order:SetShown(
        addon.pageAvailable("crafting") and not current and core.crafting:hasArtisanRecipes(member.guid)
            or false
    )
    for key, tab in pairs(self.tabs) do
        Theme.selectTab(tab, key == self.section)
    end
    local summary = self.section == "summary"
    self.summary:SetShown(summary)
    self.list:SetShown(not summary)
    width = width - 25
    self.content:SetWidth(width)
    local compare = addon.pageAvailable("upgrades")
        and self.section == "equipment"
        and type(saved and saved.equipment) == "table"
    self.compare:SetShown(compare)
    local pages
    if summary then
        self:renderSummary(member, saved, current, width)
        pages = 1
    else
        pages = self:renderList(saved, current, width, progress)
    end
    self.pages = pages
    self.scroll:SetPoint("BOTTOMRIGHT", -25, (compare or pages > 1) and 37 or 2)
    self.previous:SetShown(pages > 1)
    self.next:SetShown(pages > 1)
    self.counter:SetShown(pages > 1)
    self.previous:SetEnabled(self.page > 1)
    self.previous:SetAlpha(self.page > 1 and 1 or 0.4)
    self.next:SetEnabled(self.page < pages)
    self.next:SetAlpha(self.page < pages and 1 or 0.4)
    setText(self.counter, L.membersPage:format(self.page, pages))
end
