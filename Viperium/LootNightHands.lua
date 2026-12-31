local _, addon = ...
-- The hand-over of the loot and the lines for who has no addon. A piece that
-- cannot be given from the body stays "to hand over" until a trade.
local Night, Group = addon.LootNight, addon.LootGroup
local text = addon.L.lootNight

local wait = 4 -- seconds the client has to take a piece away from the body

-- The slot of the open body with a piece, nil when it is not there.
local function slotOf(self, piece)
    for _, row in ipairs(self.body or {}) do
        if row.item == piece.item and (not piece.source or not row.source or piece.source == row.source) then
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
    local member = self:group().byGuid[piece.target]
    local slot = slotOf(self, piece)
    self.refused = nil
    if member and slot then
        -- Before asking: the client may answer at once.
        self.waitingHand = { slot = slot, piece = id, at = self.platform:time() }
        if Group.give(self.platform, slot, member) then
            return "body"
        end
        self.waitingHand = nil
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
    local hand = self.waitingHand
    if hand and hand.slot == slot then
        self.waitingHand = nil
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
    if self.waitingHand and now - self.waitingHand.at > wait then
        -- Too far, bags full or a piece one may have only once.
        self.refused = self.waitingHand.piece
        self.waitingHand = nil
        self:changed()
    end
end

--- What happens in a trade: both accepted, then the client says it is done.
function Night:tradeEvent(event, first, second)
    if event == "TRADE_ACCEPT_UPDATE" then
        if first == 1 and second == 1 then
            local partner, items = Group.trading(self.platform)
            self.trading = { partner = partner, items = items, at = self.platform:time() }
        end
    elseif event == "TRADE_SHOW" or event == "TRADE_REQUEST_CANCEL" then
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
            about = text.chat.hard
        elseif piece.kind == "S" then
            about = text.chat.soft:format(names(self, piece.holders or {}))
        end
        say(self, link(self, piece) .. " " .. about)
    end
end

function Night:tellComing(piece, roll)
    if roll.mode == "S" then
        say(self, text.chat.comingSoft:format(link(self, piece), names(self, piece.holders)), true)
    else
        say(self, text.chat.coming:format(link(self, piece)), true)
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

function Night:tellOutcome(piece)
    local outcome = self.outcome
    if outcome.code == "T" then
        return
    elseif outcome.code ~= "W" then
        say(self, text.chat[outcome.code == "H" and "byHand" or "nobody"]:format(link(self, piece)), true)
        return
    end
    for _, guid in ipairs(outcome.winners) do
        local value
        for _, row in ipairs(outcome.rows) do
            value = row.guid == guid and row.value or value
        end
        local name = self:nameOf(guid)
        if value and not outcome.byHand then
            say(self, text.chat.won:format(link(self, piece), name, value), true)
        else
            say(self, text.chat.given:format(link(self, piece), name), true)
        end
    end
end
