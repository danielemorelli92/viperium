local _, addon = ...
local Watch = {}
addon.DataWatch = Watch

-- What a member's client meets while playing and the published data can be
-- compared with: the loot of bosses and the reputation a quest gives. Only a
-- difference becomes a report (DataReports); what agrees leaves no trace.
--
-- A boss is known by the creature of the loot window, readable also in
-- instances, or by the encounter of the client's loot history when the loot
-- is rolled for. Chat, unit names and creature IDs of the living are hidden
-- there, so nothing else is used.

-- Reputation: seconds after the quest is handed in before the standing is
-- read, and how much more than published a race or an event can give.
Watch.settle, Watch.bonus = 3, 1.2
-- The game gives less for a quest this many levels below the character.
Watch.low = 5
-- An item the data gives to bosses of this many dungeons falls from most
-- bosses of its level: one more that drops it is no news.
Watch.common = 3

-- creature -> { name, items = { [item] = true }, dungeons = { [key] = true } }
-- and item -> creatures.
-- and creature -> those of the same fight, whose loot the client may give to
-- either, and item -> how many dungeons have it.
local bosses, droppedBy, partners, dungeons

local function build()
    local catalogue = addon.DungeonCatalogue
    bosses, droppedBy, partners, dungeons = {}, {}, {}, {}
    for _, creatures in pairs(addon.EncounterData) do
        for _, creature in ipairs(creatures) do
            partners[creature] = creatures
        end
    end
    for _, dungeon in ipairs(catalogue.journal()) do
        local list, here = catalogue.lootGroups(dungeon.key), {}
        for _, group in ipairs(list and list.groups or {}) do
            if group.kind == "boss" then
                local boss = bosses[group.id] or { name = group.name, items = {}, dungeons = {} }
                bosses[group.id] = boss
                boss.dungeons[dungeon.key] = true
                for _, item in ipairs(group.items) do
                    if not here[item] then
                        here[item] = true
                        dungeons[item] = (dungeons[item] or 0) + 1
                    end
                    if not boss.items[item] then
                        boss.items[item] = true
                        droppedBy[item] = droppedBy[item] or {}
                        table.insert(droppedBy[item], group.id)
                    end
                end
            end
        end
    end
end

function Watch.boss(creature)
    if not bosses then
        build()
    end
    return bosses[creature]
end

--- The creatures with this item in the published data.
function Watch.droppedBy(item)
    if not bosses then
        build()
    end
    return droppedBy[item] or {}
end

--- Whether the published data gives the item to one of the creatures or of
--- those who fight with them, to a chest or to every enemy of their dungeon, or
--- to bosses everywhere. nil when none of them is a boss.
function Watch.drops(creatures, item)
    local known
    for _, creature in ipairs(creatures) do
        local boss = Watch.boss(creature)
        if boss then
            known = known or false
            if (dungeons[item] or 0) >= Watch.common then
                return true
            end
            for _, other in ipairs(partners[creature] or { creature }) do
                local partner = bosses[other]
                if partner and partner.items[item] then
                    return true
                end
            end
            for key in pairs(boss.dungeons) do
                for _, group in ipairs(addon.DungeonCatalogue.sources(key, item)) do
                    if group.kind ~= "boss" then
                        return true
                    end
                end
            end
        end
    end
    return known
end

-- An item no boss has in the data tells something only when it is a boss's:
-- rare or better and bound when picked up. The others fall anywhere.
local function special(platform, item)
    local items = platform.api.C_Item
    if not items or type(items.GetItemInfo) ~= "function" then
        return false
    end
    local values = { pcall(items.GetItemInfo, item) }
    local quality, class, bound =
        platform:plain(values[4]), platform:plain(values[13]), platform:plain(values[15])
    return values[1] and addon.isInteger(quality, 3, 5) and bound == 1 and class ~= 12
end

local function loot(reports, creatures, item)
    local core = reports.core
    if not addon.Profile.id(item) or Watch.drops(creatures, item) ~= false then
        return
    end
    if #Watch.droppedBy(item) == 0 and not special(core.platform, item) then
        return
    end
    local creature
    for _, id in ipairs(creatures) do
        creature = creature or Watch.boss(id) and id
    end
    reports:file({
        kind = "loot",
        subject = "item:" .. item,
        npc = creature,
        text = Watch.boss(creature).name,
    })
end

--- LOOT_OPENED: the window of a boss's body.
function Watch.window(reports, fromItem)
    local core = reports.core
    local platform = core.platform
    local api = platform.api
    if fromItem ~= false or not core:ready() or platform:read(api.IsInInstance) ~= true then
        return
    end
    local slots = platform:read(api.GetNumLootItems)
    if not addon.isInteger(slots, 1, 24) then
        return
    end
    for slot = 1, slots do
        local source = addon.GatheringSource.read(platform, slot)
        if source and source.kind == "Creature" and Watch.boss(source.entry) then
            loot(reports, { source.entry }, (addon.Order.item(platform:read(api.GetLootSlotLink, slot))))
        end
    end
end

--- ENCOUNTER_LOOT_RECEIVED and LOOT_HISTORY_UPDATE_DROP: an item of a fight
--- the client names by its encounter.
function Watch.encounter(reports, encounter, item)
    local core = reports.core
    encounter, item = core.platform:plain(encounter), core.platform:plain(item)
    local creatures = type(encounter) == "number" and addon.EncounterData[encounter]
    if creatures and core:ready() then
        loot(reports, creatures, item)
    end
end

function Watch.rolled(reports, encounter, key)
    local platform = reports.core.platform
    local api = platform.api.C_LootHistory
    encounter, key = platform:plain(encounter), platform:plain(key)
    if not api or type(key) ~= "number" or not addon.EncounterData[encounter or 0] then
        return
    end
    local drop = platform:read(api.GetSortedInfoForDrop, encounter, key)
    local link = type(drop) == "table" and platform:plain(drop.itemHyperlink)
    Watch.encounter(reports, encounter, (addon.Order.item(link)))
end

-- Reputation ----------------------------------------------------------------

local gains

--- quest -> { [faction] = its published quest }.
function Watch.gains(id)
    if not gains then
        gains = {}
        for faction, journey in pairs(addon.ReputationJourney.all) do
            for _, quest in ipairs(journey.quests or {}) do
                if quest.id and quest.gain then
                    gains[quest.id] = gains[quest.id] or {}
                    gains[quest.id][faction] = quest
                end
            end
        end
    end
    return gains[id]
end

--- Whether the points earned agree with the published ones.
function Watch.agrees(gain, amount, tooLow)
    return amount >= gain - 1 and amount <= gain * Watch.bonus + 1 or tooLow and amount < gain or false
end

local function standings(platform, quest)
    local result = {}
    for faction in pairs(Watch.gains(quest)) do
        result[faction] = addon.ReputationReader.faction(platform, faction, 0)
    end
    return result
end

--- QUEST_COMPLETE: the standings before the quest is handed in.
function Watch.finishing(reports)
    local core = reports.core
    local id = core.platform:read(core.platform.api.GetQuestID)
    reports.finishing = nil
    if addon.Profile.id(id) and core:ready() and Watch.gains(id) then
        reports.finishing = { quest = id, before = standings(core.platform, id) }
    end
end

--- QUEST_TURNED_IN. Two quests handed in together cannot be told apart.
function Watch.finished(reports, id)
    local core, finishing = reports.core, reports.finishing
    reports.finishing = nil
    if reports.earning then
        reports.earning.mixed = true
    elseif finishing and finishing.quest == id then
        finishing.at = core.platform:time() + Watch.settle
        reports.earning = finishing
    end
end

--- Compares the last quest handed in once the game has given the points.
function Watch.tick(reports, now)
    local earning = reports.earning
    if not earning or now < earning.at then
        return
    end
    reports.earning = nil
    local core = reports.core
    if earning.mixed or not core:ready() then
        return
    end
    local after = standings(core.platform, earning.quest)
    local level = core.platform:read(core.platform.api.UnitLevel, "player")
    for faction, quest in pairs(Watch.gains(earning.quest)) do
        local old, new = earning.before[faction], after[faction]
        local amount = old and new and new.standing - old.standing
        -- At the top the game gives only what is left.
        if addon.isInteger(amount, 0, 100000) and new.rank < 8 and type(level) == "number" then
            local tooLow = level > (quest.level or 1) + Watch.low
            if not Watch.agrees(quest.gain, amount, tooLow) then
                reports:file({
                    kind = "gain",
                    subject = "quest:" .. earning.quest,
                    npc = faction,
                    amount = amount,
                    text = new.name,
                })
            end
        end
    end
end
