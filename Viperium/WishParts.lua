local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, display = Theme.colors, addon.Widgets.display
-- What the pages of "Lo voglio" have in common: the card of a piece, its icon
-- with the number of the step and the words that say where it comes from.
local Parts = {}
addon.WishParts = Parts

local dark = Theme.hex("#10150F")
Parts.ground = Theme.hex("#0E1411")
Parts.cardHeight = 62

function Parts.line(parent, style, color)
    local text = Theme.text(parent, style, color)
    text:SetWordWrap(false)
    return text
end

function Parts.title(parent, text)
    local label = Parts.line(parent, "bar", colors.goldTitle)
    Theme.setText(label, text)
    return label
end

--- The key that saves the item under the pointer, as the game writes it; nil
--- when the player took it away.
function Parts.key()
    local getKey, getText = _G.GetBindingKey, _G.GetBindingText
    local key = type(getKey) == "function" and getKey("VIPERIUM_WISH")
    if type(key) ~= "string" then
        return nil
    end
    return type(getText) == "function" and getText(key) or key
end

function Parts.name(core, id)
    return display(addon.NameCatalog.itemName(core.platform, id) or L.pickerUnknownItem)
end

function Parts.quality(id)
    return Theme.qualityColor(Theme.itemQuality(id))
end

--- The name of a step: its dungeon, its zone or the level to reach.
function Parts.place(core, step)
    if step.climb then
        return L.bis.climb:format(step.climb)
    elseif step.dungeon then
        return display(addon.DungeonCatalogue.name(core.platform, step.dungeon) or "")
    end
    return display(addon.ItemSources.zoneName(core, step.zone) or "")
end

--- Who gives a piece, in a few words: the boss, the artisan, the reputation.
function Parts.source(core, fact)
    local way, id = fact.way, fact.id
    if not way then
        local slot = addon.ItemSteps.slot(core, id)
        return L.goalsPlaces[addon.PreRaidData.places[id]]
            or slot and (L.goalsSlots[slot] or L.equipmentSlots[slot])
            or ""
    end
    local data = type(way.data) == "table" and way.data or {}
    local others = fact.pieces and #fact.pieces > 1 and " · " .. L.wish.pieces:format(#fact.pieces) or ""
    if fact.group == "chain" then
        local state = fact.cost.state
        return L.wish.chain:format(state.index, state.total) .. others
    elseif fact.group == "reals" then
        return L.wish.reals:format(fact.have or fact.cost.have or 0, fact.need or fact.cost.price) .. others
    elseif fact.standing and not fact.standing.ready then
        local missing = addon.HomeAdvice.number(fact.standing.missing)
        return L.wish.points:format(
            display(data.name or ""),
            missing,
            addon.HomeAdvice.standingName(data.rank)
        )
    end
    if fact.dungeon and data.dungeon and data.name then
        return display(addon.GameNames.source(data))
    elseif way.kind == "recipe" or way.kind == "craft" then
        local craft = addon.ItemSources.craft(core, id, data)
        local makers = craft and addon.ItemSources.makers(core, craft) or ""
        if makers ~= "" then
            return L.wish.makes:format(makers)
        elseif craft then
            return craft.name .. " " .. craft.rank
        end
    elseif way.kind == "quest" and data.questID then
        return display(addon.ItemSources.questName(data.questID, data.name))
    elseif way.kind == "reputation" and data.rank then
        local rank = addon.HomeAdvice.standingName(data.rank)
        return rank and L.wish.standing:format(display(data.name or ""), rank) or display(data.name or "")
    end
    return addon.EquipmentChoices.place(core, id, way)
end

--- A round badge with a number.
function Parts.badge(parent, size)
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetSize(size, size)
    Theme.disc(badge, size, dark, "ARTWORK", 0):SetPoint("CENTER")
    badge.fill = Theme.disc(badge, size - 3, colors.gold, "ARTWORK", 1)
    badge.fill:SetPoint("CENTER")
    badge.number = Theme.text(badge, size > 24 and "panel" or "meta", dark)
    badge.number:SetDrawLayer("OVERLAY")
    badge.number:SetPoint("CENTER", 0, 0)
    badge.number:SetShadowOffset(0, 0)
    function badge.set(_, number)
        badge:SetShown(number ~= nil)
        if number then
            badge.fill:SetVertexColor(unpack(number == 1 and colors.success or colors.gold))
            Theme.setText(badge.number, tostring(number))
        end
    end
    return badge
end

--- The icon of a piece; `slot:set(id, number)` shows its step in the corner.
function Parts.icon(parent, size, onClick)
    local slot = Theme.itemSlot(parent, size)
    slot.compareTooltip = true
    slot.badge = Parts.badge(slot, 20)
    slot.badge:SetPoint("CENTER", slot, "BOTTOMRIGHT", -2, 2)
    slot.badge:Hide()
    addon.Widgets.setItemClick(slot, onClick and function()
        if slot.id then
            onClick(slot.id)
        end
    end)
    function slot.set(_, id, number)
        slot.id = id
        Theme.setItemSlot(slot, id)
        slot.badge:set(number)
        if number == 1 then
            Theme.setOutline(slot.edges, colors.success)
        end
    end
    function slot.resize(_, value)
        slot:SetSize(value, value)
        slot.itemIcon:SetSize(value - 2, value - 2)
    end
    return slot
end

local function fitButton(button, margin)
    button:SetWidth(math.ceil(Theme.textWidth(button.label, 7)) + margin)
end

--- A card with the icon, the name, where it is and what can be done. card:set{
--- id, text, button = { caption, onClick }, followed, onPause, onDrop }.
function Parts.card(parent, core, open)
    local card = CreateFrame("Frame", nil, parent)
    card:SetHeight(Parts.cardHeight)
    Theme.rectangle(card, Parts.ground):SetAllPoints()
    Theme.outline(card, colors.panelEdge)
    card.icon = Parts.icon(card, 42, open)
    card.icon:SetPoint("LEFT", 10, 0)
    card.name = Parts.line(card, "body", colors.text)
    card.text = Parts.line(card, "meta", colors.secondary)
    card.button = Theme.actionButton(card, "secondary", "", 90, function()
        card.run()
    end, 28)
    card.follow = Theme.link(card, L.wish.following, function()
        card.data.onPause()
    end)
    card.follow.label:SetTextColor(unpack(colors.successText))
    Theme.hint(card.follow, L.wish.pause, { L.wish.pauseHint })
    card.sign = Theme.icon(card, "check", 14, colors.successText)
    card.sign:SetPoint("RIGHT", card.follow, "LEFT", -4, 0)
    card.drop = Theme.iconButton(card, "close", L.wish.dropHint, 15, function()
        card.data.onDrop()
    end)
    card.drop:SetPoint("TOPRIGHT", -2, -2)
    function card.set(_, data)
        card.data = data
        card.icon:set(data.id)
        Theme.setText(card.name, Parts.name(core, data.id))
        card.name:SetTextColor(unpack(Parts.quality(data.id)))
        Theme.setText(card.text, data.text or "")
        local edge = 12
        card.drop:SetShown(data.onDrop ~= nil)
        card.follow:SetShown(data.followed == true)
        card.sign:SetShown(data.followed == true)
        card.button:SetShown(data.button ~= nil)
        local side
        if data.button then
            card.run = data.button[2]
            Theme.setText(card.button, data.button[1])
            fitButton(card.button, 28)
            side = card.button
        elseif data.followed then
            fitButton(card.follow, 2)
            side = card.follow
        end
        local taken = edge
        if side then
            side:ClearAllPoints()
            side:SetPoint("RIGHT", -edge, 0)
            taken = edge + side:GetWidth() + (data.followed and 24 or 10)
        end
        for text, y in pairs({ [card.name] = 9, [card.text] = -10 }) do
            text:ClearAllPoints()
            text:SetPoint("LEFT", 62, y)
            text:SetPoint("RIGHT", -taken, y)
        end
        card.taken = taken
        card:fit()
    end
    --- Once more when the card changes width.
    function card.fit()
        local room = (card:GetWidth() or 0) - 62 - card.taken
        Theme.fitText(card.name, card.name:GetText(), "body", room)
        Theme.fitText(card.text, card.text:GetText(), "meta", room)
    end
    return card
end

--- Keeps as many `make(index)` in `list` as asked and hides the others.
function Parts.pool(list, count, make)
    for index = 1, math.max(count, #list) do
        list[index] = list[index] or make(index)
        list[index]:SetShown(index <= count)
    end
end

--- One line for each member that looks for something in a place.
function Parts.seekerLines(core, seekers)
    local lines = {}
    for index = 1, math.min(8, #seekers) do
        local row, names = seekers[index], {}
        for place, id in ipairs(row.items) do
            names[place] = Parts.name(core, id)
        end
        lines[index] = { display(row.name), table.concat(names, ", ") }
    end
    return lines
end

--- "2 gildani cercano pezzi qui".
function Parts.seeking(count)
    return count == 1 and L.wish.seekingOne or L.wish.seekingMany:format(count)
end

--- "A, B e C", or "A, B e altri 3" past `most` names (three).
function Parts.listed(names, most)
    local W, count = L.bis, #names
    if count > (most or 3) then
        return W.andLast:format(table.concat(names, ", ", 1, 2), W.others:format(count - 2))
    elseif count > 1 then
        return W.andLast:format(table.concat(names, ", ", 1, count - 1), names[count])
    end
    return names[1] or ""
end

--- The picture of a step, for Art.banner.
function Parts.subject(step)
    return step.climb and { file = addon.Art.picture("BannerProgression") }
        or step.dungeon and addon.Art.dungeonSubject(step.dungeon)
        or { zone = step.zone }
end

--- "Serve per Scholomance e Stratholme", of a level to reach.
function Parts.climbFor(core, step)
    local names = {}
    for index, place in ipairs(step.unlocks) do
        names[index] = Parts.place(core, place)
    end
    return L.bis.climbFor:format(Parts.listed(names))
end

--- "3 pezzi per te".
function Parts.forYou(count)
    return count == 1 and L.bis.forYouOne or L.bis.forYou:format(count)
end

--- What a step gives: pieces to wear, pieces only to hand in for the ones to
--- wear, or both. `full` says what they are handed in for.
function Parts.gives(step, full)
    local W, handIn = L.bis, 0
    for _, fact in ipairs(step.pieces) do
        handIn = handIn + (fact.target and 1 or 0)
    end
    local wear = #step.pieces - handIn
    if handIn == 0 then
        return Parts.forYou(wear)
    elseif wear > 0 then
        return Parts.forYou(wear) .. " · " .. W.handInToo:format(handIn)
    end
    local text = handIn == 1 and W.handInOne or W.handIn:format(handIn)
    return full and W.handInFor:format(text) or text
end

--- The piece the player wears in the end: of one that is only handed in, the
--- one it becomes.
function Parts.final(fact)
    return fact.target or fact.id
end

--- The name of a piece in the color of its quality, for the middle of a text.
function Parts.colored(core, id)
    return Theme.colored(Parts.name(core, id), Parts.quality(id))
end

--- What stands between the character and a piece, in the few words of a cell.
function Parts.short(core, fact)
    local way, W = fact.way, L.bis
    local data = way and type(way.data) == "table" and way.data or {}
    if fact.group == "chain" then
        return W.shortChain:format(fact.cost.part)
    elseif fact.group == "reals" then
        return W.shortReals:format(fact.cost.price)
    elseif fact.group == "craft" then
        return W.craft
    elseif fact.group == "market" then
        return W.market
    elseif way and way.kind == "reputation" and data.rank then
        return L.wish.standing:format(
            display(data.name or ""),
            addon.HomeAdvice.standingName(data.rank) or ""
        )
    elseif fact.dungeon then
        return Parts.place(core, fact)
    end
    return Parts.source(core, fact)
end

--- "Tharok, Gromka e altri 2"; who is online comes first.
function Parts.names(rows, limit)
    local names = {}
    for index = 1, math.min(limit, #rows) do
        names[index] = display(rows[index].name)
    end
    local text = table.concat(names, ", ")
    return #rows > limit and L.wish.more:format(text, #rows - limit) or text
end
