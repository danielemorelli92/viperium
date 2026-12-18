# Calendar and party invitations

- **Scope/build:** Historical documentation at Viperium 2.14.1; follow the source build noted in the text.
- **Evidence:** Historical; individual observations and client gates are preserved below.
- **Provenance:** [docs/FOREVER-API.md](../../../FOREVER-API.md) at public base `00bf1c8`.
- **Search keys:** Calendar and party invitations

| Capability | Forever 1.60.1.71139 source | Verification and fallback |
|---|---|---|
| Calendar dates and scheduler | `GetServerTime()`, `GetTime()`, and the periodic `C_Timer` ticker. `C_DateAndTime.GetCurrentCalendarTime()` and `C_Calendar` expose the native calendar. [Time API][time] · [Date and time API][calendar-date-api] · [Calendar API][calendar-api] | Source + mock. Viperium uses its own UTC dates and guild records. The native calendar is not mutated. Verify the game server epoch and displayed times on two clients. |
| Assisted invite | `C_PartyInfo.InviteUnit(targetName)` requires a valid target and may open a native confirmation dialog. The Camelot Friends UI uses the same API. Group size, raid state and group leader globals are present in the earlier Camelot runtime dump. [Party API][calendar-party-api] · [Camelot friends UI][calendar-friends] · [Runtime globals][globals] | Source + mock. Require an explicit click, verified online member, confirmed seat and an ordinary party with room. Native delivery is a live gate. The guild roster remains the manual invite path. |
| Playable raid content | Native UI and catalog symbols establish API presence. | No affirmative proof of playable Forever raid content has been recorded for build 71139. The dedicated type stays unavailable. |

[calendar-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/CalendarDocumentation.lua
[calendar-date-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/DateAndTimeDocumentation.lua
[calendar-friends]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_FriendsFrame/Camelot/FriendsFrame.lua
[calendar-party-api]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/PartyInfoDocumentation.lua
[globals]: https://github.com/Ketho/BlizzardInterfaceResources/blob/e230342a476eb4ef484ba7b34adc0da6ecc6acc1/Resources/GlobalAPI.lua
[time]: https://github.com/Gethe/wow-ui-source/blob/d9c22e32cb240afb82bb2ecefbb78ef935333f59/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua
