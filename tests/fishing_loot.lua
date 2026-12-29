local addon, _, equal, test = ...
local Model, fishing = addon.CompetitionModel, addon.FishingLoot

-- What can be fished in each zone, and the points suggested for it.

test("fishing data name real items and never more than a zone's catches", function()
    for zone, data in pairs(addon.FishingData.zones) do
        local total, seen = 0, {}
        for _, row in ipairs(data.forever or {}) do
            total = total + row[2]
        end
        assert(total <= 101, "zone " .. zone)
        assert(not data.catches or data.forever and addon.isInteger(data.catches, 1, 1000000))
        for _, entry in ipairs(fishing.entries({}, zone)) do
            assert(addon.Profile.id(entry.id) and not seen[entry.id])
            seen[entry.id] = true
        end
        local rules = fishing.rules(fishing.entries({}, zone), 30)
        assert(Model.validRules(rules, 1), "rules of zone " .. zone)
    end
end)

test("suggested fishing points grow faster than rarity and mark the rarest as special", function()
    equal(fishing.catches(30), 80)
    local thunderBluff = fishing.entries({}, 1456)
    local points, special = fishing.suggest(thunderBluff, 30)
    equal(points[6289], 1) -- half of the catches
    assert(points[6291] / points[6289] > 50 / 18)
    equal(special[6291], nil)
    equal(points[6311], 150)
    equal(special[6311], true)
    equal(points[8350], 200)
    equal(points[858], nil) -- potions score nothing
    -- A known but very rare catch is special in half an hour, not in a day.
    local rows = { { id = 1, group = "fish", percent = 60 }, { id = 2, group = "fish", percent = 1 } }
    points, special = fishing.suggest(rows, 30)
    equal(special[2], true)
    assert(points[2] >= 100)
    points, special = fishing.suggest(rows, 1440)
    equal(special[2], nil)
    assert(points[2] > 60)
    -- A fish common on the coast is not rare because few fish there.
    points = fishing.suggest(fishing.entries({}, 1420), 30)
    equal(points[6303], 1)
    -- Missing percentages stay missing.
    local hyjal = {}
    for _, entry in ipairs(fishing.entries({}, 2482)) do
        hyjal[entry.id] = entry
    end
    equal(hyjal[13889].percent, 35)
    assert(hyjal[13891] and hyjal[13891].percent == nil)
end)

test("the character's own catches replace the published percentages", function()
    local settings = {}
    equal(fishing.source(settings, 1451), "forever")
    local silithus = addon.FishingData.zones[1451]
    local shares = silithus.forever
    silithus.forever = nil
    equal(fishing.source(settings, 1451), "classic")
    silithus.forever = shares
    equal(fishing.source(settings, 1416), "forever")
    equal(select(2, fishing.source(settings, 1416)), 17690)
    -- A source without the number of catches still counts as Forever.
    equal(fishing.source(settings, 1456), "forever")
    equal(select(2, fishing.source(settings, 1456)), nil)
    for index = 1, 250 do
        fishing.count(settings, 1456, index % 5 == 0 and 6291 or 6289)
    end
    local source, total = fishing.source(settings, 1456)
    equal(source, "mine")
    equal(total, 250)
    for _, entry in ipairs(fishing.entries(settings, 1456)) do
        if entry.id == 6291 then
            equal(entry.percent, 20)
        elseif entry.id == 6289 then
            equal(entry.percent, 80)
        end
    end
end)
