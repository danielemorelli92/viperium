local _, addon = ...
-- What to do now for one quest, in words: how it stands (to take, in progress,
-- to hand in, done), with whom and where, and what its map button shows. The
-- pages that name a quest as a step read it here, so that they say the same;
-- the place is the one of Navigation.questPlace.
local Lead = {}
addon.QuestLead = Lead

local display = addon.Widgets.display
-- The objectives a step names before it gets too long.
local maximum = 3

local function zoneName(platform, map)
    local name = map and addon.NameCatalog.zoneName(platform, map)
    return name and display(name) or nil
end

--- The name of a quest: the client's, else the one of our data, else `name`.
function Lead.name(platform, id, name)
    local known = addon.NameCatalog.questName(platform, id)
    if not known and not name then
        local quest = addon.ItemSources.quest(id)
        name = quest and quest.name
    end
    known = known or name and addon.GameNames.quest(id, name)
    return known and display(known) or nil
end

-- What is still to do, from the journal: "Dark Iron Dwarf slain: 3/10".
local function missing(platform, id)
    local texts = {}
    for _, objective in ipairs(addon.Navigation.objectives(platform, id)) do
        if not objective.finished and type(objective.text) == "string" and objective.text ~= "" then
            if #texts == maximum then
                break
            end
            texts[#texts + 1] = display(addon.GameNames.objective(id, objective.text))
        end
    end
    return texts[1] and table.concat(texts, ", ") or nil
end

local verbs = { offer = "itemStepTake", active = "itemStepFinish", ready = "itemStepHandIn" }

--- What a place is for, for the map and the arrow: "Prendi la missione The
--- Royal Rescue" and "Prendila da Thrall". Nil without the name of the quest.
function Lead.words(platform, id, stage, place, name)
    local L = addon.L
    name = Lead.name(platform, id, name)
    local npc = place and place.npc and display(addon.GameNames.npc(place.npc))
    local detail
    if stage == "active" then
        detail = missing(platform, id)
    elseif npc then
        detail = (stage == "ready" and L.dungeonQuestHand or L.dungeonQuestTake):format(npc)
    end
    return name and L[verbs[stage or "offer"]]:format(name), detail
end

local function insideText(platform, place)
    local L = addon.L
    if place.inside == true then
        return addon.joined(zoneName(platform, place.map), L.dungeonQuestInside)
    end
    return L.dungeonQuestInsideOf:format(display(addon.DungeonCatalogue.name(platform, place.inside)))
end

--- { id, name, stage = "offer" | "active" | "ready" | "done", state (its word),
--- title, meta?, place?, caption? (of the map button, nil when it would lead
--- nowhere) }, and what `meta` is made of: first, left, npc, where. `start` is a reviewed place of who gives it. What the giver
--- still wants comes first in `meta`; `plain` leaves it out.
function Lead.read(platform, id, name, start, plain)
    local L, Navigation = addon.L, addon.Navigation
    local place, stage = Navigation.questPlace(platform, id, start, start)
    local log = platform.api.C_QuestLog
    local lead = { id = id, name = Lead.name(platform, id, name) or L.questUnnamed }
    if not stage and log and platform:read(log.IsQuestFlaggedCompleted, id) == true then
        lead.stage, lead.state, lead.title = "done", L.dungeonQuestStates.done, lead.name
        return lead
    end
    lead.stage = stage or "offer"
    lead.state = L.dungeonQuestStates[lead.stage]
    local detail
    lead.title, detail = Lead.words(platform, id, stage, place, lead.name)
    lead.place = place and place.map and place or nil
    local where = lead.place
        and (place.inside and insideText(platform, place) or zoneName(platform, place.map))
    local need = not stage and not plain and addon.QuestNeeds.read(platform, id)[1]
    local meta = addon.joined(need and L.dungeonQuestFirst:format(need.title), detail, where)
    lead.meta = meta ~= "" and meta or nil
    -- The same, one by one, for who shows them in rows.
    lead.first, lead.where = need and L.dungeonQuestFirst:format(need.title) or nil, where
    lead.left = stage == "active" and detail or nil
    lead.npc = place and place.npc and display(addon.GameNames.npc(place.npc)) or nil
    if lead.place then
        local here = place.inside and place.inside == addon.DungeonLootModel.current(platform)
        lead.caption = not here and (place.inside and L.dungeonQuestGate or L.questLeadMap[lead.stage]) or nil
    elseif stage then
        lead.caption = L.activityOpenQuest
    end
    return lead
end
