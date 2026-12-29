-- What the tests of the walks share: a run that is played, and the roads of a map.
local addon = ...
local Walk, Tools = addon.DungeonWalk, {}

--- The step in front in a room, and the plan it is in.
function Tools.at(state, room)
    local plan = Walk.plan(state, room)
    return plan.step and plan.step.id, plan
end

--- A run on a way, as the window drives it: `enter` comes into a room and gives the
--- step in front and the plan, `dead` ends a fight. `active` holds the quests.
function Tools.journey(dungeon, route, active)
    local state = Walk.run({}, dungeon, 1000)
    Walk.choose(state, route)
    local function enter(room)
        Walk.reach(state, room, 1000, active)
        local plan = Walk.plan(state, room, active)
        Walk.note(state, room, plan.step and plan.step.id)
        return plan.step and plan.step.id, plan
    end
    local function dead(id, name)
        local step, boss = Walk.encounter(dungeon, id, name)
        Walk.kill(state, step, boss[1], 1000)
    end
    return enter, dead, state
end

--- Whether a point of a way lies on a road of the plan, or on the floor of a hall.
function Tools.onRoad(level, x, y)
    x, y = x * 530, y * level.height
    for _, stroke in ipairs(level.plan) do
        local points, reach = stroke.points, stroke.width / 2 + 6
        for from = 1, stroke.tint ~= "lava" and math.max(#points - 3, 1) or 0, 2 do
            local x1, y1 = points[from] * 530, points[from + 1] * level.height
            local x2, y2 =
                (points[from + 2] or points[from]) * 530,
                (points[from + 3] or points[from + 1]) * level.height
            local dx, dy = x2 - x1, y2 - y1
            local length = dx * dx + dy * dy
            local along = length > 0 and math.min(1, math.max(0, ((x - x1) * dx + (y - y1) * dy) / length))
                or 0
            if (x - x1 - along * dx) ^ 2 + (y - y1 - along * dy) ^ 2 <= reach * reach then
                return true
            end
        end
    end
    return false
end

return Tools
