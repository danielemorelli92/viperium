# Branch inventory after handoff cleanup

Git readback and the open-PR query were checked on 2026-12-21. The public repository had no open PRs. One redundant remote alias was removed, leaving five branches. Reachability below refers to commit ancestry. The independent private Git store was inspected locally and only reviewed source content crosses into the public snapshot.

| Ref | Tip | On handoff / public main | Open PR | Disposition |
| --- | --- | --- | --- | --- |
| `handoff/viperium-2026-12-21` | current branch | yes / no | no | Keep as the resumable checkpoint |
| `main` | `71c17e8` | yes / yes | no | Keep |
| `docs/archivio-ricerche` (removed) | `11b1ed8` | yes / yes | no | Remote alias removed after both ancestry checks. The commit remains reachable from both branches |
| `milestone/0.1-foundations` | `d3e9f5d` | yes / yes | no | Keep if used as a milestone marker |
| `docs/optional-world-of-tools` | `ddf8659` | no / no | no | Keep. The operative decision is indexed in the current audit below |
| `work/equipaggiamento-attunement` | `04d1ceb` | no / no | no | Keep. Checkpoint `2a3d2db` and branch-only tests require separate review |
| local `work` | `8596ebe` | yes / yes | no | Redundant local alias candidate after owner review |

## Targeted review

- World of Tools. The [current audit](../research/ecosystem/world-of-tools/follow-up.md#136-source-delta-and-integration-decisions-20-december-2026) already records the useful decision from `ddf8659`: detect support per capability, allow standalone fallback, and avoid duplicate active tracking. The independent waypoint-ownership gate remains in effect. No older files were imported.
- Equipment and Attunement. The branch retains separate evidence, including `tests/attunement_barrow.lua`, `tests/comparison_views.lua` and `tests/upgrade_item_detail_main_smoke.lua`, which are absent from this handoff. Preserve it for an explicit feature and test comparison before integrating any change.
- CI. `Viperium checks` runs on PRs and pushes to `main` or `milestone/0.1-foundations`. There were zero check runs for the original handoff push. This cleanup is documentation only, verified by ancestry, remote readback and `git diff --check`. The offline runtime smoke evidence is in [START_HERE.md](START_HERE.md).

The following private refs have no public open PR, and none of their commit identities is an ancestor of public handoff or main. Keep them locally for provenance and rollback. Those marked “ancestor” are already represented by the tested private cumulative line. The one divergent ref has identical planner and fixture blobs to the cumulative tip, and its two commits are patch-equivalent to changes in that line. It needs no supplemental public branch.

| Private ref | Tip | Relative to tested private tip | Disposition |
| --- | --- | --- | --- |
| `codex/calendar-notice-importance` | `68f43b3` | ancestor | Keep locally for review |
| `codex/combined-smallfish-batch` | `cf6a7ae` | ancestor | Keep locally for review |
| `codex/combined-thunder-bluff` | `8254bad` | ancestor | Keep locally for review |
| `codex/farm-int-01-2272` | `2abb1db` | ancestor | Keep locally for review |
| `codex/farm-inventory-gate` | `fbdbf8d` | divergent, patch-equivalent | Keep locally for review |
| `codex/farm-map-local` | `9c49b01` | ancestor | Keep locally for review |
| `codex/farm-next-projection` | `6b9c0d9` | ancestor | Keep locally for review |
| `codex/farm-private-diagnostics` | `2d063fd` | ancestor | Keep locally for review |
| `codex/farm-skinning-skillup` | `58aad68` | ancestor | Keep locally for review |
| `codex/farm-verified-material-sources` | `6e0b0a5` | ancestor | Keep locally for review |
| `codex/first-aid-batch-card` | `ca87fb3` | ancestor | Keep locally for review |
| `codex/guardian-gloves-relog` | `997254b` | ancestor | Keep locally for review |
| `codex/horde-secondary-unlocks` | `1767336` | ancestor | Keep locally for review |
| `codex/leatherworking-last-reading` | `cf244c8` | tested tip | Keep exact private checkpoint |
| `codex/leveling-journal-turn-in` | `ac1f2ef` | ancestor | Keep locally for review |
| `codex/leveling-starter-picks` | `75b324a` | ancestor | Keep locally for review |
| `codex/professions-current-action` | `19e87ee` | ancestor | Keep locally for review |
| `codex/single-cooking-batch-card` | `9de65bb` | ancestor | Keep locally for review |
| `codex/single-cooking-fishing` | `e1ff065` | ancestor | Keep locally for review |
| `codex/viperium-integrated-candidate` | `e8c2bfa` | ancestor | Keep locally for review |
| `transfer/prof-ux-runtime` | `e388158` | ancestor | Keep locally for review |

The private cumulative worktree, the older delta worktree and the local public-repository checkout were clean. No unpublished working-tree files were needed. The handoff excludes private build outputs, saved game state, raw observations, archives, third-party packages and deployment configuration. Public research branches remain separate.

| Additional private backup ref | Tip | On handoff / public main | Open PR | Disposition |
| --- | --- | --- | --- | --- |
| `transfer/professions-764c109-checks` | `649f682` | no / no | no | Keep backup. Three unique fixture files preserved in [historical checks](../../checks/history/README.md), outside the cumulative runner |
