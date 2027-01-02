local _, addon = ...
-- How to get a piece of equipment found outside the dungeons (WorldGear): who
-- drops or sells it, where, how likely, for what price; for a crafted piece
-- whether the character can make it and where the recipe comes from. The facts
-- are lines of ItemSourceData, read only when somebody asks for that item.
--
-- items: ID; bind type; facts separated by commas:
--   w<low>-<high>:<maps>            random drop: levels of the enemies, zones
--   d<npc>:<chance>  o<object>:<chance>  i<item>:<chance>  n<name>:0
--   v<npc>:<copper>                 a merchant
--   c<spell>:<rank>:<patterns>:<t when trained>:<item>x<count>
--   p<npc>:<rank>:<honor>:<marks>:<battleground>:<seal rank>:<seal honor>
-- creatures: ID;name;low;high;rank;map;x;y   things: key;name;map;x;y
-- dungeons: ID;<npc>:<chance>,… of the items of the dungeon catalogue
-- spots: d<npc> or o<object>;<map>:<places packed as in GatheringSpots>,…
-- ground: map;<level>:<squares>,… where the enemies of random drops stand, by
--   their lowest level: two characters a square, on a grid of 50 by 50
-- quests: ID;level;those before (after "|" one of them is enough);name
local Sources = {}
addon.ItemSources = Sources

local data = addon.ItemSourceData
-- The most sources of one kind the page shows, and guild members.
Sources.limit, Sources.memberLimit = 3, 4
-- Seconds a description is kept: the page asks again at every refresh.
Sources.keep = 3
local BOUND = 1

-- Lua drops the first line break of a long string.
local texts = {}
local function line(store, key)
    texts[store] = texts[store] or "\n" .. (data[store] or addon.DropAreasData)
    local text = texts[store]
    local start = "\n" .. key .. ";"
    local _, last = text:find(start, 1, true)
    return last and text:match("[^\n]*", last + 1) or nil
end

-- Every known place of a creature or a chest, packed: "d7107", "o2843".
local function spotsOf(key)
    return line("spots", key) or line("areas", key)
end

local parsed = {}
--- { bind, facts = { { letter, … } } } of an item, nil when it is not in the data.
function Sources.read(id)
    if parsed[id] == nil then
        local bind, codes = (line("items", id) or ""):match("^(%d);(.*)$")
        local entry = bind and { bind = tonumber(bind), facts = {} } or false
        for code in (codes or ""):gmatch("[^,]+") do
            local fact = { letter = code:sub(1, 1) }
            for value in (code:sub(2) .. ":"):gmatch("([^:]*):") do
                fact[#fact + 1] = value
            end
            entry.facts[#entry.facts + 1] = fact
        end
        parsed[id] = entry
    end
    return parsed[id] or nil
end

local function spot(map, x, y)
    map = tonumber(map)
    return map and { map = map, x = tonumber(x), y = tonumber(y) } or nil
end

--- { name, low, high, rank, place } of a creature.
function Sources.creature(id)
    local name, low, high, rank, map, x, y = (line("creatures", id) or ""):match(
        "^([^;]*);(%d*);(%d*);(%d*);?(%d*);?([^;]*);?([^;]*)$"
    )
    return name
        and {
            name = name,
            low = tonumber(low),
            high = tonumber(high),
            rank = tonumber(rank),
            place = spot(map, x, y),
        }
end

local function thing(key)
    local name, map, x, y = (line("things", key) or ""):match("^([^;]*);?(%d*);?([^;]*);?([^;]*)$")
    return name and { name = name, place = spot(map, x, y) }
end

local quests = {}
--- { level, before = { quests }, any, name } of a quest. Kept once read: a chain
--- is followed for each piece of the board.
function Sources.quest(id)
    if quests[id] ~= nil then
        return quests[id] or nil
    end
    local level, any, before, name = (line("quests", id) or ""):match("^(%d+);(|?)([%d%.]*);(.*)$")
    local quest = level and { level = tonumber(level), any = any ~= "", before = {}, name = name } or false
    for value in (quest and before or ""):gmatch("%d+") do
        quest.before[#quest.before + 1] = tonumber(value)
    end
    quests[id] = quest
    return quest or nil
end

--- The quests before `id`, in the order to do them: those still to do, as
--- { id, open = whether it is in the journal or can be taken now }, and the IDs
--- of those already done. Where one of several is enough, the one that is done
--- counts, then the one in the journal, then the first.
function Sources.chain(platform, id)
    local log = platform.api.C_QuestLog or {}
    local function done(quest)
        return platform:read(log.IsQuestFlaggedCompleted, quest) == true
    end
    local function taken(quest)
        return platform:read(log.IsOnQuest, quest) == true
    end
    local waiting, passed, seen = {}, {}, { [id] = true }
    local visit
    -- Walks what comes before a quest; whether nothing of it is left to do.
    -- Of a quest already done only what is done matters (`behind`).
    local function before(quest, behind)
        local entry, free = Sources.quest(quest), true
        local list = entry and entry.before or {}
        if entry and entry.any and #list > 1 then
            local best
            for _, test in ipairs({ done, taken }) do
                for _, other in ipairs(list) do
                    best = best or test(other) and other or nil
                end
            end
            list = { best or list[1] }
        end
        for _, other in ipairs(list) do
            if not seen[other] and (not behind or done(other)) then
                seen[other] = true
                visit(other)
            end
            free = free and done(other)
        end
        return free
    end
    function visit(quest)
        if done(quest) then
            before(quest, true)
            passed[#passed + 1] = quest
        elseif taken(quest) then
            -- What the client let take needs nothing else.
            before(quest, true)
            waiting[#waiting + 1] = { id = quest, open = true }
        else
            local free = before(quest)
            waiting[#waiting + 1] = { id = quest, open = free }
        end
    end
    before(id, taken(id) or done(id))
    -- Quests that wait for each other in the data would leave none to take.
    if waiting[1] then
        waiting[1].open = true
    end
    return waiting, passed
end

--- Whether nothing that comes before `id` is left to do: `nextQuest` counts none.
--- Only the quests right before it are asked about, without following the chain.
function Sources.free(platform, id)
    local log = platform.api.C_QuestLog or {}
    local entry = Sources.quest(id)
    local list = entry and entry.before or {}
    local missing = 0
    for _, other in ipairs(list) do
        if platform:read(log.IsQuestFlaggedCompleted, other) ~= true then
            missing = missing + 1
        elseif entry.any then
            return true
        end
    end
    return missing == 0
end

--- The quest to do now to reach `id`, and how many come before `id` from there
--- on, that one included.
function Sources.nextQuest(platform, id)
    local waiting = Sources.chain(platform, id)
    return waiting[1] and waiting[1].id or id, #waiting
end

-- Adds the places of a line to `found`, a list of { map, points } in order.
local function collect(found, map, points)
    if #points == 0 then
        return
    end
    for _, place in ipairs(found) do
        if place.map == map then
            for _, point in ipairs(points) do
                place.points[#place.points + 1] = point
            end
            return
        end
    end
    found[#found + 1] = { map = map, points = points }
end

local GROUND = 50

local function ground(map, low, high)
    local points, seen = {}, {}
    for level, text in (line("ground", map) or ""):gmatch("(%d+):([^,]+)") do
        level = tonumber(level)
        if level >= low and level <= high then
            for index = 1, #text, 2 do
                local square = text:sub(index, index + 1)
                if not seen[square] then
                    seen[square] = true
                    local value = addon.GatheringAdvisor.digits(square)
                    local y = value % GROUND
                    points[#points + 1] = { ((value - y) / GROUND + 0.5) / GROUND, (y + 0.5) / GROUND }
                end
            end
        end
    end
    return points
end

--- Every known place of the enemies or chests of a description, by zone:
--- { { map, points = { { x, y } as shares of the map } } }, the first zone the
--- best one. Worked out once for each description.
function Sources.places(result)
    if not result.places then
        local found, wanted = {}, result.spots or {}
        for _, key in ipairs(wanted) do
            for map, text in (spotsOf(key) or ""):gmatch("(%d+):([^,]+)") do
                local points = {}
                addon.GatheringAdvisor.unpack(text, function(x, y)
                    points[#points + 1] = { x, y }
                end)
                collect(found, tonumber(map), points)
            end
        end
        for map in (result.ground and result.ground.maps or ""):gmatch("%d+") do
            collect(found, tonumber(map), ground(map, result.ground.low, result.ground.high))
        end
        result.places = found
    end
    return result.places
end

-- The point with most of the others around it: where to go first.
local NEAR = 0.06
local function crowded(points)
    local best, most
    for _, point in ipairs(points) do
        local count = 0
        for _, other in ipairs(points) do
            if math.abs(other[1] - point[1]) < NEAR and math.abs(other[2] - point[2]) < NEAR then
                count = count + 1
            end
        end
        if not most or count > most then
            best, most = point, count
        end
    end
    return best
end

Sources.crowded = crowded

local function zoneName(core, map)
    return map and addon.NameCatalog.zoneName(core.platform, map) or nil
end

local function levels(low, high)
    local L = addon.L
    return low == high and L.howToLevel:format(low) or L.howToLevels:format(low, high)
end

-- Under this many hundredths of a percent one decimal would show zero.
local LEAST = 5

local function percent(chance)
    chance = tonumber(chance) or 0
    if chance == 0 then
        return nil
    elseif chance < LEAST then
        return addon.L.howToHardlyEver
    end
    local value = chance / 100
    return ((value < 10 and "%.1f%%" or "%.0f%%"):format(value):gsub("%.0%%", "%%"):gsub("%.", ","))
end

-- Facts of a list: nothing is added without a value.
local function add(facts, name, value, detail, tone)
    if value and value ~= "" then
        facts[#facts + 1] = { addon.L.howTo[name] or name, value, detail = detail, tone = tone }
    end
end

local function auction(core, facts, id, entry)
    if not entry or entry.bind == BOUND then
        return
    end
    local L = addon.L
    local seen = core.prices and core.prices:auction(id)
    add(
        facts,
        "auction",
        seen and L.howToAuctionPrice:format(core.prices:money(seen.price)) or L.howToAuctionSearch
    )
end

local function withName(place, name)
    return place and { map = place.map, x = place.x, y = place.y, label = name } or nil
end

local function creatureName(creature, hostile)
    return addon.Widgets.display(addon.GameNames.npc(creature.name, hostile))
end

local function creatureDetail(creature)
    local L, parts = addon.L, {}
    if (creature.low or 0) > 0 then
        local text = creature.low == creature.high and tostring(creature.low)
            or creature.low .. "-" .. creature.high
        parts[1] = L.howToCreatureLevel:format(text)
    end
    parts[#parts + 1] = L.howToCreature[creature.rank]
    return parts[1] and table.concat(parts, ", ") or nil
end

-- What drops or holds the piece: { creature or thing, chance, hostile }.
local function drops(entry, source)
    local rows = {}
    for _, fact in ipairs(entry and entry.facts or {}) do
        local letter, id = fact.letter, tonumber(fact[1])
        local row
        if letter == "d" and (source.letter ~= "d" or id == source.number) then
            row = { from = Sources.creature(id), hostile = true, key = "d" .. id }
        elseif letter == "o" or letter == "i" then
            local key = letter .. id
            row = { from = thing(key), item = letter == "i", note = addon.L.howToNotes[key], key = key }
        elseif letter == "n" then
            row = { from = { name = fact[1] } }
        end
        if row and row.from and #rows < Sources.limit then
            row.chance = percent(fact[2])
            rows[#rows + 1] = row
        end
    end
    return rows
end

local function dropName(row)
    if row.hostile then
        return creatureName(row.from, true)
    end
    return addon.Widgets.display(row.item and addon.GameNames.item(row.from.name) or row.from.name)
end

local function fact(entry, letter)
    for _, row in ipairs(entry and entry.facts or {}) do
        if row.letter == letter then
            return row
        end
    end
end

-- Whose places the map shows. `rare` while all of them are single creatures
-- that may appear in any of their places.
local function mark(result, key, creature)
    if key and spotsOf(key) then
        result.spots = result.spots or {}
        local rare = creature.rank == 2 or creature.rank == 4
        result.rare = rare and (result.rare or #result.spots == 0) or false
        table.insert(result.spots, key)
    end
end

--- The enemies of a random drop: their levels and the IDs of their zones, nil
--- when the piece is of a known enemy.
function Sources.random(entry, source)
    local row = source.letter == "w" and fact(entry, "w")
    local low, high = (row and row[1] or ""):match("(%d+)%-(%d+)")
    return low and { low = tonumber(low), high = tonumber(high), maps = row[2] } or nil
end

--- The names of some zones, by the text of their IDs.
function Sources.zones(core, maps)
    local names = {}
    for map in maps:gmatch("%d+") do
        names[#names + 1] = zoneName(core, tonumber(map))
    end
    return table.concat(names, ", ")
end

local describe, brief = {}, {}

function describe.world(core, id, source, entry, result)
    local L, facts = addon.L, result.facts
    local random = Sources.random(entry, source)
    if random then
        add(facts, "from", levels(random.low, random.high))
        add(facts, "where", Sources.zones(core, random.maps))
        auction(core, facts, id, entry)
        result.ground = random
        facts[#facts + 1] = entry.bind == BOUND and L.howToRandomBound or L.howToRandom
        return
    end
    for _, row in ipairs(drops(entry, source)) do
        mark(result, row.key, row.from)
        local name, place = dropName(row), row.from.place
        add(facts, row.hostile and "from" or "inside", name, row.hostile and creatureDetail(row.from))
        add(facts, "chance", row.chance)
        add(facts, "where", zoneName(core, place and place.map) or source.zone)
        facts[#facts + 1] = row.note
        result.place = result.place or withName(place, name)
    end
    if #facts == 0 then
        add(facts, "from", L.howToTrash)
        add(facts, "where", source.zone)
    end
    auction(core, facts, id, entry)
end

function brief.world(core, _, source, entry)
    local random = Sources.random(entry, source)
    if random then
        return levels(random.low, random.high)
    end
    local row = drops(entry, source)[1]
    if not row then
        return source.zone or addon.L.howToTrash
    end
    local place = row.from.place
    local zone = zoneName(core, place and place.map) or source.zone
    return dropName(row) .. (zone and ", " .. zone or "")
end

-- The merchant of the piece, his ID and his price: the one of this source, else
-- the first.
local function offered(entry, source)
    local found
    for _, row in ipairs(entry and entry.facts or {}) do
        if row.letter == "v" and (not found or tonumber(row[1]) == source.number) then
            found = row
        end
    end
    return found and found[1], found and tonumber(found[2]) or 0
end

--- The IDs of the merchants of a piece.
function Sources.merchants(id)
    local entry, found = Sources.read(id), {}
    for _, row in ipairs(entry and entry.facts or {}) do
        found[#found + 1] = row.letter == "v" and tonumber(row[1]) or nil
    end
    return found
end

local function merchant(entry, source)
    local npc, price = offered(entry, source)
    return npc and Sources.creature(npc), price
end

--- Whether a merchant has the piece and nobody knows for how much: it may be
--- the end of a chain of quests, not something to buy.
function Sources.unpriced(core, id, source)
    local npc, price = offered(Sources.read(id), source)
    return npc ~= nil and price == 0 and not (core.prices and core.prices:reward(id))
end

--- "Missione 5 di 29: A Portable Power Source".
function Sources.chainAt(state)
    local L = addon.L
    if state.over then
        return L.pieceChainOver
    end
    local name = addon.Widgets.display(addon.GameNames.quest(state.id, state.quest.name))
    return L.pieceChainAt:format(state.index, state.total, name)
end

local function sold(core, id, source, entry, result)
    local npc, price = merchant(entry, source)
    if not npc then
        return
    end
    local name = creatureName(npc)
    add(result.facts, "sells", name)
    add(result.facts, "where", zoneName(core, npc.place and npc.place.map) or source.zone)
    local cost = addon.PieceCosts.read(core, id, source)
    local seen = core.prices and core.prices:reward(id)
    price = seen or price
    if cost and cost.kind == "reals" then
        add(
            result.facts,
            "price",
            addon.L.pieceReals:format(cost.price),
            addon.L.pieceRealsHave:format(cost.have or 0)
        )
    elseif cost and not cost.state.over then
        add(result.facts, "needs", addon.L.pieceChain:format(cost.part, 4), Sources.chainAt(cost.state))
    elseif core.prices then
        add(result.facts, "price", price > 0 and core.prices:money(price) or addon.L.howToPriceUnseen)
    end
    result.place = withName(npc.place, name)
end

function describe.vendor(core, id, source, entry, result)
    sold(core, id, source, entry, result)
    auction(core, result.facts, id, entry)
end

function brief.vendor(core, id, source, entry)
    local cost = addon.PieceCosts.read(core, id, source)
    if cost and cost.kind == "chain" and not cost.state.over then
        return addon.L.pieceChain:format(cost.part, 4)
    elseif cost and cost.kind == "reals" then
        return addon.L.pieceReals:format(cost.price)
    end
    local npc = merchant(entry, source)
    if not npc then
        return source.name and addon.Widgets.display(addon.GameNames.npc(source.name))
    end
    local zone = zoneName(core, npc.place and npc.place.map) or source.zone
    return creatureName(npc) .. (zone and ", " .. zone or "")
end

function describe.reputation(core, id, source, entry, result)
    local L = addon.L
    add(result.facts, "reputation", addon.Widgets.display(source.name))
    local now = source.standing and addon.HomeAdvice.standingName(source.standing)
    add(
        result.facts,
        "needs",
        source.rank and addon.HomeAdvice.standingName(source.rank),
        now and now ~= "" and L.howToStandingNow:format(now) or nil,
        source.state == "ready" and "success" or nil
    )
    sold(core, id, source, entry, result)
end

function brief.reputation(_, _, source)
    local rank = source.rank and addon.HomeAdvice.standingName(source.rank)
    return addon.Widgets.display(source.name) .. (rank and rank ~= "" and ", " .. rank or "")
end

local function questName(id, name)
    local quest = not name and Sources.quest(id)
    return addon.Widgets.display(addon.GameNames.quest(id, name or quest and quest.name))
end

function describe.quest(core, _, source, _, result)
    local L, facts, platform = addon.L, result.facts, core.platform
    local id = source.questID
    local quest = Sources.quest(id)
    add(facts, "quest", questName(id, source.name))
    add(facts, "questLevel", quest and quest.level > 0 and tostring(quest.level))
    local first, count = Sources.nextQuest(platform, id)
    if count > 0 then
        add(facts, "questFirst", count == 1 and L.howToQuestBeforeOne or L.howToQuestBefore:format(count))
        add(facts, "questStart", questName(first))
    end
    -- Who gives it, what is left to do or who takes it back.
    local lead = addon.QuestLead.read(platform, first, first == id and source.name or nil)
    add(facts, "questState", lead.state, lead.meta or source.zone, lead.stage ~= "offer" and "success" or nil)
    -- The map button of every quest: where it is taken, done or handed in.
    local place = lead.place or addon.QuestPlaces.start(first)
    result.quest = first
    result.place = lead.caption and place and place.map and withName(place, lead.name) or nil
    result.mapCaption = lead.caption
end

function brief.quest(_, _, source)
    return questName(source.questID, source.name)
end

local battlegrounds = { [2597] = true, [3277] = true, [3358] = true }

local function honor(core, amount, marks, area)
    local L = addon.L
    local parts = { L.howToHonor:format(addon.HomeAdvice.number(amount)) }
    if marks > 0 then
        local maps = core.platform.api.C_Map
        local name = battlegrounds[area] and maps and core.platform:read(maps.GetAreaInfo, area)
        parts[2] = L.howToMarks:format(marks, addon.Profile.validText(name, 160) and name or L.howToDarkspear)
    end
    return table.concat(parts, ", ")
end

function describe.pvp(core, id, source, entry, result)
    local L = addon.L
    local gear = fact(entry, "p")
    if not gear then
        return sold(core, id, source, entry, result)
    end
    local values = {}
    for index = 1, 7 do
        values[index] = tonumber(gear[index])
    end
    local npcID, rank, amount, marks, area, sealRank, sealHonor = unpack(values, 1, 7)
    add(result.facts, "rank", rank > 0 and L.howToRank:format(rank))
    add(result.facts, "price", honor(core, amount, marks, area))
    if sealRank > 0 then
        add(result.facts, "seal", L.howToSeal:format(addon.HomeAdvice.number(sealHonor), sealRank))
    end
    local npc = Sources.creature(npcID)
    if npc then
        local name = creatureName(npc)
        add(result.facts, "sells", name)
        add(result.facts, "where", zoneName(core, npc.place and npc.place.map))
        result.place = withName(npc.place, name)
    end
end

function brief.pvp(core, id, source, entry)
    local L, gear = addon.L, fact(entry, "p")
    if not gear then
        return brief.vendor(core, id, source, entry)
    end
    local rank = math.max(tonumber(gear[2]), tonumber(gear[6]))
    local price = honor(core, tonumber(gear[3]), 0)
    return rank > 0 and L.howToRank:format(rank) .. ", " .. price or price
end

--- What stands between the character and a crafted piece:
--- { state = "yes" | "recipe" | "unread" | "profession", profession, name,
--- rank, own, missing, spell, patterns, trained, materials }.
function Sources.craft(core, id, source)
    local row = fact(Sources.read(id), "c")
    if not row then
        return nil
    end
    local own = addon.WorldGear.profession(core, source.number)
    local craft = {
        profession = source.number,
        name = addon.L.worldGearProfessions[source.number],
        spell = tonumber(row[1]),
        rank = tonumber(row[2]),
        own = own and own.rank,
        patterns = {},
        trained = row[4] == "t",
        materials = {},
    }
    for pattern in row[3]:gmatch("%d+") do
        craft.patterns[#craft.patterns + 1] = tonumber(pattern)
    end
    for item, count in row[5]:gmatch("(%d+)x(%d+)") do
        craft.materials[#craft.materials + 1] = { id = tonumber(item), count = tonumber(count) }
    end
    if not own then
        craft.state = "profession"
        return craft
    end
    local learned
    if core.recipes then
        learned = core.recipes:learning({ spell = craft.spell, profession = craft.profession })
    end
    craft.state = learned == true and "yes" or learned == false and "recipe" or "unread"
    craft.missing = math.max(0, craft.rank - (craft.own or craft.rank))
    return craft
end

local artisans = {}
-- The artisans of the guild with the recipes they share, gathered once for all
-- the crafts asked about in the same frame.
local function gather(core)
    local now = core.platform:read(core.platform.api.GetTime)
    if now and artisans.core == core and artisans.at == now then
        return artisans
    end
    artisans = { core = core, at = now }
    local crafting, members = core.crafting:data(false), core.roster and core.roster.members or {}
    for guid in pairs(crafting and crafting.artisans or {}) do
        local member = members[guid]
        if member and guid ~= core.character and core.crafting:isArtisan(guid) then
            local profile = core.profiles:memberProfile(guid)
            if profile and profile.recipes then
                artisans[#artisans + 1] = { name = member.target, recipes = profile.recipes }
            end
        end
    end
    return artisans
end

-- The members of the guild whose saved recipes hold it.
local function makers(core, craft)
    local names = {}
    for _, artisan in ipairs(gather(core)) do
        local group = artisan.recipes[craft.profession]
        if group and group.values and group.values[craft.spell] then
            names[#names + 1] = addon.Widgets.display(artisan.name)
        end
    end
    table.sort(names)
    local more = #names - Sources.memberLimit
    for index = #names, Sources.memberLimit + 1, -1 do
        names[index] = nil
    end
    return table.concat(names, ", ") .. (more > 0 and " +" .. more or "")
end

-- Where the recipe is found, and the place of the first source that has one.
local function patternSources(core, craft, result)
    local L, facts = addon.L, result.facts
    facts[#facts + 1] = { title = L.howToGetRecipe }
    -- Some are learned without a recipe item.
    for _, pattern in ipairs(craft.patterns[1] and craft.patterns or { false }) do
        for _, category in ipairs({ "bags", "bank", "mailbox" }) do
            local kept = core.recipes and core.recipes:inventory(category)
            if kept and kept.recipes and kept.recipes[craft.spell] then
                local owned = { bags = "recipeInBags", bank = "recipeInBank", mailbox = "recipeInMail" }
                add(facts, "pattern", L[owned[category]], nil, "success")
                return
            end
        end
        for _, source in ipairs(addon.RecipeSources.all({ item = pattern or nil, spell = craft.spell }, core)) do
            facts[#facts + 1] = addon.RecipeSources.fact(source)
            local enemy = source.kind == "drop" and source.npc and Sources.creature(source.npc)
            if enemy then
                mark(result, "d" .. source.npc, enemy)
            end
            if not result.place then
                local npc = source.npc and Sources.creature(source.npc)
                local start = source.quest and addon.QuestPlaces.start(source.quest)
                result.place = npc and withName(npc.place, creatureName(npc))
                    or start and start.map and withName(start, start.npc)
                    or nil
            end
        end
    end
    if craft.trained then
        facts[#facts + 1] = L.howToTrainer:format(craft.name)
    elseif type(facts[#facts]) == "table" and facts[#facts].title then
        facts[#facts] = nil
    end
end

function describe.recipe(core, id, source, entry, result)
    local L, facts = addon.L, result.facts
    local craft = Sources.craft(core, id, source)
    if not craft then
        return
    end
    local captions = L.howToMake
    local text
    if craft.state == "recipe" and craft.missing > 0 then
        text = craft.missing == 1 and captions.rankOne:format(craft.name)
            or captions.rank:format(craft.missing, craft.name)
    else
        text = captions[craft.state]:format(craft.name)
    end
    add(facts, "make", text, nil, craft.state == "yes" and "success" or nil)
    add(
        facts,
        "profession",
        craft.name .. (craft.rank > 0 and " " .. craft.rank or ""),
        craft.state ~= "yes" and craft.own and L.howToRankNow:format(craft.own) or nil
    )
    if craft.state ~= "yes" then
        add(facts, "guild", makers(core, craft))
        auction(core, facts, id, entry)
    end
    if craft.state == "recipe" or craft.state == "unread" then
        patternSources(core, craft, result)
        result.mapCaption = L.howToMapRecipe
    end
    if #craft.materials > 0 then
        facts[#facts + 1] = { title = L.howToMaterials }
        for _, row in ipairs(Sources.materials(core, craft)) do
            add(
                facts,
                row.name,
                row.held .. "/" .. row.count,
                nil,
                row.held == row.count and "success" or nil
            )
        end
    end
end

--- The materials of a craft { name, count, held }: `held` counts what the
--- character has, the bank included, up to `count`.
function Sources.materials(core, craft)
    local platform = core.platform
    local api = platform.api
    local count = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    local rows = {}
    for index, material in ipairs(craft.materials) do
        local name = addon.NameCatalog.itemName(platform, material.id) or thing("m" .. material.id).name
        local held = count and platform:read(count, material.id, true)
        held = addon.isInteger(held, 0, 10000000) and held or 0
        rows[index] = {
            name = addon.Widgets.display(name),
            count = material.count,
            held = math.min(held, material.count),
        }
    end
    return rows
end

function brief.recipe(core, id, source)
    local craft = Sources.craft(core, id, source)
    if not craft then
        return source.name
    end
    local state = addon.L.howToBrief[craft.state]
    return craft.name .. (craft.rank > 0 and " " .. craft.rank or "") .. (state and " · " .. state or "")
end

function brief.dungeon(core, _, source)
    return addon.joined(
        addon.Widgets.display(addon.GameNames.source(source)),
        addon.DungeonCatalogue.name(core.platform, source.dungeon)
    )
end

-- A source of the dungeon catalogue: its key ends with the encounter's ID.
function describe.dungeon(core, id, source, _, result)
    local L, facts = addon.L, result.facts
    local set = addon.PieceCosts.raidPiece(id)
    if set then
        local wants = addon.PieceCosts.raidWants(core, set)
        add(facts, "from", addon.Widgets.display(addon.DungeonCatalogue.bossName(set.part.boss)))
        add(facts, "needs", wants.token, wants.items)
        add(facts, "quest", wants.quest, L.pieceRaidGiver)
        return
    end
    add(facts, "from", source.name and addon.Widgets.display(addon.GameNames.source(source)))
    local npc = source.key:match(":(%d+)$")
    local chances = "," .. (line("dungeons", id) or "")
    local chance = npc and percent(chances:match("," .. npc .. ":(%d+)"))
    add(facts, "chance", chance)
    local state = source.state ~= "unknown" and L.rewardSourceState[source.state]
    add(facts, "questState", state, nil, source.state == "ready" and "success" or nil)
    if source.hint and L[source.hint.reason] then
        facts[#facts + 1] = L[source.hint.reason]
    end
    if not chance then
        facts[#facts + 1] = source.effortReason
    end
end

local kept = {}

--- How to get item `id` from a source of WorldGear: { facts (list of Facts),
--- place = { map, x, y, label } or nil, quest, mapCaption, and what places()
--- needs }, nil when nothing is known. The same table comes back for a few
--- seconds.
function Sources.describe(core, id, source)
    local run = type(source) == "table"
        and type(source.key) == "string"
        and (source.letter or source.dungeon)
        and describe[source.kind]
    if not run then
        return nil
    end
    local now = core.platform:read(core.platform.api.GetTime) or 0
    local key = source.key .. "/" .. id
    local known = kept[key]
    if known and known.core == core and now >= known.at and now - known.at < Sources.keep then
        return known
    end
    local result = { facts = {}, at = now, core = core }
    run(core, id, source, Sources.read(id), result)
    if #result.facts == 0 then
        return nil
    end
    if not known then
        -- Only the pieces looked at last.
        kept.count = (kept.count or 0) + 1
        if kept.count > 40 then
            kept = { count = 1 }
        end
    end
    kept[key] = result
    return result
end

--- The same in a few words, for the row of a list.
function Sources.brief(core, id, source)
    local run = type(source) == "table" and (source.letter or source.dungeon) and brief[source.kind]
    return run and run(core, id, source, Sources.read(id)) or nil
end

local areas = {}
--- The known places of a creature ("d7107") on a map, as shares of it.
function Sources.points(key, map)
    areas[key] = areas[key] or Sources.places({ spots = { key } })
    for _, zone in ipairs(areas[key]) do
        if zone.map == map then
            return zone.points
        end
    end
    return {}
end

local named
--- Where a creature stands on `map`, by its English name: { key, x, y }, the
--- point (0-100) where most of them are. Nil without several known places.
function Sources.area(name, map)
    if not named then
        named = {}
        for id, creature in pairs(addon.RecipeSourceData.creatures) do
            named[creature] = "d" .. id
        end
    end
    local key = name and named[name]
    local points = key and Sources.points(key, map) or {}
    if #points > 1 then
        local point = crowded(points)
        return { key = key, x = point[1] * 100, y = point[2] * 100 }
    end
end

--- What a map button calls: the window with every known place when they are
--- several, and the arrow to where most of them are; else the map of the world.
--- `place` is where the arrow leads when it is not the one of `result`.
function Sources.show(core, result, map, title, owner)
    local places, chosen = result and Sources.places(result) or {}, nil
    map = map or result and result.place and result.place.map
    for _, zone in ipairs(places) do
        chosen = chosen or zone.map == map and zone or nil
    end
    chosen = chosen or not map and places[1] or nil
    if not chosen or #chosen.points < 2 or result.quest then
        return Sources.open(core, result, map)
    end
    local platform, point = core.platform, crowded(chosen.points)
    local label = result.place and result.place.label
    addon.WorldMap.lead(platform, chosen.map, point[1] * 100, point[2] * 100, label, owner)
    addon.SourceMapView.shared(core).open(title or label or "", result, places, chosen.map)
    return true
end

--- Opens the map on the place of a description, or where most of its enemies
--- stand in the zone `map`.
function Sources.open(core, result, map)
    local place = result and result.place
    map = map or place and place.map
    if map and not (result and result.quest) then
        for _, zone in ipairs(Sources.places(result)) do
            if zone.map == map then
                local point = crowded(zone.points)
                return addon.WorldMap.open(core.platform, map, point[1] * 100, point[2] * 100)
            end
        end
    end
    if not place then
        return false
    end
    if result.quest then
        return addon.Navigation.openQuestPlace(core.platform, result.quest, place, nil, place.label)
    end
    return addon.WorldMap.open(core.platform, place.map, place.x, place.y, place.label)
end

-- What the step guide of a piece reads besides the facts above (ItemSteps).
Sources.zoneName, Sources.fact, Sources.withName = zoneName, fact, withName
Sources.merchant, Sources.drops, Sources.dropName = merchant, drops, dropName
Sources.makers, Sources.questName, Sources.creatureName = makers, questName, creatureName
Sources.levels = levels

--- How often a boss of the dungeon catalogue leaves the piece, in hundredths of
--- a percent; nil when nobody measured it or it is too little to tell.
function Sources.dungeonChance(id, source)
    local npc = source.key and source.key:match(":(%d+)$")
    local chance = npc and ("," .. (line("dungeons", id) or "")):match("," .. npc .. ":(%d+)")
    chance = tonumber(chance)
    return chance and chance >= LEAST and chance or nil
end
