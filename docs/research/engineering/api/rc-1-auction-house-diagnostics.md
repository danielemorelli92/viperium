# RC.1 auction-house diagnostics

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-API.md](../../../FOREVER-API.md) at public base `00bf1c8`.
- **Search keys:** RC.1 auction-house diagnostics

The pinned generated definitions list `AUCTION_HOUSE_SHOW`, `AUCTION_HOUSE_CLOSED`, `AUCTION_HOUSE_BROWSE_RESULTS_UPDATED`, `ITEM_SEARCH_RESULTS_UPDATED`, `COMMODITY_SEARCH_RESULTS_UPDATED`, `OWNED_AUCTIONS_UPDATED`, and `BIDS_UPDATED`. The no-argument reads `C_AuctionHouse.GetBrowseResults()`, `HasFullBrowseResults()`, `GetNumOwnedAuctions()`, `GetNumBids()` and `IsThrottledMessageSystemReady()` are checked only from an active debug capture. The report distinguishes empty event-backed results from an unpopulated panel. RC.13 verified channel readiness, browse results, search updates, owned listings and an empty bids panel on build 71139. RC.14 also observed the complete browse results flag for an empty list. [Pinned generated auction API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/AuctionHouseDocumentation.lua) · [Surface evidence](../../../../TESTING.md#rc13-bank-auction-and-mailbox).
