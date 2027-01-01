local _, addon = ...
-- The pages walked with the joystick. B goes back to the page one came from, on
-- the thing one pressed there, also when a link led to another part of the addon,
-- whose path in the bar leads elsewhere. What was opened inside the new page goes
-- back first: each step remembers how deep in its path the page was met.
local Trail = { longest = 12 }
addon.GamepadTrail = Trail

local steps, at = {}, nil

local function depth(ui)
    local count = 0
    for _, crumb in ipairs(ui.crumbs or {}) do
        count = count + (crumb:IsShown() and 1 or 0)
    end
    return count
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
    return depth(ui) <= step.depth and (step.link or not link) and step or nil
end

--- Goes back over the last step; returns what was chosen there.
function Trail.back(ui)
    local step = table.remove(steps)
    at = step.from
    ui:returnTo(step.from)
    return step.stop
end
