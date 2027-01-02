local _, addon = ...
local L, Theme = addon.L, addon.Theme
local Mouse, Parts, Guides = addon.RewardAccessView, addon.PadParts, addon.Guides
local Side, Widgets = addon.AccessGuild, addon.Widgets
local colors, words = Theme.colors, L.padAccess

-- Accessi da sbloccare with the joystick: LT and RT turn the keys, and each is the list
-- of its steps with the sheet of the chosen one. X shows on the map where the next one
-- is done. After the steps, who in the guild is on the way and who has the key. What
-- the steps are and how far the character is comes from RewardAccessView.lua, which
-- only draws them otherwise.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadAccess = View

local icons = { done = "check", current = "right" }

function View.new(core, frame, heading, home)
    local pane = Parts.pane(frame, heading)
    local self = setmetatable({ core = core, pane = pane, signed = true }, View)
    self.list = addon.PadList.new(core, pane, function(target)
        self:choose(target)
    end)
    self.follows = Parts.following(core, pane, home)
    self.guildGo = Mouse.links(self)
    return self
end

function View:choose(target)
    self.target = target
    self:showTarget()
end

local function guideOf(self, target)
    return Guides.of(self.core):read(Guides.id("access", target)) or {}
end

-- What the key is, how the door opens and how else to get in.
local function gateEntry(self, guide, chips, notes)
    local said = {}
    for index, chip in ipairs(chips) do
        said[index] = chip[2]
    end
    local entrance, level = self.entrance, self:level()
    local from = Side.fromLevel[self.target]
    if level and level < from then
        said[#said + 1] = L.accessFromLevel:format(from)
    end
    return {
        key = "gate",
        extra = true,
        name = words.gate,
        text = said[1] or "",
        icon = "dungeon",
        color = guide.finished and colors.successText or nil,
        primary = entrance and {
            L.accessEntrance:format(entrance.place),
            function()
                local service = addon.WorldMap.entrance
                if not (service and service:lead(entrance.key)) then
                    self:openPlace(entrance)
                end
            end,
        } or nil,
        sheet = function()
            return {
                title = guide.title,
                text = L.accessCardMeta[self.target],
                subject = guide.subject,
                note = table.concat(said, "\n") .. "\n\n" .. table.concat(notes, "\n\n"),
            }
        end,
    }
end

local function stepEntry(self, guide, step, index, stop, company)
    local people = step.step and step.state ~= "done" and Side.people(company, step.step) or nil
    return {
        key = "step:" .. index,
        name = step.title or step.text,
        text = addon.joined(people, step.meta),
        value = step.state == "done" and words.done or step.note,
        icon = icons[step.state] or "ring",
        color = step.state == "done" and colors.secondary or nil,
        primary = stop and {
            self:caption(stop),
            function()
                self:openPlace(stop)
            end,
        } or nil,
        sheet = function()
            return {
                title = step.title or step.text,
                text = step.state == "done" and words.done or step.note or "",
                subject = guide.subject,
                note = step.meta and step.meta:gsub(" · (%a?)", function(letter)
                    return "\n" .. letter:upper()
                end) or nil,
                facts = people and { { L.accessGuild.title, people } } or nil,
            }
        end,
    }
end

-- Those at the step of the player, at the others and with the key: a row for each
-- list that has somebody, with the names in its sheet.
local function guildEntries(self, guide, company)
    local texts, entries = L.accessGuild, {}
    local search = self:searched()
    search = search and self.guildGo.search.can(search) and search or nil
    for _, list in ipairs({
        { "here", texts.same, "groups" },
        { "others", texts.others, "members" },
        { "owners", Side.ownersTitle(self.target), "check" },
    }) do
        local key, rows = list[1], company and company.known and company[list[1]] or {}
        if #rows > 0 then
            entries[#entries + 1] = {
                key = "guild:" .. key,
                extra = true,
                name = list[2],
                text = texts.title,
                value = tostring(#rows),
                icon = list[3],
                primary = key == "here" and search and {
                    texts.find,
                    function()
                        self.guildGo.search.open(search)
                    end,
                } or nil,
                sheet = function()
                    local facts = {}
                    for index, row in ipairs(rows) do
                        facts[index] = {
                            Widgets.memberName(row.member),
                            key == "others" and L.guideRank:format(row.done, row.total)
                                or Side.seen(row.member),
                        }
                    end
                    return {
                        title = list[2],
                        text = guide.title,
                        subject = guide.subject,
                        facts = facts,
                        note = texts.note,
                    }
                end,
            }
        end
    end
    return entries
end

-- Called by the reader of each key, with the same things the page of the mouse draws.
function View:render(chips, items, stop, entrance)
    local guide, notes, steps = guideOf(self, self.target), {}, {}
    self.entrance = self:mapped(entrance) and entrance or nil
    for _, item in ipairs(items) do
        if item.state == "info" then
            notes[#notes + 1] = item.text
        else
            steps[#steps + 1] = item
        end
    end
    local entries, begin = { gateEntry(self, guide, chips, notes) }, nil
    local company = self.companies and self.companies[self.target]
    for index, step in ipairs(steps) do
        local next = not begin and step.state ~= "done"
        local leads = next and stop and self:mapped(stop) and stop or nil
        entries[index + 1] = stepEntry(self, guide, step, index, leads, company)
        begin = begin or next and "step:" .. index or nil
    end
    for _, entry in ipairs(guildEntries(self, guide, company)) do
        entries[#entries + 1] = entry
    end
    self.following = #steps > 0 and Guides.id("access", self.target) or nil
    local names = {}
    for index, target in ipairs(Guides.accesses) do
        names[index] = { target, guideOf(self, target).title or L[target] }
    end
    -- A key opens on the step that comes next.
    if self.pointed ~= self.target then
        self.pointed = self.target
        self.list:point(begin or "gate")
    end
    self.list:set(names, self.target, entries)
end

function View:refresh(force)
    if self:changed(force) then
        self:showTarget()
    end
end

function View:more()
    return self.following and self.follows(self.following) or {}
end
