local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Mouse, Pad, Parts = addon.AnnouncementsView, addon.PadForm, addon.PadParts
local display, words = Widgets.display, L.padAnnouncements

-- Annunci with the joystick: the announcements in a list with the whole text beside
-- it, and the form to write one (PadForm.lua). Who may do what is as in
-- AnnouncementsView.lua.
local View = {}
View.__index = View
addon.PadAnnouncements = View

local hours = { 3, 6, 12, 24, 48, 72, 168 }

local function keyOf(record)
    return record.owner .. ":" .. record.id
end

function View:entryOf(record, at, publish)
    local core = self.core
    local author, own = core.roster.members[record.owner], record.owner == core.character
    local name, color = Widgets.memberName(author), Theme.classColor(author and author.classID)
    local online = author and author.presence == "memberStatusOnline"
    local dates = L.announcementDates:format(
        addon.CalendarWords.shortMoment(record.changed, at),
        Mouse.remaining(record.expires - at)
    )
    local edits = own and publish
    return {
        key = keyOf(record),
        record = record,
        own = own,
        name = display(record.text),
        text = name .. " · " .. dates,
        classID = author and author.classID,
        online = online,
        color = Theme.colors.text,
        verb = edits and L.announcementEdit or nil,
        open = edits and function()
            self:compose(record)
        end or nil,
        primary = not own and author and author.target and {
            L.profileContact,
            function()
                Mouse.whisper(self, record)
            end,
        } or nil,
        sheet = function()
            return {
                title = name,
                color = color,
                text = online and L.announcementOnline or "",
                subject = self.subject,
                note = display(record.text),
                facts = {
                    { words.written, addon.CalendarWords.shortMoment(record.changed, at) },
                    { words.ends, Mouse.remaining(record.expires - at) },
                },
            }
        end,
    }
end

function View:compose(record)
    self.editing, self.composing, self.message = record, true, nil
    self.text:SetText(record and record.text or "")
    self:refresh()
    self.form:begin()
end

function View:close()
    self.editing, self.composing = nil, nil
    self:refresh()
end

-- One line on the wire, as for the mouse.
function View:publish()
    local text = self.text:GetText():gsub("%s*[\r\n]+%s*", " ")
    self.message = self.core.announcements:save(text, self.lasts, self.editing)
    if self.message == "announcementSaved" then
        self.editing, self.composing = nil, nil
    end
    self:refresh()
end

function View:withdraw(record)
    self.message = self.core.announcements:save("", nil, record, true)
    self:refresh()
end

function View:drawForm()
    local text, values = addon.trim(self.text:GetText() or ""), {}
    for index, count in ipairs(hours) do
        values[index] = { count, words.hours[index] }
    end
    local shown
    for _, entry in ipairs(values) do
        shown = entry[1] == self.lasts and entry[2] or shown
    end
    local rows = {
        { key = "text", name = words.text, field = self.text, about = words.textAbout },
    }
    if not self.editing then
        rows[2] = {
            key = "hours",
            name = L.announcementDuration,
            value = shown,
            choices = Pad.list(values, function()
                return self.lasts
            end, function(count)
                self.lasts = count
                self:refresh()
            end),
            about = words.hoursAbout,
        }
    end
    self.form:draw({
        title = self.editing and L.announcementEditTitle or L.announcementNew,
        text = words.about,
        subject = self.subject,
        rows = rows,
        summary = { title = words.seen, text = text ~= "" and display(text) or words.nothing },
        problem = self.message and L[self.message] or nil,
        gold = {
            self.editing and L.announcementPublish or words.publish,
            function()
                self:publish()
            end,
            text == "" and words.nothing or nil,
        },
    })
end

function View:drawList(at, ready)
    local service, entries = self.core.announcements, {}
    for index, record in ipairs(ready and service:list(at) or {}) do
        entries[index] = self:entryOf(record, at, self.publishes)
    end
    local many = #entries
    if self.publishes then
        entries[many + 1] = {
            key = "new",
            extra = true,
            name = L.announcementNew,
            text = words.new,
            icon = "announcements",
            verb = L.announcementNew,
            open = function()
                self:compose()
            end,
            sheet = function()
                return {
                    title = L.announcementNew,
                    text = many == 0 and L.announcementEmpty or words.new,
                    subject = self.subject,
                }
            end,
        }
    end
    self.list:set(
        { { "all", L.announcements, many } },
        "all",
        entries,
        not entries[1] and L.announcementEmpty or nil
    )
    Theme.setText(self.status, self.message and L[self.message] or "")
end

function View:refresh()
    local core = self.core
    local at = core.platform:serverTime()
    local ready = at and core:verified()
    if ready then
        core.announcements:touch()
    end
    self.publishes = ready and core.policy:displayCan("publishAnnouncement") == true or false
    if self.editing and not (ready and core.announcements:get(keyOf(self.editing), at)) then
        self.editing, self.composing = nil, nil
    end
    self.composing = self.publishes and self.composing or nil
    self.board:SetShown(not self.composing)
    self.formPane:SetShown(self.composing == true)
    if self.composing then
        self:drawForm()
    else
        self:drawList(at, ready)
    end
    if self.onTab and self.told ~= (self.composing or false) then
        self.told = self.composing or false
        self.onTab()
    end
end

--- Chooses an announcement, as when a notice leads here.
function View:select(record)
    self.editing, self.composing, self.message = nil, nil, nil
    self.list.focus = keyOf(record)
    self:refresh()
    for _, row in ipairs(self.list.table.rows) do
        if row.entry == self.list.focus then
            self.frame.begin = row
        end
    end
end

function View:more()
    local entry, more = self.list.shown, {}
    if self.composing then
        return more
    elseif entry and entry.record then
        if entry.own or self.core.policy:displayCan("moderatePublic") then
            more[1] = { L.announcementWithdraw, self.remove, own = true }
        end
    end
    if self.publishes then
        more[#more + 1] = { L.announcementNew, self.create }
    end
    return more
end

function View:shellPath()
    return self.composing
            and {
                {
                    text = L.announcements,
                    open = function()
                        self:close()
                    end,
                },
                { text = self.editing and L.announcementEditTitle or L.announcementNew },
            }
        or nil
end

function View.new(core, frame, heading)
    local pane = Parts.pane(frame, heading)
    local self = setmetatable({ core = core, frame = frame, pane = pane, signed = true, lasts = 24 }, View)
    self.subject = { file = addon.Art.picture("GuildFire") }
    self.board, self.formPane = CreateFrame("Frame", nil, pane), CreateFrame("Frame", nil, pane)
    self.board:SetAllPoints()
    self.formPane:SetAllPoints()
    self.list = addon.PadList.new(core, self.board, function() end)
    self.status = Parts.line(self.board, "padNote", Theme.colors.goldTitle)
    self.status:SetPoint("BOTTOMLEFT", 0, 4)
    self.form = Pad.new(core, self.formPane, frame, heading)
    self.text = Pad.field(self.formPane, { limit = 180, title = words.text }, function()
        self:refresh()
    end)
    self.create = Parts.hidden(self.board, function()
        self:compose()
    end)
    self.remove = Parts.hidden(self.board, function()
        local entry = self.list.shown
        if entry and entry.record then
            self:withdraw(entry.record)
        end
    end)
    return self
end
