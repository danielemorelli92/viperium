# Forever API evidence overview

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-API.md](../../../FOREVER-API.md) at public base `00bf1c8`.
- **Search keys:** Forever API evidence overview

Reviewed 2026-11-27 for milestone 0.1. The owner reported `1.60.1 71139 16001 18` from `GetBuildInfo()` and `WOW_PROJECT_ID`. This confirms the target client identity and TOC number. Addon execution, return values under load, and traffic delivery still need in-game verification.

| Source | Identified client | Scope |
|---|---|---|
| [Gethe client export][gethe] | 1.60.1 / 71139 | Generated API documentation, Blizzard call sites and Camelot project constants |
| [WoWBlzCode client export][reckhou] | 1.60.1 / 71139 (`wowf`) | Independent export and search index |
| [Ketho runtime resource dump][ketho] | 1.60.1 / 70938 | `GetBuildInfo()` output, Interface 16001, project 18, legacy globals and registered events. Earlier build used as supporting evidence |
| [GuildTool][guildtool] and [Guild Muster][muster] manifests | 1.60.1, Interface 16001 | Current targeted addon packages corroborate the TOC |

[gethe]: https://github.com/Gethe/wow-ui-source/tree/d9c22e32cb240afb82bb2ecefbb78ef935333f59
[guildtool]: https://www.curseforge.com/wow/addons/guildtool/files/9806650
[ketho]: https://github.com/Ketho/BlizzardInterfaceResources/tree/e230342a476eb4ef484ba7b34adc0da6ecc6acc1
[muster]: https://www.curseforge.com/wow/addons/guild-muster/files/9822875
[reckhou]: https://github.com/reckhou/WoWBlzCode/tree/1b05ef13b99e97474cab1954e97a94ea20376d6d
