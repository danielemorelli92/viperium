local _, addon = ...
local L, Widgets, Words = addon.L, addon.Widgets, addon.CalendarWords
local Numbers, Yield, Parts = addon.RecruitNumbers, addon.RecruitYieldView, addon.PadParts
local texts, words = L.recruit, L.padRecruit

-- Quadro › Reclutamento with the joystick: the campaigns that are over and what the
-- messages gave by zone, hour and day are lists turned by LT and RT (PadList.lua). A
-- campaign opens on its numbers and its people; with A a zone, an hour or a day is
-- the one the other two lists keep to. The counts are those of the page of the mouse.
local View = {}
View.__index = View
addon.PadRecruitBoard = View

local spans = { 30, 90, 0 }
local kinds = { "zone", "band", "day" }

local function subject(self)
    self.subject = self.subject or { file = addon.Art.picture("GuildFire") }
    return self.subject
end

function View.new(core, parent, onChange)
    local self = setmetatable({ core = core, listed = "list", span = 90, chosen = {} }, View)
    self.onChange = onChange
    self.list = addon.PadList.new(core, parent, function(key)
        self.listed = key
        self:refresh()
    end)
    self.periods = {}
    for index, span in ipairs(spans) do
        self.periods[index] = Parts.hidden(parent, function()
            self.span = span
            self:refresh()
        end)
    end
    self.all = Parts.hidden(parent, function()
        self.chosen = {}
        self:refresh()
    end)
    return self
end

local function titleOf(self, campaign)
    return Words.sentence(Words.shortMoment(campaign.start, self.core.platform:serverTime()))
end

--- Opens a campaign that is over; without one, the list with the choice on it.
function View:show(campaign)
    if not campaign and self.open then
        self.list:point("past:" .. self.open.start)
    end
    self.open = campaign
    self:refresh()
    self.onChange()
end

local function campaignEntry(self, campaign)
    local service, name = self.core.recruiting, titleOf(self, campaign)
    local totals = service:totals(campaign)
    local starter = service:memberName(campaign.starter)
    local started = campaign.solo and texts.alone .. " · " .. starter or texts.boardStarter:format(starter)
    return {
        key = "past:" .. campaign.start,
        name = name,
        text = started,
        value = tostring(totals.entered),
        icon = "announcements",
        open = function()
            self:show(campaign)
        end,
        sheet = function()
            return {
                title = name,
                text = started,
                subject = subject(self),
                facts = {
                    { texts.boardColumns.length, Numbers.length(campaign.stop - campaign.start) },
                    { texts.boardColumns.people, tostring(totals.recruiters + totals.helpers) },
                    { texts.boardColumns.sent, tostring(totals.sent) },
                    { texts.boardColumns.replies, tostring(totals.replies) },
                    { texts.boardColumns.invited, tostring(totals.invited) },
                    { texts.boardColumns.entered, tostring(totals.entered) },
                    totals.stayed and { texts.boardColumns.stayed, tostring(totals.stayed) } or nil,
                },
            }
        end,
    }
end

local function personEntry(self, entry)
    local person, member = entry.person, entry.member
    local name = member and Widgets.memberName(member) or texts.gone
    local role = person.recruiter and texts.isRecruiter or texts.isHelper
    local color = member and addon.Theme.classColor(member.classID) or addon.Theme.colors.muted
    return {
        key = "person:" .. entry.guid,
        name = name,
        color = color,
        text = role,
        value = tostring(person.sent or 0),
        classID = member and member.classID,
        icon = not member and "members" or nil,
        sheet = function()
            local facts = {}
            for index, key in ipairs({ "sent", "replies", "invited", "entered" }) do
                facts[index] = { texts.boardColumns[key], tostring(person[key] or 0) }
            end
            return { title = name, color = color, text = role, subject = subject(self), facts = facts }
        end,
    }
end

-- One line of what the messages gave: a zone, some hours, a day.
local function yieldEntry(self, kind, entry, best)
    local name = Yield.name(self, kind, entry.key)
    local chosen = self.chosen[kind] == entry.key
    local columns = texts.yieldColumns
    local rate = entry.rate and texts.yieldRate:format(Yield.hundred(entry.rate)) or texts.yieldFew
    return {
        key = kind .. ":" .. entry.key,
        name = name,
        text = rate,
        value = chosen and words.chosen or nil,
        color = entry == best and addon.Theme.colors.goldTitle or nil,
        icon = chosen and "check" or "competitions",
        verb = chosen and words.allOf or words.only,
        open = function()
            self.chosen[kind] = not chosen and entry.key or nil
            self:refresh()
        end,
        sheet = function()
            return {
                title = name,
                text = rate,
                subject = subject(self),
                note = entry == best and texts.yieldBest:format(name) or words.onlyAbout,
                facts = {
                    { columns.sent, tostring(entry.sent) },
                    { texts.boardColumns.replies, tostring(entry.replies) },
                    { columns.entered, tostring(entry.entered) },
                    entry.level and { columns.level, tostring(entry.level) } or nil,
                },
            }
        end,
    }
end

local function refreshOpen(self)
    local campaign, entries = self.open, {}
    local people = self.core.recruiting:pastPeople(campaign)
    local key = self.listed == "people" and "people" or "numbers"
    if key == "numbers" then
        entries = addon.PadRecruit.numbersOf(self.core, campaign)
    else
        for index, entry in ipairs(people) do
            entries[index] = personEntry(self, entry)
        end
    end
    self.list:set({ { "numbers", words.lists.numbers }, { "people", words.people, #people } }, key, entries)
end

function View:refresh()
    if self.open then
        return refreshOpen(self)
    end
    local service = self.core.recruiting
    local past, alone, entries = {}, {}, {}
    for _, row in ipairs(service:pastList()) do
        local list = row.solo and alone or past
        list[#list + 1] = row
    end
    local data = service:yieldTotals(self.span > 0 and self.span or nil, self.chosen)
    local names = { { "list", words.past.list, #past } }
    if alone[1] then
        names[2] = { "alone", words.past.alone, #alone }
    end
    for _, kind in ipairs(kinds) do
        names[#names + 1] = { kind, words.past[kind], #data[kind] }
    end
    local known = false
    for _, name in ipairs(names) do
        known = known or name[1] == self.listed
    end
    self.listed = known and self.listed or "list"
    local message
    if data[self.listed] then
        local best = addon.Recruiting.bestYield(data[self.listed])
        for index, entry in ipairs(data[self.listed]) do
            entries[index] = yieldEntry(self, self.listed, entry, best)
        end
        message = next(service:yields()) and texts.yieldNoneSpan or texts.yieldNone
    else
        for index, row in ipairs(self.listed == "alone" and alone or past) do
            entries[index] = {
                key = "past:" .. row.start,
                make = function()
                    return campaignEntry(self, row)
                end,
            }
        end
        message = texts.boardNone
    end
    self.list:set(names, self.listed, entries, not entries[1] and message or nil)
end

--- «Altro»: of which days the messages are counted, and every one of them again.
function View:more()
    if self.open or self.listed == "list" or self.listed == "alone" then
        return {}
    end
    local more = {}
    for index, span in ipairs(spans) do
        more[index] = {
            texts.yieldSpans[index],
            self.periods[index],
            checked = function()
                return self.span == span
            end,
        }
    end
    if next(self.chosen) then
        more[#more + 1] = { words.everything, self.all }
    end
    return more
end

--- What follows the name of the page in the bar.
function View:path()
    if not self.open then
        return { { text = L.recruiting } }
    end
    return {
        {
            text = L.recruiting,
            open = function()
                self.listed = self.open.solo and "alone" or "list"
                self:show(nil)
            end,
        },
        { text = titleOf(self, self.open) },
    }
end
