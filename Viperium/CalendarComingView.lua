local _, addon = ...
-- Who comes to an event: a column for each role with the seats still free, or
-- everybody together when no seat is reserved.
local L, Theme = addon.L, addon.Theme
local colors, roleColors = Theme.colors, Theme.roleColors
local display = addon.Widgets.display
local Event, View = addon.CalendarEvent, addon.CalendarView

local headHeight, roleHeight, rowHeight, rowStep = 30, 24, 26, 30
local gap, groupGap = 14, 8
-- The room of a name, and the rows of a column before the roles go one under
-- the other, each on several columns.
local nameWidth, tallest = 150, 8
-- More free seats than these are counted on one line.
local freeLines = 3

function View:buildComing(parent)
    local block = CreateFrame("Frame", nil, parent)
    self.coming = block
    block.title = Theme.text(block, "bar", colors.goldTitle)
    block.title:SetPoint("TOPLEFT")
    block.title:SetText(L.calendarComing)
    block.link = Theme.link(block, L.calendarComingAll, function()
        self:openLineup()
    end)
    block.link:SetPoint("TOPRIGHT", 0, 3)
    block.count = Theme.text(block, "body", colors.muted)
    block.count:SetPoint("LEFT", block.title, "RIGHT", 12, -1)
    block.count:SetPoint("RIGHT", block.link, "LEFT", -10, 0)
    block.count:SetWordWrap(false)
    block.none = Theme.text(block, "body", colors.muted)
    block.none:SetPoint("TOPLEFT", 0, -headHeight - 2)
    block.none:SetText(L.calendarComingNone)
    block.heads, block.rows = {}, {}
end

-- The name of a role with the seats taken.
local function headAt(block, index)
    local head = block.heads[index]
    if not head then
        head = { name = Theme.text(block, "body"), count = Theme.text(block, "body", colors.secondary) }
        head.count:SetPoint("LEFT", head.name, "RIGHT", 8, 0)
        block.heads[index] = head
    end
    return head
end

-- A person, or a place still free.
local function rowAt(block, index)
    local row = block.rows[index]
    if not row then
        row = CreateFrame("Frame", nil, block)
        row:SetHeight(rowHeight)
        row.fill = Theme.rectangle(row, colors.surface)
        row.fill:SetAllPoints()
        row.edges = Theme.outline(row, colors.divider)
        row.role = Theme.text(row, "meta")
        row.role:SetPoint("RIGHT", -8, 0)
        row.name = Theme.text(row, "body")
        row.name:SetPoint("LEFT", 8, 0)
        row.name:SetPoint("RIGHT", row.role, "LEFT", -4, 0)
        row.name:SetWordWrap(false)
        block.rows[index] = row
    end
    return row
end

-- The people with a seat by role, or all in one group when no seat is
-- reserved, each with the lines of its free seats.
local function groupsOf(event, seats, live)
    local groups, byRole = {}, {}
    if Event.reserved(event) > 0 then
        local free, quotas = Event.freeSeats(event, seats), Event.quotas(event)
        for index, role in ipairs(Event.roles) do
            local group = { role = role, quota = quotas[role], people = {}, free = {} }
            local count = live and free[role] or 0
            if count > freeLines then
                group.free[1] = L.calendarFreeMany:format(count)
            else
                for line = 1, count do
                    group.free[line] = L.calendarFree
                end
            end
            groups[index], byRole[role] = group, group
        end
    else
        groups[1] = { people = {}, free = {} }
    end
    for _, seat in ipairs(seats.lineup) do
        local group = byRole[seat.role] or groups[1]
        if seat.status == "C" then
            group.people[#group.people + 1] = seat
        end
    end
    return groups
end

function View:drawPerson(row, seat, event)
    local member, own = self.core.roster.members[seat.guid], seat.guid == self.core.character
    local role = Event.reserved(event) == 0 and Event.asksRole(event) and seat.role or nil
    Theme.setText(row.role, role and L.calendarRoles[role] or "")
    local room = (row:GetWidth() or 0) - 20 - (role and Theme.textWidth(row.role, 7) or 0)
    Theme.fitText(row.name, display(member and member.target or L.none), "body", room)
    row.name:SetTextColor(unpack(Theme.classColor(member and member.classID)))
    row.role:SetTextColor(unpack(role and roleColors[role] or colors.muted))
    row.fill:SetColorTexture(unpack(own and colors.selected or colors.surface))
    Theme.setOutline(row.edges, own and colors.selectedEdge or colors.divider)
end

local function drawFree(row, caption)
    Theme.fitText(row.name, caption, "body", (row:GetWidth() or 0) - 16)
    row.name:SetTextColor(unpack(colors.muted))
    Theme.setText(row.role, "")
    row.fill:SetColorTexture(0, 0, 0, 0)
    Theme.setOutline(row.edges, colors.gold)
end

-- The line of the title: "7 su 10", with the seats open to every role while
-- others are reserved, and the way to every answer. A narrow block has room for
-- the numbers alone.
local function drawTitle(block, event, seats, at, width)
    local narrow, answers = width < 460, #seats.lineup
    local count, _, open = L.calendarComingCount:format(seats.seated, event.capacity), nil, 0
    if not narrow and Event.live(event, at) and Event.reserving(event, at) then
        _, open = Event.freeSeats(event, seats)
    end
    if open > 0 then
        count = open == 1 and L.calendarComingOpenOne:format(count)
            or L.calendarComingOpen:format(count, open)
    end
    Theme.setText(block.count, count)
    local all = narrow and L.calendarComingAllShort or L.calendarComingAllCount
    Theme.setLink(block.link, answers > seats.seated and all:format(answers) or L.calendarComingAll)
end

-- The columns of the places, `size` wide: the roles side by side (`beside`)
-- while the names have room and no column is long, else each role on as many
-- columns as fit.
local function columnsOf(groups, width)
    local columns, longest = math.max(1, math.floor((width + gap) / (nameWidth + gap))), 0
    for _, group in ipairs(groups) do
        longest = math.max(longest, #group.people + #group.free)
    end
    local beside = #groups > 1 and columns >= #groups and longest <= tallest
    columns = beside and #groups or columns
    return columns, math.floor((width - (columns - 1) * gap) / columns), beside
end

--- One group from `left` and `top`, on `columns` as wide as `size`: the name of
--- the role with the seats taken, its people and its free seats. Returns its
--- bottom.
function View:drawGroup(group, event, left, top, columns, size)
    local block = self.coming
    if group.role then
        block.usedHeads = block.usedHeads + 1
        local head, taken = headAt(block, block.usedHeads), #group.people
        Theme.setText(head.name, L.calendarComingRoles[group.role])
        head.name:SetTextColor(unpack(roleColors[group.role]))
        head.name:SetPoint("TOPLEFT", left, -top)
        Theme.setText(
            head.count,
            taken <= group.quota and L.calendarComingCount:format(taken, group.quota) or tostring(taken)
        )
        top = top + roleHeight
    end
    local places = #group.people + #group.free
    for place = 1, places do
        block.used = block.used + 1
        local row = rowAt(block, block.used)
        row:SetWidth(size)
        if place <= #group.people then
            self:drawPerson(row, group.people[place], event)
        else
            drawFree(row, group.free[place - #group.people])
        end
        local column, line = (place - 1) % columns, math.floor((place - 1) / columns)
        row:SetPoint("TOPLEFT", left + column * (size + gap), -top - line * rowStep)
    end
    return top + math.ceil(places / columns) * rowStep
end

--- Draws the block at `top` of its parent, `width` wide; the seats still free
--- only while the event is on. Returns the height it takes.
function View:drawComing(event, seats, at, top, width)
    local block, groups = self.coming, groupsOf(event, seats, Event.live(event, at))
    block:ClearAllPoints()
    block:SetPoint("TOPLEFT", 0, -top)
    drawTitle(block, event, seats, at, width)
    block.used, block.usedHeads = 0, 0
    local columns, size, beside = columnsOf(groups, width)
    local height = headHeight
    for index, group in ipairs(groups) do
        if beside then
            local left = (index - 1) * (size + gap)
            height = math.max(height, self:drawGroup(group, event, left, headHeight, 1, size))
        else
            local from = height + (index > 1 and groupGap or 0)
            height = self:drawGroup(group, event, 0, from, columns, size)
        end
    end
    for index, head in ipairs(block.heads) do
        head.name:SetShown(index <= block.usedHeads)
        head.count:SetShown(index <= block.usedHeads)
    end
    for index, row in ipairs(block.rows) do
        row:SetShown(index <= block.used)
    end
    block.none:SetShown(block.used == 0 and block.usedHeads == 0)
    height = block.none:IsShown() and height + 22 or height
    block:SetSize(width, height)
    return height
end
