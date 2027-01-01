local _, addon = ...
local L, Widgets = addon.L, addon.Widgets
local Parts, Pad, Permissions = addon.PadParts, addon.PadForm, addon.Permissions
local display, words = Widgets.display, L.padAdmin

-- Amministrazione with the joystick (PadForm.lua): a row for each rank, for each
-- permission and for what holds for the whole guild. What may be changed, and how it
-- is told, is of the page of the mouse (AdminView.lua), which stays out of sight.
-- Left and right change nothing here: each choice goes to the whole guild.
local View = { overMouse = true }
View.__index = View
addon.PadAdmin = View

local function rankRows(self, rows)
    local mouse, core = self.mouse, self.core
    rows[#rows + 1] = { title = L.adminRankColumn }
    for role = 2, 6 do
        local shown = mouse.roleRows[role]
        local values = { { 0, L.none } }
        for order = 2, 32 do
            local rank = core.roster and core.roster.ranks[order]
            if rank then
                values[#values + 1] = { order, display(rank.label) }
            end
        end
        rows[#rows + 1] = {
            key = "rank:" .. role,
            name = L.rankNames[role],
            value = shown.rankLabel or L.none,
            turn = false,
            off = self.off,
            about = words.rank,
            choices = Pad.list(values, function()
                return shown.rankOrder or 0
            end, function(order)
                mouse:report(core.policy:mapRank(role, order))
            end),
        }
    end
end

local function permissionRows(self, rows)
    local mouse, core = self.mouse, self.core
    local caps = core.policy:caps()
    rows[#rows + 1] = { title = L.adminPermissions }
    for index, definition in ipairs(Permissions.capabilities) do
        if not definition.administrator then
            local level = tonumber(caps:sub(index, index)) or 0
            local values = { { 0, words.nobody } }
            for role = 1, definition.ceiling or 6 do
                values[#values + 1] = { role, words.from:format(L.rankNames[role]) }
            end
            rows[#rows + 1] = {
                key = definition.key,
                name = L.adminCapShort[definition.key],
                value = level == 0 and words.nobody or words.from:format(L.rankNames[level]),
                turn = false,
                off = self.off,
                about = words.permission,
                choices = Pad.list(values, function()
                    return level
                end, function(role)
                    mouse:report(core.policy:changeCapability(definition.key, role))
                end),
            }
        end
    end
end

-- What one press would change for the whole guild, its row going away after it: the red
-- button is held down, or a second A would be for the row that takes its place.
local function ask(self, title, text, caption, run)
    self.confirm:ask({
        title = title,
        text = text,
        actions = {
            {
                caption,
                "red",
                function()
                    self.mouse:report(run())
                end,
            },
        },
    })
end

local function guildRows(self, rows)
    local mouse, core = self.mouse, self.core
    local release, all = core.release, core.discord:allLoot()
    rows[#rows + 1] = { title = words.guild }
    rows[#rows + 1] = {
        key = "loot",
        name = L.adminAllLoot,
        value = all,
        turn = false,
        off = self.off,
        about = L.adminAllLootHelp[all],
        set = function(on)
            mouse:report(core.discord:setAllLoot(on))
        end,
    }
    local required = release.required
    if not required or required.code < release.current.code then
        rows[#rows + 1] = {
            key = "floor",
            name = L.adminFloor,
            value = L.adminRaiseFloor,
            off = self.off,
            about = words.floor,
            press = function()
                local text = release.current.text
                ask(self, L.adminFloor, words.floorAsk:format(text), L.adminRaiseFloor, function()
                    return release:setFloor(text)
                end)
            end,
        }
    end
    -- The ranks as the addon finds them, when they were changed by hand.
    mouse:content(mouse.authority)
    if mouse.label then
        rows[#rows + 1] = {
            key = "default",
            name = L.adminRankColumn,
            value = mouse.label,
            off = self.off,
            about = L.rankMappingSaved,
            press = function()
                ask(self, L.adminRankColumn, words.defaultAsk, L.defaultRanks, function()
                    return core.policy:defaultRanks()
                end)
            end,
        }
    end
end

local function summaryOf(self)
    local core, parts = self.core, {}
    local release, awards, reports = core.release, {}, {}
    for index, award in ipairs(self.mouse:latestAwards()) do
        local member = core.roster and core.roster.members[award.guid]
        awards[index] = {
            "competitions",
            Widgets.memberName(member),
            (award.amount > 0 and "+" or "") .. addon.ScaglieUI.signed(award.amount) .. " · " .. display(
                award.title or ""
            ),
        }
    end
    for index, row in ipairs(release:canInspect() and release:debugReports() or {}) do
        reports[index] = { "members", display(row.name), row.version }
    end
    parts[1] = awards[1] and { L.adminScaglieRecent, awards } or nil
    parts[#parts + 1] = reports[1] and { words.tests, reports } or nil
    return {
        title = L.adminVersions,
        facts = {
            { words.least, release.required and release.required.text or L.none },
            { L.adminInstalled, release.current.text },
            { L.adminScaglieShop, L.adminScaglieShopValue },
        },
        parts = parts,
    }
end

function View:refresh()
    local mouse, policy = self.mouse, self.core.policy
    mouse.covered = true
    mouse:refresh()
    self.off = not mouse.authority and L.adminCheckingRoster or nil
    local rows = {}
    rankRows(self, rows)
    permissionRows(self, rows)
    guildRows(self, rows)
    self.pad:draw({
        title = L.adminRole,
        text = policy:source() == "administrator" and L.rankMappingSaved
            or self.core.roster and Permissions.rankMapping(self.core.roster, policy.record) and L.rankMappingAutomatic
            or L.rankMappingUnavailable,
        subject = self.subject,
        rows = rows,
        summary = summaryOf(self),
    })
end

function View.new(core, frame, heading, mouse)
    local pane = Parts.pane(frame, heading)
    local self = setmetatable({ core = core, pane = pane, mouse = mouse, signed = true }, View)
    mouse.pane:Hide()
    self.subject = { file = addon.Art.picture("GuildFire") }
    self.pad = Pad.new(core, pane, frame, heading)
    self.confirm = addon.PageParts.confirm(pane)
    Pad.over(pane, self.confirm)
    pane:SetScript("OnHide", function()
        mouse.covered = nil
        self.confirm:Hide()
    end)
    return self
end
