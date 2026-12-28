//! Tells the addon who the player is on Discord, after the access from the
//! window. It has no switch: "Scollega" stops it.

use crate::account::{self, Account as Known, Grant, Token, CLIENT};
use crate::engine::{Context, Feature, Method, Outcome, Secret};
use crate::feed::Me;
use crate::presence::{valid_id, Presence};
use crate::Result;

pub const NAME: &str = "account";
/// A name changed on Discord arrives within this time.
const AGAIN: u64 = 1800;
/// A token is renewed when it has less than this left.
const MARGIN: u64 = 86_400;
const EXPIRED: &str = "L'accesso a Discord è scaduto: accedi di nuovo";

#[derive(Default)]
pub struct Account {
    /// The server of the guild when the build knows it.
    pub server: String,
    /// What the browser brought, used once.
    pub grant: Option<Grant>,
}

fn save(context: &Context, token: &Token) -> Result<()> {
    let text = serde_json::to_string(token).map_err(|e| e.to_string())?;
    context.system.set_secret(Secret::Account, &text)
}

/// Asks Discord for a token. `None` when Discord refuses what was given.
fn ask(context: &Context, mut fields: Vec<(&'static str, String)>) -> Result<Option<Token>> {
    fields.push(("client_id", CLIENT.into()));
    let reply = context.system.request(Method::Form(fields), account::TOKEN_URL, None)?;
    match reply.status {
        200 => account::read_token(&reply.text(), context.now).map(Some),
        400 | 401 => Ok(None),
        status => Err(format!("Discord non risponde come previsto (codice {status})")),
    }
}

fn renew(context: &Context, token: &Token) -> Result<Option<Token>> {
    let fields = vec![("grant_type", "refresh_token".into()), ("refresh_token", token.refresh.clone())];
    let fresh = ask(context, fields)?;
    match &fresh {
        // The old one no longer works: the new one is saved before anything else.
        Some(token) => save(context, token)?,
        None => context.system.set_secret(Secret::Account, "")?,
    }
    Ok(fresh)
}

/// The name that the public list shows, when the player is in it. Otherwise the
/// one already told, or the likeliest.
fn choose(names: Vec<String>, presence: Option<&Presence>, known: &str) -> String {
    let listed = |name: &&String| presence.is_some_and(|list| list.voice.iter().flat_map(|channel| &channel.members).chain(&list.others).any(|other| other == *name));
    let index = names
        .iter()
        .position(|name| listed(&name))
        .or_else(|| names.iter().position(|name| name == known))
        .unwrap_or(0);
    names.into_iter().nth(index).unwrap_or_default()
}

/// Keeps the name and gives it to the addon.
fn tell(context: &mut Context, name: String) {
    let known = context.memory.account.as_ref();
    if known.is_none_or(|known| known.name != name) {
        // Later than the previous one also when the clock went back.
        let changed = context.now.max(context.feed.me.as_ref().map_or(0, |me| me.at + 1));
        context.memory.account = Some(Known { changed, name });
    }
    context.feed.me = context.memory.account.as_ref().map(|known| Me { at: known.changed, name: known.name.clone() });
}

impl Feature for Account {
    fn name(&self) -> &'static str {
        NAME
    }

    fn starts_on(&self) -> bool {
        true
    }

    fn run(&mut self, context: &mut Context) -> Result<Outcome> {
        let done = |text: &str| Ok(Outcome { text: text.into(), again: AGAIN });
        if let Some(grant) = self.grant.take() {
            let fields = vec![
                ("grant_type", "authorization_code".into()),
                ("code", grant.code),
                ("code_verifier", grant.verifier),
                ("redirect_uri", grant.redirect),
            ];
            let token = ask(context, fields)?.ok_or("Discord non ha accettato l'accesso: riprova")?;
            save(context, &token)?;
            // Another player may have come: the name in the game stays until the new one is read.
            context.memory.account = None;
        }
        let saved = context.system.secret(Secret::Account).and_then(|text| serde_json::from_str::<Token>(&text).ok());
        let Some(mut token) = saved else { return done("") };
        let server = if self.server.is_empty() { &context.settings.server } else { &self.server };
        if !valid_id(server) {
            return done("");
        }
        let address = format!("https://discord.com/api/v10/users/@me/guilds/{server}/member");
        let mut renewed = false;
        if token.expires < context.now + MARGIN {
            let Some(fresh) = renew(context, &token)? else { return done(EXPIRED) };
            (token, renewed) = (fresh, true);
        }
        let mut reply = context.system.request(Method::Get, &address, Some(&format!("Bearer {}", token.access)))?;
        if reply.status == 401 && !renewed {
            let Some(fresh) = renew(context, &token)? else { return done(EXPIRED) };
            reply = context.system.request(Method::Get, &address, Some(&format!("Bearer {}", fresh.access)))?;
        }
        match reply.status {
            200 => {
                let names = account::read_names(&reply.text())?;
                let known = context.memory.account.as_ref().map_or("", |known| known.name.as_str());
                let name = choose(names, context.feed.presence.as_ref(), known);
                tell(context, name);
                done("Collegato")
            }
            404 => {
                tell(context, String::new());
                done("Non sei nel server della gilda")
            }
            401 => {
                context.system.set_secret(Secret::Account, "")?;
                done(EXPIRED)
            }
            status => Err(format!("Discord non risponde come previsto (codice {status})")),
        }
    }

    /// "Scollega": Discord forgets the access and the game forgets the name.
    fn stop(&mut self, context: &mut Context) {
        let saved = context.system.secret(Secret::Account).and_then(|text| serde_json::from_str::<Token>(&text).ok());
        if let Some(token) = saved {
            let fields = vec![("token", token.refresh), ("token_type_hint", "refresh_token".into()), ("client_id", CLIENT.into())];
            // Without network the token is forgotten here all the same.
            let _ = context.system.request(Method::Form(fields), account::REVOKE_URL, None);
        }
        tell(context, String::new());
    }
}
