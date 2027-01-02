local _, addon = ...
local Rehearsal = { cases = {}, groups = { "notices", "scenes" } }
Rehearsal.__index = Rehearsal
addon.Rehearsal = Rehearsal

-- In-game rehearsals (Diagnostica > Prove): the notices and pages a member
-- would see, without waiting for them to happen. A rehearsal runs the real
-- services, notices, windows and sounds on a sandbox core: an invented guild,
-- a copy of the player's settings and a platform that cannot send. Nothing it
-- does reaches the guild or the SavedVariables.
--
-- Adding one: see "In-game rehearsals" in docs/DEVELOPMENT.md.

--- Registers a rehearsal: { id, group = "notices" | "scenes", run = function(stage) }.
--- Its title and help are L.rehearsalCases[id], its place Rehearsal.order.
function Rehearsal.add(case)
    assert(not Rehearsal.cases[case.id], case.id)
    Rehearsal.cases[case.id] = case
end

local function deepCopy(value)
    if type(value) ~= "table" then
        return value
    end
    local result = {}
    for key, item in pairs(value) do
        result[key] = deepCopy(item)
    end
    return result
end

--- Reads through to `source`; tables are copied on their first read and
--- writes stay here, so the original never changes.
function Rehearsal.isolate(source, overrides)
    return setmetatable(overrides or {}, {
        __index = function(self, key)
            local value
            if type(source) == "table" then
                -- Kept as it is: an option turned off is stored as false.
                value = source[key]
            end
            if type(value) == "table" then
                value = deepCopy(value)
                rawset(self, key, value)
            end
            return value
        end,
    })
end

local function nothingSent()
    addon.Widgets.printLine(addon.L.rehearsalNothingSent)
end

-- The client as the sandbox sees it: every read works, nothing leaves it.
local function sandboxPlatform(core, sandbox)
    local real = core.platform
    local overrides = {
        ChatFrameUtil = { SendTell = nothingSent },
        C_PartyInfo = { InviteUnit = nothingSent },
        RandomRoll = nothingSent,
        GiveMasterLoot = nothingSent,
        InitiateTrade = nothingSent,
        SetLootMethod = nothingSent,
        SendChatMessage = nothingSent,
        LFGVanilla_ToggleFrame = nothingSent,
        QuestLogPushQuest = nothingSent,
        -- The roles of the real party are not those of the invented one.
        UnitSetRole = false,
    }
    -- The invented party and the invented group finder.
    for name, read in pairs(sandbox.finder:party(real.api)) do
        overrides[name] = read
    end
    overrides.C_LFGList = sandbox.finder:list(real.api.C_LFGList)
    local api = setmetatable(overrides, { __index = real.api })
    api.C_ChatInfo = setmetatable({
        SendAddonMessage = function() end,
        SendChatMessage = function(_, _, _, name)
            nothingSent()
            if sandbox.invented.reply then
                sandbox.invented.reply(name)
            end
        end,
        RegisterAddonMessagePrefix = function() end,
    }, { __index = real.api.C_ChatInfo })
    local platform = addon.Platform.new(api)
    function platform.send()
        return "failed"
    end
    function platform.register()
        return true
    end
    function platform.matches()
        return true
    end
    function platform.requestRoster() end
    function platform.inviteToParty()
        return false, "rehearsalNothingSent"
    end
    -- The real pieces stay where they are: the page of the case pretends.
    function platform.canWear()
        return true
    end
    function platform.wear()
        return false
    end
    function platform.inOwnGroup(_, guid)
        for _, member in ipairs(sandbox.invented.party or {}) do
            if guid ~= nil and guid == member.guid then
                return true
            end
        end
        return guid ~= nil and guid == sandbox.grouped
    end
    function platform.inCombat()
        return sandbox.combat == true or real:inCombat()
    end
    -- Where the player really is does not keep the cards away.
    function platform.inInstance()
        return false
    end
    function platform.inGroup()
        return false
    end
    return platform
end

local classes = { 1, 2, 3, 4, 5, 7, 8, 9, 11 }
local first = { "Gro", "Zul", "Mor", "Tar", "Kra", "Vel", "Ash", "Dur" }
local second = { "gash", "rok", "nak", "dil", "mira", "thos", "zan", "ka" }

--- The invented guild: the player and `count` members whose surname is Prova.
--- The first one leads it, so what they publish is always allowed.
local function sandboxRoster(core, platform, count)
    local real, me = core.roster, core.character
    local own = deepCopy(real.members[me])
    local ranks = real.automaticRanks or {}
    if real.leader == me then
        own.rankKey = ranks[1]
    end
    local roster = {
        members = { [me] = own },
        byName = { [own.nameKey or ""] = me },
        byClubMember = {},
        ranks = real.ranks,
        rankCount = real.rankCount,
        automaticRanks = real.automaticRanks,
        namedMembers = { own },
        size = count + 1,
    }
    local names = {}
    local info = platform.api.C_CreatureInfo
    for _, id in ipairs(classes) do
        local row = info and platform:read(info.GetClassInfo, id)
        names[id] = type(row) == "table" and platform:plain(row.className) or nil
    end
    local guests = {}
    for index = 1, count do
        local guid = ("Player-0-%08X"):format(index)
        local class = classes[index % #classes + 1]
        local prefix = first[(index - 1) % 8 + 1]
        local name = prefix .. second[(math.floor((index - 1) / 8) + index) % 8 + 1] .. " Prova"
        local level = math.max(1, math.min(60, (own.level or 60) + index % 5 - 2))
        local member = {
            guid = guid,
            target = name,
            nameKey = addon.asciiLower(name),
            level = level,
            classID = class,
            className = names[class],
            rankKey = ranks[(index - 1) % 5 + 1],
            presence = index % 7 == 0 and "memberStatusOffline" or "memberStatusOnline",
        }
        roster.members[guid], roster.byName[member.nameKey] = member, guid
        roster.namedMembers[index + 1], guests[index] = member, guid
    end
    roster.leader = guests[1]
    return roster, guests
end

-- Parts of the real core that the sandbox must not inherit.
local hidden = { db = true, sync = true, noticeSession = true, debugRole = true, rosterStaleAt = true }

function Rehearsal.new(core)
    local self = setmetatable({ real = core, steps = {}, replaced = {} }, Rehearsal)
    local sandbox = setmetatable({ rehearsal = true, rosterDirty = false }, {
        __index = function(_, key)
            if not hidden[key] then
                return core[key]
            end
        end,
    })
    self.core = sandbox
    self.invented = {}
    self.finder = addon.RehearsalFinder.new(self.invented, function(...)
        self.ui:outsideEvent(...)
        if self.window and self.window.views and self.window.views.groups then
            self.window.views.groups:refresh()
        end
    end)
    sandbox.platform = sandboxPlatform(core, self)
    function sandbox.ready()
        return sandbox.roster ~= nil
    end
    sandbox.verified, sandbox.transportReady = sandbox.ready, sandbox.ready
    function sandbox.notify(_, key, centerOnly, ...)
        self.shown = centerOnly and "center" or addon.Notifications.presentation(sandbox.settings, key)
        addon.Core.notify(sandbox, key, centerOnly, ...)
    end
    -- A card moved during a rehearsal stays there afterwards.
    function sandbox.noticeStyle(create)
        return addon.Notifications.preferences(core.settings, create)
    end
    sandbox.private = {
        record = function()
            return self.privateRecord
        end,
        -- The page of a profession asks for prices: here only the published ones.
        learningCost = function(_, spell)
            return addon.ProfessionCosts.recipe(spell), false
        end,
        rankCost = addon.Private.rankCost,
    }
    -- Answers from the desktop app stay readable, requests stay here.
    sandbox.discord = setmetatable({ touch = function() end }, { __index = core.discord })
    sandbox.policy = addon.GuildPolicy.new(sandbox)
    sandbox.groups = addon.Groups.new(sandbox)
    sandbox.outside = addon.OutsideSearch.new(sandbox)
    sandbox.calendar = addon.Calendar.new(sandbox)
    sandbox.competitions = addon.Competitions.new(sandbox)
    sandbox.awardLog = addon.AwardLog.new(sandbox)
    -- The channel of the client is listened to for the real campaign alone.
    function sandbox.recruitWatch() end
    sandbox.recruiting = addon.Recruiting.new(sandbox)
    sandbox.announcements = addon.Announcements.new(sandbox)
    sandbox.wishes = addon.Wishes.new(sandbox)
    sandbox.raidRoster = addon.RaidRoster.new(sandbox)
    sandbox.raidReport = addon.RaidReport.new(sandbox)
    sandbox.raidCheck = addon.RaidCheck.new(sandbox)
    function sandbox.lootWatch() end
    sandbox.lootNight = addon.LootNight.new(sandbox)
    sandbox.tours = addon.QuestTours.new(sandbox)
    self.ui = addon.UI.new(sandbox)
    self:adaptUi()
    return self
end

-- The sandbox has no main window: links open its own page window.
function Rehearsal:adaptUi()
    local ui = self.ui
    ui.frame = {
        IsShown = function()
            return true
        end,
    }
    function ui.refresh() end
    function ui.show() end
    function ui.openNotice(_, notice)
        self:openPage(addon.Notifications.page(notice.key, notice.page), notice.entity)
    end
    self.core.openNoticeOptions = Rehearsal.unavailable
    function ui.navigate(_, page, _, key)
        self:openPage(page, key)
    end
end

local services = {
    "groups",
    "calendar",
    "competitions",
    "announcements",
    "recruiting",
    "wishes",
    "raidRoster",
    "raidReport",
    "raidCheck",
    "lootNight",
}

-- Seconds between the main window closing and the notice, so that the player
-- sees it arrive; and with nothing on screen before the strip offers the way
-- back.
local LEAD, PAUSE = 2, 4

--- What the invented group finder and party show from now on, and what the
--- invented character owns.
function Rehearsal:invent(scene)
    for _, field in ipairs({ "listings", "party", "reply", "gear", "piece" }) do
        self.invented[field] = scene[field]
    end
    self.finder.entry = scene.entry
end

--- The orders of the invented guild (`shared`) for Quadro. The real ones never
--- show: who asks for them is not in this guild.
function Rehearsal:setOrders(shared)
    self.core.crafting = setmetatable({
        data = function()
            return { shared = shared, personal = {} }
        end,
        list = function()
            return {}
        end,
    }, { __index = self.real.crafting })
end

--- What the player can do now, invented: a snapshot as Activities makes it.
function Rehearsal:setActivities(snapshot)
    self.core.activities = setmetatable({
        snapshot = function()
            return snapshot
        end,
    }, { __index = self.real.activities })
end

--- Puts something invented in place of `target[name]` for this rehearsal only.
--- What outlives it, such as the client of the sandbox and the pages, goes
--- through here: the next rehearsal finds it as it was.
function Rehearsal:replace(target, name, value)
    self.replaced[#self.replaced + 1] = { target, name, rawget(target, name) }
    target[name] = value
end

--- Empties the sandbox: a fresh guild with `count` invented members.
function Rehearsal:reset(count)
    local core, real = self.core, self.real
    self:hide()
    -- The last one first: the same thing may have been replaced twice.
    for index = #self.replaced, 1, -1 do
        local target, name, original = unpack(self.replaced[index], 1, 3)
        target[name] = original
        self.replaced[index] = nil
    end
    self.steps, self.shown, self.combat, self.needs, self.message = {}, nil, nil, nil, nil
    self.quiet, self.quietSince, self.over = nil, nil, nil
    core.settings = self.isolate(real.settings, {
        notices = {},
        signalNotices = {},
        groupOffers = {},
        groupMute = {},
        eventBoundaries = {},
        calendarReminders = {},
    })
    local record = real.private and real.private:record()
    self.privateRecord = {
        raceHud = record and deepCopy(record.raceHud),
        groupHud = record and deepCopy(record.groupHud),
        groupQuick = record and deepCopy(record.groupQuick),
        pointer = record and deepCopy(record.pointer),
    }
    core.character, core.identity = real.character, real.identity
    -- A case may invent the character's professions and the places found.
    core.profiles, core.fieldData, core.activities = nil, nil, nil
    self:setOrders({})
    -- The squads compared for the guild before.
    addon.Squads.of(core).fits = {}
    core.guild = { members = { [real.character] = true }, competitions = {}, calendar = {} }
    core.roster, self.guests = sandboxRoster(real, core.platform, count or 12)
    self.startedAt = core.platform:time()
    for _, name in ipairs(services) do
        core[name]:reset()
        core[name]:start(self.startedAt)
    end
    core.awardLog:reset()
    core.outside:reset()
    core.tours:reset()
    self:invent({})
    -- A case may show what only the officers see.
    core.policy.displayModerates, core.policy.displayDirects = nil, nil
    core.calendar.canCreate = nil
    local needs = core.groups.needs
    needs.of = function(service, row, at)
        return self.needs or addon.GroupNeeds.of(service, row, at)
    end
end

-- What a rehearsal can leave behind, as L.rehearsalLeft names it.
local stores = {
    { "races", "competitions" },
    { "tournaments", "tournaments" },
    { "events", "calendar" },
    { "groups", "signals" },
    { "announcements", "announcements" },
}

--- Ends the rehearsal and throws the invented guild away, with its records
--- and notices. Only the sandbox is touched: the tables stay empty, never
--- nil, because a missing one would be read from the real core. Returns what
--- was removed, { { name, count }, ... }.
function Rehearsal:clear()
    local core, removed = self.core, {}
    local function add(name, count)
        if count > 0 then
            removed[#removed + 1] = { name, count }
        end
    end
    self:stop()
    if self.guests then
        add("members", #self.guests)
        add("notices", addon.count(core.settings.notices[core.character] or {}))
        local recruiting = core.guild.recruiting or {}
        add("campaigns", addon.count(recruiting.history or {}) + (core.recruiting.campaign and 1 or 0))
        add("contacts", addon.count(recruiting.contacts or {}))
        for _, store in ipairs(stores) do
            add(store[1], addon.count(core.guild[store[2]] or {}))
        end
    end
    self.guests, self.privateRecord = nil, {}
    core.guild = { members = {}, competitions = {}, calendar = {} }
    core.settings = self.isolate(self.real.settings, { notices = {}, signalNotices = {} })
    core.roster = { members = {}, byName = {}, byClubMember = {}, namedMembers = {}, size = 0 }
    for _, name in ipairs(services) do
        core[name]:reset()
    end
    core.outside:reset()
    self:invent({})
    return removed
end

--- Hides what the last rehearsal left on screen.
function Rehearsal:hide()
    local ui = self.ui
    -- Before its cards: a card that goes gives the joystick to what is left.
    addon.GamepadWheel.release()
    ui.pendingNotices = nil
    ui:hideNotices()
    if self.suspended then
        self.suspended:Hide()
    end
    if self.withoutData then
        self.withoutData:Hide()
    end
    ui.pointer:clear()
    ui.entrance:finish()
    ui.raidElsewhere:close()
    ui.tourCard:close()
    ui.dungeonShare:rest()
    ui.dungeonWalk:leave()
    ui.lootDesk:hide()
    if ui.groupHud then
        ui.groupHud:hide()
        ui.groupHud.character = nil
        ui.groupQuick:close()
        ui.groupAlert.answered = 0
    end
    if ui.raceHud then
        ui.raceHud:hide()
        ui.raceHud.dismissed = {}
    end
    if ui.recruitHud then
        ui.recruitHud:clear()
    end
    if ui.wishCard then
        ui.wishCard:hide()
    end
    for _, name in ipairs({ "gearBeside", "rollHint" }) do
        if ui[name] and ui[name].panel then
            ui[name].panel:Hide()
        end
    end
    if ui.gatheringMap then
        ui.gatheringMap.frame:Hide()
    end
    if ui.linkWindow then
        ui.linkWindow.frame:Hide()
    end
    addon.GamepadLesson.close()
    if addon.WhisperWindow.frame then
        addon.WhisperWindow.frame:Hide()
    end
end

function Rehearsal:available()
    local core = self.real
    local roster = core:ready() and core.roster
    return roster and roster.members[core.character] ~= nil and core.settings ~= nil or false
end

--- Starts a rehearsal. Returns false when the guild is not loaded yet.
function Rehearsal:start(id)
    local case = Rehearsal.cases[id]
    if not case or not self:available() then
        return false
    end
    self.case = case
    self:reset(case.members)
    if case.group == "notices" then
        self.startedAt = self.startedAt + LEAD
        self:after(0, function()
            case.run(self)
        end)
    else
        case.run(self)
    end
    if not self.ticker then
        self.ticker = C_Timer.NewTicker(0.5, function()
            self:tick()
        end)
    end
    self:tick()
    return true
end

function Rehearsal:stop()
    if self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
    self:hide()
    self.case, self.steps = nil, {}
end

--- Runs `action` once, `seconds` after the start.
function Rehearsal:after(seconds, action)
    self.steps[#self.steps + 1] = { at = self.startedAt + seconds, action = action }
end

--- The same, `seconds` from now.
function Rehearsal:soon(seconds, action)
    self.steps[#self.steps + 1] = { at = self.core.platform:time() + seconds, action = action }
end

function Rehearsal:tick()
    local core = self.core
    -- The real guild may go away meanwhile (leaving it, a suspended version).
    if not self.case or addon.releaseBlocked or not self:available() then
        self:stop()
        if self.changed then
            self.changed()
        end
        return
    end
    local now, at = core.platform:time(), core.platform:serverTime()
    if not now or not at then
        return
    end
    local waiting = {}
    local due = self.steps
    self.steps = waiting
    for _, step in ipairs(due) do
        if now >= step.at then
            step.action()
        else
            waiting[#waiting + 1] = step
        end
    end
    -- A full page is not a reason to announce everything on it.
    if not self.quiet then
        core.groups.nextScan = 0
        core.groups:tick(now, false)
        core.competitions:prune(at, true)
        core.calendar:remind(at)
        core.calendar:remindReserves(at)
        core.recruiting:tick(now, false)
        core.lootNight:tick(now)
    end
    self.ui:combatEnded()
    self.ui:refreshFloating()
    if #self.steps > 0 or self.combat or self:visible() then
        self.quietSince = nil
    else
        self.quietSince = self.quietSince or now
    end
    self.over = self.quietSince ~= nil and now - self.quietSince >= PAUSE
    if self.changed then
        self.changed()
    end
end

--- Whether a notice or a floating window is on screen.
function Rehearsal:visible()
    local ui = self.ui
    if ui:noticesShown() or ui.lootDesk:shown() then
        return true
    end
    for _, frame in pairs({
        ui.pointer and ui.pointer.card,
        ui.dungeonWalk.card,
        ui.entrance.card and ui.entrance.card.frame,
        ui.raidElsewhere.card,
        ui.tourCard.frame,
        ui.dungeonShare.card and ui.dungeonShare.card.frame,
        ui.groupHud and ui.groupHud.card,
        ui.groupQuick and ui.groupQuick.card,
        ui.raceHud and ui.raceHud.card,
        ui.raceHud and ui.raceHud.overtaking,
        ui.recruitHud and ui.recruitHud.shown,
        ui.recruitHud and ui.recruitHud.card.frame,
        ui.recruitHud and ui.recruitHud.lineWindow and ui.recruitHud.lineWindow.frame,
        ui.gatheringMap and ui.gatheringMap.frame,
        ui.gearBeside and ui.gearBeside.panel,
        ui.rollHint and ui.rollHint.panel,
        ui.linkWindow and ui.linkWindow.frame,
        addon.WhisperWindow.frame,
        addon.GamepadLesson.shown and addon.GamepadLesson.shown.shade,
        addon.GamepadWheel.frame,
        ui.wishCard and ui.wishCard.toast,
        ui.wishCard and ui.wishCard.chooser,
        self.suspended,
        self.withoutData,
    }) do
        if frame:IsShown() then
            return true
        end
    end
    return false
end

--- What the rehearsal has shown, for the strip at its end.
function Rehearsal:status()
    local L = addon.L
    return self.message or L.rehearsalShown[self.shown] or L.rehearsalSilent
end
