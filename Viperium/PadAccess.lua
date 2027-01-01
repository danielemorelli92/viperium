local _, addon = ...
local L, Theme = addon.L, addon.Theme
local Mouse, Parts, Guides = addon.RewardAccessView, addon.PadParts, addon.Guides
local colors, words = Theme.colors, L.padAccess

-- Accessi da sbloccare with the joystick: LT and RT turn the keys, and each is the list
-- of its steps with the sheet of the chosen one. X shows on the map where the next one
-- is done. What the steps are and how far the character is comes from
-- RewardAccessView.lua, which only draws them otherwise.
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
    local from = Mouse.fromLevel[self.target]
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

local function stepEntry(self, guide, step, index, stop)
    return {
        key = "step:" .. index,
        name = step.title or step.text,
        text = step.meta or "",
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
            }
        end,
    }
end

-- Called by the reader of each key, with the same things the page of the mouse draws.
function View:render(chips, items, stop, entrance)
    local guide, notes, steps = guideOf(self, self.target), {}, {}
    self.entrance = self:mapped(entrance) and entrance or nil
    for _, item in ipairs(items) do
        -- The amulet is what the steps lead to, not one of them.
        if item.state == "info" or item.title == L.accessAmuletTitle then
            notes[#notes + 1] = item.text
        else
            steps[#steps + 1] = item
        end
    end
    local entries, begin = { gateEntry(self, guide, chips, notes) }, nil
    for index, step in ipairs(steps) do
        local next = not begin and step.state ~= "done"
        local leads = next and stop and self:mapped(stop) and stop or nil
        entries[index + 1] = stepEntry(self, guide, step, index, leads)
        begin = begin or next and "step:" .. index or nil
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
    local core, owner = self.core, self.core.character
    self:firstTarget()
    if not force and self.fresh and self.owner == owner and self.guild == core.guild then
        return
    end
    if self.owner ~= owner or self.guild ~= core.guild then
        self.lastDalaran = nil
    end
    self.fresh, self.owner, self.guild = true, owner, core.guild
    self:showTarget()
end

function View:more()
    return self.following and self.follows(self.following) or {}
end
