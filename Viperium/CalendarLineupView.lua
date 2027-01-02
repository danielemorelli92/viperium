local _, addon = ...
-- Every answer to an event, in the order of the seats, and the choices of the
-- organizer about one of them.
local L, Widgets, Theme = addon.L, addon.Widgets, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes
local display = Widgets.display
local Event, View = addon.CalendarEvent, addon.CalendarView
local frame, statusChips = View.ui.frame, View.ui.statusChips

function View:buildLineup()
    local lineup = frame(self.pane)
    self.lineup = lineup
    self.lineupBack = Theme.pageBack(lineup, L.calendarBack, function()
        self:openEvent(self.key)
    end)
    self.lineupBack:SetPoint("TOPLEFT")
    local panel = Theme.panel(lineup, L.calendarParticipants)
    panel:SetPoint("TOPLEFT", 0, -34)
    panel:SetPoint("BOTTOMRIGHT", 0, 22)
    self.lineupPanel = panel
    self.lineupText = panel.count
    local body = panel.body
    self.members = {}
    for index = 1, 10 do
        local control = Theme.tableRow(body, function()
            local row = self.visibleMembers[index]
            if row then
                self.selectedMember, self.message = row.guid, nil
                self:refresh()
            end
        end)
        Widgets.span(control, body, 0, -(index - 1) * sizes.row, 0)
        control.label = Theme.text(control, "body", colors.text)
        control.label:SetPoint("LEFT", 10, 0)
        control.label:SetWordWrap(false)
        control.SetText = function(row, text)
            row.label:SetText(text)
            row.text = text
        end
        control.role = Theme.chip(control, "sky", "")
        control.state = Theme.chip(control, "green", "")
        control.state:SetPoint("RIGHT", -10, 0)
        control.role:SetPoint("RIGHT", control.state, "LEFT", -6, 0)
        -- In the hour before a raid, what this member lacks.
        control.lacks = Theme.textLine(control, "meta", colors.goldTitle)
        control.lacks:SetPoint("LEFT", control.label, "RIGHT", 12, 0)
        control.lacks:SetPoint("RIGHT", control.role, "LEFT", -8, 0)
        self.members[index] = control
    end
    self.lineupEmpty = Theme.text(body, "body", colors.muted)
    self.lineupEmpty:SetPoint("TOPLEFT", 0, -6)
    self.memberPager = addon.PageParts.pager(body, function(step)
        self.memberPage = self.memberPage + step
        self:refresh()
    end)
    self.memberPager.next:SetPoint("BOTTOMRIGHT", 0, 40)
    self.memberPager.count:ClearAllPoints()
    self.memberPager.count:SetPoint("BOTTOMLEFT", 0, 44)
    self.lineupActions = {}
    local previous
    for index, option in ipairs({
        { "P", L.calendarPromote },
        { "W", L.calendarWait },
        { "A", L.calendarAuto },
    }) do
        local control = Theme.actionButton(body, "secondary", option[2], 128, function()
            self:result(self.service:decide(self.service:get(self.key), self.selectedMember, option[1]))
        end, 30)
        if previous then
            control:SetPoint("LEFT", previous, "RIGHT", 8, 0)
        else
            control:SetPoint("BOTTOMLEFT")
        end
        previous = control
        self.lineupActions[index] = control
    end
    self.invite = Theme.actionButton(body, "primary", L.calendarInvite, 120, function()
        self:result(self.service:invite(self.service:get(self.key), self.selectedMember))
    end, 30)
    self.invite:SetPoint("BOTTOMRIGHT")
end

--- In the hour before a raid: the line of who has everything, and lacks(guid) with what a
--- member lacks in words, which only who organizes and that member see.
function View:checkOf(record, lineup, at)
    local service, event = self.core.raidCheck, record.current
    if not service or not addon.RaidCheck.open(event, at) then
        return nil, function() end
    end
    local manage = self.service:canAct(event, true)
    return service:line(self.key, lineup),
        function(guid)
            local said = (manage or guid == self.core.character) and service:of(self.key, guid)
            local list = said and addon.RaidCheck.lacks(said) or {}
            return list[1] and table.concat(list, ", ") or nil
        end
end

function View:refreshLineup(record, at)
    local lineup, seats = self.service:lineup(record)
    local members = self.core.roster.members
    local _, height = self:size()
    local size =
        math.max(1, math.min(#self.members, math.floor((height - 34 - 22 - 34 - 24 - 84) / sizes.row)))
    local before
    self.memberPage, before = self.memberPager:set(self.memberPage, #lineup, size)
    self.visibleMembers = {}
    local selected
    for _, row in ipairs(lineup) do
        if row.guid == self.selectedMember then
            selected = row
            break
        end
    end
    Theme.setTrail(self.lineupBack, display(record.current.title))
    local checked, lacks = self:checkOf(record, lineup, at)
    local taken = L.calendarSeatsTaken:format(seats, record.current.capacity)
    self.lineupText:SetText(checked and taken .. " · " .. checked or taken)
    for index, control in ipairs(self.members) do
        local row = index <= size and lineup[before + index] or nil
        self.visibleMembers[index] = row
        control:SetShown(row ~= nil)
        if row then
            local member = members[row.guid]
            local name = display(member.target or L.none)
            control:SetText(name)
            control.label:SetTextColor(unpack(colors.text))
            Theme.setText(control.lacks, lacks(row.guid) or "")
            Theme.setChip(control.role, "sky", L.calendarRoles[row.role])
            Theme.setChip(control.state, statusChips[row.status] or "grey", L.calendarStates[row.status])
            Theme.stripeRow(control, index)
            Theme.selectRow(control, selected ~= nil and row.guid == selected.guid)
        end
    end
    Theme.setText(self.lineupEmpty, #lineup == 0 and L.calendarEmptyLineup or "")
    local event = record.current
    local canManage = Event.live(event, at) and self.service:canAct(event, true)
    local response = selected and record.responses[selected.guid]
    for _, control in ipairs(self.lineupActions) do
        control:SetShown(canManage == true and selected ~= nil)
        Theme.allow(
            control,
            response ~= nil and (response.status == "C" or response.status == "R"),
            L.why.noAnswer
        )
    end
    self.invite:SetShown(canManage == true and selected ~= nil and selected.guid ~= self.core.character)
    local seated = selected ~= nil and selected.status == "C"
    Theme.allow(
        self.invite,
        seated and not self.core.platform:inCombat(),
        seated and L.why.combat or L.why.noSeat
    )
end
