# Enchanting services: recipe capture and the trade enchant slot

- **Scope/build:** WoW Forever client 1.60.1 build 71139 (Gethe export `d9c22e32cb240afb82bb2ecefbb78ef935333f59`), checked 2026-12-21. Applies to Viperium service orders (SPECIFICATION S5).
- **Evidence:** Client source and generated API documentation, plus one public Forever add-on listing. Nothing below was observed in a live client.
- **Provenance:** Raw files fetched from `raw.githubusercontent.com/Gethe/wow-ui-source/<revision>/…`; add-on listing on CurseForge. No code was copied.
- **Search keys:** enchanting, incantamento, service order, servizio, trade enchant slot, TRADE_ENCHANT_SLOT, CraftEnchant, TradeskillRecipeType

## Findings

| Question | Finding | Source | Status |
|---|---|---|---|
| Legacy Craft frame (`GetCraftInfo`, `CRAFT_SHOW`) for Enchanting? | The build-71139 export has no `Blizzard_CraftUI` add-on and no `CraftUIDocumentation.lua` (both paths return 404). `Blizzard_Professions.toc` loads its `[Game]` Camelot variants (`AllowLoadGameType camelot`), so Enchanting uses the same retail-style Professions frame and `C_TradeSkillUI` as the other crafts. | [Blizzard_Professions.toc][toc] | Source only |
| Are enchants enumerated with the other recipes? | `CraftingRecipeSchematic` has `recipeType` (`Enum.TradeskillRecipeType`: Item 1, Salvage 2, **Enchant 3**, Gathering 4) and a nilable `outputItemID`. `TradeSkillRecipeInfo` has `isEnchantingRecipe`. The Viperium reader already walks `GetAllRecipeIDs()` on the owned pane, so no separate capture path is needed. | [TradeSkillUITypesDocumentation.lua][types] | Source only. Whether Forever's enchant schematics report `quantityMin`/`quantityMax` 1 is unverified. |
| Does an enchant produce an item? | No. Enchant recipes target an item: `C_TradeSkillUI.CraftEnchant(recipeSpellID, numCasts, craftingReagents, itemTarget)` takes an `ItemLocation`, and the native crafting page labels the button `CREATE_PROFESSION_ENCHANT`. The function is marked `SecretArguments = "AllowedWhenUntainted"`, which means it is protected, so an add-on must not automate it. | [TradeSkillUIDocumentation.lua][api] · [Blizzard_ProfessionsCrafting.lua][crafting] | Source only |
| How is a customer's item enchanted? | Camelot loads the family (Mainline) `TradeFrame.lua`: `MAX_TRADE_ITEMS = 7`, `TRADE_ENCHANT_SLOT = MAX_TRADE_ITEMS`. The customer puts the item in their slot 7 ("Will not be traded"). The enchanter casts the enchant on the recipient's slot 7. The enchant is applied when both players accept and the trade completes. | [TradeFrame.lua][trade] | Source only. Slot behaviour is long-standing game behaviour, not checked on Forever. |
| What can be read? | `GetTradeTargetItemInfo(7)` returns `name, texture, numItems, quality, isUsable, enchantment, itemID`. `GetTradePlayerItemInfo(7)` returns `name, texture, numItems, quality, enchantment, canLoseTransmog, isBound, itemID`. The native frame shows `enchantment` in green, or `TRADEFRAME_NOT_MODIFIED_TEXT` when nothing is staged. `TRADE_TARGET_ITEM_CHANGED(slot)` and `TRADE_PLAYER_ITEM_CHANGED(slot)` fire on slot changes. | [TradeFrame.lua][trade] · [TradeInfoDocumentation.lua][tradeinfo] | Source only. The exact text of `enchantment` (spell name or effect) is unverified. |
| What proves that the enchant was applied? | No dedicated event exists. The best evidence is a staged slot-7 `enchantment` from the order partner, followed by both accept flags in `TRADE_ACCEPT_UPDATE` and then `UI_INFO_MESSAGE` with `LE_GAME_ERR_TRADE_COMPLETE`. Viperium already uses this sequence for item trades. `TRADE_POTENTIAL_BIND_ENCHANT` only warns that the item may become bound. | [TradeInfoDocumentation.lua][tradeinfo] · [TradeFrame.lua][trade] | Source only. Treat as a hint, never as automatic completion. |
| Do Forever players enchant through trade? | Enchanting4Ever (Forever flavour, 1.60.1) advertises a fast-enchant bar on the trade window, and it needs the Enchanting window opened once to read recipes. | [CurseForge listing][e4e] | Third-party claim |

## Consequences for Viperium

- Service orders use recipes with a readable schematic and no output item. The local reader marks `recipeType == Enchant` explicitly. Remote profiles keep the existing wire format, so on their side a readable output without an item is what counts.
- Delivery is always in person (trade). Completion requires the requester's explicit confirmation. Evidence from a slot-7 enchantment only offers a one-click confirmation, and nothing is cast or accepted by the add-on.

## Live checks still needed

1. Open Enchanting on Forever and confirm `GetRecipeSchematic(id).recipeType == 3`, `outputItemID == nil` and `quantityMin/Max == 1` for one enchant (for example Enchant Bracer – Minor Health, 7418).
2. Enchant a guild member's item through trade. On both clients, print `GetTradePlayerItemInfo(7)` and `GetTradeTargetItemInfo(7)` before acceptance and record the `enchantment` text.
3. Confirm that `LE_GAME_ERR_TRADE_COMPLETE` arrives after an enchant-only trade.

[toc]: https://raw.githubusercontent.com/Gethe/wow-ui-source/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Professions/Blizzard_Professions.toc
[types]: https://raw.githubusercontent.com/Gethe/wow-ui-source/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUITypesDocumentation.lua
[api]: https://raw.githubusercontent.com/Gethe/wow-ui-source/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua
[crafting]: https://raw.githubusercontent.com/Gethe/wow-ui-source/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Professions/Blizzard_ProfessionsCrafting.lua
[trade]: https://raw.githubusercontent.com/Gethe/wow-ui-source/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/TradeFrame.lua
[tradeinfo]: https://raw.githubusercontent.com/Gethe/wow-ui-source/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeInfoDocumentation.lua
[e4e]: https://www.curseforge.com/wow/addons/enchanting4ever
