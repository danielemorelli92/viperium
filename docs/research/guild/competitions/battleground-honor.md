# Battleground Honor attribution: negative native findings

- **Scope/build:** WoW Forever 1.60.1.71427 or earlier; follow individual source revisions.
- **Evidence:** 71427 native source and offline passive counters; automatic scoring unverified
- **Provenance:** December 2026 Viperium research synthesis. [TOC](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_PVPMatch/Blizzard_PVPMatch.toc#L10-L13) · [Camelot consumer](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_PVPMatch/Camelot/PVPMatchResults.lua#L48-L157)
- **Search keys:** BG-AUTO-01 PVP_MATCH_COMPLETE POST_MATCH_CURRENCY_REWARD_UPDATE Camelot Honor 1:1 replay idempotency

One actual Honor from an authorized event match → one guild point, once, with evidence. Wallet delta, scoreboard, duplicate callback or another player's claim is not attribution. The generated PvpInfo documentation exposed currency type/quantity changes but no proven stable reward token. The TOC selects Camelot: its consumer guards UI initialization, resets when leaving world, and DisplayRewards/InitHonorFrame are empty in the examined revision. Not proof that no internal server key exists. Debug-only counters passed offline; they show callback receipt, not amount, attribution or persistence. One passive report per already scheduled checkpoint, no synthetic credit and no repeat of the same source audit.
