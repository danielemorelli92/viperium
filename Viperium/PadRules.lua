local _, addon = ...
local L, Widgets = addon.L, addon.Widgets
local View, Pad, Reserves = addon.PadCalendar, addon.PadForm, addon.RaidReserves
local words, text = L.padRules, L.reserves
local display = Widgets.display

-- The rules of the loot of a raid with the joystick (PadForm.lua), the chapter of
-- who organizes it. Each choice is kept as soon as it is made, as with the mouse
-- (ReserveRulesView.lua): there is no golden button.

-- What the page already shows when it goes well.
local done = { reservesSaved = true, reservesClosedNow = true }

function View:buildRules()
    local page = CreateFrame("Frame", nil, self.pane)
    page:SetAllPoints()
    self.rules = page
    page.pad = Pad.new(self.core, page, self.parent, self.heading, function(chapter)
        self:openChapter(chapter)
    end)
    page.picker = addon.NamePicker.new(Pad.over(page), true)
end

local function choice(key, name, values, chosen, pick, about)
    local shown
    for _, entry in ipairs(values) do
        shown = entry[1] == chosen and entry[2] or shown
    end
    return {
        key = key,
        name = name,
        value = shown or L.padForm.choose,
        choices = Pad.list(values, function()
            return chosen
        end, pick),
        about = about,
    }
end

-- A piece that the guild keeps: who it goes to, and the way to take it back.
function View:hardRowOf(board, id)
    local letter, heir = board.hard[id], board.heirs[id]
    local name, color = self:pieceName(id)
    return {
        key = "piece:" .. id,
        item = id,
        name = name,
        nameColor = color,
        value = heir and (View.ui.reserveNames({ heir })) or text.reasons[letter],
        choices = function(_, menu)
            for _, reason in ipairs(Reserves.reasons) do
                menu:CreateRadio(text.reasons[reason], function(value)
                    return not heir and value == letter
                end, function(value)
                    self:result(self.service:keepPiece(self.service:get(self.key), id, value))
                end, reason)
            end
            menu:CreateButton(text.toPerson, function()
                self:pickHeir(id)
            end)
            menu:CreateButton(text.drop, function()
                self:result(self.service:keepPiece(self.service:get(self.key), id))
            end)
        end,
        about = View.ui.keptWords(board, id),
    }
end

function View:ruleRows(board)
    local rules, raids = board.rules, {}
    for index, raid in ipairs(Reserves.raidList(self.core.platform)) do
        raids[index] = { raid.key, display(raid.name) }
    end
    local first = choice("raid", text.raid, raids, rules.raid, function(raid)
        self:changeRules({ raid = raid })
    end)
    if next(board.byItem) then
        -- What was reserved goes with the raid: not by a slip of the cross.
        first.turn = false
    end
    local rows = {
        first,
        {
            key = "count",
            name = text.count,
            value = rules.count > 0 and tostring(rules.count) or L.padForm.none,
            turn = function(step)
                local count = math.max(0, math.min(Reserves.maximum, rules.count + step))
                self:changeRules({ count = count == rules.advised and "none" or count })
            end,
            about = rules.raid and text.advised:format(Reserves.advised(rules.raid)),
            off = not rules.raid and text.pickRaid or nil,
        },
    }
    local function put(row)
        rows[#rows + 1] = row
    end
    if rules.count > 0 then
        local function two(captions)
            return { { false, captions[1] }, { true, captions[2] } }
        end
        put(choice("shown", text.shown, two(text.shownChoices), rules.hidden == true, function(hidden)
            self:changeRules({ hidden = hidden })
        end, words.shownAbout))
        put(choice("closing", text.closing, two(text.closingChoices), rules.manual == true, function(manual)
            self:changeRules({ manual = manual })
        end, View.closingWords(rules)))
        put({
            key = "close",
            name = rules.closed and words.reopen or words.close,
            value = rules.closed and text.reopen or text.closeNow,
            press = function()
                self:askClosing()
            end,
            about = View.closingWords(rules),
        })
        put({
            key = "other",
            name = text.chooseOther,
            press = function()
                self:pickMember()
            end,
            about = text.chooseOtherHelp,
        })
    end
    put({ title = text.hardTitle })
    local ids = {}
    for id in pairs(board.hard) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    self.pieceRequests = Reserves.maxHard
    for _, id in ipairs(ids) do
        put(self:hardRowOf(board, id))
    end
    put({
        key = "add",
        name = text.hardAdd,
        press = function()
            self:pickHard()
        end,
        about = text.hardHelp,
        off = not rules.raid and text.pickRaid or #ids >= Reserves.maxHard and L.reservesHardLimit or nil,
    })
    return rows
end

function View:refreshRules(record, at)
    if not self.service:canAct(record.current, true) then
        self:openChapter("reserves")
        return
    end
    local board = Reserves.read(self.core, record, at)
    local people, missing, contested = View.ui.peopleWords(board)
    local soft = board.rules.count > 0
    self.rules.pad:draw({
        title = display(record.current.title),
        text = words.about,
        subject = self:subjectOf(record.current),
        chapters = self:chaptersOf(record),
        chapter = "rules",
        rows = self:ruleRows(board),
        summary = soft and {
            title = people,
            text = View.closingWords(board.rules) .. ".\n" .. missing,
            facts = contested > 0 and { { words.contested, tostring(contested) } } or nil,
        } or { title = text.people, text = board.rules.raid and text.noSoft or text.pickRaid },
        problem = self.message and not done[self.message] and L[self.message] or nil,
    })
end
