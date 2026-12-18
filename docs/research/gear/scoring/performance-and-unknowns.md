# Gear comparison: async data and performance baselines

- **Scope/build:** WoW Forever 1.60.1.71427 or earlier; follow individual source revisions.
- **Evidence:** Offline reproductions and historical 2.22 observation, not a live fix
- **Provenance:** December 2026 Viperium research synthesis. [Model and snapshot boundaries](model-and-build-evidence.md)
- **Search keys:** cold 40 seconds item metadata retry 18 35 40 120 33 49 HandsSlot HeadSlot equip cache

Historic live cold open took about 40 seconds; no diagnostic timing isolated the cause. A single swap hid unrelated valid rows. Offline delayed item example: item ready t=3 reread only at t=9 without an event; repeated evaluations 18→35 for one delayed item, 40→120 for never-ready stress. A bounded experiment reported 33 instead of 49 evaluations with multiple delays; unbounded/no-progress variant rejected. Preserve equivalent output, timely invalidation, positive controls and measured frame/interaction latency. Use HeadSlot swap with unchanged HandsSlot as a checkpoint, do not claim a time improvement from test count. Known no upgrade, incomplete comparison, ineligible and empty slot are distinct.

## ChestSlot stale recommendation

- **Scope:** Viperium offline tree `bb03d2a9d2d81781b357838b14f430a6c5aa281a`, before the reported correction.
- **Evidence:** Historical offline reproduction, not a live benchmark. The original fixture is not redistributed.
- **Provenance:** Historical Viperium development audit; compare the separate [equipment evidence fixtures](item-stat-set-evidence.md).

With the same candidate, replacing the equipped chest piece left the old **+10** comparison visible during re-read. After the new snapshot became available and the view returned from simulation, comparison gave **−10** and the recommendation disappeared. The numbers are fixture deltas, not advice about any gear.

Regression invariant: never display a confirmed recommendation for the previous item in the affected slot while its replacement is still being read. Once the new snapshot settles, recommendations and comparison should agree. This case does not measure processing time, require invalidating unrelated slots, or establish that a later build still has the defect.
