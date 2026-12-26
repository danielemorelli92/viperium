//! Warns on the PC before an event of the guild calendar starts.

use crate::engine::{Context, Feature, Outcome};
use crate::{reminders, Result};

pub struct Reminders;

impl Feature for Reminders {
    fn name(&self) -> &'static str {
        "reminders"
    }

    fn starts_on(&self) -> bool {
        false
    }

    fn run(&mut self, context: &mut Context) -> Result<Outcome> {
        let settings = context.settings;
        let events = &context.calendar.events;
        let announced = &mut context.memory.announced;
        for event in reminders::due(events, announced, context.now, settings.lead, settings.only_mine) {
            let minutes = (event.start - context.now).div_ceil(60);
            let place = if event.location.is_empty() { String::new() } else { format!(" · {}", event.location) };
            context.system.notify(&event.title, &format!("Inizia tra {minutes} min{place}"));
        }
        let next = events.iter().find(|event| event.start > context.now && !event.cancelled);
        let text = match next {
            Some(event) => format!("Prossimo evento: {}", event.title),
            None => "Nessun evento in programma nel calendario".into(),
        };
        Ok(Outcome { text, again: 20 })
    }
}
