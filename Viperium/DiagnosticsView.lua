local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local View = {}
View.__index = View
addon.DiagnosticsView = View

local stateChips = { ok = "green", warn = "gold", busy = "sky", error = "red" }
local logKinds = { "access", "chat", "send" }

-- A scrolling table: fixed columns, rows built on demand.
function View.scrollTable(parent, columns)
    local sizes = Theme.sizes
    local panel = Theme.area(parent)
    local header = Theme.tableHeader(panel)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    local x = sizes.panelPadding
    for _, column in ipairs(columns) do
        local caption = Theme.text(header, "label", colors.muted)
        if column.chip then
            caption:SetPoint("LEFT", header, "RIGHT", -(column.width + sizes.panelPadding + 24), 0)
        else
            caption:SetPoint("LEFT", x, 0)
        end
        caption:SetText(column.caption)
        x = x + (column.width or 0) + 10
    end
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", header, "BOTTOMLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -24, 1)
    local body = CreateFrame("Frame", nil, scroll)
    body:SetSize(1, 1)
    scroll:SetScrollChild(body)
    panel.scroll, panel.body, panel.rows, panel.columns = scroll, body, {}, columns
    scroll:HookScript("OnSizeChanged", function(_, width)
        body:SetWidth(math.max(1, width or 1))
    end)
    function panel.row(index)
        local row = panel.rows[index]
        if row then
            return row
        end
        row = Theme.tableRow(body)
        row:EnableMouse(false)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * sizes.row)
        row:SetPoint("TOPRIGHT", 0, -(index - 1) * sizes.row)
        Theme.stripeRow(row, index)
        row.cells = {}
        local left = sizes.panelPadding
        for column, spec in ipairs(columns) do
            if spec.chip then
                row.chip = Theme.chip(row, "grey", "")
                row.chip:SetPoint("LEFT", row, "RIGHT", -(spec.width + sizes.panelPadding), 0)
            else
                local cell = Theme.text(row, "body", spec.color)
                cell:SetPoint("LEFT", left, 0)
                if spec.width then
                    cell:SetWidth(spec.width)
                else
                    cell:SetPoint("RIGHT", row, "RIGHT", -(spec.reserve or 0), 0)
                end
                cell:SetWordWrap(false)
                row.cells[column] = cell
            end
            left = left + (spec.width or 0) + 10
        end
        panel.rows[index] = row
        return row
    end
    function panel.fill(rows)
        for index, data in ipairs(rows) do
            local row = panel.row(index)
            row:Show()
            for column, cell in pairs(row.cells) do
                Theme.fitText(cell, data[column] or "", "body")
            end
            if row.chip then
                Theme.setChip(row.chip, stateChips[data.state] or "grey", data.chip or "")
                row.chip:SetShown(data.chip ~= nil)
            end
        end
        for index = #rows + 1, #panel.rows do
            panel.rows[index]:Hide()
        end
        body:SetWidth(math.max(1, scroll:GetWidth() or 1))
        body:SetHeight(math.max(1, #rows * sizes.row))
    end
    return panel
end

function View.new(core, frame, heading, redraw)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -sizes.padX, 64)
    local self = setmetatable(
        { core = core, pane = pane, mode = "status", filter = "all", redraw = redraw or function() end },
        View
    )
    self.modes = Theme.segmented(pane, {
        { "status", L.diagnosticsStatus },
        { "log", L.diagnosticsLog },
        { "reports", L.reports },
        { "rehearsals", L.rehearsals },
        { "blocked", L.blockedTab },
    }, function(mode)
        self.mode = mode
        self:refresh()
    end)
    self.modes:SetPoint("TOPLEFT")
    self.owner = Theme.chip(pane, "sky", "")
    self.owner:SetPoint("LEFT", self.modes, "RIGHT", 12, 0)

    -- Status: four figures and the checks table.
    self.tiles = {}
    for index, key in ipairs({ "access", "sync", "versions", "queue" }) do
        local tile = Theme.stat(pane, L.diagnosticsTiles[key])
        self.tiles[index] = tile
        self.tiles[key] = tile
    end
    self.checks = View.scrollTable(pane, {
        { caption = L.diagnosticsCheck, width = 150, color = colors.text },
        { caption = L.diagnosticsDetail, color = colors.secondary, reserve = 120 },
        { caption = L.diagnosticsState, width = 100, chip = true },
    })
    self.checks:SetPoint("TOPLEFT", 0, -34 - sizes.gap - 76 - sizes.gap)
    self.checks:SetPoint("BOTTOMRIGHT")

    -- Technical log of one character.
    local character = addon.ChoiceList.dropdown(pane)
    character:SetSize(170, 30)
    character:SetPoint("TOPLEFT", 0, -34 - sizes.gap - 1)
    character:SetDefaultText(L.diagnosticsCharacter)
    character:SetSelectionText(function()
        return L.diagnosticsCharacterNamed:format(self:characterName(self.character))
    end)
    character:SetupMenu(function(_, root)
        for _, guid in ipairs(self:loggedCharacters()) do
            root:CreateRadio(self:characterName(guid), function(value)
                return self.character == value
            end, function()
                self.character = guid
                self:refresh()
            end, guid)
        end
    end)
    self.characterMenu = character
    local filters = { { "all", L.diagnosticsAll } }
    for _, kind in ipairs(logKinds) do
        filters[#filters + 1] = { kind, L.diagnosticsLogKinds[kind] }
    end
    self.filters = Theme.segmented(pane, filters, function(kind)
        self.filter = kind
        self:refresh()
    end, 32)
    self.filters:SetPoint("LEFT", character, "RIGHT", 10, 0)
    self.clear = Theme.actionButton(pane, "red", L.diagnosticsClear, 90, function()
        addon.TechnicalLog.clear(core.settings, self.character)
        self:refresh()
    end, 30)
    self.clear:SetPoint("TOPRIGHT", 0, -2)
    self.copy = Theme.actionButton(pane, "secondary", L.diagnosticsCopy, 110, function()
        if addon.DebugLog and type(addon.DebugLog.showReport) == "function" then
            addon.DebugLog.showReport(table.concat(self.logLines or {}, "\n"), L.liveChecksCopy)
        end
    end, 30)
    self.copy:SetPoint("RIGHT", self.clear, "LEFT", -8, 0)
    self.log = View.scrollTable(pane, {
        { caption = L.diagnosticsTime, width = 110, color = colors.muted },
        { caption = L.diagnosticsKind, width = 90, color = colors.text },
        { caption = L.diagnosticsDetail, color = colors.secondary, reserve = 100 },
        { caption = L.diagnosticsOutcome, width = 80, chip = true },
    })
    self.log:SetPoint("TOPLEFT", 0, -34 - sizes.gap - 34 - sizes.gap)
    self.log:SetPoint("BOTTOMRIGHT")
    self.logEmpty = Theme.text(self.log, "body", colors.muted)
    self.logEmpty:SetPoint("TOP", 0, -70)
    self.logEmpty:SetText(L.technicalLogEmpty)

    -- What the guild saw in the game against the published data.
    self.reports = addon.ReportListView.new(core, pane, frame)
    self.reports.frame:SetPoint("TOPLEFT", 0, -34 - sizes.gap)
    self.reports.frame:SetPoint("BOTTOMRIGHT")

    -- Notices and pages to try on an invented guild.
    self.rehearsals = addon.RehearsalView.new(core, pane, frame)
    self.rehearsals.frame:SetPoint("TOPLEFT", 0, -34 - sizes.gap)
    self.rehearsals.frame:SetPoint("BOTTOMRIGHT")

    -- What the client refused to the addon.
    self.blocked = addon.BlockedView.new(core, pane)
    self.blocked.frame:SetPoint("TOPLEFT", 0, -34 - sizes.gap)
    self.blocked.frame:SetPoint("BOTTOMRIGHT")
    return self
end

function View:characterName(guid)
    local roster = self.core.roster
    local member = roster and guid and roster.members[guid]
    if guid == self.core.character then
        local name = member and member.target
        return Widgets.display(name or L.diagnosticsThisCharacter)
    end
    return Widgets.display(member and member.target or L.diagnosticsOtherCharacter)
end

function View:loggedCharacters()
    local settings, at = self.core.settings, self.core.platform:serverTime()
    local list, seen = {}, {}
    if self.core.character then
        list[1], seen[self.core.character] = self.core.character, true
    end
    local stored = type(settings) == "table" and settings.technicalLog
    if type(stored) == "table" and at then
        for guid in pairs(stored) do
            if
                type(guid) == "string"
                and not seen[guid]
                and #addon.TechnicalLog.list(settings, guid, at) > 0
            then
                seen[guid] = true
                list[#list + 1] = guid
            end
        end
    end
    return list
end

local function placeTiles(view)
    local width = view.pane:GetWidth() or 0
    if width <= 0 or view.tileWidth == width then
        return
    end
    view.tileWidth = width
    local gap = 12
    local tile = (width - gap * 3) / 4
    -- Narrow tiles use a smaller figure so the value stays whole.
    local style = tile >= 190 and "page" or tile >= 140 and "panel" or "button"
    for index = 1, 4 do
        local region = view.tiles[index]
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", (index - 1) * (tile + gap), -34 - Theme.sizes.gap)
        region:SetWidth(tile)
        Theme.font(region.value, style)
    end
end

-- The roster, the chat and what the members exchange through it.
local function addTraffic(add, core)
    local names, roster = L.diagnosticsRows, core.roster
    local sync = core:ready() and core.sync
    if core.rosterStaleAt then
        add(names.roster, L.rosterRefreshing, "busy")
    elseif core:ready() and roster then
        add(names.roster, L.diagnosticsRosterDetail:format(roster.size or 0), "ok")
    else
        add(names.roster, L[core.reason], "warn")
    end
    add(
        names.chat,
        L.diagnosticsCodes:format(core.platform.registerCode or L.none, core.platform.lastSendCode or L.none),
        core:ready() and core.registered and "ok" or "error"
    )
    local failed = sync and sync.failed or 0
    add(
        names.sync,
        L.diagnosticsTraffic:format(sync and sync.heard or 0, sync and sync.sent or 0, failed),
        not sync and "warn" or failed > 0 and "warn" or "ok"
    )
    local rejected, incompatible = sync and sync.rejected or 0, sync and sync.incompatible or 0
    add(
        names.rejected,
        L.diagnosticsRejected:format(rejected, incompatible),
        (rejected + incompatible) > 0 and "warn" or "ok"
    )
    if sync then
        local traffic = core.featureTraffic
        local moduleFailed = traffic and traffic.failed or 0
        add(
            names.modules,
            L.diagnosticsModules:format(
                traffic and traffic.sent or 0,
                moduleFailed,
                traffic and traffic.throttled or 0
            ),
            moduleFailed > 0 and "warn" or "ok"
        )
    end
end

-- The client, the addon and the permissions in force.
local function addVersions(add, core)
    local names, build, policy = L.diagnosticsRows, core.build, core.policy
    add(
        names.client,
        L.diagnosticsClient:format(build.version or L.none, build.build or L.none, build.interface or L.none),
        "ok",
        ""
    )
    add(
        names.addon,
        L.diagnosticsAddon:format(addon.version, addon.Wire.protocol, addon.Store.schema),
        addon.DebugLog and "busy" or "ok",
        addon.DebugLog and L.debugMode or L.diagnosticsStates.ok
    )
    if policy:can("guildDiagnostics") and core.roster then
        add(
            names.policy,
            L.diagnosticsPolicy:format(
                policy.record and policy.record.revision or 0,
                L.policySources[policy:source()]
            ),
            "ok",
            ""
        )
    end
end

-- Equipaggiamento: what the build menu used to list besides the choices.
local function addEquipment(add, core)
    if not addon.UpgradeView or not core:verified() then
        return
    end
    local name = addon.UpgradeView.activeBuildLabel(core) or L.upgradeBuildUnknown
    local other = addon.UpgradeView.secondBuildLabel(core)
    add(
        L.diagnosticsUpgradeBuild,
        L.upgradeDetectedActive:format(name)
            .. " · "
            .. (other and L.upgradeSecondBuild:format(other) or L.upgradeSecondBuildUnknown),
        "ok",
        ""
    )
    add(L.diagnosticsUpgradeChecks, L.upgradePreviousBuildLiveChecks, "ok", "")
    add(
        L.diagnosticsUpgradeManual,
        L.upgradeManualCoverageSources .. " " .. L.upgradeManualEligibilityOwn,
        "ok",
        ""
    )
    -- The client's defense, parry and block conversions, shown so the
    -- owner can check them in game before they feed any score.
    local platform = core.platform
    if platform and type(platform.read) == "function" and addon.UpgradeReader.defenseRows then
        local lines = addon.guard(addon.UpgradeReader.defenseRows, platform, L)
        if lines then
            add(L.diagnosticsDefenseRatings, lines[1], "ok", "")
            add(L.diagnosticsDefenseNow, lines[2], "ok", "")
        end
    end
end

function View:statusRows()
    local core, rows = self.core, {}
    -- An empty `chip` leaves the row without one.
    local function add(name, detail, state, chip)
        chip = chip or L.diagnosticsStates[state]
        rows[#rows + 1] = { name, detail, state = state, chip = chip ~= "" and chip or nil }
    end
    addTraffic(add, core)
    addVersions(add, core)
    addEquipment(add, core)
    for _, line in ipairs(addon.BattlegroundHonor.report(core.competitions)) do
        add(L.diagnosticsRows.battlegrounds, line, "ok", "")
    end
    local report = addon.LiveChecks and _G.ViperiumTestReport
    if report then
        add(
            L.diagnosticsRows.liveChecks,
            addon.LiveChecks.status(report, core, core.platform:serverTime()),
            "busy",
            ""
        )
    end
    return rows
end

function View:refreshStatus()
    local core = self.core
    placeTiles(self)
    local sync = core:ready() and core.sync
    local role = core.policy:role()
    local access, sync_, versions, queue =
        self.tiles.access, self.tiles.sync, self.tiles.versions, self.tiles.queue
    Theme.setText(
        access.value,
        core.state == "authorized" and L.diagnosticsAuthorized or L.diagnosticsNotAuthorized
    )
    Theme.setText(access.meta, role and L.rankNames[role] or L[core.reason])
    Theme.setText(sync_.value, L.diagnosticsPeers:format(sync and sync.peerCount or 0))
    Theme.setText(sync_.meta, L.diagnosticsHeard:format(sync and sync.heard or 0, sync and sync.sent or 0))
    local required = core.release and core.release.required
    Theme.setText(versions.value, addon.version)
    Theme.setText(versions.meta, L.diagnosticsFloor:format(required and required.text or L.none))
    local backlog = 0
    local outgoing = sync and core.guild and core.guild.outbound and core.guild.outbound[core.character]
    for _, rows in pairs(outgoing or {}) do
        backlog = backlog + #rows
    end
    local traffic = core.featureTraffic
    Theme.setText(queue.value, L.diagnosticsQueue:format(backlog))
    Theme.setText(
        queue.meta,
        L.diagnosticsQueueMeta:format(traffic and traffic.throttled or 0, core.outboxFull or 0)
    )
    self.checks.fill(self:statusRows())
end

function View:refreshLog()
    local core = self.core
    local at = core.platform:serverTime()
    local characters = self:loggedCharacters()
    local found = false
    for _, guid in ipairs(characters) do
        found = found or guid == self.character
    end
    if not found then
        self.character = characters[1]
    end
    addon.NamePicker.caption(
        self.characterMenu,
        L.diagnosticsCharacterNamed:format(self:characterName(self.character))
    )
    local entries = self.character and addon.TechnicalLog.list(core.settings, self.character, at) or {}
    local counts = { all = 0 }
    for _, entry in ipairs(entries) do
        local count = entry.count or 1
        counts.all = counts.all + count
        counts[entry.kind] = (counts[entry.kind] or 0) + count
    end
    self.filters.rename(
        "all",
        counts.all > 0 and L.diagnosticsAllCount:format(counts.all) or L.diagnosticsAll
    )
    for _, kind in ipairs(logKinds) do
        local count = counts[kind] or 0
        self.filters.rename(
            kind,
            count > 0 and L.diagnosticsKindCount:format(L.diagnosticsLogKinds[kind], count)
                or L.diagnosticsLogKinds[kind]
        )
    end
    self.filters.select(self.filter)
    local rows, lines =
        {}, { L.diagnosticsLogExport:format(addon.version, self:characterName(self.character)) }
    for i = #entries, 1, -1 do
        local entry = entries[i]
        if self.filter == "all" or entry.kind == self.filter then
            local text = L.technicalLogKinds[entry.kind]
            if (entry.count or 1) > 1 then
                text = L.technicalLogRepeated:format(text, entry.count)
            end
            rows[#rows + 1] = {
                addon.CalendarWords.shortMoment(entry.at, at),
                L.diagnosticsLogKinds[entry.kind],
                text,
                state = "error",
                chip = L.diagnosticsError,
            }
            -- The text to copy keeps the date in figures.
            lines[#lines + 1] = ("%s | %s | %s"):format(
                addon.CalendarDate.formatRome(entry.at),
                entry.kind,
                text
            )
        end
    end
    self.logLines = lines
    self.log.fill(rows)
    self.logEmpty:SetShown(#rows == 0)
    Theme.allow(self.clear, #entries > 0, L.why.noLog)
    self.copy:SetShown(addon.DebugLog ~= nil and type(addon.DebugLog.showReport) == "function")
    local caption = self.narrow and L.diagnosticsLogShort or L.diagnosticsLog
    self.modes.rename("log", counts.all > 0 and L.diagnosticsLogCount:format(caption, counts.all) or caption)
end

function View:refresh()
    local status, log = self.mode == "status", self.mode == "log"
    self.modes.select(self.mode)
    Theme.setChip(self.owner, "sky", L.diagnosticsAdminOnly:format(addon.administratorName or ""))
    -- A narrow toolbar keeps its room for the rank preview, Copia log and Svuota.
    local narrow = (self.pane:GetWidth() or 0) < 640
    if self.narrow ~= narrow then
        -- Beside the five tabs there is no room for the buttons of the log:
        -- they take a line of their own under its filters.
        self.narrow = narrow
        local line = 34 + Theme.sizes.gap + 34 + Theme.sizes.gap
        self.clear:SetPoint("TOPRIGHT", 0, narrow and -line or -2)
        self.log:SetPoint("TOPLEFT", 0, -line - (narrow and 30 + Theme.sizes.gap or 0))
        self.modes.rename("log", narrow and L.diagnosticsLogShort or L.diagnosticsLog)
    end
    self.owner:SetShown(type(addon.administratorName) == "string" and not narrow)
    -- The debug rank preview (coordinator only) sits at the right of the
    -- status toolbar.
    if addon.DebugRole then
        self.debugRole = addon.DebugRole.refresh(self.debugRole, self.pane, self.core, self.redraw)
        local control = self.debugRole
        if control then
            local width = self.pane:GetWidth() or 0
            local room = width - (self.modes:GetWidth() or 0) - 24
            if self.owner:IsShown() then
                room = room - (self.owner:GetWidth() or 0) - 12
            end
            control:ClearAllPoints()
            control:SetPoint("TOPRIGHT", 0, -2)
            control:SetSize(math.max(120, math.min(210, room)), 30)
            if not status then
                control:Hide()
            end
        end
    end
    for _, tile in ipairs(self.tiles) do
        tile:SetShown(status)
    end
    self.checks:SetShown(status)
    self.characterMenu:SetShown(log)
    self.filters:SetShown(log)
    self.clear:SetShown(log)
    self.copy:SetShown(log)
    self.log:SetShown(log)
    -- The log count shows on the tab in both modes.
    self:refreshLog()
    if not log then
        self.copy:Hide()
    end
    self.rehearsals.frame:SetShown(self.mode == "rehearsals")
    self.reports.frame:SetShown(self.mode == "reports")
    self.blocked.frame:SetShown(self.mode == "blocked")
    if self.mode == "reports" then
        self.reports:refresh()
    else
        self.reports:prepare()
    end
    if status then
        self:refreshStatus()
    elseif self.mode == "rehearsals" then
        self.rehearsals:refresh()
    elseif self.mode == "blocked" then
        self.blocked:refresh()
    end
end
