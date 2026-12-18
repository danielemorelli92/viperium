# Private money, spellbook and training

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-API.md](../../../FOREVER-API.md) at public base `00bf1c8`.
- **Search keys:** Private money, spellbook and training

| Surface | Evidence and fallback |
|---|---|
| Wallet | `GetMoney()` returns the logged-in character's copper. The Camelot trainer UI reads the same wallet when enabling an explicit purchase. Viperium reads on login and `PLAYER_MONEY`, with a final logout sample when readable. Source and simulated, with bank money excluded. |
| Known spells | `C_SpellBook.GetNumSpellBookSkillLines()`, `GetSpellBookSkillLineInfo(index)` and `GetSpellBookItemInfo(slot, Enum.SpellBookSpellBank.Player)` provide spell IDs, base action IDs, names, subnames and icons. Exclude guild and off-spec entries. An incomplete read retains its dated predecessor. Source and simulated. |
| Trainer | `TRAINER_SHOW`, `TRAINER_UPDATE` and `TRAINER_CLOSED`; `C_Trainer.GetTrainerType()`, `GetNumTrainerServices()`, `GetTrainerServiceInfo(index)`, `GetTrainerServiceCost(index)` and `GetTrainerServiceTypeFilter("available")`. Distinguish learnable, level-eligible with prerequisites and already used. Preserve native filters. Read only the open general trainer and use the explicitly marked public baseline when a current-level reading is absent. Source and simulated. |

The reads remain in private character SavedVariables on the local installation. The public profile codec, network and debug summaries do not obtain these fields. Client confirmation of loading, rank subtext and trainer availability remains pending. [Pinned SpellBook API](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellBookDocumentation.lua) · [Pinned native trainer UI](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_TrainerUI/Mainline/Blizzard_TrainerUI.lua) · [Camelot trainer overrides](https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_TrainerUI/Mainline/Blizzard_TrainerUI_Camelot.lua).
