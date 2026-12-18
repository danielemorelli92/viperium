# WoWState 1.1.3: historical Forever API comparison

- **Scope/build:** WoW Forever exports 70790 and 71139; compared with Viperium 2.14.1.
- **Evidence:** Historical static review; no in-game retest.
- **Provenance:** Historical Viperium audit, cross-checked against the [pinned WoWState source](https://github.com/briansunter/wow-state/blob/ac65849a2102b961ab35b7ef0153be1a77ac6dfb/WoWState/WoWState.lua#L1529) and the [1.1.3 release record](https://www.curseforge.com/wow/addons/wowstate/files/10103702).

The pinned WoWState source maps the second return of `GetPVPLifetimeStats` to dishonorable kills. The historical comparison reports that on the examined Forever API it represents the highest rank. It also reports a mismatch in how the comparison addon labels the `UnitResistance` tuple. Do not copy positional fallbacks between game flavors without verifying the native signature for the target build. Lifetime PvP counters are not evidence of Honor earned in an individual match.

The Viperium-side audit also found a case in which an incomplete read could consume a scheduled refresh. A confirmed empty observation is not the same as partial or unavailable data; preserve that distinction when evaluating retries or cache updates. This is a historical finding, not a claim about a newer runtime or the current game client.
