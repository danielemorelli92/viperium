local _, addon = ...
-- Debug builds only: the "Raccogli diagnostica" report appends these lines.
if not addon.debugBuild then
    return
end

-- One press of "Raccogli diagnostica" reads every game fact the code still
-- estimates, assumes or has not confirmed on Forever, plus the values the
-- character pane shows, as compact `PROBE <section> | key=value` lines.
-- Every read is guarded (pcall, secret values through Platform:plain); a
-- missing function prints `missing`, never an error. Privacy: no names (not
-- even the player's), no guild data, no GUIDs, no realm; equipped items are
-- reported by item ID only.
local Probe = {}
addon.ForeverProbe = Probe

local schools = { "holy", "fire", "nature", "frost", "shadow", "arcane" } -- 2..7
local statLabels = { "str", "agi", "sta", "int", "spi" }

-- Every combat rating global the client may expose. An undefined global is
-- listed once in `undefined=`.
Probe.ratings = {
    "CR_WEAPON_SKILL",
    "CR_DEFENSE_SKILL",
    "CR_DODGE",
    "CR_PARRY",
    "CR_BLOCK",
    "CR_HIT_MELEE",
    "CR_HIT_RANGED",
    "CR_HIT_SPELL",
    "CR_CRIT_MELEE",
    "CR_CRIT_RANGED",
    "CR_CRIT_SPELL",
    "CR_HASTE_MELEE",
    "CR_HASTE_RANGED",
    "CR_HASTE_SPELL",
    "CR_EXPERTISE",
    "CR_ARMOR_PENETRATION",
    "CR_RESILIENCE_CRIT_TAKEN",
    "CR_RESILIENCE_PLAYER_DAMAGE_TAKEN",
    "CR_CRIT_TAKEN_MELEE",
    "CR_WEAPON_SKILL_MAINHAND",
    "CR_WEAPON_SKILL_OFFHAND",
    "CR_WEAPON_SKILL_RANGED",
    "CR_MASTERY",
}

-- Client functions the addon calls behind a type check or pcall. The first
-- group is printed as name=true/false; the rest only when missing.
Probe.keyFunctions = {
    "C_TradeSkillUI.OpenTradeSkill",
    "ProfessionsUtil.OpenProfessionFrameToRecipe",
    "C_Map.GetBestMapForUnit",
    "C_Map.SetUserWaypoint",
    "C_SuperTrack.SetSuperTrackedQuestID",
    "C_QuestLog.GetInfo",
    "GetCombatRatingBonusForCombatRatingValue",
    "CanDualWield",
    "C_Item.GetItemInfo",
    "C_Item.GetItemStats",
    "C_Item.GetWeaponEnchantInfo",
    "GetWeaponEnchantInfo",
    "C_TooltipInfo.GetHyperlink",
    "RequestTimePlayed",
    "GetShieldBlock",
    "GetSpellBonusHealing",
}
Probe.guardedFunctions = {
    "C_Map.GetMapInfo",
    "C_Map.GetPlayerMapPosition",
    "C_Map.GetMapWorldSize",
    "C_Map.GetMapChildrenInfo",
    "C_Map.CanSetUserWaypointOnMap",
    "C_Map.GetUserWaypoint",
    "C_Map.OpenWorldMap",
    "C_Map.GetAreaInfo",
    "C_Map.GetMapArtLayers",
    "C_Map.GetMapArtLayerTextures",
    "C_Map.GetMapArtID",
    "C_MapExplorationInfo.GetExploredMapTextures",
    "C_SuperTrack.GetSuperTrackedQuestID",
    "C_QuestLog.GetNumQuestLogEntries",
    "C_QuestLog.GetLogIndexForQuestID",
    "C_QuestLog.IsOnQuest",
    "C_QuestLog.IsQuestFlaggedCompleted",
    "C_QuestLog.ReadyForTurnIn",
    "C_QuestLog.GetQuestDifficultyLevel",
    "C_QuestLog.GetQuestsOnMap",
    "C_QuestLog.GetQuestWatchType",
    "C_QuestLog.RequestLoadQuestByID",
    "C_QuestLog.GetTitleForQuestID",
    "C_QuestLog.AddQuestWatch",
    "C_QuestLine.GetAvailableQuestLines",
    "C_QuestLine.RequestQuestLinesForMap",
    "C_QuestLine.GetQuestLineInfo",
    "C_QuestInfoSystem.GetQuestRewardSpells",
    "C_GossipInfo.GetAvailableQuests",
    "C_Item.GetItemInfoInstant",
    "C_Item.GetItemSpell",
    "C_Item.GetItemUniquenessByID",
    "C_Item.GetItemUpgradeInfo",
    "C_Item.GetItemIconByID",
    "C_Item.GetItemNameByID",
    "C_Item.GetItemQualityByID",
    "C_Item.IsItemDataCachedByID",
    "C_Item.RequestLoadItemDataByID",
    "C_Item.GetItemCount",
    "C_Item.GetItemFamily",
    "C_Item.GetDetailedItemLevelInfo",
    "C_Item.EquipItemByName",
    "C_TooltipInfo.GetItemByID",
    "C_PlayerInfo.CanUseItem",
    "C_PaperDollInfo.GetInventorySlotInfo",
    "C_SkillInfo.GetSkillLineInfoByID",
    "C_SpellBook.IsSpellKnown",
    "C_SpellBook.IsSpellInSpellBook",
    "C_SpellBook.GetSpellBookItemInfo",
    "C_SpellBook.GetNumSpellBookSkillLines",
    "C_SpellBook.GetSpellBookSkillLineInfo",
    "C_Spell.GetSpellName",
    "C_Spell.GetSpellTexture",
    "C_SpecializationInfo.GetSpecialization",
    "C_SpecializationInfo.GetSpecializationInfo",
    "C_SpecializationInfo.GetNumSpecGroups",
    "C_SpecializationInfo.GetActiveSpecGroup",
    "C_SpecializationInfo.GetCombatConfigIDForSpecGroup",
    "C_Traits.GetConfigInfo",
    "C_Traits.GetTreeNodes",
    "C_Traits.GetNodeInfo",
    "C_Traits.GetEntryInfo",
    "C_Traits.GetDefinitionInfo",
    "C_Traits.GetSubTreeInfo",
    "C_Traits.ConfigHasStagedChanges",
    "C_TradeSkillUI.GetRecipeInfo",
    "C_TradeSkillUI.GetRecipeSchematic",
    "C_TradeSkillUI.GetRecipeRequirements",
    "C_TradeSkillUI.GetAllRecipeIDs",
    "C_TradeSkillUI.GetRecipeCooldown",
    "C_TradeSkillUI.IsTradeSkillReady",
    "C_TradeSkillUI.GetProfessionInfoByRecipeID",
    "C_TradeSkillUI.GetTradeSkillLineForRecipe",
    "C_TradeSkillUI.IsNPCCrafting",
    "C_TradeSkillUI.GetBaseProfessionInfo",
    "C_TradeSkillUI.GetChildProfessionInfo",
    "C_Container.GetContainerItemInfo",
    "C_Container.GetContainerNumSlots",
    "C_Container.GetContainerItemID",
    "C_Container.GetContainerNumFreeSlots",
    "C_Bank.CanViewBank",
    "C_LFGList.GetAvailableActivities",
    "C_LFGList.GetActivityInfoTable",
    "C_LFGList.GetAvailableActivityGroups",
    "C_Calendar.OpenCalendar",
    "C_Reputation.GetFactionDataByID",
    "C_Trainer.GetTrainerType",
    "C_Mail.IsCommandPending",
    "C_PartyInfo.InviteUnit",
    "C_Club.GetGuildClubId",
    "GetGuildRosterInfo",
    "GetQuestUiMapID",
    "QuestMapFrame_OpenToQuestDetails",
    "GetLootSourceInfo",
    "IsFishingLoot",
    "CombatLogGetCurrentEventInfo",
    "EJ_GetInstanceForMap",
    "EJ_GetInstanceInfo",
    "GetBattlefieldWinner",
    "GetBattlefieldArenaFaction",
    "GetShapeshiftFormInfo",
    "GetNumShapeshiftForms",
    "GetTrainerServiceInfo",
    "GetTrainerServiceCost",
    "GetProfessions",
    "GetProfessionInfo",
    "GetItemIcon",
    "UnitDefense",
    "GetExpertise",
    "GetHitModifier",
    "GetRangedHitModifier",
    "GetSpellHitModifier",
    "GetCombatRating",
    "GetCombatRatingBonus",
    "IsModifiedClick",
    "HandleModifiedItemClick",
    "DressUpItemLink",
}

-- Build gates in the code: the 1.60.1 client or a later one, with a build at least
-- the one the data was verified on.
Probe.gates = {
    { "talentAttribute", 71346 }, -- Upgrades.applyLocalAttributeTalent
    { "druidFormRead", 71346 }, -- Upgrades: activeFormSpellID on a manual Druid
    { "hunterStriderNote", 71346 },
    { "rogueMutilateNote", 71346 },
    { "shamanMentalQuickness", 71346 },
    { "worldMapFarmLayer", 71542 }, -- UI world map layer and Guidami label
}

-- Names the routes and the race HUD rely on, printed so a press confirms
-- them on the live client.
Probe.spells = { 1245250, 1231583, 1252365, 1257487, 1297120, 1297121, 1297122, 14293, 25127 }
Probe.items = { 249726, 247786, 251468, 254124, 275580, 275581, 275582, 20754 }
Probe.maps = { 1421, 1422, 1442, 1444, 1446, 1448, 1450, 1451, 1452, 1454, 1458 }
Probe.professionFunctions = {
    "C_TradeSkillUI.GetRecipeInfo",
    "C_Item.RequestLoadItemDataByID",
    "C_Item.GetItemCount",
    "C_GuildInfo.GuildRoster",
    "ProfessionsUtil.OpenProfessionFrameToRecipe",
    "C_TradeSkillUI.GetTradeSkillLineForRecipe",
}

-- Shields used by the shield block value note (DECISIONS, engine 7): 1203
-- has stat 48 in the 71346 export, 12602 has none.
Probe.shields = { 1203, 12602 }

local function pack(...)
    return select("#", ...), { ... }
end

local function clean(text)
    text = text:gsub("|", "/"):gsub("%c", " ")
    if #text > 48 then
        text = text:sub(1, 45) .. "..."
    end
    return text
end

local function number(value)
    if value ~= value then
        return "nan"
    end
    if value == math.floor(value) and math.abs(value) < 1e15 then
        return ("%d"):format(value)
    end
    return (("%.3f"):format(value):gsub("0+$", ""):gsub("%.$", ""))
end

--- One value as text: nil, secret, a number, a boolean or a short string.
function Probe.format(platform, value, depth)
    if value == nil then
        return "nil"
    end
    local plain = platform:plain(value)
    if plain == nil then
        return "secret"
    end
    local kind = type(plain)
    if kind == "number" then
        return number(plain)
    elseif kind == "boolean" then
        return tostring(plain)
    elseif kind == "string" then
        return clean(plain)
    elseif kind == "table" and (depth or 0) < 2 then
        local keys = {}
        for key in pairs(plain) do
            local name = platform:plain(key)
            if type(name) == "string" or type(name) == "number" then
                keys[#keys + 1] = name
            end
            if #keys >= 12 then
                break
            end
        end
        table.sort(keys, function(a, b)
            return tostring(a) < tostring(b)
        end)
        local parts = {}
        for _, key in ipairs(keys) do
            parts[#parts + 1] = tostring(key) .. "=" .. Probe.format(platform, plain[key], (depth or 0) + 1)
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return kind
end

--- Calls `fn` and prints every return, "/"-separated; `missing` when the
--- client has no such function and `error` when the call fails.
function Probe.call(platform, fn, ...)
    if type(fn) ~= "function" then
        return "missing"
    end
    local count, result = pack(pcall(fn, ...))
    if not result[1] then
        return "error"
    end
    if count == 1 then
        return "none"
    end
    local parts = {}
    for i = 2, count do
        parts[#parts + 1] = Probe.format(platform, result[i])
    end
    return table.concat(parts, "/")
end

local function resolve(api, path)
    local value = api
    for part in path:gmatch("[^%.]+") do
        if type(value) ~= "table" then
            return nil
        end
        value = value[part]
    end
    return value
end

local function slotIndex(platform, slot)
    local api = platform.api
    local paperDoll = api.C_PaperDollInfo
    local read = paperDoll and paperDoll.GetInventorySlotInfo or api.GetInventorySlotInfo
    local index = platform:read(read, slot)
    return addon.isInteger(index, 1, 64) and index or nil
end

local function equippedLink(platform, slot)
    local index = slotIndex(platform, slot)
    if index then
        local link = platform:read(platform.api.GetInventoryItemLink, "player", index)
        return type(link) == "string" and link or nil, index
    end
end

local function equippedID(platform, slot)
    local index = slotIndex(platform, slot)
    local id = index and platform:read(platform.api.GetInventoryItemID, "player", index)
    return addon.isInteger(id, 1, 4294967295) and id or nil
end

local function token(platform, fn, position, ...)
    if type(fn) ~= "function" then
        return "missing"
    end
    local count, result = pack(pcall(fn, ...))
    if not result[1] or count <= position then
        return "NA"
    end
    return Probe.format(platform, result[position + 1])
end

local sections = {}

-- Version, client, character and equipped item IDs: each press describes
-- the state it captured.
function sections.header(platform)
    local api = platform.api
    local client = platform:build()
    local ok, _, _, _, interface = pcall(api.GetBuildInfo or error)
    local parts = {
        "v=" .. tostring(addon.version),
        ("client=%s.%s"):format(Probe.format(platform, client.version), Probe.format(platform, client.build)),
        "iface=" .. (ok and Probe.format(platform, interface) or "NA"),
        "project=" .. Probe.format(platform, client.project),
        "level=" .. Probe.call(platform, api.UnitLevel, "player"),
        ("class=%s/%s"):format(
            token(platform, api.UnitClass, 2, "player"),
            token(platform, api.UnitClass, 3, "player")
        ),
        ("race=%s/%s"):format(
            token(platform, api.UnitRace, 2, "player"),
            token(platform, api.UnitRace, 3, "player")
        ),
    }
    local spell = addon.ProfileReader.activeFormSpellID(platform)
    parts[#parts + 1] = ("form=%s:%s"):format(
        Probe.call(platform, api.GetShapeshiftForm),
        Probe.format(platform, spell)
    )
    local gear = {}
    for _, slot in ipairs(addon.Profile.slots) do
        local id = equippedID(platform, slot)
        if id then
            gear[#gear + 1] = slot:gsub("Slot$", "") .. ":" .. id
        end
    end
    parts[#parts + 1] = "gear=" .. (#gear > 0 and table.concat(gear, ",") or "none")
    return { "PROBE header | " .. table.concat(parts, " ") }
end

-- The character pane (Camelot PaperDollFrameStats).
function sections.pane(platform)
    local api = platform.api
    local stats = {}
    for index, label in ipairs(statLabels) do
        stats[#stats + 1] = label .. "=" .. Probe.call(platform, api.UnitStat, "player", index)
    end
    local spellCrit, spellDamage = {}, {}
    for offset, school in ipairs(schools) do
        spellCrit[#spellCrit + 1] = school .. ":" .. Probe.call(platform, api.GetSpellCritChance, offset + 1)
        spellDamage[#spellDamage + 1] = school
            .. ":"
            .. Probe.call(platform, api.GetSpellBonusDamage, offset + 1)
    end
    return {
        "PROBE stats | UnitStat=base/effective/pos/neg " .. table.concat(stats, " "),
        "PROBE physical | armor="
            .. Probe.call(platform, api.UnitArmor, "player")
            .. " ap="
            .. Probe.call(platform, api.UnitAttackPower, "player")
            .. " rap="
            .. Probe.call(platform, api.UnitRangedAttackPower, "player")
            .. " speed="
            .. Probe.call(platform, api.UnitAttackSpeed, "player"),
        "PROBE damage | melee="
            .. Probe.call(platform, api.UnitDamage, "player")
            .. " ranged="
            .. Probe.call(platform, api.UnitRangedDamage, "player"),
        "PROBE crit | melee=" .. Probe.call(platform, api.GetCritChance) .. " ranged=" .. Probe.call(
            platform,
            api.GetRangedCritChance
        ) .. " spell=" .. table.concat(spellCrit, ","),
        "PROBE spell | damage=" .. table.concat(spellDamage, ",") .. " healing=" .. Probe.call(
            platform,
            api.GetSpellBonusHealing
        ),
        "PROBE defense | UnitDefense="
            .. Probe.call(platform, api.UnitDefense, "player")
            .. " dodge="
            .. Probe.call(platform, api.GetDodgeChance)
            .. " parry="
            .. Probe.call(platform, api.GetParryChance)
            .. " block="
            .. Probe.call(platform, api.GetBlockChance)
            .. " shieldBlock="
            .. Probe.call(platform, api.GetShieldBlock),
        "PROBE hit | melee=" .. Probe.call(platform, api.GetHitModifier) .. " ranged=" .. Probe.call(
            platform,
            api.GetRangedHitModifier
        ) .. " spell=" .. Probe.call(platform, api.GetSpellHitModifier) .. " expertise=" .. Probe.call(
            platform,
            api.GetExpertise
        ),
        "PROBE power | type="
            .. Probe.call(platform, api.UnitPowerType, "player")
            .. " health="
            .. Probe.call(platform, api.UnitHealthMax, "player")
            .. " mana="
            .. Probe.call(platform, api.UnitPowerMax, "player", 0)
            .. " rage="
            .. Probe.call(platform, api.UnitPowerMax, "player", 1)
            .. " energy="
            .. Probe.call(platform, api.UnitPowerMax, "player", 3)
            .. " regen="
            .. Probe.call(platform, api.GetManaRegen),
    }
end

-- Every rating conversion at the current level, then the factors and the
-- hit/expertise state the scoring actually uses.
function sections.ratings(platform)
    local api, lines, undefined = platform.api, {}, {}
    for _, name in ipairs(Probe.ratings) do
        local id = platform:plain(api[name])
        if addon.isInteger(id, 1, 100) then
            lines[#lines + 1] = ("PROBE cr | %s id=%d per100=%s rating=%s bonus=%s"):format(
                name,
                id,
                Probe.call(platform, api.GetCombatRatingBonusForCombatRatingValue, id, 100),
                Probe.call(platform, api.GetCombatRating, id),
                Probe.call(platform, api.GetCombatRatingBonus, id)
            )
        else
            undefined[#undefined + 1] = name:gsub("^CR_", "")
        end
    end
    lines[#lines + 1] = "PROBE cr | undefined=" .. (#undefined > 0 and table.concat(undefined, ",") or "none")
    local reader = addon.UpgradeReader
    local factors, state = reader.ratingFactors(platform), reader.combatState(platform)
    local parts = {}
    for _, stat in ipairs({ "dodge", "hit", "crit", "haste", "expertise" }) do
        parts[#parts + 1] = stat .. "=" .. Probe.format(platform, factors[stat])
    end
    lines[#lines + 1] = ("PROBE scoring | percentPerRating %s | hitNow melee=%s ranged=%s spell=%s expertiseNow=%s"):format(
        table.concat(parts, " "),
        Probe.format(platform, state.hit.melee),
        Probe.format(platform, state.hit.ranged),
        Probe.format(platform, state.hit.spell),
        Probe.format(platform, state.expertise)
    )
    return lines
end

-- Temporary weapon enchants: both APIs, raw, then what the reader decides.
function sections.enchant(platform)
    local api = platform.api
    local slots = api.Enum and api.Enum.WeaponSlot
    local read = api.C_Item and api.C_Item.GetWeaponEnchantInfo
    local main, off = slots and platform:plain(slots.MainHand), slots and platform:plain(slots.OffHand)
    local lines = {
        ("PROBE enchant | WeaponSlot=%s:%s C_Item main=%s off=%s"):format(
            Probe.format(platform, main),
            Probe.format(platform, off),
            main ~= nil and Probe.call(platform, read, main)
                or (type(read) == "function" and "noslot" or "missing"),
            off ~= nil and Probe.call(platform, read, off)
                or (type(read) == "function" and "noslot" or "missing")
        ),
        "PROBE enchant | legacy GetWeaponEnchantInfo=" .. Probe.call(platform, api.GetWeaponEnchantInfo),
    }
    local verdicts = {}
    for _, slot in ipairs({ "MainHandSlot", "SecondaryHandSlot" }) do
        local id, identity = addon.Order.item(equippedLink(platform, slot))
        local verdict = id and addon.UpgradeReader.temporary(platform, slot, { id = id, identity = identity })
            or "empty"
        verdicts[#verdicts + 1] = slot:gsub("Slot$", "") .. "=" .. verdict
    end
    lines[#lines + 1] = "PROBE enchant | reader " .. table.concat(verdicts, " ")
    return lines
end

-- Shapeshift forms as the client lists them, and the reader's active form.
function sections.forms(platform)
    local api = platform.api
    local count = platform:read(api.GetNumShapeshiftForms)
    local forms = {}
    if addon.isInteger(count, 0, 10) then
        for index = 1, count do
            local ok, _, active, castable, spell = pcall(api.GetShapeshiftFormInfo or error, index)
            forms[#forms + 1] = ok
                    and ("%d:%s:%s:%s"):format(
                        index,
                        Probe.format(platform, spell),
                        Probe.format(platform, active),
                        Probe.format(platform, castable)
                    )
                or (index .. ":error")
        end
    end
    return {
        ("PROBE forms | index=%s count=%s list(index:spell:active:castable)=%s readerSpell=%s"):format(
            Probe.call(platform, api.GetShapeshiftForm),
            Probe.format(platform, count),
            #forms > 0 and table.concat(forms, ",") or "none",
            Probe.format(platform, addon.ProfileReader.activeFormSpellID(platform))
        ),
    }
end

local function talentSummary(talents)
    if type(talents) ~= "table" then
        return "rows=0"
    end
    local feral, other = addon.DruidUpgrade.feralRanks(talents)
    return ("rows=%d feralRanks=%d otherRanks=%d"):format(#talents, feral, other)
end

-- Talents and role read the way the scoring reads them: the live committed
-- read and the scoring profile the comparisons use.
function sections.talents(platform, core)
    local api = platform.api
    local specs = api.C_SpecializationInfo
    local index = specs and platform:read(specs.GetSpecialization)
    local live, combat, status = addon.ProfileReader.build(platform, platform:time() or 0)
    local lines = {
        ("PROBE talents | live status=%s spec=%s info=%s role=%s primary=%s %s"):format(
            tostring(status or "nil"),
            Probe.format(platform, index),
            addon.isInteger(index, 1, 32) and Probe.call(platform, specs.GetSpecializationInfo, index) or "NA",
            Probe.format(platform, combat and combat.role),
            Probe.format(platform, combat and combat.primary),
            talentSummary(live and live.values)
        ),
    }
    local profiles = core and core.profiles
    local profile = profiles and core.character and profiles:localProfile(core.character)
    if profile then
        local scoring = profiles:scoringProfile(core.character, profile)
        local talents = scoring.talents and scoring.talents.values
        local role = scoring.combat and scoring.combat.role
        local scale = addon.DruidUpgrade.scale(role, talents or {})
        lines[#lines + 1] = ("PROBE talents | scoring status=%s role=%s %s druidScale=%s"):format(
            tostring(scoring.buildStatus),
            Probe.format(platform, role),
            talentSummary(talents),
            tostring(scale or "none")
        )
    else
        lines[#lines + 1] = "PROBE talents | scoring profile=none"
    end
    -- The second talent group, read as DungeonLoot.second uses it.
    local other, reason = addon.ProfileReader.otherBuild(platform, platform:time() or 0, combat)
    local group = platform:read(specs and specs.GetActiveSpecGroup)
    local asked = addon.isInteger(group, 1, 2)
        and platform:read(specs.GetSpecialization, false, false, 3 - group)
    lines[#lines + 1] = ("PROBE talents | second status=%s spec=%s role=%s primary=%s native=%s %s"):format(
        other and "read" or tostring(reason or "nil"),
        Probe.format(platform, other and other.combat.name),
        Probe.format(platform, other and other.combat.role),
        Probe.format(platform, other and other.combat.primary),
        Probe.format(platform, asked or nil),
        talentSummary(other and other.talents.values)
    )
    return lines
end

-- Weapon skills as the profile reader stores them.
function sections.skills(platform)
    local combat = addon.ProfileReader.combat(platform, platform:time() or 0)
    local skills, ids = combat and combat.skills or {}, {}
    for id in pairs(skills) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    local parts = {}
    for _, id in ipairs(ids) do
        parts[#parts + 1] = ("%d=%s/%s"):format(id, tostring(skills[id].rank), tostring(skills[id].maximum))
    end
    return { "PROBE skills | " .. (#parts > 0 and table.concat(parts, " ") or "none") }
end

-- Which build gates pass on this client.
function sections.gates(platform)
    local client = platform:build()
    local plain = { version = platform:plain(client.version), build = platform:plain(client.build) }
    local parts = {}
    for _, gate in ipairs(Probe.gates) do
        parts[#parts + 1] = ("%s[>=%d]=%s"):format(
            gate[1],
            gate[2],
            addon.buildAtLeast(plain, "1.60.1", gate[2]) and "on" or "off"
        )
    end
    return { "PROBE gates | build=" .. tostring(plain.build) .. " " .. table.concat(parts, " ") }
end

local function method(platform, object, name)
    if type(object) ~= "table" then
        return "missing"
    end
    return Probe.call(platform, object[name], object)
end

-- /played capture: the request, the chat frames that listen for its answer
-- and whether the private record holds a value. Never the values.
function sections.played(platform, core)
    local api = platform.api
    local frame = api.ChatFrame1
    local record, level = nil, platform:read(api.UnitLevel, "player")
    if core and core.private then
        local ok, value = pcall(core.private.record, core.private)
        record = ok and type(value) == "table" and value or nil
    end
    local byLevel = record and record.playedByLevel
    local function set(value)
        return value ~= nil and "set" or "unset"
    end
    return {
        ("PROBE played | RequestTimePlayed=%s NUM_CHAT_WINDOWS=%s ChatFrame1.TIME_PLAYED_MSG=%s record=%s seconds=%s level=%s"):format(
            type(api.RequestTimePlayed),
            Probe.format(platform, api.NUM_CHAT_WINDOWS),
            type(frame) == "table" and Probe.call(platform, frame.IsEventRegistered, frame, "TIME_PLAYED_MSG")
                or "missing",
            record and "yes" or "none",
            set(record and record.playedSeconds),
            set(type(byLevel) == "table" and addon.isInteger(level, 1, 255) and byLevel[level] or nil)
        ),
    }
end

-- Race HUD: the sounds it plays and the screen it centres on.
function sections.racehud(platform)
    local api = platform.api
    local kit = type(api.SOUNDKIT) == "table" and api.SOUNDKIT or {}
    local function sound(name)
        local value = kit[name]
        return ("%s=%s:%s"):format(name, type(value), Probe.format(platform, value))
    end
    return {
        ("PROBE racehud | %s %s UIParent center=%s width=%s height=%s"):format(
            sound("LOOT_WINDOW_COIN_SOUND"),
            sound("LEVEL_UP"),
            method(platform, api.UIParent, "GetCenter"),
            method(platform, api.UIParent, "GetWidth"),
            method(platform, api.UIParent, "GetHeight")
        ),
    }
end

local function materialList(pairs_)
    local parts = {}
    for _, pair in ipairs(pairs_) do
        parts[#parts + 1] = pair[1] .. "x" .. pair[2]
    end
    return #parts > 0 and table.concat(parts, ",") or "none"
end

local function openProfession(platform, trades)
    if not trades or platform:read(trades.IsTradeSkillReady) ~= true then
        return nil
    end
    for _, name in ipairs({ "GetChildProfessionInfo", "GetBaseProfessionInfo" }) do
        local info = platform:read(trades[name])
        if type(info) == "table" then
            local id = platform:plain(info.parentProfessionID)
            if not addon.isInteger(id, 1, 4294967295) then
                id = platform:plain(info.professionID)
            end
            if addon.isInteger(id, 1, 4294967295) then
                return id
            end
        end
    end
end

-- Profession APIs, then the open window's route recipe as the client
-- describes it next to the route's own materials.
function sections.professions(platform)
    local api = platform.api
    local present = {}
    for _, path in ipairs(Probe.professionFunctions) do
        present[#present + 1] = path .. "=" .. tostring(type(resolve(api, path)) == "function")
    end
    present[#present + 1] = "WOW_PROJECT_ID=" .. Probe.format(platform, api.WOW_PROJECT_ID)
    local lines = { "PROBE professions | " .. table.concat(present, " ") }
    local trades = api.C_TradeSkillUI
    local skill = openProfession(platform, trades)
    if not skill then
        lines[#lines + 1] = "PROBE professions | no window"
        return lines
    end
    local rows = addon.ProfileReader.professions(platform, 0, nil, true)
    local row
    for _, candidate in ipairs(rows and rows.values or {}) do
        if candidate.id == skill then
            row = candidate
        end
    end
    local step = row
        and addon.ProfessionRoutes.step({ id = skill, rank = row.rank, maximum = row.maximum }, "Horde")
    local recipe = step and step.recipe and step.recipe.id
    if not recipe then
        lines[#lines + 1] = ("PROBE professions | window skill=%d rank=%s route=none"):format(
            skill,
            row and (row.rank .. "/" .. row.maximum) or "unknown"
        )
        return lines
    end
    local info = platform:read(trades.GetRecipeInfo, recipe)
    local schematic = platform:read(trades.GetRecipeSchematic, recipe, false)
    local slots = type(schematic) == "table" and platform:plain(schematic.reagentSlotSchematics)
    local client = "unreadable"
    if type(slots) == "table" then
        local found = {}
        for index, slot in ipairs(slots) do
            if index > 12 then
                break
            end
            local plain = type(slot) == "table" and slot or {}
            local reagents = platform:plain(plain.reagents)
            local first = type(reagents) == "table" and platform:plain(reagents[1])
            local item = type(first) == "table" and platform:plain(first.itemID)
            found[#found + 1] =
                { Probe.format(platform, item), Probe.format(platform, plain.quantityRequired) }
        end
        client = materialList(found)
    end
    lines[#lines + 1] = ("PROBE professions | window skill=%d rank=%d/%d step=%d recipe=%d learned=%s client=%s route=%s"):format(
        skill,
        row.rank,
        row.maximum,
        step.index,
        recipe,
        type(info) == "table" and Probe.format(platform, info.learned)
            or (info == nil and "nil" or "unreadable"),
        client,
        materialList(step.materials or {})
    )
    return lines
end

-- Ricette mancanti at login: per profession of the character, how many
-- learned recipes the last read of its window saved (none: the list waits
-- for one open), the missing and unresolved recipes of the checklist, and
-- the last "Apri <professione>" attempt.
function sections.learned(_, core)
    local recipes = core and core.recipes
    if not recipes or not core:verified() then
        return { "PROBE learned | unavailable" }
    end
    local parts = {}
    for _, skill in ipairs(recipes.checklist:professions(core.platform:time() or 0)) do
        local saved = recipes:savedLearned(skill.id)
        local count = 0
        for _ in pairs(saved or {}) do
            count = count + 1
        end
        local job = recipes.checklist.jobs[skill.id]
        local missing = 0
        for _ in pairs(job and job.missing or {}) do
            missing = missing + 1
        end
        parts[#parts + 1] = ("%d=%s missing=%d pending=%d%s"):format(
            skill.id,
            saved and ("saved:" .. count) or "none",
            missing,
            job and #job.pending or 0,
            job and job.input and " reading" or ""
        )
    end
    return {
        ("PROBE learned | %s open=%s"):format(
            #parts > 0 and table.concat(parts, "; ") or "no-profession",
            recipes.openState or "none"
        ),
    }
end

-- Spell names of the routes and the race HUD.
function sections.spellnames(platform)
    local api, parts = platform.api, {}
    local spells = api.C_Spell
    for _, id in ipairs(Probe.spells) do
        local name = spells and platform:read(spells.GetSpellName, id)
        if name == nil then
            name = platform:read(api.GetSpellInfo, id)
        end
        parts[#parts + 1] = name == nil and (id .. "=nil")
            or ('%d="%s"'):format(id, Probe.format(platform, name))
    end
    return { "PROBE spellnames | " .. table.concat(parts, " ") }
end

-- Item names; an uncached item asks the client to load it, and the next
-- press prints its name.
function sections.itemnames(platform)
    local api, parts = platform.api, {}
    local items = api.C_Item
    for _, id in ipairs(Probe.items) do
        local name = items and platform:read(items.GetItemNameByID, id)
        if name == nil then
            name = platform:read(api.GetItemInfo, id)
        end
        if name == nil then
            if items then
                platform:read(items.RequestLoadItemDataByID, id)
            end
            parts[#parts + 1] = id .. "=loading"
        else
            parts[#parts + 1] = ('%d="%s"'):format(id, Probe.format(platform, name))
        end
    end
    return { "PROBE itemnames | " .. table.concat(parts, " ") }
end

-- Auction prices: which sources answer on this client. World of Tools is
-- read from its SavedVariables, so only the shape is printed (its keys can
-- hold realm names); Auctionator through its public API. Prices of a few
-- common materials show which source wins and how old it is.
Probe.priceItems = { 2318, 2319, 4234, 2589, 2592, 4306, 2770, 2771 }

function sections.prices(platform, core)
    local api, parts = platform.api, {}
    local wot = api.WorldOfToolsDB
    local data = type(wot) == "table" and wot.auctionData
    local count = 0
    if type(data) == "table" then
        for _ in pairs(data) do
            count = count + 1
        end
    end
    parts[#parts + 1] = ("wot=%s auctionData=%s(%d)"):format(type(wot), type(data), count)
    local character = api.WorldOfToolsCharDB
    local shared = api.WorldOfToolsAPI
    parts[#parts + 1] = ("wotArrow=%s wayList=%s wotApi=%s tomtom=%s"):format(
        type(api.WorldOfToolsArrow),
        type(character) == "table" and type(character.wayList) or "nil",
        tostring(type(shared) == "table" and platform:plain(shared.version)),
        type(api.TomTom)
    )
    -- What both addons do, and whether its switches are where Viperium looks for them.
    for _, row in ipairs(core and core.settings and addon.ToolsOverlap.list(core) or {}) do
        parts[#parts + 1] = row.key .. "=" .. row.choice
    end
    local prices = core and core.prices
    local store = prices and prices.worldOfToolsStore and select(2, pcall(prices.worldOfToolsStore, prices))
    parts[#parts + 1] = "wotStore=" .. (type(store) == "table" and "found" or "none")
    local auctionator = api.Auctionator
    local v1 = type(auctionator) == "table" and type(auctionator.API) == "table" and auctionator.API.v1
    parts[#parts + 1] = ("auctionator=%s v1=%s price=%s age=%s vendor=%s"):format(
        type(auctionator),
        type(v1),
        type(v1) == "table" and type(v1.GetAuctionPriceByItemID) or "nil",
        type(v1) == "table" and type(v1.GetAuctionAgeByItemID) or "nil",
        type(v1) == "table" and type(v1.GetVendorPriceByItemID) or "nil"
    )
    local ah = api.C_AuctionHouse
    local functions = {}
    for _, name in ipairs({
        "SendBrowseQuery",
        "SendSearchQuery",
        "GetBrowseResults",
        "GetItemSearchResultInfo",
        "GetCommoditySearchResultInfo",
        "GetNumCommoditySearchResults",
        "MakeItemKey",
        "ReplicateItems",
        "GetNumReplicateItems",
    }) do
        functions[#functions + 1] = name
            .. "="
            .. tostring(type(ah) == "table" and type(ah[name]) == "function")
    end
    local lines = {
        "PROBE prices | " .. table.concat(parts, " "),
        "PROBE prices | ah " .. table.concat(functions, " ") .. " QueryAuctionItems=" .. tostring(
            type(api.QueryAuctionItems) == "function"
        ) .. " merchant=" .. tostring(type(api.GetMerchantItemInfo) == "function"),
    }
    if prices and prices.auction then
        local rows = {}
        for _, id in ipairs(Probe.priceItems) do
            local ok, row = pcall(prices.auction, prices, id)
            if ok and type(row) == "table" then
                rows[#rows + 1] = ("%d=%s:%s:%dh"):format(
                    id,
                    tostring(row.source),
                    type(row.price) == "number" and number(row.price) or "?",
                    math.floor((row.age or 0) / 3600)
                )
            else
                rows[#rows + 1] = id .. "=none"
            end
        end
        lines[#lines + 1] = "PROBE prices | items " .. table.concat(rows, " ")
    end
    return lines
end

local function mapName(platform, maps, id)
    local info = maps and platform:read(maps.GetMapInfo, id)
    local name = type(info) == "table" and platform:plain(info.name)
    return type(name) == "string" and name or nil
end

-- Map names of the route vendors, a bounded search for Mount Hyjal under
-- Kalimdor and the player's current map.
function sections.maps(platform)
    local api, parts = platform.api, {}
    local maps = api.C_Map
    for _, id in ipairs(Probe.maps) do
        local name = mapName(platform, maps, id)
        parts[#parts + 1] = ('%d="%s"'):format(id, name and clean(name) or "nil")
    end
    local hits, visited = {}, 0
    local children = maps and maps.GetMapChildrenInfo
    local function scan(parent, depth)
        local list = platform:read(children, parent)
        if type(list) ~= "table" then
            return
        end
        for _, child in ipairs(list) do
            visited = visited + 1
            if visited > 300 or #hits >= 4 then
                return
            end
            local id = type(child) == "table" and platform:plain(child.mapID)
            local name = type(child) == "table" and platform:plain(child.name)
            if addon.isInteger(id, 1, 1000000) then
                if type(name) == "string" and name:find("Hyjal", 1, true) then
                    hits[#hits + 1] = ('%d="%s"'):format(id, clean(name))
                end
                if depth < 3 then
                    scan(id, depth + 1)
                end
            end
        end
    end
    local hyjal
    if type(children) == "function" then
        scan(1414, 1)
        hyjal = #hits > 0 and table.concat(hits, ",") or ("none(visited=" .. visited .. ")")
    else
        hyjal = "missing"
    end
    return {
        "PROBE maps | " .. table.concat(parts, " "),
        ("PROBE maps | hyjal=%s best=%s"):format(
            hyjal,
            maps and Probe.call(platform, maps.GetBestMapForUnit, "player") or "missing"
        ),
    }
end

-- Tooltip templates the item reader parses.
function sections.strings(platform)
    local api, parts = platform.api, {}
    for _, name in ipairs({
        "SHIELD_BLOCK_TEMPLATE",
        "ARMOR_TEMPLATE",
        "DPS_TEMPLATE",
        "SPEED",
        "ITEM_MIN_SKILL",
        "ITEM_MIN_LEVEL",
        "ITEM_REQ_SPECIALIZATION",
    }) do
        local value = api[name]
        parts[#parts + 1] = name
            .. "="
            .. (value == nil and "missing" or ('"' .. Probe.format(platform, value) .. '"'))
    end
    return { "PROBE strings | " .. table.concat(parts, " ") }
end

-- The rooms the client named in the last dungeon followed, with the step shown.
function sections.walk(_, core)
    local record = core and core.private and core.private.record and core.private:record()
    local run, parts = record and record.dungeonWalk, {}
    for _, row in ipairs(type(run) == "table" and run.trail or {}) do
        parts[#parts + 1] = ('"%s":%s'):format(clean(row[1]), row[2])
    end
    return {
        ("PROBE walk | %s %s"):format(
            type(run) == "table" and tostring(run.key) or "none",
            table.concat(parts, " ")
        ),
    }
end

local function statKeys(platform, link)
    local items = platform.api.C_Item
    local source = items and platform:read(items.GetItemStats, link)
    if type(source) ~= "table" then
        return nil
    end
    local parts = {}
    for raw, hidden in pairs(source) do
        local key, value = platform:plain(raw), platform:plain(hidden)
        if type(key) == "string" then
            local short = key:match("^ITEM_MOD_(.+)_SHORT$") or key
            local known = addon.UpgradeReader.statName(key) and "" or "?"
            parts[#parts + 1] = known .. short .. ":" .. Probe.format(platform, value)
        end
    end
    table.sort(parts)
    return table.concat(parts, ",")
end

-- Raw GetItemStats keys of every equipped item; `?` marks a key the item
-- reader does not map (it makes the comparison partial).
function sections.items(platform)
    local lines = {}
    for _, slot in ipairs(addon.Profile.slots) do
        local link = equippedLink(platform, slot)
        local id = addon.Order.item(link)
        if id then
            lines[#lines + 1] = ("PROBE itemstats | %s=%d %s"):format(
                slot:gsub("Slot$", ""),
                id,
                statKeys(platform, link) or "stats=unreadable"
            )
        end
    end
    return lines
end

-- Shield block value: structured stat and tooltip line of two shields.
function sections.shields(platform)
    local api, parts = platform.api, {}
    local items, tooltips = api.C_Item, api.C_TooltipInfo
    for _, id in ipairs(Probe.shields) do
        local link = "item:" .. id
        local stats = statKeys(platform, link)
        if not stats and items then
            platform:read(items.RequestLoadItemDataByID, id)
        end
        local block = "none"
        local data = tooltips and platform:read(tooltips.GetHyperlink, link)
        local rows = type(data) == "table" and platform:plain(data.lines)
        if type(rows) == "table" then
            for _, row in ipairs(rows) do
                local left = type(row) == "table" and platform:plain(row.leftText)
                if type(left) == "string" and left:find("[Bb]lock") then
                    block = '"' .. clean(left) .. '"'
                    break
                end
            end
        else
            block = tooltips and "unreadable" or "missing"
        end
        parts[#parts + 1] = ("%d stats=%s tooltipBlock=%s"):format(id, stats or "loading", block)
    end
    return { "PROBE shield | " .. table.concat(parts, " | ") }
end

-- Existence of the client functions the addon guards.
function sections.api(platform)
    local api = platform.api
    local key, missing = {}, {}
    for _, path in ipairs(Probe.keyFunctions) do
        key[#key + 1] = path .. "=" .. tostring(type(resolve(api, path)) == "function")
    end
    local present = 0
    for _, path in ipairs(Probe.guardedFunctions) do
        if type(resolve(api, path)) == "function" then
            present = present + 1
        else
            missing[#missing + 1] = path
        end
    end
    return {
        "PROBE api | " .. table.concat(key, " "),
        ("PROBE api | guarded present=%d/%d missing=%s"):format(
            present,
            #Probe.guardedFunctions,
            #missing > 0 and table.concat(missing, ",") or "none"
        ),
    }
end

Probe.order = {
    "header",
    "pane",
    "ratings",
    "forms",
    "talents",
    "skills",
    "enchant",
    "gates",
    "played",
    "racehud",
    "professions",
    "learned",
    "spellnames",
    "itemnames",
    "maps",
    "prices",
    "strings",
    "walk",
    "shields",
    "items",
    "api",
}

--- The probe lines for this client. `core` is optional (scoring profile).
function Probe.lines(platform, core)
    local lines = {}
    for _, name in ipairs(Probe.order) do
        local ok, result = pcall(sections[name], platform, core)
        if ok and type(result) == "table" then
            for _, line in ipairs(result) do
                lines[#lines + 1] = line
            end
        else
            lines[#lines + 1] = "PROBE " .. name .. " | error"
        end
    end
    return lines
end

function Probe.append(core, lines)
    local platform = core and core.platform
    if not platform or type(platform.read) ~= "function" then
        lines[#lines + 1] = "PROBE header | platform=unavailable"
        return
    end
    for _, line in ipairs(Probe.lines(platform, core)) do
        lines[#lines + 1] = line
    end
end
