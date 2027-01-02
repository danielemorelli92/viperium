local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Mouse, Board, Parts = addon.GuildBoardView, addon.GuildBoard, addon.PadParts
local display, memberName = Widgets.display, Widgets.memberName

-- Gilda › Quadro with the joystick: one column of it at a time, turned by LT and
-- RT, with its details in the sheet. What is counted and its words are those of
-- GuildBoard and of the page of the mouse.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadBoard = View

local lists = { "brief", "watch", "gear", "under", "help", "roles", "crafts", "moves" }
local roles = { "TANK", "HEALER", "DAMAGER" }
-- Looks at the names and the levels that the client has not loaded yet.
local looks = 6

-- The name of an item; what the client has not loaded is asked for once and
-- comes with a later look.
function View:itemName(id)
    local platform = self.core.platform
    local name = addon.NameCatalog.itemName(platform, id)
    if not name then
        self.waiting = true
        local items = platform.api.C_Item
        if items and not self.asked[id] then
            self.asked[id] = true
            platform:read(items.RequestLoadItemDataByID, id)
        end
    end
    return name and display(name) or "…"
end

local function person(member)
    return {
        key = member.guid,
        name = memberName(member),
        color = Theme.classColor(member.classID),
        classID = member.classID,
        online = member.presence == "memberStatusOnline",
        verb = L.padBoard.open,
    }
end

-- The entry of a member, with what its sheet says.
function View:memberEntry(member, text, value, tell)
    local entry = person(member)
    entry.text, entry.value = text, value
    entry.open = function()
        self.go.member(member.guid)
    end
    entry.sheet = function()
        local sheet = tell()
        sheet.title, sheet.color, sheet.text = entry.name, entry.color, sheet.text or text
        return sheet
    end
    return entry
end

local function pieces(count)
    return L.boardPieces[count == 1 and 1 or 2]:format(count)
end

-- What is counted ---------------------------------------------------------------

local read = {}

function read.brief(_, data)
    local entries = {}
    for index, row in ipairs(Mouse.numbers(data)) do
        entries[index] = {
            key = "number:" .. index,
            name = row[2]:gsub("^%l", string.upper),
            text = row[3],
            value = row[1],
            icon = ({ "members", "dungeon", "calendar", "crafting" })[index],
            sheet = function()
                return {
                    title = row[1],
                    text = row[2],
                    subject = { file = addon.Art.picture("GuildFire") },
                    note = row[3],
                }
            end,
        }
    end
    return entries
end

function read.watch(self, data)
    local entries = {}
    for index, watched in ipairs(data.watch) do
        local name, note = self:watched(watched)
        if watched.member then
            entries[index] = self:memberEntry(watched.member, note, nil, function()
                return { note = note }
            end)
            entries[index].key = watched.key .. watched.member.guid
        else
            entries[index] = {
                key = watched.key,
                name = name,
                text = note,
                icon = watched.key == "orders" and "crafting" or "dungeon",
                open = function()
                    self:openWatch(watched)
                end,
                sheet = function()
                    return {
                        title = name,
                        note = note,
                        subject = watched.raid and addon.Art.dungeonSubject(watched.raid) or nil,
                    }
                end,
            }
        end
    end
    return entries, L.boardQuiet
end

-- The pieces a member still misses: the one of the list, where it comes from and
-- what stands in its place.
function View:gapRows(entry)
    local rows = {}
    for index, gap in ipairs(entry.gaps) do
        local where = addon.GearRoad.where(self.core, gap.id)
        where.id = gap.id
        local from = where.dungeon and addon.WishParts.place(self.core, where)
            or addon.WishParts.source(self.core, where)
        local own = gap.own and L.padBoard.own:format(self:itemName(gap.own)) or L.padBoard.empty
        rows[index] = {
            gap.id,
            self:itemName(gap.id),
            from and from ~= "" and from .. " · " .. own or own,
            Theme.qualityColor(Theme.itemQuality(gap.id)),
        }
    end
    return rows
end

function read.gear(self, data)
    local entries, words = {}, L.padBoard
    local now = self.core.platform:serverTime()
    for index, row in ipairs(data.gear.rows) do
        local role = L.combatRoles[row.role] or ""
        entries[index] = self:memberEntry(row.member, role, pieces(row.need), function()
            return {
                facts = {
                    { words.need, tostring(row.need) },
                    { words.percent, L.goalsShare:format(row.percent) },
                    { words.seen, addon.RecruitView.ago(row.at, now or row.at) },
                },
                parts = row.gaps[1] and { { words.missing, self:gapRows(row) } } or nil,
            }
        end)
    end
    local unknown = addon.GuildGearView.unmeasured(data.gear.unknown)
    if unknown ~= "" then
        entries[#entries + 1] = {
            key = "unknown",
            extra = true,
            name = words.unknown,
            text = L.boardGearHint:format(#data.gear.rows, data.gear.total),
            icon = "members",
            sheet = function()
                return { title = words.unknown, note = unknown }
            end,
        }
    end
    return entries, data.gear.total == 0 and L.boardGearNone or L.boardGearHint:format(0, data.gear.total)
end

function read.under(self, data)
    local entries, words = {}, L.padBoard
    for index, row in ipairs(data.under) do
        entries[index] = self:memberEntry(
            row.member,
            L.letters.level:format(row.level),
            pieces(row.need),
            function()
                return {
                    facts = {
                        { words.holes, tostring(row.empty) },
                        { words.old, tostring(row.old) },
                        row.taken and { words.taken, tostring(row.taken) } or nil,
                    },
                    note = L.boardUnderHint,
                }
            end
        )
    end
    return entries, L.boardUnderNone
end

function read.help(self, data)
    local entries = {}
    local plan = self.core.calendar:canCreate("dungeon", self.core.character, true)
    for index, row in ipairs(data.help) do
        local dungeon = row.kind == "dungeon"
        local name = dungeon and display(addon.DungeonCatalogue.name(self.core.platform, row.key) or "")
            or L.worldGearProfessions[row.key]
            or L.professionNames[row.key]
            or ""
        local text = pieces(#row.pieces) .. " " .. L.boardFor[row.members == 1 and 1 or 2]:format(row.members)
        entries[index] = {
            key = row.kind .. row.key,
            name = name,
            text = text,
            icon = dungeon and "dungeon" or "crafting",
            verb = dungeon and L.boardPlan or L.boardArtisans,
            open = (plan or not dungeon) and function()
                if dungeon then
                    self.go.dungeon(row.key)
                else
                    self.go.crafting()
                end
            end or nil,
            sheet = function()
                local wanted = {}
                for at, piece in ipairs(row.pieces) do
                    wanted[at] = {
                        piece.id,
                        self:itemName(piece.id),
                        memberName(piece.member),
                        Theme.qualityColor(Theme.itemQuality(piece.id)),
                    }
                end
                return {
                    title = name,
                    text = text,
                    subject = dungeon and addon.Art.dungeonSubject(row.key)
                        or { file = addon.Art.professionPicture(row.key) },
                    parts = { { L.padBoard.pieces, wanted } },
                }
            end,
        }
    end
    return entries, L.boardHelpHint
end

function read.roles(_, data)
    local entries = {}
    for index, band in ipairs(data.roles) do
        local counts, facts = {}, {}
        for at, role in ipairs(roles) do
            counts[at] = L.boardRoleHeads[at + 1] .. " " .. band[role]
            facts[at] = { L.boardRoleHeads[at + 1], tostring(band[role]) }
        end
        local name = L.padBoard.people:format(Mouse.levels(band))
        entries[index] = {
            key = "band:" .. index,
            name = name,
            text = table.concat(counts, " · "),
            icon = "members",
            sheet = function()
                return { title = name, text = L.boardRoles, facts = facts }
            end,
        }
    end
    return entries
end

function read.crafts(self, data)
    local entries = {}
    for index, craft in ipairs(data.crafts) do
        local name, text = L.professionNames[craft.id], Mouse.crafters(craft)
        entries[index] = {
            key = "craft:" .. craft.id,
            name = name,
            text = text,
            icon = "crafting",
            verb = craft.member and L.padBoard.open or nil,
            open = function()
                self:openCraft(craft)
            end,
            sheet = function()
                return {
                    title = name,
                    text = text,
                    subject = { file = addon.Art.professionPicture(craft.id) },
                }
            end,
        }
    end
    return entries
end

-- Who came and who left, then what is known of the count.
function read.moves(self, data)
    local entries, moves = {}, data.moves
    local at = self.core.platform:serverTime()
    for _, key in ipairs(moves and { "came", "left" } or {}) do
        for _, row in ipairs(moves[key]) do
            local left = key == "left"
            local text, name = self:moveText(row, left, at), memberName({ target = row.name })
            local member = self.core.roster.members[row.guid]
            entries[#entries + 1] = {
                key = key .. row.guid .. row.to,
                name = name,
                color = Theme.classColor(row.class),
                classID = row.class or 0,
                online = member and member.presence == "memberStatusOnline" or nil,
                text = text,
                verb = member and L.padBoard.open or nil,
                open = member and function()
                    self.go.member(row.guid)
                end or nil,
                sheet = function()
                    return {
                        title = name,
                        color = Theme.classColor(row.class),
                        text = text,
                        note = Mouse.movesText(moves, at),
                    }
                end,
            }
        end
    end
    return entries, moves and Mouse.movesText(moves, at) or L.boardMoves.none
end

-- The page ------------------------------------------------------------------------

--- What «Altro» offers: the other days and, to who leads, the campaigns.
function View:more()
    if self.screen == "recruiting" then
        return self.recruit:more()
    end
    if not self.signed then
        return {}
    end
    local more = {}
    for _, days in ipairs({ 7, 30 }) do
        more[#more + 1] = {
            L.padBoard.last:format(days),
            self.periods[days],
            checked = function()
                return self.days == days
            end,
        }
    end
    if self.core.policy:displayDirects() then
        more[#more + 1] = { L.recruiting, self.campaigns }
    end
    return more
end

--- The path in the bar: B goes back from the campaigns to the board.
function View:shellPath()
    if self.screen ~= "recruiting" then
        return nil
    end
    return {
        {
            text = L.padBoard.title,
            open = function()
                self:show("guild")
            end,
        },
        unpack(self.recruit and self.recruit:path() or { { text = L.recruiting } }),
    }
end

function View:show(screen)
    self.screen = screen
    self:draw()
    if self.onTab then
        self.onTab()
    end
end

function View:draw()
    local core = self.core
    local at = core:verified() and core.platform:serverTime()
    if not at or not core.policy:displayModerates() then
        return
    end
    local recruiting = self.screen == "recruiting" and core.policy:displayDirects()
    self.screen = recruiting and "recruiting" or "guild"
    self.list.pane:SetShown(not recruiting)
    self.recruitPlace:SetShown(recruiting)
    self.readAt = core.platform:time()
    if recruiting then
        self.recruit = self.recruit
            or addon.PadRecruitBoard.new(core, self.recruitPlace, function()
                if self.onTab then
                    self.onTab()
                end
            end)
        self.recruit:refresh()
        self.looks = nil
        return
    end
    self.board:request()
    local data = self.board:read(at, self.days)
    self.data = data
    self:fill()
end

-- The list shown, from what was read last.
function View:fill()
    local data, names = self.data, {}
    self.waiting = data.pending
    local counted = { watch = #data.watch, gear = #data.gear.rows, under = #data.under, help = #data.help }
    for _, key in ipairs(lists) do
        names[#names + 1] = { key, L.padBoard.lists[key], counted[key] }
    end
    local entries, none = read[self.listed](self, data)
    self.list:set(names, self.listed, entries, not entries[1] and none or nil)
    local now = self.core.platform:time()
    self.looks = self.waiting and now and (self.looks or looks) - 1 or nil
    self.looks = self.looks and self.looks > 0 and self.looks or nil
    self.lookAt = now and now + 1
end

function View.new(core, frame, heading, go)
    local pane = Parts.pane(frame, heading)
    local self =
        setmetatable({ core = core, pane = pane, go = go, days = 7, listed = "brief", asked = {} }, View)
    self.board, self.signed = Board.new(core), true
    self.list = addon.PadList.new(core, pane, function(key)
        self.listed, self.looks = key, nil
        self:fill()
    end)
    self.periods = {}
    for _, days in ipairs({ 7, 30 }) do
        self.periods[days] = Parts.hidden(pane, function()
            self.days = days
            self:draw()
        end)
    end
    self.campaigns = Parts.hidden(pane, function()
        self:show("recruiting")
    end)
    self.recruitPlace = CreateFrame("Frame", nil, pane)
    self.recruitPlace:SetAllPoints()
    self.recruitPlace:Hide()
    pane:SetScript("OnHide", function()
        self.readAt = nil
    end)
    pane:SetScript("OnUpdate", function()
        local now = core.platform:time()
        if now and self.looks and now >= self.lookAt then
            self:draw()
        elseif now and self.board.squad and now >= (self.nextRead or 0) then
            self.nextRead = now + 0.1
            if addon.Squads.of(core):advance(self.board.squad, now) then
                self:draw()
            end
        end
    end)
    return self
end
