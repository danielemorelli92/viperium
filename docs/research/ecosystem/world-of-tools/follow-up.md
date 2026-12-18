# World of Tools: coexistence and Gear+

- **Scope/build:** WoW Forever 1.60.1.71427 or earlier; follow individual source revisions.
- **Evidence:** Historical source review; current Gear+ open
- **Provenance:** December 2026 Viperium research synthesis. [CurseForge releases](https://www.curseforge.com/wow/addons/world-of-tools/files/all)
- **Search keys:** WorldOfTools Gear+ Guild+ TomTom Fishing+ coesistenza spec build

Follow the [historical matrix](source-review-132.md), not assumed current behavior. Verify last released core/data/maps packages and Interface ID. For Gear+ inspect automatic build resolution, reversible manual override, persistence and return to automatic without mutating actual talents. Do not copy protected sources, read private add-on settings, force-load modules or compete with active position or navigation surfaces.

## Gear Plus release timeline

The [1.3.2 historical source matrix](source-review-132.md) covers core 1.3.2, data 1.2.6 and maps 1.0.7. The following entries are later publisher release notes, not source review or a native compatibility test.

- **Provenance:** [1.3.4](https://www.curseforge.com/wow/addons/world-of-tools/files/10255794) · [1.3.4.1](https://www.curseforge.com/wow/addons/world-of-tools/files/10278539) · [1.3.5](https://www.curseforge.com/wow/addons/world-of-tools/files/10289260) · [legacy provider decision](https://github.com/danielemorelli92/viperium/commit/ddf8659ab141be0038f27d46ab136b4dc2b69a58)

The publisher's 1.3.4 release notes describe Automatic scoring following active specialization after dual-spec switches instead of following a plan for the inactive spec. 1.3.5 is the latest Forever release visible in the checked publisher listing on 2026-12-18 and describes displaying per-slot item levels, mean item level and a Gear+ score in Inspect, with reduced comparison confidence across classes. 1.3.4.1 notes represent an intermediate revision, not the current source. Treat these as behavioral test cases for the future character profile: A→B→A with an inactive plan, auto/manual distinction and no inference when data is missing. Do not assert public callable APIs or reuse code/data. The older optional-provider branch records a design rule: companion absent/disabled/no supported interface means native/manual standalone fallback; active companion means avoid duplicate pins/trackers. A publisher UI claim is not an interface contract.
