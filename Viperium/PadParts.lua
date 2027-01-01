local _, addon = ...
local L, Theme, Keys = addon.L, addon.Theme, addon.GamepadKeys
local colors = Theme.colors

-- What the pages made for the joystick share: their lines of text and the two
-- buttons that say what X and A do.
local Parts = { button = 46, picture = 28 }
addon.PadParts = Parts

--- The room of a page on the whole screen, under the bar.
function Parts.pane(frame, title)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -addon.GamepadStage.margin, 0)
    return pane
end

function Parts.line(parent, style, color)
    local region = Theme.textLine(parent, style, color)
    region.style = style
    if region.SetShadowOffset then
        region:SetShadowColor(0, 0, 0, 1)
        region:SetShadowOffset(1, -1)
    end
    return region
end

-- A button with the picture of what presses it inside. The one of A is only
-- drawn: A presses the card.
function Parts.signed(parent, kind, button, onClick)
    local control
    if onClick then
        control = Theme.actionButton(parent, kind, "", 120, onClick, Parts.button)
        control.padSigned = true
    else
        control = CreateFrame("Frame", nil, parent)
        control:SetHeight(Parts.button)
        Theme.roundBox(control, Theme.hex("#1B2A24"), Theme.hex("#9C7F48"), Parts.button)
        control.label = Theme.text(control, "padHead", colors.text)
    end
    control.sign = control:CreateTexture(nil, "OVERLAY")
    control.sign:SetSize(Parts.picture, Parts.picture)
    control.sign:SetPoint("LEFT", 12, 0)
    control.button = button
    control.label:ClearAllPoints()
    control.label:SetPoint("LEFT", 12 + Parts.picture + 9, 0)
    return control
end

local function write(platform, control, caption)
    control:SetShown(caption ~= nil)
    if caption then
        control.sign:SetAtlas(Keys.atlas(platform, control.button))
        Theme.setText(control.label, caption)
        Theme.font(control.label, "padHead")
        control:SetWidth(math.ceil(Theme.textWidth(control.label, 9)) + Parts.picture + 41)
    end
end

--- What X and A do with an entry, on the two buttons of a page (self.gold and
--- self.accept), side by side from x, y.
function Parts.writeAnswers(self, entry, x, y)
    local platform = self.core.platform
    write(platform, self.gold, entry and entry.primary and entry.primary[1])
    write(platform, self.accept, entry and entry.open and (entry.verb or L.gamepadPage.open))
    for _, control in ipairs({ self.gold, self.accept }) do
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", x, y)
        x = control:IsShown() and x + control:GetWidth() + 14 or x
    end
end

--- «Ci sono» for an event, as what X does: only with one role to come with,
--- otherwise the choice is of the player, on the page of the event.
function Parts.coming(core, record, done)
    local role = "D"
    if addon.CalendarEvent.asksRole(record.current) then
        local mine, own = core.groups:myRoles(), {}
        for _, known in ipairs(addon.SignalModel.roles) do
            if addon.SignalModel.hasRole(mine, known.bit) then
                own[#own + 1] = known.name
            end
        end
        role = #own == 1 and own[1]
    end
    return role
            and {
                L.calendarAnswers.C,
                function()
                    done(core.calendar:respond(record, "C", role))
                end,
            }
        or nil
end

--- A button that is never seen, for «Altro» (GamepadSheet.lua).
function Parts.hidden(parent, run)
    local button = CreateFrame("Button", nil, parent)
    button:Hide()
    button:SetScript("OnClick", run)
    return button
end
