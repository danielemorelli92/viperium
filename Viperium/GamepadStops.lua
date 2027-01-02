local _, addon = ...
-- What the joystick can stop on in a page. The pages say nothing of it: when a
-- button is pressed the frames on screen are read from the window down, and
-- what a click would press is a stop, where it stands now. The few things that
-- the frames cannot tell are marked by the functions that build them:
-- `turn` (Theme.turning), `views`, `chapters`, `far`, `leadsBack`.
local Stops = {}
addon.GamepadStops = Stops

local pressed = { Button = true, CheckButton = true, DropdownButton = true }
local cover = "FULLSCREEN_DIALOG"

--- Where a region stands on the screen: left, bottom, right, top.
function Stops.place(region)
    local left, bottom, width, height = region:GetRect()
    if not left then
        return nil
    end
    local scale = region:GetEffectiveScale()
    return { left * scale, bottom * scale, (left + width) * scale, (bottom + height) * scale }
end

local function clickable(frame)
    return frame.viperiumChoices ~= nil
        or pressed[frame:GetObjectType()]
            and frame:HasScript("OnClick")
            and frame:GetScript("OnClick") ~= nil
end

-- A button that is off is a stop only when it says why.
local function answers(frame)
    return frame:IsMouseEnabled() and (frame:IsEnabled() or addon.Theme.whyOff(frame) ~= nil)
end

local walk

local function add(found, frame, scroll)
    local place = Stops.place(frame)
    if not place or place[3] - place[1] < 8 or place[4] - place[2] < 8 then
        return nil
    end
    local stop = { control = frame, scroll = scroll, place = place, entry = frame.entry, inner = {} }
    found.stops[#found.stops + 1] = stop
    return stop
end

local function visit(found, frame, scroll, owner)
    local kind = frame:GetObjectType()
    if frame.turn and frame.views and (not scroll or frame.far) then
        if Stops.place(frame) then
            found.bars[#found.bars + 1] = frame
            found.within[frame] = scroll
        end
    elseif frame.turn and not owner then
        add(found, frame, scroll)
    elseif frame.leadsBack and not owner then
        found.back[frame.leadsBack] = found.back[frame.leadsBack] or frame
    elseif kind == "ScrollFrame" then
        -- Its bar has buttons of its own.
        found.scrolls[#found.scrolls + 1] = frame
        local content = frame:GetScrollChild()
        if content and content:IsShown() then
            visit(found, content, frame, owner)
        end
    elseif kind == "EditBox" then
        if not owner and not frame.readOnly then
            add(found, frame, scroll)
        end
    elseif clickable(frame) then
        if not answers(frame) then
            walk(found, frame, scroll, owner)
        elseif owner then
            owner.inner[#owner.inner + 1] = frame
        else
            walk(found, frame, scroll, add(found, frame, scroll))
        end
    else
        -- The picture of an item has words of its own to read.
        local stop = frame.itemLink and not owner and add(found, frame, scroll) or owner
        walk(found, frame, scroll, stop)
    end
end

function walk(found, frame, scroll, owner)
    for _, child in ipairs({ frame:GetChildren() }) do
        if child:IsShown() and not (found.without and found.without[child]) then
            visit(found, child, scroll, owner)
        end
    end
end

--- What is under `root`: the stops, each with the scrolled part it is in and the
--- buttons that stand on it, the rows of names and the scrolled part each one is
--- `within`, the scrolled parts and the two ways back. `without` are frames to
--- leave out.
function Stops.read(root, without)
    local found = { stops = {}, bars = {}, within = {}, scrolls = {}, back = {}, without = without }
    walk(found, root)
    return found
end

-- A button with its name in sight, but the golden one, which X presses.
local function named(control)
    return control.kind ~= "primary" and control.label ~= nil and (control:GetText() or "") ~= ""
end

-- A page may draw a button over a card without putting it inside: it stands there all
-- the same, and the cross, which goes to what is beside, would never find it.
local function laid(stops)
    for _, stop in ipairs(stops) do
        local at, owner, least = stop.place, nil, nil
        local own = (at[3] - at[1]) * (at[4] - at[2])
        for _, other in ipairs(stops) do
            local around = other.place
            local size = (around[3] - around[1]) * (around[4] - around[2])
            if
                size > own * 1.2
                and (not least or size < least)
                and other.scroll == stop.scroll
                and around[1] <= at[1] + 2
                and around[2] <= at[2] + 2
                and around[3] >= at[3] - 2
                and around[4] >= at[4] - 2
            then
                owner, least = other, size
            end
        end
        if owner then
            stop.on, stop.onEntry = owner.control, owner.entry
            stop.within = not clickable(owner.control)
            owner.read = owner.read or stop.within
            owner.inner[#owner.inner + 1] = stop.control
        end
    end
end

--- What stands on a row is a stop beside it: on a page the buttons with a name, the
--- rest being in «Altro»; on a board over the game, which has no «Altro», also the X
--- of its title. `within`: on something that is only read, so down leads in.
function Stops.nested(stops, board)
    local inside = {}
    for index, stop in ipairs(stops) do
        inside[index] = { unpack(stop.inner) }
    end
    laid(stops)
    for index = 1, #inside do
        local owner = stops[index]
        for _, control in ipairs(inside[index]) do
            local place = (board or named(control)) and Stops.place(control)
            if place then
                local within = not board and not clickable(owner.control)
                owner.read = owner.read or within
                stops[#stops + 1] = {
                    control = control,
                    scroll = owner.scroll,
                    place = place,
                    inner = {},
                    on = owner.control,
                    onEntry = owner.entry,
                    within = within,
                }
            end
        end
    end
end

local function covering(frame, without, last)
    for _, child in ipairs({ frame:GetChildren() }) do
        if child:IsShown() and not without[child] then
            if child:GetFrameStrata() == cover and frame:GetFrameStrata() ~= cover then
                last = child
            end
            last = covering(child, without, last)
        end
    end
    return last
end

--- What is open over the pages and takes the clicks for itself: a list, a
--- question, a board.
function Stops.cover(window, without)
    return covering(window, without)
end

-- Out of the part of a scrolled page that is in sight.
local function hidden(stop)
    local room = stop.scroll and Stops.place(stop.scroll)
    return room ~= nil and (stop.place[2] >= room[4] - 4 or stop.place[4] <= room[2] + 4)
end
Stops.hidden = hidden

local function gap(a, b, c, d)
    return math.max(0, c - b, a - d)
end

--- The stop next to `from` towards (x, y), one of the four directions. What is
--- hidden by a scrolled part counts only from inside that part; with `inside`
--- nothing else counts.
function Stops.next(stops, from, x, y, inside)
    local at, best, least = from.place, nil, nil
    for _, stop in ipairs(stops) do
        local place, same = stop.place, stop.scroll == from.scroll
        if stop.control ~= from.control and (same or not inside and not hidden(stop)) then
            local ahead, aside, along
            if x ~= 0 then
                ahead = x > 0 and place[1] - at[3] or at[1] - place[3]
                along = ((place[1] + place[3]) - (at[1] + at[3])) * x
                aside = gap(at[2], at[4], place[2], place[4])
            else
                ahead = y > 0 and place[2] - at[4] or at[2] - place[4]
                along = ((place[2] + place[4]) - (at[2] + at[4])) * y
                aside = gap(at[1], at[3], place[1], place[3])
            end
            if stop.on == from.control or from.on == stop.control then
                -- One stands on the other: towards it, by the longer side.
                local wide = math.abs(place[1] + place[3] - at[1] - at[3])
                local high = math.abs(place[2] + place[4] - at[2] - at[4])
                ahead, aside = along / 2, 0
                along = (x ~= 0) == (wide >= high) and along or 0
            end
            if y < 0 and stop.within and stop.on == from.control then
                -- Into what is read, from its first button; up leads out again.
                along, ahead, aside = 1, 0, 0
            elseif y > 0 and from.within and from.on == stop.control then
                along, ahead, aside = 1, 0, 0
            end
            -- Boxes may overlap by their lines.
            if along > 0 and ahead > -6 then
                local cost = math.max(0, ahead)
                    + aside * 3
                    + math.abs(x ~= 0 and place[4] - at[4] or place[1] - at[1]) / 50
                if not least or cost < least then
                    best, least = stop, cost
                end
            end
        end
    end
    return best
end

local function size(region)
    local place = Stops.place(region)
    return place and (place[3] - place[1]) * (place[4] - place[2]) or 0
end

local function before(a, b)
    if math.abs(a.place[4] - b.place[4]) > 8 then
        return a.place[4] > b.place[4]
    end
    return a.place[1] < b.place[1]
end

--- Where the joystick starts: on what is already chosen in the page, else on the
--- first thing of its first large list, else on its first thing.
function Stops.first(found)
    local largest, sizes = 0, {}
    for _, scroll in ipairs(found.scrolls) do
        sizes[scroll] = size(scroll)
        largest = math.max(largest, sizes[scroll])
    end
    local best, rank
    for _, stop in ipairs(found.stops) do
        local kind = stop.control:GetObjectType()
        local value = 1
        if hidden(stop) then
            value = 0
        elseif stop.control.kind == "red" then
            -- Never on what cannot be undone.
            value = 0.5
        elseif stop.read then
            value = 2.5
        elseif stop.within then
            -- What there is to do with what is read beside it.
            value = 3.5
        elseif stop.scroll and sizes[stop.scroll] * 4 >= largest and kind ~= "EditBox" then
            value = stop.control.selected == true and 4 or 3
        elseif kind ~= "EditBox" and not stop.control.viperiumChoices then
            value = 2
        end
        if not best or value > rank or value == rank and before(stop, best) then
            best, rank = stop, value
        end
    end
    return best
end

--- The stop nearest to a place.
function Stops.nearest(stops, place)
    local best, least
    for _, stop in ipairs(stops) do
        local away = math.abs(stop.place[4] - place[4]) + math.abs(stop.place[1] - place[1])
        if not hidden(stop) and (not least or away < least) then
            best, least = stop, away
        end
    end
    return best
end

--- Scrolls until a stop is in sight, with a little of what is before and after.
function Stops.reveal(stop)
    local scroll = stop.scroll
    local content = scroll and scroll:GetScrollChild()
    local top = content and content:GetTop()
    local first, last = stop.control:GetTop(), stop.control:GetBottom()
    if not (top and first and last) then
        return false
    end
    local room, at = scroll:GetHeight(), scroll:GetVerticalScroll()
    -- On a shelf (PadShelves.lua) the whole shelf, from its name.
    local shelf = stop.control.shelfTop
    if shelf and top - last - shelf <= room then
        return Stops.scroll(scroll, shelf - at)
    end
    local margin = math.min(24, math.max(0, (room - first + last) / 2))
    local wanted = math.min(math.max(at, top - last + margin - room), top - first - margin)
    return Stops.scroll(scroll, wanted - at)
end

--- Moves a scrolled part by `distance`; returns whether it moved.
function Stops.scroll(scroll, distance)
    local content = scroll:GetScrollChild()
    local at = scroll:GetVerticalScroll()
    local range = math.max(0, (content and content:GetHeight() or 0) - scroll:GetHeight())
    local wanted = math.max(0, math.min(range, at + distance))
    if math.abs(wanted - at) < 0.5 then
        return false
    end
    scroll:SetVerticalScroll(wanted)
    return true
end
