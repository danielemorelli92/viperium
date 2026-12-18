# Gear comparison: async data and performance baselines

- **Scope/build:** WoW Forever 1.60.1.71427 or earlier; follow individual source revisions.
- **Evidence:** Offline reproductions and historical 2.22 observation, not a live fix
- **Provenance:** December 2026 Viperium research synthesis. [Model and snapshot boundaries](model-and-build-evidence.md)
- **Search keys:** cold 40 seconds item metadata retry 18 35 40 120 33 49 HandsSlot HeadSlot equip cache

Historic live cold open took about 40 seconds; no diagnostic timing isolated the cause. A single swap hid unrelated valid rows. Offline delayed item example: item ready t=3 reread only at t=9 without an event; repeated evaluations 18→35 for one delayed item, 40→120 for never-ready stress. A bounded experiment reported 33 instead of 49 evaluations with multiple delays; unbounded/no-progress variant rejected. Preserve equivalent output, timely invalidation, positive controls and measured frame/interaction latency. Use HeadSlot swap with unchanged HandsSlot as a checkpoint, do not claim a time improvement from test count. Known no upgrade, incomplete comparison, ineligible and empty slot are distinct.
