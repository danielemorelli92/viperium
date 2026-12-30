//! Which events deserve a notice on the PC now.

use crate::events::Event;
use std::collections::BTreeMap;

/// Events already announced: the key with the start it was announced for, so a
/// moved event is announced again.
pub type Announced = BTreeMap<String, u64>;

pub fn due<'a>(
    events: &'a [Event],
    announced: &mut Announced,
    now: u64,
    lead_minutes: u64,
    only_mine: bool,
) -> Vec<&'a Event> {
    announced.retain(|_, start| *start + 86_400 > now);
    let mut rows = Vec::new();
    for event in events {
        let coming = matches!(event.mine.as_deref(), Some("C" | "U" | "R"));
        let refused = event.mine.as_deref() == Some("N");
        if event.cancelled
            || refused
            || (only_mine && !coming)
            || event.start <= now
            || event.start > now + lead_minutes * 60
            || announced.get(&event.key) == Some(&event.start)
        {
            continue;
        }
        announced.insert(event.key.clone(), event.start);
        rows.push(event);
    }
    rows
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::events::tests::event;

    #[test]
    fn announces_each_start_once_and_respects_the_answer() {
        let now = 100_000;
        let mut mine = event("mine", now + 1200);
        mine.mine = Some("C".into());
        let mut refused = event("refused", now + 1200);
        refused.mine = Some("N".into());
        let mut cancelled = mine.clone();
        cancelled.key = "cancelled".into();
        cancelled.cancelled = true;
        let open = event("open", now + 1200);
        let late = event("late", now + 7200);
        let mut events = vec![mine, refused, cancelled, open, late];
        let mut announced = Announced::new();
        let keys = |rows: Vec<&Event>| rows.iter().map(|e| e.key.clone()).collect::<Vec<_>>();
        assert_eq!(keys(due(&events, &mut announced, now, 30, true)), ["mine"]);
        assert!(due(&events, &mut announced, now, 30, true).is_empty());
        assert_eq!(keys(due(&events, &mut announced, now, 30, false)), ["open"]);
        events[0].start += 300;
        assert_eq!(keys(due(&events, &mut announced, now, 30, true)), ["mine"]);
        assert!(due(&events, &mut announced, now + 200_000, 30, false).is_empty());
        assert!(announced.is_empty());
    }
}
