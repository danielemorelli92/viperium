local addon, World, equal, test = ...
local Cache = addon.ReadCache

local function reader()
    local world = World.new()
    local player = world:player("Reader", 1)
    player.level = 40
    local core = world:connect(player)
    core.platform.api.GetLocale = function()
        return player.language or "itIT"
    end
    world:step(1)
    return core, player
end

-- What UpgradeReader.item gives, as far as the store looks at it.
local function read(id)
    return {
        id = id,
        name = "Oggetto numero " .. id,
        link = ("|cff0070dd|Hitem:%d::::::::40:::::|h[Oggetto numero %d]|h|r"):format(id, id),
        invType = "INVTYPE_CHEST",
        tooltipComplete = true,
        stats = { armor = id % 90, attackPower = 12 },
        effects = { { text = "Equip: +30 Attack Power.", state = "counted" } },
    }
end

test("an item read without its whole tooltip is used but not saved", function()
    local core = reader()
    local item = read(501)
    Cache.rememberItem(core, 501, item)
    equal(Cache.item(core, 501).stats.attackPower, 12)
    -- The line of an effect whose text the client has not loaded yet.
    item = read(502)
    item.effects[2] = { text = "?", state = "unknown" }
    Cache.rememberItem(core, 502, item)
    equal(Cache.item(core, 502), nil)
    item = read(503)
    item.tooltipComplete = nil
    Cache.rememberItem(core, 503, item)
    equal(Cache.item(core, 503), nil)
end)

test("the saved item reads follow the language of the game", function()
    local core, player = reader()
    Cache.rememberItem(core, 501, read(501))
    assert(Cache.item(core, 501))
    player.language = "enUS"
    equal(Cache.item(core, 501), nil)
end)

test("hundreds of new items leave the saved reads and their shared words within bounds", function()
    local core = reader()
    local last = 1000 + Cache.itemLimit * 2
    for id = 1001, last do
        Cache.rememberItem(core, id, read(id))
    end
    local store = core.private:record().itemReads
    assert(store.count >= Cache.itemLimit, "only " .. store.count .. " reads are left")
    assert(#store.strings < 300, #store.strings .. " shared words")
    local item = Cache.item(core, last)
    equal(item.name, "Oggetto numero " .. last)
    equal(item.link, read(last).link)
end)
