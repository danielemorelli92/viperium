local _, addon = ...
-- Dungeon › Accessi da sbloccare, the column of the guild: who is at the same step as
-- the player, who at another one and who has the key. What each one says of itself is
-- EntryShare.lua; here it is counted, put in words and drawn.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, texts = Theme.colors, L.accessGuild
local Share = addon.EntryShare
local Side = {}
Side.__index = Side
addon.AccessGuild = Side

-- The level from which each key serves.
Side.fromLevel = { dalaran = 28, ubrs = 55, scholomance = 55, onyxia = 60, barrow = 60 }

local inset, headHeight, rowHeight, buttonHeight = 14, 26, 24, 34
local dotSize, gap = 10, 14
-- Names of each list before "e altri".
local limits = { here = 5, others = 5, owners = 6 }

-- In words -----------------------------------------------------------------------

local function kind(key)
    return Share.personal.onyxiasLair == key and "amulet" or "key"
end

--- Who in the guild has the key, for its card; nil when nobody has said it. The second
--- value tells whether somebody has it.
function Side.count(company, key)
    if not company or not company.known then
        return nil
    end
    local owners = #company.owners
    return owners > 0 and texts.count[kind(key)]:format(owners) or texts.nobody[kind(key)], owners > 0
end

function Side.ownersTitle(key)
    return texts.owners[kind(key)]
end

--- How many others are at a step, nil when nobody is.
function Side.people(company, step)
    local many = company and company.steps[step]
    return many and Widgets.counted(texts.here, many) or nil
end

--- When a member was last seen, in two words.
function Side.seen(member)
    local age = member.lastOnline
    if member.presence == "memberStatusOnline" then
        return texts.online
    elseif not age then
        return member.presence == "memberStatusMobile" and L.memberStatusMobile or ""
    elseif age.unit == "recent" then
        return texts.seen.recent
    end
    return Widgets.counted(texts.seen[age.unit], age.value)
end

-- Together ------------------------------------------------------------------------

--- The group search for the step of a key where the player is: { dungeon, quest = { id,
--- name } }, nil when the step is not done with others or has nothing to choose yet.
--- The quest only while it is in the journal.
function Side.search(core, key, step)
    local route
    if key == "onyxia" then
        local platform = core.platform
        local faction = platform:read(platform.api.UnitFactionGroup, "player")
        route = addon.RewardAccessData.routes[faction]
    else
        route = addon.RewardKeys.routes[key].steps
    end
    local found = route and route[step]
    if not found then
        return nil
    end
    local quest
    for _, known in ipairs(addon.NameCatalog.quests(core.platform) or {}) do
        for _, id in ipairs(found.quests or { found.id or found.ready }) do
            quest = quest or known.id == id and { id = id, name = known.name } or nil
        end
    end
    return (found.dungeon or quest) and { dungeon = found.dungeon, quest = quest } or nil
end

-- The column ----------------------------------------------------------------------

--- go = { member(guid), search = { can(search), open(search) } }, each of them
--- optional.
function Side.new(parent, go)
    local frame = CreateFrame("Frame", nil, parent)
    local self = setmetatable({ frame = frame, go = go, rows = {} }, Side)
    self.title = Theme.text(frame, "panel", colors.goldTitle)
    self.title:SetPoint("TOPLEFT")
    self.title:SetText(texts.title)
    local box = CreateFrame("Frame", nil, frame)
    self.box = box
    Theme.roundBox(box, colors.surface, colors.gold)
    self.heads = {
        here = Theme.textLine(box, "body", colors.text),
        others = Theme.textLine(frame, "body", colors.goldTitle),
        owners = Theme.textLine(frame, "body", colors.goldTitle),
    }
    self.heads.here:SetText(texts.same)
    self.heads.others:SetText(texts.others)
    self.total = Theme.textLine(frame, "body", colors.successText, true)
    self.mores = {
        here = Theme.textLine(box, "meta", colors.muted),
        others = Theme.textLine(frame, "meta", colors.muted),
        owners = Theme.textLine(frame, "meta", colors.muted),
    }
    self.find = Theme.actionButton(box, "primary", texts.find, 160, function()
        if self.searched then
            self.go.search.open(self.searched)
        end
    end, buttonHeight)
    self.note = Theme.text(frame, "meta", colors.muted)
    self.note:SetWordWrap(true)
    self.note:SetText(texts.note)
    return self
end

-- A member: whether it is in the game, its name and what the list tells of it.
function Side:row(index)
    local row = self.rows[index]
    if not row then
        row = CreateFrame("Button", nil, self.frame)
        row:SetHeight(rowHeight)
        row.ring = Theme.disc(row, dotSize, colors.muted, "ARTWORK", 0)
        row.ring:SetPoint("LEFT", 0, 0)
        row.hole = Theme.disc(row, dotSize - 4, colors.surface, "ARTWORK", 1)
        row.hole:SetPoint("CENTER", row.ring)
        row.name = Theme.textLine(row, "body", colors.text)
        row.value = Theme.textLine(row, "meta", colors.secondary, true)
        row.value:SetPoint("RIGHT", 0, 0)
        row.name:SetPoint("RIGHT", row.value, "LEFT", -8, 0)
        row.hover = Theme.roundGround(row, colors.hover, rowHeight, "HIGHLIGHT")
        row:SetScript("OnClick", function(own)
            if self.go.member then
                self.go.member(own.guid)
            end
        end)
        self.rows[index] = row
    end
    return row
end

-- One of the three lists from `y` down; returns where it ends.
function Side:list(name, rows, x, y, width, value)
    local head, more, limit = self.heads[name], self.mores[name], limits[name]
    local shown = #rows > 0
    head:SetShown(shown)
    more:SetShown(#rows > limit)
    if not shown then
        return y
    end
    local parent = name == "here" and self.box or self.frame
    head:ClearAllPoints()
    head:SetPoint("TOPLEFT", x, -y)
    y = y + headHeight
    for index = 1, math.min(limit, #rows) do
        local entry = rows[index]
        self.used = self.used + 1
        local row = self:row(self.used)
        local online = entry.member.presence == "memberStatusOnline"
        local dotted = name == "here"
        row.guid = entry.guid
        row:SetParent(parent)
        row:SetFrameLevel((parent:GetFrameLevel() or 1) + 2)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", x, -y)
        row:SetWidth(width)
        row.ring:SetShown(dotted)
        row.hole:SetShown(dotted and not online)
        row.ring:SetVertexColor(unpack(online and colors.successText or colors.muted))
        row.name:SetPoint("LEFT", dotted and dotSize + 8 or 0, 0)
        row.name:SetTextColor(unpack(Theme.classColor(entry.member.classID)))
        Theme.setText(row.name, Widgets.memberName(entry.member))
        Theme.setText(row.value, value(entry, online))
        row.value:SetTextColor(unpack(online and name ~= "others" and colors.successText or colors.secondary))
        row:Show()
        y = y + rowHeight
    end
    if #rows > limit then
        more:ClearAllPoints()
        more:SetPoint("TOPLEFT", x, -y - 3)
        Theme.setText(more, Widgets.counted(texts.more, #rows - limit))
        y = y + rowHeight
    end
    return y
end

--- Draws who is on the way to `key` in a column `width` wide; the height it takes, 0
--- and hidden when nobody has said anything. `search` is where the step of the player
--- is done.
function Side:draw(key, company, width, search)
    local shown = company ~= nil and company.known == true
    self.frame:SetShown(shown)
    if not shown then
        return 0
    end
    self.frame:SetWidth(width)
    self.used = 0
    local y, here = 30, #company.here > 0
    self.box:SetShown(here)
    if here then
        local across = width - 2 * inset
        local height = self:list("here", company.here, inset, 12, across, function(entry)
            return Side.seen(entry.member)
        end)
        local can = search and self.go.search and self.go.search.can(search)
        self.searched = can and search or nil
        self.find:SetShown(self.searched ~= nil)
        if self.searched then
            self.find:ClearAllPoints()
            self.find:SetPoint("TOPLEFT", inset, -height - 8)
            self.find:SetWidth(across)
            height = height + 8 + buttonHeight
        end
        self.box:ClearAllPoints()
        self.box:SetPoint("TOPLEFT", 0, -y)
        self.box:SetSize(width, height + inset)
        y = y + height + inset + gap
    else
        self:list("here", {})
    end
    local after = self:list("others", company.others, 0, y, width, function(entry)
        return L.guideRank:format(entry.done, entry.total)
    end)
    y = after + (after > y and gap or 0)
    Theme.setText(self.heads.owners, Side.ownersTitle(key))
    self.total:SetShown(#company.owners > 0)
    if #company.owners > 0 then
        self.total:ClearAllPoints()
        self.total:SetPoint("TOPRIGHT", 0, -y)
        Theme.setText(self.total, tostring(#company.owners))
    end
    after = self:list("owners", company.owners, 0, y, width, function(_, online)
        return online and texts.online or ""
    end)
    y = after + (after > y and gap or 0)
    for index = self.used + 1, #self.rows do
        self.rows[index]:Hide()
    end
    self.note:ClearAllPoints()
    self.note:SetPoint("TOPLEFT", 0, -y)
    self.note:SetWidth(width)
    y = y + math.ceil(self.note:GetStringHeight() or 14) + gap
    self.frame:SetHeight(y)
    return y
end
