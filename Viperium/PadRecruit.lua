local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Mouse, Parts, Pad = addon.RecruitView, addon.PadParts, addon.PadForm
local Looks, Numbers, Wire = addon.RecruitLooks, addon.RecruitNumbers, addon.RecruitWire
local colors, display, words, texts = Theme.colors, Widgets.display, L.padRecruit, L.recruit
local ui = Mouse.ui

-- Reclutamento with the joystick: the campaign with who takes part, the zones, who
-- answered, the numbers, the texts and who changed them are lists with their sheet
-- (PadList.lua), turned by LT and RT. The texts are written in a form (PadForm.lua).
-- What each player may see and do is of RecruitView.lua.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadRecruit = View

-- The last words of a conversation that the sheet shows.
local LINES = 6

local function subject()
    return { file = addon.Art.picture("GuildFire") }
end

function View.new(core, frame, heading, hud)
    local pane = Parts.pane(frame, heading)
    local self = setmetatable({
        core = core,
        frame = frame,
        pane = pane,
        hud = hud,
        signed = true,
        listed = "campaign",
        draft = {},
        does = {},
        looks = {},
    }, View)
    self.board = CreateFrame("Frame", nil, pane)
    self.board:SetAllPoints()
    self.list = addon.PadList.new(core, self.board, function(key)
        self.listed = key
        self:refresh()
    end)
    self.status = Parts.line(self.board, "padNote", colors.goldTitle)
    self.status:SetPoint("BOTTOMLEFT", 0, 4)
    self.formPane = CreateFrame("Frame", nil, pane)
    self.formPane:SetAllPoints()
    self.form = Pad.new(core, self.formPane, frame, heading)
    self.fields = {}
    for _, key in ipairs(Wire.keys) do
        if key ~= "w" then
            self.fields[key] = Pad.field(
                self.formPane,
                { limit = Wire.maxText, title = texts.registerNames[key] },
                function()
                    self:typed(key)
                end
            )
        end
    end
    return self
end

-- A control of «Altro» that does a step of the campaign or of the chosen contact.
function View:action(key, run)
    self.does[key] = self.does[key] or Parts.hidden(self.pane, run)
    return self.does[key]
end

-- The campaign ------------------------------------------------------------------------

local function stepOf(self, step)
    return step and {
        step[2],
        function()
            self:step(step[1])
        end,
    } or nil
end

-- What X does never takes back: to leave is in «Altro».
local leaving = { leave = true, stop = true }

local function stateEntry(self)
    local state, about, first = self:campaignState()
    -- Alone the other step begins a campaign for the whole guild: also in «Altro».
    local primary = first and not leaving[first[1]] and first or nil
    return {
        key = "state",
        extra = true,
        name = state,
        text = about,
        color = self.core.recruiting:active() and colors.successText or nil,
        icon = "announcements",
        primary = stepOf(self, primary),
        sheet = function()
            local facts, service = nil, self.core.recruiting
            if service:session() then
                local totals = service:totals(service:session())
                facts = {}
                for index, count in ipairs({ totals.sent, totals.replies, totals.invited, totals.entered }) do
                    facts[index] = { texts.tiles[index], tostring(count) }
                end
            end
            return { title = state, subject = subject(), note = about, facts = facts }
        end,
    }
end

local function personEntry(self, entry)
    local service, person, member = self.core.recruiting, entry.person, entry.member
    local name = Widgets.memberName(member)
    local color, send = Theme.classColor(member.classID), person.sends[1]
    local role = person.recruiter and texts.isRecruiter or texts.isHelper
    local aside = person.away and texts.away or person.idle and texts.idle or nil
    local place = person.map ~= 0 and display(service:zoneName(person.map)) or texts.nowhere
    local last = send and Mouse.ago(send.at, entry.at) or texts.never
    local replies = 0
    for _, count in ipairs(person.replies) do
        replies = replies + count
    end
    return {
        name = entry.guid == self.core.character and texts.you:format(name) or name,
        color = color,
        classID = member.classID,
        online = true,
        text = addon.joined(role, aside, place),
        value = send and last or nil,
        sheet = function()
            return {
                title = name,
                color = color,
                text = addon.joined(role, aside),
                subject = subject(),
                facts = {
                    { words.place, place },
                    { words.last, last },
                    { words.sent, tostring(person.sent) },
                    { words.answers, tostring(replies) },
                    person.recruiter and { texts.columns.invited, tostring(person.invited) } or nil,
                    person.recruiter and { texts.columns.entered, tostring(person.entered) } or nil,
                },
            }
        end,
    }
end

local function zoneEntry(_, zone)
    local people = texts.zonePeople[math.min(3, zone.count + 1)]:format(zone.count)
    local wait = zone.left and texts.zoneWait:format(Looks.clock(zone.left)) or texts.zoneReady
    return {
        name = zone.name,
        text = people,
        value = wait,
        icon = "activities",
        sheet = function()
            return {
                title = zone.name,
                subject = { map = zone.map, icon = "announcements" },
                facts = { { words.people, people }, { words.wait, zone.left and wait or words.free } },
            }
        end,
    }
end

-- Who takes part after the state of the campaign, and the zones in a list of their own.
local function peopleLists(self)
    local people, zones = {}, {}
    local list = people
    if self.core.recruiting.joined then
        for _, row in ipairs(self:peopleRows()) do
            if row.heading then
                list = zones
            else
                list[#list + 1] = row
            end
        end
    end
    return people, zones
end

-- Who answered --------------------------------------------------------------------------

local function speaker(self, contact, entry)
    if entry.by == self.core.character then
        return texts.talkYou
    end
    return entry.by and self.core.recruiting:memberName(entry.by) or display(contact.name)
end

local function talkOf(self, contact, at)
    if not ui.readable(contact) then
        return self.core.recruiting:quote(contact)
    end
    local lines = {}
    for index = math.max(1, #contact.lines - LINES + 1), #contact.lines do
        local entry = contact.lines[index]
        lines[#lines + 1] = Theme.colored(
            speaker(self, contact, entry) .. " · " .. addon.CalendarWords.shortMoment(entry.at, at),
            colors.goldTitle
        ) .. "\n" .. display(entry.text)
    end
    return table.concat(lines, "\n")
end

-- Does one step with a contact.
function View:contactStep(step, contact)
    local hud, service = self.hud(), self.core.recruiting
    if step == "invite" then
        hud:invite(contact)
    else
        self:say(service[step](service, contact))
    end
    hud:tick()
end

-- The step X does, the one A does and the others: to write comes before to invite,
-- since the line that invites is copied with the keyboard.
local function sorted(steps)
    local gold, open, rest = steps[#steps], nil, {}
    for _, step in ipairs(steps) do
        gold = step == "write" and step or gold
    end
    for _, step in ipairs(steps) do
        if step == "invite" and gold ~= step then
            open = step
        elseif step ~= gold then
            rest[#rest + 1] = step
        end
    end
    return gold, open, rest
end

local function contactEntry(self, entry)
    local service, contact, at = self.core.recruiting, entry.contact, entry.at
    local place = service:groupOf(contact, at)
    local gold, open, rest = sorted(ui.stepsOf(service, contact, place))
    local name, color = display(contact.name), Theme.classColor(service:classOf(contact))
    local mine = contact.by == self.core.character
    local zone = display(service:zoneName(contact.map))
    local state = place == "closed"
            and (contact.state == "written" and texts.silent or texts.states[contact.state])
        or mine and texts.states[contact.state]
        or contact.by and texts.handedTo:format(service:memberName(contact.by))
        or words.groups[place]
    local from = contact.from == self.core.character and texts.wroteToYou or service:memberName(contact.from)
    return {
        contact = contact,
        rest = rest,
        name = name,
        color = color,
        classID = service:classOf(contact),
        online = place ~= "closed",
        text = service:quote(contact),
        value = words.groups[place],
        primary = gold and {
            texts[gold],
            function()
                self:contactStep(gold, contact)
            end,
        } or nil,
        verb = open and texts[open] or nil,
        open = open and function()
            self:contactStep(open, contact)
        end or nil,
        sheet = function()
            return {
                title = name,
                color = color,
                text = state,
                subject = subject(),
                note = talkOf(self, contact, at),
                facts = {
                    {
                        words.wrote,
                        addon.joined(words.to:format(from), Mouse.ago(contact.at, at)),
                    },
                    { words.place, zone },
                },
            }
        end,
    }
end

-- The numbers ---------------------------------------------------------------------------

local function counted(rows)
    local result = {}
    for index, row in ipairs(rows) do
        result[index] = { row.name, tostring(row.count) }
    end
    return result
end

--- What a campaign gave, on now or over, as the entries of a list.
function View.numbersOf(core, campaign)
    local service = core.recruiting
    if not campaign then
        return {}
    end
    local totals, entries = service:totals(campaign), {}
    local function add(key, name, value, facts, note)
        entries[#entries + 1] = {
            key = key,
            name = name,
            value = value,
            icon = "competitions",
            sheet = function()
                return {
                    title = name,
                    subject = subject(),
                    note = note,
                    facts = facts,
                }
            end,
        }
    end
    local versions, zones = {}, {}
    for version, count in ipairs(totals.versions) do
        if count > 0 or service:entry(tostring(version)).text ~= "" then
            versions[#versions + 1] = { name = texts.registerNames[tostring(version)], count = count }
        end
    end
    for index, zone in ipairs(totals.zones) do
        zones[index] = { name = display(service:zoneName(zone.map)), count = zone.sent }
    end
    add("brief", words.brief, nil, {
        { texts.tiles[1], tostring(totals.sent) },
        { texts.tiles[2], addon.joined(tostring(totals.replies), Numbers.rate(totals.replies, totals.sent)) },
        { texts.tiles[3], tostring(totals.invited) },
        {
            texts.tiles[4],
            addon.joined(
                tostring(totals.entered),
                totals.stayed and texts.tileStayed:format(totals.stayed) or nil
            ),
        },
    })
    add("texts", texts.byText, tostring(totals.replies), counted(versions))
    add("outcomes", texts.byOutcome, nil, counted(Numbers.outcomeRows(service:outcomes(campaign), totals)))
    add("zones", texts.byZone, tostring(totals.sent), counted(zones), not zones[1] and texts.noZones or nil)
    return entries
end

-- The texts -----------------------------------------------------------------------------

--- What a key would be when saved now.
function View:value(key)
    return self.draft[key] or self.core.recruiting:entry(key).text
end

function View:typed(key)
    local text = (self.fields[key]:GetText() or ""):gsub("%s*[\r\n]+%s*", " ")
    self.draft[key] = text ~= self.core.recruiting:entry(key).text and text or nil
    self:refresh()
end

function View:compose(key)
    self.draft, self.composing, self.message = {}, true, nil
    for name, field in pairs(self.fields) do
        field:SetText(self.core.recruiting:entry(name).text)
    end
    self:refresh()
    self.form:begin(key == "w" and "city" or key)
end

function View:close()
    self.composing, self.draft = nil, {}
    self:refresh()
end

local function textEntry(self, key)
    local service = self.core.recruiting
    local text, name = service:entry(key).text, texts.registerNames[key]
    local shown = display(text)
    if key == "w" then
        local waits = Wire.waits(text)
        shown = texts.registerWaits:format(waits.city, waits.other)
    end
    return {
        key = "text:" .. key,
        name = name,
        text = shown ~= "" and shown or words.empty,
        icon = key == "w" and "calendar" or "announcements",
        primary = {
            words.edit,
            function()
                self:compose(key)
            end,
        },
        sheet = function()
            local session = service:session()
            local replies = key:find("%d") and session and service:totals(session).versions[tonumber(key)]
            return {
                title = name,
                subject = subject(),
                note = shown ~= "" and shown or words.empty,
                facts = {
                    key ~= "w" and { texts.lengthTitle, texts.length:format(service:length(text)) } or nil,
                    replies and { words.answers, tostring(replies) } or nil,
                },
            }
        end,
    }
end

local function waitRow(self, which, leads)
    local waits = Wire.waits(self:value("w"))
    local function set(minutes)
        local now = Wire.waits(self:value("w"))
        now[which] = math.max(1, math.min(60, minutes))
        local text = now.city .. "." .. now.other
        self.draft.w = text ~= self.core.recruiting:entry("w").text and text or nil
        self:refresh()
    end
    local values = {}
    for index, minutes in ipairs({ 1, 3, 5, 10, 15, 20, 30, 45, 60 }) do
        values[index] = { minutes, texts.minutes:format(minutes) }
    end
    return {
        key = which,
        name = texts[which],
        value = texts.minutes:format(waits[which]),
        off = not leads and texts.textsWho or nil,
        turn = function(step)
            set(Wire.waits(self:value("w"))[which] + step)
        end,
        choices = Pad.list(values, function()
            return Wire.waits(self:value("w"))[which]
        end, set),
        about = texts.waits .. ".",
    }
end

function View:drawForm()
    local leads = self.core.policy:displayAdjusts()
    local rows = {
        { title = texts.waits },
        waitRow(self, "city", leads),
        waitRow(self, "other", leads),
        { title = texts.tabs.texts },
    }
    local titles =
        { h = texts.handover, g = texts.guildNote, b = texts.welcomeGuild, d = texts.welcomeWhisper }
    for _, key in ipairs(Wire.keys) do
        if key ~= "w" then
            local size = self.core.recruiting:length(addon.trim(self:value(key)))
            local about = {
                display(self:value(key)),
                texts.length:format(size),
                titles[key],
            }
            if about[1] == "" then
                table.remove(about, 1)
            end
            rows[#rows + 1] = {
                key = key,
                name = texts.registerNames[key],
                field = self.fields[key],
                color = size > Wire.maxText and colors.dangerText or nil,
                about = table.concat(about, "\n"),
            }
        end
    end
    self.form:draw({
        title = words.textsTitle,
        text = texts.textsWho,
        subject = subject(),
        rows = rows,
        summary = { title = texts.textsAbout, text = texts.placeholders .. "." },
        answer = self.message,
        gold = {
            texts.save,
            function()
                local status = self.core.recruiting:save(self.draft)
                if status == "recruitSaved" or status == "recruitUnchanged" then
                    self.composing, self.draft = nil, {}
                end
                self:say(status)
            end,
            next(self.draft) == nil and L.why.unchanged or nil,
        },
    })
end

-- Who changed them ------------------------------------------------------------------------

local function changeEntry(self, entry)
    local member = self.core.roster and self.core.roster.members[entry.actor]
    local name = member and Widgets.memberName(member) or texts.gone
    local when = addon.CalendarWords.shortMoment(entry.at, self.core.platform:serverTime())
    local after = entry.after == "" and texts.registerRemoved or ui.changed(entry, entry.after)
    return {
        name = texts.registerNames[entry.key],
        text = addon.joined(name, when),
        classID = member and member.classID,
        color = colors.text,
        icon = not member and "members" or nil,
        sheet = function()
            return {
                title = texts.registerNames[entry.key],
                text = addon.joined(name, when),
                subject = subject(),
                note = Theme.colored(words.now, colors.goldTitle) .. "\n" .. after .. "\n" .. Theme.colored(
                    words.before,
                    colors.goldTitle
                ) .. "\n" .. (entry.before == "" and texts.registerAdded or ui.changed(
                    entry,
                    entry.before
                )),
            }
        end,
    }
end

-- The look of the button ------------------------------------------------------------------

-- The button as it would be, in the sheet of its look.
function View:showLook(style)
    local front = self.list.sheet.front
    for name, look in pairs(self.looks) do
        look:SetShown(name == style)
    end
    if not style then
        return
    end
    local look = self.looks[style]
    if not look then
        local nothing = { send = function() end, leave = function() end, tune = function() end }
        look = Looks[style](front, nothing)
        for _, part in ipairs({ look, look.handle, look.send, look.leave, look.tune }) do
            part:EnableMouse(false)
        end
        self.looks[style] = look
    end
    look:show(self:sampleLook())
    look:ClearAllPoints()
    look:SetScale(addon.GamepadStage.zoom)
    look:SetPoint("CENTER", 0, -30)
    look:Show()
end

local function drawLooks(self)
    local hud, entries = self.hud(), {}
    local alone = hud.choosing == "alone"
    local caption = (alone or not self.core.recruiting.campaign) and texts.begin or texts.join
    for index, style in ipairs(addon.Recruiting.styles) do
        entries[index] = {
            key = style,
            name = texts.styles[style],
            text = words.styles[style],
            icon = "announcements",
            primary = {
                caption,
                function()
                    hud:setStyle(style)
                    hud:join(alone)
                    self:refresh()
                end,
            },
            sheet = function()
                self:showLook(style)
                return {
                    title = texts.styles[style],
                    subject = subject(),
                    note = words.styles[style],
                }
            end,
        }
    end
    self.list:set({ { "look", words.lists.look } }, "look", entries)
end

-- The page ----------------------------------------------------------------------------------

-- The lists of this player now: { key, name, count }, and the entries of the one shown.
local function drawLists(self)
    local core, service = self.core, self.core.recruiting
    local at = core.platform:serverTime() or 0
    local people, zones = peopleLists(self)
    local has = {}
    for _, key in ipairs(ui.screens(self)) do
        has[key] = true
    end
    local contacts = has.contacts and ui.contactRows(service, at) or {}
    local names = { { "campaign", words.lists.campaign, #people > 0 and #people or nil } }
    local function name(key, shown, count)
        names[#names + 1] = shown and { key, words.lists[key], count } or nil
    end
    name("zones", service.joined, #zones)
    name("contacts", has.contacts, #service:lists().waiting + #service:lists().running)
    name("numbers", has.numbers)
    name("texts", has.texts)
    name("changes", has.changes)
    local found
    for _, entry in ipairs(names) do
        found = found or entry[1] == self.listed
    end
    self.listed = found and self.listed or "campaign"
    local entries, message = {}, nil
    local function add(key, make)
        entries[#entries + 1] = { key = key, make = make }
    end
    if self.listed == "campaign" then
        entries[1] = stateEntry(self)
        for _, entry in ipairs(people) do
            add(entry.guid, function()
                return personEntry(self, entry)
            end)
        end
    elseif self.listed == "zones" then
        for _, zone in ipairs(zones) do
            add(zone.map, function()
                return zoneEntry(self, zone)
            end)
        end
    elseif self.listed == "contacts" then
        for _, entry in ipairs(contacts) do
            if entry.contact then
                add("contact:" .. entry.contact.name, function()
                    return contactEntry(self, entry)
                end)
            end
        end
        message = texts.noContacts
    elseif self.listed == "numbers" then
        entries = View.numbersOf(self.core, self.core.recruiting:session())
    elseif self.listed == "texts" then
        for index, key in ipairs(Wire.keys) do
            entries[index] = textEntry(self, key)
        end
    else
        for index, entry in ipairs(service:register()) do
            add(index, function()
                return changeEntry(self, entry)
            end)
        end
        message = texts.registerNone
    end
    self.list:set(names, self.listed, entries, not entries[1] and message or nil)
end

function View:refresh()
    local core, hud = self.core, self.hud()
    if not core:ready() then
        return
    end
    local now = core.platform:time() or 0
    if self.message and now >= (self.messageUntil or 0) then
        self.message = nil
    end
    self.choosing = hud ~= nil and hud.choosing ~= nil and not core.recruiting:active()
    self.composing = self.composing and core.policy:displayDirects() or nil
    self.board:SetShown(not self.composing)
    self.formPane:SetShown(self.composing == true)
    if not self.choosing then
        self:showLook(nil)
    end
    if self.composing then
        self:drawForm()
    elseif self.choosing then
        drawLooks(self)
    else
        drawLists(self)
    end
    Theme.setText(self.status, self.message or "")
    local told = self.composing and "form" or self.choosing and "look" or "lists"
    if self.told ~= told then
        self.told = told
        if self.onTab then
            self.onTab()
        end
    end
end

--- What «Altro» offers: the steps of the campaign, or those of the chosen contact.
function View:more()
    local more = {}
    if self.composing or self.choosing then
        return more
    end
    local entry = self.list.shown
    if self.listed == "contacts" then
        for _, step in ipairs(entry and entry.rest or {}) do
            more[#more + 1] = {
                texts[ui.stepNames[step] or step],
                self:action("contact:" .. step, function()
                    local shown = self.list.shown
                    if shown and shown.contact then
                        self:contactStep(step, shown.contact)
                    end
                end),
                own = true,
            }
        end
    end
    local _, _, first, second = self:campaignState()
    for _, step in ipairs({ first or false, second or false }) do
        if step then
            more[#more + 1] = {
                step[2],
                self:action(step[1], function()
                    self:step(step[1])
                end),
            }
        end
    end
    return more
end

--- The crumbs: B gives up the texts, or the choice of the look.
function View:shellPath()
    if not self.composing and not self.choosing then
        return nil
    end
    return {
        {
            text = texts.title,
            open = function()
                if self.composing then
                    self:close()
                else
                    self.hud().choosing = nil
                    self:refresh()
                end
            end,
        },
        { text = self.composing and words.textsTitle or words.lists.look },
    }
end
