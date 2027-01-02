local addon, World, equal, test = ...
local Model, Reader = addon.RecipeExchangeModel, addon.RecipeItemReader
local prefix = addon.RecipeExchange.prefix

local mappings = {
    [100] = { spell = 500, profession = 164, subclass = 4, rank = 150 },
    [101] = { spell = 500, profession = 164, subclass = 4, rank = 150 },
    [102] = { spell = 501, profession = 164, subclass = 4, rank = 200 },
    [103] = { spell = 502, profession = 165, subclass = 1, rank = 130 },
    [104] = { spell = 503, profession = 164, subclass = 4, rank = 130, specialized = true },
    [105] = { spell = 504, profession = 164, subclass = 4, rank = 130 },
    [106] = { spell = 505, profession = 164, subclass = 4, rank = 130 },
    [107] = { spell = 506, profession = 164, subclass = 4, rank = 120 },
}

local function connect(world, player, saved)
    local core = world:connect(player, saved)
    local api = core.platform.api
    api.Enum.ItemClass = { Recipe = 9 }
    api.Enum.ItemRecipeSubclass = { Blacksmithing = 4, Leatherworking = 1 }
    api.Enum.TooltipDataLineType = { ItemSpellTriggerLearn = 38, UsageRequirement = 43 }
    api.Enum.TooltipDataUsageRequirementType = { Skill = 2, Specialization = 13, NotAlreadyKnown = 14 }
    api.ITEM_MIN_SKILL = "Richiede %s (%d)"
    api.C_Item = {
        GetItemInfoInstant = function(item)
            local recipe = mappings[item]
            if recipe then
                return item, "", "", "", 0, 9, recipe.subclass
            end
            if item == 900 then
                return item, "", "", "", 0, 4, 1
            end
        end,
        GetItemSpell = function(item)
            -- The generic Learning spell is distinct from the actual taught recipe.
            return "Learning", item == 102 and 501 or 483
        end,
        GetItemNameByID = function(item)
            return ("Ricetta di prova %d"):format(item)
        end,
    }
    api.C_TooltipInfo = {
        GetItemByID = function(item)
            local recipe = mappings[item]
            if not recipe or (player.loading and player.loading[item]) then
                return nil
            end
            local label = ("|cffff0000Richiede Forgiatura (%d)|r"):format(recipe.rank)
            local lines = { { type = 43, requirementType = 2, leftText = label } }
            if item ~= 102 then
                lines[#lines + 1] = { type = 38, args = { { field = "spellID", intVal = recipe.spell } } }
            end
            if recipe.specialized then
                lines[#lines + 1] = { type = 43, requirementType = 13, leftText = "Specializzazione" }
            end
            return { lines = lines }
        end,
    }
    api.C_TradeSkillUI.GetProfessionInfoByRecipeID = function(spell)
        for _, recipe in pairs(mappings) do
            if recipe.spell == spell then
                return { parentProfessionID = recipe.profession }
            end
        end
    end
    api.C_TradeSkillUI.GetRecipeInfo = function(spell)
        if player.unread and player.unread[spell] then
            return nil
        end
        return { learned = player.learned and player.learned[spell] == true }
    end
    player.professionSlots = { 20 }
    player.professions = { [20] = { id = 164, name = "Forgiatura", rank = 20, maximum = 75 } }
    return core
end

local function snapshot(core, category, complete, items, observedAt)
    core.private:record()[category] = {
        complete = complete,
        observedAt = observedAt or core.platform:serverTime(),
        containers = { { slots = items or {} } },
    }
end

local function copy(item, bound)
    return { id = item, count = 1, bound = bound }
end

local function notices(core, key)
    local count = 0
    for _, row in ipairs(addon.Notifications.list(core.settings, core.character, core.platform:serverTime())) do
        if row.key == key then
            count = count + 1
        end
    end
    return count
end

test("the recipe board reuses ordering only up to the next visible expiry", function()
    local world = World.new()
    local viewer, donor = world:player("Viewer", 1), world:player("Donor", 6)
    local core = connect(world, viewer)
    world:step(4)
    local at = core.platform:serverTime()
    local listing = {
        kind = "O",
        state = "open",
        item = 100,
        spell = 500,
        profession = 164,
        revision = 1,
        changed = at + 2 - 7 * Model.day,
        expires = at + 2,
    }
    assert(core.recipes:store(donor.guid, listing))
    local visible = core.recipes:find("O")
    equal(#visible, 1)
    equal(core.recipes:find("O"), visible)
    world:step(3)
    equal(#core.recipes:find("O"), 0)
    listing = {
        kind = "O",
        state = "open",
        item = 100,
        spell = 500,
        profession = 164,
        revision = 2,
        changed = at + 3,
        expires = at + 3 + 7 * Model.day,
    }
    assert(core.recipes:store(donor.guid, listing))
    equal(#core.recipes:find("O"), 1)
end)

test(
    "recipe items identify taught spells independently of crafted products and flag specialization",
    function()
        local world = World.new()
        local player = world:player("Reader", 1)
        local core = connect(world, player)
        local recipe = assert(Reader.read(core.platform, 100))
        equal(recipe.spell, 500)
        equal(recipe.rank, 150)
        equal(recipe.profession, 164)
        equal(assert(Reader.read(core.platform, 101)).spell, recipe.spell)
        equal(assert(Reader.read(core.platform, 102)).spell, 501)
        equal(assert(Reader.read(core.platform, 104)).restricted, true)
        equal(select(2, Reader.read(core.platform, 900)), "other")
        player.loading = { [100] = true }
        equal(select(2, Reader.read(core.platform, 100)), "unresolved")
        equal(Reader.itemID("|cffff0000|Hitem:100:0|h[Oggetto]|h|r"), 100)
        equal(Reader.itemID("|Hspell:500|h[Professione]|h"), nil)
    end
)

test("recipe recipient suggestions rank active wants, near-threshold proficiency, and stale data", function()
    local result = Model.rank({ rank = 150 }, {
        { guid = "excluded", requested = true, excluded = true },
        { guid = "first", requested = true, rank = 20, fresh = false },
        { guid = "a", artisan = true, rank = 155, fresh = true },
        { guid = "b", artisan = true, rank = 149, fresh = true },
        { guid = "c", artisan = true, rank = 250, fresh = true },
        { guid = "d", artisan = true, rank = 300, fresh = true },
        { guid = "e", rank = 150, fresh = true },
        { guid = "f", artisan = true, rank = 150, fresh = false },
    })
    local order = {}
    for _, candidate in ipairs(result) do
        order[#order + 1] = candidate.guid
    end
    equal(table.concat(order, ","), "first,a,b,c,d,e,f")
    equal(result[1].uncertain, true)
    equal(result[#result].tier, 5)
    equal(
        Model.rank({ rank = 150, restricted = true }, { { guid = "a", rank = 150, fresh = true } })[1].tier,
        5
    )
    equal(
        Model.rank({ rank = 150, restricted = true }, {
            { guid = "a", rank = 150, fresh = true, specialization = true, artisan = true },
        })[1].tier,
        2
    )
end)

test("native profession specialization can be matched and shared on negotiated profiles", function()
    local world = World.new()
    local artisan = world:player("Weaponsmith", 1)
    local core = connect(world, artisan)
    local api = core.platform.api
    api.Enum.SpellBookSpellBank = { Player = 0 }
    api.C_SpellBook = {
        IsSpellKnown = function(spell)
            return spell == 9787
        end,
    }
    api.C_SpecializationInfo = {
        GetSpecialization = function()
            return 1
        end,
        GetSpecializationInfo = function()
            return 11, "Fixture", nil, nil, "DAMAGER", 1
        end,
    }
    api.ITEM_REQ_SPECIALIZATION = "Richiede: %s"
    api.C_Spell = {
        GetSpellName = function(spell)
            if spell == 9787 then
                return "Armaiolo"
            end
        end,
    }
    local tooltip = api.C_TooltipInfo.GetItemByID
    api.C_TooltipInfo.GetItemByID = function(item)
        local result = tooltip(item)
        result.lines[3].leftText = "Richiede: Armaiolo"
        return result
    end
    equal(assert(Reader.read(core.platform, 104)).specialization, 9787)
    local at = core.platform:serverTime()
    local profile = { combat = assert(addon.ProfileReader.combat(core.platform, at)) }
    local Codec = addon.ProfileCodec
    local decoded = assert(Codec.decode(Codec.encode(profile, nil, 0, nil), at))
    equal(decoded.combat.specialization, 11)
    equal(decoded.combat.primary, 1)
    equal(decoded.combat.professionSpecs[9787], true)
end)

test(
    "recipe requests require readable bank and bag absence and permit a current low-skill profession",
    function()
        local world = World.new()
        local player = world:player("Requester", 1)
        local core = connect(world, player)
        world:step(4)
        snapshot(core, "bags", true)
        equal(core.recipes:publish("W", 100, 14), "recipeBankMissing")
        snapshot(core, "bank", false)
        equal(core.recipes:publish("W", 100, 14), "recipeBankMissing")
        snapshot(core, "bank", true, { copy(101, true) })
        equal(core.recipes:publish("W", 100, 14), "recipeAlreadyOwned")
        snapshot(core, "bank", true, {}, core.platform:serverTime() - Model.day - 1)
        equal(core.recipes:bankStatus(), "recipeBankOld")
        snapshot(core, "bags", true, { copy(101, false), copy(900, false) })
        equal(core.recipes:publish("W", 100, 14), "recipeAlreadyOwned")
        equal(core.recipes:publish("W", 103, 14), "recipeWrongProfession")
        player.learned = { [500] = true }
        equal(core.recipes:publish("W", 101, 14), "recipeAlreadyLearned")
        player.learned = {}
        snapshot(core, "bags", true, { copy(900, false) })
        equal(core.recipes:publish("W", 100, 14), "recipeSaved")
        equal(core.recipes:publish("W", 101, 7), "recipeDuplicate")
        equal(core.recipes:publish("W", 900, 7), "recipeNotRecipe")
        snapshot(core, "bank", true, { copy(999, true) })
        equal(core.recipes:publish("W", 102, 7), "recipeBankMissing")
    end
)

test("learned and acquired wishes close once, survive reload and reject stale snapshots", function()
    local world = World.new()
    local seeker = world:player("Seeker", 1)
    local peer = world:player("Peer", 2)
    local core, other = connect(world, seeker), connect(world, peer)
    world:step(6)
    snapshot(core, "bags", true)
    snapshot(core, "bank", true)
    equal(core.recipes:publish("W", 100, 0), "recipeSaved")
    equal(core.recipes:publish("W", 102, 7), "recipeSaved")
    world:step(8)
    local old = assert(other.recipes:rows(seeker.guid)["W:500"])
    equal(old.state, "open")
    snapshot(core, "bank", true, { copy(101, true) })
    core.recipes:recordLearning(501)
    world:step(8)
    equal(other.recipes:rows(seeker.guid)["W:500"].state, "acquired")
    equal(other.recipes:rows(seeker.guid)["W:501"].state, "learned")
    other:receive(prefix, Model.encode(old), "GUILD", seeker.name)
    equal(other.recipes:rows(seeker.guid)["W:500"].state, "acquired")
    local saved = core.db
    core = connect(world, seeker, saved)
    world:step(5)
    equal(core.recipes:rows(seeker.guid)["W:500"].state, "acquired")
    equal(#other.recipes:find("W"), 0)
end)

test(
    "explicit offers notify matching seekers and recover after offline joins without exposing containers",
    function()
        local world = World.new()
        local donor = world:player("Donor", 1)
        local seeker = world:player("Seeker", 2)
        local source, target = connect(world, donor), connect(world, seeker)
        world:step(6)
        snapshot(source, "bags", true, { copy(101, false), copy(104, true), copy(900, false) })
        snapshot(source, "bank", true, { copy(102, false) })
        snapshot(target, "bags", true)
        snapshot(target, "bank", true)
        equal(target.recipes:publish("W", 100, 7), "recipeSaved")
        world:step(7)
        local saved = target.db
        seeker.core = nil
        equal(source.recipes:publish("O", 104, 7), "recipeOfferBound")
        equal(source.recipes:publish("O", 102, 7), "recipeOfferMissing")
        equal(source.recipes:publish("O", 101, 7), "recipeSaved")
        world:step(6)
        target = connect(world, seeker, saved)
        world:step(18)
        equal(#target.recipes:find("O"), 1)
        equal(notices(target, "noticeRecipeAvailable"), 1)
        -- The next login does not tell the same offer again, a new one yes.
        saved, seeker.core = target.db, nil
        world.now = world.now + 7200
        target = connect(world, seeker, saved)
        world:step(18)
        equal(#target.recipes:find("O"), 1)
        equal(notices(target, "noticeRecipeAvailable"), 1)
        snapshot(source, "bags", true, { copy(101, false) })
        equal(source.recipes:cancel(source.recipes:rows(donor.guid)["O:500"]), "recipeSaved")
        equal(source.recipes:publish("O", 101, 7), "recipeSaved")
        world:step(40)
        equal(notices(target, "noticeRecipeAvailable"), 2)
        for _, packet in ipairs(world.traffic) do
            if packet.prefix == prefix and packet.from == donor and packet.message ~= "H" then
                local row = assert(Model.decode(packet.message, source.platform:serverTime()))
                equal(row.item, 101)
            end
        end
        snapshot(source, "bags", true)
        world:step(8)
        equal(#target.recipes:find("O"), 0)
        local at = source.platform:serverTime()
        equal(Model.decode(("D|O|learned|101|500|164|2|%d|0"):format(at), at), nil)
        target:receive(
            prefix,
            ("D|O|open|900|500|164|9|%d|%d"):format(at, at + 7 * Model.day),
            "GUILD",
            donor.name
        )
        equal(#target.recipes:find("O"), 0)
    end
)

test("recipe holders get deduplicated private alerts for both request and acquisition order", function()
    local world = World.new()
    local donor = world:player("Donor", 1)
    local seeker = world:player("Seeker", 2)
    local spectator = world:player("Spectator", 3)
    local a, b, c = connect(world, donor), connect(world, seeker), connect(world, spectator)
    world:step(5)
    snapshot(a, "bags", true)
    snapshot(a, "bank", true, { copy(105, false) })
    snapshot(b, "bags", true)
    snapshot(b, "bank", true)
    equal(b.recipes:publish("W", 105, 7), "recipeSaved")
    equal(b.recipes:publish("W", 106, 7), "recipeSaved")
    world:step(8)
    equal(notices(a, "noticeRecipeWanted"), 1)
    snapshot(a, "bags", true, { copy(106, false) })
    world:step(6)
    equal(notices(a, "noticeRecipeFound"), 1)
    equal(notices(a, "noticeRecipeWanted"), 2)
    equal(notices(c, "noticeRecipeWanted"), 0)
    local notification
    for _, row in ipairs(addon.Notifications.list(a.settings, donor.guid, a.platform:serverTime())) do
        if row.key == "noticeRecipeWanted" and row.entity == seeker.guid .. "/505" then
            notification = row
        end
    end
    assert(notification and notification.subject:find(seeker.name, 1, true))
    equal(addon.Notifications.visible(a, notification), true)
    local wish, author = addon.RecipeDemand.wish(a.recipes, notification.entity, a.platform:serverTime())
    equal(wish.item, 106)
    equal(author, seeker.guid)
    snapshot(a, "bags", true)
    world:step(5)
    equal(addon.Notifications.visible(a, notification), false)
    snapshot(a, "bags", true, { copy(105, false), copy(106, false) })
    world:step(5)
    a = connect(world, donor, a.db)
    world:step(12)
    equal(notices(a, "noticeRecipeWanted"), 2)
    equal(#b.recipes:find("O"), 0)
    for _, packet in ipairs(world.traffic) do
        if packet.prefix == prefix and packet.from == donor then
            equal(packet.message, "H")
        end
    end
end)

test(
    "the personal checklist excludes bound copies while retaining equivalent transferable copies and unknown bindings",
    function()
        local world = World.new()
        local player, donor = world:player("Learner", 1), world:player("Donor", 2)
        local core = connect(world, player)
        local api = core.platform.api
        api.Enum.ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3 }
        local binds = { [100] = 1, [101] = 2, [107] = 1 }
        api.C_Item.GetItemInfo = function(item)
            return unpack({ [1] = api.C_Item.GetItemNameByID(item), [14] = binds[item] }, 1, 14)
        end
        player.professions[20].rank, player.professions[20].maximum = 160, 225
        player.learned = { [501] = true }
        player.unread = { [505] = true }
        world:step(4)
        local at = core.platform:serverTime()
        snapshot(core, "bags", true, { copy(104, true) })
        snapshot(core, "bank", true)
        local source = addon.RecipeItems[164]
        addon.RecipeItems[164] = { 100, 101, 102, 104, 105, 106, 107 }
        local skill = core.recipes.checklist:professions(at)[1]
        local rows, status = core.recipes.checklist:rows(skill, at)
        addon.RecipeItems[164] = source
        equal(status, "recipeCatalogReading")
        equal(#rows, 3)
        equal(rows[1].recipe.spell, 500)
        equal(rows[1].recipe.item, 101)
        equal(rows[1].recipe.transferable, true)
        equal(rows[1].ready, true)
        equal(rows[3].recipe.spell, 503)
        equal(rows[3].recipe.transferable, nil)
        equal(rows[3].location, "recipeInBags")
        equal(rows[3].ready, false)

        equal(core.recipes:publish("W", 105, 14), "recipeSaved")
        assert(core.recipes:store(donor.guid, {
            kind = "O",
            state = "open",
            item = 101,
            spell = 500,
            profession = 164,
            revision = 1,
            changed = at,
            expires = at + 7 * Model.day,
        }))
        rows = core.recipes.checklist:rows(skill, at)
        equal(rows[1].offer.owner, donor.guid)
        equal(rows[2].wish.spell, 504)
        local old = core.recipes:rows(player.guid)[Model.key("W", 504)]
        equal(core.recipes:cancel(old), "recipeSaved")
        rows = core.recipes.checklist:rows(skill, at)
        equal(rows[2].wish, nil)
    end
)

test("members who log in together all get the many listings of one author", function()
    local world = World.new()
    local author, members = world:player("Author", 1), {}
    local core = connect(world, author)
    for index = 1, 12 do
        members[index] = world:player("Member" .. index, 6)
    end
    world:step(4)
    local at = core.platform:serverTime()
    for index = 1, 60 do
        assert(core.recipes:store(core.character, {
            kind = "W",
            state = index % 6 == 0 and "cancelled" or "open",
            item = 5000 + index,
            spell = 6000 + index,
            profession = 164,
            revision = 1,
            changed = at,
            expires = 0,
        }))
    end
    world:step(300)
    local from, cores = #world.traffic, {}
    for index, player in ipairs(members) do
        cores[index] = connect(world, player)
        world:setPresence(player, 1)
    end
    world:step(240)
    for _, other in ipairs(cores) do
        equal(addon.count(other.recipes:rows(core.character) or {}), 60)
    end
    -- One of them is answered at once, the others with one message to the guild.
    local whispered, asked = {}, 0
    for index = from + 1, #world.traffic do
        local packet = world.traffic[index]
        if packet.prefix == prefix and packet.from == author then
            asked = asked + (packet.message == "H" and 1 or 0)
            if packet.channel == "WHISPER" then
                whispered[packet.target] = true
            end
        end
    end
    equal(addon.count(whispered), 1)
    equal(asked, 0)
end)

test("old recipe closures leave active storage while retaining revision protection", function()
    local world = World.new()
    local core = connect(world, world:player("Author", 1))
    world:step(2)
    local at = core.platform:serverTime()
    local owner = core.character
    for index = 1, Model.limit do
        assert(core.recipes:store(owner, {
            kind = "W",
            state = "cancelled",
            item = 100,
            spell = index,
            profession = 164,
            revision = 2,
            changed = at - 31 * Model.day,
            expires = 0,
        }))
    end
    assert(core.recipes:store(owner, {
        kind = "W",
        state = "open",
        item = 100,
        spell = Model.limit + 1,
        profession = 164,
        revision = 1,
        changed = at,
        expires = 0,
    }))
    equal(core.recipes:rows(owner)["W:1"], nil)
    equal(core.recipes:row(owner, "W:1").state, "cancelled")
    equal(
        core.recipes:store(owner, {
            kind = "W",
            state = "open",
            item = 100,
            spell = 1,
            profession = 164,
            revision = 1,
            changed = at,
            expires = 0,
        }),
        false
    )
end)

test("cancellation and expiry retain revisions and permit deliberate reopening", function()
    local world = World.new()
    local player = world:player("Owner", 1)
    local core = connect(world, player)
    world:step(5)
    snapshot(core, "bags", true)
    snapshot(core, "bank", true)
    equal(core.recipes:publish("W", 102, 7), "recipeSaved")
    local first = core.recipes:find("W")[1]
    equal(core.recipes:cancel(first.row), "recipeSaved")
    equal(core.recipes:publish("W", 102, 7), "recipeSaved")
    equal(core.recipes:find("W")[1].row.revision, 3)
    world.now = world.now + 7 * Model.day
    equal(core.recipes:find("W")[1].active, false)
    equal(core.recipes:publish("W", 102, 0), "recipeSaved")
    equal(core.recipes:find("W")[1].row.revision, 4)
end)

test("recipe discoveries survive late item metadata without treating login contents as a pickup", function()
    local world = World.new()
    local player = world:player("Collector", 1)
    local core = connect(world, player)
    player.learned = { [504] = true }
    -- Another blacksmith in the guild could use what the collector finds.
    local smith = connect(world, world:player("Smith", 2))
    world:step(4)
    local seen = addon.Store.remoteProfile(core.guild, smith.character, true)
    local at = core.platform:serverTime()
    seen.professions = {
        observedAt = at,
        values = { { slot = 1, id = 164, name = "Forgiatura", rank = 120, maximum = 150, observedAt = at } },
    }
    player.loading = { [100] = true, [105] = true }
    snapshot(core, "bags", true, { copy(100, false) })
    world:step(6)
    player.loading[100] = nil
    core.recipes:itemChanged(100)
    world:step(4)
    equal(notices(core, "noticeRecipeFound"), 0)
    snapshot(core, "bags", true, { copy(100, false), copy(105, false), copy(900, false) })
    world:step(4)
    equal(notices(core, "noticeRecipeFound"), 0)
    player.loading[105] = nil
    core.recipes:itemChanged(105)
    world:step(4)
    local found = core.recipes:find("bags")
    equal(#found, 2)
    equal(found[1].recipe.item, 105)
    equal(notices(core, "noticeRecipeFound"), 1)
    local list = addon.Notifications.list(core.settings, core.character, core.platform:serverTime())
    local entry = list[#list]
    equal(
        addon.Notifications.text(entry.key, entry.subject),
        addon.L.noticeRecipeFoundNamed:format(entry.subject)
    )
end)

test("a found recipe is not announced when nobody else in the guild could use it", function()
    local world = World.new()
    local player = world:player("Loner", 1)
    local core = connect(world, player)
    local tailor = connect(world, world:player("Tailor", 2))
    world:step(4)
    local seen = addon.Store.remoteProfile(core.guild, tailor.character, true)
    local at = core.platform:serverTime()
    seen.professions = {
        observedAt = at,
        values = { { slot = 1, id = 197, name = "Sartoria", rank = 120, maximum = 150, observedAt = at } },
    }
    snapshot(core, "bags", true)
    world:step(4)
    snapshot(core, "bags", true, { copy(105, false) })
    world:step(6)
    equal(#core.recipes:find("bags"), 1)
    equal(notices(core, "noticeRecipeFound"), 0)
end)

test("a found recipe the finder can learn is announced only when somebody asked for it", function()
    local function found(prepare)
        local world = World.new()
        local player = world:player("Finder", 1)
        local core = connect(world, player)
        local smith = connect(world, world:player("Smith", 2))
        world:step(5)
        local seen = addon.Store.remoteProfile(core.guild, smith.character, true)
        local at = core.platform:serverTime()
        seen.professions = {
            observedAt = at,
            values = {
                { slot = 1, id = 164, name = "Forgiatura", rank = 120, maximum = 150, observedAt = at },
            },
        }
        snapshot(core, "bags", true)
        snapshot(smith, "bags", true)
        snapshot(smith, "bank", true)
        if prepare then
            prepare(player, smith, core)
        end
        world:step(8)
        snapshot(core, "bags", true, { copy(105, false) })
        world:step(6)
        equal(#core.recipes:find("bags"), 1)
        return notices(core, "noticeRecipeFound")
    end
    -- A smith at skill 20 will learn it later: nothing to say.
    equal(found(), 0)
    equal(
        found(function(_, smith)
            equal(smith.recipes:publish("W", 105, 7), "recipeSaved")
        end),
        1
    )
    -- Of no use to the finder: known already, or another profession.
    equal(
        found(function(player)
            player.learned = { [504] = true }
        end),
        1
    )
    equal(
        found(function(player)
            player.professions = { [20] = { id = 197, name = "Sartoria", rank = 20, maximum = 75 } }
        end),
        1
    )
end)

test("a recipe of another specialization is of no use to the finder", function()
    local world = World.new()
    local core = connect(world, world:player("Finder", 1))
    world:step(4)
    local ids = {}
    for spell, profession in pairs(addon.Profile.professionSpecializations) do
        ids[profession] = ids[profession] or {}
        table.insert(ids[profession], spell)
    end
    local own, other = ids[164][1], ids[164][2]
    local specs
    core.profiles.memberProfile = function()
        return { combat = { professionSpecs = specs } }
    end
    local recipe = { spell = 504, profession = 164, specialization = other }
    equal(core.recipes:usable(recipe), true)
    specs = { [own] = true }
    equal(core.recipes:usable(recipe), false)
    specs = { [own] = true, [other] = true }
    equal(core.recipes:usable(recipe), true)
end)

test("recipe sources name the dungeon boss or the route vendor of a pattern", function()
    local Sources, L = addon.RecipeSources, addon.L
    local drop = Sources.of({ item = 7453 })
    equal(drop.kind, "drop")
    equal(drop.name, "Baelog")
    equal(drop.place, "Uldaman")
    equal(Sources.text(drop), L.recipeSourceDrop:format("Baelog, Uldaman"))
    local vendor = Sources.of({ item = 9303 })
    equal(vendor.kind, "vendor")
    equal(Sources.text(vendor), L.recipeSourceVendor:format("Alchemist Pestlezugg, Tanaris 50.9, 27.0"))
    equal(Sources.of({ item = 1 }), nil)
    equal(#Sources.all({ item = 1 }), 0)
    equal(Sources.text(nil), nil)
    -- 13485 is a recipe item and also the spell of an enchant.
    equal(Sources.of({ item = 13485 }).name, "Magnus Frostwake")
    equal(Sources.of({ spell = 13485 }), nil)
end)

test("recipe sources cover merchants, reputations, quests, random and raid drops", function()
    local Sources, L = addon.RecipeSources, addon.L
    local function first(item)
        return Sources.text(Sources.of({ item = item }))
    end
    equal(first(15734), L.recipeSourceVendor:format("Jangdor Swiftstrider, Feralas 74.4, 42.9"))
    equal(first(276971), L.recipeSourceVendor:format("Vayn Moongaze, Zephras Isle 63.8, 36.0, Friendly"))
    equal(first(7985), L.recipeSourceQuest:format("The Art of the Imbue, Stranglethorn Vale"))
    equal(first(14489), L.recipeSourceWorld:format(52, 61))
    equal(first(279303), L.recipeSourceTrash:format("The Barrow Deeps"))
    equal(first(251332), L.recipeSourceTrainer)
    equal(first(10713), L.recipeSourceMaker:format("Engineering"))
    equal(first(5482), L.recipeSourceAllianceQuest:format("Recipe of the Kaldorei, Teldrassil"))
    equal(first(16084), L.recipeSourceVendor:format("Balai Lok'Wein, Dustwallow Marsh 36.5, 30.5"))
    equal(first(251738), L.recipeSourceUnfound)
    equal(first(2697), L.recipeSourceAlliance:format("Kendor Kabonka, Stormwind City"))
    equal(Sources.of({ item = 22703 }).kind, "reputation")
    equal(first(22703), L.recipeSourceReputation:format("Argent Dawn, Exalted"))
    local function brief(item)
        return Sources.brief(Sources.of({ item = item }))
    end
    equal(brief(15734), "Venditore, Feralas")
    equal(brief(14489), "Nemici di livello 52-61")
    equal(brief(2697), "Asta (solo Alliance)")
    equal(brief(251332), L.recipeSourceTrainer)
    equal(brief(1), nil)
    equal(Sources.dropsIn({ item = 7453 }, "Uldaman"), true)
    equal(Sources.dropsIn({ item = 7453 }, "Maraudon"), false)
end)

test("a dungeon without a boss is told once, and a raid after the other places", function()
    local Sources = addon.RecipeSources
    local function places(item)
        local list = {}
        for index, row in ipairs(Sources.all({ item = item })) do
            list[index] = row.place or "-"
        end
        return table.concat(list, ", ")
    end
    -- The table only says that the common enemies of the world drop it.
    equal(places(11615), "Blackrock Depths, -")
    equal(Sources.of({ item = 251340 }).place, "Ragefire Chasm")
    -- The table names the common enemies of the same dungeon.
    equal(places(251452), "Dire Maul (North)")
    equal(places(279295), "Hyjal Summit, The Barrow Deeps")
    equal(places(12717), "Blackrock Spire, Blackrock Spire, Blackrock Spire, The Barrow Deeps")
    equal(places(279314), "The Barrow Deeps")
    -- The group that goes there is told of it all the same.
    for item, dungeon in pairs({ [251452] = "Dire Maul (North)", [279295] = "The Barrow Deeps" }) do
        equal(Sources.dropsIn({ item = item }, dungeon), true)
    end
end)

test("every recipe of the catalogue has a source and a text", function()
    local Sources = addon.RecipeSources
    local total = 0
    for _, ids in pairs(addon.RecipeItems) do
        for _, item in ipairs(ids) do
            local rows = Sources.all({ item = item })
            total = total + 1
            assert(#rows >= 1 and #rows <= Sources.limit, item)
            for _, row in ipairs(rows) do
                local text = Sources.text(row)
                assert(type(text) == "string" and not text:find("%", 1, true), item)
            end
        end
    end
    equal(total, 1701)
end)

test("a merchant the guild saw selling a recipe comes before the published sources", function()
    local Sources = addon.RecipeSources
    local core = {
        platform = {
            api = {
                C_Map = {
                    GetMapInfo = function(map)
                        return { name = "Map " .. map }
                    end,
                },
            },
            read = function(_, run, ...)
                return run(...)
            end,
            plain = function(_, value)
                return value
            end,
        },
        fieldData = {
            seen = function(_, kind, item)
                return kind == "R" and item ~= 15734 and { price = 5, npc = item == 9303 and 2 or 1 } or nil
            end,
            npc = function(_, id)
                return id == 1 and { name = "Test Merchant", map = 1413 }
                    or { name = "Glyx Brewright", map = 1434 }
            end,
        },
    }
    for _, item in ipairs({ 7453, 2697, 1 }) do
        local row = Sources.of({ item = item }, core)
        equal(row.name, "Test Merchant")
        equal(row.place, "Map 1413")
    end
    -- An Alliance merchant no longer matters.
    equal(#Sources.all({ item = 2697 }, core), 1)
    -- One already known keeps its own row, now first and only once.
    local rows, count = Sources.all({ item = 9303 }, core), 0
    equal(rows[1].name, "Glyx Brewright")
    for _, row in ipairs(rows) do
        count = count + (row.name == "Glyx Brewright" and 1 or 0)
    end
    equal(count, 1)
    equal(Sources.of({ item = 15734 }, core).name, "Jangdor Swiftstrider")
    -- The shared rows of the table are left as they were.
    equal(Sources.of({ item = 7453 }).name, "Baelog")
end)

test("the missing checklist uses the saved learned recipes at login and updates them in place", function()
    local world = World.new()
    local player = world:player("Learner", 1)
    local core = connect(world, player)
    local api = core.platform.api
    api.Enum.ItemBind = { None = 0, OnAcquire = 1, OnEquip = 2, OnUse = 3 }
    api.C_Item.GetItemInfo = function(item)
        return unpack({ [1] = api.C_Item.GetItemNameByID(item), [14] = 2 }, 1, 14)
    end
    player.professions[20].rank, player.professions[20].maximum = 160, 225
    -- The profession window is closed: the client cannot tell what is learned.
    player.unread = { [500] = true, [501] = true, [504] = true, [505] = true, [506] = true }
    world:step(4)
    snapshot(core, "bags", true)
    snapshot(core, "bank", true)
    local source = addon.RecipeItems[164]
    addon.RecipeItems[164] = { 100, 101, 102, 105, 106, 107 }
    local checklist = core.recipes.checklist
    local function settle()
        for _ = 1, 8 do
            world:step(4)
            checklist:preload(core.platform:time())
        end
        local skill = checklist:professions(core.platform:time())[1]
        return checklist:rows(skill, core.platform:serverTime())
    end
    local function spells(rows)
        local found = {}
        for _, row in ipairs(rows) do
            found[#found + 1] = row.recipe.spell
        end
        table.sort(found)
        return table.concat(found, ",")
    end

    -- First time, nothing saved: the unknown recipes stay out and the page
    -- offers to open the profession once.
    local rows, status, initial = settle()
    equal(spells(rows), "")
    equal(status, "recipeLearnedUnknown")
    equal(initial, false)

    -- The window is read once (MemberProfiles saves the set): the list
    -- completes in place, the job is not read again.
    local job = checklist.jobs[164]
    local profile = addon.Store.profile(core.db, core.identity.key, core.identity.guid, true)
    profile.recipes = { [164] = { name = "Forgiatura", values = { [501] = { name = "Nota" } } } }
    core.recipes:learnedChanged()
    local skill = checklist:professions(core.platform:time())[1]
    rows, status, initial = checklist:rows(skill, core.platform:serverTime())
    equal(checklist.jobs[164], job)
    equal(job.input, nil)
    equal(spells(rows), "500,504,505,506")
    equal(status, nil)
    equal(initial, false)

    -- A later login with the saved set: the full list at once, no unknowns.
    core.recipes.checklist = addon.RecipeChecklist.new(core.recipes)
    checklist = core.recipes.checklist
    rows, status, initial = settle()
    equal(spells(rows), "500,504,505,506")
    equal(status, nil)
    equal(initial, false)

    -- The player opens the window: live reads update the list in place.
    job = checklist.jobs[164]
    player.unread = nil
    player.learned = { [501] = true, [504] = true }
    core.recipes:itemChanged()
    rows, status, initial = checklist:rows(skill, core.platform:serverTime())
    equal(checklist.jobs[164], job)
    equal(spells(rows), "500,505,506")
    equal(status, nil)
    equal(initial, false)
    addon.RecipeItems[164] = source
end)

test("Apri professione opens the window from a click and closes it once the read is saved", function()
    local world = World.new()
    local player = world:player("Learner", 1)
    local core = connect(world, player)
    local api = core.platform.api
    local opened, closed = {}, 0
    api.C_TradeSkillUI.OpenTradeSkill = function(skill)
        opened[#opened + 1] = skill
        return true
    end
    api.C_TradeSkillUI.CloseTradeSkill = function()
        closed = closed + 1
    end
    world:step(4)
    local combat = true
    api.InCombatLockdown = function()
        return combat
    end
    equal(core.recipes:openProfession(164), false)
    equal(core.recipes.openState, "refused")
    combat = false
    equal(core.recipes:openProfession(164), true)
    equal(opened[1], 164)
    equal(core.recipes.openState, "opening")
    -- A save without this profession does not close it.
    core.recipes:learnedChanged()
    equal(closed, 0)
    local profile = addon.Store.profile(core.db, core.identity.key, core.identity.guid, true)
    profile.recipes = { [164] = { name = "Forgiatura", values = { [501] = { name = "Nota" } } } }
    core.recipes:learnedChanged()
    equal(closed, 1)
    equal(core.recipes.openState, "read")
    equal(core.recipes.opening, nil)
    -- A window that never gets read closes after the limit.
    equal(core.recipes:openProfession(165), true)
    core.recipes:settleOpening(core.platform:time() + addon.RecipeExchange.openLimit)
    equal(closed, 2)
    equal(core.recipes.openState, "timeout")
    local lines = addon.ForeverProbe.lines(core.platform, core)
    local found
    for _, line in ipairs(lines) do
        found = found or line:match("^PROBE learned | .*")
    end
    assert(found and found:find("164=saved:1", 1, true) and found:find("open=timeout", 1, true), found)
end)

test("the owned recipe list joins bags, bank and inbox with the place of each copy", function()
    local world = World.new()
    local core = connect(world, world:player("Owner", 1))
    world:step(4)
    local seen = core.platform:serverTime() - 600
    snapshot(core, "bags", true, { copy(105, false) })
    snapshot(core, "bank", true, { copy(106, true), copy(105, true) }, seen)
    local record = core.private:record()
    record.farmInventory = record.farmInventory or {}
    record.farmInventory.mailbox = { slots = { [1] = { id = 107, count = 1 } }, observedAt = seen }
    local rows = core.recipes:find("bags")
    equal(#rows, 3)
    local places = {}
    for _, row in ipairs(rows) do
        local names = {}
        for _, place in ipairs(row.places) do
            names[#names + 1] = place.place
        end
        places[row.recipe.item] = table.concat(names, ",")
    end
    equal(places[105], "bags,bank")
    equal(places[106], "bank")
    equal(places[107], "mailbox")
    for _, row in ipairs(rows) do
        for _, place in ipairs(row.places) do
            if place.place ~= "bags" then
                equal(place.at, seen)
            end
        end
    end
    -- A new inbox read replaces the list without a stale cache.
    record.farmInventory.mailbox = { slots = {}, observedAt = seen + 60 }
    equal(#core.recipes:find("bags"), 2)
end)

test("a recipe that only a feast gives says so", function()
    local Sources, L = addon.RecipeSources, addon.L
    local function first(item)
        return Sources.text(Sources.of({ item = item }))
    end
    local veil = L.recipeSourceSeason:format(L.worldEventShort.winterVeil)
    equal(first(34262), L.recipeSourceVendor:format("Penney Copperpinch, Orgrimmar 53.2, 65.9, " .. veil))
    assert(first(17720):find(veil, 1, true))
    assert(first(21724):find(L.worldEventShort.lunarFestival, 1, true))
    assert(first(22729):find(L.worldEventShort.darkmoonFaire, 1, true))
    assert(not first(15734):find("evento", 1, true))
end)
