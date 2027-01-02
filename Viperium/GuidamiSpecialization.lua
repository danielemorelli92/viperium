local _, addon = ...
-- The specialization chosen on the page comes before the ranks in Guidami: its
-- step of now as the window shows it (GuidamiFrame.present). While that step
-- waits for a level or a rank, and once it is learned, the profession goes on.
local L, Names, View = addon.L, addon.GameNames, addon.RewardRecipeMaterialsView
local Spec = addon.Specializations
local itemLabel = View.ui.itemLabel
local display = addon.Widgets.display

-- Who to talk to and where, then what the quest wants first or still lacks.
local function questStep(state, step)
    local lead, labels = step.lead, L.guidamiFacts
    local place = lead.place
    if place then
        state.map = { map = place.map, x = place.x, y = place.y, label = lead.npc, quest = lead.id }
        state.action = "next"
    end
    state.facts = {
        lead.stage ~= "active" and lead.npc and {
            lead.stage == "ready" and labels.taker or labels.giver,
            lead.npc,
        } or nil,
    }
    state.facts[#state.facts + 1] = lead.where and { labels.zone, lead.where }
    state.facts[#state.facts + 1] = lead.first
    state.facts[#state.facts + 1] = lead.left
    state.facts[#state.facts + 1] = step.extra and Names.prose(step.extra) or nil
end

-- Who gives a recipe, as the rows of the window.
local function giver(source)
    local labels = L.guidamiFacts
    local label = labels[source.kind]
    if not label or not source.name or source.rank then
        return { addon.RecipeSources.fact(source) }
    end
    return {
        { label, display(Names.npc(source.name, source.kind == "drop")) },
        source.place and source.place ~= "" and { labels.zone, display(source.place) } or nil,
    }
end

-- The pieces to make with what they take, or where the recipe is learned.
local function craftStep(self, state, step, skill)
    local craft = step.craft
    local name = itemLabel(self.core.platform, step.item)
    if craft.unread then
        state.goal, state.openProfession = nil, true
        state.title = L.farmReadProfession:format(display(L.professionNames[skill.id]))
        state.facts = {}
        return
    elseif not craft.ready then
        state.goal = nil
        state.title = L.professionNext.learn:format(name)
        state.facts = craft.source and giver(craft.source)
            or { step.source and Names.prose(step.source) or nil }
        return
    end
    state.action, state.recipe, state.openProfession = "craft", craft.spell, true
    state.title = L.professionStepTitles.craft:format(craft.missing, name)
    state.linesTitle = L.guidamiMaterials
    -- The rows of the materials say it all.
    state.facts = {}
    for id, each in craft.materials:gmatch("(%d+)x(%d+)") do
        id = tonumber(id)
        state.lines[#state.lines + 1] = {
            id = id,
            name = itemLabel(self.core.platform, id),
            have = addon.PieceCosts.held(self.core, id),
            need = each * craft.missing,
        }
    end
end

-- The place of a step that is no quest: a merchant, a trainer, all the places of
-- an enemy.
local function placeStep(self, state, step)
    local action = step.actions[1]
    local name, target = action and action[1], action and action[2]
    if name == "place" then
        state.map = { map = target.map, x = target.x, y = target.y, label = target.label }
    elseif name == "spots" then
        local zone = addon.ItemSources.places(target)[1]
        local point = zone and addon.ItemSources.crowded(zone.points)
        if point then
            state.action = "gather"
            state.map = {
                map = zone.map,
                x = point[1] * 100,
                y = point[2] * 100,
                label = target.name and itemLabel(self.core.platform, step.item) or nil,
                spots = target.spots,
            }
        end
    elseif name == "gather" then
        state.action, state.gather, state.map = "gather", target, { map = target.map }
    end
end

--- The step of the specialization followed in a profession, nil when the ranks
--- go on.
function View:specializationState(skill)
    local guide, step, index = Spec.task(self.core, skill.id)
    if not guide then
        return nil
    end
    local state = {
        path = true,
        special = guide.key,
        action = "next",
        kind = L.specialization.guidami:format(index, guide.total),
        title = step.title,
        lines = {},
        left = 1,
        item = step.item,
        goal = step.need,
    }
    if step.lead then
        questStep(state, step)
    else
        placeStep(self, state, step)
        if step.craft then
            craftStep(self, state, step, skill)
        end
        if not state.facts and step.meta then
            local map = state.gather and state.gather.map
            local zone = map and addon.NameCatalog.zoneName(self.core.platform, map)
            state.facts = { Names.prose(step.meta) }
            if zone then
                table.insert(state.facts, 1, { L.guidamiFacts.zone, display(zone) })
            end
        end
    end
    for after = index + 1, guide.total do
        local following = guide.steps[after]
        if following.state ~= "done" then
            state.next = { title = following.title, item = following.item }
            break
        end
    end
    return self:finishState(state, skill)
end

--- The name of the specialization Guidami leads through before the ranks of the
--- profession on the page.
function View:guidedSpecial()
    local state = self.farmingEnabled and self.guidedRow and self.guidamiState
    if state and state.special and self.guidedRow.id == self.selectedSkill then
        return Spec.name(addon.SpecializationData.paths[state.special])
    end
end

--- What Guidami follows: the specialization when there is something to do for
--- it, else `state`, the step of the ranks, kept for when it changes.
function View:chooseGuided(state, skill)
    self.rankState, self.guidedRow, self.specializationDue = state, skill, nil
    self.guidamiState = state
    if not skill then
        return
    end
    -- A fault here must not take away the guide of the ranks.
    local ok, special = pcall(self.specializationState, self, skill)
    if ok then
        self.guidamiState = special or state
    else
        addon.fault(special)
    end
end

--- A quest, or something in the bags, has changed: the step of the
--- specialization is read again, without planning the profession anew. Returns
--- whether the window has to be drawn again.
function View:renewSpecialization()
    if not self.specializationDue then
        return false
    end
    self.specializationDue = nil
    if not self.guidedRow then
        return false
    end
    local before = self.guidamiState and self.guidamiState.special
    self:chooseGuided(self.rankState, self.guidedRow)
    local now = self.guidamiState and self.guidamiState.special
    if before and not now then
        -- Learned, or waiting for a rank: the page decides what comes next.
        self:refresh(true)
    end
    return before ~= nil or now ~= nil
end
