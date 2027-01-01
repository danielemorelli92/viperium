local _, addon = ...
-- The hand-over of the loot and the lines for who has no addon. A piece that
-- cannot be given from the body stays "to hand over" until a trade.
local Night, Group = addon.LootNight, addon.LootGroup
local text = addon.L.lootNight

local wait = 4 -- seconds the client has to take a piece away from the body

-- The slot of the open body with a piece, nil when it is not there. A slot that
-- the client is already giving away is not for an equal piece.
local function slotOf(self, piece)
    for _, row in ipairs(self.body or {}) do
        if
            row.item == piece.item
            and not (self.hands and self.hands[row.slot])
            and (not piece.source or not row.source or piece.source == row.source)
        then
            return row.slot
        end
    end
end

--- Hands a piece over: from the open body, else by opening a trade. Returns what
--- happens: "body", "trade", "own" or "later".
function Night:handOver(id)
    local piece = self:data() and self:data().pieces[id]
    if not self:gives() or not piece or piece.state ~= "W" then
        return "later"
    end
    self:tellGiven(piece)
    self.hands = self.hands or {}
    for _, hand in pairs(self.hands) do
        if hand.piece == id then
            return "body"
        end
    end
    local member = self:group().byGuid[piece.target]
    local slot = slotOf(self, piece)
    self.refused = nil
    if member and slot then
        -- Before asking: the client may answer at once.
        self.hands[slot] = { piece = id, at = self.platform:time() }
        if Group.give(self.platform, slot, member) then
            return "body"
        end
        self.hands[slot] = nil
    end
    if piece.target == self.core.character then
        if slot then
            return "later"
        end
        self:handed(id)
        return "own"
    elseif member and Group.trade(self.platform, member) then
        return "trade"
    end
    return "later"
end

--- A piece has reached who it goes to.
function Night:handed(id)
    local piece = self:data() and self:data().pieces[id]
    if piece and piece.state == "W" and self:gives() then
        piece.state, piece.done = "D", self.platform:serverTime()
        self:write(piece)
    end
end

--- Seconds left to trade a piece.
function Night:timeLeft(piece)
    local at = self.platform:serverTime() or piece.at
    return math.max(0, piece.at + Night.tradeTime - at)
end

--- The pieces still to hand over, the first to run out before.
function Night:toHand()
    local list = {}
    for _, piece in ipairs(self:pieces()) do
        if piece.state == "W" then
            list[#list + 1] = piece
        end
    end
    return list
end

function Night:slotCleared(slot)
    local hand = self.hands and slot and self.hands[slot]
    if hand then
        self.hands[slot] = nil
        self:handed(hand.piece)
    end
    for index, row in ipairs(self.body or {}) do
        if row.slot == slot then
            table.remove(self.body, index)
            break
        end
    end
end

function Night:tickHands(now)
    for slot, hand in pairs(self.hands or {}) do
        if now - hand.at > wait then
            -- Too far, bags full or a piece one may have only once.
            self.refused, self.hands[slot] = hand.piece, nil
            self:changed()
        end
    end
end

--- What happens in a trade: somebody accepts, then the client says it is done.
--- It tells both together only when the player accepts after the other one.
function Night:tradeEvent(event, first, second)
    if event == "TRADE_ACCEPT_UPDATE" then
        if first == 1 or second == 1 then
            local partner, items = Group.trading(self.platform)
            self.trading = { partner = partner, items = items, at = self.platform:time() }
        end
    elseif
        event == "TRADE_SHOW"
        or event == "TRADE_REQUEST_CANCEL"
        or event == "TRADE_PLAYER_ITEM_CHANGED"
        or event == "TRADE_TARGET_ITEM_CHANGED"
    then
        self.trading = nil
    elseif event == "UI_INFO_MESSAGE" then
        local done = self.platform.api.LE_GAME_ERR_TRADE_COMPLETE
        local trading = self.trading
        if not (done and first == done and trading and self.platform:time() - trading.at < 15) then
            return
        end
        self.trading = nil
        for _, piece in ipairs(self:toHand()) do
            local member = self:group().byGuid[piece.target]
            if member and member.key == trading.partner and (trading.items[piece.item] or 0) > 0 then
                trading.items[piece.item] = trading.items[piece.item] - 1
                self:handed(piece.id)
            end
        end
    end
end

-- The chat, for who has no addon ----------------------------------------------------------------------

local function link(self, piece)
    local whole = self.links and self.links[piece.item]
    local api = self.platform.api
    if not whole and api.C_Item then
        local ok, _, found = pcall(api.C_Item.GetItemInfo, piece.item)
        whole = ok and self.platform:plain(found) or nil
    end
    return type(whole) == "string" and whole
        or addon.NameCatalog.itemName(self.platform, piece.item)
        or "item:" .. piece.item
end

local function names(self, list)
    local words, size = {}, 0
    for index, guid in ipairs(list) do
        local name = self:nameOf(guid)
        size = size + #name + 2
        if size > 110 then
            words[#words + 1] = "+" .. #list - index + 1
            break
        end
        words[#words + 1] = name
    end
    return table.concat(words, ", ")
end

-- Writes a line, only when somebody in the group has no addon.
local function say(self, line, loud)
    if self:gives() and self:without() > 0 then
        Group.say(self.platform, line, loud)
    end
end

--- What a boss gave, one piece for each line.
function Night:tellList(id)
    local boss, list = self:data() and self:data().bosses[id], self:pieces(id)
    if not boss then
        return
    end
    say(self, text.chat.list:format(boss.name, #list))
    for _, piece in ipairs(list) do
        local about = text.chat.free
        if piece.kind == "H" then
            about = piece.holders and piece.holders[1] and text.chat.hardOf:format(names(self, piece.holders))
                or text.chat.hard
        elseif piece.kind == "S" then
            about = text.chat.soft:format(names(self, piece.holders or {}))
        end
        say(self, link(self, piece) .. " " .. about)
    end
end

-- In a raid the client may drop the lines that no click has asked for: what
-- matters is said when who gives the loot presses a button, this and tellGiven.
function Night:tellComing(piece, roll)
    local seconds = roll:lasting(self:seconds())
    if roll.mode == "S" then
        say(self, text.chat.comingSoft:format(link(self, piece), names(self, piece.holders), seconds), true)
    else
        say(self, text.chat.coming:format(link(self, piece), seconds), true)
    end
end

function Night:tellStart(piece, roll)
    if roll.tie then
        local list = {}
        for guid in pairs(roll.people) do
            list[#list + 1] = guid
        end
        table.sort(list)
        say(self, text.chat.tie:format(link(self, piece), names(self, list), roll.seconds), true)
    else
        say(self, text.chat.start:format(link(self, piece), roll.seconds), true)
    end
end

function Night:tellEnding(seconds)
    say(self, text.chat.ending:format(seconds))
end

--- A roll that gives the piece to nobody; tellGiven has the others.
function Night:tellOutcome(piece)
    local code = self.outcome.code
    if code == "N" or code == "H" then
        say(self, text.chat[code == "H" and "byHand" or "nobody"]:format(link(self, piece)), true)
    end
end

--- Who has a piece, once, at the click that hands it over.
function Night:tellGiven(piece)
    local key = self:data().id .. piece.target
    self.told = self.told or {}
    if self.told[piece.id] == key then
        return
    end
    self.told[piece.id] = key
    local name = self:nameOf(piece.target)
    if piece.value then
        say(self, text.chat.won:format(link(self, piece), name, piece.value), true)
    else
        say(self, text.chat.given:format(link(self, piece), name), true)
    end
end
