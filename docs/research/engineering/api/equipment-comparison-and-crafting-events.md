# Equipment comparison and crafting events

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-API.md](../../../FOREVER-API.md) at public base `00bf1c8`.
- **Search keys:** Equipment comparison and crafting events

| Capability | Forever 1.60.1.71139 source | Verification and fallback |
|---|---|---|
| Item fields and eligibility | `C_Item.GetItemInfo` exposes minimum level, equipment slot, class, subclass, bind type and set ID. `C_PlayerInfo.CanUseItem(itemID)` provides a local Boolean. `C_Item.GetItemUniquenessByID` exposes unique status and limit category. [Item APIs][item] · [Player API][upgrade-player] | Source + mock. Use current eligibility plus typed tooltip restrictions and slot rules. For other characters, use observed skill or equipped subclass and readable restrictions. Return unknown where required data is missing. |
| Stats, effects and talents | `C_Item.GetItemStats(link)` returns a stat table. `C_TooltipInfo.GetHyperlink(link)` supplies readable lines, including usage requirements and typed effects. The specialization API exposes primary stat and role. [Item APIs][item] · [Tooltip types][upgrade-tooltip] · [Specialization][specialization] | Source + mock. Whitelist supported stats and use localized native templates for weapon DPS and speed. Effects, sets, enchants and unsupported stats lower confidence. Feral scores use committed talent definition IDs and distinct Bear and Cat priorities. Live calibration is pending. [Feral references](../../../../REFERENCES.md#feral-equipment-scoring) |
| Combat rating conversion | `GetCombatRatingBonusForCombatRatingValue(ratingIndex, value)` returns a number or nil. Camelot defines `CR_DODGE`, `CR_HIT_MELEE`, `CR_CRIT_MELEE` and `CR_HASTE_MELEE`. [Generated player API][rating-api] · [Camelot rating constants][rating-constants] | Source + mock. Cache conversion factors for the current character's level. Use the raw rating and flag a partial comparison when a changed rating cannot be converted or belongs to a remote character. |
| Craft provenance | `TRADE_SKILL_ITEM_CRAFTED_RESULT(data)` publishes item ID, GUID, link and enchant status. `GetRecipeRequirements` provides a separate requirement read. [Tradeskill event][upgrade-trade] · [Crafted data][upgrade-types] | Source + mock. Attribute only within the owned pane, with a known registered recipe for the output. Suppress matching active orders. Record the craft and suggestions locally. Live Camelot event delivery is unverified. |
| Item selection and comparison art | The pinned Artifact UI reads `GetCursorInfo()` as type, item ID and item link. `C_Item.GetItemIconByID(itemInfo)` returns a nullable texture file ID. [Native cursor usage](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ArtifactUI/Blizzard_ArtifactPerks.lua#L758-L776) · [Item API][item] | Source + mock. Validate an item cursor payload, return the native cursor after copying the link, and start a local comparison. Offer the name picker as an alternative. Native drag, tooltip and texture rendering remain pending. |

Pawn 2.14.8 ships a Forever file with Interface 16001 and a CC BY-NC-ND 3.0 license. The reviewed package uses separate scoring and localized tooltip handling, including slot and variant-specific comparison. Viperium uses an original scoring model and native reads without importing that package. [Pawn Forever file][upgrade-pawn].


### Bags and observed equipment modifications

| Capability | Forever source | Verification and fallback |
|---|---|---|
| Bag capacity and family | `C_Container.ContainerIDToInventoryID`, `GetContainerNumSlots`, `GetContainerNumFreeSlots`, `C_Item.GetItemFamily`, `Enum.BagIndex.ReagentBag` and the localized `CONTAINER_SLOTS` template. [Container API][bag-api] · [Item API][item] · [Earlier runtime strings][bag-strings] | Source + mock. Read the worn bag capacity directly and the proposed bag capacity from a matched native tooltip. Require the same family for equipped regular or specialty bag replacements. Use the reagent slot for reagent bags. Unreadable data yields an incomplete or unavailable comparison. |
| Enhancements and sets | `C_Item.GetItemUpgradeInfo(link)` returns current and maximum rank when available. `C_Item.GetWeaponEnchantInfo(Enum.WeaponSlot.*)` reports temporary effects on the player. `C_Item.GetItemStats(link)`, the permanent enchant tooltip line and the observed set ID identify the supported comparison inputs. [Item API][item] · [Native temporary effect UI][weapon-enchant] · [Tooltip type][upgrade-tooltip] | Source + mock. Read a single-field permanent modification difference from actual native stats and keep it in the original score once. Display observed set piece counts and effect text without estimated proc or set bonus values. Native rank or reforging participation in Camelot remains unverified. |

[bag-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua
[bag-strings]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/GlobalStrings/itIT.lua#L5023
[item]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua
[rating-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua#L334-L347
[rating-constants]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua
[specialization]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpecializationInfoDocumentation.lua
[upgrade-pawn]: https://www.curseforge.com/wow/addons/pawn/files/9736137
[upgrade-player]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PlayerInfoDocumentation.lua
[upgrade-tooltip]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TooltipInfoSharedDocumentation.lua
[upgrade-trade]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua
[upgrade-types]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUITypesDocumentation.lua
[weapon-enchant]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_BuffFrame/BuffFrame.lua#L763-L799
