# Physical recipe and character-bank observations

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-RESEARCH.md](../../../FOREVER-RESEARCH.md) at public base `00bf1c8`.
- **Search keys:** Physical recipe and character-bank observations

The 71139 item API separates item class, subclass and associated spell. Its tooltip schema defines a learning trigger and usage requirement kinds for skill and specialization. The native Perks UI consumes the requirement kind, while the typed learning line's actual spell fields for Forever recipe objects remain unverified. This is why the exchange cross-checks candidate spells using the profession API. The earlier 70938 global strings give the localized skill and level templates. The [API matrix](../../../FOREVER-API.md#recipe-exchange) carries source links and the live check targets.

GuildTool 1.14.5's Trade module observes the personal bank while open and ceases scanning on close. It schedules separate inventory and published-record updates. Viperium retains the existing character-scoped container reader and implements request reconciliation independently. No reference implementation or dependency is bundled. [GuildTool][guildTool].

[guildTool]: https://www.curseforge.com/wow/addons/guildtool/files/9806650
