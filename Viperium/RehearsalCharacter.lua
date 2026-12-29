local _, addon = ...
local Cases = addon.RehearsalCases
local add, clock, me, profiles = Cases.add, Cases.clock, Cases.me, Cases.profiles

-- Rehearsals of one character: what waits on Panoramica, gathering, the first
-- professions and dungeons, Collezione and Reputazioni.

-- All that Panoramica may have on top: a raid to answer, better pieces in the
-- bags and a new version.
add("scenes", "homeWaiting", function(stage)
    local core = stage.core
    Cases.openRaid(stage, 1)
    local function piece(id)
        return { id = id, identity = "rehearsal " .. id, held = "bags" }
    end
    local swaps = { HeadSlot = piece(1), LegsSlot = piece(2) }
    stage:replace(
        core,
        "upgrades",
        setmetatable({
            core = core,
            personalRevision = 0,
            ownedSets = { active = { owner = me(stage), personalRevision = 0, swaps = swaps } },
            loadoutOwned = function() end,
        }, { __index = stage.real.upgrades })
    )
    local release = stage.real.release
    stage:replace(
        core,
        "release",
        setmetatable({
            latest = { code = release.current.code + 1, text = "99.0.0" },
        }, { __index = release })
    )
    stage:openPage("overview")
end)

-- Herbalism at the character's level, with a few places the guild found.
add("notices", "gathering", function(stage)
    local core = stage.core
    local rank = math.max(1, math.min(290, (core.groups:level() or 60) * 5))
    local profile = { professions = { values = { { id = 182, rank = rank, maximum = 300 } } } }
    core.profiles = {
        localProfile = function()
            return profile
        end,
    }
    local spots = {}
    for index = 1, 12 do
        spots[index] = { item = 2447, x = 0.35 + index % 4 * 0.03, y = 0.4 + index % 3 * 0.04, skin = false }
    end
    core.fieldData = {
        revision = "rehearsal",
        spots = function()
            return spots
        end,
    }
    stage.ui:openGathering({ skill = 182 })
end)

-- One reward per state, with the first catalogue entry of each kind.
add("scenes", "collection", function(stage)
    local rows, entries = {}, {}
    for _, entry in ipairs(addon.SpecialQuestData) do
        entries[entry.key] = entry
    end
    local function reward(key, state, step, fields)
        local entry = entries[key]
        local quest = entry.steps[step] or {}
        local row = {
            kind = "quest",
            id = quest[1],
            name = quest[2] and addon.GameNames.quest(quest[1], quest[2]),
            map = quest[3],
            x = quest[4],
            y = quest[5],
            npc = quest[6],
            state = state,
            step = step,
            special = entry,
            invented = true,
        }
        for name, value in pairs(fields or {}) do
            row[name] = value
        end
        rows[#rows + 1] = row
    end
    reward("cortelloBag", "now", 2, { worn = 6, suited = true })
    -- One to hand in far from where it was taken, one still in progress.
    local finish = addon.QuestPlaces.finish(79007)
    reward("sleepingBag", "now", 1, {
        active = true,
        ready = true,
        suited = true,
        map = finish.map,
        x = finish.x,
        y = finish.y,
    })
    reward("stopwatch", "now", 1, { active = true, suited = true })
    local progress = rows[#rows]
    local work = addon.QuestPlaces.work(progress.id) or {}
    progress.map, progress.x, progress.y, progress.npc = work.map, work.x, work.y, nil
    reward("torch", "now", 1)
    -- The quests are over, the pieces are still to be joined.
    reward("disguise", "now", 4, { held = 1, suited = true })
    reward("talisman", "later", 1)
    reward("symbols", "later", 1)
    reward("compass", "done", 5)
    reward("library", "done", 4)
    stage:setActivities({ collection = rows })
    stage:openPage("collection")
end)

-- A character that has just started: no profession, no dungeon to suggest.
local function newcomer(stage)
    local core, level = stage.core, 5
    stage:replace(core.platform.api, "UnitLevel", function()
        return level
    end)
    core.roster.members[me(stage)].level = level
    profiles(stage, function()
        return { professions = { values = {}, observedAt = clock(stage) } }
    end)
    stage:setActivities({ dungeons = {}, hasDungeons = true })
end

add("scenes", "firstProfession", function(stage)
    newcomer(stage)
    stage:openPage("rewardRecipeMaterials")
end)

add("scenes", "firstDungeon", function(stage)
    newcomer(stage)
    stage:openPage("activities")
end)

-- The panel that covers Reputazioni until everything on it has arrived.
add("scenes", "reputationsLoading", function(stage)
    stage:openPage("reputations")
    stage.window.views.reputations:reload(4)
end)
