# RC.21 selectors and native calendar agenda

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-API.md](../../../FOREVER-API.md) at public base `00bf1c8`.
- **Search keys:** RC.21 selectors and native calendar agenda

Item search uses `C_Item.GetItemInfo` and `GetItemIDForItemInfo` for exact cached names and supplements those with known native bag, saved bank and module entries. The API does not expose a complete name index. Zone search reads `C_Map.GetMapChildrenInfo(root, UIMapType.Zone, true)` and the active map hierarchy. Fallbacks remain names-only and show an unavailable or empty state. [Item API][item] · [Map API][groups-map-api].

On an explicit click, `C_Calendar.OpenCalendar()` initializes the native calendar. The agenda reads `GetMonthInfo(0)`, `GetNumDayEvents(offset, date)` and `GetDayEvent(offset, date, index)` for the selected day. It uses the client's displayed wall time, stores only a 15-second UI cache and leaves guild synchronization to Viperium's own calendar. Availability and display on the live 71139 client remain pending. [Calendar API][calendar-api].

| Capability | Forever 1.60.1.71139 evidence | Behavior and remaining verification |
|---|---|---|
| Party status | `GROUP_ROSTER_UPDATE`, `GetNumGroupMembers()`, `IsInGroup()`, `UnitGUID("partyN")`. [Party API][calendar-party-api] · [Runtime globals][globals] | Source + mock. Share aggregate status only. Reconcile accepted characters against readable native party units. An unreadable count remains unknown. |
| Quest comparison and completion | `C_QuestLog.IsOnQuest`, `GetTitleForQuestID`, `IsQuestFlaggedCompleted`, `QUEST_LOG_UPDATE`, `QUEST_TURNED_IN(questID, xpReward, moneyReward)`. [Quest API][groups-quest-api] | Source + mock. Evaluate only selected quest IDs and persist positive local evidence. Observe the native event and cache behavior on the live client. |
| Map suggestion | `C_Map.GetBestMapForUnit("player")`, `C_Map.GetMapInfo(uiMapID)`. [Map API][groups-map-api] | Source + mock. Compare the local map to a deliberately attached help zone. The game map is unmodified and membership positions stay local. |


### RC.22 guild activity signals

| Capability | Build 71139 evidence | Runtime handling |
|---|---|---|
| Active quests and same-zone questing | `C_QuestLog.GetNumQuestLogEntries()`, `GetInfo(index)`, `IsOnQuest(questID)`, `GetQuestsOnMap(uiMapID)`. `C_Map.GetBestMapForUnit("player")` and `GetMapInfo(uiMapID)` provide the map and its parent. [Quest API][groups-quest-api] · [Map API][groups-map-api] | Source and mock. Match a local active quest on the current map or a matching journal section. Unavailable map or journal evidence rules out same-zone alerts. Shared quest matching still uses independently readable active IDs. Help authors supply the minimum level. |
| Dungeon catalogue and levels | `C_LFGList.GetAvailableActivities(2, 0)` and `GetActivityInfoTable(activityID)`. `GroupFinderActivityInfo` exposes `minLevel`, `minLevelSuggestion` and `maxLevelSuggestion`. [LFG documentation][signal-lfg] | Source and mock. Display readable valid levels. The author can supply a missing value. The selected name is carried as a fallback for readers whose local catalogue has no entry. |
| Dungeon quest defaults | `C_QuestLog.GetInfo(index)` exposes journal headers and `ReadyForTurnIn(questID)` reports turn-in readiness. The native quest map uses `GetQuestUiMapID(questID, ignoreWaypoints)`. `C_Map.GetMapInfo(uiMapID)` identifies dungeon maps and parents. [Quest API][groups-quest-api] · [Map API][groups-map-api] · [Quest map][rc28-quest-map] | Source and mock. Match active journal quests to the exact localized activity name in the journal section or on a dungeon map. Skip reported turn-in-ready quests. Missing associations leave the manual selector available. Native matching coverage remains pending. |
| Forever PvP bracket | `C_PvP.GetLevelUpBattlegrounds(level)` returns IDs, names, icons and epic flags. `GetBattlegroundInfo(index)` exposes availability and map metadata. Their documented results omit matchmaking bracket boundaries. [PvP documentation][signal-pvp] | Model rules use the owner-confirmed Forever bracket table. Mock coverage includes entry levels, the level 60 bracket and the 51–60 Alterac Valley exception. Native queue comparison pending. |
| Player-initiated whisper | `ChatFrameUtil.SendTell(name [, chatFrame])` opens a native whisper draft. [Chat source][signal-whisper] | Source. The action appears when the function and a roster recipient are available. Native interaction pending. |

[calendar-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/CalendarDocumentation.lua
[calendar-party-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua
[globals]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/GlobalAPI.lua
[groups-map-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua
[groups-quest-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua
[item]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua
[rc28-quest-map]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestMapFrame.lua#L1098-L1103
[signal-lfg]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua
[signal-pvp]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PvpInfoDocumentation.lua
[signal-whisper]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua#L367-L386
