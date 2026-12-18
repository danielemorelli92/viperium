# Reference addon findings

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-API.md](../../../FOREVER-API.md) at public base `00bf1c8`.
- **Search keys:** Reference addon findings

The archives stayed outside the checkout. Viperium includes original runtime code.

| Reference and license | Observations for 0.1 |
|---|---|
| [GuildTool 1.14.5][guildtool], GPLv3 | Uses separate discovery and sync paths, guild and whisper channels, compressed batches, chunking and acknowledgements. Viperium adopts the request/response pattern with small fixed packets. |
| [Guild Muster 0.31.69][muster], all rights reserved | Separates communication from roster/rank handling and uses addon prefix, guild/whisper messages and acknowledgements. The distinction between transport and receiver-side authority is relevant. |
| [World of Tools 1.2.5][wot], all rights reserved | Ships a Forever-compatible manifest and a dedicated minimap module. Viperium adds a window shortcut, with no map, POI or tracking integration. Test placement with both enabled during the client phase. |
| [TOGTools v0.19.1][tog], MIT | Ships a Camelot-specific manifest and a minimap button implementation. Useful for product identification and coexistence. |

Pawn 2.14.8 (custom license) and Altoholic 12.1.007 (all rights reserved) were inventoried for later milestones. The candidate GuildOS slug did not resolve. The [follow-up research](../../../FOREVER-RESEARCH.md) covers GuildTool's recipe adapter, TradeSkillMaster 4.15.9, and Postal 4.3.5. References to review with subsequent milestones remain in [REFERENCES.md](../../../../REFERENCES.md).

Ace3 (`AceComm`, `AceDB`), ChatThrottleLib, LibSerialize, LibDeflate, LibDataBroker and LibDBIcon remain candidates when larger datasets or broker integration are needed. Review a specific revision and its license before adoption. This alpha uses native frames and APIs, a small fixed codec, and a SHA-256 implementation based on [FIPS 180-4][sha]. Test-only Lua BitOp is MIT and stays outside the archive.

[guildtool]: https://www.curseforge.com/wow/addons/guildtool/files/9806650
[muster]: https://www.curseforge.com/wow/addons/guild-muster/files/9822875
[sha]: https://csrc.nist.gov/pubs/fips/180-4/upd1/final
[tog]: https://www.curseforge.com/wow/addons/togtools/files/9799022
[wot]: https://www.curseforge.com/wow/addons/world-of-tools/files/9835048
