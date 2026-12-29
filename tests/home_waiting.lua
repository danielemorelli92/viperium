-- The lines on top of Panoramica (HomeWaiting): when each one is there.
local addon, _, equal, test = ...
local Waiting, L = addon.HomeWaiting, addon.L

local day, now = 86400, 1000 * 86400

-- A player with a second character, an officer who writes the events and no
-- event, piece or version to speak of.
local function world()
    local core = {
        character = "me",
        guild = { members = { me = {}, alt = {} } },
        settings = {},
        roster = { members = { me = { level = 60 }, alt = { level = 60 }, officer = { level = 60 } } },
        profiles = {},
        release = { current = addon.Release.parse("3.51.0"), latest = addon.Release.parse("3.51.0") },
    }
    local records = {}
    core.calendar = {
        data = function()
            return records
        end,
        seating = function()
            return { counts = { T = 0, H = 0, D = 0 }, seated = 0 }
        end,
    }
    core.upgrades = {
        core = core,
        personalRevision = 1,
        loadoutOwned = function() end,
        ownedSets = { active = { owner = "me", personalRevision = 1, swaps = {} } },
    }
    local function event(key, ahead, changes)
        local row = {
            title = key,
            owner = "officer",
            kind = "raid",
            capacity = 10,
            tanks = 2,
            healers = 3,
            damage = 5,
            minimum = 0,
            maximum = 0,
            start = now + ahead * day,
            cutoff = now + ahead * day - 3600,
            duration = 60,
            cancelled = false,
        }
        for name, value in pairs(changes or {}) do
            row[name] = value
        end
        records[key] = { current = row, responses = {}, decisions = {} }
        return records[key]
    end
    return core, event
end

test("Panoramica asks for the next event without an answer", function()
    local core, event = world()
    local function asked()
        return (select(2, Waiting.event(core, now)))
    end
    equal(asked(), nil)
    event("late", 15)
    equal(asked(), nil)
    event("cancelled", 1, { cancelled = true })
    event("closed", 2, { cutoff = now - 1 })
    event("begun", 0, { start = now - 60, cutoff = now })
    event("high", 3, { minimum = 61 })
    event("orphan", 4, { owner = "gone" })
    equal(asked(), nil)
    local far, near = event("far", 13), event("near", 6)
    equal(asked(), "near")
    -- A "no" is an answer too, whichever character gave it.
    near.responses.me = { status = "N" }
    equal(asked(), "far")
    far.responses.alt = { status = "C" }
    equal(asked(), nil)
end)

test("the better pieces in the bags are told until the player looks at them", function()
    local core = world()
    local swaps = core.upgrades.ownedSets.active.swaps
    local function told()
        local entry = Waiting.list(core, now)[1]
        return entry and entry.title, entry
    end
    equal(told(), nil)
    swaps.HeadSlot = { id = 1, identity = "item:1", link = "one", held = "bags" }
    swaps.ChestSlot = { id = 2, identity = "item:2", held = "bank" }
    equal(told(), L.homePiece)
    swaps.LegsSlot = { id = 3, identity = "item:3", held = "bags" }
    local title, entry = told()
    equal(title, "2 pezzi migliori sono già nelle tue borse")
    equal(entry.page, "upgrades")
    equal(entry.target.slot, "HeadSlot")
    equal(entry.target.link, "one")
    entry.open()
    equal(told(), nil)
    -- One worn, one left where it is: nothing new to tell.
    swaps.HeadSlot = nil
    equal(told(), nil)
    swaps.FeetSlot = { id = 4, identity = "item:4", held = "bags" }
    equal(told(), "2 pezzi migliori sono già nelle tue borse")
    -- Another character has its own pieces.
    swaps.LegsSlot, swaps.FeetSlot = nil, { id = 3, identity = "item:3", held = "bags" }
    equal(told(), nil)
    core.character, core.upgrades.ownedSets.active.owner = "alt", "alt"
    equal(told(), L.homePiece)
    core.profiles.equipmentComparisonPending = true
    equal(told(), nil)
end)

test("the lines come in order: the event, the pieces, the new version", function()
    local core, event = world()
    event("raid", 2)
    core.upgrades.ownedSets.active.swaps.HeadSlot = { id = 1, held = "bags" }
    core.release.latest = addon.Release.parse("3.52.0")
    local list = Waiting.list(core, now)
    equal(#list, 3)
    equal(list[1].target, "raid")
    equal(list[1].meta, "Mancano 2 Tank, 3 Guaritori e 5 per i danni")
    equal(list[2].page, "upgrades")
    equal(list[3].title, "È uscita Viperium 3.52.0")
    -- Nothing to press: the app updates it.
    equal(list[3].page, nil)
end)
