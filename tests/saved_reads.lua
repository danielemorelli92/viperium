local addon, World, equal, test, copy = ...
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

-- The next session: the saved variables come back as new tables.
local function relog(core)
    Cache.save(core)
    local record = core.private:record()
    record.itemReads = copy(record.itemReads)
    return record.itemReads
end

test("the item reads of a session become text once, at logout", function()
    local core = reader()
    local first, second = read(501), read(502)
    Cache.rememberItem(core, 501, first)
    Cache.rememberItem(core, 502, second)
    local store = core.private:record().itemReads
    equal(store.items[501].item, nil)
    -- Until then a read is the item itself, not a copy made from the text.
    equal(Cache.item(core, 501), first)
    equal(first.savedRead, nil)
    store = relog(core)
    equal(type(store.items[501].item), "string")
    equal(type(store.items[502].item), "string")
    equal(store.count, 2)
    local back = Cache.item(core, 501)
    assert(back ~= first)
    equal(back.savedRead, true)
    back.savedRead = nil
    local text = store.items[501].item
    for key, value in pairs(first) do
        if type(value) ~= "table" then
            equal(back[key], value, key)
        end
    end
    equal(back.stats.armor, first.stats.armor)
    equal(back.effects[1].text, first.effects[1].text)
    -- Read back once, and not written again while it stays the same.
    equal(Cache.item(core, 501), back)
    store = relog(core)
    equal(store.items[501].item, text)
    -- A read that a newer one replaces is written as the newer one.
    local newer = read(501)
    newer.stats.attackPower = 40
    Cache.rememberItem(core, 501, newer)
    relog(core)
    equal(Cache.item(core, 501).stats.attackPower, 40)
    equal(core.private:record().itemReads.count, 2)
end)

test("a read is written in the saved variables only when it is plain data", function()
    local core = reader()
    local odd = read(501)
    odd.effects[1].read = function() end
    Cache.rememberItem(core, 501, odd)
    Cache.rememberItem(core, 502, read(502))
    equal(Cache.item(core, 501), odd)
    relog(core)
    equal(Cache.item(core, 501), nil)
    equal(Cache.item(core, 502).id, 502)
    equal(core.private:record().itemReads.count, 1)
end)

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
    local store = relog(core)
    -- At level 60 the scan of two builds looks at 1,200 items.
    assert(Cache.itemLimit >= 1300)
    assert(store.count >= Cache.itemLimit, "only " .. store.count .. " reads are left")
    assert(#store.strings < 300, #store.strings .. " shared words")
    local item = Cache.item(core, last)
    equal(item.name, "Oggetto numero " .. last)
    equal(item.link, read(last).link)
end)
