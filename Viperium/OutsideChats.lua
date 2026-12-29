local _, addon = ...
-- The whispers with the players outside the guild, as the conversations of the
-- page: what the player sends, always from a click, and what they answer.
local Model, Signal = addon.OutsideModel, addon.SignalModel
local Search = addon.OutsideSearch

local maxChats, maxLines = 20, 40

--- The language of what outsiders read: Italian on an Italian client, else
--- English.
function Search:words()
    local locale = self.platform:read(self.platform.api.GetLocale)
    return addon.L.outsideWhispers[locale == "itIT" and "itIT" or "enUS"]
end

local function whisper(self, name, text)
    local chat, key = self.platform.api.C_ChatInfo, Model.nameKey(name)
    text = Model.plainText(text)
    if not key or not text then
        return "outsideNoText"
    elseif self:locked() then
        return "outsideLocked"
    end
    local send = chat and chat.SendChatMessage or self.platform.api.SendChatMessage
    if type(send) ~= "function" or not pcall(send, text, "WHISPER", nil, name) then
        return "outsideNotSent"
    end
    return nil, text
end

function Search:chat(target)
    for index, chat in ipairs(self.chats) do
        if chat.key == target.key then
            return chat, index
        end
    end
    local chat = { key = target.key, name = target.name, lines = {}, unread = 0 }
    table.insert(self.chats, 1, chat)
    self.chats[maxChats + 1] = nil
    return self:describe(chat, target)
end

function Search.describe(_, chat, target)
    for _, field in ipairs({ "classID", "level", "area", "near", "roles" }) do
        if target[field] ~= nil then
            chat[field] = target[field]
        end
    end
    return chat
end

local function addLine(self, chat, own, text)
    chat.lines[#chat.lines + 1] = { own = own, text = text }
    if #chat.lines > maxLines then
        table.remove(chat.lines, 1)
    end
    for index, other in ipairs(self.chats) do
        if other == chat then
            table.insert(self.chats, 1, table.remove(self.chats, index))
            break
        end
    end
end

local function send(self, chat, text)
    local failure, sent = whisper(self, chat.name, text)
    if failure then
        return failure
    end
    addLine(self, chat, true, sent)
    -- The client repeats what it sent, in order: those copies are not new lines.
    chat.echo = chat.echo or {}
    chat.echo[#chat.echo + 1] = sent
    return nil
end

--- Sends one line of a conversation, from a click or the return key. The first
--- to somebody new is a contact, with the pause of the others.
function Search:say(chat, text)
    local contact = #chat.lines == 0 and not self:state(chat.key) and Model.plainText(text)
    if contact and self:paused() then
        return "outsidePause"
    end
    return send(self, chat, text)
end

function Search.seen(_, chat)
    chat.unread = 0
end

function Search:unreadCount()
    local count = 0
    for _, chat in ipairs(self.chats) do
        count = count + chat.unread
    end
    return count
end

--- The first words of a conversation with a listed player, for the player to
--- read and send.
function Search:greeting()
    local row = self.core.groups:get(self.key)
    return row and self:words().hello:format(self.core.groups:label(row)) or ""
end

--- Asks the leader of a listed group for a place, from a click.
function Search:ask(listing)
    local row, words = self.core.groups:get(self.key), self:words()
    if not row or not self.core:verified() then
        return "signalUnavailable"
    elseif self:state(listing.key) then
        return "outsideAsked"
    elseif not self:leads() then
        return "outsideLeader"
    elseif self:paused() then
        return "outsidePause"
    end
    local role
    local open = Model.open(listing)
    for _, entry in ipairs(Signal.roles) do
        if not role and Signal.hasRole(self:offered(), entry.bit) and open[entry.name] > 0 then
            role = words.roles[entry.name]
        end
    end
    local seats, dungeon = #self:party() + 1, self.core.groups:label(row)
    local text = seats > 1 and words.askMany:format(seats, dungeon)
        or role and words.ask:format(role, self.core.groups:level() or 0, dungeon)
        or words.askAny:format(self.core.groups:level() or 0, dungeon)
    local chat = self:chat(listing)
    local failure = send(self, chat, text)
    if failure then
        return failure
    end
    self.asked[listing.key] = { kind = "asked", at = self:now(), search = self.key }
    return "outsideAsked"
end

--- A whisper the client reports. Only who was found, asked or invited here
--- opens a conversation, or anyone outside the guild while the group is
--- listed, and only while the player searches. Returns true when something new
--- is to be shown.
function Search:heard(text, name, own)
    local key = Model.nameKey(name)
    text = Model.plainText(text)
    if not key or not text then
        return false
    end
    local chat, listing
    for _, entry in ipairs(self.chats) do
        chat = entry.key == key and entry or chat
    end
    if own then
        if not chat then
            return false
        end
        for index, sent in ipairs(chat.echo or {}) do
            if sent == text then
                table.remove(chat.echo, index)
                return false
            end
        end
        addLine(self, chat, true, text)
        return true
    end
    -- Once the search is over, a whisper is only one of the chat.
    if not self:current() then
        return false
    end
    for _, entry in pairs(self.listings) do
        listing = entry.key == key and entry or listing
    end
    local roster = self.core.roster
    local guild = roster ~= nil and roster.byName[key] ~= nil
    if not chat and (guild or not (listing or self.asked[key] or self:listed())) then
        return false
    end
    chat = chat or self:chat({ key = key, name = name })
    if listing then
        self:describe(chat, listing)
    end
    addLine(self, chat, false, text)
    chat.unread = chat.unread + 1
    return true, true
end
