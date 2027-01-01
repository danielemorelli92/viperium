local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors

-- Writing without a keyboard. For a search the letters are on the left, lit
-- only where a name goes on with them, and what was found on the right, so that
-- two or three presses are enough. For a text there are all of them, with the
-- words that begin in the same way. The text lives in the field of the page,
-- which hears each letter as if it was typed; the chat is never touched.
local Letters = { key = 58, small = 46, gap = 8, results = 8, words = 4 }
addon.Letters = Letters

-- The last letter of a text, which may be of two bytes.
local last = "[%z\1-\127\194-\244][\128-\191]*$"

-- The text of a field ----------------------------------------------------------

--- Writes in a field for the player. The views that only follow what is typed
--- ask Theme.typed.
function Letters.write(field, text)
    local limit = field.letterLimit
    while limit and #text > limit do
        text = text:gsub(last, "")
    end
    field.byJoystick = true
    field:SetText(text)
    -- A field that is never on screen may not hear of it from the client.
    if field.wrote then
        field.wrote(field)
    end
end

local function add(field, letters)
    local text = field:GetText() or ""
    -- A sentence begins with a capital; the searches do not mind.
    local start = text == "" or text:find("[%.%?!]%s*$")
    Letters.write(field, text .. (start and letters or Letters.lower(letters)))
end

local above = 100 -- the frame level of the letters, higher than any page is deep
local small = { ["À"] = "à", ["È"] = "è", ["É"] = "é", ["Ì"] = "ì", ["Ò"] = "ò", ["Ù"] = "ù" }

function Letters.lower(text)
    return (text:lower():gsub("[\195][\128-\191]", small))
end

function Letters.erase(field)
    Letters.write(field, ((field:GetText() or ""):gsub(last, "")))
end

function Letters.space(field)
    Letters.write(field, (field:GetText() or "") .. " ")
end

--- One more or one less in a field of numbers; held, it runs.
function Letters.number(field, step, pace)
    local value = (tonumber(field:GetText()) or 0) + step * (pace or 1) * (field.step or 1)
    local limit = field.letterLimit
    value = math.max(0, math.min(value, limit and 10 ^ limit - 1 or 99999))
    Letters.write(field, ("%d"):format(value))
end

-- The words that begin as the one being written: of the guild, the dungeons,
-- then the common ones.
local function words(field)
    local text = field:GetText() or ""
    local begun = text:match("([^%s%.,%?!':]+)$")
    local found, seen = {}, {}
    if not begun then
        return found
    end
    local key = addon.NameCatalog.key(begun)
    local function look(word)
        if #found >= Letters.words or type(word) ~= "string" or seen[word] then
            return
        end
        if #word > #begun and addon.NameCatalog.key(word):sub(1, #key) == key then
            seen[word] = true
            found[#found + 1] = word
        end
    end
    local core = addon.GameWindows.core
    for _, member in ipairs(core and core.roster and core.roster.namedMembers or {}) do
        look(member.target and member.target:match("^[^%-]+"))
    end
    for _, entry in ipairs(addon.DungeonCatalogue.journal()) do
        look(entry.name)
    end
    for _, word in ipairs(L.letters.common) do
        look(word)
    end
    return found, #begun
end

-- The keys ---------------------------------------------------------------------

local function surface(parent, width, height, onClick, font)
    local key = Theme.surface(parent, onClick)
    key:SetSize(width, height)
    Theme.roundSurface(key, colors.divider)
    key.label = Theme.text(key, font or "bar", colors.text)
    key.label:SetPoint("CENTER")
    key.label:SetJustifyH("CENTER")
    return key
end

local function light(key, on)
    key:SetEnabled(on)
    key.fill:SetColorTexture(unpack(on and colors.selected or colors.well))
    key.label:SetTextColor(unpack(on and colors.text or colors.muted))
    key.label:SetAlpha(on and 1 or 0.4)
    Theme.setOutline(key.edges, on and colors.goldTitle or colors.divider)
end

local rows = {
    search = { "ABCDEFG", "HIJKLMN", "OPQRSTU", "VWXYZ" },
    write = { "1234567890", "ABCDEFGHIJ", "KLMNOPQRST", "UVWXYZÀÈÉÌ", "ÒÙ.,?!':/-" },
    number = { "12345", "67890" },
}

--- The keys of a kind on `parent`; `act` runs after each of them.
local function keys(parent, kind, act)
    local pad = CreateFrame("Frame", nil, parent)
    pad.list = {}
    local size = kind == "search" and Letters.key or Letters.small
    local wide = 0
    for line, row in ipairs(rows[kind]) do
        local x = 0
        for letter in row:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            local key = surface(pad, size, size, function()
                add(pad.field, letter)
                act()
            end)
            key.label:SetText(letter)
            key.letter, key.verb = letter, L.letters.add:format(letter)
            key:SetPoint("TOPLEFT", x, -(line - 1) * (size + Letters.gap))
            pad.list[#pad.list + 1] = key
            pad.middle = letter == "E" and key or pad.middle
            x = x + size + Letters.gap
        end
        wide = math.max(wide, x - Letters.gap)
    end
    pad:SetSize(wide, #rows[kind] * (size + Letters.gap) - Letters.gap)
    return pad
end

--- A board to write a text: what suggests the words, the letters and the key
--- that ends it. `done` runs on that key. Used here and by WhisperWindow.lua.
function Letters.board(parent, kind, caption, done)
    local board = CreateFrame("Frame", nil, parent)
    board.chips = {}
    local function act()
        board:draw()
    end
    board.pad = keys(board, kind, act)
    local width = math.max(board.pad:GetWidth(), 300)
    local top = kind == "write" and 40 or 0
    board.pad:SetPoint("TOP", 0, -top)
    for index = 1, kind == "write" and Letters.words or 0 do
        local chip
        chip = surface(board, (width - 3 * Letters.gap) / 4, 32, function()
            local text = board.field:GetText() or ""
            Letters.write(board.field, text:sub(1, #text - board.begun) .. chip.word .. " ")
            act()
        end, "body")
        chip.label:SetPoint("LEFT", 6, 0)
        chip.label:SetPoint("RIGHT", -6, 0)
        chip.label:SetWordWrap(false)
        chip.verb = L.letters.take
        chip:SetPoint("TOPLEFT", (index - 1) * (chip:GetWidth() + Letters.gap), 0)
        board.chips[index] = chip
    end
    local under = top + board.pad:GetHeight() + Letters.gap
    board.space = surface(board, width * 0.6 - Letters.gap, 36, function()
        Letters.space(board.field)
        act()
    end)
    board.space.label:SetText(L.letters.space)
    board.space.verb = L.letters.space
    board.space:SetPoint("TOPLEFT", 0, -under)
    board.space:SetShown(kind == "write")
    board.done = Theme.actionButton(board, "primary", caption, width * 0.4, done, 36)
    board.done:SetPoint("TOPRIGHT", 0, -under)
    board:SetSize(width, under + 36)

    function board.show(_, field)
        board.field, board.pad.field = field, field
        board:Show()
        board:draw()
    end
    function board.draw()
        local found
        found, board.begun = words(board.field)
        for index, chip in ipairs(board.chips) do
            chip.word = found[index]
            chip:SetShown(chip.word ~= nil)
            chip.label:SetText(chip.word or "")
        end
        if board.changed then
            board.changed()
        end
    end
    return board
end

-- The ready notes of a field, put in and taken out of its text.
local function notesBoard(parent, changed, write)
    local board = CreateFrame("Frame", nil, parent)
    board:SetWidth(460)
    board.rows = {}
    local function row(index, onClick)
        local control = surface(board, 460, 40, onClick, "body")
        control.label:ClearAllPoints()
        control.label:SetPoint("LEFT", 14, 0)
        control:SetPoint("TOPLEFT", 0, -(index - 1) * 46)
        board.rows[index] = control
        return control
    end
    function board.show(_, field)
        board.field = field
        for index, note in ipairs(field.notes) do
            local control = board.rows[index]
                or row(index, function(self)
                    local text = board.field:GetText() or ""
                    local from, to = text:find(self.note, 1, true)
                    if from then
                        text = text:sub(1, from - 1) .. text:sub(to + 1)
                    else
                        text = text .. " " .. self.note
                    end
                    Letters.write(board.field, (addon.trim(text):gsub("%s+", " ")))
                    board:draw()
                end)
            control.note = note
            control.label:SetText(note)
            control:Show()
        end
        for index = #field.notes + 1, #board.rows do
            board.rows[index]:Hide()
        end
        local y = #field.notes * 46
        board.other = board.other or surface(board, 460, 40, write, "body")
        board.other.label:SetText(L.letters.write)
        board.other.verb = L.gamepadPage.write
        board.other:SetPoint("TOPLEFT", 0, -y)
        board:SetHeight(y + 40)
        board:Show()
        board:draw()
    end
    function board.draw()
        local text = board.field:GetText() or ""
        for _, control in ipairs(board.rows) do
            if control:IsShown() then
                local chosen = text:find(control.note, 1, true) ~= nil
                control.fill:SetColorTexture(unpack(chosen and colors.selected or colors.surface))
                Theme.setOutline(control.edges, chosen and colors.goldTitle or colors.divider)
                control.selected = chosen
                control.verb = chosen and L.letters.remove or L.letters.put
            end
        end
        changed()
    end
    return board
end

-- The sheet over the window ------------------------------------------------------

local function result(card, index)
    local row = card.rows[index]
    if row then
        return row
    end
    row = Theme.surface(card.right, function(self)
        local open = self.found.open
        Letters.close()
        open()
    end)
    row:SetHeight(50)
    row:SetPoint("TOPLEFT", 0, -34 - (index - 1) * 52)
    row:SetPoint("RIGHT")
    row.lip:Hide()
    row.fill:SetColorTexture(0, 0, 0, 0)
    row.item = Theme.itemSlot(row, 34)
    row.item:SetPoint("LEFT", 8, 0)
    row.sign = Theme.icon(row, "search", 28, colors.gold)
    row.sign:SetPoint("LEFT", 11, 0)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 54, -7)
    row.name:SetPoint("RIGHT", -8, 0)
    row.name:SetWordWrap(false)
    row.detail = Theme.text(row, "meta", colors.muted)
    row.detail:SetPoint("TOPLEFT", 54, -28)
    row.detail:SetPoint("RIGHT", -8, 0)
    row.detail:SetWordWrap(false)
    card.rows[index] = row
    return row
end

local function build(window)
    local shade = CreateFrame("Frame", nil, window)
    shade:SetAllPoints()
    shade:SetFrameStrata("FULLSCREEN_DIALOG")
    -- Over the search of a name too, which lies deeper in its page.
    shade:SetFrameLevel(above)
    shade:EnableMouse(true)
    Theme.shadeWindow(shade)
    local card = CreateFrame("Frame", nil, shade)
    Theme.raise(card, colors.window)
    card.title = Theme.text(card, "bar", colors.goldBright)
    card.title:SetPoint("TOPLEFT", 20, -16)
    card.close = Theme.iconButton(card, "close", L.guildLinkClose, 22, function()
        Letters.close()
    end)
    card.close:SetPoint("TOPRIGHT", -8, -10)
    local well = CreateFrame("Frame", nil, card)
    Theme.roundBox(well, colors.content, colors.goldTitle)
    well:SetPoint("TOPLEFT", 20, -50)
    well:SetHeight(48)
    card.text = Theme.text(well, "bar", colors.goldBright)
    card.text:SetPoint("LEFT", 14, 0)
    card.text:SetPoint("RIGHT", -14, 0)
    card.text:SetJustifyH("LEFT")
    card.text:SetWordWrap(false)
    card.well = well
    card.pad = keys(card, "search", function()
        Letters.refresh()
    end)
    card.pad:SetPoint("TOPLEFT", 20, -114)
    card.note = Theme.text(card, "meta", colors.secondary)
    card.note:SetPoint("TOPLEFT", card.pad, "BOTTOMLEFT", 0, -14)
    card.note:SetWidth(card.pad:GetWidth())
    card.note:SetWordWrap(true)
    card.note:SetJustifyH("LEFT")
    card.right = CreateFrame("Frame", nil, card)
    card.right:SetPoint("TOPLEFT", 20 + card.pad:GetWidth() + 28, -50)
    card.right:SetPoint("BOTTOMRIGHT", -20, 16)
    card.found = Theme.text(card.right, "panel", colors.goldTitle)
    card.found:SetPoint("TOPLEFT", 10, 0)
    card.rows, card.boards = {}, {}
    shade:Hide()
    -- Closed with what is under it too.
    shade:SetScript("OnHide", function()
        shade:Hide()
        Letters.field = nil
    end)
    shade.letterPad = {
        PAD3 = {
            L.letters.erase,
            function()
                Letters.erase(Letters.field)
                Letters.refresh()
            end,
            again = true,
        },
    }
    shade.blank = {
        L.letters.space,
        function()
            Letters.space(Letters.field)
            Letters.refresh()
        end,
    }
    -- A letter that goes dark leaves the choice to the one beside it.
    shade.nearest, shade.fresh = true, true
    Letters.shade, Letters.card = shade, card
end

--- What is typed, with the place where the next letter goes.
function Letters.shown(field)
    return (field:GetText() or "") .. "|cffE8C97A_|r"
end

local function drawSearch(card, field)
    local lit, found, note = field.letters(field:GetText() or "")
    for _, key in ipairs(card.pad.list) do
        light(key, lit == nil or lit[key.letter:lower()] == true)
    end
    card.found:SetText(note or L.letters.found)
    for index = 1, Letters.results do
        local entry = found[index]
        if entry then
            local row = result(card, index)
            row.found, row.entry = entry, entry.key
            row.item:SetShown(entry.item ~= nil)
            row.sign:SetShown(entry.item == nil)
            if entry.item then
                Theme.setItemSlot(row.item, entry.item)
            else
                Theme.setIcon(row.sign, entry.icon, colors.gold)
            end
            Theme.setText(row.name, entry.name)
            row.name:SetTextColor(unpack(entry.color or colors.text))
            Theme.setText(row.detail, entry.detail or "")
            row:Show()
        elseif card.rows[index] then
            card.rows[index]:Hide()
        end
    end
end

--- After a letter, and as the names of a search arrive.
function Letters.refresh(field)
    local card = Letters.card
    if not Letters.field or field and field ~= Letters.field then
        return
    end
    field = Letters.field
    card.text:SetText(Letters.shown(field))
    if field.letters then
        drawSearch(card, field)
    else
        card.board:draw()
    end
end

local function caption(field)
    local hint = field.placeholder and field.placeholder:GetText() or field.hint and field.hint:GetText()
    return field.letterTitle or hint and hint ~= "" and hint or L.letters.title
end

-- The board of a kind, made once.
local function boardOf(card, kind, window)
    local board = card.boards[kind]
    if board then
        return board
    end
    local function changed()
        card.text:SetText(Letters.shown(card.boards[kind].field))
    end
    if kind == "notes" then
        board = notesBoard(card, changed, function()
            Letters.open(Letters.field, window, true)
        end)
    else
        board = Letters.board(card, kind, L.letters.done, function()
            local written = Letters.field
            local enter = written:GetScript("OnEnterPressed")
            Letters.close()
            if enter then
                enter(written)
            end
        end)
        board.changed = changed
    end
    board:SetPoint("TOPLEFT", 20, -114)
    card.boards[kind] = board
    return board
end

--- Opens it on a field of the window: on its ready notes when it has some, or
--- with `write` on the letters.
function Letters.open(field, window, write)
    if not Letters.shade then
        build(window)
    end
    field:ClearFocus()
    local card, numbers = Letters.card, field.IsNumeric and field:IsNumeric()
    local kind = field.letters and "search"
        or numbers and "number"
        or field.notes and not write and "notes"
        or "write"
    -- On the whole screen as large as the page, as far as it has room.
    local Stage, staged = addon.GamepadStage, addon.GamepadPage.ui and addon.GamepadPage.ui.stage
    Letters.field = field
    Theme.setText(card.title, caption(field))
    card:ClearAllPoints()
    for _, part in ipairs({ card.pad, card.note, card.right }) do
        part:SetShown(kind == "search")
    end
    for _, board in pairs(card.boards) do
        board:Hide()
    end
    card.board = nil
    if kind == "search" then
        card:SetPoint("TOPLEFT", Theme.sizes.frame, -Theme.sizes.frame)
        card:SetPoint("BOTTOMRIGHT", -Theme.sizes.frame, Theme.sizes.frame)
        card.pad.field = field
        card.well:SetWidth(card.pad:GetWidth())
        card:SetScale(staged and 1.2 or 1)
        card.note:SetText(L.letters.hint)
    else
        local board = boardOf(card, kind, window)
        -- At the foot: what the letters change in the page stays in sight.
        card.board = board
        board:show(field)
        local height = 114 + board:GetHeight() + 18
        card:SetPoint("BOTTOM", 0, 12)
        card:SetSize(board:GetWidth() + 40, height)
        card:SetScale(staged and math.min(Stage.zoom, (Stage.height - Stage.foot - 24) / (height + 12)) or 1)
        card.well:SetWidth(board:GetWidth())
    end
    -- From the letters B comes back to the notes.
    Letters.shade.stepBack = write and function()
        Letters.open(field, window)
    end or nil
    Letters.shade.letterPad.PAD4 = kind ~= "number" and Letters.shade.blank or nil
    Letters.shade.pad = kind ~= "notes" and Letters.shade.letterPad or nil
    Letters.shade.begin = kind == "write" and card.board.pad.middle or nil
    Letters.shade:Show()
    Letters.refresh()
end

function Letters.close()
    -- The window may have closed first: then nobody sees the letters go away.
    Letters.field = nil
    if Letters.shade then
        Letters.shade:Hide()
    end
end
