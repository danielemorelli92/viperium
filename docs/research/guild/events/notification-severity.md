# Calendar notifications: identity and severity

- **Scope/build:** WoW Forever 1.60.1.71427 or earlier; follow individual source revisions.
- **Evidence:** Identity fixture passed locally; new severity behavior not tested
- **Provenance:** December 2026 Viperium research synthesis. [Historical calendar and invitation API](../../engineering/api/calendar-and-party-invitations.md)
- **Search keys:** NOT-02 NOT-03 notifiche calendario pinned toast combat replay noticeCalendarStart

Deduplicate by event identity and boundary, not title. Offline fixture passed two homonymous events plus reload/replay. Separate importance, immediate actionable urgency, presentation/pin and preferences. Starting an event is important, not inherently urgent; defer presentation in combat and avoid expired actions on resume. The studied producer did not expose explicit urgency. Candidate test path Calendar:tick/remind → Notifications.eventBoundary → Core:notify → UI:notify; verify ordinary temporary display with eventPersistent=false, plus defer/deliver. Do not claim a new runtime producer or proof from a proposed fixture.
