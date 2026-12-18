# Pre-existing research inventory (U01 and U02)

- **Scope/build:** Research 02, dated 2026-12-09; pre-alpha baseline 2.14.1, mixed external builds 69876–71309.
- **Evidence:** 36 pinned references and 13 dataset definitions catalogued; no raw payload redistributed.
- **Provenance:** U01 collection report; verified U02 RESEARCH_MANIFEST.json; Research 02 acquisition_manifest.json.
- **Search keys:** inventory acquisition manifest class recipe dataset SHA-256 source baseline

## Input archives

| Group | Original name | Role |
| --- | --- | --- |
| U01 acquisition | Viperium_U01_Inputs.zip | 43 archive entries: 36 pinned references, six toolchain inputs, one verification report. The duplicate dated handoffs are not additional evidence. |
| Research 02 | Viperium_Research_02.zip | 23 entries: source manifest, API matrix, scope and compliance, class/profession/scoring data, utilities, signature vectors, and scripts/tests. |
| Verified U02 | Viperium_U02_Handoff_VERIFICATO.zip | 38 entries: source and dataset manifests, World of Tools evidence, scope, findings, validation logs, and nested Research 02. |
| Operations and later research | Viperium operations page and the consolidated research handoff | Folded into the thematic notes; plans and build artifacts are not game facts. Notes are not live test proof. |

## Pinned upstream input files

Verified acquisition does not imply correctness, redistributability or current applicability. Data snapshots remain external.

| Group | File | Source revision | Git blob SHA-1 | Bytes |
| --- | --- | --- | --- | ---: |
| classes | [data/class-prices-forever.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/class-prices-forever.json) | `a763b3234325` | `af247f4854773ea35c883d5c3a3a6e48ef3cb8b7` | 23971 |
| classes | [data/class-reference.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/class-reference.json) | `a763b3234325` | `583bae4590487cacfcf032e6c5a1808242547d65` | 329379 |
| professions | [data/craft-reference.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/craft-reference.json) | `a763b3234325` | `41a7e043c8a490c546964c382d553fa9bb48a2cc` | 1132046 |
| dungeons | [data/dungeons/forever-spawns/forever-spawns.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/dungeons/forever-spawns/forever-spawns.json) | `a763b3234325` | `80b5e7ff0f97c682088c504f19d617248fd97c3a` | 10365 |
| dungeons | [data/dungeons/quests.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/dungeons/quests.json) | `a763b3234325` | `f3facd1c08d5c4dea8ab8d7c8f5740111a827541` | 49422 |
| dungeons | [data/dungeons/wings.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/dungeons/wings.json) | `a763b3234325` | `5ed81e5150ceb4191f3894fc1b26a87c2e808c80` | 54651 |
| farming | [data/farm-reference.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/farm-reference.json) | `a763b3234325` | `cedb1c1a7cba31e26bb57ea82ceca49d89d2c97a` | 264171 |
| scoring | [data/foreverdb-weights.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/foreverdb-weights.json) | `a763b3234325` | `1b8189b7c3be5270d531e37c3f85f7cb557f8b79` | 49307 |
| farming | [data/foreverdb/item-sources.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/foreverdb/item-sources.json) | `a763b3234325` | `f249141b7b6a64ff7df7e70ee20e31c48c48817c` | 1430225 |
| items | [data/game-items.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/game-items.json) | `a763b3234325` | `71cd90d9c02b2ba909fea812b287f43904176262` | 4760097 |
| items | [data/item-effects.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/item-effects.json) | `a763b3234325` | `0f25f72f1281c261603ac36c7dd8db353c550f8e` | 1093110 |
| items | [data/item-sets.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/item-sets.json) | `a763b3234325` | `4003759e8bf6d57d1a06ba9db6a99c07cde0ab69` | 374701 |
| classes | [data/kb/balance.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/kb/balance.json) | `a763b3234325` | `1a625ea07b5502f5d0e74a2ba923aa4b77a54733` | 82637 |
| professions | [data/kb/professions/favor-rules.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/kb/professions/favor-rules.json) | `a763b3234325` | `06e580ab2e25485fb325ba0852eeda2cac5aebb8` | 5616 |
| professions | [data/kb/professions/favor.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/kb/professions/favor.json) | `a763b3234325` | `72e8b48a0db39ac073bb3e524ef7da6e5914b0aa` | 26676 |
| professions | [data/kb/professions/learning.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/kb/professions/learning.json) | `a763b3234325` | `50c9a539794fc045953ec87e61ca06b681f96174` | 20226 |
| scoring | [data/level-weights-heal60.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/level-weights-heal60.json) | `a763b3234325` | `3aac76bb1f01e1dba71f949862a85e61cab68a3f` | 5041 |
| scoring | [data/level-weights-judgments.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/level-weights-judgments.json) | `a763b3234325` | `d7d4f5cba93dd6146163d6773f9b3cc57b64919f` | 49559 |
| scoring | [data/level-weights-sim60.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/level-weights-sim60.json) | `a763b3234325` | `eb56bd38a2f4da6a12920c096f2dc5643c04b7ea` | 36768 |
| scoring | [data/level-weights-tank60.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/level-weights-tank60.json) | `a763b3234325` | `0bd059cb137d42f2259e71a88987d8b05ed0558b` | 898 |
| scoring | [data/level-weights.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/level-weights.json) | `a763b3234325` | `04c1d9432afe2cd41e3d2e914f3a24deaa94a202` | 324611 |
| classes | [data/spell-cooldowns.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/spell-cooldowns.json) | `a763b3234325` | `7bca642985e502c7b6335ad2efb7a1ee89bb5be8` | 96522 |
| classes | [data/spell-costs.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/spell-costs.json) | `a763b3234325` | `1bb7f46a112199ff514438d55ec55e1404648093` | 78110 |
| professions | [data/trainers-reference.json](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/data/trainers-reference.json) | `a763b3234325` | `fd340858889891990b0d90e253f8c648c5506844` | 101507 |
| scoring | [docs/level-weights.md](https://github.com/sam-dumont/wow-mcp/blob/a763b32343252150845456e4ebc406ae800e4839/docs/level-weights.md) | `a763b3234325` | `f350f556768d78926d5b456c0c7d2d6db4418867` | 41969 |
| quests | [data/quests.json](https://github.com/tyler3497/forever-quests/blob/9f4c5aac2d077854d7f4a2bdc2f8eceb8d7b23af/data/quests.json) | `9f4c5aac2d07` | `09d91b761f8aefbc2e38744fde8ff6943a5a2fb0` | 2559371 |
| quests | [data/zones.json](https://github.com/tyler3497/forever-quests/blob/9f4c5aac2d077854d7f4a2bdc2f8eceb8d7b23af/data/zones.json) | `9f4c5aac2d07` | `310aaebe7cb1ff4e8dca9b76ffe7ef08300824fc` | 6580 |
| quests | [foreverdb/data/meta.json](https://github.com/tyler3497/forever-quests/blob/9f4c5aac2d077854d7f4a2bdc2f8eceb8d7b23af/foreverdb/data/meta.json) | `9f4c5aac2d07` | `48aab9de2d53d9cadda1c42ad3a0074f738ff1e5` | 961 |
| quests | [foreverdb/data/quests.json](https://github.com/tyler3497/forever-quests/blob/9f4c5aac2d077854d7f4a2bdc2f8eceb8d7b23af/foreverdb/data/quests.json) | `9f4c5aac2d07` | `c8ce024618ba72ec9bbb7f3434a53170f35e2fb6` | 5563997 |
| quests | [manifest.json](https://github.com/tyler3497/forever-quests/blob/9f4c5aac2d077854d7f4a2bdc2f8eceb8d7b23af/manifest.json) | `9f4c5aac2d07` | `1dd6a51429b2fd0aee5e14f180a9c3977be7061b` | 2805 |
| professions | [Data/forever/Dataset.lua](https://github.com/ErikTMA/Profs/blob/76cfda3723390a92354a70fba61fc19dace395b1/Data/forever/Dataset.lua) | `76cfda372339` | `1858c75c5685d9168cd3f7a73c45c54b17b05767` | 1646993 |
| historical | [docs/professions-audit.json](https://github.com/MAF2414/wow-forever-talents/blob/bab6cc7556feb95978c11ecb64aaa403a1bf19dd/docs/professions-audit.json) | `bab6cc7556fe` | `b685d88fa520e63608ebf3e7bb45c97bd2053b7a` | 9764 |
| historical | [docs/professions-data.json](https://github.com/MAF2414/wow-forever-talents/blob/bab6cc7556feb95978c11ecb64aaa403a1bf19dd/docs/professions-data.json) | `bab6cc7556fe` | `fbdeb2d71348fb2b7bfa5ffeba94ee7e03ec6ddc` | 6713728 |
| historical | [assets/db_inputs/forever_combat_ratings.json](https://github.com/gunba/wow-forever-sim/blob/8a956cdd4edb51560c02c3a330f93e4b9b2459f7/assets/db_inputs/forever_combat_ratings.json) | `8a956cdd4edb` | `4209e5de178dc1e18af3a078cfc171d22dad53f2` | 1263 |
| historical | [tools/forever_weights/README.md](https://github.com/gunba/wow-forever-sim/blob/8a956cdd4edb51560c02c3a330f93e4b9b2459f7/tools/forever_weights/README.md) | `8a956cdd4edb` | `4e58fe27f3bd01c904605f960c51a863d7317a6a` | 4538 |
| historical | [tools/forever_weights/generate.py](https://github.com/gunba/wow-forever-sim/blob/8a956cdd4edb51560c02c3a330f93e4b9b2459f7/tools/forever_weights/generate.py) | `8a956cdd4edb` | `0a0c1f1f67fd2c259b9d76cf73731cfd15a89e46` | 48705 |

## Regenerated reference datasets

These are inventories or reference models, not Viperium runtime tables.

| Dataset | File | SHA-256 | Bytes |
| --- | --- | --- | ---: |
| class catalogue | `class_reference.json` | `32b90c6377db2558f7d973505a6105bff991e3eaa339137d7e6f751ea79ca541` | 434128 |
| DPS sim weights | `dps_sim_reference.json` | `cda3ad35b9b4823c2782482b82ac6a6c061255235d8a99ecc582e86db679af84` | 49436 |
| dungeon quest associations | `dungeon_quest_reference.json` | `6fdbdf17be7dbb0af7eed0a4f8ba9551ef9151f13c547af18f726ffe143fd710` | 77185 |
| item effects | `effect_reference.json` | `92ca0e3f31938db86457c8aececdf6a0914519d34fc354a515ebcd74efd41a93` | 1551845 |
| farming | `farm_reference.json` | `206fef8613063436305853feee073ae200b49cab7e6d38237f5f6d1a9c995dbb` | 754310 |
| guide weights | `guide_weights_reference.json` | `6b2a0833bd733ea2cd979bed4f99512299f0e457ff15e8f0097044cdc5805c1a` | 26863 |
| healer simulation | `healer_sim_source.json` | `5b6308b7270ff5ce93fbd8782d00c12a90b269b3914d5e2810397217056d1a01` | 7266 |
| leveling weights | `leveling_weights_reference.json` | `3df5303d2152096fc6e80dea37b2795660103072bf038e180e3b318ac000f28f` | 443393 |
| separate ForeverDB quest dataset | `quest_reference_foreverdb.json` | `6b517605090faffddac783a4052956c6d91d49c73648c1ca19a002d7d2f2e121` | 6034667 |
| separate prelaunch quest dataset | `quest_reference_prelaunch.json` | `0d5c95a56d11a3aef9329f7db1330fe31cfeb0e3730c55f926060fc70a02190f` | 4756481 |
| recipe catalogue | `recipe_reference.json` | `132e805062f0220150884f2ef7dc0bbf88abbab543201f5e12c140819465f886` | 2706829 |
| item sets | `set_reference.json` | `6db826473f9c637a456c61a4df963fadc9f500e79388c07c9e746b3c422c0582` | 531242 |
| tank simulation | `tank_sim_source.json` | `77638bb398f3db241e33d4eceeca483350f7689dbace747fb73098289b7ffbbf` | 1544 |

## Areas covered elsewhere

Legacy API, professions, trade hub, and reference addon documents are split into topical notes in this archive. Authored development plans, test logs, saved variables, compiled addons, private reports and external source code are not copied. The primary evidence for the 36 inputs remains the pinned upstream links above.

The U02 native/API blockers in Research 02 are historical. Reconfirm individually; neither the acquisition status nor a historical source review is a client test.
