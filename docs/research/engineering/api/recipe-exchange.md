# Recipe exchange

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-API.md](../../../FOREVER-API.md) at public base `00bf1c8`.
- **Search keys:** Recipe exchange

| Capability | Forever 1.60.1.71139 source | Verification and fallback |
|---|---|---|
| Physical recipe and taught spell | `C_Item.GetItemInfoInstant` returns class and subclass in positions six and seven. Use `Enum.ItemClass.Recipe`, `Enum.ItemRecipeSubclass`, `C_TooltipInfo.GetItemByID`, the `ItemSpellTriggerLearn` line and `C_Item.GetItemSpell`. Corroborate a candidate spell with `C_TradeSkillUI.GetProfessionInfoByRecipeID`. [Item API][item] · [Item enums][exchange-enums] · [Tooltip API][exchange-tooltip] · [Tooltip types][exchange-tooltip-types] · [Tradeskill API][upgrade-trade] | Source + mock. Validate actual learning line fields, asynchronous data and alternate physical items on build 71139. A generic trigger or unsupported metadata leaves the recipe unresolved. |
| Skill and other requirements | Read native `ITEM_MIN_SKILL` and `ITEM_MIN_LEVEL` templates and typed `UsageRequirement` lines, including `Specialization`. [Tooltip types][exchange-tooltip-types] · [Earlier runtime strings][bag-strings] | Source + mock. Compare native tooltips for real recipes. Keep unknown or additional requirements visible as uncertain. Remote absence from a learned-recipe snapshot does not prove the member has yet to learn it. |
| Transferable copies and completion | `ContainerItemInfo.isBound`, fresh container scans, `NEW_RECIPE_LEARNED` and positive learned results. [Container API][bag-api] · [Tradeskill API][upgrade-trade] | Source + mock. Offer eligibility requires an explicitly unbound copy in bags. Hold uncertain or incomplete character-bank reads. Revalidate event delivery and tab enumeration on the client. |
| Missing physical recipes | `GetRecipeInfo(recipeSpellID).learned` is a boolean when native recipe information is available. `C_Item.GetItemInfo(itemID)` provides the item bind type. [Tradeskill API][upgrade-trade] · [Item API][item] · [Catalogue provenance](../../../../REFERENCES.md#standalone-physical-recipe-catalogue) | Source + mock. Only an explicit false result enters the checklist. Missing native data remains pending or partial. Verify profession-pane requirements and item loading on the live client. |

[bag-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua
[bag-strings]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/GlobalStrings/itIT.lua#L5023
[exchange-enums]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemConstantsDocumentation.lua
[exchange-tooltip]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TooltipInfoDocumentation.lua
[exchange-tooltip-types]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TooltipInfoSharedDocumentation.lua
[item]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua
[upgrade-trade]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua
