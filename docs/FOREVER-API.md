# WoW Forever API evidence

Current live build: 1.60.1.71542 (observed 2026-12-18, [build log](research/engineering/builds/forever-build-log.md)). The evidence below was gathered on 71139 and stays as recorded; nothing in this matrix has been re-verified on 71542 yet, and the Interface number on 71542 is unconfirmed.

Reviewed 2026-11-27 for milestone 0.1. The owner reported `1.60.1 71139 16001 18` from `GetBuildInfo()` and `WOW_PROJECT_ID`. This confirms the target client identity and TOC number. Addon execution, return values under load, and traffic delivery still need in-game verification.

| Source | Identified client | Scope |
|---|---|---|
| [Gethe client export][gethe] | 1.60.1 / 71139 | Generated API documentation, Blizzard call sites and Camelot project constants |
| [WoWBlzCode client export][reckhou] | 1.60.1 / 71139 (`wowf`) | Independent export and search index |
| [Ketho runtime resource dump][ketho] | 1.60.1 / 70938 | `GetBuildInfo()` output, Interface 16001, project 18, legacy globals and registered events. Earlier build used as supporting evidence |
| [GuildTool][guildtool] and [Guild Muster][muster] manifests | 1.60.1, Interface 16001 | Current targeted addon packages corroborate the TOC |

## Runtime capability matrix

“Source” means the signature or call is present in an identified Forever export. “Mock” means the exercised Viperium code path ran against fixtures. All rows except build identity are pending hands-on verification.

| Capability | Forever evidence | Status and fallback in 0.1 |
|---|---|---|
| Client and build | `GetBuildInfo() → version, build, date, interface, …`. `WOW_PROJECT_ID == WOW_PROJECT_CAMELOT` (18). [Build docs][build] · [Camelot constants][camelot] | Build reported by owner. Runtime guards project ID and prints the reported build locally. |
| Self identity and region | `UnitGUID("player") → GUID?`, `GetNormalizedRealmName() → string`, `GetCurrentRegion() → number`. Identity can be unavailable or restricted. [Unit docs][unit] · [Player docs][player] · [Locale docs][locale] | Source + mock. An empty normalized realm name was observed live on build 71139. It no longer blocks roster verification. Routes use the full regional name. Camelot names consist of a first name and surname, with no realm suffix. Partition key is project, region and native club ID. |
| Guild membership | `IsInGuild() → bool`, `GetGuildInfo("player") → guildName, …` as used by Blizzard UI. `C_Club.GetGuildClubId() → ClubId?`, `C_Club.GetClubInfo(id) → ClubInfo?`, `C_Club.IsEnabled() → bool`. Club calls can return no values before initialization. [Player docs][player] · [Club docs][club] | Source + mock. Authorization requires a matching digest of the confirmed guild name. Loss requires a different confirmed native guild or repeated absence after club initialization. Ambiguity leaves shared storage locked and intact. |
| Roster, rank and authority | `C_GuildInfo.GuildRoster()`, `C_Club.GetClubMembers(id)`, `C_Club.GetMemberInfo(id, memberId) → ClubMemberInfo?`, `C_Club.GetMemberInfoForSelf(id)`. Fields include GUID, name, guild rank/order, last-online components and, for who is online, `zone`. `GetGuildRosterInfo(index)` has the zone as its sixth value and the GUID as the seventeenth, for a client whose `ClubMemberInfo` leaves it out. `GuildControlGetNumRanks()`, `GuildControlGetRankName(order)`, and `IsGuildLeader()`. [Club docs][club] · [Guild events][guild] · [Blizzard roster UI][roster] | Source + mock. Require a matching self row. Only a unique rank-order-1 entry with a consistent native self-leader flag can authorize policy. No privilege from missing rank data or a name collision. See the last-online row for offline age semantics. |
| Current member presence | `ClubMemberInfo.presence → ClubMemberPresence`. Online, Away and Busy indicate online status. OnlineMobile is shown separately. Offline is explicit, and unknown or unavailable values stay unknown. [Club docs][club] · [Blizzard member list][members] | Source + mock. The owner confirmed the online/offline comparison on build 71139 with 0.2.0-alpha.1. The addon keeps this data in the runtime roster, with no changes to the wire format. |
| Relative last online | For offline rows the native member list passes `lastOnlineYear`, `lastOnlineMonth`, `lastOnlineDay`, and `lastOnlineHour` into `TimeUtil.GetRecentTimeDate`. The formatter displays a relative age using the largest nonzero unit. Without a last-online value the native list shows Offline. [Blizzard member list][members] · [Time formatter][recentTime] | Native display observed live. Viperium alpha.2 uses the relative units for offline rows. Missing, malformed and restricted data keep the plain offline label. Live comparison of the new label is pending. |
| Roster timing | `INITIAL_CLUBS_LOADED`, `PLAYER_GUILD_UPDATE(unitTarget)`, `GUILD_ROSTER_UPDATE(canRequestRosterUpdate)`, `CLUB_MEMBER_* / CLUB_MEMBERS_UPDATED / CLUB_*`. [Club docs][club] · [Guild events][guild] | Source + mock. Clear the active roster on changes and coalesce refreshes. Confirm startup timing, rank updates and offline member rows on the client. |
| Register and send | `C_ChatInfo.RegisterAddonMessagePrefix(prefix)`, `C_ChatInfo.IsAddonMessagePrefixRegistered(prefix)`, `C_ChatInfo.SendAddonMessage(prefix, message, chatType, target?)`. Registration and send use enum results. Success is 0, with separate throttle, lockdown and offline codes. [Chat docs][chat] · [Result enums][chatEnums] | Source + mock. Interpret enum values explicitly and back off on throttling. There is no visible chat fallback. Internal payloads are capped at 224 bytes and the 2.0 release envelope adds at most 17 bytes. The actual Forever channel limits and throttle behavior remain to be measured. |

The release suspension clears Viperium's own aliases from `SlashCmdList` and the general `hash_SlashCmdList` used by the build 71139 chat parser. The command callback also checks suspension in case it was cached. The main event and timer handlers stop and the current frame and launcher hide. Native command removal is pending in Forever. [Chat parser](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua#L265-L273).
| Receive and sender | `CHAT_MSG_ADDON(prefix, text, channel, sender, target, …)`. [Chat docs][chat] | Source + mock. Accept only the expected channel for a packet, resolve the sender against the current roster and reject ambiguous names. Camelot source recognizes a space or hyphen between first name and surname. Addon whisper delivery and the observed sender format still require two clients. [Camelot name utilities][camelotNames] |
| Server clock and scheduler | `GetServerTime() → number`, `GetTime()`, `C_Timer.NewTicker`, `C_Timer.After`. [Time docs][time] · [Runtime globals][globals] | Source + mock. Server time dates policy operations. Local elapsed time limits protocol retries and expiry. Without a server clock, policy writes are suspended. |
| SavedVariables and user interface | TOC `SavedVariables`, `CreateFrame`, `UIParent`, `Minimap`, `BackdropTemplate`, `SlashCmdList`, `InCombatLockdown() → bool`, `PLAYER_REGEN_ENABLED`. [GuildTool manifest][guildtool] · [Blizzard UI source][gethe] · [Restriction docs][restrictions] | Source + mock. Native shell, deferred technical popup and account-wide DB. Frame interactions, minimap coexistence and persistence on actual logout/reload remain pending. |
| Digest primitives | `bit.band/bxor/bnot/bor/lshift/rshift`. [Runtime globals][globals] | Source + independently exercised SHA-256 vectors with Lua BitOp. Missing primitives keep authorization closed. |

## Subsequent capability candidates

These entry points were inventoried against the same exports. The presence of an API or event does not establish usable Forever data or transaction semantics.

The [follow-up research](FOREVER-RESEARCH.md) records the pinned source comparison, armor and recipe candidates, and trade and mail evidence with pending client checks.

The RC.15 minimap launcher uses standard Blizzard button textures and native cursor and frame coordinates. The circular button convention and the three Blizzard file IDs were cross-checked against the [LibDBIcon reference](https://github.com/wowace-clone/LibDBIcon-1.0/blob/cf61a961979ad54910a402aedf0b9bb45200959f/LibDBIcon-1.0/LibDBIcon-1.0.lua#L217-L237). Viperium bundles its own button and interactions. Its exact position and appearance remain pending in Forever.

RC.19 centers its original 64 × 64 RGBA minimap texture on the background inside that native bezel. Build 71139 documents the Boolean success result of `Texture:SetTexture(path)`. A failed texture load falls back to the existing emblem. The manifest declares the additional TGA in `X-Viperium-Texture` for packaging and installation. [Texture API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleTextureBaseAPIDocumentation.lua#L604-L622).

The RC.16 theme uses `Button:SetFontString(fontString)`, `Button:SetDisabledFontObject(font)`, `Button:SetHighlightTexture(asset, blendMode)` and `Texture:SetColorTexture(r, g, b, a)`. Build 71139 documents these methods. The smoke fixture covers control behavior and the package checks the local emblem. Native rendering at different interface scales remains pending. [Button API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleButtonAPIDocumentation.lua) · [Texture API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleTextureBaseAPIDocumentation.lua).

RC.20 uses the native dropdown's `SetSelectionText(function)` to retain a stable settings label while nested radio selections reflect the dashboard profile. Its simulated UI checks configuration and visibility. [Dropdown mixin](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Menu/MenuTemplates.lua#L791-L824).

| Area | Forever source candidates | Verification and fallback |
|---|---|---|
| Talents | Camelot's talent frame selects a group via `C_SpecializationInfo.GetActiveSpecGroup()` and resolves it through `GetCombatConfigIDForSpecGroup(group)`. `C_Traits.GetConfigInfo(configID).treeIDs` and `GetTreeNodes(treeID)` identify the nodes. Use `GetNodeInfo(configID, nodeID).activeRank` and `.activeEntry` only when `ConfigHasStagedChanges(configID)` is false. Get names through `GetEntryInfo`, `GetDefinitionInfo` and `C_Spell.GetSpellName` or subtree metadata. [Camelot talents pane][camelotTalents] · [Trait docs][traits] · [Specialization docs][specialization] | Source + mock. Capture one snapshot of the active committed configuration. An incomplete read or a node with multiple committed choices retains the prior observation. Verify live tree access, rank and group updates in Forever. |
| Wait of a recipe | `C_TradeSkillUI.GetRecipeCooldown(recipeSpellID)` returns cooldown, isDayCooldown, charges, maxCharges; no cooldown is nil. Missing from the generated documentation, used by the native window (`Professions.IsRecipeOnCooldown` in Blizzard_ProfessionsTemplates, wow-ui-source d9c22e32). | Source + mock. NOT verified in Forever: a missing function, an error or a secret value reads as unknown and nothing is shown. |
| Raids already begun | `RequestRaidInfo()`, then `UPDATE_INSTANCE_INFO`; `GetNumSavedInstances()` and `GetSavedInstanceInfo(index)`: name, lockoutId, reset, difficultyId, locked, extended, instanceIDMostSig, isRaid, maxPlayers, difficultyName, numEncounters, encounterProgress. `C_DateAndTime.GetSecondsUntilWeeklyReset()` for the week. | Source + mock. NOT verified in Forever. Before the first answer, with an error or a secret value nothing is known and nothing is said; a line not locked, without time left or with an unknown name is left out. |
| Fights of a raid | `ENCOUNTER_START(encounterID, name, …)`, `ENCOUNTER_END(…, success)`, `BOSS_KILL`; the body in `LOOT_OPENED` as a reserve. | Source + mock. NOT verified in Forever: a hidden number is found by the name, and without both the try is not written. |
| Gear to repair and supplies | `GetInventoryItemDurability(slot)` returns current, maximum, nil for what cannot break. `C_Item.GetItemCount(item, includeBank, …)` for the bags. Read only for the own character and outside instances. | Source + mock. NOT verified in Forever: a missing function, an error or a secret value reads as unknown, and the row is not shown nor sent. |
| Learned recipes | On an owned ready profession pane, `C_TradeSkillUI.GetAllRecipeIDs()` provides candidates. `GetRecipeInfo(recipeSpellID).learned` and `GetProfessionInfoByRecipeID(recipeSpellID)` confirm a positive observation in the pane's base profession. Read `GetChildProfessionInfo` or `GetBaseProfessionInfo` for the pane's profession. Track `TRADE_SKILL_SHOW`, `TRADE_SKILL_CLOSE`, `TRADE_SKILL_LIST_UPDATE`, `TRADE_SKILL_DATA_SOURCE_CHANGED` and `NEW_RECIPE_LEARNED`. [Native professions utilities][professionUtilities] · [Generated docs][generated] · [Runtime globals][globals] · [Runtime events][events] | Source + mock. Scan only when the own profession data is ready. Retain omitted recipes with earlier observation dates. Validate the live pane transitions and enumeration in Forever. Recipe items, outputs, requirements and completeness remain open. |
| Equipment, bags, bank and stats | `GetInventoryItemLink(unit, slot)`, `C_Container.GetContainerItemInfo(bag, slot)`, `GetContainerNumSlots(bag)`, `C_Item.GetItemInfo(item)`, `C_Item.GetItemStats(link)`, bank open/close events. `C_Item.EquipItemByName(itemInfo [, slot])`, once a global, puts on a piece of the bags: only out of combat, from a click. [Generated docs][generated] · [Runtime globals][globals] | Verify legal slots, bank tab access and async item loads. Keep bank/inventory local and mark incomplete cache. Inspect structured stats and effects before scoring. |
| Quest and location | `C_QuestLog.GetNumQuestLogEntries()`, `GetInfo(index) → QuestInfo?`, `IsQuestFlaggedCompleted(questID)`, `C_Map.GetBestMapForUnit(unit)`. [Generated docs][generated] | Check partial or restricted readings. Use manual zone or completion confirmation where required. |
| Trade | `TRADE_ACCEPT_UPDATE(playerAccepted, targetAccepted)`, `TRADE_CLOSED`, `GetTradePlayerItemInfo(slot)`, `GetTradeTargetItemInfo(slot)`. [Generated docs][generated] · [Runtime globals][globals] | Verify partner identity, slot changes and successful vs cancelled transfer. A close or inventory delta alone is insufficient. |
| Mail | `MAIL_SEND_SUCCESS`, `GetInboxItem(message, attachment)`, `C_TooltipInfo.GetInboxItem(message, attachment)`. [Generated docs][generated] · [Runtime globals][globals] | The RC.13 live capture observed readable outgoing attachment identities and quantities, send staging and native confirmation. Incoming attachments, order reconciliation, pickup and return still need paired evidence. [Surface evidence](../TESTING.md#rc13-bank-auction-and-mailbox) |
| Loot and competitions | `LOOT_READY(autoloot)`, `LOOT_OPENED(autoLoot, isFromItem)`, `ENCOUNTER_LOOT_RECEIVED`, `COMBAT_LOG_EVENT_UNFILTERED`, `DUEL_FINISHED`. [Generated docs][generated] · [Runtime events][events] | Verify which sources Forever distinguishes for crafting results, fishing, gathering, kill credit and duel outcome. Keep assisted scoring when attribution is ambiguous. |
| Groups | `C_PartyInfo.InviteUnit(targetName)`. [Generated docs][generated] | Check restrictions and show only player-initiated invite actions. Group-state reading is pending. |
| Private session statistics | `GetTime()`, `PLAYER_LOGOUT`, `UnitLevel("player")`, `TIME_PLAYED_MSG(totalTimePlayed, timePlayedThisLevel)` from the native `/played` flow. [Generated docs][generated] · [Runtime globals][globals] | Source + mock. Accumulate observed session duration and store the latest native totals by character and level when received. Live checks pending. |
| Private personal containers | `C_Container.GetContainerNumSlots`, `GetContainerItemInfo`, `GetContainerItemID`; `C_Bank.CanViewBank(Enum.BankType.Character)` and `FetchPurchasedBankTabIDs(Enum.BankType.Character)`. [Camelot bank frame][bankFrame] · [Generated docs][generated] | RC.13 live diagnostics verified bank tab access, a complete snapshot available to recipe exchange, refresh after a change, and scan stop on close. Preserve earlier complete data if an observation remains partial. The character cache covers own bags and purchased personal bank tabs. [Surface evidence](../TESTING.md#rc13-bank-auction-and-mailbox) |
| Combat profile | `C_SpecializationInfo.GetSpecialization()` and `GetSpecializationInfo(index)` report a role and name if available. `C_SkillInfo.GetSkillLineInfoByID(id)` returns known weapon skill rows. [Camelot skills pane][skillsFrame] · [Specialization docs][specialization] | Source + mock. Use known weapon skill IDs from the Camelot skills pane. Armor capability remains unknown without separate client evidence. |

## Member profiles in 0.2.0-alpha.3

| Area | Forever 1.60.1.71139 source | Verification and fallback |
|---|---|---|
| Roster details | `ClubMemberInfo.level`, `.classID` and `.race`. `C_CreatureInfo.GetClassInfo(classID).className`, `GetRaceInfo(raceID).raceName`. [Club docs][club] · [Blizzard member list][members] · [Creature docs][creature] | Source + mock. Only display fields from visible roster rows. Missing fields stay unknown. Compare fields on the client. |
| Current character's equipment | `C_PaperDollInfo.GetInventorySlotInfo(slotName)`, `GetInventoryItemID("player", slot)`, `GetInventoryItemLink("player", slot)`. `PLAYER_EQUIPMENT_CHANGED` and `GET_ITEM_INFO_RECEIVED`. [Camelot paper doll][paperDoll] · [Slot XML][paperDollSlots] · [Item docs][item] | Source + mock. Read the named equipment slots from the character pane, with ammo outside this scan. Keep the prior observation for an unreadable slot. Show the ID while a link is unavailable. Verify actual slot and event behavior on the client. |
| Current character's professions | `GetProfessions()` returns up to seven skill indices. `GetProfessionInfo(index)` provides localized name, skill rank, maximum and skill line ID. `SKILL_LINES_CHANGED` and `TRADE_SKILL_LIST_UPDATE`. [Camelot professions pane][professions] · [Runtime events][events] | Source + mock. Retain earlier dated entries when the latest successful scan omits them. An empty read may be a loading state. Confirm the live timing and how profession removal is signaled before clearing omitted entries. |

## Reference addon findings

The archives stayed outside the checkout. Viperium includes original runtime code.

| Reference and license | Observations for 0.1 |
|---|---|
| [GuildTool 1.14.5][guildtool], GPLv3 | Uses separate discovery and sync paths, guild and whisper channels, compressed batches, chunking and acknowledgements. Viperium adopts the request/response pattern with small fixed packets. |
| [Guild Muster 0.31.69][muster], all rights reserved | Separates communication from roster/rank handling and uses addon prefix, guild/whisper messages and acknowledgements. The distinction between transport and receiver-side authority is relevant. |
| [World of Tools 1.2.5][wot], all rights reserved | Ships a Forever-compatible manifest and a dedicated minimap module. Viperium adds a window shortcut, with no map, POI or tracking integration. Test placement with both enabled during the client phase. |
| [TOGTools v0.19.1][tog], MIT | Ships a Camelot-specific manifest and a minimap button implementation. Useful for product identification and coexistence. |

Pawn 2.14.8 (custom license) and Altoholic 12.1.007 (all rights reserved) were inventoried for later milestones. The candidate GuildOS slug did not resolve. The [follow-up research](FOREVER-RESEARCH.md) covers GuildTool's recipe adapter, TradeSkillMaster 4.15.9, and Postal 4.3.5. References to review with subsequent milestones remain in [REFERENCES.md](../REFERENCES.md).

Ace3 (`AceComm`, `AceDB`), ChatThrottleLib, LibSerialize, LibDeflate, LibDataBroker and LibDBIcon remain candidates when larger datasets or broker integration are needed. Review a specific revision and its license before adoption. This alpha uses native frames and APIs, a small fixed codec, and a SHA-256 implementation based on [FIPS 180-4][sha]. Test-only Lua BitOp is MIT and stays outside the archive.

[gethe]: https://github.com/Gethe/wow-ui-source/tree/d9c22e32cb240afb82bb2ecefbb78ef935333f59
[reckhou]: https://github.com/reckhou/WoWBlzCode/tree/1b05ef13b99e97474cab1954e97a94ea20376d6d
[ketho]: https://github.com/Ketho/BlizzardInterfaceResources/tree/e230342a476eb4ef484ba7b34adc0da6ecc6acc1
[build]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/BuildDocumentation.lua
[camelot]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ProjectConstants/Camelot/ProjectConstants.lua
[unit]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua
[player]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua
[locale]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/LocaleDocumentation.lua
[club]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ClubDocumentation.lua
[guild]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/GuildInfoDocumentation.lua
[roster]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Communities/GuildRoster.lua
[chat]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua
[chatEnums]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatConstantsDocumentation.lua
[time]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua
[restrictions]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua
[generated]: https://github.com/Gethe/wow-ui-source/tree/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated
[globals]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/GlobalAPI.lua
[events]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/Events.lua
[guildtool]: https://www.curseforge.com/wow/addons/guildtool/files/9806650
[muster]: https://www.curseforge.com/wow/addons/guild-muster/files/9822875
[wot]: https://www.curseforge.com/wow/addons/world-of-tools/files/9835048
[tog]: https://www.curseforge.com/wow/addons/togtools/files/9799022
[sha]: https://csrc.nist.gov/pubs/fips/180-4/upd1/final

[camelotNames]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_FrameXMLUtil/Camelot/NameUtil.lua
[members]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Communities/CommunitiesMemberList.lua

[recentTime]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_SharedXML/TimeUtil.lua
[creature]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/CreatureInfoDocumentation.lua
[paperDoll]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua
[paperDollSlots]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrame.xml
[item]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua
[professions]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Professions/Camelot/Blizzard_ProfessionsFrame.lua
[professionUtilities]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ProfessionsTemplates/Blizzard_Professions.lua
[camelotTalents]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_PlayerSpells/Camelot/ClassTalents/Blizzard_ClassTalentsFrame.lua
[traits]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SharedTraitsDocumentation.lua
[specialization]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpecializationInfoDocumentation.lua
[bankFrame]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/BankFrame.lua
[skillsFrame]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/SkillsFrame.lua


## Equipment comparison and crafting events

| Capability | Forever 1.60.1.71139 source | Verification and fallback |
|---|---|---|
| Item fields and eligibility | `C_Item.GetItemInfo` exposes minimum level, equipment slot, class, subclass, bind type and set ID. `C_PlayerInfo.CanUseItem(itemID)` provides a local Boolean. `C_Item.GetItemUniquenessByID` exposes unique status and limit category. [Item APIs][item] · [Player API][upgrade-player] | Source + mock. Use current eligibility plus typed tooltip restrictions and slot rules. For other characters, use observed skill or equipped subclass and readable restrictions. Return unknown where required data is missing. What the uniqueness call answers for an item without a category is not known: such an item counts as unique by itself only when its tooltip has the bare `ITEM_UNIQUE` or `ITEM_UNIQUE_EQUIPPABLE` line. To verify: `/dump C_Item.GetItemUniquenessByID(ID)`. |
| Stats, effects and talents | `C_Item.GetItemStats(link)` returns a stat table. `C_TooltipInfo.GetHyperlink(link)` supplies readable lines, including usage requirements and typed effects. The specialization API exposes primary stat and role. [Item APIs][item] · [Tooltip types][upgrade-tooltip] · [Specialization][specialization] | Source + mock. Whitelist supported stats and use localized native templates for weapon DPS and speed. Shield block value: the 1.60.1.71346 item export gives stat 48 (`BLOCK_VALUE`) to 245 of 361 shields only, so a shield without it falls back to the `SHIELD_BLOCK_TEMPLATE` tooltip line ("%d Block", global unverified on Forever) and is otherwise unknown, never zero. Effects, sets, enchants and unsupported stats lower confidence. Feral scores use committed talent definition IDs and distinct Bear and Cat priorities. Live calibration is pending. [Feral references](../REFERENCES.md#feral-equipment-scoring) |
| Combat rating conversion | `GetCombatRatingBonusForCombatRatingValue(ratingIndex, value)` returns a number or nil. Camelot defines `CR_DODGE`, `CR_HIT_MELEE`, `CR_CRIT_MELEE` and `CR_HASTE_MELEE`. [Generated player API][rating-api] · [Camelot rating constants][rating-constants] | Source + mock. Cache conversion factors for the current character's level. Use the raw rating and flag a partial comparison when a changed rating cannot be converted or belongs to a remote character. |
| Current hit and expertise | The Camelot character pane computes hit as `GetCombatRatingBonus(CR_HIT_MELEE)` + `GetHitModifier()` (ranged: `CR_HIT_RANGED` + `GetRangedHitModifier()`, spell: `CR_HIT_SPELL` + `GetSpellHitModifier()`) and expertise as the first return of `GetExpertise()`, all in percent. `CR_EXPERTISE` is 24. [Camelot stats pane](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrameStats.lua) · [Generated player API][rating-api] | Source + mock. Read for the current character only. Unreadable values leave hit and expertise uncapped and mark a comparison that changes them partial. Not verified in game. |
| Craft provenance | `TRADE_SKILL_ITEM_CRAFTED_RESULT(data)` publishes item ID, GUID, link and enchant status. `GetRecipeRequirements` provides a separate requirement read. [Tradeskill event][upgrade-trade] · [Crafted data][upgrade-types] | Source + mock. Attribute only within the owned pane, with a known registered recipe for the output. Suppress matching active orders. Record the craft and suggestions locally. Live Camelot event delivery is unverified. |
| Item selection and comparison art | The pinned Artifact UI reads `GetCursorInfo()` as type, item ID and item link. `C_Item.GetItemIconByID(itemInfo)` returns a nullable texture file ID. [Native cursor usage](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ArtifactUI/Blizzard_ArtifactPerks.lua#L758-L776) · [Item API][item] | Source + mock. Validate an item cursor payload, return the native cursor after copying the link, and start a local comparison. Offer the name picker as an alternative. Native drag, tooltip and texture rendering remain pending. |

Pawn 2.14.8 ships a Forever file with Interface 16001 and a CC BY-NC-ND 3.0 license. The reviewed package uses separate scoring and localized tooltip handling, including slot and variant-specific comparison. Viperium uses an original scoring model and native reads without importing that package. [Pawn Forever file][upgrade-pawn].

[upgrade-player]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PlayerInfoDocumentation.lua
[upgrade-tooltip]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TooltipInfoSharedDocumentation.lua
[upgrade-talent]: https://www.wowhead.com/forever/spell=12163/two-handed-weapon-specialization
[upgrade-trade]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua
[upgrade-types]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUITypesDocumentation.lua
[upgrade-pawn]: https://www.curseforge.com/wow/addons/pawn/files/9736137
[rating-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua#L334-L347
[rating-constants]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua

### Bags and observed equipment modifications

| Capability | Forever source | Verification and fallback |
|---|---|---|
| Bag capacity and family | `C_Container.ContainerIDToInventoryID`, `GetContainerNumSlots`, `GetContainerNumFreeSlots`, `C_Item.GetItemFamily`, `Enum.BagIndex.ReagentBag` and the localized `CONTAINER_SLOTS` template. [Container API][bag-api] · [Item API][item] · [Earlier runtime strings][bag-strings] | Source + mock. Read the worn bag capacity directly and the proposed bag capacity from a matched native tooltip. Require the same family for equipped regular or specialty bag replacements. Use the reagent slot for reagent bags. Unreadable data yields an incomplete or unavailable comparison. |
| Enhancements and sets | `C_Item.GetItemUpgradeInfo(link)` returns current and maximum rank when available. `C_Item.GetWeaponEnchantInfo(Enum.WeaponSlot.*)` reports temporary effects on the player. `C_Item.GetItemStats(link)`, the permanent enchant tooltip line and the observed set ID identify the supported comparison inputs. [Item API][item] · [Native temporary effect UI][weapon-enchant] · [Tooltip type][upgrade-tooltip] | Source + mock. Read a permanent enchant difference from actual native stats to name it; the score uses the stats of the link without the enchant. Display observed set piece counts and effect text without estimated proc or set bonus values. Native rank or reforging participation in Camelot remains unverified. |

[bag-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua
[bag-strings]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/GlobalStrings/itIT.lua#L5023
[weapon-enchant]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_BuffFrame/BuffFrame.lua#L763-L799

## Forever probe on 1.60.1.71619 (3.2.1 report, verified in game)

The owner's "Raccogli diagnostica" report from Viperium 3.2.1 (level-50 Tauren Feral Druid, four presses in caster, Bear, Cat and Travel form). These rows are in-game observations, not export evidence.

| Capability | Observed on 71619 | Use and fallback |
|---|---|---|
| Combat rating conversions | `GetCombatRatingBonusForCombatRatingValue(cr, 100)` at level 50: `CR_DODGE` 8.333, `CR_PARRY` 6.667, `CR_BLOCK` 20, every `CR_HIT_*` 10, every `CR_CRIT_*` 7.143, every `CR_HASTE_*` 10, `CR_EXPERTISE`, `CR_ARMOR_PENETRATION` and `CR_MASTERY` 10, `CR_WEAPON_SKILL_RANGED` 0. Exactly the level-60 table (12 dodge, 15 parry, 5 block, 10 hit, 14 crit, 10 haste or expertise rating per 1%), melee, ranged and spell alike. | `UpgradeReader.ratingFactors` reads the melee, ranged and spell conversions; `Upgrade.applyRatingFactors` uses the client's own first and the level-60 table for other members, for a client that does not answer and below level 60 (engine 8). |
| Defense rating | `CR_DEFENSE_SKILL` = 2, per100 = 100 (one rating is one defense point), but `GetCombatRating(CR_DEFENSE_SKILL)` = 0 with 9 rating worn (neck 274385 and rings 274642, 275045 carry `DEFENSE_SKILL_RATING` 3 each). | Tanks weigh the avoidance of a point, `Upgrade.defensePerPoint`: 0.04% each of miss, dodge, parry, block and crit taken, as the test in game on 71619 found for dodge (3.2.2). |
| `UnitDefense` | Missing. | `UpgradeReader.defenseValues` calls it through `pcall(api.UnitDefense or error, ...)`: the skill shows NA. The probe prints `missing`. |
| `GetItemIcon` | Missing. | Every caller prefers `C_Item.GetItemIconByID`; `Widgets.setItem` then falls back to the fifth return of `GetItemInfoInstant`. `FarmZoneMap` and `RewardRecipeMaterialsView` go through `Platform:read`, which ignores a missing function. |
| `C_SpecializationInfo.GetNumSpecGroups` | Missing. | `ProfileReader.dualSpecDiagnostic` and `ProfileReader.otherBuild` use it, guarded with the legacy `GetNumSpecGroups` and a type check (`DUAL_SPEC groups=2` was still read). |
| `CombatLogGetCurrentEventInfo` | Missing. | Not used any more. Hunting reads `PARTY_KILL`, `UNIT_DIED` and statistic 1487: see [Competition evidence](#competition-evidence). |
| Temporary weapon enchants | `C_Item.GetWeaponEnchantInfo(Enum.WeaponSlot.MainHand)` returned `{ { hasEnchant = true, enchantID = 2624, enchantType = 2, charges = 0, timeLeft = 1776859, enchantIconID = 134878 } }`; the legacy `GetWeaponEnchantInfo()` returned `true, 1776859, 0, 2624, false`; `UpgradeReader.temporary` read `active`. **Confirmed.** | No gate treats the API as unconfirmed. An active oil or stone still makes a hand comparison partial because its value is not modeled, not because of the API. |
| Unmapped `GetItemStats` keys | `NATURE_RESISTANCE` with `RESISTANCE3_NAME`, `FIRE_RESISTANCE` with `RESISTANCE2_NAME` (same value, two keys), `ATTACK_POWER_VS_HUMANOID`. | Mapped as known stats with no weight (engine 8): an item that carries them is no longer partial. |
| Shield block value | Not a `GetItemStats` key; the tooltip shows "33 Block" (1203) and "40 Block" (12602) with `SHIELD_BLOCK_TEMPLATE` = "%s Block". | `UpgradeReader` parses the template (either `%s` or `%d`) on shields when the stat is absent. |
| Price addons | World of Tools present (`WorldOfToolsDB` store found), Auctionator absent; modern `C_AuctionHouse` functions present, `QueryAuctionItems` and `GetMerchantItemInfo` absent. | `AuctionPrices.lua` reads World of Tools and its own readings; Auctionator is used only when loaded. |

## Recipe exchange

| Capability | Forever 1.60.1.71139 source | Verification and fallback |
|---|---|---|
| Physical recipe and taught spell | `C_Item.GetItemInfoInstant` returns class and subclass in positions six and seven. Use `Enum.ItemClass.Recipe`, `Enum.ItemRecipeSubclass`, `C_TooltipInfo.GetItemByID`, the `ItemSpellTriggerLearn` line and `C_Item.GetItemSpell`. Corroborate a candidate spell with `C_TradeSkillUI.GetProfessionInfoByRecipeID`. [Item API][item] · [Item enums][exchange-enums] · [Tooltip API][exchange-tooltip] · [Tooltip types][exchange-tooltip-types] · [Tradeskill API][upgrade-trade] | Source + mock. Validate actual learning line fields, asynchronous data and alternate physical items on build 71139. A generic trigger or unsupported metadata leaves the recipe unresolved. |
| Skill and other requirements | Read native `ITEM_MIN_SKILL` and `ITEM_MIN_LEVEL` templates and typed `UsageRequirement` lines, including `Specialization`. [Tooltip types][exchange-tooltip-types] · [Earlier runtime strings][bag-strings] | Source + mock. Compare native tooltips for real recipes. Keep unknown or additional requirements visible as uncertain. Remote absence from a learned-recipe snapshot does not prove the member has yet to learn it. |
| Transferable copies and completion | `ContainerItemInfo.isBound`, fresh container scans, `NEW_RECIPE_LEARNED` and positive learned results. [Container API][bag-api] · [Tradeskill API][upgrade-trade] | Source + mock. Offer eligibility requires an explicitly unbound copy in bags. Hold uncertain or incomplete character-bank reads. Revalidate event delivery and tab enumeration on the client. |
| Missing physical recipes | `GetRecipeInfo(recipeSpellID).learned` is a boolean when native recipe information is available. `C_Item.GetItemInfo(itemID)` provides the item bind type. [Tradeskill API][upgrade-trade] · [Item API][item] · [Catalogue provenance](../REFERENCES.md#standalone-physical-recipe-catalogue) | Source + mock. Only an explicit false result enters the checklist. Missing native data remains pending or partial. Verify profession-pane requirements and item loading on the live client. |

[exchange-enums]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemConstantsDocumentation.lua
[exchange-tooltip]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TooltipInfoDocumentation.lua
[exchange-tooltip-types]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TooltipInfoSharedDocumentation.lua


## Calendar and party invitations

| Capability | Forever 1.60.1.71139 source | Verification and fallback |
|---|---|---|
| Calendar dates and scheduler | `GetServerTime()`, `GetTime()`, and the periodic `C_Timer` ticker. `C_DateAndTime.GetCurrentCalendarTime()` and `C_Calendar` expose the native calendar. [Time API][time] · [Date and time API][calendar-date-api] · [Calendar API][calendar-api] | Source + mock. Viperium uses its own UTC dates and guild records. The native calendar is not mutated. Verify the game server epoch and displayed times on two clients. |
| Assisted invite | `C_PartyInfo.InviteUnit(targetName)` requires a valid target and may open a native confirmation dialog. The Camelot Friends UI uses the same API. Group size, raid state and group leader globals are present in the earlier Camelot runtime dump. [Party API][calendar-party-api] · [Camelot friends UI][calendar-friends] · [Runtime globals][globals] | Source + mock. Require an explicit click, verified online member, confirmed seat and an ordinary party with room. Native delivery is a live gate. The guild roster remains the manual invite path. |
| Playable raid content | Onyxia's Lair (40), Hyjal Summit (20) and Barrow Deeps (10) opened on 2026-12-09 ([Warcraft Tavern](https://www.warcrafttavern.com/forever/news/wow-forevers-first-raids-are-now-live/), sizes from [Method](https://www.method.gg/wow-forever/wow-forever-raids-a-look-at-barrow-deeps-hyjal-summit-and-onyxias-lair)). `C_PartyInfo.ConvertToRaid` turns a party into a raid. | Published sources; the conversion and the invitations into a raid are a live gate. |

[calendar-date-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/DateAndTimeDocumentation.lua
[calendar-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/CalendarDocumentation.lua
[calendar-party-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua
[calendar-friends]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_FriendsFrame/Camelot/FriendsFrame.lua


## Debug error capture

The Camelot 70938 runtime globals list `geterrorhandler`, `seterrorhandler`, and `debugstack`. Build 71139 documents `ADDON_ACTION_BLOCKED` and `ADDON_ACTION_FORBIDDEN`, with source and action strings. The debug build chains the existing error handler, parses only known addon source paths, and records protected-action events only when they identify Viperium. WoW client behavior and interactions with other error-handling addons remain live checks. [Runtime globals][globals] · [Restricted actions API][debug-restrictions].

[debug-restrictions]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua


## Group board and quest assistance

RC.21 enumerates the player's active quests with `C_QuestLog.GetNumQuestLogEntries()` and `GetInfo(index)`, with `IsOnQuest(id)` as the active check. The group editor reads activity names through `C_LFGList.GetAvailableActivities(category, 0)` and `GetActivityInfoTable(activityID)`, as used by the native Classic group finder. The verified source uses category 2 for dungeons and 118 for battlegrounds. An unavailable activity catalogue leaves the guild listing available with its category name. No native listing is created. [Classic categories](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Classic/LFGVanilla_Constants.lua) · [Native lookup](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_ParentFrame.lua#L246-L263).

## RC.21 selectors and native calendar agenda

Item search uses `C_Item.GetItemInfo` and `GetItemIDForItemInfo` for exact cached names and supplements those with known native bag, saved bank and module entries. The API does not expose a complete name index. Zone search reads `C_Map.GetMapChildrenInfo(root, UIMapType.Zone, true)` and the active map hierarchy. Fallbacks remain names-only and show an unavailable or empty state. [Item API][item] · [Map API][groups-map-api].

On an explicit click, `C_Calendar.OpenCalendar()` initializes the native calendar. The agenda reads `GetMonthInfo(0)`, `GetNumDayEvents(offset, date)` and `GetDayEvent(offset, date, index)` for the selected day. It uses the client's displayed wall time, stores only a 15-second UI cache and leaves guild synchronization to Viperium's own calendar. Availability and display on the live 71139 client remain pending. [Calendar API][calendar-api].

| Capability | Forever 1.60.1.71139 evidence | Behavior and remaining verification |
|---|---|---|
| Party status | `GROUP_ROSTER_UPDATE`, `GetNumGroupMembers()`, `IsInGroup()`, `UnitGUID("partyN")`. [Party API][calendar-party-api] · [Runtime globals][globals] | Source + mock. Share aggregate status only. Reconcile accepted characters against readable native party units. An unreadable count remains unknown. |
| Quest comparison and completion | `C_QuestLog.IsOnQuest`, `GetTitleForQuestID`, `IsQuestFlaggedCompleted`, `QUEST_LOG_UPDATE`, `QUEST_TURNED_IN(questID, xpReward, moneyReward)`. [Quest API][groups-quest-api] | Source + mock. Evaluate only selected quest IDs and persist positive local evidence. Observe the native event and cache behavior on the live client. |
| Map suggestion | `C_Map.GetBestMapForUnit("player")`, `C_Map.GetMapInfo(uiMapID)`. [Map API][groups-map-api] | Source + mock. Compare the local map to a deliberately attached help zone. The game map is unmodified and membership positions stay local. |


### RC.22 guild activity signals

| Capability | Build 71139 evidence | Runtime handling |
|---|---|---|
| Active quests and same-zone questing | `C_QuestLog.GetNumQuestLogEntries()`, `GetInfo(index)`, `IsOnQuest(questID)`, `GetQuestsOnMap(uiMapID)`. `C_Map.GetBestMapForUnit("player")` and `GetMapInfo(uiMapID)` provide the map and its parent. [Quest API][groups-quest-api] · [Map API][groups-map-api] | Source and mock. Match a local active quest on the current map or a matching journal section. Unavailable map or journal evidence rules out same-zone alerts. Shared quest matching still uses independently readable active IDs. Help authors supply the minimum level. |
| Dungeon catalogue and levels | `C_LFGList.GetAvailableActivities(2, 0)` and `GetActivityInfoTable(activityID)`. `GroupFinderActivityInfo` exposes `minLevel`, `minLevelSuggestion` and `maxLevelSuggestion`. [LFG documentation][signal-lfg] | Source and mock. Display readable valid levels. The author can supply a missing value. The selected name is carried as a fallback for readers whose local catalogue has no entry. |
| Dungeon quest defaults | `C_QuestLog.GetInfo(index)` exposes journal headers and `ReadyForTurnIn(questID)` reports turn-in readiness. The native quest map uses `GetQuestUiMapID(questID, ignoreWaypoints)`. `C_Map.GetMapInfo(uiMapID)` identifies dungeon maps and parents. [Quest API][groups-quest-api] · [Map API][groups-map-api] · [Quest map][rc28-quest-map] | Source and mock. Match active journal quests to the exact localized activity name in the journal section or on a dungeon map. Skip reported turn-in-ready quests. Missing associations leave the manual selector available. Native matching coverage remains pending. |
| Forever PvP bracket | `C_PvP.GetLevelUpBattlegrounds(level)` returns IDs, names, icons and epic flags. `GetBattlegroundInfo(index)` exposes availability and map metadata. Their documented results omit matchmaking bracket boundaries. [PvP documentation][signal-pvp] | Model rules use the owner-confirmed Forever bracket table. Mock coverage includes entry levels, the level 60 bracket and the 51–60 Alterac Valley exception. Native queue comparison pending. |
| Player-initiated whisper | `ChatFrameUtil.SendTell(name [, chatFrame])` opens a native whisper draft. [Chat source][signal-whisper] | Source. The action appears when the function and a roster recipient are available. Native interaction pending. |

[groups-quest-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua
[groups-map-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua


## Competition evidence

| Capability | Forever evidence | Behavior and remaining verification |
|---|---|---|
| Fishing and ordinary loot | On 71139, `LOOT_READY(autoloot)` signals that loot is ready. `LOOT_OPENED(autoLoot, isFromItem)` describes the container, and `LOOT_SLOT_CLEARED(lootSlot)` identifies a slot. The native loot pane uses `IsFishingLoot()` to classify a window. [Runtime globals][globals] · [Loot API][competition-loot] | RC.5 observed two readable slots, removals and matching personal receipts through the ready event without an opening event. Competition scoring and the abandoned-loot control still require live verification. Use assisted scoring for incomplete evidence. [Test record](../TESTING.md#rc4-fishing-observation-and-rc5-retest). |
| Hunting | `PARTY_KILL(attackerGUID, targetGUID)`, `UNIT_DIED(unitGUID)` and `CRITERIA_UPDATE` are frame events; `GetStatistic(1487)` returns the count of killing blows as text. GUIDs are secret where the identity of a unit is restricted, as in instances. The combat log cannot be read. [Provenance](../REFERENCES.md#kills-without-the-combat-log) | Seen on Forever by other addons' authors, **not verified in game** by Viperium. Only a readable own credit with an exact creature GUID and configured zone counts. Fallback: without the statistic only the player's own blows count; otherwise operator entry. |
| Fishing picker | `C_Map.GetMapInfo(uiMapID)` returns a localized map name. `C_Item.GetItemNameByID(itemID)` reads a cached name and `C_Item.RequestLoadItemDataByID(itemID)` requests missing metadata. [Map API][groups-map-api] · [Item APIs][item] | Resolve names in the client and retry after `GET_ITEM_INFO_RECEIVED`. Use curated suggestions and local receipt observations for catch availability. The live form remains pending. |
| Gathering | The runtime globals list `GetLootSourceInfo`. The 71139 API defines `LOOT_READY`, `LOOT_CLOSED` and `UNIT_SPELLCAST_SUCCEEDED(unitTarget, castGUID, spellID, castBarID)`. RC.10 observed personal gathering receipts around closure without a slot-clear event. RC.12 recorded an unclassified loot window in the Cultivation test. [Runtime globals][globals] · [Loot API][competition-loot] · [Cultivation research](FOREVER-RESEARCH.md#rc13-cultivated-herbs) | Check the same readable source and matching amount for each scored slot. A known resource object, including a documented cultivated herb, can score with a unique, exact personal receipt within three seconds of native closure. Other sources still need slot-clear evidence. The owner confirmed correct cultivated Peacebloom scoring on RC.13. [Live result](../TESTING.md#rc13-cultivated-herbs) |
| Enemy drops | Reuse the same loot-source read for a readable `Creature` GUID, then corroborate the source amount, slot clear and personal loot receipt. [Runtime globals][globals] · [Loot API][competition-loot] · [Chat payload][competition-chat-loot] | Enabled by the gathering organizer. One readable source per slot and the same creature across the captured window establish context. Creature source readability and ordering on build 71139 are pending. |
| Duels | `DUEL_FINISHED` has no winner payload. [Duel API][competition-duel] | Source + mock. Use the event as a local hint. The organizer enters a verified winner and opponent. Never infer a winner from the event alone. |
| Battleground Honor | 71139 lists `CHAT_MSG_COMBAT_HONOR_GAIN`, `CURRENCY_DISPLAY_UPDATE`, `PVP_MATCH_COMPLETE`, `UPDATE_BATTLEFIELD_STATUS`, the strings `COMBATLOG_HONORGAIN*`/`COMBATLOG_HONORAWARD` and the functions `IsInInstance`, `GetBattlefieldWinner`, `GetBattlefieldArenaFaction`, `UnitFactionGroup`. [Research note](research/guild/competitions/battleground-honor.md) | Source + mock, **not verified in game**. Score the `%d` of a chat line matched against the client's own strings, only in a `pvp` instance, deduplicated by line ID; a win once per visit when the winner (0 Horde, 1 Alliance assumed) equals the player's side. The Honor currency change (ID 1901 assumed) is diagnostics only. Fallback: a missing string or API disables that source (Diagnostics shows it); organizer corrections and assisted results stay available. |
| Battleground instance | `GetInstanceInfo()` is in the 71139 global API; its 8th return is the instance ID (`Map.ID`). Classic IDs Warsong Gulch 489, Arathi Basin 529, Alterac Valley 30; Darkspear Islands 2997 only from a third-party 1.60.1.70450 client export. [Research note](research/guild/competitions/battleground-honor.md#identifying-the-battleground-bg-zone-01) | Source + mock, **not verified in game**. A competition limited to one battleground scores only when the ID matches. Fallback: an unreadable ID scores nothing for limited competitions (every-battleground competitions are unaffected); Diagnostics prints the current ID and the skipped gains. |

[competition-loot]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/LootDocumentation.lua
[competition-duel]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/DuelInfoDocumentation.lua
[competition-chat-loot]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L1813-L1838

## Auction purchases

Read on 2026-12-26 in the [Forever interface source](https://github.com/Gethe/wow-ui-source/tree/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_AuctionHouseUI) of 1.60.1 build 71619. `ConfirmCommoditiesPurchase(itemID, quantity)` is answered by `COMMODITY_PURCHASE_SUCCEEDED` or `COMMODITY_PURCHASE_FAILED`, both without arguments. A buyout is `PlaceBid(auctionID, buyout)`, answered by `AUCTION_HOUSE_PURCHASE_COMPLETED(auctionID)`. `GetAuctionInfoByID(auctionID)` gives `itemKey` and `buyoutAmount`. `AuctionPurchases.lua` observes them with `hooksecurefunc` and never buys. Not verified in game: that `GetAuctionInfoByID` still answers right after `PlaceBid`, and purchases by an addon that kept its own reference to these functions. In both cases the item counts from the next read of the mail.

## RC.1 auction-house diagnostics

The pinned generated definitions list `AUCTION_HOUSE_SHOW`, `AUCTION_HOUSE_CLOSED`, `AUCTION_HOUSE_BROWSE_RESULTS_UPDATED`, `ITEM_SEARCH_RESULTS_UPDATED`, `COMMODITY_SEARCH_RESULTS_UPDATED`, `OWNED_AUCTIONS_UPDATED`, and `BIDS_UPDATED`. The no-argument reads `C_AuctionHouse.GetBrowseResults()`, `HasFullBrowseResults()`, `GetNumOwnedAuctions()`, `GetNumBids()` and `IsThrottledMessageSystemReady()` are checked only from an active debug capture. The report distinguishes empty event-backed results from an unpopulated panel. RC.13 verified channel readiness, browse results, search updates, owned listings and an empty bids panel on build 71139. RC.14 also observed the complete browse results flag for an empty list. [Pinned generated auction API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/AuctionHouseDocumentation.lua) · [Surface evidence](../TESTING.md#rc13-bank-auction-and-mailbox).

## RC.4 equipment refresh

`PLAYER_EQUIPMENT_CHANGED` provides the numeric `equipmentSlot` and the Boolean `hasCurrent`. RC.4 maps the slot with the documented `C_PaperDollInfo.GetInventorySlotInfo` result and checks actual inventory data before recording an item or an empty slot. An unavailable event slot requests a full local read. Source and mock validated. [Equipment event](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PaperDollInfoDocumentation.lua#L383-L392) · [Slot lookup](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PaperDollInfoDocumentation.lua#L163-L178).


[signal-lfg]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua
[signal-pvp]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PvpInfoDocumentation.lua
[signal-whisper]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua#L367-L386


RC.23 uses `UICheckButtonArtTemplate` for option checkboxes, the native checked-state methods and `GameFontBlack` on the filled primary button. The build 71139 UI export includes the checkbox template and the font object. The group board smoke fixture exercises the checked state and both form and board tabs. Native rendering remains pending. [Checkbox template](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_SharedXML/Shared/Button/CheckButtonTemplates.xml#L42-L60).


### RC.24 assistance and dungeon catalogue

| Capability | Verified source | Runtime handling |
|---|---|---|
| Quest entry requirement | The build 71139 `QuestInfo` has `level` and `difficultyLevel`. Camelot prints difficulty in the journal. QuestieDB v1.1.10 for Forever exposes `LibQuestieDB.Quest.requiredLevel(questID) → number?` separately from quest level. [Journal API][groups-quest-api] · [Camelot journal][rc24-camelot-quests] · [QuestieDB Forever package][rc24-questiedb] | Source and mock. Read the public API when the independently installed database is already loaded. The package includes no QuestieDB code or data. Otherwise use the journal difficulty, capped at the author's current level. Unknown thresholds keep the request on the board without an alert. |
| Dungeon options | The Camelot group finder reads `C_LFGList.GetAvailableActivityGroups(2)` and `GetAvailableActivities(2, groupID)`, with group 0 covering ungrouped entries. It prefers `shortName` in the activity metadata. [Native activity list][rc24-native-lfg] · [Metadata][signal-lfg] | Source and mock. Gather and deduplicate entries from both reads, show suggested levels and prioritize entries in the player's range. An unreadable source has a distinct empty state. The menu creates no native listings. |

[rc24-camelot-quests]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_FrameXMLUtil/Camelot/QuestUtilsOverrides.lua#L6-L9
[rc24-questiedb]: https://www.curseforge.com/wow/addons/questiedb/files/9979998
[rc28-quest-map]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestMapFrame.lua#L1098-L1103

## Personal activity suggestions

| Capability | Forever build 71139 evidence | Runtime handling |
|---|---|---|
| Quest rewards and experience | The pinned UI calls `GetQuestLogRewardXP(questID)`, `GetNumQuestLogRewards(questID)`, `GetNumQuestLogChoices(questID)`, and the corresponding getters with item index and quest ID. The sixth return is the item ID. [Quest utilities][activity-quest-utils] · [Adventure map][activity-adventure-map] | Source and mock. Match usable equipment and use the explicit choice label for alternative rewards. Unknown data produces no claimed reward. Request active quest metadata at a bounded interval when the client reports it missing. |
| Rewards that teach spells | `C_QuestInfoSystem.GetQuestRewardSpells` and `GetQuestRewardSpellInfo` identify spell types. The native quest panel checks `C_SpellBook.IsSpellInSpellBook` with spell overrides. [Quest reward panel][activity-quest-rewards] | Source and mock. Recommend typed ability or spell rewards absent from the spellbook. Exclude boost, tradeskill and aura rewards. QuestieDB class flags can identify eligible class-only journal quests. |
| Quest chains and catalogue coverage | QuestieDB v1.1.10 exposes `Quest.nextQuestInChain` and `Quest.requiredClasses`. Native journal and LFG metadata provide active quest identity and dungeon level ranges. [QuestieDB Forever package][rc24-questiedb] · [Dungeon matching][rc28-quest-map] | Source and mock. Start from an active quest and require a positive match for a future target. The optional database remains external. Arbitrary quest availability and farming locations need separate data coverage. |
| Standalone boss loot pilot | `C_LFGList.GetActivityInfoTable(activityID)` exposes `mapID` as the game map used for native instance matching and provides `shortName` and `fullName`. `C_Map.GetAreaInfo(areaID)` can supply a localized name for an AreaTable ID. [Metadata][signal-lfg] · [Native instance match](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Listing.lua#L1127-L1146) · [Data provenance](../REFERENCES.md#standalone-dungeon-loot-pilot) | Source and mock. Use game map 43 for Wailing Caverns. Match a localized exact area name for The Drowned City with its known English name as fallback. Request missing item details through the existing upgrades reader with bounded batches. Live client match and cache behavior are pending. |
| Standalone quest and wing catalogue | The pinned build lists `UnitFactionGroup("player")`, `C_QuestLog.IsOnQuest(questID)` and `C_QuestLog.IsQuestFlaggedCompleted(questID)`. The Camelot world map accepts a UI map ID when opened by a user action. The Forever map crosswalk identifies game maps 2970 and 189 for The Drowned City and Scarlet Monastery. [Quest APIs][groups-quest-api] · [Native map action][activity-map-action] · [Crosswalk and wing sources](../REFERENCES.md#29-standalone-dungeon-quests-and-loot). | Source and mock. Query current character state and apply catalogue constraints. A shared Scarlet map alone gives no wing association. Use exact activity names and explicit quest-to-wing associations. Open the pickup zone from the activity card outside combat. Live wing aliases and remote quest reward cache behavior are pending. |

[activity-quest-utils]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_FrameXMLUtil/Mainline/QuestUtils.lua#L1006-L1034
[activity-adventure-map]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_AdventureMap/AM_QuestDialog.lua#L104-L129
[activity-quest-rewards]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestInfo.lua#L654-L673
[activity-map-action]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_WorldMap/Blizzard_WorldMap.lua#L1454

2.2 reads starts on the current map from `C_QuestLine.GetAvailableQuestLines` and direct offers through `C_GossipInfo.GetAvailableQuests()` on `GOSSIP_SHOW`. It distinguishes map indications from recent NPC offers. A map indication remains conditional. QuestieDB adds eligibility checks, and its positive `zoneOrSort` AreaTable IDs are resolved through `C_Map.GetAreaInfo` before an exact dungeon-name match. Source and mock verified. Live Forever coverage and drop tables remain pending. [Native map offer provider](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_SharedMapDataProviders/QuestOfferDataProvider.lua#L173-L182) · [Gossip API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/GossipInfoDocumentation.lua) · [QuestieDB][rc24-questiedb].
[rc24-native-lfg]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Listing.lua#L996-L1054


RC.25 derives a dungeon search’s lower bound from `minLevel` or `minLevelSuggestion` when the required level is missing. The selector filters by the suggested range by default and accepts any known native activity in all-levels mode. The shared date picker uses standard buttons and the documented scrollable menu methods with the existing civil-time conversion. The test suite also covers the spring clock change and a default kept on the current date at midnight. [LFG metadata][signal-lfg] · [Native menu documentation](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Menu/11_0_0_MenuImplementationGuide.lua).


RC.26 references the game client’s `groupfinder-icon-role-large-{tank,heal,dps}` atlases for the compact role controls and uses `UIPanelScrollFrameTemplate` with native size and vertical-scroll callbacks. The original form keeps its own framing and color palette. The simulation verifies the atlas names passed to the texture objects and reuse of the visible row pool. Live texture and scroll rendering remain pending. [Role atlas identifiers](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Browse.lua#L13-L20).

## Private money, spellbook and training

| Surface | Evidence and fallback |
|---|---|
| Wallet | `GetMoney()` returns the logged-in character's copper. The Camelot trainer UI reads the same wallet when enabling an explicit purchase. Viperium reads on login and `PLAYER_MONEY`, with a final logout sample when readable. Source and simulated, with bank money excluded. |
| Known spells | `C_SpellBook.GetNumSpellBookSkillLines()`, `GetSpellBookSkillLineInfo(index)` and `GetSpellBookItemInfo(slot, Enum.SpellBookSpellBank.Player)` provide spell IDs, base action IDs, names, subnames and icons. Exclude guild and off-spec entries. An incomplete read retains its dated predecessor. Source and simulated. |
| Trainer | `TRAINER_SHOW`, `TRAINER_UPDATE` and `TRAINER_CLOSED`; `C_Trainer.GetTrainerType()`, `GetNumTrainerServices()`, `GetTrainerServiceInfo(index)`, `GetTrainerServiceCost(index)` and `GetTrainerServiceTypeFilter("available")`. Distinguish learnable, level-eligible with prerequisites and already used. Preserve native filters. Read only the open general trainer and use the explicitly marked public baseline when a current-level reading is absent. Source and simulated. |

The reads remain in private character SavedVariables on the local installation. The public profile codec, network and debug summaries do not obtain these fields. Client confirmation of loading, rank subtext and trainer availability remains pending. [Pinned SpellBook API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellBookDocumentation.lua) · [Pinned native trainer UI](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_TrainerUI/Mainline/Blizzard_TrainerUI.lua) · [Camelot trainer overrides](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_TrainerUI/Mainline/Blizzard_TrainerUI_Camelot.lua).

## Questing and profession progression

| Capability | Forever build 71139 evidence | Viperium use and live check |
|---|---|---|
| Nearby and candidate zones | `C_QuestLog.GetInfo`, `GetQuestDifficultyLevel`, `C_QuestLine.RequestQuestLinesForMap(uiMapID)`, `GetAvailableQuestLines(uiMapID)` and `C_Map.OpenWorldMap(uiMapID)` are in the generated API. Quest line data includes start map, hidden, daily, progress and starting-node flags. [Quest lines](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLineInfoDocumentation.lua) · [Maps](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua) | Source and mock. The bundled Horde catalogue supplies candidate pickups and work areas when possible. Native journal and quest-start evidence remains labeled separately, and cross-map requests are throttled. Availability, asynchronously loaded quest titles and objective-map accuracy still need a client check. |
| Quest tracking (Esperienza "Traccia") | `C_QuestLog.IsOnQuest`, `C_QuestLog.GetQuestWatchType`, `C_QuestLog.AddQuestWatch(questID)`; legacy fallback `GetQuestLogIndexByID` + `AddQuestWatch(index)`. | Source and mock only; every call is guarded by type checks and skipped in combat. A watched quest is never removed. Needs a client check that the quest appears in the objective tracker. |
| Crafting skill-ups and inventory | `C_TradeSkillUI.GetRecipeInfo` exposes learned, relativeDifficulty and canSkillUp. The build defines Optimal, Medium, Easy and Trivial. `GetRecipeSchematic` supplies item options, required slots and quantities. `C_Item.GetItemCount(item, includeBank, ...)` accepts item IDs. [Profession source and tested rank quests](FOREVER-PROFESSIONS.md) · [Trade skill types](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUITypesDocumentation.lua) | Source and mock. Use a confirmed own profession window and the observed rank. The recipe and reagent advice recalculates for current bags. Open the profession window to refresh when an observation is missing or belongs to the previous rank. Farm routes are currently curated for the ordinary leather tiers. Test actual recipe colours and bag counts in the client. |
| Faction reputation | `C_Reputation.GetNumFactions`, `GetFactionDataByIndex` and `GetFactionDataByID` expose faction IDs, reactions, current standing and the thresholds. Camelot's character reputation panel refreshes on `UPDATE_FACTION`. [Generated API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ReputationInfoDocumentation.lua) · [Native Camelot frame](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/ReputationFrame.lua) | Source and mock. Keep records private, with an observation time per faction. Read the trade hub directly by faction ID, and refresh previously observed factions by ID when their headers are collapsed. Other hidden factions become available when the game exposes them. Live comparison with the native bar is pending. |

### Activity detail artwork

Build 71139 documents `C_Map.GetMapArtLayers(uiMapID)` with layer and tile dimensions and `C_Map.GetMapArtLayerTextures(uiMapID, layerIndex)` with ordered texture file IDs. Viperium uses the first layer for every zone picture (`MapArt`), with a limit of 24 tiles and an icon fallback for unavailable art. These textures hold the ground alone: the places are separate textures, which `C_MapExplorationInfo.GetExploredMapTextures(uiMapID)` gives only once discovered. `MapOverlayData` lists them all by `C_Map.GetMapArtID(uiMapID)`. The Drowned City uses the manifest-declared Viperium illustration. The source and missing-map fallback are covered by the shared simulated UI. Map appearance and tile ordering still need verification in game. [Generated map API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua).

## Creature portraits

`BossPortrait.lua` calls `SetPortraitTextureFromCreatureDisplayID(texture, displayID)` when the client has it. DungeonJournal uses it on Forever for its boss list. The portrait needs the creature model, so a first call can leave the texture empty until the model arrives; the addon asks once off-screen and applies it three seconds later, from the login on for every boss. Neither the function nor the delay was verified in game by this project.

## Group search window

The search window and cards use `C_PartyInfo.InviteUnit(name)` (a click of the player), `C_Texture.GetAtlasInfo` for the role icons (`groupfinder-icon-role-large-*`, with the role initial when the atlas is missing) and the sounds of `Sounds.lua`. **NOT RUN** on Forever.

A search of a guildmate calls `FlashClientIcon()`, which makes the icon of the game flash in the bar of Windows while another window is in front. The [wiki](https://warcraft.wiki.gg/wiki/API_FlashClientIcon) lists it for Forever since 1.60.1 without restrictions; a client without it does nothing. Whether the player is busy comes from `InCombatLockdown`, `IsInInstance` and `IsInGroup`. **NOT RUN** on Forever.

## Notice cards

`Sounds.lua` plays every sound but those of the wheel: `PlaySound` with the first `SOUNDKIT` name of a choice for which it answers `true`. The names are in `SoundKitConstants.lua` of the `forever` branch of Gethe/wow-ui-source (1.60.1.71619), all but `LEVEL_UP`, which that client does not have; which of them are heard is **NOT RUN**. `NoticeCard.lua` moves the card with `StartMoving`, `StopMovingOrSizing` and `GetCenter`, and sizes it with `SetScale`. **NOT RUN** on Forever.

## Finished dungeons, board and proposals

- `GuildRuns.lua` counts the guildmates of a group with `UnitGUID("party1..4" | "raid1..40")` against the roster when the last boss falls, and again out of combat, because the client may hide units in instances. An unreadable unit is not counted. **NOT RUN** on Forever.
- `GuildBoard.lua` reads the start of the raid week from `C_DateAndTime.GetSecondsUntilWeeklyReset()`; without it the week starts as in the calendar page (`CalendarDate.week`). **NOT RUN** on Forever.
- `GroupParts.lua` opens a whisper with `ChatFrameUtil.SendTell` and writes a proposal in the chat line found with `ChatFrameUtil.GetActiveWindow()`. The player reads it and sends it. **NOT RUN** on Forever.

## Search outside the guild

`OutsideFinder.lua` searches in the game's group finder, `OutsideSearch.lua` lists the group there, `OutsideChats.lua` whispers. The calls were read in the code of two addons that work on Forever (REFERENCES.md, "Search outside the guild"), except `CreateListing`. **NOT RUN** on Forever by us.

- `C_LFGList.Search(2, 0, 0, languages, false, nil, { activityID })` only from a click; the answer is `LFG_LIST_SEARCH_RESULTS_RECEIVED` or `LFG_LIST_SEARCH_FAILED`. No answer within 15 seconds counts as a failure.
- `GetFilteredSearchResults()` or `GetSearchResults()`, `GetSearchResultInfo(id)`, `GetSearchResultPlayerInfo(id, index)`, `GetSearchResultLeaderInfo(id)` and `GetSearchResultMemberCounts(id)`. Every field goes through `Platform:plain`: a secret value is a missing fact, and a listing without a readable name is left out.
- `GetAvailableLanguageSearchFilter()` and `GetDefaultLanguageSearchFilter()` give the languages.
- `CreateListing({ activityIDs, generalPlaystyle, newPlayerFriendly, ... })` from a click; `LFG_LIST_ACTIVE_ENTRY_UPDATE` with `HasActiveEntryInfo()` confirms it and `LFG_LIST_ENTRY_CREATION_FAILED` refuses it. `RemoveListing()` removes it. Otherwise `GroupFinderVanillaStyle_LoadUI()` and `LFGVanilla_ToggleFrame(1)` open the game's window.
- `C_ChatInfo.SendChatMessage(text, "WHISPER", nil, name)` from a click, never while `C_ChatInfo.InChatMessagingLockdown()` is true. `CHAT_MSG_WHISPER` and `CHAT_MSG_WHISPER_INFORM` fill the conversations.
- `party1..4` with `UnitGUID`, `GetUnitName`, `UnitClass`, `UnitLevel` and `UnitGroupRolesAssigned` tell guildmates from outsiders.
- `UnitSetRole(unit, "TANK" | "HEALER" | "DAMAGER")` sets the role in the party (`PartyRoles.lua`), from a timer and never in combat; `UnitGroupRolesAssigned` confirms it. `UnitGetAvailableRoles(unit)` says what the class can take, unless `AreClassRolesSoftSuggestions()`. **NOT RUN** (REFERENCES.md, "Roles of the party").

## Recruiting campaigns

`Recruiting.lua`, `RecruitContacts.lua`. **NOT RUN** on Forever by us.

- `C_ChatInfo.GetChannelInfoFromIdentifier(index)` with `zoneChannelID == 1` finds General in any language; `localID` is its number and `name` ends with its zone ("General - Orgrimmar", from other clients of the game: **NOT RUN** here). It changes some seconds after the map (seen by the owner). Without it the button says that the client is not in the channel.
- `C_ChatInfo.SendChatMessage(text, "CHANNEL", nil, number)` from a click. The message counts when `CHAT_MSG_CHANNEL` brings it back from the player; after 5 seconds without it nothing is counted and the zone stays free. A line whose fields are secret counts as sent.
- `CanGuildInvite()` says who is a recruiter; `C_GuildInfo.Invite(name)` and its alias `GuildInvite(name)` are **forbidden to addons**, also from a click: seen in the game on 2026-12-30 (the client shows "blocked from an action only available to the Blizzard UI" and `pcall` still returns true). The generated documentation does not mark it. The invitation is made with `/ginvite`, written or pasted by the player. In the sources of the interface (1.60.1.71619) the menu of a name in the chat has only the invitations to the group. Other addons report that `/ginvite` put in the chat by an addon is refused too. Open question: `ChatFrameUtil.SendTell` ("Scrivi") writes `editBox.text`, `editBox.setText`, `ACTIVE_CHAT_EDIT_BOX`, `LAST_ACTIVE_CHAT_EDIT_BOX` and the attributes of the box from our code. `/ginvite` itself is imported when the interface loads, before any addon, and the way from Enter to `ParseText(1)` reads none of those; but the box is opened and emptied through them, so the text typed after "Scrivi" may still count as touched. The sources do not settle it: step 16 of the recruiting in TESTING.md does.
- The answer to an invitation is read from `CHAT_MSG_SYSTEM` with the client's own sentences: `ERR_GUILD_INVITE_S` (sent), `ERR_ALREADY_IN_GUILD_S`, `ERR_GUILD_DECLINE_S`, `ERR_GUILD_DECLINE_AUTO_S`, `ERR_GUILD_PLAYER_NOT_FOUND_S`, `ERR_ALREADY_INVITED_TO_GUILD_S`. They are read while a recruiter has an open contact; none was seen in the game yet. Who enters is found in the roster.
- `CHAT_MSG_WHISPER_INFORM` says that a whisper of the player has left.
- `C_FriendList.IsFriend(guid)` and `C_BattleNet.GetAccountInfoByGUID(guid).isFriend` tell the friends; without them who writes counts as an answer.
- The ring of the round button is a `Cooldown` frame (`CooldownFrameTemplate`) with `SetSwipeTexture`, `SetSwipeColor`, `SetReverse(true)` and `SetCooldown(start, duration)`: the client draws the part gone by, clockwise from the top.
- `C_Map.GetBestMapForUnit("player")` up to the parent of type `Zone`; `UnitIsAFK`, `GetUnitSpeed`, `IsInInstance`.

## Wished pieces

`WishCapture.lua`. Read in the interface code of the `forever` branch (1.60.1.71619), **NOT RUN** on Forever by us.

- `TooltipUtil.GetDisplayedItem(tooltip)` returns name, link and ID of the item under the pointer; without it `tooltip:GetItem()`.
- `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, fn)` adds the rows; without it the tooltips stay as they are and the key still works. The whole link, for the suffix, comes from `GetDisplayedItem`, else from `data.hyperlink`.
- `hooksecurefunc` on `DressUpItemLink` and `DressUpItemLocation` (`C_Item.GetItemID(location)`) says what is tried on; `DressUpFrame` holds the button inside its lower edge.
- `GetBindingKey`, `GetBindingAction`, `SetBinding`, `SaveBindings(GetCurrentBindingSet())` give `ALT-V` once, out of combat. No default binding of the client uses it (`Bindings_Camelot.xml`).

## Beside the windows of the client

`GearBesideView.lua`, `RollHint.lua`, `BagMarks.lua`. Read in the interface code of the `forever` branch (1.60.1.71619), **NOT RUN** on Forever by us. Only hooked and read, never written.

- `CharacterFrame` with its tab `PaperDollFrame` (`OnShow`, `OnHide`): the panel stands to its right, on `UIParent`.
- `GroupLootFrame1` to `GroupLootFrame4` with `rollID`; `GetLootRollItemLink(rollID)` gives the piece.
- `ContainerFrameCombinedBags` and `ContainerFrameContainer.ContainerFrames`: `UpdateItems` runs at each change, `EnumerateValidItems` gives the buttons, whose `GetBagID` and `GetID` say the place.

## What a piece asks for

`PieceCosts` reads the Tarnished Undermine Real with `C_CurrencyInfo.GetCurrencyInfo(3469)` (`quantity`), or the item 226404 in the bags when the client has no such currency, the quests done with `C_QuestLog.IsQuestFlaggedCompleted` and the standing with `C_Reputation.GetFactionDataByID`. **NOT RUN** on Forever: the currency ID comes from a web page.

## Clicks on the pictures of the items

`Widgets.lua`. **NOT RUN** on Forever by us.

- `IsModifiedClick("CHATLINK")` and `IsModifiedClick("DRESSUP")` say what a click means with the keys of the player: on Forever since 1.60.1.
- `HandleModifiedItemClick(link)` puts the link in the open chat line or opens the dressing room, as the bags of the game do. We have no proof yet that Forever has it: without it the clicks stay those of the page. The diagnostics name it when it is missing.
- The second value of `C_Item.GetItemInfo(id)` is the whole link, once the client has read the item. Until then nothing is linked, and the dressing room gets `item:<id>`.
- `DressUpFrame` and `SideDressUpFrame` (beside the auction house) go to the layer `FULLSCREEN` until they are closed. In combat a closed one is not asked to open.
