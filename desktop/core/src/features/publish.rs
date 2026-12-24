//! Publishes the events of the guild calendar in a Discord channel, through
//! the webhook of that channel. One officer of the guild turns it on.

use crate::engine::{Context, Feature, Method, Outcome, Secret};
use crate::events::{self, Message, Step};
use crate::Result;

pub struct Publish;

impl Feature for Publish {
    fn name(&self) -> &'static str {
        "publish"
    }

    fn starts_on(&self) -> bool {
        false
    }

    fn run(&mut self, context: &mut Context) -> Result<Outcome> {
        let webhook = context.system.secret(Secret::Webhook).ok_or("Incolla l'indirizzo del webhook")?;
        let published = &mut context.memory.published;
        published.forget_past(context.now);
        // The answers count only with the bot that reads them.
        let answers = context.settings.features.get(super::answers::NAME) == Some(&true)
            && context.system.secret(Secret::Bot).is_some();
        for step in events::plan(&context.calendar.events, published, context.now, answers) {
            match step {
                Step::Send { key, text, until } => {
                    let method = Method::Post(events::body(&text));
                    let reply = context.system.request(method, &format!("{webhook}?wait=true"), None)?;
                    check(reply.status)?;
                    let (id, channel) = events::sent(&reply.text())?;
                    published.messages.insert(key, Message { id, channel, text, until, answers: false });
                }
                Step::Edit { key, id, text } => {
                    let method = Method::Patch(events::body(&text));
                    let reply = context.system.request(method, &format!("{webhook}/messages/{id}"), None)?;
                    // A message deleted by hand stays deleted.
                    if reply.status != 404 {
                        check(reply.status)?;
                    }
                    if let Some(message) = published.messages.get_mut(&key) {
                        message.text = text;
                    }
                }
            }
        }
        let text = match (context.calendar.at, published.messages.len()) {
            (0, _) => "Aspetto il calendario: entra in gioco, poi esci o scrivi /reload".into(),
            (_, 0) => "Nessun evento in programma da pubblicare".into(),
            (_, 1) => "1 evento pubblicato".into(),
            (_, count) => format!("{count} eventi pubblicati"),
        };
        Ok(Outcome { text, again: 30 })
    }
}

fn check(status: u16) -> Result<()> {
    match status {
        200..=299 => Ok(()),
        401 | 404 => Err("Il webhook non esiste più: creane uno nuovo nel canale Discord".into()),
        429 => Err("Discord chiede di aspettare: riprovo tra poco".into()),
        _ => Err(format!("Discord non accetta il messaggio (codice {status})")),
    }
}
