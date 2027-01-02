local _, addon = ...
local L, Widgets = addon.L, addon.Widgets
local Mouse, Pad, Page = addon.RosterForm, addon.PadForm, addon.RosterPage
local Roster, Week, Codec = addon.RaidRoster, addon.RosterWeek, addon.RosterWire
local text, words = L.roster, L.roster.form

-- The form of a roster with the joystick (PadForm.lua): what a choice brings and how it
-- is saved are of RosterForm.lua, which stays out of sight and keeps the values. And
-- the hours of the own evenings, which the mouse has under its line.
local Form = setmetatable({}, { __index = Mouse })
Form.__index = Form
addon.PadRosterForm = Form

local function summary(title, lines)
    return { title = title, text = table.concat(lines, "\n") }
end

--- go = { close(id), refused(reason) } as for RosterForm.
function Form.new(core, parent, frame, heading, go)
    local self = setmetatable(Mouse.new(core, parent, go), Form)
    self.scroll:Hide()
    self.name.letterTitle = words.name
    self.name.wrote = function()
        self:refresh()
    end
    self.pad = Pad.new(core, self.frame, frame, heading)
    -- What opens over the page stands over the rows too.
    self.picker = addon.NamePicker.new(Pad.over(self.frame, self.picker.pane))
    self.confirm = addon.PageParts.confirm(self.frame)
    return self
end

function Form:show(roster, content)
    Mouse.show(self, roster, content)
    self.pad:begin()
end

function Form:seatRows(rows)
    local seats, total = self.draft.seats, 0
    for _, role in ipairs(Roster.order) do
        total = total + seats[role]
    end
    rows[#rows + 1] = { title = words.seats }
    for _, role in ipairs(Roster.order) do
        rows[#rows + 1] = {
            key = role,
            name = L.calendarRoles[role],
            value = tostring(seats[role]),
            turn = function(step)
                seats[role] = math.max(0, math.min(seats[role] + Codec.mostSeats - total, seats[role] + step))
                self:refresh()
            end,
            about = words.total:format(total),
        }
    end
    return total
end

function Form:leadRows(rows)
    local draft, members = self.draft, self.core.roster.members
    rows[#rows + 1] = { title = words.leads }
    for index, guid in ipairs(draft.leads) do
        rows[#rows + 1] = {
            key = guid,
            name = Widgets.memberName(members[guid]),
            verb = text.pad.takeAway,
            press = function()
                table.remove(draft.leads, index)
                self:refresh()
            end,
            about = words.leadsAbout,
        }
    end
    if #draft.leads < Codec.mostLeads then
        rows[#rows + 1] = {
            key = "lead",
            name = words.lead,
            verb = L.gamepadPage.choose,
            press = function()
                self:pickLead()
            end,
            about = words.leadsAbout,
        }
    end
end

function Form:rows(content)
    local draft, rows, contents = self.draft, {}, {}
    for index, key in ipairs(Roster.contents) do
        contents[index] = { key, Page.contentName(self.core, key) }
    end
    if not self.roster then
        rows[1] = {
            key = "content",
            name = words.content,
            value = content,
            choices = Pad.list(contents, function()
                return draft.content
            end, function(key)
                self:chooseContent(key)
                self:refresh()
            end),
            about = words.contentAbout,
        }
    end
    rows[#rows + 1] = { key = "name", name = words.name, field = self.name }
    local total = self:seatRows(rows)
    self:leadRows(rows)
    if self.roster then
        rows[#rows + 1] = { title = words.open }
        rows[#rows + 1] = {
            key = "open",
            name = words.open,
            value = draft.state == "o" and words.opened or words.shut,
            turn = function()
                draft.state = draft.state == "o" and "s" or "o"
                self:refresh()
            end,
            about = words.openAbout,
        }
        rows[#rows + 1] = {
            key = "close",
            name = words.close,
            verb = words.close,
            press = function()
                self:askClose()
            end,
            about = words.closeText,
        }
    else
        local sources = {}
        for index, source in ipairs(self.sources) do
            sources[index] = { index, source[2] }
        end
        rows[#rows + 1] = { title = words.source }
        rows[#rows + 1] = {
            key = "source",
            name = words.source,
            value = self.sources[self.sourceIndex][2],
            choices = Pad.list(sources, function()
                return self.sourceIndex
            end, function(index)
                self.sourceIndex = index
                self:refresh()
            end),
            about = words.sourceAbout,
        }
    end
    return rows, total
end

function Form:refresh()
    local draft = self.draft
    local content = Page.contentName(self.core, draft.content)
    local rows, total = self:rows(content)
    local name = addon.trim(self.name:GetText() or "")
    self.pad:draw({
        title = self.roster and text.changeTitle or text.new,
        text = content,
        subject = addon.GoalsTabs.subject({ content = draft.content }),
        rows = rows,
        summary = summary(name ~= "" and Widgets.display(name) or content, { words.total:format(total) }),
        gold = {
            self.roster and words.save or words.create,
            function()
                self:finish()
            end,
            (name == "" or total < 1) and words.wrong or nil,
        },
    })
end

-- The hours --------------------------------------------------------------------------------

local Hours = {}
Hours.__index = Hours
addon.PadRosterHours = Hours

--- go = { close(), hours(from, till, day) }.
function Hours.new(core, parent, frame, heading, go)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetAllPoints()
    pane:Hide()
    return setmetatable(
        { core = core, frame = pane, go = go, pad = Pad.new(core, pane, frame, heading) },
        Hours
    )
end

--- For one day, or for every evening without it.
function Hours:show(day)
    self.scope = day
    self.frame:Show()
    self:refresh()
    self.pad:begin()
end

function Hours:refresh()
    local at = self.core.platform:serverTime()
    if not at then
        return
    end
    local week, today = self.core.raidRoster:week(self.core.character), Week.today(at)
    if self.scope and (self.scope < today or not Week.free(week, self.scope)) then
        self.scope = nil
    end
    local from, till = week.from, week.till
    if self.scope then
        from, till = select(2, Week.read(week, self.scope))
    end
    local scopes = { { 0, text.everyDay } }
    for day = today, today + Week.days - 1 do
        if Week.free(week, day) then
            scopes[#scopes + 1] = { day, addon.CalendarWords.sentence(Page.longDay(day)) }
        end
    end
    local shown = text.everyDay
    for _, scope in ipairs(scopes) do
        shown = scope[1] == self.scope and scope[2] or shown
    end
    local function change(newFrom, newTill)
        self.go.hours(newFrom, newTill, self.scope)
        self:refresh()
    end
    self.pad:draw({
        title = text.pad.hours,
        text = Page.hours(from, till),
        subject = addon.GoalsTabs.subject({ content = "barrowDeeps" }),
        rows = {
            {
                key = "scope",
                name = text.hoursAbout,
                value = shown,
                choices = Pad.list(scopes, function()
                    return self.scope or 0
                end, function(day)
                    self.scope = day > 0 and day or nil
                    self:refresh()
                end),
            },
            {
                key = "from",
                name = text.hoursFrom,
                value = Week.hour(from),
                turn = function(step)
                    local hour = math.max(Week.earliest, math.min(Week.latest, from + step))
                    change(hour, math.max(hour + 1, till))
                end,
            },
            {
                key = "till",
                name = text.hoursTill,
                value = Week.hour(till),
                turn = function(step)
                    change(from, math.max(from + 1, math.min(Week.last, till + step)))
                end,
            },
        },
        summary = summary(shown, { Page.hours(from, till) }),
        gold = { text.pad.done, self.go.close },
    })
end
