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

--- Writes a button of `signed`, or hides it without a caption.
function Parts.write(platform, control, caption)
    control:SetShown(caption ~= nil)
    if caption then
        control.sign:SetAtlas(Keys.atlas(platform, control.button))
        Theme.setText(control.label, caption)
        Theme.font(control.label, "padHead")
        control:SetWidth(math.ceil(Theme.textWidth(control.label, 9)) + Parts.picture + 41)
    end
end

--- The picture of a button of the joystick; draw(platform) as the one connected has it.
function Parts.sign(parent, button)
    local sign = parent:CreateTexture(nil, "ARTWORK")
    sign:SetSize(Parts.picture, Parts.picture)
    function sign.draw(platform)
        sign:SetAtlas(Keys.atlas(platform, button))
    end
    return sign
end

--- The names of lists, or of groups of cards, that LT and RT turn: the one shown
--- between the one before and the one after. names = { { key, name, count } }. With
--- `near` it is turned by LB and RB.
function Parts.names(parent, platform, height, onTurn, near)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetPoint("TOPLEFT")
    bar:SetHeight(height)
    -- The pictures of its buttons are its own (GamepadPage.lua).
    bar.views, bar.padSigned = true, true
    -- LT and RT, also where no tabs take LB and RB.
    bar.far = not near
    bar.names, bar.at = {}, 1
    function bar.turn(step)
        local names = bar.names
        if #names < 2 then
            return false
        end
        onTurn(names[(bar.at - 1 + step) % #names + 1][1])
        return true
    end
    bar.signs = {}
    for index, button in
        ipairs(near and { "PADLSHOULDER", "PADRSHOULDER" } or { "PADLTRIGGER", "PADRTRIGGER" })
    do
        bar.signs[index] = Parts.sign(bar, button)
        bar.signs[index]:SetPoint(index == 1 and "LEFT" or "RIGHT", 0, 3)
    end
    bar.before = Parts.line(bar, "padBody", colors.secondary)
    bar.before:SetPoint("LEFT", Parts.picture + 12, 3)
    bar.after = Parts.line(bar, "padBody", colors.secondary)
    bar.after:SetPoint("RIGHT", -Parts.picture - 12, 3)
    bar.after:SetJustifyH("RIGHT")
    bar.now = Parts.line(bar, "padTitle", colors.goldBright)
    bar.now:SetPoint("CENTER", 0, 3)
    bar.now:SetJustifyH("CENTER")

    local function caption(name)
        return name and (name[3] and name[2] .. " " .. name[3] or name[2]) or ""
    end

    function bar.set(_, names, at, width)
        bar.names, bar.at = names, at
        bar:SetWidth(width)
        local many = #names > 1
        -- The one shown has the room it needs, the others what is left.
        Theme.setText(bar.now, caption(names[at]))
        local free = width - 2 * Parts.picture - 24
        local own = math.min(Theme.textWidth(bar.now, 12) + 24, free * 0.7)
        local side = math.floor((free - own) / 2)
        for index, sign in ipairs(bar.signs) do
            sign:SetShown(many)
            sign.draw(platform)
            local region = index == 1 and bar.before or bar.after
            local step = index == 1 and -1 or 1
            -- With two lists the other one is named once.
            local named = #names > 2 or many and step == (at == 1 and 1 or -1)
            local name = named and names[(at - 1 + step) % #names + 1]
            region:SetWidth(side)
            -- The number goes before the name is cut.
            Theme.setText(region, caption(name))
            if name and Theme.textWidth(region, 9) > side then
                Theme.fitText(region, name[2], "padBody", side)
            end
        end
        local room = width - 2 * (side + Parts.picture + 20)
        bar.now:SetWidth(room)
        Theme.fitText(bar.now, caption(names[at]), "padTitle", room)
    end
    return bar
end

--- The chapters of a sheet in the bar of the window, at the right, turned by LB and
--- RB. bar:set({ { key, name } }, key) draws them.
function Parts.chapters(pane, platform, onChoose)
    local bar = CreateFrame("Frame", nil, pane)
    bar:SetPoint("BOTTOMRIGHT", pane, "TOPRIGHT", 0, 20)
    bar:SetHeight(36)
    -- Over the bar, which has nothing there.
    bar:SetFrameLevel((pane:GetFrameLevel() or 1) + 14)
    bar.tabs = {}
    Theme.turning(bar, function()
        return bar.tabs
    end, function(tab)
        return tab.key == bar.chosen
    end, true)
    bar.chapters, bar.padSigned = true, true
    bar.signs = { Parts.sign(bar, "PADLSHOULDER"), Parts.sign(bar, "PADRSHOULDER") }
    bar.signs[1]:SetPoint("LEFT")
    bar.signs[2]:SetPoint("RIGHT")
    function bar.set(_, chapters, chosen)
        bar.chosen = chosen
        local x = Parts.picture + 10
        for index, chapter in ipairs(chapters) do
            local tab = bar.tabs[index]
            if not tab then
                tab = CreateFrame("Button", nil, bar)
                tab:SetHeight(36)
                tab.ground = Theme.roundGround(tab, colors.selected, 36)
                tab.name = Parts.line(tab, "padBody", colors.secondary)
                tab.name:SetPoint("CENTER")
                tab:SetScript("OnClick", function()
                    onChoose(tab.key)
                end)
                bar.tabs[index] = tab
            end
            tab.key = chapter[1]
            tab.ground:SetShown(tab.key == chosen)
            tab.name:SetTextColor(unpack(tab.key == chosen and colors.text or colors.secondary))
            Theme.setText(tab.name, chapter[2])
            -- Never opened, and worth it.
            addon.SpecializationNotice.blink(tab, chapter[3] == true)
            tab:SetWidth(math.ceil(Theme.textWidth(tab.name, 9)) + 28)
            tab:SetPoint("LEFT", x, 0)
            tab:Show()
            x = x + tab:GetWidth() + 4
        end
        for index = #chapters + 1, #bar.tabs do
            bar.tabs[index]:Hide()
        end
        for _, sign in ipairs(bar.signs) do
            sign:SetShown(#chapters > 1)
            sign.draw(platform)
        end
        bar:SetWidth(x + Parts.picture + 6)
        bar:SetShown(#chapters > 1)
    end
    return bar
end

--- What X and A do with an entry, on the two buttons of a page (self.gold and
--- self.accept), side by side from x, y.
function Parts.writeAnswers(self, entry, x, y)
    local platform = self.core.platform
    Parts.write(platform, self.gold, entry and entry.primary and entry.primary[1])
    Parts.write(platform, self.accept, entry and entry.open and (entry.verb or L.gamepadPage.open))
    for _, control in ipairs({ self.gold, self.accept }) do
        control:ClearAllPoints()
        control:SetPoint("TOPLEFT", x, y)
        x = control:IsShown() and x + control:GetWidth() + 14 or x
    end
end

--- «Ci sono» for an event, as what X does: only with one role to come with,
--- otherwise the choice is of the player, on the page of the event. So it is for who
--- already comes to another one at the same hours.
function Parts.coming(core, record, done)
    local role, at = "D", core.platform:serverTime()
    if at and core.raidRoster:clash(record, at) then
        return nil
    end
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

--- «In Panoramica» for «Altro»: more(id) gives its entries, and when there is no
--- place for another guide the way to where they can be taken away, `home`.
function Parts.following(core, parent, home)
    local chosen
    local follow = Parts.hidden(parent, function()
        local guides = addon.Guides.of(core)
        guides:follow(chosen, guides:follows(chosen) == nil)
    end)
    local leave = Parts.hidden(parent, home)
    return function(id)
        local guides = addon.Guides.of(core)
        chosen = id
        if not guides:follows(id) and guides:full() then
            return { { L.padDungeon.full:format(addon.Guides.limit), leave } }
        end
        return {
            {
                L.guideFollow,
                follow,
                checked = function()
                    return guides:follows(id) ~= nil
                end,
            },
        }
    end
end
