-- The rows on an item of the game (GainTooltip).
local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

local function start()
    local hooks = {}
    local game = Game.start(addon, World, {
        guild = true,
        before = function(game)
            local env = game.env
            env.TooltipDataProcessor = {
                AddTooltipPostCall = function(_, run)
                    hooks.post = run
                end,
            }
            env.Enum = setmetatable({ TooltipDataType = { Item = 0 } }, { __index = env.Enum })
        end,
    })
    local tip = game.env.GameTooltip
    function tip:AddLine(text)
        self.said[#self.said + 1] = text
    end
    function tip:AddDoubleLine(left, right)
        self.said[#self.said + 1] = left .. ": " .. right
    end
    local function hover(link, id)
        tip.said = {}
        function tip.GetItem()
            return "item", link
        end
        hooks.post(tip, { id = id })
        return table.concat(tip.said, "; ")
    end
    return game, hover, hooks
end

-- The second talent group of the player: a tank beside the damage build.
local function secondBuild(game)
    local core = game.core
    local profiles = core.profiles
    profiles.buildSnapshot = { combat = profiles:localProfile(core.character).combat }
    profiles.otherBuild = {
        buildStatus = "committed",
        talents = { values = {}, observedAt = 1 },
        combat = { name = "Protection", role = "TANK", skills = {}, observedAt = 1 },
    }
    core.upgrades:dirty(true)
end

local function linkOf(game, id)
    return (select(2, game.env.C_Item.GetItemInfo(id)))
end

-- Every piece of the dungeons and every choice of Equipaggiamento: what the page
-- writes is what the tooltip says. Answers how many were compared.
local function sameAsPages(game, hover)
    local files, core, ui = game.runtime, game.core, game.ui
    local brief, loot, board = files.ComparisonPresentation.brief, 0, 0
    local function check(page, id, link, value, note)
        value = value ~= "0%" and value or nil
        local said = hover(link, id)
        local words = said:match("^Per te: ([^;]*)")
        words = words ~= "il tuo è meglio" and words or nil
        local expected = value and (note and note .. " " or "") .. value
        if words ~= expected then
            error(("%s %d: page %s, tooltip %s"):format(page, id, tostring(expected), said))
        end
    end
    local upgrades = files.DungeonUpgrades.of(core)
    for key in pairs(files.DungeonData.instances) do
        local items = files.DungeonCatalogue.equipment(key) or {}
        for _ = 1, 400 do
            upgrades:measure(items)
            if upgrades:done(items) then
                break
            end
        end
        for _, id in ipairs(items) do
            local row = assert(upgrades.values[id] ~= nil) and upgrades.values[id] or nil
            local note = row and files.DungeonLoot.note(row, upgrades.builds.second ~= nil)
            check(key, id, linkOf(game, id), row and brief(row.comparisonResult), note)
            loot = loot + 1
        end
    end
    if not ui:onScreen() then
        ui:show()
    end
    ui:navigate("upgrades")
    game.wait(function()
        return ui.upgrades and not ui.upgrades.initial and (ui.upgrades.pending or 0) == 0
    end, 300)
    game.tick(3)
    for _, slot in ipairs(ui.upgrades.boardModel.slots) do
        for _, choice in ipairs(slot.all) do
            local note = files.ComparisonPresentation.buildNote(choice.result)
            -- Equipaggiamento has one list: of a piece in the bags it does not say the
            -- build, which is the one in play.
            if choice.owned and upgrades.builds.second then
                note = upgrades.builds.label
            end
            check(slot.slot, choice.id, choice.link, brief(choice.result), note)
            board = board + 1
        end
    end
    return loot, board
end

test("gain tooltip: the number is that of the pages, with one build and with two", function()
    local game, hover = start()
    local loot, board = sameAsPages(game, hover)
    assert(loot > 1900 and board > 30, loot .. " " .. board)
    -- With one build a piece of the loot has one gain: nothing to put in order.
    for _, row in pairs(game.runtime.DungeonUpgrades.of(game.core).values) do
        assert(not row or #row.builds == 1)
    end
    secondBuild(game)
    game.tick(3)
    loot, board = sameAsPages(game, hover)
    assert(loot > 1900 and board > 30, loot .. " " .. board)
end)

test("gain tooltip: what each case says", function()
    local game, hover = start()
    local files, core, env = game.runtime, game.core, game.env
    local service, items = core.upgrades, env.C_Item
    local function say(id, link)
        return hover(link or linkOf(game, id), id)
    end
    equal(say(3), "Per te: +10,3%")
    equal(say(6), "Per te: il tuo è meglio")
    assert(say(357):match("^Per te: come Tank %+[%d,]+%%$"), say(357))
    -- The best pieces of the build, by the list they are in.
    local pieces = { [3] = "pre", [4] = "raid", [5] = "both", [6] = "raid", [10] = "pre" }
    function files.PreRaid.mine()
        return pieces
    end
    service:dirty(true)
    equal(say(3), "Per te: +10,3%; Percorso BIS: pre-raid")
    assert(say(4):find("^Per te: %+.*; Percorso BIS: raid$"), say(4))
    assert(say(5):find("^Per te: %+.*; Percorso BIS: pre%-raid e raid$"), say(5))
    -- Percorso BIS comes at level 56.
    local unitLevel = core.platform.api.UnitLevel
    core.platform.api.UnitLevel = function()
        return 55
    end
    equal(say(3), "Per te: +10,3%")
    core.platform.api.UnitLevel = unitLevel
    -- Worn: only the list. No better: only that.
    equal(say(10), "Percorso BIS: pre-raid")
    equal(say(6), "Per te: il tuo è meglio")
    -- Grey and white pieces, and what is not equipment.
    local quality = items.GetItemQualityByID
    function items.GetItemQualityByID()
        return 1
    end
    equal(say(3), "")
    items.GetItemQualityByID = quality
    equal(say(3), "Per te: +10,3%; Percorso BIS: pre-raid")
    local instant = items.GetItemInfoInstant
    function items.GetItemInfoInstant(id)
        return id, nil, nil, "", 1, 0, 0
    end
    equal(say(39), "")
    items.GetItemInfoInstant = instant
    -- What the character cannot wear, also when it is on the list.
    local usable = env.C_PlayerInfo.CanUseItem
    function env.C_PlayerInfo.CanUseItem()
        return false
    end
    service.items, service.olderItems = {}, nil
    service:dirty(true)
    equal(say(3), "")
    env.C_PlayerInfo.CanUseItem = usable
    service:dirty(true)
    equal(say(3), "Per te: +10,3%; Percorso BIS: pre-raid")
    -- Equipment that is being put on: nothing until it is read.
    core.profiles.equipmentComparisonPending = true
    equal(say(3), "")
    core.profiles.equipmentComparisonPending = nil
end)

test("gain tooltip: a piece the client is loading says nothing, then its worth", function()
    local game, hover = start()
    local service, Order = game.core.upgrades, game.runtime.Order
    local resolve, link, loading = service.resolve, linkOf(game, 3), true
    function service:resolve(query, ...)
        if loading and Order.item(query) == 3 then
            return nil, "upgradeLoading"
        end
        return resolve(self, query, ...)
    end
    equal(hover(link, 3), "")
    loading = false
    service.arrivalRevision = (service.arrivalRevision or 0) + 1
    game.world.now = game.world.now + 1
    equal(hover(link, 3), "Per te: +10,3%")
end)

test("gain tooltip: a suffix counts with its own statistics", function()
    local game, hover = start()
    local items = game.env.C_Item
    local stats = items.GetItemStats
    function items.GetItemStats(query)
        local found = stats(query)
        if type(query) == "string" and query:find("item:3::::::1201:", 1, true) then
            found = { ITEM_MOD_STRENGTH_SHORT = 60, RESISTANCE0_NAME = 90 }
        end
        return found
    end
    local plain = linkOf(game, 3)
    local bear = plain:gsub("item:3::::::::", "item:3::::::1201::")
    local info = items.GetItemInfo
    function items.GetItemInfo(query)
        local found = { info(query) }
        if type(query) == "string" and query:find("item:3::::::1201:", 1, true) then
            found[2] = bear
        end
        return unpack(found, 1, 14)
    end
    local a, b = hover(plain, 3), hover(bear, 3)
    equal(a, "Per te: +10,3%")
    assert(b:find("^Per te: %+") and b ~= a, b)
end)

test("gain tooltip: a piece is compared once, until something changes", function()
    local game, hover = start()
    local core, service, gains = game.core, game.core.upgrades, game.ui.wishCapture.gains
    local link, other = linkOf(game, 3), linkOf(game, 4)
    for _ = 1, 100 do
        equal(hover(link, 3), "Per te: +10,3%")
    end
    equal(gains.made, 1)
    -- A potion in the bags changes nothing.
    service:bagChanged()
    hover(link, 3)
    equal(gains.made, 1)
    -- In a fight only what is known.
    local inCombat = core.platform.inCombat
    function core.platform.inCombat()
        return true
    end
    equal(hover(link, 3), "Per te: +10,3%")
    equal(hover(other, 4), "")
    equal(gains.made, 1)
    core.platform.inCombat = inCombat
    -- Another worn piece: counted again.
    local waist
    for index, slot in ipairs(game.runtime.Profile.slots) do
        waist = slot == "WaistSlot" and index or waist
    end
    game.player.equipment.WaistSlot = { id = 3, link = link }
    core.profiles:equipmentChanged(waist)
    game.tick(5)
    equal(hover(link, 3), "")
    equal(gains.made, 1)
    hover(other, 4)
    equal(gains.made, 2)
    game.player.equipment.WaistSlot = nil
    core.profiles:equipmentChanged(waist)
    game.tick(5)
    equal(hover(link, 3), "Per te: +10,3%")
    equal(gains.made, 3)
    -- The switch in Opzioni: no row and no comparison.
    core.settings.gainRows = false
    equal(hover(link, 3), "")
    equal(hover(linkOf(game, 5), 5), "")
    equal(gains.made, 3)
end)

test("gain tooltip: an owned piece is compared with the worn one, another with the best owned", function()
    local game, hover = start()
    local core, service, items = game.core, game.core.upgrades, game.env.C_Item
    -- Belts by their strength, and one that only a tank wants.
    local strength, stats = { [3] = 10, [17] = 20, [31] = 30, [45] = 40 }, items.GetItemStats
    function items.GetItemStats(query)
        local id = type(query) == "number" and query or game.runtime.Order.item(query)
        if id == 59 then
            return { ITEM_MOD_STAMINA_SHORT = 60, RESISTANCE0_NAME = 900 }
        elseif strength[id] then
            return { ITEM_MOD_STRENGTH_SHORT = strength[id], RESISTANCE0_NAME = 50 }
        end
        return stats(query)
    end
    local instant = items.GetItemInfoInstant
    for id in pairs({ [3] = 1, [17] = 1, [31] = 1, [45] = 1, [59] = 1 }) do
        equal(select(4, instant(id)), "INVTYPE_WAIST")
    end
    local function belt(id)
        return hover(linkOf(game, id), id)
    end
    local function container(...)
        local slots = {}
        for index, id in ipairs({ ... }) do
            slots[index] = { id = id, link = linkOf(game, id), count = 1 }
        end
        return { complete = true, observedAt = 1, containers = { { slots = slots } } }
    end
    local record = core.private:record()
    record.bags, record.bank = container(3), container(31)
    service:dirty(true)
    assert(belt(3):find("^Per te: %+"), belt(3))
    assert(belt(31):find("^Per te: %+"), belt(31))
    -- Better than what is worn, not than the one in the bank.
    equal(belt(17), "Per te: il tuo è meglio")
    assert(belt(45):find("^Per te: %+"), belt(45))
    -- The belt of the tank is no worse than "the own one": it is the own one.
    record.bags, record.bank = container(59, 45), container()
    for index, slot in ipairs(game.runtime.Profile.slots) do
        if slot == "WaistSlot" then
            game.player.equipment.WaistSlot = { id = 45, link = linkOf(game, 45) }
            core.profiles:equipmentChanged(index)
        end
    end
    game.tick(5)
    record.bags, record.bank = container(59), container(17)
    secondBuild(game)
    equal(belt(59), "")
    equal(belt(17), "Per te: il tuo è meglio")
end)
