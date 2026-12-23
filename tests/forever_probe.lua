local addon, equal, test = ...
local Probe = addon.ForeverProbe

local SECRET = setmetatable({}, {
    __tostring = function()
        error("a secret value was formatted")
    end,
    __concat = function()
        error("a secret value was concatenated")
    end,
})

-- A level-50 Tauren Druid in Bear Form with a partial client: some
-- functions are missing, some answers are secret and one call fails.
local function client()
    local equipped = {
        [1] = { id = 15001, link = "|cff1eff00|Hitem:15001::::::::50:::::|h[Fixture Helm]|h|r" },
        [16] = { id = 15016, link = "|cff1eff00|Hitem:15016::::::::50:::::|h[Fixture Staff]|h|r" },
    }
    local slots = {
        HeadSlot = 1,
        NeckSlot = 2,
        ShoulderSlot = 3,
        ShirtSlot = 4,
        ChestSlot = 5,
        WaistSlot = 6,
        LegsSlot = 7,
        FeetSlot = 8,
        WristSlot = 9,
        HandsSlot = 10,
        Finger0Slot = 11,
        Finger1Slot = 12,
        Trinket0Slot = 13,
        Trinket1Slot = 14,
        BackSlot = 15,
        MainHandSlot = 16,
        SecondaryHandSlot = 17,
        RangedSlot = 18,
        TabardSlot = 19,
    }
    local api = {
        WOW_PROJECT_ID = 18,
        CR_DEFENSE_SKILL = 2,
        CR_DODGE = 3,
        CR_HIT_MELEE = 6,
        CR_CRIT_MELEE = 9,
        CR_EXPERTISE = 24,
        CR_HIT_SPELL = SECRET,
        SHIELD_BLOCK_TEMPLATE = "%d Block",
        Enum = { WeaponSlot = { MainHand = 0, OffHand = 1 } },
    }
    api.issecretvalue = function(value)
        return value == SECRET
    end
    api.GetBuildInfo = function()
        return "1.60.1", "71619", "Dec 1 2026", 16001
    end
    api.UnitLevel = function()
        return 50
    end
    api.UnitClass = function()
        return "Druido", "DRUID", 11
    end
    api.UnitRace = function()
        return "Tauren", "Tauren", 6
    end
    api.UnitName = function()
        return "Probe Fixture Hero"
    end
    api.GetShapeshiftForm = function()
        return 1
    end
    api.GetNumShapeshiftForms = function()
        return 2
    end
    api.GetShapeshiftFormInfo = function(index)
        return 132276, index == 1, true, index == 1 and 9634 or 768
    end
    api.C_PaperDollInfo = {
        GetInventorySlotInfo = function(slot)
            return slots[slot]
        end,
    }
    api.GetInventoryItemID = function(_, index)
        return equipped[index] and equipped[index].id
    end
    api.GetInventoryItemLink = function(_, index)
        return equipped[index] and equipped[index].link
    end
    api.UnitStat = function(_, index)
        if index == 3 then
            return SECRET, 200, 10, 0
        end
        return 40 + index, 50 + index, 5, 0
    end
    api.UnitArmor = function()
        return 1500, 6800, 6800, 0, 0
    end
    api.UnitAttackPower = function()
        return 420, 30, 0
    end
    api.UnitAttackSpeed = function()
        return 2.5, nil
    end
    api.UnitDamage = function()
        error("restricted")
    end
    api.GetCritChance = function()
        return 12.345678
    end
    api.GetSpellCritChance = function(school)
        return school
    end
    api.GetDodgeChance = function()
        return 18.5
    end
    api.UnitDefense = function()
        return 250, 8
    end
    api.GetHitModifier = function()
        return 0
    end
    api.GetExpertise = function()
        return 1.5, 0, 0
    end
    api.GetCombatRatingBonusForCombatRatingValue = function(rating, value)
        return value / ({ [2] = 1.5, [3] = 10, [6] = 8, [9] = 11, [24] = 8 })[rating]
    end
    api.GetCombatRating = function(rating)
        return rating == 2 and 12 or 0
    end
    api.GetCombatRatingBonus = function(rating)
        return rating == 2 and 8 or 0
    end
    api.C_Item = {
        GetWeaponEnchantInfo = function(slot)
            return { { hasEnchant = slot == 0, expiration = SECRET } }
        end,
        GetItemStats = function(link)
            if link:find("15001", 1, true) then
                return {
                    ITEM_MOD_STAMINA_SHORT = 12,
                    ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 7,
                    ITEM_MOD_FIRE_DAMAGE = 3,
                }
            elseif link == "item:1203" then
                return { ITEM_MOD_BLOCK_VALUE_SHORT = 33, RESISTANCE0_NAME = 1800 }
            end
        end,
        RequestLoadItemDataByID = function() end,
    }
    api.C_Map = { GetBestMapForUnit = function() end }
    api.RequestTimePlayed = function() end
    return api
end

test("Forever probe reads the pane, ratings and enchants and survives missing and secret answers", function()
    local platform = addon.Platform.new(client())
    local lines = Probe.lines(platform)
    local text = table.concat(lines, "\n")
    assert(#lines <= 150, "probe too long: " .. #lines)
    for _, line in ipairs(lines) do
        assert(line:match("^PROBE [a-z]+ | "), line)
        assert(not line:find(" | error", 1, true), line)
    end
    local function has(fragment)
        assert(text:find(fragment, 1, true), "missing: " .. fragment .. "\n" .. text)
    end
    has(
        "PROBE header | v="
            .. addon.version
            .. " client=1.60.1.71619 iface=16001 project=18 level=50 class=DRUID/11 race=Tauren/6 form=1:9634 gear=Head:15001,MainHand:15016"
    )
    has("sta=secret/200/10/0")
    has("str=41/51/5/0")
    has("armor=1500/6800/6800/0/0 ap=420/30/0 rap=missing speed=2.5/nil")
    has("PROBE damage | melee=error ranged=missing")
    has("PROBE crit | melee=12.346 ranged=missing spell=holy:2,fire:3")
    has("UnitDefense=250/8 dodge=18.5 parry=missing")
    has("expertise=1.5/0/0")
    has("PROBE cr | CR_DEFENSE_SKILL id=2 per100=66.667 rating=12 bonus=8")
    has("PROBE cr | CR_DODGE id=3 per100=10 rating=0 bonus=0")
    -- A secret rating global counts as undefined, never as a number.
    assert(text:match("undefined=[^\n]*HIT_SPELL"))
    has("percentPerRating dodge=0.1 hit=0.125 crit=0.091 haste=nil expertise=0.125")
    has(
        "forms | index=1 count=2 list(index:spell:active:castable)=1:9634:true:true,2:768:false:true readerSpell=9634"
    )
    has("C_Item main={1={expiration=secret,hasEnchant=true}} off={1={expiration=secret,hasEnchant=false}}")
    has("legacy GetWeaponEnchantInfo=missing")
    has("reader MainHand=active SecondaryHand=empty")
    has("gates | build=71619 talentAttribute[71346]=off")
    has('SHIELD_BLOCK_TEMPLATE="%d Block" ARMOR_TEMPLATE=missing')
    has("1203 stats=BLOCK_VALUE:33,RESISTANCE0_NAME:1800 tooltipBlock=missing")
    has("12602 stats=loading")
    has("PROBE itemstats | Head=15001 ?ITEM_MOD_FIRE_DAMAGE:3,DEFENSE_SKILL_RATING:7,STAMINA:12")
    has("C_TradeSkillUI.OpenTradeSkill=false")
    has("C_Map.GetBestMapForUnit=true")
    has("RequestTimePlayed=true")
    assert(text:match("guarded present=%d+/%d+ missing=[^\n]*C_SuperTrack%.GetSuperTrackedQuestID"))
    -- No names: not even the player's own, nor item names from links.
    assert(not text:find("Probe Fixture Hero", 1, true))
    assert(not text:find("Fixture Helm", 1, true))
    assert(not text:find("Druido", 1, true))
end)

test("Forever probe gives one readable line per section on an empty client", function()
    local lines = Probe.lines(addon.Platform.new({}))
    equal(#lines > 0, true)
    for _, line in ipairs(lines) do
        assert(line:match("^PROBE [a-z]+ | "), line)
        assert(not line:find(" | error", 1, true), line)
    end
    local text = table.concat(lines, "\n")
    assert(text:find("level=missing", 1, true))
    assert(text:find("gear=none", 1, true))
    assert(text:find("PROBE cr | undefined=WEAPON_SKILL,DEFENSE_SKILL", 1, true))
end)
