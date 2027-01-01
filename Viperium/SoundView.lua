local _, addon = ...
local L, Theme, Sounds = addon.L, addon.Theme, addon.Sounds
-- "Opzioni › Suoni": the switch of all the sounds and, for each thing that
-- makes one, which it is. The rows are those of "Generali" (ReleaseView.lua).
local View = setmetatable({}, { __index = addon.ReleaseView })
View.__index = View
addon.SoundView = View

local MENU, LISTEN = 200, 84

-- The list of the sounds of a kind, with the button to hear the one chosen.
local function addKind(self, kind)
    local core, menu, listen = self.core, nil, nil
    local row = self:addRow(L.soundKinds[kind], function(line)
        local control = CreateFrame("Frame", nil, line)
        control:SetSize(LISTEN + 8 + MENU, 30)
        listen = Theme.actionButton(control, "secondary", L.soundPage.listen, LISTEN, function()
            self:listen(kind)
        end, 30)
        listen:SetPoint("LEFT")
        menu = addon.ChoiceList.dropdown(control)
        menu:SetSize(MENU, 30)
        menu:SetPoint("RIGHT")
        menu:SetSelectionText(function()
            return L.soundChoices[Sounds.chosen(core, kind)]
        end)
        menu:SetupMenu(function(_, root)
            for _, choice in ipairs(Sounds.choicesOf(core, kind)) do
                root:CreateRadio(L.soundChoices[choice], function(value)
                    return Sounds.chosen(core, kind) == value
                end, function(value)
                    Sounds.choose(core, kind, value)
                    -- The client, or the list of the joystick, brings its own button up to date.
                    menu.drawn = value
                    self:listen(kind)
                end, choice)
            end
        end)
        return control
    end)
    row.kind, row.menu, row.listen = kind, menu, listen
    return row
end

function View.new(core, frame, heading)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -Theme.sizes.padX, 18)
    local self = setmetatable({ core = core, pane = pane, frame = frame, rows = {}, groups = {} }, View)
    pane:SetScript("OnHide", function()
        self.unheard = nil
    end)
    self:addScroll()
    self:addSection(L.soundPage.all)
    self.allRow = self:addRow(L.soundPage.allOn, function(line)
        self.all = Theme.toggle(line, function(checked)
            if core.settings then
                Sounds.setOn(core, checked)
            end
            self:refresh()
        end)
        return self.all
    end, L.soundPage.allHint)
    self.resetRow = self:addRow(L.soundPage.reset, function(line)
        return Theme.actionButton(line, "secondary", L.soundPage.resetButton, 120, function()
            Sounds.reset(core)
            self:refresh()
        end, 30)
    end, L.soundPage.resetHint)
    for index, group in ipairs(Sounds.groups) do
        local shown = { key = group.key, title = self:addSection(L.soundGroups[group.key]), kinds = {} }
        for at, kind in ipairs(group.kinds) do
            shown.kinds[at] = addKind(self, kind)
        end
        self.groups[index] = shown
    end
    return self
end

--- Plays the sound of a kind; when the game stays silent the row says so.
function View:listen(kind)
    local silent = Sounds.chosen(self.core, kind) ~= "none" and not Sounds.listen(self.core, kind)
    self.unheard = silent and kind or nil
    self:refresh()
end

-- What the player has: who cannot recruit, or plays without the joystick, does
-- not find sounds that never come.
function View.offered(core, group)
    if group == "recruiting" then
        return core:ready() and core.recruiting:visible()
    elseif group == "joystick" then
        return addon.GameWindows.gamepad(core.platform)
    end
    return true
end

function View:refresh()
    local core = self.core
    local on = core.settings ~= nil and Sounds.on(core)
    self.all:SetChecked(on)
    self.resetRow:SetShown(on and Sounds.changed(core))
    for _, group in ipairs(self.groups) do
        local shown = on and View.offered(core, group.key)
        group.title:SetShown(shown)
        for _, row in ipairs(group.kinds) do
            row:SetShown(shown)
            if shown then
                local choice = Sounds.chosen(core, row.kind)
                -- The page is brought up to date at every beat: a list made again then would
                -- lose the click of who has it open.
                if row.menu.drawn ~= choice then
                    row.menu.drawn = choice
                    row.menu:GenerateMenu()
                end
                Theme.allow(row.listen, choice ~= "none", L.soundPage.silent)
                local unheard = self.unheard == row.kind
                Theme.setText(row.caption, unheard and L.soundPage.unheard or L.soundKinds[row.kind])
            end
        end
    end
    self:arrange()
end
