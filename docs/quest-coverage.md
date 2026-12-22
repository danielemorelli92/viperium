# Offline quest coverage

No network, import or Lua execution. Python standard library only.

```
python3 scripts/check_quest_coverage.py --section progression \
  --catalogue catalogues/quest_progression.json --reference reference.json
python3 scripts/check_quest_coverage.py --section equipment_candidates \
  --local-format normalized --catalogue candidates.json --reference reference.json
python3 -m unittest discover -s tests -p test_quest_coverage.py -v
```

Normalized local/reference format (synthetic example):

```json
{
  "section": "progression",
  "scope": "equipment_only",
  "build": "1.60.1.71346",
  "provenance": "synthetic fixture",
  "provenanceVerified": true,
  "license": "synthetic fixture",
  "reuseVerified": true,
  "quests": [
    {"id": 1, "fixed": [], "choice": [{"item": 11, "equipment": true}]},
    {"id": 2, "fixed": null, "choice": null}
  ]
}
```

Use `all_item_rewards` for an unfiltered reference; for normalized local input,
its scope must match the reference. `equipment_only` requires affirmative
classification of each listed item for the evidence-qualified denominator.
Metadata can also be supplied per quest and per item; a failed enclosing
attestation cannot be upgraded by child metadata. Metadata flags are supplied
by the operator, not checked against external sources. Only use authorized
local inputs. No licensing conclusions are drawn by this tool.

`fixed` and `choice` are independent arrays. `null` or omission means unknown;
`[]` is an explicit assertion of no items of that type within the stated scope.
Unknown equipment classification is null. A variant field is flagged as
not comparable; relation matching remains at typed ID level. Quest and item
IDs alone cannot establish variants, quantities, access, or current rewards.

Raw progression JSON maps `reward` to fixed and `choice` to choice, ignores
`classIndex` and does not attest equipment status, build or reward-list
completeness. Even empty raw arrays are treated as unknown rather than verified
absence. A normalized equipment_candidates extract must be explicitly prepared
from reviewed candidate definitions; progression cannot substitute for it.
Candidate definitions do not prove current eligibility, journal state, a positive
comparison, or what the equipment page actually renders. No Lua parser is provided.

Report totals are relative to the supplied reference: raw typed ID presence,
evidence-qualified reference matches and, for normalized inputs, mutually
qualified matches. Missing relations are not necessarily absent from the game;
local-only relations are not necessarily invalid. No global completeness claim.
Exit 0 = no detected blocking discrepancy relative to input; 1 = missing
reference records, duplicates, conflicting classification, unknown reference
reward types or evidence gaps; 2 = invalid input. A zero exit is not a release
certification. Unknown raw local fields remain visible even on exit 0.
