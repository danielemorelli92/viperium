# Debug error capture

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-API.md](../../../FOREVER-API.md) at public base `00bf1c8`.
- **Search keys:** Debug error capture

The Camelot 70938 runtime globals list `geterrorhandler`, `seterrorhandler`, and `debugstack`. Build 71139 documents `ADDON_ACTION_BLOCKED` and `ADDON_ACTION_FORBIDDEN`, with source and action strings. The debug build chains the existing error handler, parses only known addon source paths, and records protected-action events only when they identify Viperium. WoW client behavior and interactions with other error-handling addons remain live checks. [Runtime globals][globals] · [Restricted actions API][debug-restrictions].

[debug-restrictions]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/RestrictedActionsDocumentation.lua
[globals]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/GlobalAPI.lua
