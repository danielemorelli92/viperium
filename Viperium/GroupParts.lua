local _, addon = ...
local L, Theme, Widgets, Art = addon.L, addon.Theme, addon.Widgets, addon.Art
local Model, Needs = addon.SignalModel, addon.GroupNeeds

-- What the group board, the search window and the proposal card share: who is
-- looking, the five places of a dungeon group, the picture of a search and
-- its sounds.
local Parts = {}
addon.GroupParts = Parts

local colors = Theme.colors
local roleAtlas = { T = "tank", H = "heal", D = "dps" }
-- The order of the places in a dungeon group.
Parts.places = { "T", "H", "D", "D", "D" }
Parts.roleNames = Needs.roleNames

Parts.roleColors = { T = Theme.roleColors.TANK, H = Theme.roleColors.HEALER, D = Theme.roleColors.DAMAGER }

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
    letter:SetTextColor(unpack(Parts.roleColors[role]))
    letter:SetText(L.calendarRoleShort[role])
    letter:SetAlpha(alpha or 1)
end

local function showRole(texture)
    texture:Show()
    if texture.letter then
        texture.letter:Show()
    end
end

local function hideRole(texture)
    texture:Hide()
    if texture.letter then
        texture.letter:Hide()
    end
end

--- "Name · Class 38" for a member, with the name in the class color.
function Parts.author(member, own, brief)
    if not member and not own then
        return L.none
    end
    local name = own and L.groupsYou or Widgets.display(member.target or member.name or L.none)
    if not own then
        local color = Theme.classColor(member.classID)
        name = ("|cff%02x%02x%02x%s|r"):format(color[1] * 255, color[2] * 255, color[3] * 255, name)
    end
    if brief then
        return member and member.level and name .. " · " .. member.level or name
    elseif member and member.className then
        local class = member.level and L.membersClassLevel:format(member.className, member.level)
            or member.className
        return name .. " · " .. Widgets.display(class)
    end
    return name
end

--- "2 Danni, Tank": the places still free, or nil without a composition.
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

--- The banner subject of a signal or of a draft with the same fields.
function Parts.subject(core, row)
    local platform = core.platform
    local key
    if row.kind == "dungeon" then
        local activity = addon.SignalReader.activity(platform, row.activity)
            or { id = row.activity, name = row.activityName or "" }
        key = Needs.dungeonKey(core, activity)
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
    band.art:SetPoint("TOPLEFT", 1, -1)
    band.art:SetPoint("BOTTOMRIGHT", -1, 0)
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
        place.fill = Theme.rectangle(place, colors.content)
        place.fill:SetAllPoints()
        place.edges = Theme.outline(place, colors.dividerStrong)
        place.icon = place:CreateTexture(nil, "ARTWORK")
        place.icon:SetPoint("TOPLEFT", 2, -2)
        place.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        Parts.roleIcon(place.icon, role)
        place.role = role
        place:EnableMouse(true)
        place:SetScript("OnEnter", function(self)
            Theme.showTooltip(
                self,
                L.calendarRoles[role],
                { self.person and Widgets.display(self.person.name) or L.groupsPlace }
            )
        end)
        place:SetScript("OnLeave", Theme.hideTooltip)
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
    token.core = Theme.disc(token, math.floor(size * 0.62), colors.frame, "ARTWORK", 1)
    token.core:SetPoint("CENTER")
    token.well = Theme.disc(token, math.floor(size * 0.62) - 3, colors.selected, "ARTWORK", 2)
    token.well:SetPoint("CENTER")
    token.beads = {}
    for index = 1, beads do
        local angle = 2 * math.pi * index / beads
        local bead = Theme.disc(token, math.max(2, math.floor(size / 14)), colors.goldTitle, "ARTWORK", 1)
        local reach = size / 2 - 1
        bead:SetPoint("CENTER", math.cos(angle) * reach, math.sin(angle) * reach)
        token.beads[index] = bead
    end
    token.role = token:CreateTexture(nil, "OVERLAY", nil, 1)
    token.role:SetSize(math.floor(size * 0.46), math.floor(size * 0.46))
    token.role:SetPoint("CENTER")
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
    token.corner = corner
    token:EnableMouse(true)
    token:SetScript("OnEnter", function(self)
        if self.title then
            Theme.showTooltip(self, self.title, self.lines)
        end
    end)
    token:SetScript("OnLeave", Theme.hideTooltip)

    local function taken(shown)
        token.ring:SetShown(shown)
        token.initial:SetShown(shown)
        token.core:SetShown(not shown)
        token.well:SetShown(not shown)
        for _, bead in ipairs(token.beads) do
            bead:SetShown(not shown)
        end
        if shown then
            hideRole(token.role)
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
        token.well:SetVertexColor(unpack(Parts.roleColors[role]))
        token.well:SetAlpha(0.35)
        Parts.roleIcon(token.role, role)
        showRole(token.role)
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
        hideRole(row.icon)
        row.name:SetTextColor(unpack(colors.text))
        if shown then
            Parts.roleIcon(row.icon, shown)
            showRole(row.icon)
        end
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
        showRole(row.icon)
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

function Parts.whisper(core, person)
    local member = person and core.roster and core.roster.members[person.guid]
    if member and member.target and Parts.canWhisper(core) then
        core.platform:read(core.platform.api.ChatFrameUtil.SendTell, member.target)
    end
end

--- Opens a whisper to a member with a text the player reads, changes and
--- sends. Without a readable chat box only the whisper opens.
function Parts.propose(core, person, text)
    Parts.whisper(core, person)
    local util = core.platform.api.ChatFrameUtil
    local box = util and core.platform:read(util.GetActiveWindow)
    if type(box) == "table" and type(box.Insert) == "function" then
        core.platform:read(box.Insert, box, text)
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
--- shows a mask; a click reports the new one.
function Parts.roleChoice(parent, height, onChange)
    local strip = CreateFrame("Frame", nil, parent)
    strip:SetHeight(height)
    strip.roles = {}
    for index, role in ipairs(Model.roles) do
        local control = Theme.surface(strip, function()
            local selected = Model.hasRole(strip.mask or 0, role.bit)
            onChange((strip.mask or 0) + (selected and -role.bit or role.bit))
        end)
        control:SetHeight(height)
        control.lip:Hide()
        control.edge:Hide()
        control.edges = Theme.outline(control, colors.panelEdge)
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
        control.mark:SetPoint("TOPLEFT")
        control.mark:SetPoint("BOTTOMLEFT")
        control.mark:SetWidth(2)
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

--- "+12%" and the build it is for, or the role the item is good for.
function Parts.gain(item, dual)
    local percent = item.percent and item.percent >= 0.5 and ("+%.0f%%"):format(item.percent) or nil
    -- With two builds the loot model names the one that improves.
    local note = addon.DungeonLoot.note and addon.DungeonLoot.note(item, dual)
    if note then
        return percent and item.kind ~= "role" and percent .. " · " .. note or note
    elseif item.kind == "role" and item.role then
        return L.activityLootRole:format(item.role)
    end
    return percent or ""
end

-- The first sound of the list this client has. They come from the game: the
-- queue, an application received.
local sounds = {
    queue = { "PVP_ENTER_QUEUE", "UI_GROUP_FINDER_RECEIVE_APPLICATION", "IG_PLAYER_INVITE" },
    interest = { "UI_GROUP_FINDER_RECEIVE_APPLICATION", "READY_CHECK", "IG_PLAYER_INVITE" },
    leave = { "IG_MAINMENU_OPTION_CHECKBOX_OFF", "IG_MAINMENU_OPTION_CHECKBOX_ON" },
}

--- Group sounds are on unless the player turned them off in the settings.
function Parts.soundsOn(settings)
    return (settings and addon.Notifications.preferences(settings) or {}).groupSounds ~= false
end

function Parts.sound(core, name)
    local api = core.platform.api
    if not Parts.soundsOn(core.settings) or not api.SOUNDKIT then
        return
    end
    for _, kit in ipairs(sounds[name]) do
        local id = api.SOUNDKIT[kit]
        if type(id) == "number" then
            core.platform:read(api.PlaySound, id)
            return kit
        end
    end
end
