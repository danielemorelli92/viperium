local _, addon = ...
-- The sounds of the addon: what makes one, which sound of the game it is and
-- whether the player wants it. Everything that is heard goes through here; the
-- page where they are chosen is SoundView.lua.
local Sounds = {}
addon.Sounds = Sounds

-- The same sound twice within these seconds is heard once.
local PAUSE = 8

-- What can be chosen, in the order of the list. Each has the names of SOUNDKIT
-- to try, the first that the client plays: the one meant, then what stands for it.
-- A level gained has no name there, only its number.
local choices = {
    { "pop", "UI_BNET_TOAST", "MAP_PING", "IG_MAINMENU_OPTION_CHECKBOX_ON" },
    { "ping", "MAP_PING" },
    { "tell", "TELL_MESSAGE" },
    { "share", "UI_MAP_WAYPOINT_CHAT_SHARE", "MAP_PING", "IG_CHAT_EMOTE_BUTTON" },
    { "coins", "LOOT_WINDOW_COIN_SOUND" },
    { "invite", "IG_PLAYER_INVITE" },
    {
        "application",
        "UI_GROUP_FINDER_RECEIVE_APPLICATION",
        "READY_CHECK",
        "IG_PLAYER_INVITE",
    },
    { "session", "QUEST_SESSION_ACTIVATE", "PVP_ENTER_QUEUE", "IG_QUEST_LIST_COMPLETE" },
    { "quest", "IG_QUEST_LIST_COMPLETE" },
    { "queue", "PVP_ENTER_QUEUE", "UI_GROUP_FINDER_RECEIVE_APPLICATION", "IG_PLAYER_INVITE" },
    { "called", "PVP_THROUGH_QUEUE" },
    { "role", "LFG_ROLE_CHECK" },
    { "ready", "READY_CHECK" },
    { "level", 888, "READY_CHECK" },
    { "bell", "AUCTION_WINDOW_OPEN" },
    { "alarm", "ALARM_CLOCK_WARNING_3", "ALARM_CLOCK_WARNING_2", "UI_BNET_TOAST" },
    { "raid", "RAID_WARNING" },
    { "click", "IG_MAINMENU_OPTION_CHECKBOX_OFF", "IG_MAINMENU_OPTION_CHECKBOX_ON" },
}

-- What makes a sound, as the page groups it, and the choice it starts with.
-- `calm`: a notice, which is not heard again right after the same sound.
-- The names of the notices are their categories (Notifications.lua).
local groups = {
    {
        "guild",
        { "announcements", "pop", calm = true },
        { "calendar", "pop", calm = true },
        { "raidCheck", "pop", calm = true },
        { "events", "pop", calm = true },
    },
    {
        "search",
        { "groups", "pop", calm = true },
        { "interest", "application" },
        { "queue", "queue" },
        { "leave", "click" },
        { "quests", "pop", calm = true },
        { "dungeonShare", "pop", calm = true },
    },
    {
        "crafting",
        { "loot", "pop", calm = true },
        { "upgrades", "pop", calm = true },
        { "orders", "pop", calm = true },
        { "recipes", "pop", calm = true },
    },
    {
        "races",
        { "competitions", "pop", calm = true },
        { "results", "pop", calm = true },
        { "scaglie", "pop", calm = true },
        { "competitionPoints", "pop", calm = true },
        { "racePoints", "none" },
        { "raceLead", "none" },
    },
    {
        "recruiting",
        { "recruitAnswer", "pop", calm = true },
        { "recruitLine", "application" },
        { "recruitTurn", "alarm" },
        { "recruitStart", "session" },
        { "recruitSend", "share" },
    },
    -- The wheel has the sounds of the one of the game, or none (GamepadWheel.lua).
    { "joystick", { "wheel", "wheel" } },
}

local kits, kinds = { wheel = { "GAMEPAD_RADIAL_MENU_OPEN" } }, {}
Sounds.groups = {}
for _, choice in ipairs(choices) do
    kits[choice[1]] = { unpack(choice, 2) }
end
for index, group in ipairs(groups) do
    local names = {}
    for at = 2, #group do
        local kind = group[at]
        kinds[kind[1]] = { start = kind[2], calm = kind.calm }
        names[#names + 1] = kind[1]
    end
    Sounds.groups[index] = { key = group[1], kinds = names }
end

local function preferences(core, create)
    return addon.NoticeCard.style(core, create)
end

local function own(core)
    local chosen = preferences(core).sounds
    return type(chosen) == "table" and chosen or {}
end

-- Whether a kind can have a choice: the wheel only its own.
local function allowed(kind, choice)
    if choice == "none" then
        return true
    elseif kind == "wheel" or choice == "wheel" then
        return kind == choice
    end
    return kits[choice] ~= nil
end

--- The choice of a kind: the player's, or the one it starts with.
function Sounds.chosen(core, kind)
    local choice = own(core)[kind]
    return allowed(kind, choice) and choice or kinds[kind].start
end

--- Chooses the sound of a kind, "none" for silence.
function Sounds.choose(core, kind, choice)
    local stored = preferences(core, true)
    if type(stored.sounds) ~= "table" then
        stored.sounds = {}
    end
    stored.sounds[kind] = choice ~= kinds[kind].start and choice or nil
    if not next(stored.sounds) then
        stored.sounds = nil
    end
end

--- Whether any kind has another sound than the one it starts with.
function Sounds.changed(core)
    return next(own(core)) ~= nil
end

--- Every kind as it starts. The switch of all the sounds stays.
function Sounds.reset(core)
    preferences(core, true).sounds = nil
end

--- The switch of all the sounds.
function Sounds.on(core)
    return preferences(core).mute ~= true
end

function Sounds.setOn(core, on)
    preferences(core, true).mute = not on or nil
end

-- The number of a sound in this client, from its name in SOUNDKIT.
local function number(core, kit)
    local has = core.platform.api and core.platform.api.SOUNDKIT
    local id = type(kit) == "number" and kit or type(has) == "table" and has[kit]
    return type(id) == "number" and id or nil
end

--- The choices of a kind that this client has, the silence first. The one of now is
--- always there.
function Sounds.choicesOf(core, kind)
    local list = { "none" }
    if kind == "wheel" then
        list[2] = "wheel"
        return list
    end
    for _, choice in ipairs(choices) do
        if number(core, choice[2]) or choice[1] == Sounds.chosen(core, kind) then
            list[#list + 1] = choice[1]
        end
    end
    return list
end

-- Plays the first name of a choice that the client has. It answers false, or
-- nothing at all, for a sound that it does not play.
local function sound(core, choice)
    local play = core.platform.api and core.platform.api.PlaySound
    for _, kit in ipairs(play and kits[choice] or {}) do
        local id = number(core, kit)
        if id and core.platform:read(play, id) == true then
            return kit
        end
    end
end

--- Whether a kind is heard now.
function Sounds.heard(core, kind)
    return Sounds.on(core) and Sounds.chosen(core, kind) ~= "none"
end

--- The sound of a kind, as the player wants it. Returns the name played.
function Sounds.play(core, kind)
    if not Sounds.heard(core, kind) then
        return
    end
    local choice, now = Sounds.chosen(core, kind), nil
    if kinds[kind].calm then
        now = core.platform:time()
        local last = core.noticeSoundAt and core.noticeSoundAt[choice]
        if now and last and now - last < PAUSE then
            return
        end
    end
    local kit = sound(core, choice)
    if kit and now then
        core.noticeSoundAt = core.noticeSoundAt or {}
        core.noticeSoundAt[choice] = now
    end
    return kit
end

--- The sound of a kind for who chooses it: always heard, also just after
--- another. Returns nothing when the game plays none.
function Sounds.listen(core, kind)
    return sound(core, Sounds.chosen(core, kind))
end

--- Brings the three switches of up to 3.151.0 (notices, group search, race) to
--- the choices. Up to 3.6.2 the race followed the notices, stored as true.
function Sounds.migrate(prefs)
    if prefs.sound == nil and prefs.groupSounds == nil and prefs.raceSounds == nil then
        return
    end
    local stored = type(prefs.sounds) == "table" and prefs.sounds or {}
    if prefs.sound == false then
        for name, kind in pairs(kinds) do
            if kind.calm then
                stored[name] = "none"
            end
        end
        for _, name in ipairs({ "recruitTurn", "recruitStart", "recruitSend" }) do
            stored[name] = "none"
        end
    end
    if prefs.groupSounds == false then
        for _, name in ipairs({ "groups", "interest", "queue", "leave", "recruitLine" }) do
            stored[name] = "none"
        end
    end
    if prefs.raceSounds == true or prefs.raceSounds == nil and prefs.sound == true then
        stored.racePoints, stored.raceLead = "coins", "level"
    end
    prefs.sounds = next(stored) and stored or nil
    prefs.sound, prefs.groupSounds, prefs.raceSounds = nil, nil, nil
end
