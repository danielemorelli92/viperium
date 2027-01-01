local addon, World, equal, test = ...
-- The window of Guidami in the dungeons in the sizes that the player may give it, over every
-- step of every walk: it keeps to its height and never loses what the step asks for.
local Game = assert(loadfile("tests/game.lua"))()
local sizes = {
    { 264 },
    { 232, 136 },
    { 264, 190 },
    { 460, 200 },
    { 264, 320 },
    { 720, 300 },
}

test("Every step keeps its title, its way and its buttons in every size", function()
    local game = Game.start(addon, World, { guild = true })
    local walk, runtime = game.ui.dungeonWalk, game.runtime
    local Walk, Guide = runtime.DungeonWalk, runtime.DungeonGuide
    local steps, fights = 0, 0
    local function bottom(region)
        local _, _, _, _, y = region:GetPoint(1)
        return -y + region:GetHeight()
    end
    local function check(size, step, strategy)
        local card, height = walk.card, size[2]
        local where = ("%s %s %sx%s"):format(walk.key, step.id, size[1], height or "free")
        assert(card.title:IsShown() and card.done:IsShown(), where)
        assert(bottom(card.done) <= card:GetHeight(), where .. " the button is outside")
        if strategy then
            local most = math.min(2, #walk:abilitiesOf(walk:subject(walk.plan).boss, true))
            assert(most == 0 or card.abilities[most]:IsShown(), where .. " abilities")
        else
            assert(card.way:IsShown() or not walk.plan.way, where .. " way")
            local tip = walk.advice(walk.plan)
            local read = tip == nil or card.tip:IsShown()
            assert(read or card.missing:IsShown() and card.missing.words == tip, where .. " advice")
            if not height or size[1] == 460 then
                assert(card.map.pane:IsShown(), where .. " map")
            end
        end
        assert(not height or card:GetHeight() <= height + 0.5, where .. " is " .. card:GetHeight())
    end
    for key in pairs(runtime.DungeonWalkData) do
        for _, route in ipairs(Walk.data(key).routes or { {} }) do
            walk:record().dungeonWalk = nil
            walk:leave()
            walk:arrive(key, "")
            if route.id then
                walk:choose(route.id)
            end
            while walk.plan.step do
                local step, boss = walk.plan.step, walk.plan.boss
                steps = steps + 1
                for _, size in ipairs(sizes) do
                    walk:saved().width, walk:saved().height = size[1], size[2]
                    walk.view = "map"
                    walk:refresh()
                    check(size, step, walk.facing)
                    if boss and size[2] and Guide.boss(key, boss[1]) then
                        fights = fights + 1
                        walk.fight = boss
                        walk:refresh()
                        assert(walk.card:GetHeight() <= size[2] + 0.5, key .. " fight " .. step.id .. size[2])
                        walk.fight = nil
                    end
                end
                walk.view = "map"
                walk:finish()
                assert(walk.plan.step ~= step, key .. " " .. step.id)
            end
        end
    end
    assert(steps > 220 and fights > 300, steps .. " " .. fights)
end)

test("The map is put away and comes back, and the chosen height stays", function()
    local game = Game.start(addon, World, { guild = true })
    local walk = game.ui.dungeonWalk
    walk:arrive("sunkenTemple", "")
    local card, saved = walk.card, walk:saved()
    walk:resize(264, 190)
    equal(card.map.pane:IsShown(), false)
    card.figure:Click()
    assert(card.map.pane:IsShown() and card:GetHeight() > 190 and saved.height == 190)
    walk:finish()
    assert(card:GetHeight() <= 190, "only for that step")
    walk:resize(nil)
    assert(card.map.pane:IsShown() and saved.height == nil and saved.width == nil)
    card.figure:Click()
    assert(not card.map.pane:IsShown() and saved.unmapped)
    walk:finish()
    assert(not card.map.pane:IsShown(), "it stays away")
    card.figure:Click()
    assert(card.map.pane:IsShown() and not saved.unmapped)
    -- Where everyone stands at a boss is remembered by itself.
    saved.unmapped = true
    walk:arrive("sunkenTemple", "Lair of the Chosen")
    if walk.facing then
        assert(card.map.pane:IsShown())
        card.figure:Click()
        assert(saved.unplaced and not card.map.pane:IsShown())
    end
end)
