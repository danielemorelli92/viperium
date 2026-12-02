# Viperium — reference research checklist

These are candidate sources, not verified API contracts. Earlier conversation identified possible Forever branches; availability, exact names, licensing and current build must be rechecked by Codex. Prefer actual client-generated API docs and UI source to generic guides. Record URL, commit/build, accessed date, API signature, event semantics, test results and fallback. Do not vendor the reference addons.

## API sources
- https://github.com/reckhou/WoWBlzCode
- https://github.com/Ketho/BlizzardInterfaceResources
- https://github.com/Gethe/wow-ui-source
- https://warcraft.wiki.gg/wiki/World_of_Warcraft_API (generic reference, verify Forever)
- Blizzard addon policy: https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534 (verify applicable latest terms)
- Client probe: `/run print(GetBuildInfo())`; verify actual TOC Interface field and client branch. If supported, export interface code with native client tooling; do not assume a specific command exists.

## Reference addons for agent to study
| Reference | What to learn |
|---|---|
| https://www.curseforge.com/wow/addons/guildtool | distributed sync, recipe discovery, orders, events, fishing |
| https://www.curseforge.com/wow/addons/guild-muster | permissions, roster, distributed organization; proprietary code must not be copied |
| Pawn | item scoring and comparison, weights |
| Altoholic | account-wide snapshot and cache patterns |
| Postal | mail event semantics and attachment tracking |
| TradeSkillMaster | recipe/material indexing |
| World of Tools | compatibility and overlapping features; do not replicate map tracking |
| [OneForAll - Forever](https://www.curseforge.com/wow/addons/oneforall-forever) | Equipment evaluation, staged recipe sync, and scoped performance measurement |
| GuildOS / TOGTools | candidate references if available and relevant; verify actual functionality |

## Capability matrix to create in milestone 0.1
Roster and guild identity (GetGuildInfo, C_GuildInfo, roster API, last online); GUID, talents (C_Traits or other), professions (C_TradeSkillUI or other), learned recipe IDs, recipe item ↔ spell ↔ output mapping and prerequisites; inventory/equip, bank cache, item stats/effects; chat transport and prefix, sender, channel/limits, throttle; server time; quest log/completion; trade success/cancel and partner/slots; mail send success, attachments, sender, subject, retrieval/returns; crafting/loot provenance, fishing, gathering, kill, duel, zone; group and protected invite APIs; RequestTimePlayed/TIME_PLAYED_MSG; addon UI/minimap and combat lockdown. These identifiers are hypotheses, not confirmed Forever signatures. Verify partial data, async loading, offline semantics, restrictions and localization.

## Libraries to evaluate
AceComm, ChatThrottleLib, LibSerialize, LibDeflate, AceDB, LibDataBroker, LibDBIcon, SHA-256 implementation. Prefer minimal, compatible dependencies; record source, version, license and notices. No unnecessary backend, network client, or runtime framework.

## Distribution and tooling
- https://support.curseforge.com/ (verify unlisted WoW projects, moderation, direct install and auto-update)
- https://authors.curseforge.com/
- https://docs.github.com/
- https://developers.openai.com/learn/codex
- https://luals.github.io/ ; https://github.com/JohnnyMorganz/StyLua ; https://github.com/lunarmodules/luacheck

Milestone 0.1 findings and the pinned source revisions are recorded in the [Forever capability matrix](docs/FOREVER-API.md).
The [profile and delivery research](docs/FOREVER-RESEARCH.md) includes GuildTool's recipe reads, the Forever package of TradeSkillMaster, and Postal's inbox handling. The [release guide](RELEASE.md#unlisted-app-distribution-check) records the CurseForge findings.

## OneForAll - Forever

Reviewed on 2026-12-02 from Smoergi's CurseForge file `OneForAll-6.7.1.zip` (9955533). Its manifest targets Interface 16001 and declares GPL-3.0-or-later. The archive was inspected outside the checkout. The following observations inform independent Viperium work. [Project and license](https://www.curseforge.com/wow/addons/oneforall-forever) · [Reviewed file](https://www.curseforge.com/wow/addons/oneforall-forever/files/9955533).

| Area | Observed behavior | Relevance to Viperium |
|---|---|---|
| Gear comparison | `UI/GearValue.lua` can select an explicit scale or infer one from the dominant talent tree. It uses different weights during leveling and at level 60 and supports optional Pawn scales. | Use the same items across distinct roles to calibrate Viperium independently. Showing the active role or scale beside the estimate would make differences such as the staff comparison easier to interpret. |
| Guild recipes | `UI/ProfessionGuild.lua` compares a sorted recipe-ID fingerprint after scans, paces sends, and retains the previous profession list until all indexed fragments arrive. Cross-guild search is disabled in this version. | Apply per-profession change detection before sending, preserving Viperium's verified guild routing and complete-snapshot replacement. |
| Performance | `UI/GearPlanner.lua` yields during large item comparisons. `Profiler.lua` can attribute CPU time to files and callbacks when the game's profiler is enabled. | Reuse Viperium's sliced work for large scans and measure the phases inside the existing debug capture to investigate the RC.13 slow cycles. |
