local _, addon = ...
local L, Theme, Widgets, Art = addon.L, addon.Theme, addon.Widgets, addon.Art
local Model, Needs = addon.SignalModel, addon.GroupNeeds

-- What the group board, the search window and the proposal card share: who is
-- looking, the five places of a dungeon group and the picture of a
-- search.
local Parts = {}
addon.GroupParts = Parts

local colors = Theme.colors
local roleAtlas = { T = "tank", H = "heal", D = "dps" }
-- The order of the places in a dungeon group.
Parts.places = { "T", "H", "D", "D", "D" }
Parts.roleNames = Needs.roleNames

--- The game's role emblem on a texture; a client without that atlas gets
--- the initial of the role in its color instead.
function Parts.roleIcon(texture, role, alpha)
    texture:SetAlpha(alpha or 1)
    local atlas = "groupfinder-icon-role-large-" .. roleAtlas[role]
    texture:SetAtlas(atlas, false)
    if Parts.drawsAtlas == nil then
        local api = _G.C_Texture
        Parts.drawsAtlas = not api or type(api.GetAtlasInfo) ~= "function" or api.GetAtlasInfo(atlas) ~= nil
    end
    if Parts.drawsAtlas then
        return
    end
    local letter = texture.letter
    if not letter then
        letter = Theme.text(texture:GetParent(), "body")
        letter:SetPoint("CENTER", texture, "CENTER", 0, 0)
        texture.letter = letter
    end
    texture:SetTexture(nil)
    letter:SetTextColor(unpack(Theme.roleColors[role]))
    letter:SetText(L.calendarRoleShort[role])
    letter:SetAlpha(alpha or 1)
end

-- The emblem with the initial that stands in for it.
local function showRole(texture, shown)
    texture:SetShown(shown)
    if texture.letter then
        texture.letter:SetShown(shown)
    end
end

--- A name in the color of its class.
function Parts.classed(name, classID)
    return Theme.colored(Widgets.display(name or L.none), Theme.classColor(classID))
end

--- "Name · Class 38" for a member, with the name in the class color.
function Parts.author(member, own, brief)
    if not member and not own then
        return L.none
    end
    local name = own and L.groupsYou or Parts.classed(member.target, member.classID)
    if brief then
        return member and member.level and name .. " · " .. member.level or name
    elseif member and member.className then
        local class = member.level and L.membersClassLevel:format(member.className, member.level)
            or member.className
        return name .. " · " .. Widgets.display(class)
    end
    return name
end

--- "2 DPS, Tank": the places still free.
function Parts.missing(free)
    local names = {}
    for _, role in ipairs(Model.roles) do
        local count = free[role.name]
        if count > 0 then
            local name = L.calendarRoles[role.name]
            names[#names + 1] = count > 1 and L.groupsSeekingMany:format(count, name) or name
        end
    end
    return #names > 0 and L.groupsSeeking:format(table.concat(names, ", ")) or L.groupsComplete
end

--- "Tank, Healer e 2 DPS": the same inside a sentence.
function Parts.lacking(free)
    local names = {}
    for _, role in ipairs(Model.roles) do
        local places = free[role.name]
        if places > 0 then
            local name = L.calendarRoles[role.name]
            names[#names + 1] = places > 1 and L.groupsSeekingMany:format(places, name) or name
        end
    end
    local last = table.remove(names)
    return #names > 0 and L.groupsLackingAnd:format(table.concat(names, ", "), last) or last
end

function Parts.interested(count)
    return count == 0 and L.groupsNobodyYet
        or count == 1 and L.groupsInterestedOne
        or L.groupsInterested:format(count)
end

--- How long a search has been waiting, or when it starts.
function Parts.waiting(service, row, at)
    if row.start > at then
        return service:timing(row, at)
    end
    local minutes = math.floor((at - math.max(row.created, row.start)) / 60)
    if minutes < 1 then
        return L.groupsWaitingNow
    end
    local length = minutes < 60 and L.groupsMinutes:format(minutes)
        or L.groupsHours:format(math.floor(minutes / 60), minutes % 60)
    return L.groupsWaiting:format(length)
end

-- Zone maps behind the battlegrounds (client uiMapIDs of the classic zones).
local battlegroundMaps = { [Model.pvp.warsong] = 1460, [Model.pvp.arathi] = 1461, [Model.pvp.alterac] = 1459 }

-- The client may list as one a dungeon that has several wings here.
local whole = {
    ["Dire Maul"] = "direMaulWest",
    ["Scarlet Monastery"] = "scarletCathedral",
    ["Blackrock Spire"] = "lowerBlackrockSpire",
}

--- The banner subject of a signal or of a draft with the same fields.
function Parts.subject(core, row)
    local platform = core.platform
    local key
    if row.kind == "dungeon" then
        local activity = addon.SignalReader.activity(platform, row.activity)
            or { id = row.activity, name = row.activityName or "" }
        key = Needs.dungeonKey(core, activity) or whole[activity.name]
    elseif row.kind == "help" then
        local quest = row.quests[1] and addon.DungeonCatalogue.quest(row.quests[1])
        key = quest and quest.dungeons[1]
        if not key then
            local map = row.quests[1] and platform:read(platform.api.GetQuestUiMapID, row.quests[1], true)
            return { map = addon.Profile.id(map) and map or nil, icon = "help" }
        end
    elseif row.kind == "questing" then
        return { map = row.zone, icon = "quest" }
    else
        return { map = battlegroundMaps[row.activity] or 1459, icon = "tournaments" }
    end
    return key and Art.dungeonSubject(key) or { icon = "dungeon" }
end

--- A picture band with the title over it. band:show(key, subject) redraws
--- only when the key changes.
--- Text lies over the whole width of a small band, so `dim` darkens it.
function Parts.band(parent, core, dim)
    local band = CreateFrame("Frame", nil, parent)
    band.art = Art.banner(band, core.platform, Theme.hex("#0A0F0D", 0.92), true, dim)
    Theme.inside(band.art, band)
    band.top = CreateFrame("Frame", nil, band)
    band.top:SetAllPoints()
    band.top:SetFrameLevel((band:GetFrameLevel() or 1) + 4)
    function band.show(_, key, subject)
        if band.key ~= key then
            band.key = key
            band.art:set(subject)
        end
    end
    return band
end

--- The five places of a dungeon group as role icons: lit when taken.
function Parts.slots(parent, size)
    local strip = CreateFrame("Frame", nil, parent)
    strip:SetSize(#Parts.places * (size + 4) - 4, size)
    strip.places = {}
    for index, role in ipairs(Parts.places) do
        local place = CreateFrame("Frame", nil, strip)
        place:SetSize(size, size)
        place:SetPoint("LEFT", (index - 1) * (size + 4), 0)
        place.fill, place.edges = Theme.roundBox(place, colors.content, colors.dividerStrong, size)
        place.icon = place:CreateTexture(nil, "ARTWORK")
        place.icon:SetPoint("TOPLEFT", 2, -2)
        place.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        Parts.roleIcon(place.icon, role)
        place.role = role
        place:EnableMouse(true)
        Theme.hint(place, function(self)
            return L.calendarRoles[role],
                { self.person and Widgets.display(self.person.name) or L.groupsPlace }
        end)
        strip.places[index] = place
    end
    function strip.set(_, seats)
        local taken = { T = 0, H = 0, D = 0 }
        for _, place in ipairs(strip.places) do
            taken[place.role] = taken[place.role] + 1
            local person = seats[place.role][taken[place.role]]
            place.person = person
            Parts.roleIcon(place.icon, place.role, person and 1 or 0.3)
            if place.icon.SetDesaturated then
                place.icon:SetDesaturated(person == nil)
            end
            place.fill:SetColorTexture(unpack(person and colors.selected or colors.content))
            Theme.setOutline(place.edges, person and colors.gold or colors.dividerStrong)
        end
    end
    return strip
end

--- The localized name of a class by its id, or nil.
function Parts.className(core, classID)
    local info = core.platform.api.C_CreatureInfo
    local row = info and classID and core.platform:read(info.GetClassInfo, classID)
    local name = type(row) == "table" and core.platform:plain(row.className)
    return addon.Profile.validText(name, 70) and Widgets.display(name) or nil
end

-- A free place has a ring of small beads instead of the solid one.
local beads = 16

-- What only a free place shows. Most places are never free: a token makes these twenty pieces the first time that it is.
local function vacancy(token, size)
    local inner, reach = math.floor(size * 0.62), size / 2 - 1
    local core = Theme.disc(token, inner, colors.frame, "ARTWORK", 1)
    core:SetPoint("CENTER")
    local well = Theme.disc(token, inner - 3, colors.selected, "ARTWORK", 2)
    well:SetPoint("CENTER")
    local discs = { core, well }
    for index = 1, beads do
        local angle = 2 * math.pi * index / beads
        local bead = Theme.disc(token, math.max(2, math.floor(size / 14)), colors.goldTitle, "ARTWORK", 1)
        bead:SetPoint("CENTER", math.cos(angle) * reach, math.sin(angle) * reach)
        discs[#discs + 1] = bead
    end
    local icon = token:CreateTexture(nil, "OVERLAY", nil, 1)
    icon:SetSize(math.floor(size * 0.46), math.floor(size * 0.46))
    icon:SetPoint("CENTER")
    return { discs = discs, well = well, icon = icon }
end

--- A place of a group as a round picture: the class of who holds it with the
--- role at its corner, or the role still missing inside a ring of beads.
--- token:set(person, role, waiting) and token:vacant(role) draw it.
function Parts.medallion(parent, size)
    local token = Theme.roundAvatar(parent, size)
    token.dot:Hide()
    token.dotEdge:Hide()
    token.halo = Theme.disc(token, size + 6, colors.mint, "BACKGROUND", 0)
    token.halo:SetPoint("CENTER")
    token.halo:SetAlpha(0.5)
    -- Over the class picture, at the lower right.
    local corner = CreateFrame("Frame", nil, token)
    local small = math.max(12, math.floor(size * 0.42))
    corner:SetSize(small, small)
    corner:SetPoint("CENTER", token, "BOTTOMRIGHT", -math.floor(size * 0.13), math.floor(size * 0.13))
    corner:SetFrameLevel((token:GetFrameLevel() or 1) + 2)
    Theme.disc(corner, small, colors.gold, "BORDER", 0):SetPoint("CENTER")
    Theme.disc(corner, small - 2, colors.content, "BORDER", 1):SetPoint("CENTER")
    corner.icon = corner:CreateTexture(nil, "ARTWORK")
    corner.icon:SetSize(small - 3, small - 3)
    corner.icon:SetPoint("CENTER")
    token:EnableMouse(true)
    Theme.hint(token, function(self)
        return self.title, self.lines
    end)

    local free
    local function taken(shown)
        token.ring:SetShown(shown)
        token.initial:SetShown(shown)
        if not shown then
            free = free or vacancy(token, size)
        end
        if free then
            for _, disc in ipairs(free.discs) do
                disc:SetShown(not shown)
            end
            showRole(free.icon, not shown)
        end
    end
    function token.set(_, person, role, waiting)
        taken(true)
        local classID = person.classID or person.member and person.member.classID
        Theme.setRoundAvatar(token, person.name, Theme.classColor(classID))
        Art.setPortrait(token, classID)
        token.ring:SetVertexColor(unpack(waiting and colors.mint or colors.gold))
        token.halo:SetShown(waiting == true)
        corner:SetShown(role ~= nil)
        if role then
            Parts.roleIcon(corner.icon, role)
        end
        token.title = Widgets.display(person.name or L.none)
        token.lines = role and { L.calendarRoles[role] } or nil
    end
    function token.vacant(_, role)
        taken(false)
        if token.portrait then
            token.portrait:Hide()
        end
        token.halo:Hide()
        corner:Hide()
        free.well:SetVertexColor(unpack(Theme.roleColors[role]))
        free.well:SetAlpha(0.35)
        Parts.roleIcon(free.icon, role)
        token.title, token.lines = L.calendarRoles[role], { L.groupsPlace }
    end
    return token
end

--- The five places in order, as { role, person } with person nil when free.
function Parts.seated(seats)
    local rows, taken = {}, { T = 0, H = 0, D = 0 }
    for index, role in ipairs(Parts.places) do
        taken[role] = taken[role] + 1
        rows[index] = { role = role, person = seats[role][taken[role]] }
    end
    return rows
end

--- One interested member: role, name, and the author's next steps.
--- `brief` leaves the class out, for the narrow search window.
function Parts.personRow(parent, core, done, brief)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(26)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 0, 0)
    row.invite = Theme.actionButton(row, "primary", L.groupsInvite, 64, function()
        done(Parts.invite(core, row.person))
    end, 22)
    row.invite:SetPoint("RIGHT", 0, 0)
    -- In place of the button for who is already in the player's group.
    row.grouped = Theme.text(row, "meta", colors.successText)
    row.grouped:SetPoint("RIGHT", 0, 0)
    row.grouped:SetText(L.groupsInGroup)
    row.grouped:Hide()
    row.whisper = Theme.iconButton(row, "members", L.groupsWhisper, 22, function()
        Parts.whisper(core, row.person)
    end)
    row.name = Theme.text(row, "meta", colors.text)
    row.name:SetPoint("LEFT", 26, 0)
    row.name:SetWordWrap(false)
    function row.set(_, person, role, actions)
        row.person = person
        local shown = role or (person.roles == 4 and "D") or (person.roles == 2 and "H")
        shown = shown or (person.roles == 1 and "T")
        row.name:SetTextColor(unpack(colors.text))
        if shown then
            Parts.roleIcon(row.icon, shown)
        end
        showRole(row.icon, shown ~= false)
        Theme.setText(
            row.name,
            person.outsider and Widgets.display(person.name) or Parts.author(person.member, person.own, brief)
        )
        row.name:SetAlpha(person.online and 1 or 0.55)
        local reachable = actions and not person.own and not person.outsider
        local grouped = reachable and core.platform:inOwnGroup(person.guid)
            or actions and person.outsider
            or false
        row.grouped:SetShown(grouped)
        row.invite:SetShown(reachable and not grouped and person.online and Parts.canInvite(core) or false)
        row.whisper:ClearAllPoints()
        row.whisper:SetPoint("RIGHT", grouped and row.grouped or row.invite, "LEFT", grouped and -8 or -4, 0)
        row.whisper:SetShown(reachable and Parts.canWhisper(core) or false)
        local beside = row.whisper:IsShown() and row.whisper
            or grouped and row.grouped
            or row.invite:IsShown() and row.invite
        row.name:SetPoint("RIGHT", beside or row, beside and "LEFT" or "RIGHT", -6, 0)
    end
    function row.vacant(_, role)
        row.person = nil
        Parts.roleIcon(row.icon, role, 0.35)
        showRole(row.icon, true)
        Theme.setText(row.name, L.groupsPlace)
        row.name:SetTextColor(unpack(colors.muted))
        row.name:SetAlpha(0.8)
        row.invite:Hide()
        row.grouped:Hide()
        row.whisper:Hide()
    end
    return row
end

function Parts.canWhisper(core)
    local util = core.platform.api.ChatFrameUtil
    return util ~= nil and type(util.SendTell) == "function"
end

function Parts.canInvite(core)
    local party = core.platform.api.C_PartyInfo
    return party ~= nil and type(party.InviteUnit) == "function"
end

--- What a message about a search speaks of: of the player who looks for company,
--- or to who answered them.
function Parts.about(core, row)
    local own = row.owner == core.character
    local roles = Parts.roleNames(core.groups:myRoles(), " / ")
    return { kind = own and "host" or "group", place = core.groups:label(row), role = roles }
end

function Parts.whisper(core, person, text, about)
    local member = person and core.roster and core.roster.members[person.guid]
    if member and member.target and Parts.canWhisper(core) then
        addon.GameWindows.whisper(core.platform, member.target, text, about)
    end
end

--- Invites an interested member. Only from a click, out of combat, with the
--- party limits checked by Platform:inviteToParty.
function Parts.invite(core, person)
    local member = person and core:verified() and core.roster.members[person.guid]
    if not member or not member.target or member.presence ~= "memberStatusOnline" then
        return "calendarInviteMember"
    elseif core.platform:inCombat() then
        return "groupsInviteCombat"
    end
    if core.platform:inOwnGroup(person.guid) then
        return "groupsAlreadyInGroup"
    end
    local requested, failure = core.platform:inviteToParty(member.target)
    return requested and "groupsInvited" or failure or "groupsInviteUnavailable"
end

--- What a group gives the player, as gold text for a card line.
function Parts.needsLine(needs)
    local parts = Needs.phrases(needs, true)
    return #parts > 0 and table.concat(parts, " · ") or nil
end

--- The role question: three toggles over an even strip. choice:set(mask)
--- shows a mask; a click reports the new one. `large` draws them as the group
--- finder of the game: the emblem over the name, with a box to tick.
function Parts.roleChoice(parent, height, onChange, large)
    local strip = CreateFrame("Frame", nil, parent)
    strip:SetHeight(height)
    strip.roles = {}
    for index, role in ipairs(Model.roles) do
        local control = Theme.surface(strip, function()
            local selected = Model.hasRole(strip.mask or 0, role.bit)
            onChange((strip.mask or 0) + (selected and -role.bit or role.bit))
        end)
        control:SetHeight(height)
        Theme.roundSurface(control, colors.panelEdge)
        control.icon = control:CreateTexture(nil, "ARTWORK")
        Parts.roleIcon(control.icon, role.name)
        control.icon:SetSize(height - 12, height - 12)
        control.icon:SetPoint("LEFT", 8, 0)
        control.label = Theme.text(control, "body")
        control.label:SetPoint("LEFT", control.icon, "RIGHT", 6, 0)
        control.label:SetPoint("RIGHT", -5, 0)
        control.label:SetWordWrap(false)
        control:SetFontString(control.label)
        control:SetText(L.calendarRoles[role.name])
        control.mark = Theme.rectangle(control, colors.gold, "ARTWORK")
        Theme.sideMark(control.mark, control)
        control.mark:SetWidth(2)
        if large then
            control.icon:ClearAllPoints()
            control.icon:SetSize(height - 32, height - 32)
            control.icon:SetPoint("TOP", 0, -5)
            local width = math.ceil(Theme.textWidth(control.label, 7)) + 1
            local box = CreateFrame("Frame", nil, control)
            box:SetSize(16, 16)
            box:SetPoint("BOTTOM", -(width + 6) / 2, 6)
            Theme.roundBox(box, colors.well, colors.frame, 16)
            control.tick = Theme.icon(box, "check", 12, colors.goldTitle)
            control.tick:SetPoint("CENTER")
            control.label:ClearAllPoints()
            control.label:SetPoint("LEFT", box, "RIGHT", 6, 0)
            control.label:SetWidth(width)
        end
        strip.roles[index] = control
    end
    local function arrange(_, width)
        if not width or width <= 12 then
            return
        end
        local size = (width - 12) / #strip.roles
        for index, control in ipairs(strip.roles) do
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", (index - 1) * (size + 6), 0)
            control:SetWidth(size)
        end
    end
    strip:SetScript("OnSizeChanged", arrange)
    arrange(strip, 380)
    function strip.set(_, mask)
        strip.mask = mask
        for index, role in ipairs(Model.roles) do
            local control = strip.roles[index]
            local selected = Model.hasRole(mask, role.bit)
            control.fill:SetColorTexture(unpack(selected and colors.selected or colors.surface))
            Theme.setOutline(control.edges, selected and colors.selectedEdge or colors.panelEdge)
            control.label:SetTextColor(unpack(selected and colors.selectedText or colors.muted))
            Parts.roleIcon(control.icon, role.name, selected and 1 or 0.55)
            control.mark:SetShown(selected)
            if control.tick then
                control.tick:SetShown(selected)
            end
        end
    end
    return strip
end

--- What a group gives the player, in full: quests by name, items with their
--- tooltip and gain, missing recipes. block:set(needs, limit) returns the
--- height it takes; `limit` bounds the lines of each group.
function Parts.needsBlock(parent)
    local block = CreateFrame("Frame", nil, parent)
    block:SetHeight(1)
    block.captions, block.lines = {}, {}
    local function caption(index)
        local text = block.captions[index]
        if not text then
            text = Theme.text(block, "meta", colors.goldTitle)
            block.captions[index] = text
        end
        return text
    end
    local function line(index)
        local row = block.lines[index]
        if not row then
            row = CreateFrame("Button", nil, block)
            row:SetHeight(22)
            Widgets.itemIcon(row, 18, 0)
            row.glyph = Theme.icon(row, "quest", 14, colors.gold)
            row.glyph:SetPoint("LEFT", 2, 0)
            row.gain = Theme.text(row, "meta", colors.successText)
            row.gain:SetPoint("RIGHT", 0, 0)
            row.text = Theme.text(row, "meta", colors.text)
            row.text:SetPoint("LEFT", 24, 0)
            row.text:SetPoint("RIGHT", row.gain, "LEFT", -6, 0)
            row.text:SetWordWrap(false)
            block.lines[index] = row
        end
        return row
    end
    function block.set(_, needs, limit)
        local y, captions, lines = 0, 0, 0
        local function add(rows, title, glyph)
            if #rows == 0 then
                return
            end
            captions = captions + 1
            local head = caption(captions)
            head:ClearAllPoints()
            head:SetPoint("TOPLEFT", 0, -y)
            Theme.setText(head, title)
            head:Show()
            y = y + 18
            local shown = #rows > limit and limit - 1 or #rows
            for index = 1, math.min(#rows, shown + 1) do
                local entry = rows[index]
                local rest = index > shown
                lines = lines + 1
                local row = line(lines)
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                row:SetPoint("TOPRIGHT", 0, -y)
                local item = not rest and glyph == "item"
                Widgets.setItem(row, item and entry.id or nil)
                row.glyph:SetShown(not item and not rest)
                Theme.setIcon(row.glyph, glyph == "item" and "quest" or glyph, colors.gold)
                local color = item and Theme.qualityColor(Theme.itemQuality(entry.id))
                    or rest and colors.muted
                    or colors.text
                row.text:SetTextColor(unpack(color))
                Theme.setText(
                    row.text,
                    rest and L.groupsMore:format(#rows - shown) or Widgets.display(entry.name or L.none)
                )
                Theme.setText(row.gain, item and Parts.gain(entry, needs.dual) or "")
                row:Show()
                y = y + 22
            end
            y = y + 6
        end
        add(needs.quests, L.groupsForYouQuests, "quest")
        add(needs.pickup, L.groupsForYouPickup, "quest")
        add(needs.items, L.groupsForYouItems, "item")
        add(needs.recipes, L.groupsForYouRecipes, "recipeExchange")
        if y == 0 then
            captions = 1
            local head = caption(1)
            head:ClearAllPoints()
            head:SetPoint("TOPLEFT", 0, 0)
            head:SetPoint("RIGHT", 0, 0)
            Theme.setText(
                head,
                needs.shared and L.groupNeedsShared
                    or needs.pending and L.groupsForYouReading
                    or L.groupsForYouNothing
            )
            head:Show()
            y = math.max(18, head:GetStringHeight() or 18)
        end
        for index = captions + 1, #block.captions do
            block.captions[index]:Hide()
        end
        for index = lines + 1, #block.lines do
            block.lines[index]:Hide()
        end
        block:SetHeight(y)
        return y
    end
    return block
end

--- "+12,4%" and the build it is for, or the role the item is good for.
function Parts.gain(item, dual)
    local percent = item.percent
        and item.percent >= 0.05
        and addon.ComparisonPresentation.percent(item.percent)
    -- With two builds the loot model names the one that improves.
    local note = addon.DungeonLoot.note and addon.DungeonLoot.note(item, dual)
    if note then
        return percent and item.kind ~= "role" and percent .. " · " .. note or note
    elseif item.kind == "role" and item.role then
        return L.activityLootRole:format(item.role)
    end
    return percent or ""
end

--- A search of the guild calls the player: the sound of its category, and the icon
--- of the game that flashes in the bar of Windows while the game is behind
--- another window.
function Parts.call(core, notice)
    addon.Sounds.play(core, addon.Notifications.category(notice))
    local prefs = core.settings and addon.Notifications.preferences(core.settings) or {}
    if prefs.groupFlash ~= false then
        core.platform:read(core.platform.api.FlashClientIcon)
    end
end
