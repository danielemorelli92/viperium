# ChestSlot: historical stale upgrade after swap

- **Scope:** Viperium offline tree `bb03d2a9d2d81781b357838b14f430a6c5aa281a`, before the reported correction.
- **Evidence:** Historical offline reproduction, not a live benchmark. The original fixture is not redistributed.
- **Provenance:** Historical Viperium development audit; compare the separate [equipment evidence fixtures](item-stat-set-evidence.md).

With the same candidate, replacing the equipped chest piece left the old **+10** comparison visible during re-read. After the new snapshot became available and the view returned from simulation, comparison gave **−10** and the recommendation disappeared. The numbers are fixture deltas, not advice about any gear.

Regression invariant: never display a confirmed recommendation for the previous item in the affected slot while its replacement is still being read. Once the new snapshot settles, recommendations and comparison should agree. This case does not measure processing time, require invalidating unrelated slots, or establish that a later build still has the defect.
