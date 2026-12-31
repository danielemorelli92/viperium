local _, addon = ...
-- Guides to play a class better: for each build the talents, the statistics,
-- the rotation and the mistakes. The texts are in one file per class
-- (ClassGuideDruid.lua). This file holds the rules: talent strings, the
-- comparison with the player's own talents, the value of the statistics (the
-- weights of Equipaggiamento, so the two pages always agree) and the timing
-- of the animated rotations.
local Guide = {}
addon.ClassGuide = Guide

-- The guides themselves are in ViperiumDB, one file per class.
local Content = addon.ClassGuideContent
local classes, order = Content.classes, Content.order
Guide.wanted, Guide.scenes, Guide.insignia = Content.wanted, Content.scenes, Content.insignia
-- With QuestIT, the abilities, items and places in the texts as it calls them.
-- Tables used twice are translated twice: the second time finds nothing.
addon.GameNames.translate(classes, { names = true, cover = true, icon = true, id = true })
-- The ability of each class to fear in a fight between players, with a name
-- for a client that does not answer.
Guide.threats = {
    [1] = { 21553, "Mortal Strike" },
    [2] = { 10308, "Hammer of Justice" },
    [3] = { 5116, "Concussive Shot" },
    [4] = { 8643, "Kidney Shot" },
    [5] = { 10890, "Psychic Scream" },
    [7] = { 8012, "Purge" },
    [8] = { 12826, "Polymorph" },
    [9] = { 5782, "Fear" },
    [11] = { 8983, "Bash" },
}
local firstTalentLevel = 10

--- The drawing of a situation, with its own abilities: `icons` lists { spell,
--- caption } for the spell tokens in order; those beyond the list are left out.
--- `stands` of the build is the token of "Tu" (melee, ranged, tank, healer), when
--- the drawing's own does not fit; who levels alone has no healer.
function Guide.scene(part, build)
    local base = Guide.scenes[part.draw]
    if not (part.icons or build.stands or build.below) then
        return base
    end
    if not part.scene then
        local tokens, used = {}, 0
        for _, token in ipairs(base.tokens) do
            local kind = token[1]
            if kind == "spell" and part.icons then
                used = used + 1
                local icon = part.icons[used]
                token = icon and { "spell", token[2], token[3], spell = icon[1], text = icon[2] or "" }
            elseif token.you and build.stands then
                token = { build.stands, token[2], token[3], text = token.text, color = token.color }
            elseif kind == "healer" and not token.you and build.below then
                token = nil
            end
            tokens[#tokens + 1] = token or nil
        end
        part.scene = { ground = base.ground, height = base.height, shapes = base.shapes, tokens = tokens }
    end
    return part.scene
end

function Guide.classes()
    return order
end

function Guide.get(classID)
    return classes[classID]
end

--- The guide of the build a character plays (`variant`, a model of
--- Equipaggiamento): the one for its level when there is one, otherwise the
--- final one, or the first of the class. `also` is a second model the final
--- guide serves: nobody plays Survival from afar alone at 60.
function Guide.own(classID, variant, level)
    local builds, final = classes[classID].builds, nil
    for _, build in ipairs(builds) do
        if variant and (build.model == variant or build.also == variant and level >= 60) then
            if build.below and level < build.below then
                return build
            end
            final = final or not build.below and build
        end
    end
    return final or builds[1]
end

--- The build with this id, or the first of the class.
function Guide.build(classID, id)
    local builds = classes[classID].builds
    for _, build in ipairs(builds) do
        if build.id == id then
            return build
        end
    end
    return builds[1]
end

-- The English names by spell ID, of the abilities and of the talents.
local function plainName(id)
    for classID, class in pairs(classes) do
        if class.names[id] then
            return class.names[id]
        end
        for _, tree in ipairs(addon.ClassTalents[classID]) do
            for _, talent in ipairs(tree) do
                if talent[1] == id then
                    return talent[2]
                end
            end
        end
    end
    return ""
end

--- The name and the icon of a spell or talent from the client, or the
--- English name when the client does not know it.
function Guide.spell(platform, id)
    local spells = platform.api.C_Spell
    local known = spells and platform:read(spells.GetSpellName, id)
    local name = addon.Profile.validText(known, 80) and known or plainName(id)
    return addon.Widgets.display(addon.GameNames.spell(name)),
        spells and platform:read(spells.GetSpellTexture, id) or 134400
end

-- Talents -------------------------------------------------------------------

--- Ranks by spell ID of a talent string ("050021-532-055", one part a tree).
function Guide.parse(classID, text)
    local ranks, tree = {}, 0
    for part in (text .. "-"):gmatch("(%d*)%-") do
        tree = tree + 1
        for index, talent in ipairs(addon.ClassTalents[classID][tree] or {}) do
            local rank = tonumber(part:sub(index, index)) or 0
            if rank > 0 then
                ranks[talent[1]] = rank
            end
        end
    end
    return ranks
end

--- The talent points of a character of this level.
function Guide.points(level)
    return math.max(0, math.min(51, (level or 60) - firstTalentLevel + 1))
end

--- The ranks a layout asks for at a level: a string is the final build, an
--- `order` ({ spell, ranks } pairs) spends one point a level.
function Guide.ranks(classID, layout, level)
    if layout.text then
        return Guide.parse(classID, layout.text)
    end
    local ranks, left = {}, Guide.points(level)
    for _, step in ipairs(layout.order) do
        local count = math.min(step[2], left)
        if count > 0 then
            ranks[step[1]] = (ranks[step[1]] or 0) + count
            left = left - count
        end
    end
    return ranks
end

--- The next talent an `order` takes after this level, or nil.
function Guide.nextTalent(layout, level)
    local left = Guide.points(level)
    for _, step in ipairs(layout.order or {}) do
        left = left - step[2]
        if left < 0 then
            return step[1]
        end
    end
end

--- Compares the player's ranks with those of the guide: points in the right
--- place, still to spend and spent elsewhere.
function Guide.compare(target, own)
    local right, missing, elsewhere = 0, 0, 0
    for spell, rank in pairs(target) do
        local has = own[spell] or 0
        right = right + math.min(rank, has)
        missing = missing + math.max(0, rank - has)
    end
    for spell, rank in pairs(own) do
        elsewhere = elsewhere + math.max(0, rank - (target[spell] or 0))
    end
    return right, missing, elsewhere
end

-- Statistics ----------------------------------------------------------------

-- Worth a line of their own on items; the others are parts of these.
local shownStats = {
    "strength",
    "agility",
    "stamina",
    "intellect",
    "spirit",
    "attackPower",
    "spellPower",
    "healing",
    "hit",
    "expertise",
    "crit",
    "haste",
    "defense",
    "dodge",
    "parry",
    "blockRating",
    "blockValue",
    "mana",
    "armor",
}

-- Statistics of Forever that few items have, of 7,901 (WoWSims Forever,
-- 2026-12-31): expertise 72, block rating 28, parry 23, haste 12. They come last,
-- whatever a point is worth: nobody can look for them.
local rare = { expertise = true, haste = true, parry = true, blockRating = true }

--- What a point of each statistic is worth to a build, from the best on, as
--- a share of the best: { { stat, share, rare } }. Also the points of the best one
--- that a point of weapon damage per second is worth (nil when it counts
--- little) and the caps of hit and expertise, in percent. `model` is a build
--- of Equipaggiamento; the caps are those that matter at `level` (60).
function Guide.stats(classID, model, level)
    local context = addon.Upgrade.manualContext({ classID = classID, level = 60 }, "model:" .. model)
    local rows, weights = {}, context.weights
    for _, stat in ipairs(shownStats) do
        local percent, factor = (context.percentWeights or {})[stat], context.ratingFactors[stat]
        local weight = percent and factor and percent * factor or weights[stat] or 0
        if weight > 0 then
            rows[#rows + 1] = { stat = stat, weight = weight, place = #rows, rare = rare[stat] }
        end
    end
    table.sort(rows, function(a, b)
        if a.rare ~= b.rare then
            return b.rare == true
        elseif a.weight ~= b.weight then
            return a.weight > b.weight
        end
        return a.place < b.place
    end)
    local best = rows[1].weight
    for index = #rows, 1, -1 do
        rows[index].share = math.min(1, rows[index].weight / best)
        if rows[index].share < 0.05 then
            table.remove(rows, index)
        end
    end
    local caps = context.caps or {}
    local hitCaps, expertiseCaps = addon.Upgrade.capsAt(level)
    local weapon = (weights.weaponDps or 0) / best
    return rows,
        weapon >= 1 and weapon or nil,
        {
            kind = caps.hit and caps.hit.kind,
            hit = caps.hit and (weights.hit or 0) > 0 and hitCaps[caps.hit.kind] or nil,
            expertise = caps.expertise and (weights.expertise or 0) > 0 and expertiseCaps.dodge or nil,
        }
end

-- Rotation ------------------------------------------------------------------

-- The state just after an event: resource, points and running effects.
local function snapshot(state)
    local effects = {}
    for key, effect in pairs(state.effects) do
        effects[key] = { from = effect.from, to = effect.to, stacks = effect.stacks }
    end
    return { at = state.at, resource = state.resource, points = state.points, effects = effects }
end

--- Times the steps of a rotation. Each one is cast as soon as the global
--- cooldown, its own cooldown and the resource allow, or later when it asks
--- to: `pool` waits for that much resource, `after` for the end of an effect.
--- Returns the events in order and the length in seconds.
function Guide.timeline(rotation)
    local maximum, rate = rotation.maximum or 100, rotation.rate or 0
    local state = { at = 0, resource = rotation.start or 0, points = 0, effects = {} }
    local ready, cooldowns, events = 0, {}, {}
    local function advance(time)
        state.resource = math.min(maximum, state.resource + rate * (time - state.at))
        state.at = time
    end
    for _, step in ipairs(rotation.steps) do
        local spell = rotation.spells[step[1]]
        local cost = step.free and 0 or spell.cost or 0
        local at = math.max(ready, cooldowns[step[1]] or 0)
        local after = step.after and state.effects[step.after]
        if after then
            at = math.max(at, after.to)
        end
        local wanted, has = math.max(cost, step.pool or 0), state.resource + rate * (at - state.at)
        if wanted > math.min(maximum, has) then
            assert(rate > 0 and wanted <= maximum, step[1])
            at = at + (wanted - has) / rate
        end
        advance(at)
        local event =
            { at = at, key = step[1], spell = spell[1], note = step[2], free = step.free, phase = step.phase }
        event.had = state.resource
        state.resource = math.min(maximum, state.resource - cost + (spell.gain or 0))
        local cast = (spell.fast and state.points > 0) and spell.fast or spell.cast or 0
        -- A cast lands at its end: until then nothing else changes.
        advance(at + cast)
        event.lands = state.at
        if spell.finish then
            event.used, state.points = state.points, 0
        else
            local gained = (spell.points or 0) + (step.crit and 1 or 0)
            state.points =
                math.max(0, math.min(rotation.points and rotation.points.maximum or 0, state.points + gained))
        end
        if spell.lasts then
            local running = state.effects[step[1]]
            local stacks = running and running.to > state.at and running.stacks or 0
            state.effects[step[1]] = {
                from = state.at,
                to = state.at + spell.lasts,
                stacks = math.min(spell.stacks or 1, stacks + 1),
            }
        end
        if spell.cooldown then
            cooldowns[step[1]] = at + spell.cooldown
        end
        event.state = snapshot(state)
        events[#events + 1] = event
        -- Off the global cooldown the next one follows at once. After a cast as
        -- long as the cooldown it waits a beat: two abilities that land together
        -- would hide the first one and stop "Indietro" there.
        ready = spell.instant and math.max(ready, at + 0.5) or at + math.max(rotation.gcd, cast + 0.1)
    end
    return events, ready + 1.5
end

--- The phases of a rotation: { name, index of the first event }.
function Guide.phases(events)
    local phases = {}
    for index, event in ipairs(events) do
        if event.phase then
            phases[#phases + 1] = { name = event.phase, first = index }
        end
    end
    return phases
end

--- What the player sees at a moment: the last ability that landed (its index,
--- 0 before the first), the resource, the points and the effects.
function Guide.moment(rotation, events, time)
    local index = 0
    for position, event in ipairs(events) do
        if event.lands <= time then
            index = position
        end
    end
    local state = index > 0 and events[index].state
    local resource, since = rotation.start or 0, 0
    if state then
        resource, since = state.resource, state.at
    end
    return index,
        math.min(rotation.maximum or 100, resource + (rotation.rate or 0) * (time - since)),
        state and state.points or 0,
        state and state.effects or {}
end
