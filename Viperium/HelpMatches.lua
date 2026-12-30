local _, addon = ...
-- Who in the guild the player can help, and who can help the player: what a
-- member shared (worn pieces, recipe wishes, group requests) set against the
-- player's own recipes, copies and materials. Everything is computed on the
-- player's client and nothing about it is sent.
local Matches = {}
addon.HelpMatches = Matches

local HOUR = 3600
Matches.perMember = 2
Matches.limit = 24
Matches.offers = 5
-- Nearly everybody may lack a bag: they never fill the page.
Matches.bags = 6
-- Rows of professions stay useful for this long: a month-old profile may
-- describe a member who changed every piece since.
Matches.freshness = 14 * 24 * HOUR

-- What may be proposed without being asked. Green pieces for anybody, blue
-- ones from `rareLevel`; nothing better, and nothing the member outgrows soon.
-- In place of a worn piece it must be a large gain for the member's build
-- (EquipmentChoices.much): the level of the pieces alone says little.
local UNCOMMON, RARE = 2, 3
Matches.rareLevel = 50
Matches.window = 8 -- how far below the member's level a piece may start
Matches.enchantLevel = 50

local LEATHERWORKING, ENCHANTING = 165, 333

-- The kits a leatherworker makes, the best first.
local kits = { 15564, 8173, 4265, 2313, 2304 }
local kitLevels = { 40, 30, 20, 15, 1 }
local kitSlots = { "ChestSlot", "LegsSlot", "HandsSlot", "FeetSlot" }
-- "Enchant Bracer - Strength": the client names these recipes in English.
local enchantSlots = {
    { "Enchant 2H Weapon", "MainHandSlot" },
    { "Enchant Weapon", "MainHandSlot" },
    { "Enchant Bracer", "WristSlot" },
    { "Enchant Chest", "ChestSlot" },
    { "Enchant Cloak", "BackSlot" },
    { "Enchant Gloves", "HandsSlot" },
    { "Enchant Boots", "FeetSlot" },
    { "Enchant Shield", "SecondaryHandSlot" },
}
local enchantOrder =
    { "MainHandSlot", "ChestSlot", "WristSlot", "HandsSlot", "FeetSlot", "BackSlot", "SecondaryHandSlot" }

local weight = { help = 1, recipe = 2, gear = 3, old = 4, bag = 5, kit = 6, enchant = 7 }

--- What the player has for one craft: "all", or "some" with the first
--- material that is short. Nil when the recipe's materials are unknown.
function Matches.materials(platform, output, times)
    local list = type(output) == "table" and output.materials
    if type(list) ~= "table" or #list == 0 then
        return nil
    end
    local api = platform.api
    local count = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    if type(count) ~= "function" then
        return nil
    end
    local missing, first = 0, nil
    for _, ingredient in ipairs(list) do
        local held, id = 0, nil
        for _, option in ipairs(ingredient.options or {}) do
            if option.id and not option.currency then
                id = id or option.id
                local amount = platform:read(count, option.id, true)
                held = held + (addon.isInteger(amount, 0, 10000000) and amount or 0)
            end
        end
        local needed = (ingredient.quantity or 1) * (times or 1)
        if id and held < needed then
            missing = missing + 1
            first = first or { id = id, count = needed - held }
        end
    end
    if missing == 0 then
        return { state = "all" }
    end
    return { state = "some", id = first.id, count = first.count, others = missing - 1 }
end

--- The player's recipes, by what they can be used for.
function Matches.skills(core)
    local profile = core.profiles:localProfile(core.character)
    local skills = { gear = {}, enchants = {} }
    local owned = {}
    for _, row in ipairs(profile and profile.professions and profile.professions.values or {}) do
        owned[row.id] = true
    end
    for profession, group in pairs(profile and profile.recipes or {}) do
        if owned[profession] then
            for spell, entry in pairs(group.values) do
                local id = entry.output and addon.Profile.id(entry.output.item)
                local recipe = { spell = spell, profession = profession, id = id, output = entry.output }
                if id then
                    skills.gear[#skills.gear + 1] = recipe
                    if profession == LEATHERWORKING then
                        for order, kit in ipairs(kits) do
                            if kit == id then
                                skills.kits = skills.kits or {}
                                skills.kits[order] = recipe
                            end
                        end
                    end
                elseif profession == ENCHANTING and type(entry.name) == "string" then
                    for _, pair in ipairs(enchantSlots) do
                        if entry.name:find(pair[1], 1, true) == 1 then
                            skills.enchants[pair[2]] = true
                            skills.enchanter = true
                            break
                        end
                    end
                end
            end
        end
    end
    table.sort(skills.gear, function(a, b)
        return a.id < b.id
    end)
    return skills
end

local function quality(platform, id)
    local items = platform.api.C_Item
    return platform:read(items and items.GetItemQualityByID, id)
end

local function gearLevelFits(item, level, rank)
    if item.minLevel > level or item.minLevel < level - Matches.window then
        return false
    end
    return rank == UNCOMMON or rank == RARE and level >= Matches.rareLevel or false
end

-- The pieces the player can make for one member: for an empty place, or much
-- better than the worn one.
local function gearFor(core, member, loadout, skills, step, state)
    local upgrades, best = core.upgrades, {}
    for _, recipe in ipairs(skills.gear) do
        step()
        local item, reason = upgrades:resolve(tostring(recipe.id), true)
        if reason == "upgradeLoading" then
            state.pending = state.pending + 1
        end
        local slots = item
            and item.transferable
            and not item.bagKind
            and addon.Upgrade.slotOptions(item.invType)
        if slots and gearLevelFits(item, member.level, quality(core.platform, recipe.id)) then
            -- A comparison costs far more than a look at the recipe.
            step(10)
            local result = upgrades:measure(tostring(recipe.id), loadout)
            -- What another member may wear is inferred, so the comparison stays
            -- open on that: enough to ask, never shown as a number.
            local slot = result and (result.delta or 0) > 0 and result.slot
            local worn = slot and loadout.equipment[slot]
            local empty = worn == false
            local old = worn and (result.gainPercent or 0) >= addon.EquipmentChoices.much
            -- A two-hand weapon in place of a pair is not an empty hand.
            if slot and (empty or old) then
                local known = best[slot]
                if not known or result.delta > known.delta then
                    best[slot] = {
                        kind = empty and "gear" or "old",
                        slot = slot,
                        delta = result.delta,
                        item = recipe.id,
                        recipe = recipe,
                    }
                end
            end
        end
    end
    local rows = {}
    for _, slot in ipairs(addon.EquipmentChoices.slots) do
        rows[#rows + 1] = best[slot]
    end
    return rows
end

-- The bags the player can make, read once for all the members.
local function sewn(core, skills, step, state)
    local bags = {}
    for _, recipe in ipairs(skills.gear) do
        step()
        local item, reason = core.upgrades:resolve(tostring(recipe.id), true)
        if reason == "upgradeLoading" then
            state.pending = state.pending + 1
        end
        if item and item.bagKind then
            bags[#bags + 1] = { recipe = recipe, item = item }
        end
    end
    return bags
end

-- A bag for who wears a smaller one or has a free place, when no quest gives them
-- one as large: what one gets alone comes first.
local function bagFor(member, profile, bags)
    local known = type(profile.combat) == "table" and profile.combat.bags
    if type(known) ~= "table" then
        return
    end
    local best
    for _, bag in ipairs(bags) do
        local size = bag.item.capacity
        if
            addon.BagUpgrade.givable(bag.item, member.level)
            and size > math.max(known.size, known.quest)
            and (not best or size > best.item.capacity)
        then
            best = bag
        end
    end
    return best and { kind = "bag", worn = known.size, item = best.recipe.id, recipe = best.recipe }
end

local function bare(piece)
    local enchant = piece and piece.permanentEnchant
    return type(enchant) == "table" and enchant.state == "known" and enchant.value == 0
end

local function bareSlots(loadout, slots, allowed)
    local result = {}
    for _, slot in ipairs(slots) do
        if (not allowed or allowed[slot]) and bare(loadout.equipment[slot]) then
            result[#result + 1] = slot
        end
    end
    return result
end

local function kitFor(member, loadout, skills)
    local slots = skills.kits and bareSlots(loadout, kitSlots) or {}
    if #slots == 0 then
        return
    end
    for order, id in ipairs(kits) do
        local recipe = skills.kits[order]
        if recipe and kitLevels[order] <= member.level then
            return { kind = "kit", slots = slots, count = #slots, item = id, recipe = recipe }
        end
    end
end

--- Whether a member's shared pieces are recent enough to propose something.
local function recent(profile, at)
    local newest = 0
    for _, row in pairs(profile.equipment or {}) do
        newest = math.max(newest, type(row) == "table" and row.observedAt or 0)
    end
    return at - newest <= Matches.freshness
end

local function give(core, step, state, at)
    local rows, skills = {}, Matches.skills(core)
    state.recipes = #skills.gear > 0 or skills.enchanter or false
    local bags = sewn(core, skills, step, state)
    for _, member in ipairs(core:visibleMembers() or {}) do
        local own = member.guid == core.character or core.profiles:localProfile(member.guid)
        local profile = not own and state.recipes and core.profiles:memberProfile(member.guid)
        if profile and profile.equipment and addon.isInteger(member.level, 1, 60) and recent(profile, at) then
            step()
            local loadout = core.upgrades:loadout(member)
            if loadout and loadout.equipment and loadout.context then
                local list = gearFor(core, member, loadout, skills, step, state)
                list[#list + 1] = bagFor(member, profile, bags)
                list[#list + 1] = kitFor(member, loadout, skills)
                if skills.enchanter and member.level >= Matches.enchantLevel then
                    local slots = bareSlots(loadout, enchantOrder, skills.enchants)
                    if #slots > 0 then
                        list[#list + 1] = { kind = "enchant", slots = slots, count = #slots }
                    end
                end
                for _, row in ipairs(list) do
                    row.guid = member.guid
                    if row.recipe then
                        row.materials = Matches.materials(
                            core.platform,
                            row.recipe.output,
                            row.kind == "kit" and row.count or 1
                        )
                    end
                    rows[#rows + 1] = row
                end
            end
        end
    end
    return rows
end

--- What members asked for by themselves: a recipe the player holds a copy of
--- and the open help requests. Quick enough to read at each refresh.
function Matches.asked(core, at)
    local rows = {}
    local exchange = core.recipes
    for _, entry in ipairs(exchange and exchange:find("W") or {}) do
        if entry.active and entry.owner ~= core.character and entry.recipe then
            local entity = entry.owner .. "/" .. entry.row.spell
            local wish, _, copy = addon.RecipeDemand.wish(exchange, entity, at)
            if wish then
                local bags = exchange:inventory("bags")
                rows[#rows + 1] = {
                    kind = "recipe",
                    guid = entry.owner,
                    item = copy.item or entry.recipe.item,
                    wish = wish,
                    bank = not (bags and bags.recipes and bags.recipes[wish.spell]),
                }
            end
        end
    end
    local groups = core.groups
    if groups and groups:ready() then
        for _, entry in ipairs(groups:board(at)) do
            if entry.row.kind == "help" and not entry.own and entry.dashboard then
                rows[#rows + 1] = { kind = "help", guid = entry.row.owner, key = entry.key, row = entry.row }
            end
        end
    end
    return rows
end

--- The rows of the page: what was asked first, who is online before the
--- others, at most `perMember` rows each and `bags` rows of bags, the smallest
--- worn first.
function Matches.arrange(core, asked, found)
    local rows, seen = {}, {}
    for _, list in ipairs({ asked, found }) do
        for _, row in ipairs(list) do
            local member = core.roster.members[row.guid]
            if member then
                row.member = member
                row.online = member.presence ~= nil and member.presence ~= "memberStatusOffline"
                rows[#rows + 1] = row
            end
        end
    end
    local place = {}
    for index, row in ipairs(rows) do
        place[row] = index
    end
    local function wanted(row)
        return (row.kind == "help" or row.kind == "recipe") and 0 or row.online and 1 or 2
    end
    table.sort(rows, function(a, b)
        local first, second = wanted(a), wanted(b)
        if first ~= second then
            return first < second
        elseif weight[a.kind] ~= weight[b.kind] then
            return weight[a.kind] < weight[b.kind]
        elseif a.kind == "bag" and a.worn ~= b.worn then
            return a.worn < b.worn
        end
        return place[a] < place[b]
    end)
    local kept, bags = {}, 0
    for _, row in ipairs(rows) do
        local count = seen[row.guid] or 0
        local room = row.kind ~= "bag" or bags < Matches.bags
        if room and count < Matches.perMember and #kept < Matches.limit then
            bags = bags + (row.kind == "bag" and 1 or 0)
            seen[row.guid] = count + 1
            kept[#kept + 1] = row
        end
    end
    return kept
end

--- For each worn place the best piece an artisan of the guild makes, next to
--- the best one the player gets alone (`saved`: the last list of
--- Equipaggiamento, by slot). The strongest first; the bag, that has no score, is
--- the last one, and never too much for the `level` of the player.
function Matches.receive(offers, saved, level)
    local bySlot, rows, bag = {}, {}, nil
    for _, offer in ipairs(offers) do
        local result = offer.comparison
        local slot = result and result.slot
        if result and addon.ComparisonPresentation.metric(result) == "capacity" then
            if
                level
                and addon.BagUpgrade.givable(result.item, level)
                and (not bag or result.deltaRaw > bag.offer.comparison.deltaRaw)
            then
                bag = { slot = "bags", offer = offer, alone = saved and saved.bags }
            end
        elseif slot then
            local row = bySlot[slot]
            if not row then
                row = { slot = slot, offer = offer, alone = saved and saved[slot] }
                bySlot[slot], rows[#rows + 1] = row, row
            elseif result.delta > row.offer.comparison.delta then
                row.offer = offer
            end
        end
    end
    table.sort(rows, function(a, b)
        local first, second = a.offer.comparison.delta, b.offer.comparison.delta
        if first ~= second then
            return first > second
        end
        return a.slot < b.slot
    end)
    for index = #rows, Matches.offers + 1, -1 do
        rows[index] = nil
    end
    rows[#rows + 1] = bag
    return rows
end

local Service = {}
Service.__index = Service

function Matches.new(core)
    return setmetatable({ core = core, found = {}, offers = {} }, Service)
end

local function current(self)
    return self.owner == self.core.character and self.revision == self.core.upgrades.revision
end

--- True while something is still being read for the first time.
function Service:working()
    return self.done ~= true
end

--- One slice of the work, called while the page is open. Returns true when
--- the rows changed.
function Service:advance(now)
    local core = self.core
    local at = core:verified() and core.platform:serverTime()
    if not at then
        return false
    end
    if not self.worker and (not current(self) or now >= (self.nextAt or 0)) then
        self.owner, self.revision = core.character, core.upgrades.revision
        local state = { pending = 0 }
        self.state = state
        self.offerScan, self.offersReady = nil, false
        self.worker = coroutine.create(function()
            local count = 0
            return give(core, function(cost)
                count = count + (cost or 1)
                if count > 40 then
                    count = 0
                    coroutine.yield()
                end
            end, state, at)
        end)
    end
    if not self.worker then
        return false
    end
    if not self.offersReady then
        local rows, pending
        self.offerScan, rows, pending = core.upgrades:offersChunk(self.offerScan, false)
        if not self.offerScan then
            self.offersReady, self.offers = true, rows
            self.state.pending = self.state.pending + (pending or 0)
        end
        return false
    end
    core.upgrades.budget = 8
    local ok, rows = coroutine.resume(self.worker)
    core.upgrades.budget = nil
    if ok and coroutine.status(self.worker) ~= "dead" then
        return false
    end
    self.worker = nil
    if ok then
        self.found, self.done = rows, true
    else
        addon.fault(rows)
    end
    -- Items still loading are asked again soon, the rest once in a while.
    self.nextAt = now + (self.state.pending > 0 and 4 or 60)
    self.recipes = self.state.recipes
    return true
end

function Service:rows(at)
    return Matches.arrange(self.core, Matches.asked(self.core, at), self.done and self.found or {})
end
