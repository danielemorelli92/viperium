//! Tells the addon who is on Discord, from the public widget of the server.

use crate::engine::{Context, Feature, Method, Outcome};
use crate::presence::{read_widget, widget_url};
use crate::Result;

pub struct Discord;

impl Feature for Discord {
    fn name(&self) -> &'static str {
        "discord"
    }

    fn starts_on(&self) -> bool {
        false
    }

    fn run(&mut self, context: &mut Context) -> Result<Outcome> {
        if context.settings.server.is_empty() {
            return Err("Scrivi l'ID del server Discord".into());
        }
        let reply = context.system.request(Method::Get, &widget_url(&context.settings.server)?, None)?;
        let presence = match reply.status {
            200 => read_widget(&reply.text(), context.now)?,
            403 => return Err("Il widget del server è spento: un amministratore può attivarlo da Impostazioni server › Widget".into()),
            404 => return Err("Discord non trova questo server: controlla l'ID".into()),
            429 => return Err("Discord chiede di aspettare: riprovo tra poco".into()),
            status => return Err(format!("Discord non risponde come previsto (codice {status})")),
        };
        let voice: usize = presence.voice.iter().map(|channel| channel.members.len()).sum();
        let text = format!("{}: {} online, {voice} in vocale", presence.server, presence.online);
        context.feed.presence = Some(presence);
        Ok(Outcome { text, again: 60 })
    }

    fn stop(&mut self, context: &mut Context) {
        context.feed.presence = None;
    }
}
