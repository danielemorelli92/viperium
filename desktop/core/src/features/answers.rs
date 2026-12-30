//! Reads the answers given with a reaction under the published events, with
//! the bot of the guild. The members confirm them in the game.

use crate::engine::{Context, Feature, Method, Outcome, Secret};
use crate::events::{read_answers, Message, ANSWERS};
use crate::feed;
use crate::Result;
use std::collections::BTreeMap;

pub const NAME: &str = "answers";

pub struct Answers;

impl Feature for Answers {
    fn name(&self) -> &'static str {
        NAME
    }

    fn starts_on(&self) -> bool {
        false
    }

    fn run(&mut self, context: &mut Context) -> Result<Outcome> {
        let bot = context.system.secret(Secret::Bot).ok_or("Incolla il token del bot")?;
        if !context.chosen("publish") {
            return Err("Attiva anche la pubblicazione degli eventi".into());
        }
        let token = format!("Bot {bot}");
        let mut events = BTreeMap::new();
        let mut count = 0;
        for (key, message) in &mut context.memory.published.messages {
            let mut reactions = Vec::new();
            let mut found = true;
            for (emoji, state) in ANSWERS {
                if !message.answers {
                    let url = format!("{}/@me", reaction(message, emoji));
                    found = check(context.system.request(Method::Put, &url, Some(&token))?.status)?;
                }
                if found {
                    let url = format!("{}?limit=100", reaction(message, emoji));
                    let reply = context.system.request(Method::Get, &url, Some(&token))?;
                    found = check(reply.status)?;
                    reactions.push((state, reply.text()));
                }
                if !found {
                    break;
                }
            }
            if found {
                message.answers = true;
                let answers = read_answers(&reactions)?;
                count += answers.len();
                events.insert(key.clone(), answers);
            }
        }
        context.feed.answers = Some(feed::Answers { at: context.now, events });
        let text = match count {
            0 => "Nessuna risposta per ora".into(),
            1 => "1 risposta raccolta".into(),
            _ => format!("{count} risposte raccolte"),
        };
        Ok(Outcome { text, again: 120 })
    }

    fn stop(&mut self, context: &mut Context) {
        context.feed.answers = None;
    }
}

fn reaction(message: &Message, emoji: &str) -> String {
    let emoji: String = emoji.bytes().map(|byte| format!("%{byte:02X}")).collect();
    format!("https://discord.com/api/v10/channels/{}/messages/{}/reactions/{emoji}", message.channel, message.id)
}

/// Whether the message is still there.
fn check(status: u16) -> Result<bool> {
    match status {
        200..=299 => Ok(true),
        404 => Ok(false),
        401 => Err("Discord non riconosce il token del bot".into()),
        403 => Err("Il bot non può leggere il canale: servono Vedere il canale, Cronologia messaggi e Aggiungi reazioni".into()),
        429 => Err("Discord chiede di aspettare: riprovo tra poco".into()),
        status => Err(format!("Discord non risponde come previsto (codice {status})")),
    }
}
