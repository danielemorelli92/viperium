local _, addon = ...
local L = addon.L
local display = addon.Widgets.display
local EQUIPMENT_PER_PAGE = 10
local TALENTS_PER_PAGE = 10
local RECIPES_PER_PAGE = 10
local ProfileView = { equipmentPages = 1 + math.ceil(#addon.Profile.slots / EQUIPMENT_PER_PAGE) }
ProfileView.__index = ProfileView
addon.ProfileView = ProfileView

function ProfileView.new(core)
    return setmetatable({ core = core, page = 1 }, ProfileView)
end

function ProfileView:clear()
    self.recipeSource, self.recipeRows = nil, nil
end

function ProfileView.memberStatus(member)
    local age = member.lastOnline
    if not age then
        return L[member.presence]
    end
    if age.unit == "recent" then
        return L.memberOfflineRecent
    end
    return L.memberOfflineAge[age.unit][age.value == 1 and 1 or 2]:format(age.value)
end

local function observedLine(api, observedAt, label)
    if addon.isInteger(observedAt, 1, 4294967295) then
        local time = api:read(api.api.date, L.profileDateFormat, observedAt)
        if type(time) == "string" then
            return (label or L.profileObserved):format(time)
        end
    end
end

function ProfileView:talentLines(talents, skills)
    local valid = type(talents) == "table"
        and type(talents.values) == "table"
        and addon.isInteger(talents.group, 1, 2)
    local talentPages = valid and math.max(1, math.ceil(#talents.values / TALENTS_PER_PAGE)) or 1
    local weapons = {}
    for _, id in ipairs(addon.Profile.weaponSkillIDs) do
        local skill = type(skills) == "table" and skills[id]
        if
            type(skill) == "table"
            and type(skill.name) == "string"
            and addon.isInteger(skill.rank, 0, 65535)
            and addon.isInteger(skill.maximum, skill.rank, 65535)
        then
            weapons[#weapons + 1] = skill
        end
    end
    local pages = talentPages + math.ceil(#weapons / TALENTS_PER_PAGE)
    self.page = math.min(self.page, pages)
    if self.page > talentPages then
        local lines = { L.profileWeaponSkills, "" }
        local first, at = (self.page - talentPages - 1) * TALENTS_PER_PAGE + 1, 0
        for i = first, math.min(#weapons, first + TALENTS_PER_PAGE - 1) do
            local skill = weapons[i]
            lines[#lines + 1] = L.profileProfessionRank:format(display(skill.name), skill.rank, skill.maximum)
            if addon.isInteger(skill.observedAt, 1, 4294967295) then
                at = math.max(at, skill.observedAt)
            end
        end
        lines[#lines + 1] = ""
        lines[#lines + 1] = observedLine(self.core.platform, at)
        return lines, pages
    end
    if not valid then
        return { L.profileTalents, "", L.profileUnknown }, pages
    end
    local lines = { L.profileTalents, "", L.profileTalentGroup:format(talents.group) }
    local first = (self.page - 1) * TALENTS_PER_PAGE + 1
    for index = first, math.min(#talents.values, first + TALENTS_PER_PAGE - 1) do
        local talent = talents.values[index]
        if
            type(talent) == "table"
            and addon.isInteger(talent.rank, 1, 255)
            and addon.isInteger(talent.entryID, 1, 4294967295)
        then
            local name = addon.ProfileReader.talentName(self.core.platform, talent)
            lines[#lines + 1] = L.profileTalentRank:format(
                name and display(name) or L.profileTalentID:format(talent.entryID),
                talent.rank
            )
        end
    end
    if #talents.values == 0 then
        lines[#lines + 1] = L.profileTalentsEmpty
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = observedLine(self.core.platform, talents.observedAt)
    return lines, pages
end

function ProfileView:recipeLines(recipes, current)
    if type(recipes) ~= "table" then
        self.page = 1
        return { L.profileRecipes, "", current and L.profileRecipesPending or L.profileUnknown }, 1
    end
    if self.recipeSource ~= recipes then
        local rows = {}
        for _, group in pairs(recipes) do
            if type(group) == "table" and type(group.name) == "string" and type(group.values) == "table" then
                for id, recipe in pairs(group.values) do
                    if
                        addon.isInteger(id, 1, 4294967295)
                        and type(recipe) == "table"
                        and type(recipe.name) == "string"
                    then
                        rows[#rows + 1] = {
                            id = id,
                            profession = group.name,
                            name = recipe.name,
                            observedAt = recipe.observedAt,
                            output = recipe.output,
                        }
                    end
                end
            end
        end
        table.sort(rows, function(a, b)
            if a.profession ~= b.profession then
                return a.profession < b.profession
            elseif a.name ~= b.name then
                return a.name < b.name
            end
            return a.id < b.id
        end)
        self.recipeSource, self.recipeRows = recipes, rows
    end
    local rows = self.recipeRows
    local pages = math.max(1, math.ceil(#rows / RECIPES_PER_PAGE))
    self.page = math.min(self.page, pages)
    local lines = { L.profileRecipeCount:format(#rows), "" }
    local first, observedAt = (self.page - 1) * RECIPES_PER_PAGE + 1, 0
    for i = first, math.min(#rows, first + RECIPES_PER_PAGE - 1) do
        local row = rows[i]
        local line = L.profileRecipeLine:format(display(row.profession), display(row.name))
        local output = row.output
        if type(output) == "table" and addon.isInteger(output.item, 1, 4294967295) then
            local quantity = output.minimum == output.maximum and tostring(output.maximum)
                or (tostring(output.minimum) .. "–" .. tostring(output.maximum))
            line = L.profileRecipeOutput:format(line, output.item, quantity)
        end
        lines[#lines + 1] = line
        if addon.isInteger(row.observedAt, 1, 4294967295) then
            observedAt = math.max(observedAt, row.observedAt)
        end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = observedLine(self.core.platform, observedAt)
    return lines, pages
end

function ProfileView:summaryLines(member, saved, current)
    if self.page == 1 then
        local race = addon.RosterReader.raceName(self.core.platform, member)
        local lines = {
            L.profileClass:format(member.className and display(member.className) or L.profileUnknown),
            L.profileRace:format(race and display(race) or L.profileUnknown),
            L.profileLevel:format(member.level or L.profileUnknown),
            L.profileRank:format(member.rankLabel and display(member.rankLabel) or L.memberRankUnknown),
            L.profilePresence:format(ProfileView.memberStatus(member)),
        }
        local role, main = self.core.profiles:characterLink(member.guid)
        if not role and saved and saved.syncedAt and type(saved.link) == "table" then
            main = self.core.roster.members[saved.link.main]
            if main and main.target then
                role = main.guid == member.guid and "main" or "alt"
            end
        end
        if role then
            lines[#lines + 1] = role == "main" and L.profileCharacterMain
                or L.profileCharacterAlt:format(display(main.target))
        end
        if saved then
            lines[#lines + 1] = observedLine(self.core.platform, saved.syncedAt, L.profileReceived)
            if member.presence == "memberStatusOffline" then
                lines[#lines + 1] = observedLine(self.core.platform, saved.lastLogoutAt, L.profileLogout)
            end
            local combat = saved.combat
            local label = L.combatRoles[addon.MemberDirectory.combatRole(saved)]
            if label then
                lines[#lines + 1] = L.profileCombatRole:format(label)
            end
            if type(combat) == "table" and type(combat.name) == "string" then
                lines[#lines + 1] = L.profileSpecialization:format(display(combat.name))
            end
        end
        local professions = saved and saved.professions
        if current or professions then
            lines[#lines + 1] = ""
            lines[#lines + 1] = current and L.profileProfessions
                or (saved and saved.syncedAt and L.profileReceivedProfessions or L.profileSavedProfessions)
            if type(professions) == "table" and type(professions.values) == "table" then
                for _, row in ipairs(professions.values) do
                    if
                        type(row) == "table"
                        and type(row.name) == "string"
                        and addon.isInteger(row.rank, 0, 65535)
                        and addon.isInteger(row.maximum, 1, 65535)
                    then
                        local line = L.profileProfessionRank:format(display(row.name), row.rank, row.maximum)
                        if row.observedAt ~= professions.observedAt then
                            line = L.profilePreviousReading:format(line)
                        end
                        lines[#lines + 1] = line
                    end
                end
                lines[#lines + 1] = observedLine(self.core.platform, professions.observedAt)
            else
                lines[#lines + 1] = L.profileUnknown
            end
        end
        return lines
    end
    local lines = {
        current and L.profileEquipment
            or (saved and saved.syncedAt and L.profileReceivedEquipment or L.profileSavedEquipment),
        "",
    }
    local slots = addon.Profile.slots
    local equipment = saved and saved.equipment
    local first = (self.page - 2) * EQUIPMENT_PER_PAGE + 1
    local observedAt = 0
    for index = first, math.min(#slots, first + EQUIPMENT_PER_PAGE - 1) do
        local slot = slots[index]
        local item = type(equipment) == "table" and equipment[slot]
        local name = L.profileUnknown
        if type(item) == "table" then
            if item.id == false then
                name = L.profileEmptySlot
            elseif addon.isInteger(item.id, 1, 4294967295) then
                local title = type(item.link) == "string" and item.link:match("|h%[(.-)%]|h")
                name = title and display(title) or L.profileItemID:format(item.id)
            end
            if addon.isInteger(item.observedAt, 1, 4294967295) then
                observedAt = math.max(observedAt, item.observedAt)
            end
        end
        lines[#lines + 1] = L.profileSlotItem:format(L.equipmentSlots[slot], name)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = observedLine(self.core.platform, observedAt)
    return lines
end
