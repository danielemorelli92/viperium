local _, addon = ...
local L, Parts, Pad = addon.L, addon.PadParts, addon.PadForm

-- Opzioni with the joystick (PadForm.lua). Which options there are, what each one
-- does and when it has a meaning are read from the page of the mouse
-- (ReleaseView.lua), which stays out of sight: a row presses its control. What is
-- of the window of the mouse is left out: its menu, its size and the keyboard.
local View = { overMouse = true }
View.__index = View
addon.PadOptions = View

local function rowsOf(self)
    local mouse = self.mouse
    local rows, title = {}, nil
    local without = { [mouse.menuRow] = true, [mouse.windowRow] = true, [mouse.shortcutRow] = true }
    for index, line in ipairs(mouse.rows) do
        local control = line.control
        if line.section then
            title = line:IsShown() and { title = line.caption:GetText() } or nil
        elseif line:IsShown() and control:IsShown() and not without[line] then
            -- A name only over rows that are there.
            rows[#rows + 1], title = title, nil
            local toggle = control.knob ~= nil
            local turns
            if line == mouse.wheelRow then
                turns = false
            end
            local function press()
                control:Click("LeftButton")
                self:refresh()
            end
            rows[#rows + 1] = line.choices
                    and {
                        key = index,
                        name = line.caption:GetText(),
                        value = addon.GamepadWheel.caption(line.key),
                        choices = line.choices,
                        -- Only from the list: a key changed by a slip would be looked for.
                        turn = false,
                        about = line.hint:GetText() .. ".\n" .. L.gamepadWheel.keysReserve,
                    }
                or {
                    key = index,
                    name = line.caption:GetText(),
                    value = toggle and control:GetChecked() == true
                        or not toggle and control:GetText()
                        or false,
                    -- Not by a slip of the cross: without it this page is the mouse's.
                    turn = turns,
                    set = toggle and press or nil,
                    press = not toggle and press or nil,
                    verb = not toggle and control:GetText() or nil,
                    about = line.hint and line.hint:GetText() or nil,
                }
        end
    end
    return rows
end

function View:refresh()
    self.mouse:refresh()
    self.pad:draw({
        title = L.options,
        text = self.mouse.summary:GetText(),
        subject = self.subject,
        rows = rowsOf(self),
    })
end

function View.new(core, frame, heading, mouse)
    local pane = Parts.pane(frame, heading)
    local self = setmetatable({ core = core, pane = pane, mouse = mouse, signed = true }, View)
    mouse.pane:Hide()
    mouse.changed = function()
        if pane:IsVisible() then
            self:refresh()
        end
    end
    self.subject = { file = addon.Art.picture("GuildFire") }
    self.pad = Pad.new(core, pane, frame, heading)
    return self
end
