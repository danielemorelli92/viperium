# WoW Forever build and hotfix register

- **Scope/build:** WoW Forever Historical baselines through 1.60.1.71427; live client 1.60.1.71542 observed 2026-12-18.
- **Evidence:** Historical build provenance
- **Provenance:** December 2026 Viperium research synthesis. [BlizzTrack](https://www.blizztrack.com/view/wowf) · [Blizzard hotfixes](https://us.forums.blizzard.com/en/wow/t/wow-forever-hotfixes-december-10-2026/2403040) · [WoWSims 71427 state](https://github.com/wowsims/gamedata/blob/ea68852082c8ab60ac6e1b5149da0fb661993a0a/state.json)
- **Search keys:** wowf Camelot 16001 71139 71309 71346 71427 71542 hotfix

71139 was the early installed baseline in Research 02; 71309 was used for some external tables; 71346 was the regional client reference for the class notes; 71427 was observed in the later checkpoint and anchors the loot and post-match audits. Keep installed build, addon version, static revision, and dated server hotfix distinct. A server fix need not change DB2. Revalidate only affected entries.

On 2026-12-18, regional wowf metadata showed EU and US **1.60.1.71542**, indexed at 00:58 UTC, replacing **1.60.1.71427**. See the [71542 evidence and limitations](../../forever/changelog/build-71542.md) and the [dated Blizzard notes](../../forever/changelog/README.md). Historical 71427 test results retain their original scope; a newer client does not revalidate them.

On 2026-12-19 at 08:30 UTC, [BlizzTrack](https://blizztrack.com/view/wowf?type=versions) still showed EU live **1.60.1.71542** (metadata indexed 2026-12-18 22:52 UTC). CDN configuration changed without a change of build ID. The [December 18 Blizzard hotfix](https://worldofwarcraft.blizzard.com/en-gb/news/24315281/wow-forever-hotfixes-november-23-2026) is a separate dated entry, not proof of a new client or changed APIs.
