local _, addon = ...
local L = addon.L
local display = addon.Widgets.display
local AdminView = {}
AdminView.__index = AdminView
addon.AdminView = AdminView

function AdminView.new(core)
    return setmetatable({ core = core }, AdminView)
end

local function mappingLines(core, lines)
    local mapping = addon.Permissions.rankMapping(core.roster, core.policy.record)
    local byKey = {}
    for order = 2, 32 do
        local rank = core.roster.ranks[order]
        if rank then
            byKey[rank.key] = display(rank.label)
        end
    end
    for role = 2, 6 do
        local key = mapping and mapping[role - 1]
        lines[#lines + 1] = L.mapLine:format(role, L.rankNames[role], key and byKey[key] or L.none)
    end
    return mapping
end

local function capabilityLines(core, lines)
    local caps = core.policy:caps()
    for i, definition in ipairs(addon.Permissions.capabilities) do
        if definition.administrator then
            lines[#lines + 1] = L.capAdministratorLine:format(L[definition.label])
        else
            local level = tonumber(caps:sub(i, i))
            lines[#lines + 1] = L.capLine:format(
                L[definition.label],
                L.capabilityCodes[definition.key],
                L.rankNames[level] or L.off
            )
        end
    end
end

-- The page exists only for the administrator's own character.
local function adminLines(core)
    local policy = core.policy
    local lines = { L.adminAuthority }
    local mapping = addon.Permissions.rankMapping(core.roster, policy.record)
    lines[#lines + 1] = policy:source() == "administrator" and L.rankMappingSaved
        or mapping and L.rankMappingAutomatic
        or L.rankMappingUnavailable
    lines[#lines + 1] = L.mapCommand
    local native = {}
    for order = 2, 32 do
        local rank = core.roster.ranks[order]
        if rank then
            native[#native + 1] = ("%d %s"):format(order, display(rank.label))
        end
    end
    lines[#lines + 1] = L.nativeRanks:format(#native > 0 and table.concat(native, ", ") or L.none)
    mappingLines(core, lines)
    lines[#lines + 1] = L.capCommand
    capabilityLines(core, lines)
    local release = core.release
    local record = release.record
    lines[#lines + 1] = L.releaseFloorStatus:format(
        release.required and release.required.text or L.none,
        record and record.revision or 0
    )
    lines[#lines + 1] = L.releaseFloorCommand
    return lines
end

function AdminView:refreshAccess()
    local core = self.core
    local authority = core.policy:manage()
    -- A role preview shows the window as an ordinary member sees it, without this page.
    if addon.DebugRole and addon.DebugRole.get(core) then
        self.identity, self.details = nil, nil
        return false, nil
    end
    local identity, previous = core.identity, self.identity
    local sameIdentity = identity
        and previous
        and identity.key == previous.key
        and identity.guid == previous.guid
    if not sameIdentity then
        self.details = nil
    end
    -- Retain the last verified display during refreshes. The core still
    -- requires fresh authority for edits.
    local awaitingRoster = not authority
        and core.state == "authorized"
        and (not core.roster or core.rosterStaleAt)
        and sameIdentity
        and core.platform:matches(identity)
    if authority then
        self.identity = identity
    elseif not awaitingRoster then
        self.identity, self.details = nil, nil
    end
    return self.identity ~= nil, authority
end

function AdminView:content(authority)
    local core = self.core
    if authority then
        local lines, label = adminLines(core)
        local automatic = core.roster.automaticRanks
        local effective = core.policy.record
        if automatic and effective and table.concat(effective.ranks, ",") ~= table.concat(automatic, ",") then
            label = L.defaultRanks
        end
        self.details = { lines = lines, label = label }
        return lines, label
    elseif self.details then
        return self.details.lines, self.details.label
    else
        return {}
    end
end

-- The page: permissions by role with each role's native rank, and the
-- release floor. Edits go through the same policy calls as the commands.
local Theme = addon.Theme
local colors = Theme.colors
local roleColumn, rankColumn, capColumn = 96, 150, 64

local function editable()
    local list = {}
    for i, definition in ipairs(addon.Permissions.capabilities) do
        if not definition.administrator then
            list[#list + 1] = { index = i, definition = definition }
        end
    end
    return list
end

function AdminView:attach(frame, heading, redraw)
    if self.pane then
        return self
    end
    local sizes = Theme.sizes
    local core = self.core
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -sizes.padX, 64)
    self.pane, self.redraw = pane, redraw
    local function report(status)
        if status then
            addon.Widgets.printLine(L[status])
        end
        redraw()
    end

    local banner = CreateFrame("Frame", nil, pane)
    banner:SetPoint("TOPLEFT")
    banner:SetPoint("TOPRIGHT")
    banner:SetHeight(44)
    Theme.rectangle(banner, { 0.11, 0.18, 0.22, 0.6 }):SetAllPoints()
    Theme.outline(banner, colors.info)
    local chip = Theme.chip(banner, "sky", L.adminRole)
    chip:SetPoint("LEFT", 12, 0)
    self.bannerText = Theme.text(banner, "body", colors.text)
    self.bannerText:SetPoint("LEFT", chip, "RIGHT", 12, 0)
    self.bannerText:SetPoint("RIGHT", -12, 0)
    self.bannerText:SetWordWrap(false)

    local permissions = Theme.panel(pane, L.adminPermissions)
    permissions:SetPoint("TOPLEFT", banner, "BOTTOMLEFT", 0, -sizes.gap)
    permissions:SetPoint("BOTTOMLEFT")
    self.permissions = permissions
    local header = Theme.tableHeader(permissions)
    header:SetPoint("TOPLEFT", permissions.header, "BOTTOMLEFT")
    header:SetPoint("TOPRIGHT", permissions.header, "BOTTOMRIGHT")
    local function headerText(text, x, width)
        local region = Theme.text(header, "label", colors.muted)
        region:SetPoint("LEFT", x, 0)
        region:SetWidth(width)
        region:SetText(text:upper())
        region:SetWordWrap(false)
        return region
    end
    headerText(L.adminRoleColumn, sizes.panelPadding, roleColumn)
    headerText(L.adminRankColumn, sizes.panelPadding + roleColumn, rankColumn)
    self.columns = editable()
    local x = sizes.panelPadding + roleColumn + rankColumn
    for _, column in ipairs(self.columns) do
        local text = headerText(L.adminCapShort[column.definition.key], x, capColumn)
        text:SetJustifyH("CENTER")
        x = x + capColumn
    end
    permissions:SetWidth(x + sizes.panelPadding)
    self.roleRows = {}
    for role = 1, 6 do
        local row = Theme.tableRow(permissions)
        row:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -(role - 1) * sizes.row)
        row:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -(role - 1) * sizes.row)
        row:EnableMouse(false)
        Theme.stripeRow(row, role)
        row.name = Theme.text(row, "body", colors.text)
        row.name:SetPoint("LEFT", sizes.panelPadding, 0)
        row.name:SetText(L.rankNames[role])
        if role == 1 then
            row.rank = Theme.text(row, "meta", colors.muted)
            row.rank:SetPoint("LEFT", sizes.panelPadding + roleColumn, 0)
            row.rank:SetText(L.adminLeaderRank)
        else
            local menu = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
            menu:SetSize(rankColumn - 10, 24)
            menu:SetPoint("LEFT", sizes.panelPadding + roleColumn - 4, 0)
            menu:SetDefaultText(L.none)
            menu:SetSelectionText(function()
                return row.rankLabel or L.none
            end)
            menu:SetupMenu(function(_, root)
                local roster = core.roster
                if not roster or not self.authority then
                    return
                end
                root:CreateRadio(L.none, function()
                    return row.rankOrder == nil
                end, function()
                    report(core.policy:mapRank(role, 0))
                end, 0)
                for order = 2, 32 do
                    local rank = roster.ranks[order]
                    if rank then
                        root:CreateRadio(addon.Widgets.display(rank.label), function(value)
                            return row.rankOrder == value
                        end, function()
                            report(core.policy:mapRank(role, order))
                        end, order)
                    end
                end
            end)
            row.rankMenu = menu
        end
        row.cells = {}
        x = sizes.panelPadding + roleColumn + rankColumn
        for index, column in ipairs(self.columns) do
            local cell = Theme.button(row, "", capColumn - 8, 26, function()
                local level = tonumber(core.policy:caps():sub(column.index, column.index)) or 0
                local nextLevel = level == role and role - 1 or role
                report(core.policy:changeCapability(column.definition.key, nextLevel))
            end, true)
            cell:SetPoint("LEFT", x + 4, 0)
            cell.fill:SetColorTexture(0, 0, 0, 0)
            cell.edge:Hide()
            cell.lip:Hide()
            row.cells[index] = cell
            x = x + capColumn
        end
        self.roleRows[role] = row
    end

    local versions = Theme.panel(pane, L.adminVersions)
    self.versions = versions
    local function field(caption, anchor)
        local line = CreateFrame("Frame", nil, versions.body)
        line:SetHeight(24)
        if anchor then
            line:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -6)
            line:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -6)
        else
            line:SetPoint("TOPLEFT")
            line:SetPoint("TOPRIGHT")
        end
        line.caption = Theme.text(line, "body", colors.muted)
        line.caption:SetPoint("LEFT")
        line.caption:SetText(caption)
        line.value = Theme.text(line, "body", colors.text)
        line.value:SetPoint("RIGHT")
        line.value:SetJustifyH("RIGHT")
        return line
    end
    self.floorField = field(L.adminFloor)
    self.installedField = field(L.adminInstalled, self.floorField)
    self.raise = Theme.actionButton(versions.body, "secondary", L.adminRaiseFloor, 150, function()
        report(core.release:setFloor(core.release.current.text))
    end, 30)
    self.raise:SetPoint("TOPLEFT", self.installedField, "BOTTOMLEFT", 0, -10)
    self.debugTitle = Theme.text(versions.body, "label", colors.muted)
    self.debugTitle:SetPoint("TOPLEFT", self.raise, "BOTTOMLEFT", 0, -16)
    self.debugTitle:SetText(L.releaseDebugReports:upper())
    self.debugList = Theme.text(versions.body, "body", colors.text)
    self.debugList:SetPoint("TOPLEFT", self.debugTitle, "BOTTOMLEFT", 0, -6)
    self.debugList:SetPoint("RIGHT")
    self.debugList:SetJustifyV("TOP")
    self.debugList:SetWordWrap(true)
    return self
end

function AdminView:refresh()
    if not self.pane then
        return
    end
    local core = self.core
    local roster = core.roster
    local authority = core.policy:manage()
    self.authority = authority
    local width = self.pane:GetWidth() or 0
    local wide = width == 0 or width >= self.permissions:GetWidth() + 240 + Theme.sizes.gap
    if self.wide ~= wide then
        self.wide = wide
        self.versions:ClearAllPoints()
        if wide then
            self.versions:SetPoint("TOPLEFT", self.permissions, "TOPRIGHT", Theme.sizes.gap, 0)
            self.versions:SetPoint("BOTTOMRIGHT")
            self.permissions:SetPoint("BOTTOMLEFT")
        else
            self.versions:SetPoint("BOTTOMLEFT")
            self.versions:SetPoint("BOTTOMRIGHT")
            self.versions:SetHeight(150)
            self.permissions:SetPoint("BOTTOMLEFT", self.versions, "TOPLEFT", 0, Theme.sizes.gap)
        end
    end
    local policy = core.policy
    Theme.setText(
        self.bannerText,
        policy:source() == "administrator" and L.rankMappingSaved
            or roster and addon.Permissions.rankMapping(roster, policy.record) and L.rankMappingAutomatic
            or L.rankMappingUnavailable
    )
    local mapping = roster and addon.Permissions.rankMapping(roster, policy.record)
    local caps = policy:caps()
    for role, row in ipairs(self.roleRows) do
        if row.rankMenu then
            local key = mapping and mapping[role - 1]
            row.rankOrder, row.rankLabel = nil, nil
            for order = 2, 32 do
                local rank = roster and roster.ranks[order]
                if rank and key and rank.key == key then
                    row.rankOrder, row.rankLabel = order, addon.Widgets.display(rank.label)
                end
            end
            addon.NamePicker.caption(row.rankMenu, row.rankLabel or L.none)
            row.rankMenu:SetEnabled(authority ~= nil and roster ~= nil)
        end
        for index, column in ipairs(self.columns) do
            local level = tonumber(caps:sub(column.index, column.index)) or 0
            local cell = row.cells[index]
            local allowed = role <= level
            Theme.setText(cell, allowed and "✓" or "—")
            cell.label:SetTextColor(unpack(allowed and colors.successText or Theme.chipStyles.grey[2]))
            cell:SetEnabled(authority ~= nil)
        end
    end
    local release = core.release
    local required = release.required
    Theme.setText(self.floorField.value, required and required.text or L.none)
    Theme.setText(
        self.installedField.value,
        L.releaseInstalled:format(
            release.current.text,
            release.mode == "D" and L.releaseDebug or L.releaseOperational
        )
    )
    self.raise:SetShown(authority ~= nil and (not required or required.code < release.current.code))
    local reports = release:canInspect() and release:debugReports()
    self.debugTitle:SetShown(reports ~= nil and reports ~= false)
    self.debugList:SetShown(reports ~= nil and reports ~= false)
    if reports then
        local lines = {}
        for _, row in ipairs(reports) do
            lines[#lines + 1] = L.releaseDebugPlayer:format(addon.Widgets.display(row.name), row.version)
        end
        Theme.setText(self.debugList, #lines > 0 and table.concat(lines, "\n") or L.releaseDebugNone)
    end
end
