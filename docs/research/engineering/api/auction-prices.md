# Auction and merchant prices

- **Scope/build:** WoW Forever 1.60.1 and later; Viperium after 3.2.0, reviewed 2026-12-23.
- **Evidence:** Published API pages and simulated tests. Browse results and events were observed in game on build 71139 (RC.13); the price search was not run in game.
- **Provenance:** warcraft.wiki.gg API pages; World of Tools 1.3.6 (with its author's permission, as stated by the owner); Auctionator 341 public API.
- **Search keys:** auction prices, asta, prezzi, SearchForItemKeys, Auctionator, World of Tools

| Capability | Source | Verification and fallback |
|---|---|---|
| `C_AuctionHouse.SearchForItemKeys(itemKeys, sorts)` | Listed for Forever since 1.60.1. At most 100 keys: more can disconnect. [Page](https://warcraft.wiki.gg/wiki/API_C_AuctionHouse.SearchForItemKeys) | Mock. Missing function: no own search, browse results of other searches are still read. |
| `C_AuctionHouse.GetBrowseResults()` | `itemKey`, `minPrice`, `totalQuantity`, listed for Forever since 1.60.1. [Page](https://warcraft.wiki.gg/wiki/API_C_AuctionHouse.GetBrowseResults) | Readiness observed in game (RC.13); field values mock only. |
| `AUCTION_HOUSE_BROWSE_RESULTS_ADDED`, `AUCTION_HOUSE_THROTTLED_SYSTEM_READY` | Listed on the same pages | Mock. Registration failure is tolerated; a search without an answer ends after 12 s. |
| `C_MerchantFrame.GetItemInfo(index)` | Listed for Forever. [Page](https://warcraft.wiki.gg/wiki/API_C_MerchantFrame.GetItemInfo) | Mock. Falls back to `GetMerchantItemInfo`. |
| `Auctionator.API.v1` | `GetAuctionPriceByItemID`, `GetAuctionAgeByItemID`, `GetVendorPriceByItemID`, `RegisterForDBUpdate`, each with the caller's name first. Interface list includes 16001. | Mock. Errors are caught and give no price. |
| `WorldOfToolsDB.auctionData` | Internal layout of 1.3.6, no public function | Mock. Every value is checked; an unknown layout gives no price. |
