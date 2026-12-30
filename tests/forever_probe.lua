local addon, _, equal, test = ...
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
    api.C_Item.GetItemNameByID = function(id)
        return id == 20754 and "Fixture Item 20754" or nil
    end
    api.GetItemInfo = function(id)
        return id == 249726 and "Fixture Item 249726" or nil
    end
    api.requested = {}
    api.C_Item.RequestLoadItemDataByID = function(id)
        api.requested[#api.requested + 1] = id
    end
    api.C_Spell = {
        GetSpellName = function(id)
            return id == 14293 and "Fixture Spell" or nil
        end,
    }
    api.GetSpellInfo = function(id)
        return id == 25127 and "Fixture Legacy Spell" or nil, nil, 1
    end
    local maps = {
        [1414] = { { mapID = 1445, name = "Fixture Zone" }, { mapID = 1447, name = "Fixture Zone 2" } },
        [1447] = { { mapID = 2000, name = "Mount Hyjal" } },
    }
    api.C_Map = {
        GetBestMapForUnit = function()
            return 1413
        end,
        GetMapInfo = function(id)
            return id == 1421 and { mapID = id, name = "Silverpine Forest" } or nil
        end,
        GetMapChildrenInfo = function(id)
            return maps[id] or {}
        end,
    }
    api.RequestTimePlayed = function() end
    api.NUM_CHAT_WINDOWS = 10
    api.ChatFrame1 = {
        IsEventRegistered = function(self, event)
            return self == api.ChatFrame1 and event == "TIME_PLAYED_MSG"
        end,
    }
    api.SOUNDKIT = { LOOT_WINDOW_COIN_SOUND = 120, LEVEL_UP = 888 }
    api.UIParent = {
        GetCenter = function()
            return 960, 540
        end,
        GetWidth = function()
            return 1920
        end,
        GetHeight = function()
            return 1080
        end,
    }
    -- Alchemy 60/150 with its window open: the route's Minor Mana Potion step.
    api.GetProfessions = function()
        return 1
    end
    api.GetProfessionInfo = function()
        return "Alchimia", 1, 60, 150, 0, 0, 171
    end
    api.C_TradeSkillUI = {
        IsTradeSkillReady = function()
            return true
        end,
        GetBaseProfessionInfo = function()
            return { professionID = 171 }
        end,
        GetRecipeInfo = function(id)
            return id == 2331 and { recipeID = id, learned = true } or nil
        end,
        GetRecipeSchematic = function(id)
            return id == 2331
                    and {
                        recipeID = id,
                        reagentSlotSchematics = {
                            { reagents = { { itemID = 785 } }, quantityRequired = 1 },
                            { reagents = { { itemID = 2447 } }, quantityRequired = 1 },
                            { reagents = { { itemID = 3371 } }, quantityRequired = SECRET },
                        },
                    }
                or nil
        end,
    }
    return api
end

test("Forever probe reads the pane, ratings and enchants and survives missing and secret answers", function()
    local api = client()
    local platform = addon.Platform.new(api)
    local record = { playedSeconds = 987654, playedByLevel = { [50] = 43210 } }
    local core = {
        private = {
            record = function()
                return record
            end,
        },
    }
    local lines = Probe.lines(platform, core)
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
    -- Live 71619 is a later build of the verified 1.60.1 client: every gate is on.
    has("gates | build=71619 talentAttribute[>=71346]=on")
    has("shamanMentalQuickness[>=71346]=on worldMapFarmLayer[>=71542]=on")
    has(
        "PROBE played | RequestTimePlayed=function NUM_CHAT_WINDOWS=10 ChatFrame1.TIME_PLAYED_MSG=true record=yes seconds=set level=set"
    )
    has(
        "PROBE racehud | LOOT_WINDOW_COIN_SOUND=number:120 LEVEL_UP=number:888 UIParent center=960/540 width=1920 height=1080"
    )
    has("C_GuildInfo.GuildRoster=false")
    has("C_TradeSkillUI.GetRecipeInfo=true")
    has("WOW_PROJECT_ID=18")
    has(
        "PROBE professions | window skill=171 rank=60/150 step=3 recipe=2331 learned=true client=785x1,2447x1,3371xsecret route=785x1,2447x1,3371x1"
    )
    has('14293="Fixture Spell" 25127="Fixture Legacy Spell"')
    has("1245250=nil")
    has('PROBE itemnames | 249726="Fixture Item 249726" 247786=loading')
    has('20754="Fixture Item 20754"')
    local requested = {}
    for _, id in ipairs(api.requested) do
        requested[id] = true
    end
    equal(requested[247786] and requested[275582] and not requested[20754] and not requested[249726], true)
    has('PROBE maps | 1421="Silverpine Forest" 1422="nil"')
    has('PROBE maps | hyjal=2000="Mount Hyjal" best=1413')
    -- /played is reported as set/unset only, never as a value.
    assert(not text:find("987654", 1, true))
    assert(not text:find("43210", 1, true))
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
    assert(text:find("PROBE professions | no window", 1, true))
    assert(
        text:find(
            "RequestTimePlayed=nil NUM_CHAT_WINDOWS=nil ChatFrame1.TIME_PLAYED_MSG=missing record=none",
            1,
            true
        )
    )
    assert(text:find("hyjal=missing best=missing", 1, true))
    assert(text:find("PROBE itemnames | 249726=loading", 1, true))
end)

test("build gates accept the verified build and later ones, never another client", function()
    local function at(version, build)
        return addon.buildAtLeast({ version = version, build = build }, "1.60.1", 71346)
    end
    equal(at("1.60.1", "71309"), false)
    equal(at("1.60.1", "71346"), true)
    equal(at("1.60.1", "71619"), true)
    equal(at("1.60.1", 71619), true)
    equal(at("1.60.2", "71567"), true)
    equal(at("1.61.0", "72000"), true)
    equal(at("1.60.2", "71309"), false)
    equal(at("1.15.9", "71619"), false)
    equal(at("2.60.1", "71619"), false)
    equal(at(nil, "71619"), false)
    equal(at("1.60.1", "71619a"), false)
    equal(at("1.60.1", nil), false)
    equal(addon.buildAtLeast(nil, "1.60.1", 71346), false)
    local function gates(version, build)
        local platform = addon.Platform.new({
            GetBuildInfo = function()
                return version, build
            end,
        })
        return table.concat(Probe.lines(platform), "\n")
    end
    local between = gates("1.60.1", "71400")
    assert(between:find("talentAttribute[>=71346]=on", 1, true), between)
    assert(between:find("worldMapFarmLayer[>=71542]=off", 1, true), between)
    local other = gates("1.15.9", "71619")
    assert(other:find("talentAttribute[>=71346]=off", 1, true), other)
    assert(other:find("worldMapFarmLayer[>=71542]=off", 1, true), other)
end)

test("Forever probe reports the auction price sources without printing World of Tools keys", function()
    local api = {
        WorldOfToolsDB = { auctionData = { ["SomeRealm-Horde"] = {} } },
        Auctionator = {
            API = {
                v1 = {
                    GetAuctionPriceByItemID = function()
                        return 120
                    end,
                },
            },
        },
        C_AuctionHouse = { SendBrowseQuery = function() end },
    }
    local core = {
        prices = {
            worldOfToolsStore = function()
                return nil
            end,
            auction = function(_, id)
                if id == 2318 then
                    return { source = "auctionator", price = 120, age = 7200 }
                end
            end,
        },
    }
    local text = table.concat(Probe.lines(addon.Platform.new(api), core), "\n")
    assert(
        text:find(
            "PROBE prices | wot=table auctionData=table(1) wotArrow=nil wayList=nil wotApi=false tomtom=nil wotStore=none auctionator=table v1=table price=function",
            1,
            true
        ),
        text
    )
    assert(text:find("PROBE prices | ah SendBrowseQuery=true", 1, true))
    assert(text:find("PROBE prices | items 2318=auctionator:120:2h 2319=none", 1, true))
    assert(not text:find("SomeRealm", 1, true))
end)
