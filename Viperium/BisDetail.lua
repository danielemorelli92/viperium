local _, addon = ...
local L = addon.L
local display = addon.Widgets.display
-- What the detail of a card of Percorso BIS › Cosa fare says: every piece with
-- who leaves it and what becomes of it, every step in order, and why the
-- character goes there. Only words and buttons: BisDetailView draws them.
local Detail = {}
addon.BisDetail = Detail

local Costs, Chain = addon.PieceCosts, addon.PieceCostData.chain
local Parts, Steps = addon.WishParts, addon.ItemSteps

--- The name of a card that stays the same when the road is read again.
function Detail.key(row)
    if row.group then
        -- A piece of the chain knows a reputation too: only one row is its.
        return "errand:" .. row.group .. ":" .. (row.group == "standing" and row.standing.faction or "")
    end
    return "step:" .. row.key
end

--- The card a key stands for in a reading of the road, nil when it is over.
function Detail.find(road, key)
    for _, step in ipairs(road.steps) do
        if Detail.key(step) == key then
            return step
        end
    end
    for _, row in ipairs(road.meanwhile) do
        if row.group and Detail.key(row) == key then
            return row
        end
    end
end

-- One part of the chain: where it is among the quests, and its hand-in.
local function chainPart(part, class)
    for index, quest in ipairs(Chain.quests) do
        if quest.part == part then
            return index, display(addon.GameNames.quest(quest.byClass[class], quest.name))
        end
    end
end

-- "circa 1 volta su 7", nil when nobody measured it.
local function chance(fact)
    local data = fact.way and type(fact.way.data) == "table" and fact.way.data
    local rate = data and fact.dungeon and addon.ItemSources.dungeonChance(fact.id, data)
    local times = rate and math.max(1, math.floor(10000 / rate + 0.5))
    return times and (times > 1 and L.bis.detail.chance:format(times) or L.bis.detail.always) or nil
end

-- Who gives a piece of a place, in a whole sentence.
local function giver(core, fact)
    local D, way = L.bis.detail, fact.way
    local who = Parts.source(core, fact)
    if way and way.kind == "quest" then
        return D.byQuest:format(who)
    elseif fact.dungeon then
        local often = chance(fact)
        return (fact.npc and D.leaves:format(who) or D.trash) .. (often and ", " .. often or "") .. "."
    end
    return who
end

local function slotName(core, id)
    local slot = Steps.slot(core, id)
    return slot and L.equipmentSlots[slot] or nil
end

-- A piece of a place: { id, name, slot, lines }.
local function piece(ctx, fact)
    local core, D = ctx.core, L.bis.detail
    local id = Parts.final(fact)
    local row = { id = id, name = Parts.name(core, id), slot = slotName(core, id), lines = {} }
    local set = Costs.raidPiece(id)
    if set then
        local wants = Costs.raidWants(core, set)
        row.lines[1] = Costs.held(core, set.token.id) > 0 and D.firstHeld:format(wants.token)
            or D.take:format(wants.token) .. " " .. giver(core, fact)
        row.lines[2] = D.raidSet:format(wants.quest, wants.items, wants.where)
            .. (wants.note and " " .. wants.note .. "." or "")
        row.lines[3] = D.raidSetGive
        return row
    elseif not fact.target then
        row.lines[1] = giver(core, fact)
        return row
    end
    local cost = ctx.facts(id).cost
    row.lines[1] = D.take:format(Parts.colored(core, fact.id)) .. " " .. giver(core, fact)
    if cost then
        local index, name = chainPart(cost.part, cost.class)
        row.lines[2] = D.handIn:format(name, cost.part, index, #Chain.quests)
        row.lines[3] = D.pick:format(Parts.colored(core, id))
    end
    return row
end

local function names(core, list)
    local texts, seen = {}, {}
    for _, fact in ipairs(list) do
        local who = fact.npc and Parts.source(core, fact) or L.bis.detail.trashShort
        if who ~= "" and not seen[who] then
            seen[who], texts[#texts + 1] = true, who
        end
    end
    return Parts.listed(texts, 8)
end

local function add(list, title, meta, done, button)
    list[#list + 1] = { title = title, meta = meta, state = done and "done" or "todo", button = button }
end

-- The step of a quest to do now: how it stands, what is left and its map.
local function questStep(ctx, list, lead, ...)
    local meta = addon.joined(lead.meta, ...)
    local go = ctx.go
    local open = lead.caption and go.can and go.can("quest", lead.id)
    add(list, lead.title, meta ~= "" and meta or nil, lead.stage == "done", open and {
        lead.caption,
        function()
            go.quest(lead.id)
        end,
    } or nil)
    list[#list].note = lead.state
end

-- What the way into a dungeon asks: the level, the access, a key.
local function entrance(ctx, step, list)
    local D, gate, go = L.bis.detail, step.gate, ctx.go
    local level = ctx.road.level
    if gate.level and level then
        add(list, L.itemStepLevel:format(gate.level), L.itemStepLevelNow:format(level), level >= gate.level)
    end
    if gate.access then
        local guide = addon.Guides.of(ctx.core):read(addon.Guides.id("access", gate.access))
        local title = guide and guide.title or Parts.place(ctx.core, step)
        add(list, L.itemStepAccess:format(title), guide and guide.next or nil, false, {
            L.itemStepAccessOpen,
            function()
                go.access(gate.access)
            end,
        })
    elseif gate.need then
        local need = gate.need
        add(
            list,
            (need.own and L.wish.needOwn or L.wish.needGroup):format(need.title),
            need.own and D.needOwn or D.needGroup,
            false
        )
    end
end

local function dungeonSteps(ctx, step)
    local core, D, go = ctx.core, L.bis.detail, ctx.go
    local list, name = {}, Parts.place(core, step)
    entrance(ctx, step, list)
    local bosses, quests, first = {}, {}, nil
    for _, fact in ipairs(step.pieces) do
        local target = fact.way and fact.way.kind == "quest" and quests or bosses
        target[#target + 1] = fact
        first = first or fact.target
    end
    for _, fact in ipairs(quests) do
        add(list, D.questFirst:format(Parts.source(core, fact)), D.questWhy, false, {
            L.wish.open,
            function()
                go.piece(fact.id)
            end,
        })
    end
    local instance = addon.DungeonData.instances[step.dungeon] or {}
    local low, high = instance.level and instance.level[1], instance.level and instance.level[2]
    local levels = low and high and L.itemStepLevels:format(low, high) .. ". " or ""
    add(
        list,
        (step.raid and L.itemStepRaid or L.itemStepGroup):format(name),
        levels .. (step.raid and D.raidGroup or D.group),
        false,
        go.can
                and not step.raid
                and go.can("group", step.dungeon)
                and {
                    L.wish.group,
                    function()
                        go.group(step.dungeon)
                    end,
                }
            or nil
    )
    if addon.DungeonEntrance.data(step.dungeon) then
        add(list, D.enter:format(name), D.enterHow, false, {
            L.wish.enter,
            function()
                go.enter(step.dungeon)
            end,
        })
    end
    if bosses[1] then
        add(list, L.itemStepDefeat:format(names(core, bosses)), step.raid and D.retryRaid or D.retry, false, {
            step.raid and L.wish.raidGuide or L.itemStepDungeonOpen,
            function()
                (step.raid and go.guide or go.dungeon)(step.dungeon)
            end,
        })
    end
    if first then
        local own, asks = ctx.road.level, Chain.level
        if own and own < asks then
            add(list, L.itemStepLevel:format(asks), L.itemStepLevelNow:format(own), false)
        end
        local chain = Detail.find(ctx.road, "errand:chain:")
        local state = chain and chain.cost.state
        add(
            list,
            D.toMokvar,
            state
                and state.quest
                and D.toMokvarNow:format(
                    display(addon.GameNames.quest(state.id, state.quest.name)),
                    state.index,
                    state.total
                ),
            false,
            chain
                    and {
                        D.openChain,
                        function()
                            go.detail("errand:chain:")
                        end,
                    }
                or nil
        )
    end
    return list
end

-- The steps of pieces that have nothing in common but the place or the way.
local function pieceSteps(ctx, pieces, describe)
    local list = {}
    for _, fact in ipairs(pieces) do
        local id = Parts.final(fact)
        local guide = Steps.read(ctx.core, id)
        local meta = describe and describe(fact)
        if not meta and guide.next then
            meta = guide.next.title .. (guide.next.meta and ". " .. guide.next.meta or "")
        end
        add(list, Parts.name(ctx.core, id), meta, guide.finished, {
            L.wish.open,
            function()
                ctx.go.piece(id)
            end,
        })
    end
    return list
end

local function realsNote(ctx, step)
    local D, reals = L.bis.detail, Detail.find(ctx.road, "errand:reals:")
    if not step.reals or not reals then
        return nil
    end
    return { L.bis.reals, D.realsWhy:format(step.reals, reals.have, reals.need, reals.missing) }
end

local function placeNotes(ctx, step)
    local core, D, notes = ctx.core, L.bis.detail, {}
    local function note(title, text)
        notes[#notes + 1] = { title, text }
    end
    for _, fact in ipairs(step.pieces) do
        if fact.target then
            note(D.setTitle, D.setWhy)
            break
        end
    end
    if step.opens then
        local place = Parts.place(core, { dungeon = step.opens })
        note(L.bis.opens:format(place), D.opensWhy:format(place))
    end
    if step.quest then
        local row = Detail.find(ctx.road, "errand:chain:")
        local state = row and row.cost.state
        if state and state.quest then
            local name = display(addon.GameNames.quest(state.id, state.quest.name))
            note(L.bis.chainHere:format(name), L.pieceChainNeeds[state.index])
        end
    end
    notes[#notes + 1] = realsNote(ctx, step)
    if step.raises then
        local list = {}
        for index, name in ipairs(step.raises) do
            list[index] = display(name)
        end
        note(L.bis.raises:format(Parts.listed(list)), D.raisesWhy)
    end
    local seekers = step.dungeon and core.wishes:seekersIn(step.dungeon) or {}
    if #seekers > 0 then
        local lines = {}
        for index, row in ipairs(Parts.seekerLines(core, seekers)) do
            lines[index] = row[1] .. ": " .. row[2]
        end
        note(Parts.seeking(#seekers), table.concat(lines, "\n"))
    end
    if step.effort then
        note(L.equipmentEffort[step.effort], step.raid and D.raidEffort or L.equipmentEffortHint[step.effort])
    end
    return notes
end

-- A level to reach: how, and what waits for it.
local function climb(ctx, step)
    local D, data = L.bis.detail, {}
    data.title, data.meta = Parts.place(ctx.core, step), L.itemStepLevelNow:format(step.from)
    data.subject, data.pieces, data.steps, data.notes = Parts.subject(step), {}, {}, {}
    add(data.steps, D.climbQuests, D.climbQuestsHow, false, { L.bis.toQuests, ctx.go.experience })
    add(data.steps, L.itemStepLevel:format(step.climb), data.meta, false)
    for index, open in ipairs(step.unlocks) do
        local enters, handIn = open.gate.level or 0, false
        for _, fact in ipairs(open.pieces) do
            handIn = handIn or fact.target ~= nil
        end
        local text = enters > step.from and D.climbPlace:format(enters, Parts.gives(open, true))
            or (handIn and D.climbHandIn or D.climbOther):format(open.ready, Parts.gives(open, true))
        data.notes[index] = { Parts.place(ctx.core, open), text }
    end
    return data
end

local function place(ctx, step)
    if step.climb then
        return climb(ctx, step)
    end
    local data = {
        title = Parts.place(ctx.core, step),
        meta = Parts.gives(step, true),
        subject = Parts.subject(step),
        piecesTitle = L.bis.detail.pieces,
        pieces = {},
        notes = placeNotes(ctx, step),
    }
    for index, fact in ipairs(step.pieces) do
        data.pieces[index] = piece(ctx, fact)
    end
    data.steps = step.dungeon and dungeonSteps(ctx, step) or pieceSteps(ctx, step.pieces)
    return data
end

local errands = {}

function errands.chain(ctx, row, data)
    local core, D = ctx.core, L.bis.detail
    local state = row.cost.state
    data.title = L.bis.set
    data.meta =
        D.chainAt:format(math.min(4, state.part + 1), 4, math.min(state.index, state.total), state.total)
    data.subject = { file = addon.Art.picture("GuildFire") }
    local pieces = {}
    for index, fact in ipairs(row.pieces) do
        pieces[index] = fact
    end
    table.sort(pieces, function(a, b)
        return a.cost.part < b.cost.part or a.cost.part == b.cost.part and a.id < b.id
    end)
    data.stepsFirst = true
    for index, fact in ipairs(pieces) do
        local cost = fact.cost
        local first = ctx.facts(cost.first)
        local from = Parts.colored(core, cost.first)
        local lines = {}
        if cost.passed then
            lines[1] = L.itemStepChainOther .. "."
        elseif cost.firstHeld then
            lines[1] = D.firstHeld:format(from)
        else
            local where = first.dungeon and Parts.place(core, first)
            lines[1] = D.take:format(from) .. " " .. giver(core, first)
            lines[2] = where and D.firstWhere:format(where) or nil
        end
        if not cost.passed then
            local at, name = chainPart(cost.part, cost.class)
            lines[#lines + 1] = D.handIn:format(name, cost.part, at, #Chain.quests)
        end
        data.pieces[index] =
            { id = fact.id, name = Parts.name(core, fact.id), slot = slotName(core, fact.id), lines = lines }
    end
    for index, quest in ipairs(Chain.quests) do
        if index == state.index then
            local lead = addon.QuestLead.read(core.platform, state.id, quest.name)
            questStep(ctx, data.steps, lead, L.pieceChainNeeds[index])
        else
            local id = quest.ids and quest.ids[1] or quest.byClass[row.cost.class]
            add(
                data.steps,
                display(addon.GameNames.quest(id, quest.name)),
                index > state.index and L.pieceChainNeeds[index] or nil,
                index < state.index
            )
        end
    end
    data.notes[1] = { D.setTitle, L.itemGuideKinds.chain }
    data.notes[2] = { D.standingTitle:format(Chain.factionName), D.standingWhy }
    data.notes[3] = { D.moneyTitle, D.moneyWhy }
end

function errands.reals(ctx, row, data)
    local core, D, go, Reals = ctx.core, L.bis.detail, ctx.go, addon.PieceCostData.reals
    data.title = L.bis.reals
    data.meta = D.realsHave:format(row.have, row.need, row.missing)
    data.subject = { file = addon.Art.picture("GuildFire") }
    for index, fact in ipairs(row.pieces) do
        data.pieces[index] = {
            id = fact.id,
            name = Parts.name(core, fact.id),
            slot = slotName(core, fact.id),
            lines = { D.realsPrice:format(fact.cost.price) },
        }
    end
    questStep(
        ctx,
        data.steps,
        addon.QuestLead.read(core.platform, Reals.quest, Reals.questName),
        L.itemStepRealsQuest
    )
    add(data.steps, L.itemStepReals:format(row.need), D.realsCollect, row.missing == 0)
    add(data.steps, L.itemStepBuy:format("Pix Xizzix"), D.realsBuy, false, {
        L.wish.open,
        function()
            go.piece(row.pieces[1].id)
        end,
    })
    local lines = {}
    for index, key in ipairs(Costs.richest()) do
        local name = display(addon.DungeonCatalogue.name(core.platform, key) or "")
        lines[index] = D.realsIn:format(name, Costs.realsIn(key))
    end
    data.notes[1] = { D.realsWhere, table.concat(lines, "\n") }
    data.notes[2] = { D.goodToKnow, L.itemGuideKinds.reals }
end

function errands.standing(ctx, row, data)
    local core, D, go = ctx.core, L.bis.detail, ctx.go
    local standing, Advice = row.standing, addon.HomeAdvice
    local name = display(standing.name or "")
    data.title = name
    data.meta = D.standingAt:format(
        Advice.standingName(standing.now) or "",
        Advice.standingName(standing.rank) or "",
        Advice.number(standing.missing)
    )
    local file = addon.Art.reputationFile(standing.faction)
    data.subject = { file = file or addon.Art.picture("GuildFire") }
    for index, fact in ipairs(row.pieces) do
        data.pieces[index] = {
            id = fact.id,
            name = Parts.name(core, fact.id),
            slot = slotName(core, fact.id),
            lines = { row.chain and D.standingChain or D.standingPiece },
        }
    end
    local texts, open = L.reputationJourney[standing.faction], nil
    if go.can and go.can("reputation", standing.faction) then
        open = {
            L.itemStepReputation,
            function()
                go.reputation(standing.faction)
            end,
        }
    end
    for _, status in ipairs(texts and addon.ReputationGuide.read(core) or {}) do
        if status.faction.id == standing.faction then
            for _, phase in ipairs(addon.ReputationJourney.phases(status)) do
                local text = texts.phases[phase.index]
                if text and phase.phase.from < standing.rank then
                    add(data.steps, display(text[1]), display(text[2]), phase.state == "done", open)
                end
            end
        end
    end
    if #data.steps == 0 then
        add(
            data.steps,
            L.itemStepStanding:format(Advice.standingName(standing.rank) or "", name),
            nil,
            false,
            open
        )
    end
    for index, source in ipairs(texts and texts.sources or {}) do
        if index <= 6 then
            data.notes[index] = { display(source[1]), display(source[2]) }
        end
    end
end

local function together(kind, title, describe)
    errands[kind] = function(ctx, row, data)
        data.title = title
        data.meta = L.wish.pieces:format(#row.pieces)
        data.subject = { file = addon.Art.picture("GuildFire") }
        data.steps = pieceSteps(ctx, row.pieces, describe and function(fact)
            return describe(ctx, fact)
        end)
        data.notes[1] = { L.bis.detail.goodToKnow, L.itemGuideKinds[kind == "craft" and "recipe" or "world"] }
    end
end
together("market", L.bis.market)
-- Who makes it, with what: the materials the character has are counted.
together("craft", L.bis.craft, function(ctx, fact)
    local D, Sources = L.bis.detail, addon.ItemSources
    local data = fact.way and type(fact.way.data) == "table" and fact.way.data
    local craft = data and Sources.craft(ctx.core, fact.id, data)
    if not craft then
        return nil
    end
    local needs = {}
    for index, row in ipairs(Sources.materials(ctx.core, craft)) do
        needs[index] = ("%d/%d %s"):format(row.held, row.count, row.name)
    end
    local makers = Sources.makers(ctx.core, craft)
    local text = D.craftWith:format(craft.name, craft.rank)
    text = text .. " " .. (makers ~= "" and L.itemStepMakers:format(makers) .. "." or L.itemStepNoMakers)
    return text .. (needs[1] and "\n" .. D.materials:format(table.concat(needs, ", ")) or "")
end)

--- The detail of a card of the road: { title, meta, subject, piecesTitle,
--- pieces = { { id, name, slot, lines } }, steps = { { title, meta, state,
--- button } }, stepsFirst, notes = { { title, text } } }. ctx = { core, road, go, facts }.
function Detail.read(ctx, row)
    if not row.group then
        return place(ctx, row)
    end
    local data = { pieces = {}, piecesTitle = L.bis.detail.forPieces, steps = {}, notes = {} }
    errands[row.group](ctx, row, data)
    return data
end
