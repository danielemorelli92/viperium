local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local Order, Card, Guides = addon.Order, addon.PictureCard, addon.Guides
local Dashboard = {}
Dashboard.__index = Dashboard
addon.Dashboard = Dashboard

-- Panoramica: what waits for the player (DashboardWaiting), the guides he
-- follows with the next step of each, a few things worth discovering for this
-- character and, below, what happens in the guild. It proposes and never
-- orders: every card opens its own page.
local Date, Words = addon.CalendarDate, addon.CalendarWords
local display = addon.Widgets.display
local headHeight, cardGap = 34, 12
local followHeight, leadHeight, discoverHeight = 156, 122, 118
local rowHeight, columnRows, checkSize = 34, 4, 14
local discoverCards = 3
-- An announcement stays here this long; then it is only in its page.
local announcementDays = 3

function Dashboard:orderTitle(order)
    local core = self.core
    if order.service then
        local name = addon.GameNames.recipe(core.crafting:recipeName(order))
        return L.craftServiceName:format(name or L.craftServiceUnknown:format(order.recipe))
    end
    return addon.GameNames.item((addon.DeliveryReader.itemInfo(core.platform, order.item)))
        or L.pickerUnknownItem
end

function Dashboard:memberName(guid)
    return addon.Widgets.memberName(guid and self.core.roster.members[guid])
end

-- Open orders on the board I can see, and those I can craft.
function Dashboard:orders(at)
    local core = self.core
    local crafting = core.crafting
    local own = core.character
    local profile = core.profiles:localProfile(own)
    local open, available = {}, {}
    for _, order in ipairs(crafting:list()) do
        if Order.boardVisible(order, own, at) and Order.state(order, at) == "open" then
            open[#open + 1] = order
            if
                profile
                and order.owner ~= own
                and not crafting:publicClaim(order, at)
                and crafting:eligible(own, order, profile)
            then
                available[#available + 1] = order
            end
        end
    end
    return open, available
end

local function shortWhen(start, at)
    if start <= at then
        return L.dashboardEventRunning
    end
    local now, moment = Date.toRome(at), Date.toRome(start)
    local days = (Date.midnight(moment) - Date.midnight(now)) / Date.day
    -- The weekday alone would mean the one of the next days.
    local weekday = select(6, Date.parts(moment))
    local day = days == 0 and L.homeToday
        or days < 7 and L.homeWeekdaysShort[weekday]
        or Words.shortDay(start)
    return L.homeDayAt:format(day, Words.hour(start))
end

-- Upcoming calendar events and competitions, soonest first.
function Dashboard:events(at)
    local core = self.core
    local list = {}
    for key, row in pairs(core.calendar:data() or {}) do
        local event = row.current
        if
            not event.cancelled
            and event.start + event.duration * 60 > at
            and core.roster.members[event.owner]
        then
            local response = row.responses[core.character]
            list[#list + 1] = {
                page = "calendar",
                key = key,
                title = event.title,
                start = event.start,
                joined = response ~= nil and response.status == "C",
                open = event.cutoff == nil or event.cutoff > at,
            }
        end
    end
    for key, row in pairs(core.competitions:data() or {}) do
        local event = row.event
        if
            not row.seal
            and not row.cancelled
            and addon.CompetitionModel.limit(event) > at
            and core.roster.members[event.owner]
            and (not event.hidden or row.players[core.character] or event.owner == core.character)
        then
            list[#list + 1] = {
                page = "competitions",
                key = key,
                title = event.title,
                start = event.start,
                joined = row.players[core.character] ~= nil,
            }
        end
    end
    table.sort(list, function(a, b)
        return a.start < b.start or (a.start == b.start and a.key < b.key)
    end)
    return list
end

local function groupNeed(groups, entry, at)
    local row = entry.row
    if row.start > at then
        return groups:timing(row, at)
    end
    if row.kind == "dungeon" and row.roles and row.roles > 0 then
        local names = {}
        for _, role in ipairs(addon.SignalModel.roles) do
            if row.roles % (role.bit * 2) >= role.bit then
                names[#names + 1] = L.homeRoles[role.name]
            end
        end
        return L.homeSeeks:format(table.concat(names, ", "))
    end
    return L.signalKinds[row.kind]
end

-- A title with a line beside it and an optional link on the right.
local function heading(parent, caption, action, onClick)
    local strip = CreateFrame("Frame", nil, parent)
    strip:SetHeight(headHeight)
    strip.title = Theme.text(strip, "bar", colors.goldTitle)
    strip.title:SetPoint("LEFT")
    strip.title:SetText(caption)
    strip.meta = Theme.text(strip, "body", colors.muted)
    strip.meta:SetPoint("LEFT", strip.title, "RIGHT", 12, -1)
    strip.meta:SetWordWrap(false)
    if action then
        strip.link = Theme.link(strip, action, onClick)
        strip.link:SetPoint("RIGHT")
    end
    return strip
end

-- A column of the guild: its title and a few rows, each opening its page.
-- `none` = { icon, action, onClick } is where to go when it has none.
local function column(parent, caption, none, action, onClick)
    local frame = CreateFrame("Frame", nil, parent)
    frame.head = heading(frame, caption, action, onClick)
    frame.head:SetPoint("TOPLEFT")
    frame.head:SetPoint("TOPRIGHT")
    frame.empty = Dashboard.emptyTile(frame, none)
    frame.empty:SetPoint("TOPLEFT", 0, -headHeight - 4)
    frame.empty:SetPoint("RIGHT")
    frame.rows = {}
    return frame
end

local function columnRow(frame, index, open)
    local row = frame.rows[index]
    if row then
        return row
    end
    row = Theme.surface(frame, function(control)
        local entry = control.entry
        if entry then
            open(entry.page, entry.card, entry.target)
        end
    end)
    row:SetHeight(rowHeight)
    row:SetPoint("TOPLEFT", 0, -headHeight - (index - 1) * rowHeight)
    row:SetPoint("RIGHT")
    row.fill:SetColorTexture(0, 0, 0, 0)
    row.lip:Hide()
    row.edge:Hide()
    Theme.line(row, "BOTTOM", colors.divider)
    row.meta = Theme.text(row, "meta", colors.secondary)
    row.meta:SetPoint("RIGHT", -4, 0)
    row.meta:SetJustifyH("RIGHT")
    row.meta:SetWordWrap(false)
    row.check = Theme.icon(row, "check", checkSize, colors.successText)
    row.check:SetPoint("RIGHT", row.meta, "LEFT", -4, 0)
    row.title = Theme.text(row, "body", colors.text)
    row.title:SetPoint("LEFT", 2, 0)
    row.title:SetWordWrap(false)
    row.button = Theme.link(row, "", function()
        row.entry.run()
    end)
    row.button:SetPoint("RIGHT", -4, 0)
    frame.rows[index] = row
    return row
end

-- What can be done with a row, in the place of its detail.
local function rowButton(row, entry)
    row.button:SetShown(entry.button ~= nil)
    row.meta:SetShown(entry.button == nil)
    if not entry.button then
        return nil
    end
    row.button.label:SetText(entry.button)
    local width = math.ceil(Theme.textWidth(row.button.label, 7)) + 4
    row.button:SetWidth(width)
    return width
end

local function fillColumn(frame, entries, empty, width, open)
    local most = columnRows + (entries.more or 0)
    for index = 1, math.max(#frame.rows, math.min(most, #entries)) do
        local entry = index <= most and entries[index] or nil
        local row = entry and columnRow(frame, index, open) or frame.rows[index]
        row:SetShown(entry ~= nil)
        row.entry = entry
        if entry then
            row.title.fit = nil
            row.title:SetWordWrap(false)
            Theme.font(row.title, "body")
            row.title:SetWidth(0)
            row.meta:SetWidth(0)
            Theme.setText(row.title, entry.title)
            Theme.setText(row.meta, entry.meta or "")
            row.title:SetTextColor(unpack(entry.color or colors.text))
            row.meta:SetTextColor(unpack(entry.accent and colors.successText or colors.secondary))
            row.check:SetShown(entry.checked == true)
            local room = width - 16 - (entry.checked and checkSize + 4 or 0)
            local meta = math.ceil(Theme.textWidth(row.meta, 6)) + 2
            -- A date is always read in full, a longer detail gives way.
            local widest = entry.dated and room - meta or math.floor(room * 0.62)
            local title = math.min(math.ceil(Theme.textWidth(row.title, 7)) + 2, widest)
            local button = rowButton(row, entry)
            if button then
                title, meta = room - button, button
            end
            meta = math.min(meta, room - title)
            row.title:SetWidth(math.max(1, room - meta))
            row.meta:SetWidth(math.max(1, meta))
            Theme.fitText(row.title, entry.title, "body", entry.message and 0 or math.max(1, room - meta))
            -- A title too long also in the smallest letters takes two lines.
            if not entry.message and Theme.textWidth(row.title) > room - meta then
                row.title:SetWordWrap(true)
            end
        end
    end
    frame.empty:SetShown(#entries == 0)
    if frame.head.link then
        -- The tile has its own way to the page.
        frame.head.link:SetShown(#entries > 0)
    end
    if #entries == 0 then
        Theme.fitText(frame.empty.text, empty, "body", math.max(1, width - 64))
        return headHeight + 4 + frame.empty:GetHeight()
    end
    return headHeight + math.min(most, #entries) * rowHeight
end

--- What the page knows, without the page: for the one of the joystick too.
function Dashboard.model(core)
    -- The session's comparison of reputation rewards: the login preload ran
    -- it, Core:tick keeps it current; Home only reads it.
    core.reputationGains = core.reputationGains or addon.ReputationGains.new(core)
    return setmetatable({ core = core, guides = Guides.of(core), cards = {} }, Dashboard)
end

--- `open(page, card, target)` goes to a page, `openLink(channel)` shows an invite.
function Dashboard.new(core, frame, title, open, openLink)
    local sizes = Theme.sizes
    local pane = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    pane:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -sizes.padX - 16, sizes.padBottom + 26)
    Theme.styleScrollBar(pane)
    local content = CreateFrame("Frame", nil, pane)
    content:SetSize(1, 1)
    pane:SetScrollChild(content)
    local self = setmetatable({
        core = core,
        frame = frame,
        pane = pane,
        content = content,
        followed = {},
        discovered = {},
    }, Dashboard)
    -- The session's comparison of reputation rewards: the login preload ran
    -- it, Core:tick keeps it current; Home only reads it.
    if core then
        core.reputationGains = core.reputationGains or addon.ReputationGains.new(core)
        self.guides = Guides.of(core)
        -- The switches of the previous Home have nothing to switch any more.
        if type(core.settings) == "table" then
            core.settings.dashboard = nil
        end
    end
    function self.open(page, card, target)
        if addon.pageAvailable(page) then
            open(page, card, target)
        end
    end
    self.openLink = openLink
    self.followHead = heading(content, L.homeFollowing, L.homeEdit, function()
        self:openSettings()
    end)
    self.findsHead = heading(content, L.homeFinds)
    Theme.setText(self.findsHead.meta, L.homeFindsMeta)
    self.discoverHead = heading(content, L.homeDiscover)
    Theme.setText(self.discoverHead.meta, L.homeDiscoverMeta)
    local function groups()
        self.open("groups", "groups")
    end
    local function calendar()
        self.open("calendar", "calendar")
    end
    self.guildColumn =
        column(content, L.homeInGuild, { "groups", L.homeSearchMates, groups }, L.homeSeeGroups, groups)
    self.helpColumn = column(content, L.homeLendHand, {
        "help",
        L.homeSeeHelp,
        function()
            self.open("groups", "matches")
        end,
    })
    self.eventsColumn = column(
        content,
        L.homeUpcomingEvents,
        { "calendar", L.homeSeeCalendar, calendar },
        L.homeOpenCalendar,
        calendar
    )
    self.columns = { self.guildColumn, self.helpColumn, self.eventsColumn }
    -- "Completa i dati di Viperium": shown only while a reading is missing.
    self.dataHead = heading(content, L.homeDataTitle)
    Theme.setText(self.dataHead.meta, L.homeDataMeta)
    self.dataRows = {}
    -- "Primi passi": the same place on top, for a character new to the addon.
    self.stepHead = heading(content, L.homeSteps, L.homeStepsHide, function()
        addon.HomeData.endSteps(core)
        self:refresh(true)
    end)
    Theme.setText(self.stepHead.meta, L.homeStepsMeta)
    self.stepRows = {}
    return self
end

--- Opens the choice of the followed guides over the page.
function Dashboard:openSettings()
    self.settings = self.settings
        or addon.GuidePicker.new(self.pane, self.frame, self.guides, function()
            self:refresh(true)
        end)
    self.settings:open()
end

--- What the guild columns list now.
function Dashboard:gather(at)
    local core = self.core
    local _, available = self:orders(at)
    local signals, groups = {}, {}
    for _, entry in ipairs(core.groups:ready() and core.groups:list(nil, at) or {}) do
        if entry.row.kind == "help" then
            if entry.dashboard and not entry.own and entry.reason ~= "signalXpMismatch" then
                signals[#signals + 1] = entry
            end
        else
            groups[#groups + 1] = entry
        end
    end
    local working = 0
    for _, order in ipairs(core.crafting:list()) do
        if order.assignee == core.character and Order.open(order, at) then
            working = working + 1
        end
    end
    return {
        available = available,
        working = working,
        events = self:events(at),
        signals = signals,
        groups = groups,
        crafted = core.upgrades.crafted,
    }
end

--- Congratulates for a milestone of the guild, and draws the page without the button.
function Dashboard:greet(row)
    local result = addon.GuildDiary.of(self.core):greet(row)
    if result == "sent" then
        addon.GamepadPage.say(L.diary.sent)
    else
        addon.Widgets.printLine(L.diary[result])
    end
    self:refresh(true)
end

-- Who looks for company, after the last announcement and the milestones, which have
-- a place of their own: `rows.more` is how many.
function Dashboard:guildRows(data, at)
    local core, rows = self.core, {}
    for _, row in ipairs(core.announcements:list(at)) do
        if row.state == "A" and row.changed >= at - announcementDays * Date.day then
            rows[1] = {
                title = display((row.text or ""):match("^[^\n]*") or ""),
                meta = L.homeAnnouncement,
                message = true,
                accent = true,
                page = "announcements",
            }
            break
        end
    end
    local milestones = addon.GuildDiary.of(core):recent(at)
    rows.more = #milestones
    for _, entry in ipairs(milestones) do
        local row = entry.row
        rows[#rows + 1] = {
            title = display(entry.title),
            meta = Words.dayMonth(row.at, at),
            page = row.kind == "raid" and "goals" or "members",
            target = row.kind == "raid" and row.subject or row.guid,
            button = entry.greets and L.diary.greet or nil,
            run = function()
                self:greet(row)
            end,
        }
    end
    for _, entry in ipairs(data.groups) do
        rows[#rows + 1] = {
            title = display(core.groups:label(entry.row) or L.signalKinds[entry.row.kind] or ""),
            meta = groupNeed(core.groups, entry, at),
            page = "groups",
            target = entry.key,
        }
    end
    return rows
end

-- What this character can do for the others: orders to craft, help asked for,
-- crafted pieces to hand out.
function Dashboard:helpRows(data, at)
    local core, rows = self.core, {}
    if data.working > 0 then
        rows[1] = {
            title = data.working == 1 and L.homeWorkingOne or L.homeWorking:format(data.working),
            meta = L.homeWorkingMeta,
            accent = true,
            page = "crafting",
        }
    end
    for _, order in ipairs(data.available) do
        rows[#rows + 1] = {
            title = self:memberName(order.owner),
            meta = display(self:orderTitle(order)),
            page = "crafting",
            target = order,
        }
    end
    for _, entry in ipairs(data.signals) do
        rows[#rows + 1] = {
            title = self:memberName(entry.row.owner),
            meta = display(core.groups:label(entry.row) or groupNeed(core.groups, entry, at) or ""),
            page = "groups",
            target = entry.key,
        }
    end
    local craft = data.crafted[#data.crafted]
    if craft then
        local item = Order.item(craft.link)
        local name = craft.link and craft.link:match("%[(.-)%]")
        rows[#rows + 1] = {
            title = display(addon.GameNames.item(name) or L.pickerUnknownItem),
            color = item and Theme.qualityColor(Theme.itemQuality(item)) or nil,
            meta = L.homeCraftedMeta,
            page = "upgrades",
        }
    end
    return rows
end

function Dashboard.eventRows(data, at)
    local rows = {}
    for _, event in ipairs(data.events) do
        rows[#rows + 1] = {
            title = display(event.title),
            meta = shortWhen(event.start, at),
            dated = true,
            accent = event.joined,
            checked = event.joined,
            page = event.page,
            target = event.key,
        }
    end
    return rows
end

-- The picture of a suggestion: its dungeon or zone, its reputation, its
-- profession.
local function subjectOf(row)
    local target = type(row.target) == "table" and row.target or {}
    if row.page == "reputations" then
        return { file = addon.Art.reputationFile(target.faction) }
    elseif row.page == "rewardRecipeMaterials" then
        return { file = addon.Art.professionPicture(target.id) }
    end
    return addon.Art.leadSubject(row)
        or target.map and { map = target.map, icon = "quest" }
        or { file = addon.Art.picture("GuildFire") }
end

local function dungeonLine(row)
    local take, complete = addon.HomeAdvice.dungeonQuests(row.target)
    local quests, items = #take + #complete, #(row.items or {})
    local parts = {}
    if items > 0 then
        parts[1] = items == 1 and L.homeDungeonItem or L.homeDungeonItems:format(items)
    end
    if quests > 0 then
        parts[#parts + 1] = quests == 1 and L.homeDungeonQuest or L.homeDungeonQuests:format(quests)
    end
    return table.concat(parts, " · ")
end

-- What makes the better discovery comes first; a second one of a kind waits
-- for the first of every other.
local discoverOrder = { gear = 1, holiday = 2, leveling = 3, extras = 4, reputations = 5, professions = 6 }

--- What to propose besides the followed guides: one thing of each kind first.
--- `shown` are the items that the page already proposes to get.
function Dashboard:discoveries(at, limit, shown)
    local guides, list, counts = self.guides, {}, {}
    local function add(kind, id, entry)
        if id and guides:follows(id) then
            return
        end
        counts[kind] = (counts[kind] or 0) + 1
        entry.follow, entry.place = id, counts[kind] * 100 + (discoverOrder[kind] or 50) + #list / 1000
        list[#list + 1] = entry
    end
    local advice = guides:advice()
    self.bare = #self.cards == 0 or addon.HomeAdvice.bare(advice)
    for _, row in ipairs(advice) do
        -- The item of a dungeon is one of many there; what the special quests give
        -- is among the things to get, and the zone of the first card is there.
        local known = row.section == "extras"
            or row.section ~= "gear" and shown and shown[row.item or 0]
            or self.leadZone ~= nil
                and type(row.target) == "table"
                and row.target.kind == "zone"
                and row.target.id == self.leadZone.id
        if not known then
            add(row.section, Guides.adviceID(row), {
                title = row.title,
                info = row.section == "gear" and row.target and dungeonLine(row) or row.meta,
                subject = subjectOf(row),
                page = row.page,
                target = row.target,
            })
        end
    end
    for _, event in ipairs(addon.WorldEvents.active(at)) do
        local _, month, day, _, _, weekday = Date.parts(Date.toRome(event.finish))
        add("holiday", Guides.id("holiday", event.key), {
            title = event.guide.name,
            info = L.homeHolidayUntil:format(
                L.dashboardWeekdays[weekday],
                day,
                L.calendarMonths[month]:lower()
            ),
            subject = { file = addon.Art.picture(event.guide.cover) },
            page = "worldEvents",
            target = event.key,
        })
    end
    table.sort(list, function(a, b)
        return a.place < b.place
    end)
    for index = #list, limit + 1, -1 do
        list[index] = nil
    end
    return list
end

function Dashboard:card(list, index)
    local card = list[index]
    if not card then
        card = Card.new(self.content, self.core.platform, function(control)
            local data = control.data
            self.open(data.page, nil, data.target)
        end)
        list[index] = card
    end
    return card
end

-- Cards in rows of `columns`, from `left`; the height they take.
function Dashboard:grid(list, entries, columns, width, height, top, left)
    local cardWidth = math.floor((width - (columns - 1) * cardGap) / columns)
    for index = 1, math.max(#list, #entries) do
        local data = entries[index]
        local card = data and self:card(list, index) or list[index]
        card:SetShown(data ~= nil)
        if data then
            local place, row = (index - 1) % columns, math.floor((index - 1) / columns)
            card:SetSize(cardWidth, height)
            card:ClearAllPoints()
            card:SetPoint(
                "TOPLEFT",
                (left or 0) + place * (cardWidth + cardGap),
                -top - row * (height + cardGap)
            )
            Card.set(card, data)
        end
    end
    local rows = math.ceil(#entries / columns)
    return rows > 0 and rows * (height + cardGap) or 0
end

function Dashboard.placeHead(strip, top)
    strip:ClearAllPoints()
    strip:SetPoint("TOPLEFT", 0, -top)
    strip:SetPoint("RIGHT")
    return top + headHeight + 4
end
local placeHead = Dashboard.placeHead

-- The first card: below the level of the keys to the raids the zone to quest in,
-- from there on the road to the best pieces. Nil while it is not known.
function Dashboard:leadCard(snapshot)
    local core = self.core
    local level = core.groups:level()
    self.leadZone = nil
    if not level then
        return nil
    elseif level >= addon.BisRoad.level then
        local road = addon.BisRoad.of(core)
        road:renew(function()
            self.goalsDirty = true
        end)
        return road:card()
    end
    local zone = addon.HomeAdvice.zones(core, snapshot)[1]
    if not zone then
        return nil
    end
    self.leadZone = zone
    local card, platform = addon.HomeAdvice.zone(zone), core.platform
    local current = platform:read(platform.api.UnitXP, "player")
    local maximum = platform:read(platform.api.UnitXPMax, "player")
    if type(current) == "number" and type(maximum) == "number" and maximum > 0 then
        card.fraction = math.max(0, math.min(1, current / maximum))
        card.count = L.homeLevelShare:format(math.floor(card.fraction * 100), level + 1)
    end
    card.kind, card.edge = L.homeAtLevel, colors.success
    card.text, card.subject = card.meta:gsub("^%l", string.upper), subjectOf(card)
    return card
end

--- `steps`: the page begins with "Primi passi", which already ask for the guides.
function Dashboard:drawFollowed(width, top, loading, snapshot, steps)
    local cards, entries = self.cards, {}
    for index, guide in ipairs(cards) do
        entries[index] = {
            kind = L.guideKinds[guide.kind],
            title = guide.title,
            fraction = guide.fraction,
            finished = guide.finished,
            count = guide.count,
            text = guide.next,
            subject = guide.subject,
            page = guide.page,
            target = guide.target,
        }
    end
    local lead = self:leadCard(snapshot)
    local none = #cards == 0 and (loading or not steps)
    -- Without a followed guide the card is what there is to do now; the
    -- invitation to choose them has its own words.
    local headed = #cards > 0 or lead ~= nil or loading
    self.followHead:SetShown(headed)
    Theme.setText(self.followHead.title, #cards > 0 and L.homeFollowing or L.homeNow)
    Theme.setText(
        self.followHead.meta,
        #cards == 1 and L.homeFollowingOne or #cards > 1 and L.homeFollowingMany:format(#cards) or ""
    )
    top = headed and placeHead(self.followHead, top) or top
    local columns = width >= 800 and 4 or 2
    self.followHead.link:SetShown(#cards > 0)
    if self.lead then
        self.lead:SetShown(lead ~= nil)
    end
    if not lead then
        return top
            + self:grid(self.followed, entries, columns, width, followHeight, top)
            + self:drawUnfollowed(none, width, top, loading)
    end
    self.lead = self.lead or self:card({}, 1)
    local below = self:placeLead(entries, width, top)
    Card.set(self.lead, lead)
    return below + self:drawUnfollowed(none, width, below, loading)
end

-- The road to the best pieces comes first and larger, with the guides beside
-- it on one or two rows; in a narrow window they go under it. Returns where
-- they end.
function Dashboard:placeLead(entries, width, top)
    local count, card = #entries, self.lead
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", 0, -top)
    if width < 800 or count == 0 then
        card:SetSize(count == 0 and math.min(width, 480) or width, leadHeight)
        top = top + leadHeight + cardGap
        return top + self:grid(self.followed, entries, 2, width, followHeight, top)
    end
    local columns = count == 4 and 2 or math.min(3, count)
    local rows = math.ceil(count / columns)
    local share = columns == 3 and 1.5 or 1.2
    local wide = math.floor((width - columns * cardGap) / (share + columns) * share)
    -- With two columns a name stays on one line: the rows can be lower.
    local height = count == 4 and leadHeight or followHeight
    card:SetSize(wide, rows * (height + cardGap) - cardGap)
    local left = wide + cardGap
    return top + self:grid(self.followed, entries, columns, width - left, height, top, left)
end

function Dashboard:drawDiscoveries(width, top, at, shown)
    local entries = self:discoveries(at, discoverCards, shown)
    for _, entry in ipairs(entries) do
        entry.buttons = {
            {
                L.homeOpen,
                function()
                    self.open(entry.page, nil, entry.target)
                end,
            },
        }
        -- With a full list there is no place for one more.
        if entry.follow and #self.cards < Guides.limit then
            entry.buttons[2] = {
                L.guideKeep,
                function()
                    self.guides:follow(entry.follow, true)
                    self:refresh(true)
                end,
            }
        end
    end
    self.discoverHead:SetShown(#entries > 0)
    if #entries > 0 then
        top = placeHead(self.discoverHead, top + 4)
    end
    return top + self:grid(self.discovered, entries, discoverCards, width, discoverHeight, top)
end

function Dashboard:drawGuild(width, top, at, data)
    local lists = { self:guildRows(data, at), self:helpRows(data, at), Dashboard.eventRows(data, at) }
    local empty = { L.homeNoGroups, L.homeNoHelp, L.homeNoEvents }
    local across = width >= 600 and 3 or 1
    local gap = 28
    local columnWidth = math.floor((width - gap * (across - 1)) / across)
    local tallest, y = 0, top
    for index, frame in ipairs(self.columns) do
        frame:SetWidth(columnWidth)
        local height = fillColumn(frame, lists[index], empty[index], columnWidth, self.open)
        frame:SetHeight(height)
        frame:ClearAllPoints()
        if across == 3 then
            frame:SetPoint("TOPLEFT", (index - 1) * (columnWidth + gap), -top)
            tallest = math.max(tallest, height)
        else
            frame:SetPoint("TOPLEFT", 0, -y)
            y = y + height + 10
        end
    end
    return across == 3 and top + tallest or y
end

--- What the page is drawn from, and whether it has changed since the last time;
--- `width` nil where it does not matter. Shared with the page of the joystick
--- (PadHome.lua). Returns whether to draw, the snapshot of the activities, the
--- readings missing and whether something is still being read.
function Dashboard:look(at, width, force)
    local core = self.core
    core.announcements:touch()
    -- Opened or clicked: everything now. Else the professions may take a few
    -- frames, and the page stays as it is until they are read.
    local guides = self.guides
    guides.patient = self.drawn == true and not force
    if self.stepsDirty then
        self.stepsDirty = nil
        guides:stale()
    end
    local snapshot, loading = core.activities:snapshot()
    -- A new comparison result or new standings (UPDATE_FACTION) redraw the
    -- page at once, with no loading state.
    local gains = core.reputationGains
    local reputations = addon.ReputationGuide.read(core)
    local missing, keys = addon.HomeData.missing(core), {}
    for index, entry in ipairs(missing) do
        keys[index] = entry.title
    end
    -- An empty list of the player's own waits for no reading.
    loading = loading and self.guides:waiting()
    local state = {
        character = core.character,
        guild = core.guild,
        snapshot = snapshot,
        -- A reading under way is said only where there is nothing to show.
        loading = loading and self.bare or false,
        gains = gains and gains.revision,
        reputations = reputations,
        steps = guides.revision,
        missing = table.concat(keys, "\n"),
    }
    local changed = force or self.goalsDirty or not self.state
    for key, value in pairs(state) do
        changed = changed or self.state[key] ~= value
    end
    for key in pairs(self.state or {}) do
        changed = changed or state[key] == nil
    end
    if not changed and self.drawn and self.width == width and at < (self.nextRead or 0) then
        return false
    end
    if changed then
        guides:dirty()
    end
    self.goalsDirty, self.state, self.width, self.drawn = nil, state, width, true
    self.nextRead = at + 5
    self.cards = guides:cards()
    return true, snapshot, missing, loading
end

function Dashboard:refresh(force)
    local core = self.core
    local at = core.platform:serverTime()
    if not at or not core:ready() then
        return
    end
    local sizes = Theme.sizes
    local width = math.floor(self.pane:GetWidth() or 0)
    if width <= 1 then
        width = math.floor(self.frame:GetWidth() - sizes.contentLeft - sizes.padX - 16)
    end
    local draw, snapshot, missing, loading = self:look(at, width, force)
    if not draw then
        return
    end
    self.content:SetWidth(width)
    local top = self:drawWaiting(width, 0, at)
    local steps = self:steps(missing, loading)
    top = self:drawSteps(steps, width, top)
    top = self:drawFollowed(width, top, loading, snapshot, #steps > 0)
    local data = self:gather(at)
    self.data = data
    local shown
    top, shown = self:drawFinds(width, top, snapshot, #data.events == 0 and #data.groups == 0)
    top = self:drawDiscoveries(width, top, at, shown)
    top = self:drawGuild(width, top + 6, at, data)
    top = self:drawData(#steps > 0 and {} or missing, width, top)
    self.content:SetHeight(math.max(1, top))
    local bar = self.pane.ScrollBar
    if bar and bar.SetShown then
        bar:SetShown(top > (self.pane:GetHeight() or 0) + 1)
    end
end
