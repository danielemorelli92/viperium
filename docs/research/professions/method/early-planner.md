# Early profession planner and deterministic fixtures

- **Scope/build:** Research 02, dated 2026-12-09; pre-alpha baseline 2.14.1, mixed external builds 69876–71309.
- **Evidence:** Historical; report describes the checks performed, without upgrading them to native proof.
- **Provenance:** Viperium Research 02, RESEARCH_MAP.md.
- **Search keys:** Early profession planner and deterministic fixtures

## Profession planning guide and deterministic fixture examples

Model `p(skill,recipe)` as a probability or unknown, not as the old hard-coded weight 46/28/10. Profs and Craftinator use a common linear decay assumption between yellow and grey; use only as explicit prior if validated, not as official server truth. At an eligible skill with `p>0`, one point has expected `1/p` attempts. For a route across skills, sum expected attempts at each distinct skill; multiple-skillup recipes and variable yields require distinct transitions, not a division that skips the cap. A recipe with p=0/unknown cannot be treated as guaranteed. Risk-buffer via discrete distribution or bounded conservative quantiles; do not state a guarantee from an expectation. Recompute from observed outcomes at each completed step. Avoid huge purchases before a route is confirmed.

A practical solver: first construct recipe availability graph with skill/cap, known/unknown, learning path, level, specialization, faction and source restrictions; choose feasible candidate recipe intervals via bounded DP. Include fixed acquisition cost once, not every craft. Re-cost candidate plans with finite-stock ledger, recursive intermediates with depth/cycle bound, quantity rounding and purchase/farm constraints. The stock-sensitive optimization is a heuristic unless the complete state space is searched; expose route optimality honestly. Do not count projected sale revenue as cash in hand. Currency and time use explicit dimensions or user-selected conversion. For gathering, classify nodes and creatures by source/zone/rank/availability; use observed or properly sourced probabilities, sample size, season/context, and verified coordinates. Use map display through provider abstraction.

Suggested offline fixtures (synthetic values, not Forever facts):

| Fixture | Expected invariant |
|---|---|
| Fixed p=0.5, gain one point | Expected crafts 2. `P(success by n)=1-(1-p)^n`; 5 attempts gives 96.875% at least one success. Never call this guarantee. |
| Fixed p=1 then 0.5 then 0.25 | Expected crafts 1+2+4=7, not 3. Re-evaluate the actual skill after craft. |
| Two steps each consume 6 of item X, own 8 | Total 12, missing 4; don't reuse same stock twice. |
| Intermediate yields 3, need 7 | 3 crafts; 9 produced; remaining 2 reusable if allowed. |
| Price unknown, need 2, own 1 | At least one missing with unknown cost; don't show total exact zero. |
| Learn recipe fee 50, expected later savings 10 per craft, 8 crafts | Net nominal saving 30 before travel/time; fee charged once; choose only if source accessible. |
| Cycle A needs B and B needs A, no stock/vendor alternative | Blocked with cycle explanation, no recursion hang. |
| Ineligible specialization or rank cap | No immediate craft recommendation; next explicit learn/quest/rank step. |
| Duplicate or stale cache after bank close | Preserve last observation with age; cannot claim current available quantity. |
