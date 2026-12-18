# Group board and quest assistance

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-API.md](../../../FOREVER-API.md) at public base `00bf1c8`.
- **Search keys:** Group board and quest assistance

RC.21 enumerates the player's active quests with `C_QuestLog.GetNumQuestLogEntries()` and `GetInfo(index)`, with `IsOnQuest(id)` as the active check. The group editor reads activity names through `C_LFGList.GetAvailableActivities(category, 0)` and `GetActivityInfoTable(activityID)`, as used by the native Classic group finder. The verified source uses category 2 for dungeons and 118 for battlegrounds. An unavailable activity catalogue leaves the guild listing available with its category name. No native listing is created. [Classic categories](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Classic/LFGVanilla_Constants.lua) · [Native lookup](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_ParentFrame.lua#L246-L263).
