# Member profiles in 0.2.0-alpha.3

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-API.md](../../../FOREVER-API.md) at public base `00bf1c8`.
- **Search keys:** Member profiles in 0.2.0-alpha.3

| Area | Forever 1.60.1.71139 source | Verification and fallback |
|---|---|---|
| Roster details | `ClubMemberInfo.level`, `.classID` and `.race`. `C_CreatureInfo.GetClassInfo(classID).className`, `GetRaceInfo(raceID).raceName`. [Club docs][club] · [Blizzard member list][members] · [Creature docs][creature] | Source + mock. Only display fields from visible roster rows. Missing fields stay unknown. Compare fields on the client. |
| Current character's equipment | `C_PaperDollInfo.GetInventorySlotInfo(slotName)`, `GetInventoryItemID("player", slot)`, `GetInventoryItemLink("player", slot)`. `PLAYER_EQUIPMENT_CHANGED` and `GET_ITEM_INFO_RECEIVED`. [Camelot paper doll][paperDoll] · [Slot XML][paperDollSlots] · [Item docs][item] | Source + mock. Read the named equipment slots from the character pane, with ammo outside this scan. Keep the prior observation for an unreadable slot. Show the ID while a link is unavailable. Verify actual slot and event behavior on the client. |
| Current character's professions | `GetProfessions()` returns up to seven skill indices. `GetProfessionInfo(index)` provides localized name, skill rank, maximum and skill line ID. `SKILL_LINES_CHANGED` and `TRADE_SKILL_LIST_UPDATE`. [Camelot professions pane][professions] · [Runtime events][events] | Source + mock. Retain earlier dated entries when the latest successful scan omits them. An empty read may be a loading state. Confirm the live timing and how profession removal is signaled before clearing omitted entries. |

[club]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ClubDocumentation.lua
[creature]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/CreatureInfoDocumentation.lua
[events]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/Events.lua
[item]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua
[members]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Communities/CommunitiesMemberList.lua
[paperDoll]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua
[paperDollSlots]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrame.xml
[professions]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Professions/Camelot/Blizzard_ProfessionsFrame.lua
