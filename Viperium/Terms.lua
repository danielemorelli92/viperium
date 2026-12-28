local _, addon = ...
-- Names of the game inside Viperium's own texts: statistics, classes, builds,
-- professions, slots, places. Forever has no Italian client, so they are read
-- in English, unless the QuestIT addon is translating the interface.
--
-- A text writes such a name in both languages, "{Tempra|Stamina}", with the
-- article inside where it differs: "{l’Orso|il Bear}". This file chooses one,
-- in place, before any other file reads a text; no later code sees the braces.
-- A change of QuestIT's settings therefore shows after /reload, as QuestIT
-- itself advises. Names that come from the game are in GameNames.lua.
local Terms = {}
addon.Terms = Terms

--- Whether QuestIT is loaded, in Italian, with its interface texts on.
function Terms.italian()
    local root = _G.QuestIT
    local core = type(root) == "table" and root.Core
    if type(core) ~= "table" or type(core.Italian) ~= "function" or type(core.Enabled) ~= "function" then
        return false
    end
    local okLanguage, language = pcall(core.Italian)
    local okArea, area = pcall(core.Enabled, "interface")
    return okLanguage and okArea and language == true and area == true
end

local choice = Terms.italian() and "%1" or "%2"

function Terms.text(text)
    if not text:find("{", 1, true) then
        return text
    end
    return (text:gsub("{([^{}|]*)|([^{}|]*)}", choice))
end

local seen = {}
local function resolve(values)
    seen[values] = true
    for key, value in pairs(values) do
        if type(value) == "string" then
            values[key] = Terms.text(value)
        elseif type(value) == "table" and not seen[value] then
            resolve(value)
        end
    end
end

-- Texts and ViperiumDB are all there is at this point. All of it, about 20 ms:
-- a list of the tables with texts would miss the next one.
resolve(addon)
