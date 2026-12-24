//! Tells the addon who is on Discord, from the public widget of the server.

use crate::engine::{Context, Feature, Method, Outcome};
use crate::presence::{read_widget, widget_url};
use crate::Result;

pub struct Discord {
    /// The server of the guild when the build knows it.
    pub server: String,
}

impl Feature for Discord {
    fn name(&self) -> &'static str {
        "discord"
    }

    fn starts_on(&self) -> bool {
        !self.server.is_empty()
    }

    fn run(&mut self, context: &mut Context) -> Result<Outcome> {
        let server = if self.server.is_empty() { &context.settings.server } else { &self.server };
        if server.is_empty() {
            return Err("Scrivi l'ID del server Discord".into());
        }
        let reply = context.system.request(Method::Get, &widget_url(server)?, None)?;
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
