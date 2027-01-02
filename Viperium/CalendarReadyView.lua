local _, addon = ...
-- Before a raid, under the answer: what the player still lacks to get in, the
-- soft reserves, the pieces to wear and where to read the fights. Facts and no
-- verdict: nobody is told to be ready or not.
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local Event, Reserves, Words = addon.CalendarEvent, addon.RaidReserves, addon.CalendarWords
local View = addon.CalendarView
local text = L.raidReady

local amulet = 16309
local textLeft, buttonWidth, buttonHeight, rowHeight = 24, 76, 28, 44

local function accessOf(raid)
    for key, instance in pairs(addon.Guides.accessInstances) do
        if instance == raid then
            return key
        end
    end
end

-- The level of the raid and, for Onyxia, the amulet.
local function entry(core, raid, go)
    local member, lacks = core.roster.members[core.character], {}
    local level = (addon.DungeonData.instances[raid].level or {})[1] or 0
    if member and member.level and member.level < level then
        lacks[1] = text.level:format(level)
    end
    local key = accessOf(raid)
    if key == "onyxia" then
        local carried = addon.RewardAccess.readOnyxia(core.platform, true).amulets
        if carried == nil or carried == 0 then
            local name =
                addon.Widgets.display(addon.NameCatalog.itemName(core.platform, amulet) or text.amulet)
            local route = addon.Guides.of(core):read(addon.Guides.id("access", key)) or {}
            if carried == nil then
                lacks[#lacks + 1] = text.unknown:format(name)
            elseif addon.EntryShare.owned(core.platform, key) then
                lacks[#lacks + 1] = text.inBank:format(name)
            elseif (route.done or 0) < (route.total or 0) then
                lacks[#lacks + 1] = text.steps:format(name, route.done, route.total)
            else
                lacks[#lacks + 1] = text.noAmulet:format(name)
            end
        end
    end
    local missing = #lacks > 0
    return {
        name = text.access,
        text = missing and table.concat(lacks, "\n") or text.enter,
        icon = missing and "ring" or "check",
        button = missing and key and text.see,
        open = go.access and function()
            go.access(key)
        end,
    }
end

-- The raid of the player, when it has already begun it with others and would not enter.
local function week(core, raid, start, at)
    local said = addon.EntryShare.of(core, core.character)
    local weeks = addon.RaidWeek.own(core, said and said.weeks, at)
    local busy = weeks and weeks[raid]
    if not busy or busy.guild or busy.til <= start then
        return nil
    end
    local Entry = addon.GoalsEntry
    return {
        name = text.week,
        text = Words.sentence(text.weekBusy:format(Entry.begun(raid), Entry.day(busy.til))),
        icon = "ring",
    }
end

-- The soft reserves, with whether the next thing to do is to choose them.
local function reserve(view, record, board, at)
    local core, rules = view.core, board.rules
    local own = record.responses[core.character]
    local row = { name = text.reserves, icon = "ring" }
    if not Reserves.enrolled(record, core.character) then
        row.text = own and text.ifComing or text.afterAnswer
        return row
    end
    local mine = board.byGuid[core.character]
    local chosen = mine and mine.valid or 0
    row.icon = chosen >= rules.count and "check" or "ring"
    row.text = text.chosen:format(
        chosen,
        rules.count,
        rules.closed and text.closed
            or rules.closes and text.closes:format(Words.nearMoment(rules.closes, at))
            or text.byHand
    )
    if not rules.closed then
        row.button, row.gold = chosen > 0 and text.change or text.choose, chosen == 0
        row.open = function()
            view:openRaidTab("reserves")
        end
    end
    return row
end

-- As many as Percorso BIS counts, once it has read them.
local function pieces(core, go)
    if not addon.BisRoad.open(core) then
        return nil
    end
    local road = addon.BisRoad.of(core)
    road:renew()
    local goal = road:beforeRaids()
    if goal and goal.total == 0 then
        return nil
    end
    return {
        name = text.pieces,
        text = goal and text.count:format(goal.done, goal.total) or "",
        icon = "tournaments",
        plain = true,
        button = text.see,
        open = go.pieces,
    }
end

-- From the day before: what is in the bags for the role, and the gear to repair.
local function carried(core, role, go)
    local found, words, rows = core.raidCheck:own(role), L.raidCheck, {}
    if found.drinks or found.food then
        local has = {}
        for _, part in ipairs({
            { found.drinks, words.drinks, words.noDrinks },
            { found.food, words.food, words.noFood },
        }) do
            local many = part[1]
            has[#has + 1] = many and (many > 0 and addon.Widgets.counted(part[2], many) or part[3]) or nil
        end
        rows[1] = {
            name = words.bags,
            text = Words.sentence(table.concat(has, ", ")),
            icon = (found.drinks == 0 or found.food == 0) and "ring" or "check",
            button = words.see,
            open = go.supplies,
        }
    end
    if found.repair then
        rows[#rows + 1] = {
            name = words.repairs,
            text = Words.sentence(
                found.broken > 0 and addon.Widgets.counted(words.brokenText, found.broken)
                    or words.repairsText:format(found.repair)
            ),
            icon = found.repair < addon.RaidCheck.worn and "ring" or "check",
            alarm = found.broken > 0,
        }
    end
    return rows
end

--- What to show under the answer to a raid still to come, for who may come and
--- has not said no: a list of { name, text, icon, plain, alarm, button, gold, open }.
function View:readyRows(record, board, at)
    local core, event = self.core, record.current
    local member, own = core.roster.members[core.character], record.responses[core.character]
    if
        event.kind ~= "raid"
        or event.cancelled
        or at >= event.start
        or not Event.eligible(event, member and member.level)
        or own and own.status == "N"
    then
        return {}
    end
    local raid, go, rows = board.rules.raid, self.go, {}
    if raid then
        rows[1] = entry(core, raid, go)
        rows[2] = week(core, raid, event.start, at)
        if board.rules.count > 0 then
            rows[#rows + 1] = reserve(self, record, board, at)
        end
    end
    if event.start - at <= addon.RaidCheck.rows then
        for _, row in ipairs(carried(core, own and own.role or Event.roles[self.roleIndex], go)) do
            rows[#rows + 1] = row
        end
    end
    rows[#rows + 1] = pieces(core, go)
    if raid then
        rows[#rows + 1] = {
            name = text.fights,
            text = text.fightsAbout,
            icon = "classGuide",
            plain = true,
            button = text.read,
            open = go.fights and function()
                go.fights(raid)
            end,
        }
    end
    return rows
end

local function divider(parent)
    local line = Theme.rectangle(parent, colors.divider, "BORDER")
    line:SetHeight(1)
    return line
end

local function newRow(body)
    local row = { data = {} }
    row.icon = Theme.icon(body, "ring", 14, colors.gold)
    row.name = Theme.text(body, "body", colors.text)
    row.text = Theme.text(body, "meta", colors.secondary)
    row.button = Theme.actionButton(body, "secondary", "", buttonWidth, function()
        row.data.open()
    end, buttonHeight)
    row.line = divider(body)
    return row
end

local function showRow(row, shown)
    for _, name in ipairs({ "icon", "name", "text", "button", "line" }) do
        row[name]:SetShown(shown)
    end
end

--- Draws the rows from `y` in a column `inner` wide; returns where they end.
function View:drawReady(rows, y, inner)
    local block, body = self.ready, self.answerScroll.content
    if not block then
        if #rows == 0 then
            return y
        end
        block = { rows = {}, title = Theme.text(body, "panel", colors.goldTitle), line = divider(body) }
        block.title:SetText(text.title)
        self.ready = block
    end
    block.title:SetShown(#rows > 0)
    block.line:SetShown(#rows > 0)
    if #rows > 0 then
        y = y + 14
        block.title:SetPoint("TOPLEFT", 0, -y)
        block.line:SetPoint("TOPLEFT", 0, -(y + 24))
        block.line:SetWidth(inner)
        y = y + 26
    end
    for index = 1, math.max(#rows, #block.rows) do
        local data = rows[index]
        local row = block.rows[index] or newRow(body)
        block.rows[index] = row
        showRow(row, data ~= nil)
        if data then
            row.data = data
            local done = data.icon == "check"
            Theme.setIcon(
                row.icon,
                data.icon,
                done and colors.success
                    or data.alarm and colors.danger
                    or data.plain and colors.muted
                    or colors.gold
            )
            local pressed = data.button and data.open and true or false
            local room = inner - textLeft - (pressed and buttonWidth + 8 or 0)
            row.name:SetPoint("TOPLEFT", textLeft, -(y + 5))
            row.name:SetWidth(room)
            Theme.setText(row.name, data.name)
            -- In a narrow column the name may take two lines.
            local below = math.max(23, 9 + math.ceil(row.name:GetStringHeight() or 0))
            row.text:SetPoint("TOPLEFT", textLeft, -(y + below))
            row.text:SetWidth(room)
            Theme.setText(row.text, data.text)
            local height = math.max(rowHeight, below + math.ceil(row.text:GetStringHeight() or 0) + 8)
            row.icon:SetPoint("TOPLEFT", 2, -(y + 8))
            row.button:SetShown(pressed)
            if pressed then
                Theme.setText(row.button.label, data.button)
                Theme.styleButton(row.button, data.gold and "primary" or "secondary")
                row.button:SetPoint(
                    "TOPLEFT",
                    inner - buttonWidth,
                    -(y + math.floor((height - buttonHeight) / 2))
                )
            end
            y = y + height
            row.line:SetPoint("TOPLEFT", 0, -(y - 1))
            row.line:SetWidth(inner)
        end
    end
    return y
end
