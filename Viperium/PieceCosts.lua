local _, addon = ...
-- What a piece asks for besides money (PieceCostData): the chain of quests of
-- the second dungeon set, the Tarnished Undermine Real, the points of a
-- reputation, the item a quest wants. It only reads the client and answers for
-- a few seconds with what it read.
local Costs = {}
addon.PieceCosts = Costs

local Data = addon.PieceCostData
-- Seconds an answer about the character is kept: a list asks for many pieces.
Costs.keep = 3

local prices, setPieces
local function price(id)
    if not prices then
        prices = {}
        for amount, items in pairs(Data.reals.prices) do
            for _, item in ipairs(items) do
                prices[item] = amount
            end
        end
    end
    return prices[id]
end

-- { slot, class, part, first } of a piece of the second set: its slot and its
-- class are those of the catalogue.
local function setPiece(id)
    if not setPieces then
        setPieces = {}
        local code = "v" .. Data.chain.npc .. "@"
        for index, slot in ipairs(Data.chain.slots) do
            for _, row in ipairs(addon.WorldGear.list((slot:gsub("Slot$", "")))) do
                local class = tonumber(row.classes, 16)
                local first = Data.chain.first[class]
                if first and row.sources:find(code, 1, true) then
                    setPieces[row.id] =
                        { slot = slot, class = class, part = Data.chain.parts[slot], first = first[index] }
                end
            end
        end
    end
    return setPieces[id]
end

local GROUPS = { "Warden", "Sentinel", "Harbinger" }
local raidPieces, raidTokens
local function readSets()
    if raidPieces then
        return
    end
    local Sets = Data.raidSets
    raidPieces, raidTokens = {}, {}
    for _, part in ipairs(Sets.parts) do
        for group, id in ipairs(part.tokens) do
            raidTokens[id] = {
                part = part,
                token = { id = id, name = part.token:format(GROUPS[group]) },
                quest = part.quests[group],
                classes = {},
            }
        end
        for class, group in pairs(Sets.groups) do
            raidTokens[part.tokens[group]].classes[class] = true
        end
        for _, row in ipairs(addon.WorldGear.list(part.slot)) do
            -- The other pieces of the same bosses are for every class.
            local group = row.sources == part.code and Sets.groups[tonumber(row.classes, 16)]
            raidPieces[row.id] = group and raidTokens[part.tokens[group]] or nil
        end
    end
end

--- What a piece of the sets of the raids asks for: { part (PieceCostData.raidSets),
--- token = { id, name }, quest, classes = { [classID] = true } }, nil for any other
--- piece.
function Costs.raidPiece(id)
    readSets()
    return raidPieces[id]
end

--- The same from what the boss leaves, the corrupted piece of three classes.
function Costs.raidToken(id)
    readSets()
    return raidTokens[id]
end

--- The same in words: { token, items, where, quest, note }.
function Costs.raidWants(core, set)
    local platform, display = core.platform, addon.Widgets.display
    local function name(id, fallback)
        return display(addon.NameCatalog.itemName(platform, id) or fallback)
    end
    local names, places, seen, note = {}, {}, {}, nil
    for index, item in ipairs(set.part.items) do
        names[index] = name(item.id, item.name)
        note = note or addon.L.pieceNotes[item.note]
        if not seen[item.dungeon] then
            seen[item.dungeon] = true
            places[#places + 1] = display(addon.DungeonCatalogue.name(platform, item.dungeon) or "")
        end
    end
    return {
        token = name(set.token.id, set.token.name),
        items = table.concat(names, ", "),
        where = table.concat(places, ", "),
        quest = display(addon.GameNames.quest(set.quest, set.part.quest)),
        note = note,
    }
end

local kept = {}
local function cached(core, key, read)
    local now = core.platform:read(core.platform.api.GetTime)
    local known = kept[key]
    if now and known and known.core == core and now >= known.at and now - known.at < Costs.keep then
        return known.value
    end
    local value = read()
    kept[key] = now and { core = core, at = now, value = value } or nil
    return value
end

--- How many of an item the character has, the bank included.
function Costs.held(core, id)
    local platform = core.platform
    local api = platform.api
    local count = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    local held = count and platform:read(count, id, true)
    return addon.isInteger(held, 0, 10000000) and held or 0
end

--- Whether the player has finished a quest.
function Costs.finished(core, id)
    local log = core.platform.api.C_QuestLog
    return log ~= nil and core.platform:read(log.IsQuestFlaggedCompleted, id) == true
end

--- How far the way of a piece of the sets of the raids is: "boss" until the
--- character has what he leaves, "dungeon" and the first `item` still missing,
--- "hand" with everything in the bags, "done" once the quest is over.
function Costs.raidStage(core, set)
    if Costs.finished(core, set.quest) then
        return "done"
    elseif Costs.held(core, set.token.id) == 0 then
        return "boss"
    end
    for _, item in ipairs(set.part.items) do
        if Costs.held(core, item.id) == 0 then
            return "dungeon", item
        end
    end
    return "hand"
end

--- Where to go now for such a piece, as a source of the lists; nil once the
--- quest is over, as for the other quests.
function Costs.raidSource(core, id, set)
    local stage, item = Costs.raidStage(core, set)
    local boss = addon.RewardEquipmentReader.bossSource
    if stage == "boss" then
        return boss(set.part.raid, set.part.boss)
    elseif stage == "dungeon" then
        return boss(item.dungeon, item.boss)
    elseif stage == "hand" then
        return {
            key = ("quest:%d:%d"):format(set.quest, id),
            kind = "quest",
            state = "unknown",
            letter = "q",
            number = set.quest,
            questID = set.quest,
            name = set.part.quest,
        }
    end
end

--- How much of a currency the character has, nil when the client does not say.
function Costs.purse(platform, currency)
    local api = platform.api.C_CurrencyInfo
    local info = api and platform:read(api.GetCurrencyInfo, currency)
    local amount = type(info) == "table" and platform:plain(info.quantity)
    return addon.isInteger(amount, 0, 10000000) and amount or nil
end

--- The Tarnished Undermine Real of the character, nil when nothing says it.
function Costs.wallet(core)
    return cached(core, "reals", function()
        local amount = Costs.purse(core.platform, Data.reals.currency)
        if amount then
            return amount
        end
        local held = Costs.held(core, Data.reals.item)
        return held > 0 and held or nil
    end)
end

local function idsOf(quest, class)
    return quest.ids or { quest.byClass[class] }
end

--- How far the chain is for a class: { index, total, quest, id, active, part,
--- over }. `quest` is the one to do now, `part` the last one handed in.
function Costs.chain(core, class)
    return cached(core, "chain" .. class, function()
        local chain, log = Data.chain, core.platform.api.C_QuestLog
        local state = { index = 1, total = #chain.quests, part = 0 }
        for index = #chain.quests, 1, -1 do
            local passed, active
            for _, id in ipairs(idsOf(chain.quests[index], class)) do
                passed = passed or Costs.finished(core, id)
                active = active or log and core.platform:read(log.IsOnQuest, id) == true and id or nil
            end
            -- What comes after says that the ones before are done.
            if passed or active then
                state.index = passed and index + 1 or index
                state.active = active
                break
            end
        end
        for index = 1, state.index - 1 do
            state.part = chain.quests[index].part or state.part
        end
        state.quest = chain.quests[state.index]
        state.over = state.quest == nil
        state.id = state.active or state.quest and idsOf(state.quest, class)[1]
        return state
    end)
end

--- What a merchant asks for besides money; nil when money is enough. Either
--- { kind = "reals", price, have, missing, ready } or { kind = "chain", part,
--- first, firstHeld, passed (its part is handed in), state, turnIn (it can be
--- handed in now), ready }.
function Costs.read(core, id, source)
    if type(source) ~= "table" or source.letter ~= "v" then
        return nil
    elseif source.number == Data.reals.npc and price(id) then
        local have = Costs.wallet(core)
        local missing = math.max(0, price(id) - (have or 0))
        return { kind = "reals", price = price(id), have = have, missing = missing, ready = missing == 0 }
    elseif source.number == Data.chain.npc and setPiece(id) then
        local piece = setPiece(id)
        local state = Costs.chain(core, piece.class)
        local held = Costs.held(core, piece.first) > 0
        local passed = state.part >= piece.part
        local turnIn = not passed and held and state.quest ~= nil and state.quest.part == piece.part
        return {
            kind = "chain",
            part = piece.part,
            class = piece.class,
            first = piece.first,
            firstHeld = held,
            passed = passed,
            state = state,
            turnIn = turnIn,
            ready = state.over or turnIn,
        }
    end
    return nil
end

--- Whether a source is the merchant of the chain.
function Costs.byChain(source)
    return type(source) == "table" and source.letter == "v" and source.number == Data.chain.npc
end

--- The item a quest wants: { row (PieceCostData.quests), held, ready, open }.
--- `open` is false while its event is not running.
function Costs.quest(core, questID)
    local row = Data.quests[questID]
    if not row then
        return nil
    end
    local held = row.item and Costs.held(core, row.item) or 0
    if row.currency then
        held = math.max(held, Costs.purse(core.platform, row.currency) or 0)
    end
    held = math.min(row.count or 0, held)
    local at = row.event and core.platform:serverTime()
    return {
        row = row,
        held = held,
        ready = row.item == nil or held >= row.count,
        open = not row.event or at ~= nil and addon.WorldEvents.window(row.event, at) ~= nil,
    }
end

--- The way to a rank of a reputation: { faction, rank, now, missing, next,
--- hint, ready, unknown }, nil for one without a guide. `next` is the phase of its
--- guide the character is in.
function Costs.standing(core, faction, rank)
    local rows = addon.ReputationGuide.read(core)
    for _, status in ipairs(rows or {}) do
        if status.faction.id == faction then
            local result = {
                faction = faction,
                rank = rank,
                now = status.rank,
                unknown = not status.known,
                missing = math.max(0, addon.ReputationGuide.floors[rank] - status.standing),
            }
            result.ready = result.missing == 0
            result.fraction = math.max(0, 1 - result.missing / addon.ReputationGuide.floors[rank])
            local texts = addon.L.reputationJourney[faction]
            for _, phase in ipairs(addon.ReputationJourney.phases(status)) do
                local text = phase.state == "now" and texts and texts.phases[phase.index]
                if text and not result.next then
                    result.next, result.hint = text[1], text[2]
                end
            end
            return result
        end
    end
    return nil
end

--- The reputation the last part of the chain asks for, while it is ahead of a
--- piece: like `standing`, with the `name` of the faction.
function Costs.chainStanding(core, cost)
    local chain = Data.chain
    if cost.passed or cost.part ~= 4 or cost.state.over then
        return nil
    end
    for index, quest in ipairs(chain.quests) do
        if quest.standing and cost.state.index <= index then
            local standing = Costs.standing(core, chain.faction, chain.rank)
            if standing then
                standing.name = chain.factionName
            end
            return standing
        end
    end
end

--- How many Real a whole run of a dungeon gives, nil for none.
function Costs.realsIn(dungeon)
    return Data.reals.dungeons[dungeon]
end

--- The dungeons that give Real, the richest first.
function Costs.richest()
    local keys = {}
    for key in pairs(Data.reals.dungeons) do
        keys[#keys + 1] = key
    end
    table.sort(keys, function(a, b)
        local first, second = Data.reals.dungeons[a], Data.reals.dungeons[b]
        if first ~= second then
            return first > second
        end
        return a < b
    end)
    return keys
end
