# RC.5 fishing coexistence

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-RESEARCH.md](../../../FOREVER-RESEARCH.md) at public base `00bf1c8`.
- **Search keys:** RC.5 fishing coexistence

World of Tools 1.2.7 advertises one-key fishing and fast loot on Forever 1.60.1. It is All Rights Reserved. Treat the owner's observed behavior and the public feature descriptions as compatibility targets. Viperium reads the documented Blizzard events and has no dependency on the other addon's implementation or data. Keep map, native action bindings and personal fishing statistics outside the scope of guild competition scoring. [World of Tools 1.2.7][wot-forever] · [Native loot events][loot-events].

The RC.4 report saw a readable slot and matched personal receipt for a direct catch from the separate Professions pane. During Fishing+, a second slot cleared without a second loot opening. The 71139 API defines `LOOT_READY(autoloot)` independently of `LOOT_OPENED(autoLoot, isFromItem)`. RC.5 uses the earlier event only when `IsFishingLoot()` is positively readable. Its live report confirms two readable snapshots and matching personal receipts through the earlier event. Competition scoring and an abandoned-loot control remain pending. [Native loot events][loot-events] · [Test record](../../../../TESTING.md#rc4-fishing-observation-and-rc5-retest).

[loot-events]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/LootDocumentation.lua#L218-L266
[wot-forever]: https://www.curseforge.com/wow/addons/world-of-tools/files/9940116
