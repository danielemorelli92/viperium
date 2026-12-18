# RC.15 manual scope source review

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-RESEARCH.md](../../../FOREVER-RESEARCH.md) at public base `00bf1c8`.
- **Search keys:** RC.15 manual scope source review

Reviewed on 2026-12-03. The build 71139 generated documentation and Blizzard UI come from the client export, with a second repository used to cross-check the chat and container definitions, trade skill structures and mail frame. The runtime symbol list is the earlier 70938 export. Addon comparison uses the versioned distribution packages listed below. The decisions about manual coverage are in [TESTING.md](../../../../TESTING.md#remaining-10-client-checks). [Build export][automation-build] · [Independent export][reckhou] · [Runtime symbols][runtime].

| Area | Comparable implementation and coverage consequence |
|---|---|
| Learned recipes and bank | GuildTool 1.14.5 `Modules/Profile.lua` and OneForAll 6.7.1 `UI/ProfessionRecipes.lua` both enumerate `C_TradeSkillUI.GetAllRecipeIDs`, read learned entries and exclude linked or guild profession views. Blizzard's native recipe browser uses `GetFilteredRecipeIDs` with `GetRecipeInfo`. GuildTool's `Modules/Trade.lua` schedules a personal-bank refresh on opening and slot changes and stops on close. RC.13 confirms the bank lifecycle and request guards in Viperium. Keep a representative received catalogue and a specialization-dependent case. [Blizzard recipe browser][audit-recipes] · [GuildTool][guildTool] · [OneForAll][audit-oneforall]. |
| Upgrade inputs | Pawn 2.14.8 and OneForAll 6.7.1 read item data and use tooltip observations with their own scoring. OneForAll uses tooltip speed and separate scales by specialization and level. The screenshots verify the Viperium example's slot, replacement and observable values. The exported APIs and other addons corroborate the inputs. Viperium's weights need their own gameplay evidence. [Item API][audit-item] · [Pawn][audit-pawn] · [OneForAll][audit-oneforall]. |
| Receiver and invitation | GuildTool and OneForAll use the standard add-on message transport. `SendAddonMessage` returns the local send result. The receiver has a separate event, and Viperium implements its own routing, queue, retries and author checks. GuildTool's invite button checks native group authority and uses `C_PartyInfo.InviteUnit`. The client documents valid-target and confirmation restrictions. Keep one received bundle and one actual accepted invite. [Chat API][order-send] · [Party API][audit-party] · [GuildTool][guildTool] · [OneForAll][audit-oneforall]. |
| Calendar and minimap | Guild Muster 0.31.69 uses native calendar reads and its own signup reminders. Viperium uses its own occurrence and notice state. TOGTools v0.19.1 includes a Forever-compatible LibDBIcon launcher, corroborating the circular minimap pattern. Viperium uses the same standard Blizzard textures and its own click and drag handlers. Retain one short series and one drag/reload check in the same session. [Guild Muster][audit-muster] · [TOGTools][audit-tog] · [Minimap adapter notes](../../../FOREVER-API.md#subsequent-capability-candidates). |
| Mail and trade | Postal 4.3.5 reads attachment slot, link and quantity before an explicit pickup. It is secondary evidence for Forever. The Forever build of TradeSkillMaster 4.15.9 stages inbox work around pending operations and uses mail success/fail events. The native send event has no payload, and the trade-close event conveys no success. Keep real staged order reconciliation even though ordinary RC.13 sending is verified. [Native mail events][automation-mail-events] · [Native trade events][tradeApi] · [TradeSkillMaster][tsm] · [Postal][postal]. |
| Fish, gathering and hunting | Blizzard and GuildTool use the fishing context and loot slots. The GuildTool kill module also uses creature loot as an observation. Viperium's hunting award instead needs a readable own kill credit. The generated combat-log callback declares restrictions, and the earlier runtime export omits the legacy reader that Viperium checks. The duel event lacks a winner payload. Keep one hunting or assisted case and a duel scored through the organizer. World of Tools comparison uses its public Fishing+ and fast-loot descriptions and the existing Viperium captures. [Native loot][loot-events] · [Combat log][audit-combat] · [Duel events][audit-duel] · [GuildTool][guildTool] · [World of Tools][wot-forever]. |
| Auction diagnostics | Blizzard's browse frame uses `GetBrowseResults` and `HasFullBrowseResults` as separate observations. Viperium recorded readable results and account panels on RC.13 and the complete flag on RC.14. This path is read-only diagnostic coverage. [Native browse frame][audit-auction] · [API matrix](../../../FOREVER-API.md#rc1-auction-house-diagnostics). |

[audit-auction]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseBrowseResultsFrame.lua#L108-L125
[audit-combat]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/CombatLogDocumentation.lua#L130-L137
[audit-duel]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/DuelInfoDocumentation.lua#L14-L22
[audit-item]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua
[audit-muster]: https://www.curseforge.com/wow/addons/guild-muster/files/9822875
[audit-oneforall]: https://www.curseforge.com/wow/addons/oneforall-forever/files/9955533
[audit-party]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua#L355-L368
[audit-pawn]: https://www.curseforge.com/wow/addons/pawn
[audit-recipes]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ProfessionsTemplates/Blizzard_Professions.lua#L839-L856
[audit-tog]: https://www.curseforge.com/wow/addons/togtools/files/9799022
[automation-build]: https://github.com/Gethe/wow-ui-source/commit/d9c22e32cb240afb82bb2ecefbb78ef935333f59
[automation-mail-events]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/MailInfoDocumentation.lua#L133-L159
[guildTool]: https://www.curseforge.com/wow/addons/guildtool/files/9806650
[loot-events]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/LootDocumentation.lua#L218-L266
[order-send]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L515-L532
[postal]: https://www.curseforge.com/wow/addons/postal/files/9040411
[reckhou]: https://github.com/reckhou/WoWBlzCode/tree/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns
[runtime]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/GlobalAPI.lua
[tradeApi]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeInfoDocumentation.lua
[tsm]: https://www.curseforge.com/wow/addons/tradeskill-master/files/9718554
[wot-forever]: https://www.curseforge.com/wow/addons/world-of-tools/files/9940116
