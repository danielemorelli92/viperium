# Milestone 0.2 profiles

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-RESEARCH.md](../../../FOREVER-RESEARCH.md) at public base `00bf1c8`.
- **Search keys:** Milestone 0.2 profiles

### Armor proficiencies

The Camelot skills pane and generated skill API show skill rows with numeric IDs, categories and ranks. The native pane supplies a mapping for weapon skills. `C_SpellBook.IsSpellKnown(spellID, spellBank = Player) → bool` can include temporarily granted spells. `IsSpellInSpellBook` has broader semantics and also reports some override spells. The Camelot character pane uses `C_Item.IsEquippableItem(itemInfo)` to indicate whether to highlight slots for the item held by the cursor. [Skills pane][skills] · [skill API][skillApi] · [spellbook API][spellBook] · [character pane][paperDoll].

The Wowhead Forever 1.60.1 database lists Cloth (`9078`), Leather (`9077`), Mail (`8737`), Plate Mail (`750`) and Shield (`9116`) under Proficiencies. These IDs are candidates for a spellbook read on build 71139. The result for a particular class, level or training state requires a client check. An equipped item's subclass establishes the observed equipment type. Keep the profile's armor eligibility unknown until the candidate read has been compared with native character data. Unknown eligibility stays unknown for a missing or restricted result. [Cloth][cloth] · [Leather][leather] · [Mail][mailArmor] · [Plate Mail][plate] · [Shield][shield].

For the single-client check, compare two authorized characters with different native armor proficiencies and record the class, level, and which IDs return `true`. Include a character with shield or plate proficiency if one is available. Compare against the native proficiency display or a character with known training. The read-only probe prints IDs and booleans only.

```text
/run for _,id in ipairs({9078,9077,8737,750,9116}) do print(id,C_SpellBook.IsSpellKnown(id)) end
```

### Learned recipes

The native profession utilities use `C_TradeSkillUI.IsTradeSkillReady()` with a valid profession ID and max rank to draw the rank bar. Their list iterates `GetFilteredRecipeIDs()` and groups ranked recipes by following `previousRecipeID`. A visible recipe count depends on the list filter and grouping. The generated API exposes `GetRecipeInfo(recipeSpellID, recipeLevel?)`, `GetProfessionInfoByRecipeID(recipeSpellID)`, `TRADE_SKILL_DATA_SOURCE_CHANGING`, `TRADE_SKILL_DATA_SOURCE_CHANGED`, `TRADE_SKILL_LIST_UPDATE`, and `NEW_RECIPE_LEARNED(recipeID, recipeLevel?, baseRecipeID?)`. These events describe view changes or an individual learned recipe. The native frame uses `ProfessionInfo.sourceCounter` to detect source changes while switching profession views. A signal that guarantees the complete learned recipe set remains unverified. [Profession utilities][professionUtilities] · [professions frame][professionFrame] · [generated API][tradeSkillApi].

`GetAllRecipeIDs()` appears in the earlier runtime dump and in the `ReadModernRecipes` path of GuildTool 1.14.5, a Forever package with Interface 16001 and a GPLv3 project license. GuildTool checks for its own profession context and reads `.learned` from each candidate. TradeSkillMaster 4.15.9 explicitly includes Interface 16001 and a Camelot branch. Its profession adapter checks both readiness and `IsDataSourceChanging()` before scanning the filtered list. This check is a candidate for investigating stale panel reads. Viperium alpha.9 already keeps dated positive observations when a scan is partial or omits a previously learned recipe. [70938 runtime dump][runtime] · [GuildTool][guildTool] · [TradeSkillMaster][tsm].

For the single-client check, open an owned profession and compare a few known recipes and their outputs, including one late in the native list. Compare the readiness and counts just after opening, after the native list settles, and after setting a restrictive search filter. Open a second owned profession and, if accessible, a linked or guild view. The first profession's observations should remain intact and foreign recipes should stay out of the profile. If a recipe is learned during normal play, record whether it appears while the correct owned pane is open. Counts help diagnose loading and filters. Stable counts alone cannot prove completeness. The probe counts all candidates and candidates marked learned by the current view.

```text
/run local t=C_TradeSkillUI;local a=t.GetAllRecipeIDs and t.GetAllRecipeIDs() or {};local n=0;for _,i in ipairs(a) do local r=t.GetRecipeInfo(i);if r and r.learned then n=n+1 end end;print(t.IsTradeSkillReady(),#a,n)
```

The [0.2 exchange gate](../../../DEVELOPMENT.md#live-profile-exchange-gate) still needs a recipient to verify both the direct profile request and the offline character's profile obtained through an online alt. Record the receipt and the preserved original observation time. The existing 0.1 live discovery result and the 0.2 automated exchange fixtures remain documented in [TESTING.md](../../../../TESTING.md).

[cloth]: https://www.wowhead.com/forever/spell=9078/cloth
[guildTool]: https://www.curseforge.com/wow/addons/guildtool/files/9806650
[leather]: https://www.wowhead.com/forever/spell=9077/leather
[mailArmor]: https://www.wowhead.com/forever/spell=8737/mail
[paperDoll]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua#L1817-L1832
[plate]: https://www.wowhead.com/forever/spell=750/plate-mail
[professionFrame]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Professions/Blizzard_ProfessionsFrame.lua#L225-L243
[professionUtilities]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ProfessionsTemplates/Blizzard_Professions.lua
[runtime]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/GlobalAPI.lua
[shield]: https://www.wowhead.com/forever/spell=9116/shield
[skillApi]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SkillInfoDocumentation.lua
[skills]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/SkillsFrame.lua
[spellBook]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellBookDocumentation.lua#L721-L751
[tradeSkillApi]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua
[tsm]: https://www.curseforge.com/wow/addons/tradeskill-master/files/9718554
