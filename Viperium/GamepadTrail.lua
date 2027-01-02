local _, addon = ...
-- The pages walked with the joystick. B goes back to the page one came from, on
-- the thing one pressed there, also when a link led to another part of the addon,
-- whose path in the bar leads elsewhere. What was opened inside the new page goes
-- back first: each step remembers how deep in its path the page was met.
-- "Indietro" in the bar walks the same steps with the mouse (ShellBack.lua).
local Trail = { longest = 12 }
addon.GamepadTrail = Trail

local steps, at = {}, nil

local function depth(ui)
    return ui.path and #ui.path or 0
end

--- A page of the wheel is a new beginning.
function Trail.clear()
    steps, at = {}, nil
end

--- Called before each press. Another page that no press led to (a
--- notice, the names in the bar) is a new beginning too.
function Trail.look(ui)
    if ui.page and ui.page ~= at then
        steps, at = {}, ui.page
    end
end

--- Called after a press on `page`, where `stop` was chosen.
function Trail.add(ui, page, stop)
    if not page or ui.page == page then
        return
    end
    steps[#steps + 1], at = { from = page, to = ui.page, stop = stop }, ui.page
    if #steps > Trail.longest then
        table.remove(steps, 1)
    end
end

--- With the mouse, after a link led from `from` to another page. A page walked
--- before has something else in it now, so what came after it is no longer a way
--- back; `up` leads to a page above, which is no step more.
function Trail.walk(ui, from, up, now)
    for index, step in ipairs(steps) do
        if step.from == ui.page then
            for last = #steps, index, -1 do
                steps[last] = nil
            end
            if steps[index - 1] then
                steps[index - 1].met = nil
            end
            at = ui.page
            return
        end
    end
    if up then
        steps, at = {}, ui.page
        return
    end
    Trail.add(ui, from.page)
    steps[#steps].name, steps[#steps].met = from.name, now
end

--- What a link shows in its page is open a moment after the page: the step
--- remembers how deep that is, and the link back it has, at the end of that moment.
function Trail.settle(ui, link, now)
    local step = steps[#steps]
    if step and step.met and step.met == now and step.to == ui.page then
        step.depth, step.link = depth(ui), link
    end
end

--- The step that led to the page on screen, or nil when B has something of the
--- page itself to leave first. `link`: the page has its own way back on screen.
function Trail.last(ui, link)
    local step = steps[#steps]
    if not step or step.to ~= ui.page then
        return nil
    end
    if not step.depth then
        step.depth, step.link = depth(ui), link
    end
    return depth(ui) <= step.depth and (not link or step.link == link) and step or nil
end

--- Goes back over the last step; returns what was chosen there.
function Trail.back(ui)
    local step = table.remove(steps)
    at = step.from
    ui:returnTo(step.from)
    return step.stop
end
