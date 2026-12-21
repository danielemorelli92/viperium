# Battleground Honor attribution: negative native findings

**Status (2026-12-21):** out of scope by owner decision. Battleground Honor competitions will not be developed because attribution is not reliable; this audit is kept for reference only and is not a release gate.

- **Scope/build:** WoW Forever 1.60.1.71427 and 1.60.1.71542 source comparison; behavior still not verified live.
- **Evidence:** 71427 native source and offline passive counters; automatic scoring unverified
- **Provenance:** December 2026 Viperium research synthesis. [TOC](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_PVPMatch/Blizzard_PVPMatch.toc#L10-L13) · [Camelot consumer](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_PVPMatch/Camelot/PVPMatchResults.lua#L48-L157)
- **Search keys:** BG-AUTO-01 PVP_MATCH_COMPLETE POST_MATCH_CURRENCY_REWARD_UPDATE Camelot Honor 1:1 replay idempotency

One actual Honor from an authorized event match → one guild point, once, with evidence. Wallet delta, scoreboard, duplicate callback or another player's claim is not attribution. The generated PvpInfo documentation exposed currency type/quantity changes but no proven stable reward token. The TOC selects Camelot: its consumer guards UI initialization, resets when leaving world, and DisplayRewards/InitHonorFrame are empty in the examined revision. Not proof that no internal server key exists. Debug-only counters passed offline; they show callback receipt, not amount, attribution or persistence. One passive report per already scheduled checkpoint, no synthetic credit and no repeat of the same source audit.

## Update: 71542 source delta

Compared [71427 → 71542](https://github.com/Gethe/wow-ui-source/compare/28a0b3411eda620d36866662e04400b8d27cdd2f...d3c9f5a2632e742b0314bd01ac547abf30d4b8f5). The TOC, Camelot results consumer and generated PvP documentation are byte-identical across the two client builds; no changed PvP/currency/reward consumer was found in the add-on source delta. This does not exclude unpublished server changes or prove a native stable attribution path. Keep the existing passive diagnostic; do not score or release on this evidence alone.
