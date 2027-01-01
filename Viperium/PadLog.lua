local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Mouse, Parts, Look = addon.AwardLogView, addon.PadParts, addon.ScaglieUI
local colors, display, words = Theme.colors, Widgets.display, L.padLog

-- Registro with the joystick, for the addon administrator: the characters, then what
-- one got and lost, then all a movement rests on. Each is a list with its sheet
-- (PadList.lua); A goes in and B comes back to the row it left. What is read and what
-- explains it are of AwardLogView.lua.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadLog = View

function View.new(core, parent, heading)
    local pane = Parts.pane(parent, heading)
    local self = setmetatable({
        core = core,
        log = core.awardLog,
        parent = parent,
        pane = pane,
        signed = true,
        query = "",
    }, View)
    self.subject = { file = addon.Art.picture("GuildFire") }
    self.list = addon.PadList.new(core, pane, function() end)
    -- Never seen: its words come from the letters (Letters.lua).
    self.search = Theme.textField(pane, 200, L.awardLogSearch, 48)
    self.search:Hide()
    self.search.letterTitle = L.awardLogSearch
    local function changed(field)
        local query = addon.NameCatalog.key(field:GetText() or "")
        if query ~= self.query then
            self.query, self.guid, self.chosen = query, nil, nil
            self:refresh()
        end
    end
    self.search.wrote = changed
    self.search:HookScript("OnTextChanged", changed)
    self.find = Parts.hidden(pane, function()
        addon.GamepadPage.write(self.search)
    end)
    self.clear = Parts.hidden(pane, function()
        self.search:SetText("")
    end)
    return self
end

-- Goes to a character, to one of their movements, or back.
function View:go(guid, chosen)
    local left = self.chosen or self.guid
    self.guid, self.chosen = guid, chosen
    if not chosen then
        self.list:point(left)
    end
    self:refresh()
end

--- The movements of a character, as when something leads here.
function View:choose(guid)
    self.chosen = nil
    self:go(guid)
end

local function holds(points, scaglie)
    return L.awardLogHolds:format(Look.signed(points), Look.signed(scaglie))
end

-- The facts of a movement as titles with their rows.
local function partsOf(facts)
    local parts, rows = {}, {}
    parts[1] = { nil, rows }
    for _, fact in ipairs(facts) do
        if type(fact) ~= "table" then
            rows[#rows + 1] = { "right", fact }
        elseif fact.title then
            rows = {}
            parts[#parts + 1] = { fact.title, rows }
        else
            local detail = fact.detail and fact.detail:gsub("\n", " · ") or nil
            rows[#rows + 1] = { "right", addon.joined(fact[1], fact[2]), detail }
        end
    end
    return parts
end

-- The three lists ------------------------------------------------------------------------

local function drawPeople(self)
    local people, entries = self.log:characters(), {}
    for _, person in ipairs(people) do
        if
            self.query == ""
            or person.name and addon.NameCatalog.key(person.name):find(self.query, 1, true) ~= nil
        then
            local guid = person.guid
            entries[#entries + 1] = {
                key = guid,
                make = function()
                    local member = self.core.roster.members[guid]
                    local name = person.name and display(person.name) or L.awardLogUnknown
                    return {
                        name = name,
                        color = member and Theme.classColor(member.classID) or colors.text,
                        classID = member and member.classID,
                        icon = not member and "members" or nil,
                        online = member and member.presence == "memberStatusOnline",
                        text = holds(person.points, person.scaglie),
                        value = tostring(person.count),
                        verb = words.movements,
                        open = function()
                            self:go(guid)
                        end,
                        sheet = function()
                            return {
                                title = name,
                                color = member and Theme.classColor(member.classID) or nil,
                                text = not member and words.gone or "",
                                subject = self.subject,
                                facts = {
                                    { L.awardLogPoints, Look.signed(person.points) },
                                    { L.awardLogScaglie, Look.signed(person.scaglie) },
                                    { words.movements, tostring(person.count) },
                                },
                            }
                        end,
                    }
                end,
            }
        end
    end
    local message = #people > 0 and L.awardLogNotFound or L.awardLogEmpty .. "\n" .. L.awardLogEmptyHint
    self.list:set(
        { { "people", L.awardLogCharacters, #people > 0 and #people or nil } },
        "people",
        entries,
        not entries[1] and message or nil
    )
end

local function signed(value)
    return (value > 0 and "+" or "") .. Look.signed(value)
end

local function moved(row)
    local parts = {}
    if row.points ~= 0 then
        parts[1] = L.awardLogTotals:format(signed(row.points))
    end
    if row.scaglie ~= 0 or not parts[1] then
        parts[#parts + 1] = L.awardLogScaglieAmount:format(signed(row.scaglie))
    end
    return table.concat(parts, " · ")
end

local function movementEntry(self, row, key)
    local when = addon.CalendarWords.shortMoment(row.at, self.core.platform:serverTime())
    local step = L.awardLogSteps[row.step.what]
    local title = addon.joined(
        display(row.race.title or ""),
        row.step.what == "award" and row.place and L.scagliePlace:format(row.place)
    )
    return {
        name = title,
        text = addon.joined(when, step),
        value = moved(row),
        icon = row.race.kind == "tournament" and "tournaments" or "competitions",
        verb = words.all,
        open = function()
            self:go(self.guid, key)
        end,
        sheet = function()
            return {
                title = title,
                text = addon.joined(when, step),
                subject = self.subject,
                facts = {
                    { L.awardLogMovement, moved(row) },
                    { L.awardLogTotal, holds(row.totalPoints, row.totalScaglie) },
                },
                parts = partsOf(self:explain(row)),
            }
        end,
    }
end

-- Every row a movement rests on, whose sheet has the words whole.
local function drawFacts(self, row)
    local entries = {}
    for _, part in ipairs(partsOf(self:explain(row))) do
        for _, fact in ipairs(part[2]) do
            entries[#entries + 1] = {
                key = "fact:" .. #entries + 1,
                name = fact[2],
                text = fact[3] or part[1] or "",
                icon = "right",
                sheet = function()
                    return {
                        title = part[1] or L.awardLogSteps[row.step.what],
                        subject = self.subject,
                        note = fact[2] .. (fact[3] and "\n\n" .. fact[3]:gsub(" · ", "\n") or ""),
                    }
                end,
            }
        end
    end
    self.list:set({ { "facts", display(row.race.title or ""), #entries } }, "facts", entries)
end

local function drawMovements(self, rows)
    local entries = {}
    for index, row in ipairs(rows) do
        entries[index] = {
            key = row.key,
            make = function()
                return movementEntry(self, row, row.key)
            end,
        }
    end
    self.list:set({ { self.guid, self:named(self.guid), #rows } }, self.guid, entries)
end

function View:refresh(quiet)
    if not self.log:canView() then
        return
    end
    if addon.PageParts.settled(self, self.core.platform:serverTime(), quiet) then
        return
    end
    self.log:update()
    local rows, found = self.guid and self.log:movements(self.guid) or {}, nil
    for _, row in ipairs(rows) do
        row.key = row.id .. "#" .. row.index
        found = found or row.key == self.chosen and row or nil
    end
    self.chosen = found and self.chosen or nil
    if found then
        drawFacts(self, found)
    elseif rows[1] then
        drawMovements(self, rows)
    else
        self.guid = nil
        drawPeople(self)
    end
    local told = addon.joined(self.guid, self.chosen)
    if self.told ~= told then
        self.told = told
        if self.onTab then
            self.onTab()
        end
    end
end

--- The crumbs: B goes back a list at a time.
function View:shellPath()
    if not self.guid then
        return nil
    end
    local path = {
        {
            text = L.awardLog,
            open = function()
                self:go()
            end,
        },
    }
    path[2] = { text = self:named(self.guid) }
    if self.chosen then
        path[2].open = function()
            self:go(self.guid)
        end
        path[3] = { text = words.all }
    end
    return path
end

function View:more()
    if self.guid then
        return {}
    end
    local more = { { L.awardLogSearch, self.find } }
    if self.query ~= "" then
        more[2] = { words.clear, self.clear }
    end
    return more
end
