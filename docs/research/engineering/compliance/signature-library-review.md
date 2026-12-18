# Signature verifier research: U05-R

- **Scope/build:** WoW Forever 1.60.1.71346; historical December 2026 hotfixes.
- **Evidence:** Historical negative source review; no port, benchmark or selection
- **Provenance:** December 2026 Viperium research synthesis. [CCryptoLib release](https://github.com/migeyel/ccryptolib/releases/tag/v1.3.1) · [Lua crypto reference](https://github.com/finitelabs/lua-crypto)
- **Search keys:** Ed25519 Lua 5.1 CCryptoLib v1.3.1 RSA SHA256 2–3ms pure Lua coroutine

CCryptoLib 1.3.1 (MIT) had Ed25519 verification but depends on ComputerCraft facilities, bit32 and loading support; neither standard Lua 5.1 packaging nor cooperative slice timing was shown. A synchronous routine inside a coroutine is not automatically preemptible. Pure-lua-5.1-crypto lacked an implemented candidate when reviewed; Luazen and Monocypher wrappers use native code. No maintained pure Lua 5.1 complete RSA/SHA-256 verifier was qualified. Do not implement custom primitives just to reduce package size. The historical 2–3 ms slice was a project budget, not a Blizzard limit or selection decision.
