# API sources

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [REFERENCES.md](../../../REFERENCES.md) at public base `00bf1c8`.
- **Search keys:** API sources

- https://github.com/reckhou/WoWBlzCode
- https://github.com/Ketho/BlizzardInterfaceResources
- https://github.com/Gethe/wow-ui-source
- https://warcraft.wiki.gg/wiki/World_of_Warcraft_API (generic reference, verify Forever)
- Blizzard addon policy: https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534 (verify applicable latest terms)
- Client probe: `/run print(GetBuildInfo())`; verify actual TOC Interface field and client branch. If supported, export interface code with native client tooling; do not assume a specific command exists.
