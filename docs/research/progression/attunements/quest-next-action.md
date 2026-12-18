# Attunement: quest state and the next action

- **Scope/build:** WoW Forever native API snapshot 1.60.1.71346.
- **Evidence:** API-based UI contract; not a new live test.
- **Provenance:** [Generated quest API](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1174), [generated bag API](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L175), [Onyxia access](onyxia.md) and [access matrix](access-matrix.md).

| Observed state | Player-facing next action |
| --- | --- |
| Quest is active; not confirmed ready | Prosegui |
| Active quest with `ReadyForTurnIn` exactly true | Consegna |
| Per-character `IsQuestFlaggedCompleted` exactly true | Completata; this does not establish access by itself |

A nil readiness is unknown, not confirmation that the quest can be turned in. For Onyxia, a confirmed completion plus a complete carried-bag observation that does not contain the Drakefire Amulet supports an absence notice, not a proposed replacement procedure. No replacement procedure was verified by this audit. For Dalaran, detecting the Dalaran Sewer Key confirms personal possession, not group readiness or a personal lock after the outer gate.
