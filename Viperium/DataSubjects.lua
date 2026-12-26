local _, addon = ...
local L = addon.L

-- What a report about wrong data is about. A subject travels as a short
-- reference, "kind:key", never as a name: whoever reads it finds the name in
-- its own client. The key is the one of the published data.
local Subjects = {}
addon.DataSubjects = Subjects

local function boss(group, key)
    return group and key and ("boss:%s/%s.%s"):format(key, group.kind or "boss", tostring(group.id))
end

local function numbered(kind, value)
    return addon.Profile.id(value) and kind .. ":" .. value or nil
end

local function named(kind, ...)
    local parts = {}
    for index = 1, select("#", ...) do
        local part = select(index, ...)
        if type(part) ~= "string" and type(part) ~= "number" then
            break
        end
        parts[#parts + 1] = tostring(part)
    end
    return parts[1] and kind .. ":" .. table.concat(parts, "/") or nil
end

-- The pages whose contents come from published data, and what each has on
-- screen. A view without a choice yet gives nothing: the report names the page.
local pages = {
    dungeonGuide = function(view)
        local entry = view.chosen
        return entry and entry.kind == "boss" and boss(entry.group, view.key) or named("dungeon", view.key)
    end,
    dungeonLoot = function(view)
        return view.selected and numbered("item", view.selected.id)
            or boss(view.source, view.key)
            or named("dungeon", view.key)
    end,
    reputations = function(view)
        local reward = view.tab == "rewards" and view.rewardsPage and view.rewardsPage.chosen
        return type(reward) == "table" and numbered("item", reward.item) or numbered("faction", view.selected)
    end,
    collection = function(view)
        return named("special", view.selected)
    end,
    worldEvents = function(view)
        return named("event", view.key, view.section)
    end,
    upgrades = function(view)
        return view.screen == "compare" and view.candidate and numbered("item", view.candidate.id) or nil
    end,
    classGuide = function(view)
        return view.build and named("class", view.classID, view.build.id, view.section) or nil
    end,
    activities = function(view)
        local row = view.selected
        return row and (row.dungeonKey and named("dungeon", row.dungeonKey) or numbered("quest", row.id))
            or nil
    end,
    rewardAccess = function(view)
        return named("access", view.target)
    end,
    rewardExperience = function(view)
        return view.selectedQuest and numbered("quest", view.selectedQuest.id) or nil
    end,
    rewardRecipeMaterials = function(view)
        return numbered("skill", tonumber(view.selectedSkill))
    end,
    recipeExchange = function(view)
        return numbered("skill", tonumber(view.profession))
    end,
}

function Subjects.reportable(page)
    return pages[page] ~= nil
end

function Subjects.valid(subject)
    return subject == ""
        or type(subject) == "string" and #subject <= 64 and subject:find("^%l+:[%w_%-%./]+$") ~= nil
end

--- The subject on screen in a page, or "" when the page has none.
function Subjects.of(page, view)
    local read = pages[page]
    local subject = read and view and read(view) or ""
    return Subjects.valid(subject) and subject or ""
end

local function dungeon(core, key)
    return addon.DungeonData.instances[key] and addon.DungeonCatalogue.name(core.platform, key)
end

local names = {
    item = function(core, key)
        local platform, id = core.platform, tonumber(key)
        local name = id and addon.NameCatalog.itemName(platform, id)
        if id and not name then
            local items = platform.api.C_Item
            platform:read(items and items.RequestLoadItemDataByID, id)
        end
        return name or id and L.reportItem:format(id)
    end,
    quest = function(core, key)
        local id = tonumber(key)
        return id and (addon.NameCatalog.questName(core.platform, id) or L.reportQuest:format(id))
    end,
    faction = function(_, key)
        local faction = addon.ReputationGuide.faction(tonumber(key))
        return faction and faction.name
    end,
    skill = function(_, key)
        local id = tonumber(key)
        local entry = id and addon.ProfessionAdvice.rankEntry(id)
        return id and L.reputationSkills[id] or entry and entry.label and L[entry.label]
    end,
    dungeon = dungeon,
    boss = function(core, key)
        local place, kind, id = key:match("^([^/]+)/(%l+)%.(%d+)$")
        local journal = place and addon.DungeonCatalogue.lootGroups(place)
        for _, group in ipairs(journal and journal.groups or {}) do
            if group.kind == kind and group.id == tonumber(id) then
                return addon.DungeonCatalogue.sourceName(group) .. " · " .. dungeon(core, place)
            end
        end
    end,
    event = function(_, key)
        return L.worldEventShort[key:match("^[^/]+")]
    end,
    class = function(_, key)
        local class, id = key:match("^(%d+)/([^/]+)")
        local guide = class and addon.ClassGuide.get(tonumber(class))
        for _, build in ipairs(guide and guide.builds or {}) do
            if tostring(build.id) == id then
                return build.name
            end
        end
    end,
    special = function(core, key)
        for _, row in ipairs(addon.SpecialQuestData) do
            if row.key == key then
                return row.item and addon.NameCatalog.itemName(core.platform, row.item)
                    or row.steps[1] and addon.NameCatalog.questName(core.platform, row.steps[1][1])
                    or row.steps[1] and row.steps[1][2]
            end
        end
    end,
    access = function(_, key)
        return L[addon.RewardAccessView.captions[key]]
    end,
    npc = function(core, key)
        local npc = core.fieldData and core.fieldData:npc(tonumber(key) or 0)
        return npc and addon.GameNames.npc(npc.name)
    end,
    zone = function(core, key)
        return addon.NameCatalog.zoneName(core.platform, tonumber(key))
    end,
    spell = function(core, key)
        local spells = core.platform.api.C_Spell
        local name = spells and core.platform:read(spells.GetSpellName, tonumber(key))
        return addon.Profile.validText(name, 160) and name
    end,
}

--- The name of a page as its tab calls it.
function Subjects.page(page)
    return L.reportPages[page] or L.navigationTabs[page] or type(L[page]) == "string" and L[page] or page
end

--- A subject for the player to read; the page when it has no name here.
function Subjects.label(core, subject, page)
    local kind, key = subject:match("^(%l+):(.+)$")
    local name = names[kind] and names[kind](core, key)
    return type(name) == "string" and name ~= "" and name or page and Subjects.page(page) or subject
end
