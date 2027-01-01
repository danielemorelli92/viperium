local addon, _, equal, test = ...
local L, Advice, Data = addon.L, addon.HomeAdvice, addon.HomeData

local platform = { api = {} }
local quiet = { leveling = true, reputations = true }

local function advice(fields)
    local input = { platform = platform, level = 50, snapshot = {}, hidden = quiet }
    for key, value in pairs(fields) do
        input[key] = value
    end
    return Advice.list(input, 4)
end

local function craft(id, name, rank)
    return { id = id, kind = "craft", profession = { id = id, name = name, rank = rank, maximum = 300 } }
end

test("Home recommends a profession only when its next step suits the character", function()
    local steps = {
        [165] = { kind = "next" },
        [185] = { kind = "gather", text = "Pesca Pinnagialla · Tanaris", item = 4603, map = 1446 },
        [197] = { kind = "next", unusable = true },
    }
    local rows = advice({
        snapshot = {
            professions = {
                craft(197, "Tailoring", 10),
                craft(165, "Leatherworking", 205),
                craft(185, "Cooking", 225),
                {
                    id = 333,
                    kind = "profession",
                    locked = true,
                    requiredLevel = 55,
                    profession = { id = 333, name = "Enchanting", rank = 225, maximum = 225 },
                },
            },
        },
        nextStep = function(id)
            return steps[id]
        end,
    })
    equal(#rows, 2)
    equal(rows[1].title, "Leatherworking")
    equal(rows[1].meta, L.homeProfessionNext)
    equal(rows[1].item, nil)
    equal(rows[2].title, "Cooking")
    equal(rows[2].meta, "Pesca Pinnagialla · Tanaris")
    equal(rows[2].item, 4603)
end)

test("an expedition shows its open quests and the items for either build", function()
    local function item(id, builds)
        return { id = id, name = "Oggetto " .. id, builds = builds }
    end
    local row = {
        name = "Maraudon",
        priority = 9,
        activity = { low = 46, high = 55 },
        quests = { { id = 1, name = "Frammenti" } },
        preparation = {
            { id = 2, name = "Corruzione", source = "map" },
            { id = 3, name = "Semi", source = "map" },
            { id = 4, name = "Principessa", source = "npc" },
        },
        turnIn = { { id = 5, name = "Finita" } },
        loot = {
            dual = true,
            upgrades = {},
            useful = {
                item(10, { { label = "Gatto" } }),
                item(11, { { label = "Orso" }, { label = "Gatto" } }),
            },
        },
    }
    local empty = { name = "Uldaman", priority = 99, quests = {}, preparation = {}, loot = { upgrades = {} } }
    local rows = advice({ snapshot = { dungeons = { empty, row } } })
    equal(#rows, 1)
    equal(rows[1].title, "Maraudon")
    equal(rows[1].meta, "Da prendere: Corruzione, Semi e un'altra · Da completare: Frammenti")
    equal(#rows[1].items, 2)
    equal(rows[1].items[1].build, "Gatto")
    equal(rows[1].items[2].build, "Orso e Gatto")
    -- One build needs no name beside the item.
    row.loot.dual = false
    equal(advice({ snapshot = { dungeons = { row } } })[1].items[1].build, nil)
end)

local function dataCore(skills)
    local record, captures, store = {}, {}, { items = {} }
    local core = {
        character = "A",
        platform = {
            api = {},
            read = function()
                return "Horde"
            end,
        },
        private = {
            record = function()
                return record
            end,
        },
        profiles = {
            localProfile = function()
                return skills and { professions = { values = skills } }
            end,
        },
        activities = {
            professionCaptures = function()
                return captures
            end,
        },
        prices = {
            store = function()
                return store
            end,
            external = function()
                return false
            end,
        },
    }
    local function missing()
        local ids = {}
        for index, row in ipairs(Data.missing(core)) do
            assert(row.title ~= "" and row.meta ~= "")
            ids[index] = row.id
        end
        return table.concat(ids, " ")
    end
    return core, missing, record, captures, store
end

test("Home asks only for useful readings and drops each one once made", function()
    local leather, cooking = { id = 165, name = "Leatherworking" }, { id = 185, name = "Cooking" }
    local core, missing, record, captures, store =
        dataCore({ leather, cooking, { id = 393, name = "Skinning" } })
    equal(missing(), "bank professions mailbox auction")
    equal(Data.missing(core)[2].title, "Apri la finestra di Leatherworking e Cooking")
    captures[165] = {}
    equal(Data.missing(core)[2].title, "Apri la finestra di Cooking")
    captures[185] = {}
    equal(missing(), "bank mailbox auction")
    -- A lesson or a craft retires the capture: a window read once is not
    -- asked for again.
    captures[165], captures[185] = nil, nil
    local profile = core.profiles.localProfile()
    profile.recipes = { [165] = { values = {} } }
    core.profiles.localProfile = function()
        return profile
    end
    equal(Data.missing(core)[2].title, "Apri la finestra di Cooking")
    profile.recipes[185] = { values = {} }
    equal(missing(), "bank mailbox auction")
    record.farmInventory = { bank = {} }
    equal(missing(), "mailbox auction")
    record.farmInventory.mailbox = {}
    store.items[4304] = { p = 1 }
    equal(missing(), "")
    -- Another auction addon already holds the prices.
    store.items = {}
    core.prices.external = function()
        return true
    end
    equal(missing(), "")
    -- Without crafting professions nothing but the bank is used; unread
    -- professions ask for nothing yet.
    local _, gatherer = dataCore({ { id = 393, name = "Skinning" } })
    equal(gatherer(), "bank")
    local _, unread = dataCore(nil)
    equal(unread(), "")
end)

test("the first steps are for who is new, and each goes away once done", function()
    local leather = { id = 393, name = "Skinning" }
    local core, _, record = dataCore({ leather })
    local name, invite = "", "link"
    core.settings = {}
    core.discord = {
        link = function(_, channel)
            return channel == "D" and invite or nil
        end,
        ownName = function()
            return name
        end,
    }
    local function steps(unfollowed, reading)
        local ids = {}
        for index, row in ipairs(Data.steps(core, Data.missing(core), unfollowed, reading)) do
            assert(row.title ~= "" and row.meta ~= "")
            equal(row.button ~= nil, row.id == "guides" or row.id == "discord")
            ids[index] = row.id
        end
        return table.concat(ids, " ")
    end
    equal(steps(true, true), "bank discord")
    equal(steps(true, false), "bank guides discord")
    equal(steps(false, false), "bank discord")
    -- The name read by the app, no invite or the link opened: one way is enough.
    name = "me"
    equal(steps(false, false), "bank")
    name, invite = "", nil
    equal(steps(false, false), "bank")
    invite = "link"
    Data.linked(core)
    equal(steps(true, false), "bank guides")
    -- Nothing left while the guides are still read is not the end.
    record.bank = {}
    equal(steps(false, true), "")
    equal(steps(true, false), "guides")
    equal(steps(false, false), "")
    -- Over for good, whatever is missing later.
    record.bank = nil
    equal(steps(true, false), "")
    equal(#Data.missing(core), 1)
    -- Another character of the same PC has its own, until "Nascondi".
    core.character = "B"
    equal(steps(true, false), "bank guides discord")
    Data.endSteps(core)
    equal(steps(true, false), "")
    Data.linked(core)
    equal(core.settings.firstSteps.B, "over")
    -- Who already has the bank read never sees them.
    core.character, record.farmInventory = "C", { bank = {} }
    equal(steps(true, false), "")
    record.farmInventory = nil
    equal(steps(true, false), "")
    -- Nothing is decided before the character is read.
    local unread = dataCore(nil)
    unread.settings = {}
    equal(#Data.steps(unread, {}, true, false), 0)
    equal(unread.settings.firstSteps.A, nil)
end)

test("Home keeps the step of a profession until something changes", function()
    local reads, at, step = 0, 1000, { kind = "next" }
    local original = addon.ProfessionStep.read
    addon.ProfessionStep.read = function()
        reads = reads + 1
        return step
    end
    local home = {
        steps = {},
        core = {
            platform = {
                serverTime = function()
                    return at
                end,
            },
        },
    }
    local context = { level = 50, skills = { [165] = 205 } }
    local function read()
        equal(addon.Guides.professionStep(home, 165, context), step)
        return reads
    end
    equal(read(), 1)
    at = at + 29
    equal(read(), 1)
    at = at + 1
    equal(read(), 2)
    context.skills[165] = 206
    equal(read(), 3)
    context.level = 51
    equal(read(), 4)
    -- The level of the product is still loading: asked again soon.
    step = { kind = "next", crafted = 4303 }
    context.level = 52
    equal(read(), 5)
    at = at + 5
    equal(read(), 6)
    addon.ProfessionStep.read = original
end)

test("the class quest of Home opens its guide", function()
    local function shown(id, class)
        return addon.HomeAdvice.list({
            level = 12,
            classID = class,
            raceID = 2,
            snapshot = { class = { { id = id, name = "Missione", unlock = "Abilità" } } },
            context = {},
            hidden = {},
        }, 5)[1]
    end
    local row = shown(1498, 1)
    equal(row.page, "classGuide")
    equal(row.target, 1498)
    -- Without a guide it stays on Esperienza.
    row = shown(1498, 2)
    equal(row.page, "rewardExperience")
    equal(row.target.id, 1498)
end)

test("Panoramica names the zones in the order of the rounds of Missioni", function()
    local snapshot = { zones = { { id = 1, low = 40, high = 50 }, { id = 2, low = 44, high = 51 } } }
    local rounds = {
        { id = 2, name = "Two", missions = { { offered = true }, { ready = true }, {} } },
        { id = 3, name = "Three", missions = {} },
    }
    local core = { tours = {} }
    function core.tours.zones()
        return rounds
    end
    local zones = Advice.zones(core, snapshot)
    equal(#zones, 2)
    equal(zones[1].id, 2)
    equal(zones[1].low, 44)
    equal(zones[1].readyCount, 1)
    equal(zones[1].active, 1)
    equal(zones[1].available, 1)
    equal(Advice.zone(zones[1]).target.kind, "zone")
    -- Until they are worked out, those of the advice.
    rounds = nil
    equal(Advice.zones(core, snapshot)[1].id, 1)
end)

test("a zone without a round opens the list of the others and says so", function()
    local rounds
    local page = setmetatable({
        core = {
            tours = {
                under = function() end,
                zones = function()
                    return rounds
                end,
                row = function(_, id)
                    return rounds and rounds[1].id == id and rounds[1] or nil
                end,
            },
        },
    }, addon.QuestTourPage)
    page:open(5)
    equal(page:current(), nil)
    rounds = { { id = 2 } }
    equal(page:current(), 2)
    equal(page.picking, true)
    equal(page.without, 5)
    page:open(2)
    equal(page:current(), 2)
    equal(page.picking, false)
end)
