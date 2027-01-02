local _, addon = ...
local Model, Reader = addon.SignalModel, addon.SignalReader

-- What the player would get out of a group signal: quests to do or to pick
-- up in that dungeon, items that improve the character, recipes still to
-- learn. Everything is computed on the reader's own client, from the
-- recommendations it already keeps (Activities, DungeonLoot and
-- RecipeChecklist); nothing about it is sent to the guild.
local Needs = {}
Needs.__index = Needs
addon.GroupNeeds = Needs

local REFRESH = 5

function Needs.new(core)
    return setmetatable({ core = core }, Needs)
end

local roleOfScale = {
    TANK = 1,
    feralBear = 1,
    HEALER = 2,
    physical = 4,
    caster = 4,
    feralCat = 4,
    retribution = 4,
}

--- The role mask of the player's active build, 0 when it is not known yet.
function Needs.buildRoles(core)
    local member = core.roster and core.roster.members[core.character]
    local upgrades = core.upgrades
    if not member or not upgrades or type(upgrades.loadout) ~= "function" then
        return 0
    end
    local loadout = upgrades:loadout(member)
    local context = loadout and loadout.context
    return context and roleOfScale[context.scale] or 0
end

--- "Tank, Cura" for a role mask.
function Needs.roleNames(mask, separator)
    local names = {}
    for _, role in ipairs(Model.roles) do
        if Model.hasRole(mask or 0, role.bit) then
            names[#names + 1] = addon.L.calendarRoles[role.name]
        end
    end
    return table.concat(names, separator or ", ")
end

local function counted(count, one, many)
    return count == 1 and one or many:format(count)
end

--- The needs as short phrases, the strongest first. `short` keeps the bare
--- counts for a card line.
function Needs.phrases(needs, short)
    local L, parts = addon.L, {}
    local function add(count, one, many)
        if count > 0 then
            parts[#parts + 1] = counted(count, one, many)
        end
    end
    if needs.shared then
        parts[1] = L.groupNeedsShared
        return parts
    end
    add(#needs.quests, L.groupNeedsQuestOne, L.groupNeedsQuests)
    if short and #needs.quests > 0 and #needs.pickup > 0 then
        parts[1] = parts[1] .. L.groupNeedsPickupToo:format(#needs.pickup)
    else
        add(#needs.pickup, L.groupNeedsPickupOne, L.groupNeedsPickup)
    end
    if short then
        add(#needs.items, L.groupNeedsItemOneShort, L.groupNeedsItemsShort)
    else
        add(#needs.items, L.groupNeedsItemOne, L.groupNeedsItems)
    end
    add(#needs.recipes, L.groupNeedsRecipeOne, L.groupNeedsRecipes)
    return parts
end

--- "Ti serve: 2 missioni da fare, 3 oggetti migliori", or nil.
function Needs.reason(needs)
    local parts = not needs.shared and Needs.phrases(needs) or {}
    return #parts > 0 and addon.L.groupNeedsReason:format(table.concat(parts, ", ")) or nil
end

-- The recommendation row of an activity, and whether it is still being read.
local function recommendation(core, id)
    local activities = core.activities
    if not activities then
        return nil, false
    end
    local result, scanning = activities:snapshot()
    for _, row in ipairs(result and result.dungeons or {}) do
        if row.id == id then
            return row, row.lootReading == true or (row.loot and row.loot.pending) and scanning or false
        end
    end
    return nil, scanning
end

-- Missing recipes that drop in the instance. Reads only what the checklist
-- already holds; it never starts a catalogue read.
local function recipes(core, dungeonKey)
    local found = {}
    local checklist = core.recipes and core.recipes.checklist
    local instance = dungeonKey and addon.DungeonData.instances[dungeonKey]
    if not checklist or not instance then
        return found
    end
    for _, job in pairs(checklist.jobs) do
        for _, recipe in pairs(job.missing) do
            if not recipe.restricted and addon.RecipeSources.dropsIn(recipe, instance.names[1]) then
                found[#found + 1] = { id = recipe.item, name = recipe.name }
            end
        end
    end
    table.sort(found, function(a, b)
        return a.name < b.name or (a.name == b.name and a.id < b.id)
    end)
    return found
end

local function readDungeon(core, activity)
    local needs = { quests = {}, pickup = {}, items = {}, recipes = {} }
    local row, pending = recommendation(core, activity.id)
    needs.pending = pending
    if row then
        for _, quest in ipairs(row.quests) do
            needs.quests[#needs.quests + 1] = { id = quest.id, name = quest.name }
        end
        for _, quest in ipairs(row.preparation) do
            if not quest.chain and addon.QuestNeeds.met(core.platform, quest.id) then
                needs.pickup[#needs.pickup + 1] =
                    { id = quest.id, name = quest.name, npc = quest.npc, map = quest.map }
            end
        end
        for _, item in ipairs(row.loot and row.loot.useful or {}) do
            needs.items[#needs.items + 1] = item
        end
        needs.dual = row.loot and row.loot.dual
        needs.dungeonKey = row.dungeonKey
    else
        -- Outside the recommended levels only the journal can tell.
        local ids, names = Reader.dungeonQuests(core.platform, activity)
        for _, id in ipairs(ids) do
            needs.quests[#needs.quests + 1] = { id = id, name = names[id] }
        end
        needs.dungeonKey = Needs.dungeonKey(core, activity)
    end
    needs.recipes = recipes(core, needs.dungeonKey)
    local sure = 0
    for _, item in ipairs(needs.items) do
        sure = sure + (item.kind ~= "role" and 1 or 0)
    end
    needs.strong = #needs.quests + #needs.pickup + #needs.recipes + sure > 0
    needs.any = needs.strong or #needs.items > 0
    return needs
end

-- The key of an activity never changes: the names of all the dungeons are
-- compared once, not at every redraw.
local keys = {}

--- The catalogue key of a dungeon activity, for its picture and its loot.
function Needs.dungeonKey(core, activity)
    if not activity then
        return nil
    end
    if not keys[activity.id] then
        keys[activity.id] = addon.DungeonCatalogue.forActivities(core.platform, { activity })[activity.id]
    end
    return keys[activity.id]
end

local empty = { quests = {}, pickup = {}, items = {}, recipes = {} }

--- What a dungeon activity gives the player ({ id, name, ... } as read by
--- SignalReader.activity). Kept for a few seconds, so cards may ask often.
function Needs:dungeon(activity, at)
    self.byActivity = self.byActivity or {}
    local held = self.byActivity[activity.id]
    if
        held
        and held.character == self.core.character
        and at >= held.at
        and at < held.at + (held.needs.pending and 1 or REFRESH)
    then
        return held.needs
    end
    local needs = readDungeon(self.core, activity)
    self.byActivity[activity.id] = { at = at, needs = needs, character = self.core.character }
    return needs
end

--- What a published signal gives the player: { quests, pickup, items,
--- recipes, strong, any, pending, shared }.
function Needs:of(row, at)
    if row.kind == "dungeon" then
        local activity = Reader.activity(self.core.platform, row.activity)
            or { id = row.activity, name = row.activityName }
        return self:dungeon(activity, at)
    elseif row.kind == "help" then
        local context = self.core.groups:questContext(at)
        local shared = context.quests[row.quests[1]] == true
        return {
            quests = {},
            pickup = {},
            items = {},
            recipes = {},
            shared = shared or nil,
            strong = shared,
            any = shared,
        }
    end
    return empty
end

--- The quests of the signal the player also has in the journal, by ID.
function Needs:common(row, at)
    local context, found = self.core.groups:questContext(at), {}
    for _, id in ipairs(row.quests) do
        found[id] = context.quests[id] or nil
    end
    return found
end
