# Forever research for profiles and deliveries

Reviewed 2026-11-28 for Forever 1.60.1, build 71139, Interface 16001 and project 18. Two independent exports agree after newline normalization for the generated API files and native UI files compared. The earlier 70938 runtime dump supplies supporting evidence for legacy globals. Runtime behavior remains subject to the checks below. [Gethe][gethe] · [WoWBlzCode][reckhou] · [70938 runtime dump][runtime].

## Milestone 0.2 profiles

### Armor proficiencies

The Camelot skills pane and generated skill API show skill rows with numeric IDs, categories and ranks. The native pane supplies a mapping for weapon skills. `C_SpellBook.IsSpellKnown(spellID, spellBank = Player) → bool` can include temporarily granted spells. `IsSpellInSpellBook` has broader semantics and also reports some override spells. The Camelot character pane uses `C_Item.IsEquippableItem(itemInfo)` to indicate whether to highlight slots for the item held by the cursor. [Skills pane][skills] · [skill API][skillApi] · [spellbook API][spellBook] · [character pane][paperDoll].

The Wowhead Forever 1.60.1 database lists Cloth (`9078`), Leather (`9077`), Mail (`8737`), Plate Mail (`750`) and Shield (`9116`) under Proficiencies. These IDs are candidates for a spellbook read on build 71139. The result for a particular class, level or training state requires a client check. An equipped item's subclass establishes the observed equipment type. Keep the profile's armor eligibility unknown until the candidate read has been compared with native character data. Unknown eligibility stays unknown for a missing or restricted result. [Cloth][cloth] · [Leather][leather] · [Mail][mailArmor] · [Plate Mail][plate] · [Shield][shield].

For the single-client check, compare two authorized characters with different native armor proficiencies and record the class, level, and which IDs return `true`. Include a character with shield or plate proficiency if one is available. Compare against the native proficiency display or a character with known training. The read-only probe prints IDs and booleans only.

```text
/run for _,id in ipairs({9078,9077,8737,750,9116}) do print(id,C_SpellBook.IsSpellKnown(id)) end
```

### Learned recipes

The native profession utilities use `C_TradeSkillUI.IsTradeSkillReady()` with a valid profession ID and max rank to draw the rank bar. Their list iterates `GetFilteredRecipeIDs()` and groups ranked recipes by following `previousRecipeID`. A visible recipe count depends on the list filter and grouping. The generated API exposes `GetRecipeInfo(recipeSpellID, recipeLevel?)`, `GetProfessionInfoByRecipeID(recipeSpellID)`, `TRADE_SKILL_DATA_SOURCE_CHANGING`, `TRADE_SKILL_DATA_SOURCE_CHANGED`, `TRADE_SKILL_LIST_UPDATE`, and `NEW_RECIPE_LEARNED(recipeID, recipeLevel?, baseRecipeID?)`. These events describe view changes or an individual learned recipe. The native frame uses `ProfessionInfo.sourceCounter` to detect source changes while switching profession views. A signal that guarantees the complete learned recipe set remains unverified. [Profession utilities][professionUtilities] · [professions frame][professionFrame] · [generated API][tradeSkillApi].

`GetAllRecipeIDs()` appears in the earlier runtime dump and in the `ReadModernRecipes` path of GuildTool 1.14.5, a Forever package with Interface 16001 and a GPLv3 project license. GuildTool checks for its own profession context and reads `.learned` from each candidate. TradeSkillMaster 4.15.9 explicitly includes Interface 16001 and a Camelot branch. Its profession adapter checks both readiness and `IsDataSourceChanging()` before scanning the filtered list. This check is a candidate for investigating stale panel reads. Viperium alpha.9 already keeps dated positive observations when a scan is partial or omits a previously learned recipe. [70938 runtime dump][runtime] · [GuildTool][guildTool] · [TradeSkillMaster][tsm].

For the single-client check, open an owned profession and compare a few known recipes and their outputs, including one late in the native list. Compare the readiness and counts just after opening, after the native list settles, and after setting a restrictive search filter. Open a second owned profession and, if accessible, a linked or guild view. The first profession's observations should remain intact and foreign recipes should stay out of the profile. If a recipe is learned during normal play, record whether it appears while the correct owned pane is open. Counts help diagnose loading and filters. Stable counts alone cannot prove completeness. The probe counts all candidates and candidates marked learned by the current view.

```text
/run local t=C_TradeSkillUI;local a=t.GetAllRecipeIDs and t.GetAllRecipeIDs() or {};local n=0;for _,i in ipairs(a) do local r=t.GetRecipeInfo(i);if r and r.learned then n=n+1 end end;print(t.IsTradeSkillReady(),#a,n)
```

The [0.2 exchange gate](DEVELOPMENT.md#live-profile-exchange-gate) still needs a recipient to verify both the direct profile request and the offline character's profile obtained through an online alt. Record the receipt and the preserved original observation time. The existing 0.1 live discovery result and the 0.2 automated exchange fixtures remain documented in [TESTING.md](../TESTING.md).

## Milestone 0.3 delivery evidence

The observations below inform [the existing delivery specification](../SPECIFICATION.md). They are research for the next milestone. Live transaction semantics have yet to be checked in Forever.

| Operation | Source evidence | Candidate confirmation and fallback |
|---|---|---|
| Trade completion or cancellation | [Generated trade events][tradeApi] define `TRADE_ACCEPT_UPDATE(playerAccepted, targetAccepted)` with numeric flags, `TRADE_CLOSED` without a result, `TRADE_REQUEST_CANCEL` and per-side slot changes. The [native trade pane][tradeFrame] reads the partner from `GetUnitName("NPC")` and reports links and stack quantities via the player and target trade APIs. Slots 1–6 are transferable and slot 7 is for enchanting. The [UI message API][systemApi] supplies `UI_INFO_MESSAGE` and `UI_ERROR_MESSAGE` with numeric message types. The 70938 [strings][strings] include `ERR_TRADE_COMPLETE` and `ERR_TRADE_CANCELLED`. TradeSkillMaster pairs an offer read with `UI_INFO_MESSAGE` carrying `LE_GAME_ERR_TRADE_COMPLETE`. | Verify this signal on both sides of a successful trade and compare it with cancellation. Correlate the latest unchanged offer to the expected partner, direction, item variant and quantity. Resolve the observed full partner name against the verified roster. Verify any use of `UnitGUID("NPC")` separately. Keep evidence briefly across `TRADE_CLOSED` until the event order is known. Acceptance, a window close and an inventory delta alone cannot complete an order. Use manual receipt confirmation when a successful transfer cannot be associated. |
| Mail send | [Generated mail events][mailApi] define `MAIL_SEND_SUCCESS` without a payload, generic `MAIL_SUCCESS(itemID?)` and `MAIL_FAILED(itemID?)`, and `MAIL_LOCK_SEND_ITEMS(attachSlot, itemLink)`. The [native mail pane][mailFrame] resets the compose form in response to the dedicated send event and uses `GetSendMailItem` to read slots. The earlier [runtime dump][runtime] also lists `GetSendMailItemLink`. | Tie a single pending send to the recipient, opt-in order reference in the subject, and attachment variants and quantities captured from that attempt. A matching `MAIL_SEND_SUCCESS` can mark the associated quantity as sent once verified in-game. If timing or multiple outstanding actions prevent attribution, ask for manual association. |
| Mail pickup or return | The [native mail pane][mailFrame] reads `GetInboxNumItems() → loaded, total` and positional sender (3), subject (4), attachment count (8) and `wasReturned` (10) from `GetInboxHeaderInfo(index)`. `GetInboxItem(index, attachment)` exposes item ID and stack count, and the [runtime dump][runtime] lists `GetInboxItemLink`. `MAIL_INBOX_UPDATE` carries no message identity or operation result. The native bulk pickup rechecks inbox indices after a count change and observes pending mail commands. The reviewed APIs do not establish a durable ID for a player mail record. | Correlate a recipient-side pickup with the previously observed sender, consented order reference, variant and quantity, then compare the change to the matching attachment. A returned header is a candidate only for a previously correlated send. Inbox slot numbers can change and disappearing rows can have several causes. Handle partial quantities, deduplicate accepted evidence and record manual receipt when correlation is inconclusive. |

[Postal 4.3.5][postal] re-reads headers and handles inbox reordering when operations refresh the mailbox. Its reviewed archive has no Forever manifest. TradeSkillMaster checks inbox command state and waits for distinct events depending on the operation. Its sending routine waits for generic `MAIL_SUCCESS` in the context of its own send call, another reason to confirm the dedicated native signal for a user-initiated send. Both packages carry all-rights-reserved notices. They were reviewed for behavior with no code reuse or dependency addition.

When 0.3 is authorized, capture event names, ordering, numeric return codes and masked item/quantity summaries on successful and cancelled trades, including one cancelled after a side accepts and one with a changed or split stack. For mail, compare a normal send, a failed send, a partial pickup, and a return. Use both sides of the delivery when available. Confirm which changes are attributable when other mail refreshes the inbox. Finalize automation only for confirmed observations. Viperium observes player-initiated actions, preserving the manual confirmation path already specified.

[gethe]: https://github.com/Gethe/wow-ui-source/tree/d9c22e32cb240afb82bb2ecefbb78ef935333f59
[reckhou]: https://github.com/reckhou/WoWBlzCode/tree/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns
[runtime]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/GlobalAPI.lua
[skills]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/SkillsFrame.lua
[skillApi]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SkillInfoDocumentation.lua
[spellBook]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellBookDocumentation.lua#L721-L751
[paperDoll]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua#L1817-L1832
[cloth]: https://www.wowhead.com/forever/spell=9078/cloth
[leather]: https://www.wowhead.com/forever/spell=9077/leather
[mailArmor]: https://www.wowhead.com/forever/spell=8737/mail
[plate]: https://www.wowhead.com/forever/spell=750/plate-mail
[shield]: https://www.wowhead.com/forever/spell=9116/shield
[professionUtilities]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ProfessionsTemplates/Blizzard_Professions.lua
[professionFrame]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Professions/Blizzard_ProfessionsFrame.lua#L225-L243
[tradeSkillApi]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua
[guildTool]: https://www.curseforge.com/wow/addons/guildtool/files/9806650
[tsm]: https://www.curseforge.com/wow/addons/tradeskill-master/files/9718554
[tradeApi]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeInfoDocumentation.lua
[tradeFrame]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/TradeFrame.lua
[systemApi]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemDocumentation.lua#L225-L260
[strings]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/GlobalStrings/enUS.lua#L9184-L9185
[mailApi]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/MailInfoDocumentation.lua
[mailFrame]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua
[postal]: https://www.curseforge.com/wow/addons/postal/files/9040411

## Physical recipe and character-bank observations

The 71139 item API separates item class, subclass and associated spell. Its tooltip schema defines a learning trigger and usage requirement kinds for skill and specialization. The native Perks UI consumes the requirement kind, while the typed learning line's actual spell fields for Forever recipe objects remain unverified. This is why the exchange cross-checks candidate spells using the profession API. The earlier 70938 global strings give the localized skill and level templates. The [API matrix](FOREVER-API.md#recipe-exchange) carries source links and the live check targets.

GuildTool 1.14.5's Trade module observes the personal bank while open and ceases scanning on close. It schedules separate inventory and published-record updates. Viperium retains the existing character-scoped container reader and implements request reconciliation independently. No reference implementation or dependency is bundled. [GuildTool][guildTool].


## Calendar milestone reference review

Guild Muster 0.31.69, all rights reserved, has separate guild event and Blizzard calendar paths. Its guild event UI checks enrollment before a local reminder. Its Blizzard calendar integration reads and navigates native month data. GuildTool 1.14.5, GPLv3, checks group authority before a player-triggered invitation. Viperium implements its own UTC calendar, signup rules and reminder schedule. The [entry point and runtime evidence](FOREVER-API.md#calendar-and-party-invitations) records the exact client APIs and remaining live checks. [Guild Muster](https://www.curseforge.com/wow/addons/guild-muster/files/9822875) · [GuildTool][guildTool].


## Groups and assistance reference review

GuildTool 1.14.5 (GPLv3) expires spontaneous searches, checks group authority for invites and compares candidates with native membership. Viperium uses the documented Camelot quest and party APIs through its original local model and explicit click path. [GuildTool][guildTool] · [API matrix](FOREVER-API.md#group-board-and-quest-assistance).


## Competition reference review

GuildTool 1.14.5 (GPLv3) correlates fishing casts with loot sources and uses loot source GUIDs as one input for creature activity. Those correlations supply hypotheses for Forever fixtures. Viperium's independently implemented adapters require positive actor credit for automatic hunting and reserve uncertain loot and duel results for the assisted flow. [GuildTool][guildTool] · [Capability matrix](FOREVER-API.md#competition-evidence).

## Pre-0.9 research follow-up

Reviewed on 2026-11-30 against the pinned 71139 exports. These are source findings. No client behavior was tested.

| Area | Finding and implementation consequence |
|---|---|
| Ordinary outgoing mail | Both exports handle `MAIL_LOCK_SEND_ITEMS` by opening the nonrefundable-item confirmation, while the ordinary send path calls `SendMail` separately. The existing Viperium observer uses the lock event to stage attachments. Use a candidate snapshot from the native compose flow before dispatch, and associate it with the no-payload `MAIL_SEND_SUCCESS`. `MAIL_SEND_INFO_UPDATE` updates the visible draft and is not evidence that it was sent. Verify normal sends, changed drafts and failures in Forever. [Native handler][mail-lock] · [Native send][mail-send] · [Independent export][mail-independent] |
| Mail pickup and drafting | Blizzard's bulk pickup waits until `C_Mail.IsCommandPending()` is false before continuing. This can help settle reads, but it does not identify a particular attachment. Preserve the order reference when available, with explicit confirmation when the pickup or return stays ambiguous. Blizzard's native reply path populates text fields independently of the send action. Keep manual attachment selection available while testing add-on calls to attach and split stacks. [Native reply][mail-reply] · [Bulk pickup][mail-pending] · [Container API][container-actions] |
| Order readiness after crafting | `TRADE_SKILL_ITEM_CRAFTED_RESULT` carries a result with item ID, GUID, hyperlink, quantity and an enchant flag. The native output log consumes this event. Use a verified ordinary result as a preparation signal and confirm the current bags before drafting an order shipment. A result event does not represent a delivery. Test ordinary items, repeated crafting and stack handling. [Craft event][tradeSkillApi] · [Result structure][craft-result] · [Native output log][craft-ui] |
| Guild presence | `CLUB_MEMBER_PRESENCE_UPDATED` carries a club ID, opaque member ID and presence. Blizzard's member list updates only the affected entry. The client permits one club presence subscription, which the native channels UI changes when focus moves. Consume verified matching events without taking over that subscription. Use existing roster or peer updates as fallback and exclude mobile presence from in-game trade reminders. Only explicitly linked alts can trigger the order reminder. Confirm delivery of presence events with the guild panel closed or another community selected. [Club event and subscription][presence-api] · [Member list][presence-ui] · [Channel focus][presence-focus] |
| Order timestamps and synchronization | `GetServerTime()` supplies server time for claim ordering and deadlines. The add-on transport returns separate results for success, add-on or channel throttling, lockdown and an offline target. `CHAT_MSG_ADDON` is a separate receiver event. Use a single shared send budget and coalesce an order's updates. Confirm a reservation at the application layer when an eligible peer receives it. An API send result alone does not establish that the receiver applied the operation. Documented enum values do not establish the sustainable live rate. [Server clock][order-clock] · [Send API][order-send] · [Send results][order-send-results] |
| Profession removal and equipment inputs | `C_SkillInfo.AbandonSkill(skillLineID)` identifies a requested skill removal and returns no confirmation. `SKILL_LINES_CHANGED` carries no changed ID. Use a coherent post-change read, including `GetProfessions` and an independent skill-by-ID observation if available, before dropping a known profession. Keep uncertain reads separate. `C_SpecializationInfo.GetSpecializationInfo` exposes a specialization ID, role and nullable primary stat, which can be captured by the character and sent with its observed profile instead of relying solely on a class default. Armor remains a separate capability; verify the existing spellbook proficiency candidates on Forever. [Skill API][skillApi] · [Specialization returns][spec-returns] · [Armor evidence](#armor-proficiencies) |
| Fishing and gathering | The native loot pane calls `IsFishingLoot()` to classify the active loot window and reads the slot quantity and link. The slot-cleared event supplies only its index. `GetLootSourceInfo` is listed in the earlier 70938 runtime export. Test whether a positively identified window can be correlated with an item actually received by the participant. A generic loot window, source GUID or bag increase does not independently establish personal gathering credit. Keep assisted scoring available. [Native loot][loot-ui] · [Loot events][loot-events] · [Earlier globals][runtime] |

[mail-lock]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua#L137-L174
[mail-send]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua#L1273-L1279
[mail-independent]: https://github.com/reckhou/WoWBlzCode/blob/1b05ef13b99e97474cab1954e97a94ea20376d6d/Forever/BlizzardInterfaceCode/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua#L137-L174
[mail-reply]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua#L1091-L1102
[mail-pending]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua#L1680-L1691
[container-actions]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L570-L581
[craft-result]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUITypesDocumentation.lua#L124-L145
[craft-ui]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Professions/Blizzard_ProfessionsCraftingOutputLog.lua#L338-L350
[presence-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ClubDocumentation.lua#L1300-L1309
[presence-ui]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Communities/CommunitiesMemberList.lua#L672-L677
[presence-focus]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Channels/Mainline/ChannelFrame.lua#L288-L301
[order-clock]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua#L29-L39
[order-send]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L515-L532
[order-send-results]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatConstantsDocumentation.lua#L146-L167
[spec-returns]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpecializationInfoDocumentation.lua#L254-L282
[loot-ui]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/LootFrame.lua#L127-L155
[loot-events]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/LootDocumentation.lua#L218-L266

## 1.0 follow-up on remaining automation

Reviewed on 2026-12-01 for Forever 1.60.1 build 71139. The Gethe release commit identifies the build as 71139. The second Forever export agrees after newline normalization for the chat and container API definitions, the crafting requirement types and the native mail frame. These are source findings. Native execution remains unverified. [Build commit][automation-build] · [Independent export][reckhou].

| Area | Source finding | Implementation and native evidence |
|---|---|---|
| Fishing | The loot frame distinguishes fishing with `IsFishingLoot()` and reads the item link and quantity by slot. `CHAT_MSG_LOOT` supplies text, line ID and GUID. The earlier runtime strings distinguish self-loot, item creation and pushed items. `LOOT_SLOT_CLEARED` supplies only a slot index. [Native loot][loot-ui] · [Slot fields][automation-loot-slots] · [Chat payload][automation-chat-loot] · [Earlier templates][automation-loot-strings] | Correlate the active fishing context, the item and quantity, and an unambiguous readable self-loot event. Use bounded deduplication within the local session. Verify normal loot, autoloot, closing the window without looting, and receiving the same item from another source. Keep assisted scoring for ambiguous observations. |
| Gathering | `UNIT_SPELLCAST_SUCCEEDED` supplies a unit, cast GUID and spell ID. Its arguments can be restricted. The payload identifies neither the resulting loot nor the resource node. The same loot events also cover other actions. [Cast payload][automation-cast] · [Loot events][loot-events] | Use an observed player gathering spell as a context candidate. Verify the actual spell IDs and the correlation with own loot for herbalism and mining. Require a readable result before awarding points. A cast or item increase alone is insufficient. |
| Mail attachments | The native attachment button calls `ClickSendMailItemButton(slot, remove)`. The container API documents picking up an entire stack and splitting a specified amount. The native Send button calls `SendMail` separately. [Attachment click][automation-attach] · [Pickup API][automation-pickup] · [Split API][container-actions] · [Native send][mail-send] | Prepare an exact-stack plan using a fresh bag read, an empty cursor and validated item variants and quantities. A user-triggered draft can attempt that plan and verify the resulting compose slots. Native testing must establish what an addon click can execute and whether partial success can be recovered without losing the item or changing the wrong slot. Keep manual attachment selection available. |
| Mail and trade association | `MAIL_SEND_SUCCESS` has no payload. `MAIL_SUCCESS` carries at most an item ID. Trade acceptance reports both flags, while `TRADE_CLOSED` has no outcome. The trade frame uses separate offer-change events. [Mail events][automation-mail-events] · [Trade events][tradeApi] · [Trade frame][tradeFrame] | Match the staged transfer to a single order using the verified participant, item variant and quantity. Exercise event ordering, interrupted operations and competing matching orders in Forever. Keep explicit reconciliation when a native signal lacks enough identity. |
| Combat builds and profession specializations | `GetSpecializationInfo` returns the combat specialization ID, nullable role and nullable primary stat. The Camelot profession frame receives specialization index and offset from `GetProfessionInfo`, but uses the ordinary spell offset to open the pane. `GetRecipeRequirements` lists craft execution constraints of types spell focus, totem or area. A recipe item's tooltip can classify a separate learning requirement as specialization. [Combat fields][spec-returns] · [Camelot profession frame][automation-native-spec] · [Craft requirement types][automation-craft-req] · [Tooltip types][automation-use-req] | Keep combat profile and profession specialization separate. Use positive native combat values and verified skill or spell IDs for eligibility. Compare a character with the required profession specialization and one without it to establish the mapping from the tooltip to a known specialization. Stat weights are Viperium model inputs that require calibration from specific builds and item comparisons. |
| Proactive upgrades from recipes | `NEW_RECIPE_LEARNED` reports a recipe identity and optional level and base recipe ID. Viperium already schedules an owned profession scan and publishes a paced profile invalidation. The receiver currently marks a known profile stale. [Learn event][automation-learn] · [Current entry point](../Viperium/Main.lua#L178) · [Receiver](../Viperium/MemberProfiles.lua#L89) | Reuse the verified recipe publication and the existing item comparison. Evaluate only changed eligible work in bounded batches and deduplicate positive notices. Keep the existing observation and request flow for recipes pending an owned profession read. The notification and its eligibility, deduplication and load tests can be developed with mocks. |

[automation-build]: https://github.com/Gethe/wow-ui-source/commit/d9c22e32cb240afb82bb2ecefbb78ef935333f59
[automation-loot-slots]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/LootFrame.lua#L225-L235
[automation-chat-loot]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua#L1813-L1838
[automation-loot-strings]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/GlobalStrings/enUS.lua#L13868-L13878
[automation-cast]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L4844-L4857
[automation-attach]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua#L1494-L1499
[automation-pickup]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L420-L428
[automation-mail-events]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/MailInfoDocumentation.lua#L133-L159
[automation-native-spec]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_Professions/Camelot/Blizzard_ProfessionsFrame.lua#L42-L60
[automation-craft-req]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUITypesDocumentation.lua#L16-L27
[automation-use-req]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TooltipInfoSharedDocumentation.lua#L127-L150
[automation-learn]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua#L1251-L1261

## RC.5 fishing coexistence

World of Tools 1.2.7 advertises one-key fishing and fast loot on Forever 1.60.1. It is All Rights Reserved. Treat the owner's observed behavior and the public feature descriptions as compatibility targets. Viperium reads the documented Blizzard events and has no dependency on the other addon's implementation or data. Keep map, native action bindings and personal fishing statistics outside the scope of guild competition scoring. [World of Tools 1.2.7][wot-forever] · [Native loot events][loot-events].

The RC.4 report saw a readable slot and matched personal receipt for a direct catch from the separate Professions pane. During Fishing+, a second slot cleared without a second loot opening. The 71139 API defines `LOOT_READY(autoloot)` independently of `LOOT_OPENED(autoLoot, isFromItem)`. RC.5 uses the earlier event only when `IsFishingLoot()` is positively readable. Its live report confirms two readable snapshots and matching personal receipts through the earlier event. Competition scoring and an abandoned-loot control remain pending. [Native loot events][loot-events] · [Test record](../TESTING.md#rc4-fishing-observation-and-rc5-retest).

[wot-forever]: https://www.curseforge.com/wow/addons/world-of-tools/files/9940116

## RC.7 fishing picker catalogue

The Forever fishing tables for Orgrimmar and Mulgore contain ordinary fish, rare fish and other items caught while fishing. The picker uses a small selection of item IDs from those two tables. It also suggests locally observed catches by the actual UI map ID and resolves item display names through the native item API. Item links cover additional fishing drops and zones. [Orgrimmar fishing][forever-org-fish] · [Mulgore fishing][forever-mulgore-fish].

[forever-org-fish]: https://www.wowhead.com/forever/zone=1637/orgrimmar#fishing
[forever-mulgore-fish]: https://www.wowhead.com/forever/zone=215/mulgore#fishing

## RC.8 gathering source checks

The Forever spell pages identify the first four ranks of Herbalism, Mining and Skinning. The Forever object pages identify resource entries including Copper Vein, Peacebloom and Silverleaf. The documented `LOOT_READY` event makes it possible to read the slot when automatic looting skips the later opening. A known node can establish source context without cast timing. Other sources require a recent compatible player cast. All awards retain the single-source, slot-clear and personal-receipt checks. Live gathering on 71139 remains pending. [Herbalism][gather-herb] · [Mining][gather-mining] · [Skinning][gather-skin] · [Copper Vein][gather-copper] · [Peacebloom][gather-peacebloom] · [Native loot events][loot-events].

[gather-herb]: https://www.wowhead.com/forever/spell=2366
[gather-mining]: https://www.wowhead.com/forever/spell=2575
[gather-skin]: https://www.wowhead.com/forever/spell=8613
[gather-copper]: https://www.wowhead.com/forever/object=1731
[gather-peacebloom]: https://www.wowhead.com/forever/object=1618

## RC.9 boar loot candidates

The Forever item pages identify Chunk of Boar Meat (769) and Crag Boar Rib (2886) as creature drops. The chooser suggests those IDs when enemy drops are enabled and resolves the names in the client. The live test uses a single creature and the existing personal-receipt correlation. [Boar meat][boar-meat] · [Boar rib][boar-rib].

[boar-meat]: https://www.wowhead.com/forever/item=769
[boar-rib]: https://www.wowhead.com/forever/item=2886

## RC.13 cultivated herbs

The Forever data distinguishes the Tauren racial that grows a copy (20552 and 1312643) from the spell that opens the copy (1312650). The two cultivated Peacebloom objects (657382 and 657456) explicitly list the harvest spell and contain item 2447. The normal Peacebloom objects (1618 and 3724) instead list Herbalism. The RC.12 capture did not retain the native object entry or specify the cast ID, so the exact live variant remains unconfirmed. [Racial][cultivation-racial] · [Grow spell][cultivation-grown] · [Harvest spell][cultivation-harvest] · [World Peacebloom copy][cultivation-peacebloom] · [Alternate Peacebloom copy][cultivation-peacebloom-alt].

The same opener is documented for 45 objects checked individually in the 657380–657411 and 657454–657468 blocks. Use only the documented IDs and keep the single-source, quantity and personal receipt checks. A recent successful harvest cast can corroborate an otherwise unfamiliar readable game object with slot-clear evidence. The grow spell by itself does not verify loot. [Example early herb][cultivation-silverleaf] · [Example later herb][cultivation-dreamfoil].

[cultivation-racial]: https://www.wowhead.com/forever/spell=20552/cultivation?opensearch=1
[cultivation-grown]: https://www.wowhead.com/forever/spell=1312643/cultivation?opensearch=1
[cultivation-harvest]: https://www.wowhead.com/forever/spell=1312650/cultivation?opensearch=1
[cultivation-peacebloom]: https://www.wowhead.com/forever/object=657382/peacebloom?opensearch=1
[cultivation-peacebloom-alt]: https://www.wowhead.com/forever/object=657456/peacebloom?opensearch=1
[cultivation-silverleaf]: https://www.wowhead.com/forever/object=657380/silverleaf?opensearch=1
[cultivation-dreamfoil]: https://www.wowhead.com/forever/object=657404/dreamfoil?opensearch=1

## RC.15 manual scope source review

Reviewed on 2026-12-03. The build 71139 generated documentation and Blizzard UI come from the client export, with a second repository used to cross-check the chat and container definitions, trade skill structures and mail frame. The runtime symbol list is the earlier 70938 export. Addon comparison uses the versioned distribution packages listed below. The decisions about manual coverage are in [TESTING.md](../TESTING.md#remaining-10-client-checks). [Build export][automation-build] · [Independent export][reckhou] · [Runtime symbols][runtime].

| Area | Comparable implementation and coverage consequence |
|---|---|
| Learned recipes and bank | GuildTool 1.14.5 `Modules/Profile.lua` and OneForAll 6.7.1 `UI/ProfessionRecipes.lua` both enumerate `C_TradeSkillUI.GetAllRecipeIDs`, read learned entries and exclude linked or guild profession views. Blizzard's native recipe browser uses `GetFilteredRecipeIDs` with `GetRecipeInfo`. GuildTool's `Modules/Trade.lua` schedules a personal-bank refresh on opening and slot changes and stops on close. RC.13 confirms the bank lifecycle and request guards in Viperium. Keep a representative received catalogue and a specialization-dependent case. [Blizzard recipe browser][audit-recipes] · [GuildTool][guildTool] · [OneForAll][audit-oneforall]. |
| Upgrade inputs | Pawn 2.14.8 and OneForAll 6.7.1 read item data and use tooltip observations with their own scoring. OneForAll uses tooltip speed and separate scales by specialization and level. The screenshots verify the Viperium example's slot, replacement and observable values. The exported APIs and other addons corroborate the inputs. Viperium's weights need their own gameplay evidence. [Item API][audit-item] · [Pawn][audit-pawn] · [OneForAll][audit-oneforall]. |
| Receiver and invitation | GuildTool and OneForAll use the standard add-on message transport. `SendAddonMessage` returns the local send result. The receiver has a separate event, and Viperium implements its own routing, queue, retries and author checks. GuildTool's invite button checks native group authority and uses `C_PartyInfo.InviteUnit`. The client documents valid-target and confirmation restrictions. Keep one received bundle and one actual accepted invite. [Chat API][order-send] · [Party API][audit-party] · [GuildTool][guildTool] · [OneForAll][audit-oneforall]. |
| Calendar and minimap | Guild Muster 0.31.69 uses native calendar reads and its own signup reminders. Viperium uses its own occurrence and notice state. TOGTools v0.19.1 includes a Forever-compatible LibDBIcon launcher, corroborating the circular minimap pattern. Viperium uses the same standard Blizzard textures and its own click and drag handlers. Retain one short series and one drag/reload check in the same session. [Guild Muster][audit-muster] · [TOGTools][audit-tog] · [Minimap adapter notes](FOREVER-API.md#subsequent-capability-candidates). |
| Mail and trade | Postal 4.3.5 reads attachment slot, link and quantity before an explicit pickup. It is secondary evidence for Forever. The Forever build of TradeSkillMaster 4.15.9 stages inbox work around pending operations and uses mail success/fail events. The native send event has no payload, and the trade-close event conveys no success. Keep real staged order reconciliation even though ordinary RC.13 sending is verified. [Native mail events][automation-mail-events] · [Native trade events][tradeApi] · [TradeSkillMaster][tsm] · [Postal][postal]. |
| Fish, gathering and hunting | Blizzard and GuildTool use the fishing context and loot slots. The GuildTool kill module also uses creature loot as an observation. Viperium's hunting award instead needs a readable own kill credit. The generated combat-log callback declares restrictions, and the earlier runtime export omits the legacy reader that Viperium checks. The duel event lacks a winner payload. Keep one hunting or assisted case and a duel scored through the organizer. World of Tools comparison uses its public Fishing+ and fast-loot descriptions and the existing Viperium captures. [Native loot][loot-events] · [Combat log][audit-combat] · [Duel events][audit-duel] · [GuildTool][guildTool] · [World of Tools][wot-forever]. |
| Auction diagnostics | Blizzard's browse frame uses `GetBrowseResults` and `HasFullBrowseResults` as separate observations. Viperium recorded readable results and account panels on RC.13 and the complete flag on RC.14. This path is read-only diagnostic coverage. [Native browse frame][audit-auction] · [API matrix](FOREVER-API.md#rc1-auction-house-diagnostics). |

[audit-recipes]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_ProfessionsTemplates/Blizzard_Professions.lua#L839-L856
[audit-oneforall]: https://www.curseforge.com/wow/addons/oneforall-forever/files/9955533
[audit-item]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua
[audit-pawn]: https://www.curseforge.com/wow/addons/pawn
[audit-party]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua#L355-L368
[audit-muster]: https://www.curseforge.com/wow/addons/guild-muster/files/9822875
[audit-tog]: https://www.curseforge.com/wow/addons/togtools/files/9799022
[audit-combat]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/CombatLogDocumentation.lua#L130-L137
[audit-duel]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/DuelInfoDocumentation.lua#L14-L22
[audit-auction]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseBrowseResultsFrame.lua#L108-L125

## Updated companion-addon scope (2026-12-08)

Earlier World of Tools comparisons addressed coexistence only. The owner now requires optional integration when active and standalone equivalents for approved capabilities when absent/inactive. Research supported public interfaces and original native fallbacks before implementation; distinguish visible companion behavior from callable supported APIs. Do not treat Fishing+ counters or other external data as authoritative competition evidence. Revisit native loot deduplication in mixed configurations, retain existing observed results and test new behavior separately.
