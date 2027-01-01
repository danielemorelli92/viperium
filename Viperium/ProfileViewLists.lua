local _, addon = ...
-- The full lists of a member's profile: equipment, talents and weapon skills,
-- recipes, and what the trainers of the class teach.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Profile = addon.Profile
local colors, display, setText = Theme.colors, Widgets.display, Theme.setText
local ProfileView = addon.ProfileView
local segmentTop, line = ProfileView.ui.segmentTop, Theme.textLine
local observedLine = ProfileView.ui.observedLine

local function provenance(saved, current, localLabel, cachedLabel, receivedLabel)
    return current and localLabel or saved and saved.syncedAt and receivedLabel or cachedLabel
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
            Widgets.itemIcon(row, 28, 4, true)
        end,
        draw = function(row, entry)
            self:drawEntry(row, entry)
        end,
    })
    self.table.frame:SetPoint("BOTTOMRIGHT")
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
        row.itemEdge:Show()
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
