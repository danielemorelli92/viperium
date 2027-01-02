local _, addon = ...
local L, Theme, Phrases = addon.L, addon.Theme, addon.Phrases
local colors = Theme.colors

-- The message to a player, with the gamepad interface. There an addon that
-- opens the chat of the client leaves its mark on which chat line is active;
-- the client reads it as it gives the chat the focus, and from then on refuses
-- its own actions and blames the addon until a /reload. So the message is
-- chosen or written here, and leaves without opening the chat
-- (GameWindows.lua, docs/ADDON-RULES.md).
--
-- It opens on the ready-made sentences of the place it comes from; «Scrivi
-- altro…» turns it to the line and the letters. It also answers the last
-- whisper that arrived, from the key that gives the joystick to Viperium.
local Window = {
    most = 9, -- sentences
    answerable = 300, -- seconds after which a whisper waits no more
    waits = {}, -- the whispers to answer, one for each player, the last first
}
addon.WhisperWindow = Window

local WIDTH, PAD, HEADER, ROW = 560, 16, 64, 38
-- What the client takes in one message.
local LONGEST = 255

--- Closed by the player. A whisper left without an answer waits no more: the
--- key that opened it goes on to what is next.
function Window.dismiss()
    if Window.about and Window.about.text then
        Window.answered(Window.name)
    end
    Window.frame:Hide()
end

local function memberOf(name)
    local core = addon.GameWindows.core
    for _, member in ipairs(core and core.roster and core.roster.namedMembers or {}) do
        if member.target == name then
            return member
        end
    end
end

local function settings()
    local core = addon.GameWindows.core
    -- A rehearsal has a platform of its own, and nothing of it is saved.
    return core and core.platform == Window.platform and core.settings or nil
end

local function buildHeader(frame)
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    Theme.rectangle(header, colors.panelHeader, "BORDER"):SetAllPoints()
    Theme.line(header, "BOTTOM", colors.frame, 1, "ARTWORK")
    Window.close = Theme.iconButton(header, "close", L.guildLinkClose, 22, Window.dismiss)
    Window.close:SetPoint("TOPRIGHT", -8, -8)
    Window.token = Theme.roundAvatar(header, 40)
    Window.token:SetPoint("LEFT", PAD, 0)
    Window.token.dot:Hide()
    Window.token.dotEdge:Hide()
    Window.title = Theme.text(header, "bar", colors.goldBright)
    Window.title:SetJustifyH("LEFT")
    Window.title:SetWordWrap(false)
    Window.subject = Theme.text(header, "meta", colors.secondary)
    Window.subject:SetJustifyH("LEFT")
    Window.subject:SetWordWrap(false)
end

local function buildSentences(frame)
    local list = CreateFrame("Frame", nil, frame)
    list:SetPoint("TOPLEFT", PAD, -HEADER)
    list:SetPoint("TOPRIGHT", -PAD, -HEADER)
    -- What the other wrote, when this is the answer.
    list.quote = Theme.text(list, "body", colors.text)
    list.quote:SetPoint("TOPLEFT", 4, -14)
    list.quote:SetPoint("RIGHT", -4, 0)
    list.quote:SetJustifyH("LEFT")
    list.quote:SetWordWrap(true)
    if list.quote.SetMaxLines then
        list.quote:SetMaxLines(4)
    end
    list.recent = Theme.text(list, "meta", colors.goldTitle)
    list.recent:SetText(L.whisperRecent)
    list.others = Theme.text(list, "meta", colors.goldTitle)
    list.others:SetText(L.whisperOthers)
    list.rows = {}
    for index = 1, Window.most + 1 do
        local row = Theme.surface(list, function(self)
            if self.entry then
                Window.leave(self.entry.text, self.entry.template)
            else
                Window.write("")
            end
        end)
        row:SetHeight(ROW)
        Theme.roundSurface(row)
        row.fill:SetColorTexture(0, 0, 0, 0)
        row.label = Theme.text(row, "body", colors.text)
        row.label:SetPoint("LEFT", 12, 0)
        row.label:SetPoint("RIGHT", -12, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        list.rows[index] = row
    end
    Window.list = list
end

local function buildLine(frame)
    local line = CreateFrame("Frame", nil, frame)
    line:SetPoint("TOPLEFT", PAD, -(HEADER + PAD))
    line:SetPoint("TOPRIGHT", -PAD, -(HEADER + PAD))
    local field = Theme.textField(line, WIDTH - 2 * PAD, L.whisperHint, LONGEST)
    field:SetPoint("TOPLEFT")
    field:SetPoint("TOPRIGHT")
    field:SetScript("OnEscapePressed", Window.dismiss)
    field:SetScript("OnEnterPressed", Window.send)
    line.letters = addon.Letters.board(line, "write", L.whisperSend, Window.send)
    line.letters:SetPoint("TOP", 0, -48)
    Window.button = line.letters.done
    line:SetHeight(48 + line.letters:GetHeight())
    Window.line, Window.field = line, field
    -- What the joystick does while the letters are there, beside A and B.
    local function key(caption, act)
        return {
            caption,
            function()
                act(field)
                line.letters:draw()
            end,
            again = true,
        }
    end
    Window.other = {
        PAD4 = {
            L.whisperWrite,
            function()
                Window.write("")
            end,
        },
    }
    Window.keys = {
        PAD3 = key(L.letters.erase, addon.Letters.erase),
        PAD4 = key(L.letters.space, addon.Letters.space),
    }
end

local function build()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    Theme.overPages(frame)
    frame:SetWidth(WIDTH)
    frame:SetPoint("CENTER")
    frame:EnableMouse(true)
    Theme.solid(frame)
    Theme.raise(frame, colors.window)
    buildHeader(frame)
    buildSentences(frame)
    buildLine(frame)
    Window.status = Theme.text(frame, "body", colors.goldTitle)
    Window.status:SetPoint("BOTTOMLEFT", PAD, 12)
    Window.status:SetPoint("RIGHT", -PAD, 0)
    Window.status:SetJustifyH("LEFT")
    Window.status:SetWordWrap(false)
    frame:SetScript("OnHide", function()
        Window.field:ClearFocus()
    end)
    -- Each message begins from its first sentence.
    frame.fresh = true
    Window.frame = frame
end

-- The heights follow what is shown; the line at the foot is for a refusal.
local function size(content)
    Window.frame:SetHeight(HEADER + content + (Window.status:GetText() ~= "" and 40 or PAD))
end

local function refuse(text)
    Theme.setText(Window.status, text)
    size(Window.content or 0)
end

local function head(name, about)
    local member = memberOf(name)
    local shown = addon.Widgets.display(name:match("^[^%-]+") or name)
    local color = member and Theme.classColor(member.classID) or colors.goldBright
    Theme.setText(Window.title, L.whisperTo:format(Theme.colored(shown, color)))
    Window.token:SetShown(member ~= nil)
    if member then
        Theme.setRoundAvatar(Window.token, shown, color)
        addon.Art.setPortrait(Window.token, member.classID)
    end
    local subject = about.text and L.whisperAnswer or Phrases.subject(about)
    Theme.setText(Window.subject, subject or "")
    Window.subject:SetShown(subject ~= nil)
    local left = member and PAD + 52 or PAD
    Window.title:ClearAllPoints()
    Window.title:SetPoint("LEFT", left, subject and 10 or 0)
    Window.title:SetPoint("RIGHT", -40, subject and 10 or 0)
    Window.subject:ClearAllPoints()
    Window.subject:SetPoint("LEFT", left, -13)
    Window.subject:SetPoint("RIGHT", -PAD, -13)
end

local function drawSentences(about, text)
    local list = Window.list
    local entries, recent = Phrases.list(about, settings())
    if text and text ~= "" then
        -- What the page itself proposes goes before everything.
        table.insert(entries, recent + 1, { text = Phrases.fill("{text}", { text = text }) or text })
    end
    local y = 10
    list.quote:SetShown(about.text ~= nil)
    if about.text then
        list.quote:SetText("«" .. addon.Widgets.display(about.text) .. "»")
        y = y + math.ceil(list.quote:GetStringHeight()) + 18
    end
    list.recent:SetShown(recent > 0)
    list.others:SetShown(recent > 0 and #entries > recent)
    local function title(region)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", 4, -y - 6)
        y = y + 28
    end
    for index, row in ipairs(list.rows) do
        local entry = index <= Window.most and entries[index] or nil
        local other = index == math.min(#entries, Window.most) + 1
        if index == 1 and recent > 0 then
            title(list.recent)
        elseif index == recent + 1 and recent > 0 and entry then
            title(list.others)
        end
        row.entry, row.verb = entry, entry and L.whisperSend or L.gamepadPage.write
        row:SetShown(entry ~= nil or other)
        if entry or other then
            Theme.setText(row.label, entry and entry.text or L.whisperWrite)
            row.label:SetTextColor(unpack(entry and colors.text or colors.goldTitle))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            row:SetPoint("RIGHT")
            y = y + ROW + 4
        end
    end
    list:SetHeight(y)
    return y
end

--- The sentences; from the letters B comes back to them.
function Window.choose()
    Window.frame.pad, Window.frame.nearest, Window.frame.stepBack = Window.other, nil, nil
    Window.field:ClearFocus()
    Window.line:Hide()
    Window.list:Show()
    Theme.setText(Window.status, "")
    Window.content = drawSentences(Window.about, Window.proposed)
    size(Window.content)
end

--- Opens the message to `name`. `about` says where it comes from (Phrases.lua),
--- or carries the `text` of the whisper it answers; `text` is a sentence that
--- the page proposes.
function Window.open(platform, name, text, about)
    if not Window.frame then
        build()
    end
    Window.platform, Window.name = platform, name
    about = about or { kind = "profile" }
    Theme.setText(Window.status, "")
    head(name, about)
    Window.field:SetText("")
    Window.about, Window.proposed = about, text
    Window.choose()
    Window.frame:Show()
end

--- «Scrivi altro…»: the line, with the letters under it.
function Window.write(text)
    Window.list:Hide()
    Window.line:Show()
    Window.field:SetText(text or "")
    Window.line.letters:show(Window.field)
    Window.frame.pad, Window.frame.nearest = Window.keys, true
    Window.frame.stepBack, Window.frame.begin = Window.choose, Window.line.letters.pad.middle
    Theme.setText(Window.status, "")
    Window.content = Window.line:GetHeight() + PAD
    size(Window.content)
    Theme.focus(Window.field)
end

--- A message leaves, and the chat shows it by itself.
function Window.leave(text, template)
    local chat = Window.platform.api.C_ChatInfo
    local send = chat and chat.SendChatMessage or Window.platform.api.SendChatMessage
    local locked = chat and chat.InChatMessagingLockdown
    if
        type(send) ~= "function"
        or locked and Window.platform:read(locked) == true
        or not pcall(send, text, "WHISPER", nil, Window.name)
    then
        return refuse(L.whisperFailed)
    end
    if template then
        Phrases.remember(settings(), template)
    end
    Window.answered(Window.name)
    Window.field:SetText("")
    Window.frame:Hide()
end

--- Enter or the button, from the line.
function Window.send()
    local text = (Window.field:GetText() or ""):match("^%s*(.-)%s*$")
    if text ~= "" then
        Window.leave(text)
    end
end

-- The answer to a whisper ------------------------------------------------------

--- A whisper arrived: it can be answered for a while. Nothing of it is saved.
--- Returns false for one that the client keeps for itself.
function Window.heard(platform, name, text)
    if type(name) ~= "string" or name == "" or type(text) ~= "string" then
        return false
    end
    Window.answered(name)
    table.insert(
        Window.waits,
        1,
        { platform = platform, name = name, text = text, at = platform:time() or 0 }
    )
    return true
end

--- Somebody was written to, from here or from the chat.
function Window.answered(name)
    for index = #Window.waits, 1, -1 do
        if Window.waits[index].name == name then
            table.remove(Window.waits, index)
        end
    end
end

--- The whisper that waits for an answer, the last to arrive.
function Window.waiting()
    for index = #Window.waits, 1, -1 do
        local wait = Window.waits[index]
        if (wait.platform:time() or 0) - wait.at > Window.answerable then
            table.remove(Window.waits, index)
        end
    end
    return Window.waits[1]
end

--- Opens the sentences to answer it.
function Window.answer()
    local last = Window.waiting()
    if last then
        Window.open(last.platform, last.name, nil, { kind = "reply", text = last.text })
    end
    return last ~= nil
end
