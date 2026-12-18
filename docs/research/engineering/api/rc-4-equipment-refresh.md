# RC.4 equipment refresh

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-API.md](../../../FOREVER-API.md) at public base `00bf1c8`.
- **Search keys:** RC.4 equipment refresh

`PLAYER_EQUIPMENT_CHANGED` provides the numeric `equipmentSlot` and the Boolean `hasCurrent`. RC.4 maps the slot with the documented `C_PaperDollInfo.GetInventorySlotInfo` result and checks actual inventory data before recording an item or an empty slot. An unavailable event slot requests a full local read. Source and mock validated. [Equipment event](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PaperDollInfoDocumentation.lua#L383-L392) · [Slot lookup](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PaperDollInfoDocumentation.lua#L163-L178).




RC.23 uses `UICheckButtonArtTemplate` for option checkboxes, the native checked-state methods and `GameFontBlack` on the filled primary button. The build 71139 UI export includes the checkbox template and the font object. The group board smoke fixture exercises the checked state and both form and board tabs. Native rendering remains pending. [Checkbox template](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_SharedXML/Shared/Button/CheckButtonTemplates.xml#L42-L60).


### RC.24 assistance and dungeon catalogue

| Capability | Verified source | Runtime handling |
|---|---|---|
| Quest entry requirement | The build 71139 `QuestInfo` has `level` and `difficultyLevel`. Camelot prints difficulty in the journal. QuestieDB v1.1.10 for Forever exposes `LibQuestieDB.Quest.requiredLevel(questID) → number?` separately from quest level. [Journal API][groups-quest-api] · [Camelot journal][rc24-camelot-quests] · [QuestieDB Forever package][rc24-questiedb] | Source and mock. Read the public API when the independently installed database is already loaded. The package includes no QuestieDB code or data. Otherwise use the journal difficulty, capped at the author's current level. Unknown thresholds keep the request on the board without an alert. |
| Dungeon options | The Camelot group finder reads `C_LFGList.GetAvailableActivityGroups(2)` and `GetAvailableActivities(2, groupID)`, with group 0 covering ungrouped entries. It prefers `shortName` in the activity metadata. [Native activity list][rc24-native-lfg] · [Metadata][signal-lfg] | Source and mock. Gather and deduplicate entries from both reads, show suggested levels and prioritize entries in the player's range. An unreadable source has a distinct empty state. The menu creates no native listings. |

[groups-quest-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua
[rc24-camelot-quests]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_FrameXMLUtil/Camelot/QuestUtilsOverrides.lua#L6-L9
[rc24-native-lfg]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Listing.lua#L996-L1054
[rc24-questiedb]: https://www.curseforge.com/wow/addons/questiedb/files/9979998
[signal-lfg]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua
