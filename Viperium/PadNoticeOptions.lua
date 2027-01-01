local _, addon = ...
local L, Notice, Card = addon.L, addon.Notifications, addon.NoticeCard
local Parts, Pad = addon.PadParts, addon.PadForm

-- Opzioni › Avvisi with the joystick (PadForm.lua): when each kind of notice comes,
-- then where, how large and how long. With the mouse it is InboxSettings.lua, which
-- also has the groups. X shows a notice as it is now.
local View = {}
View.__index = View
addon.PadNoticeOptions = View

-- The saved preferences, to change them; nil while the settings are not read.
local function settings(self)
    return self.core.settings and Notice.preferences(self.core.settings, true)
end

local function named(list, values, chosen)
    for _, value in ipairs(values) do
        if value[1] == chosen then
            return value[2]
        end
    end
    return list
end

-- A row with a few values: `pick(value, stored)` keeps the new one.
local function choiceRow(self, key, name, values, chosen, pick, about)
    return {
        key = key,
        name = name,
        value = named("", values, chosen),
        about = about,
        choices = Pad.list(values, function()
            return chosen
        end, function(value)
            local stored = settings(self)
            if stored then
                pick(value, stored)
                self:refresh()
            end
        end),
    }
end

-- On is how they start, so only "off" is saved.
local function switchRow(self, key, name, about, after)
    local stored = self.core.settings and Notice.preferences(self.core.settings)
    return {
        key = key,
        name = name,
        value = not (stored and stored[key] == false),
        about = about,
        set = function(on)
            local kept = settings(self)
            if kept then
                if on then
                    kept[key] = nil
                else
                    kept[key] = false
                end
                if after then
                    after()
                end
                self:refresh()
            end
        end,
    }
end

local function kindRows(self, rows)
    local core, modes = self.core, { { "auto", L.noticeModesShort.auto } }
    for _, mode in ipairs(Notice.modes) do
        modes[#modes + 1] = { mode, L.noticeModesShort[mode] }
    end
    for _, group in ipairs(addon.InboxView.groups) do
        rows[#rows + 1] = { title = L.noticeGroups[group[1]] }
        for index = 2, #group do
            local category = group[index]
            local mode = core.settings and Notice.explicitMode(core.settings, category) or "auto"
            rows[#rows + 1] = choiceRow(
                self,
                category,
                L.noticeCategories[category],
                modes,
                mode,
                function(value, stored)
                    stored[category] = value ~= "auto" and value or nil
                end,
                L.padNoticeOptions.modes[mode]
            )
        end
    end
end

local function lookRows(self, rows)
    local core = self.core
    local look, places, scales, durations = Card.style(core), {}, {}, {}
    for index, value in ipairs(Card.places) do
        places[index] = { value, L.noticePlaces[value] }
    end
    for index, value in ipairs(Card.scales) do
        scales[index] = { value, L.noticeSizes[index] }
    end
    for index, value in ipairs(Notice.durations) do
        durations[index] = { value, L.noticeSeconds:format(value) }
    end
    rows[#rows + 1] = { title = L.noticeStyleTitle }
    rows[#rows + 1] = choiceRow(self, "place", L.noticePosition, places, Card.placement(look), function(value)
        Card.setPlacement(core, value)
    end, L.padNoticeOptions.look)
    rows[#rows + 1] = choiceRow(self, "scale", L.noticeSize, scales, Card.scale(look), function(value)
        Card.style(core, true).scale = value
    end, L.padNoticeOptions.look)
    rows[#rows + 1] = choiceRow(
        self,
        "duration",
        L.noticeDurationLabel,
        durations,
        core.settings and Notice.duration(core.settings),
        function(value, stored)
            stored.duration = value
        end
    )
    rows[#rows + 1] = switchRow(self, "eventPersistent", L.noticeEventKeep)
    rows[#rows + 1] = switchRow(self, "vibration", L.noticeVibration, nil, function()
        addon.GamepadKeys.shake(core)
    end)
    rows[#rows + 1] = {
        key = "sounds",
        name = L.sounds,
        value = L.soundPage.open,
        about = L.padNoticeOptions.sounds,
        press = self.openSounds,
    }
end

function View:refresh()
    local rows = {}
    kindRows(self, rows)
    lookRows(self, rows)
    self.pad:draw({
        title = L.navigationTabs.notificationSettings,
        text = L.noticeAutoMeaning,
        subject = self.subject,
        rows = rows,
        gold = { L.noticeSample, self.core.previewNotice },
    })
end

function View.new(core, frame, heading, _, _, openSounds)
    local pane = Parts.pane(frame, heading)
    local self = setmetatable({ core = core, pane = pane, signed = true, openSounds = openSounds }, View)
    self.subject = { file = addon.Art.picture("GuildFire") }
    self.pad = Pad.new(core, pane, frame, heading)
    return self
end
