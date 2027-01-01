local _, addon = ...
local L, Theme, Sounds = addon.L, addon.Theme, addon.Sounds
local Parts, Pad = addon.PadParts, addon.PadForm
local words = L.soundPage

-- Opzioni › Suoni with the joystick (PadForm.lua): one row for each thing that makes
-- a sound. Left and right change it and it is heard at once, A opens the list and X
-- plays the one of the chosen row again. What the mouse has instead is SoundView.lua.
local View = {}
View.__index = View
addon.PadSounds = View

--- Plays the sound of a kind; when the game stays silent its row says so.
function View:listen(kind)
    local silent = Sounds.chosen(self.core, kind) ~= "none" and not Sounds.listen(self.core, kind)
    self.unheard = silent and kind or nil
    self:refresh()
end

local function kindRow(self, kind)
    local core, choice, values = self.core, Sounds.chosen(self.core, kind), {}
    for index, name in ipairs(Sounds.choicesOf(core, kind)) do
        values[index] = { name, L.soundChoices[name] }
    end
    local unheard = self.unheard == kind
    return {
        key = kind,
        name = L.soundKinds[kind],
        text = unheard and words.unheard or nil,
        textColor = Theme.colors.danger,
        value = L.soundChoices[choice],
        color = choice == "none" and Theme.colors.muted or nil,
        about = unheard and words.unheard or choice == "none" and words.silent or words.padAbout,
        choices = Pad.list(values, function()
            return Sounds.chosen(core, kind)
        end, function(name)
            Sounds.choose(core, kind, name)
            self:listen(kind)
        end),
    }
end

function View:refresh()
    local core = self.core
    local on = core.settings ~= nil and Sounds.on(core)
    local rows = {
        {
            key = "all",
            name = words.allOn,
            value = on,
            about = words.allHint,
            set = function(checked)
                if core.settings then
                    Sounds.setOn(core, checked)
                end
                self:refresh()
            end,
        },
    }
    for _, group in ipairs(on and Sounds.groups or {}) do
        if addon.SoundView.offered(core, group.key) then
            rows[#rows + 1] = { title = L.soundGroups[group.key] }
            for _, kind in ipairs(group.kinds) do
                rows[#rows + 1] = kindRow(self, kind)
            end
        end
    end
    self.pad:draw({
        title = L.sounds,
        text = words.padText,
        subject = self.subject,
        rows = rows,
        gold = {
            words.listen,
            function()
                if Sounds.chosen(core, self.pad.told) ~= "none" then
                    self:listen(self.pad.told)
                end
            end,
        },
    })
end

--- «Altro»: every sound as it was at the start, when one is not.
function View:more()
    if Sounds.on(self.core) and Sounds.changed(self.core) then
        return { { words.padReset, self.reset } }
    end
    return {}
end

function View.new(core, frame, heading)
    local pane = Parts.pane(frame, heading)
    local self = setmetatable({ core = core, pane = pane, signed = true }, View)
    self.subject = { file = addon.Art.picture("GuildFire") }
    self.pad = Pad.new(core, pane, frame, heading)
    self.reset = Parts.hidden(pane, function()
        Sounds.reset(core)
        self.unheard = nil
        self:refresh()
    end)
    -- The golden button is of the chosen row: the switch of all has no sound.
    function self.pad.tell(pad, data)
        Pad.tell(pad, data)
        local kind = data and data.choices and data.key
        pad.gold:SetShown(kind ~= nil and kind ~= false)
        local silent = kind and Sounds.chosen(core, kind) == "none"
        Theme.allow(pad.gold, not silent, silent and words.silent or nil)
    end
    pane:SetScript("OnHide", function()
        self.unheard = nil
    end)
    return self
end
