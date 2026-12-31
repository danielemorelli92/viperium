local _, addon = ...
-- The page (mockup board Amministrazione): the administrator banner, then
-- Permessi per grado, Versioni, Raid and Scaglie. Edits go through the same
-- policy calls as the commands. The panels sit side by side when there is
-- room and stack in a scrolling column otherwise.
local L, Theme = addon.L, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes
local display = addon.Widgets.display
-- What a panel takes around its content.
local panelFrame = sizes.panelHeader + 2 * sizes.panelPadding
local AdminView = {}
AdminView.__index = AdminView
addon.AdminView = AdminView

function AdminView.new(core)
    return setmetatable({ core = core }, AdminView)
end

-- Whether the page can be opened, and the authority to change something. It
-- exists only for the administrator's own character.
function AdminView:refreshAccess()
    local core = self.core
    local authority = core.policy:manage()
    -- A role preview shows the window as an ordinary member sees it, without this page.
    if addon.DebugRole and addon.DebugRole.get(core) then
        self.identity, self.label = nil, nil
        return false, nil
    end
    local identity, previous = core.identity, self.identity
    local sameIdentity = identity
        and previous
        and identity.key == previous.key
        and identity.guid == previous.guid
    if not sameIdentity then
        self.label = nil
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
        self.identity, self.label = nil, nil
    end
    return self.identity ~= nil, authority
end

--- The lines and the button of the page, as UI:pageText asks for them. The page
--- draws its own lines; the button gives the ranks back to the addon.
function AdminView:content(authority)
    if authority then
        local automatic, effective = self.core.roster.automaticRanks, self.core.policy.record
        local changed = automatic
            and effective
            and table.concat(effective.ranks, ",") ~= table.concat(automatic, ",")
        self.label = changed and L.defaultRanks or nil
    end
    return {}, self.label
end

local function editable()
    local list = {}
    for i, definition in ipairs(addon.Permissions.capabilities) do
        if not definition.administrator then
            list[#list + 1] = { index = i, definition = definition }
        end
    end
    return list
end

local function field(parent, caption, anchor)
    local line = CreateFrame("Frame", nil, parent)
    line:SetHeight(22)
    if anchor then
        line:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
        line:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
    else
        line:SetPoint("TOPLEFT")
        line:SetPoint("TOPRIGHT")
    end
    line.caption = Theme.text(line, "meta", colors.secondary)
    line.caption:SetPoint("LEFT")
    line.caption:SetText(caption)
    line.caption:SetWordWrap(false)
    line.value = Theme.text(line, "meta", colors.text)
    line.value:SetPoint("RIGHT")
    line.value:SetJustifyH("RIGHT")
    line.value:SetWordWrap(false)
    -- The caption stays whole; a long value is cut instead.
    line.value:SetPoint("LEFT", line.caption, "RIGHT", 8, 0)
    return line
end

-- Says in the chat how an edit went and draws the window again.
function AdminView:report(status)
    if status then
        addon.Widgets.printLine(L[status])
    end
    self.redraw()
end

function AdminView:buildBanner(pane)
    local banner = CreateFrame("Frame", nil, pane)
    banner:SetPoint("TOPLEFT")
    banner:SetPoint("TOPRIGHT")
    banner:SetHeight(48)
    Theme.rectangle(banner, Theme.hex("#1C2E38", 0.6)):SetAllPoints()
    Theme.outline(banner, colors.info)
    local chip = Theme.chip(banner, "sky", L.adminRole)
    chip:SetPoint("LEFT", 14, 0)
    self.bannerText = Theme.text(banner, "body", colors.text)
    self.bannerText:SetPoint("LEFT", chip, "RIGHT", 12, 0)
    self.bannerText:SetPoint("RIGHT", -200, 0)
    self.bannerText:SetWordWrap(false)
    self.banner = banner
end

-- The menu with the guild ranks that `role` can have.
function AdminView:buildRankMenu(row, role)
    local core = self.core
    local menu = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
    menu:SetSize(140, 26)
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
            self:report(core.policy:mapRank(role, 0))
        end, 0)
        for order = 2, 32 do
            local rank = roster.ranks[order]
            if rank then
                root:CreateRadio(display(rank.label), function(value)
                    return row.rankOrder == value
                end, function()
                    self:report(core.policy:mapRank(role, order))
                end, order)
            end
        end
    end)
    Theme.styleDropdown(menu)
    row.rankMenu = menu
end

-- The mark of a permission: a click gives it to `role`, or takes it from there.
function AdminView:buildCell(row, role, column)
    local core = self.core
    local cell = Theme.button(row, "", 36, 26, function()
        local level = tonumber(core.policy:caps():sub(column.index, column.index)) or 0
        local nextLevel = level == role and role - 1 or role
        self:report(core.policy:changeCapability(column.definition.key, nextLevel))
    end, true)
    cell.fill:SetColorTexture(0, 0, 0, 0)
    cell.edge:Hide()
    cell.lip:Hide()
    cell.mark = Theme.icon(cell, "check", 16, colors.successText)
    cell.mark:SetPoint("CENTER")
    return cell
end

function AdminView:buildRole(role)
    local header = self.tableHeader
    local row = Theme.tableRow(self.permissions)
    row:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -(role - 1) * sizes.row)
    row:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -(role - 1) * sizes.row)
    row:EnableMouse(false)
    Theme.stripeRow(row, role)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("LEFT", sizes.panelPadding, 0)
    row.name:SetText(L.rankNames[role])
    row.name:SetWordWrap(false)
    if role == 1 then
        row.rank = Theme.text(row, "meta", colors.muted)
        row.rank:SetText(L.adminLeaderRank)
        row.rank:SetWordWrap(false)
    else
        self:buildRankMenu(row, role)
    end
    row.cells = {}
    for index, column in ipairs(self.columns) do
        row.cells[index] = self:buildCell(row, role, column)
    end
    return row
end

-- Permessi per grado: a row for each role with its rank and permissions.
function AdminView:buildPermissions(content)
    local permissions = Theme.panel(content, L.adminPermissions)
    self.permissions = permissions
    local header = Theme.tableHeader(permissions)
    header:SetPoint("TOPLEFT", permissions.header, "BOTTOMLEFT")
    header:SetPoint("TOPRIGHT", permissions.header, "BOTTOMRIGHT")
    self.tableHeader = header
    local function headerText(text)
        local region = Theme.text(header, "label", colors.muted)
        region:SetText(text)
        region:SetWordWrap(false)
        return region
    end
    self.roleCaption = headerText(L.adminRoleColumn)
    self.rankCaption = headerText(L.adminRankColumn)
    self.columns = editable()
    for _, column in ipairs(self.columns) do
        column.caption = headerText("")
        column.caption:SetText(L.adminCapShort[column.definition.key])
        column.caption:SetJustifyH("CENTER")
    end
    self.roleRows = {}
    for role = 1, 6 do
        self.roleRows[role] = self:buildRole(role)
    end
end

-- Versioni: the version asked to everybody, this one and who has the test one.
function AdminView:buildVersions(content)
    local core = self.core
    local versions = Theme.panel(content, L.adminVersions)
    self.versions = versions
    self.floorField = field(versions.body, L.adminFloor)
    self.installedField = field(versions.body, L.adminInstalled, self.floorField)
    self.raise = Theme.actionButton(versions.body, "secondary", L.adminRaiseFloor, 150, function()
        self:report(core.release:setFloor(core.release.current.text))
    end, 30)
    self.raise:SetPoint("TOPLEFT", self.installedField, "BOTTOMLEFT", 0, -10)
    self.raise:SetWidth(math.max(150, math.ceil(Theme.textWidth(self.raise.label, 7)) + 28))
    self.debugRule = Theme.rectangle(versions.body, colors.divider, "BORDER")
    self.debugRule:SetHeight(1)
    self.debugTitle = Theme.text(versions.body, "label", colors.muted)
    self.debugTitle:SetText(L.releaseDebugReports)
    self.debugTitle:SetWordWrap(true)
    self.debugTitle:SetPoint("RIGHT")
    self.debugList = Theme.text(versions.body, "meta", colors.text)
    self.debugList:SetPoint("TOPLEFT", self.debugTitle, "BOTTOMLEFT", 0, -6)
    self.debugList:SetPoint("RIGHT")
    self.debugList:SetJustifyV("TOP")
    self.debugList:SetWordWrap(true)
    self.debugList:SetSpacing(4)
end

-- Raid: what the members can reserve.
function AdminView:buildRaids(content)
    local raids = Theme.panel(content, L.adminRaid)
    self.raids = raids
    local line = field(raids.body, L.adminAllLoot)
    line.value:Hide()
    self.allLoot = Theme.toggle(line, function(on)
        self:report(self.core.discord:setAllLoot(on))
    end)
    self.allLoot:SetPoint("RIGHT")
    self.raidHelp = Theme.text(raids.body, "meta", colors.muted)
    self.raidHelp:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -6)
    self.raidHelp:SetPoint("RIGHT")
    self.raidHelp:SetWordWrap(true)
    self.raidHelp:SetSpacing(3)
end

-- Scaglie: how they are won and the latest prizes.
function AdminView:buildScaglie(content)
    local scaglie = Theme.panel(content, L.adminScaglie)
    self.scaglie = scaglie
    local earned = field(scaglie.body, L.adminScaglieEarned)
    earned.value:SetText(L.adminScaglieEarnedValue)
    local prizes = field(scaglie.body, L.adminScagliePrizes, earned)
    prizes.value:SetText(L.adminScagliePrizesValue)
    local shop = field(scaglie.body, L.adminScaglieShop, prizes)
    shop.value:Hide()
    shop.chip = Theme.chip(shop, "grey", L.adminScaglieShopValue)
    shop.chip:SetPoint("RIGHT")
    local rule = Theme.rectangle(scaglie.body, colors.divider, "BORDER")
    rule:SetPoint("TOPLEFT", shop, "BOTTOMLEFT", 0, -10)
    rule:SetPoint("TOPRIGHT", shop, "BOTTOMRIGHT", 0, -10)
    rule:SetHeight(1)
    local recent = Theme.text(scaglie.body, "label", colors.muted)
    recent:SetPoint("TOPLEFT", rule, "BOTTOMLEFT", 0, -10)
    recent:SetText(L.adminScaglieRecent)
    self.awards = Theme.text(scaglie.body, "meta", colors.text)
    self.awards:SetPoint("TOPLEFT", recent, "BOTTOMLEFT", 0, -8)
    self.awards:SetPoint("RIGHT")
    self.awards:SetJustifyV("TOP")
    self.awards:SetWordWrap(true)
    self.awards:SetSpacing(6)
end

function AdminView:attach(frame, heading, redraw)
    if self.pane then
        return self
    end
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -sizes.padX, sizes.padBottom + 4)
    self.pane, self.redraw = pane, redraw
    self:buildBanner(pane)
    -- The panels scroll under the banner when the window is short.
    local scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", self.banner, "BOTTOMLEFT", 0, -sizes.gap)
    scroll:SetPoint("BOTTOMRIGHT")
    Theme.styleScrollBar(scroll)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    self.scroll, self.canvas = scroll, content
    self:buildPermissions(content)
    self:buildVersions(content)
    self:buildRaids(content)
    self:buildScaglie(content)
    return self
end

-- Column widths of the permission table for a panel width.
function AdminView:layoutTable(width)
    local count = #self.columns
    local inner = width - 2 * sizes.panelPadding
    local role = math.max(72, math.min(96, math.floor(inner * 0.16)))
    -- A caption never runs into the next one.
    local need = 40
    for _, column in ipairs(self.columns) do
        need = math.max(need, math.ceil(Theme.textWidth(column.caption, 6)) + 3)
    end
    local cap = math.max(need, math.min(64, math.floor((inner - role - 150) / count)))
    local rank = math.max(90, math.min(190, inner - role - cap * count))
    local x = sizes.panelPadding
    self.roleCaption:ClearAllPoints()
    self.roleCaption:SetPoint("LEFT", x, 0)
    self.roleCaption:SetWidth(role - 6)
    self.rankCaption:ClearAllPoints()
    self.rankCaption:SetPoint("LEFT", x + role, 0)
    self.rankCaption:SetWidth(rank - 6)
    local capLeft = x + role + rank
    for index, column in ipairs(self.columns) do
        column.caption:ClearAllPoints()
        column.caption:SetPoint("LEFT", capLeft + (index - 1) * cap, 0)
        column.caption:SetWidth(cap)
    end
    for _, row in ipairs(self.roleRows) do
        row.name:SetWidth(role - 6)
        if row.rank then
            row.rank:ClearAllPoints()
            row.rank:SetPoint("LEFT", x + role, 0)
            row.rank:SetWidth(rank - 8)
        else
            row.rankMenu:ClearAllPoints()
            row.rankMenu:SetPoint("LEFT", x + role - 2, 0)
            row.rankMenu:SetWidth(rank - 10)
        end
        for index, cell in ipairs(row.cells) do
            cell:ClearAllPoints()
            cell:SetPoint("LEFT", capLeft + (index - 1) * cap + (cap - 36) / 2, 0)
        end
    end
    return 2 * sizes.panelPadding + role + rank + cap * count
end

function AdminView:layout(width, visible)
    local gap = sizes.gap
    local raids = self.raidsHeight or 120
    local tableHeight = sizes.panelHeader + sizes.tableHeader + 6 * sizes.row + 6
    local sideHeight = math.max((self.versionsHeight or 200) + gap + raids, self.scaglieHeight or 200)
    local wide = width >= 820
    local medium = not wide and width >= 520
    local height
    self.permissions:ClearAllPoints()
    self.versions:ClearAllPoints()
    self.raids:ClearAllPoints()
    self.scaglie:ClearAllPoints()
    if wide then
        -- The table, and the short panels one above the other.
        local side = math.floor((width - gap) * 0.36)
        local main = width - side - gap
        local versions = self.versionsHeight or 200
        local above = versions + raids + 2 * gap
        height = math.max(tableHeight, above + (self.scaglieHeight or 200), visible)
        self.permissions:SetPoint("TOPLEFT")
        self.permissions:SetSize(main, height)
        self.versions:SetPoint("TOPLEFT", main + gap, 0)
        self.versions:SetSize(side, versions)
        self.raids:SetPoint("TOPLEFT", main + gap, -versions - gap)
        self.raids:SetSize(side, raids)
        self.scaglie:SetPoint("TOPLEFT", main + gap, -above)
        self.scaglie:SetSize(side, height - above)
        self:layoutTable(main)
    else
        self.permissions:SetPoint("TOPLEFT")
        self.permissions:SetSize(width, tableHeight)
        self:layoutTable(width)
        local top = tableHeight + gap
        if medium then
            local side = math.floor((width - gap) / 2)
            local below = math.max(sideHeight, visible - top)
            self.versions:SetPoint("TOPLEFT", 0, -top)
            self.versions:SetSize(side, below - raids - gap)
            self.raids:SetPoint("TOPLEFT", 0, -top - below + raids)
            self.raids:SetSize(side, raids)
            self.scaglie:SetPoint("TOPLEFT", side + gap, -top)
            self.scaglie:SetSize(width - side - gap, below)
            height = top + below
        else
            self.versions:SetPoint("TOPLEFT", 0, -top)
            self.versions:SetSize(width, self.versionsHeight or 200)
            top = top + (self.versionsHeight or 200) + gap
            self.raids:SetPoint("TOPLEFT", 0, -top)
            self.raids:SetSize(width, raids)
            top = top + raids + gap
            self.scaglie:SetPoint("TOPLEFT", 0, -top)
            self.scaglie:SetSize(width, self.scaglieHeight or 200)
            height = top + (self.scaglieHeight or 200)
        end
    end
    return height
end

-- The latest Scaglie given or taken: the newest race first, its places in
-- order. The ledger goes through every race, so it is read every five seconds.
function AdminView:latestAwards()
    local guild, at = self.core.guild, self.core.platform:serverTime() or 0
    local kept = self.awardsKept
    if kept and kept.guild == guild and at < kept.expires then
        return kept.rows
    end
    local latest, list = {}, guild and addon.Scaglie.ledger(guild) or {}
    for index = #list, 1, -1 do
        local race, rows = list[index], {}
        for guid, award in pairs(race.awards) do
            local place = award.place or 0
            rows[#rows + 1] = { guid = guid, title = race.title, amount = award.amount, place = place }
        end
        table.sort(rows, function(left, right)
            return left.place < right.place or left.place == right.place and left.guid < right.guid
        end)
        for position = 1, math.min(#rows, 4 - #latest) do
            latest[#latest + 1] = rows[position]
        end
        if #latest == 4 then
            break
        end
    end
    self.awardsKept = { guild = guild, expires = at + 5, rows = latest }
    return latest
end

function AdminView:refreshPermissions()
    local policy, roster, authority = self.core.policy, self.core.roster, self.authority
    local mapping = roster and addon.Permissions.rankMapping(roster, policy.record)
    Theme.setText(
        self.bannerText,
        policy:source() == "administrator" and L.rankMappingSaved
            or mapping and L.rankMappingAutomatic
            or L.rankMappingUnavailable
    )
    local caps = policy:caps()
    for role, row in ipairs(self.roleRows) do
        if row.rankMenu then
            local key = mapping and mapping[role - 1]
            row.rankOrder, row.rankLabel = nil, nil
            for order = 2, 32 do
                local rank = roster and roster.ranks[order]
                if rank and key and rank.key == key then
                    row.rankOrder, row.rankLabel = order, display(rank.label)
                end
            end
            addon.NamePicker.caption(row.rankMenu, row.rankLabel or L.none)
            row.rankMenu:SetEnabled(authority ~= nil and roster ~= nil)
        end
        for index, column in ipairs(self.columns) do
            local level = tonumber(caps:sub(column.index, column.index)) or 0
            local cell = row.cells[index]
            local allowed = role <= level
            Theme.setText(cell, allowed and "" or "—")
            cell.mark:SetShown(allowed)
            cell.label:SetTextColor(unpack(Theme.chipStyles.grey[2]))
            -- Races and tournaments stop at their ceiling: no lower rank to choose.
            cell:SetEnabled(authority ~= nil and role <= (column.definition.ceiling or 6))
        end
    end
end

function AdminView:refreshVersions()
    local release = self.core.release
    local required = release.required
    Theme.setText(self.floorField.value, required and required.text or L.none)
    Theme.setText(
        self.installedField.value,
        L.releaseInstalled:format(
            release.current.text,
            release.mode == "D" and L.releaseDebug or L.releaseOperational
        )
    )
    local raise = self.authority ~= nil and (not required or required.code < release.current.code)
    self.raise:SetShown(raise)
    local reports = release:canInspect() and release:debugReports()
    local hasReports = reports ~= nil and reports ~= false
    self.debugRule:SetShown(hasReports)
    self.debugTitle:SetShown(hasReports)
    self.debugList:SetShown(hasReports)
    local below = raise and self.raise or self.installedField
    self.debugRule:ClearAllPoints()
    self.debugRule:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -12)
    self.debugRule:SetPoint("RIGHT", self.versions.body, "RIGHT")
    self.debugTitle:ClearAllPoints()
    self.debugTitle:SetPoint("TOPLEFT", self.debugRule, "BOTTOMLEFT", 0, -10)
    self.debugTitle:SetPoint("RIGHT", self.versions.body, "RIGHT")
    local height = 2 * 26 + (raise and 40 or 0)
    if hasReports then
        local lines = {}
        for _, row in ipairs(reports) do
            lines[#lines + 1] = L.releaseDebugPlayer:format(display(row.name), row.version)
        end
        Theme.setText(self.debugList, #lines > 0 and table.concat(lines, "\n") or L.releaseDebugNone)
        height = height
            + 24
            + (self.debugTitle:GetStringHeight() or 12)
            + (self.debugList:GetStringHeight() or 14)
    end
    self.versionsHeight = panelFrame + height + 8
end

function AdminView:refreshRaids()
    local all = self.core.discord:allLoot()
    self.allLoot:SetChecked(all)
    self.allLoot:SetEnabled(self.authority ~= nil)
    Theme.setText(self.raidHelp, L.adminAllLootHelp[all])
    self.raidsHeight = panelFrame + 22 + 6 + (self.raidHelp:GetStringHeight() or 28) + 8
end

function AdminView:refreshScaglie()
    local roster, awards = self.core.roster, {}
    for index, award in ipairs(self:latestAwards()) do
        local member = roster and roster.members[award.guid]
        awards[index] = L.adminScaglieAward:format(
            display(member and (member.target or member.name) or L.none),
            display(award.title or ""),
            (award.amount > 0 and "+" or "") .. addon.ScaglieUI.signed(award.amount)
        )
    end
    Theme.setText(self.awards, #awards > 0 and table.concat(awards, "\n") or L.adminScaglieNone)
    self.scaglieHeight = panelFrame + 3 * 26 + 30 + (self.awards:GetStringHeight() or 14) + 12
end

function AdminView:refresh()
    if not self.pane then
        return
    end
    self.authority = self.core.policy:manage()
    self:refreshPermissions()
    self:refreshVersions()
    self:refreshRaids()
    self:refreshScaglie()
    local width = math.floor(self.scroll:GetWidth() or 0)
    local visible = math.floor(self.scroll:GetHeight() or 0)
    if width > 1 then
        local height = self:layout(width, visible)
        local overflow = height > visible + 1
        if overflow then
            width = width - 18
            height = self:layout(width, visible)
        end
        self.canvas:SetSize(width, math.max(1, height))
        if self.scroll.ScrollBar then
            self.scroll.ScrollBar:SetShown(overflow)
        end
    end
end
