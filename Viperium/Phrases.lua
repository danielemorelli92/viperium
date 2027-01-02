local _, addon = ...
local L = addon.L

-- Ready-made sentences for who plays with the joystick: each place that writes
-- to a player has its own, with the names already in them. The player picks one
-- and it leaves; nothing is ever sent without that press (WhisperWindow.lua).
local Phrases = { recent = 2, kept = 12 }
addon.Phrases = Phrases

-- A sentence with its holes filled, or nil when one of them stays empty.
local function fill(template, holes)
    local whole = true
    local text = template:gsub("{(%a+)}", function(hole)
        local value = holes and holes[hole]
        if type(value) ~= "string" or value == "" then
            whole = false
            return ""
        end
        -- A link of the client is for the chat line; here its name is enough.
        return (value:gsub("|c%x+", ""):gsub("|H.-|h%[?(.-)%]?|h", "%1"):gsub("|r", ""))
    end)
    return whole and text or nil
end
Phrases.fill = fill

-- The sentences used last, from the newest.
local function used(settings)
    local list = type(settings) == "table" and settings.phrases
    return type(list) == "table" and list or {}
end

--- What can be said in a place: `about` is { kind, place, role, item }, of a
--- kind of L.phrases. Returns the sentences as { text, template }, those used a
--- short time ago first, and how many of them these are.
function Phrases.list(about, settings)
    local result, taken, place = {}, {}, {}
    local own = L.phrases[about and about.kind] or L.phrases.profile
    for _, template in ipairs(own) do
        place[template] = true
    end
    local function add(template)
        local text = not taken[template] and place[template] and fill(template, about)
        if text then
            taken[template] = true
            result[#result + 1] = { text = text, template = template }
        end
    end
    for _, template in ipairs(used(settings)) do
        if #result < Phrases.recent and type(template) == "string" then
            add(template)
        end
    end
    local recent = #result
    for _, template in ipairs(own) do
        add(template)
    end
    return result, recent
end

--- What the message is about, under the name; nil when the place says nothing.
function Phrases.subject(about)
    local words = about and L.phrasesAbout[about.kind]
    return words and fill(words, about) or nil
end

--- A sentence was sent: the next time it stands at the top.
function Phrases.remember(settings, template)
    if type(settings) ~= "table" then
        return
    end
    local list = { template }
    for _, other in ipairs(used(settings)) do
        if other ~= template and type(other) == "string" and #list < Phrases.kept then
            list[#list + 1] = other
        end
    end
    settings.phrases = list
end
