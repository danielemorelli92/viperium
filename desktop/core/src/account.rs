//! The access with Discord: it tells who the player is on the server of the
//! guild. OAuth2 with PKCE, so that no secret is in the app or in its source.

use crate::names::clean;
use crate::Result;
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use base64::Engine;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

/// The public identifier of the app on discord.com/developers. Without it the
/// access is not offered.
pub const CLIENT: &str = if cfg!(test) { "123456789012345678" } else { "1587183718353604791" };
/// The addresses registered there: the second one serves when another program
/// holds the port of the first.
pub const PORTS: [u16; 2] = [47631, 47632];
const PATH: &str = "/discord";
/// The name of the player and their membership of a server, nothing else.
const SCOPES: &str = "identify%20guilds.members.read";
pub const TOKEN_URL: &str = "https://discord.com/api/v10/oauth2/token";
pub const REVOKE_URL: &str = "https://discord.com/api/v10/oauth2/token/revoke";

/// One access in progress: the browser must come back with the same state.
#[derive(Clone, Debug)]
pub struct Attempt {
    port: u16,
    state: String,
    verifier: String,
}

/// What Discord gave through the browser, ready to become a token.
#[derive(Clone, Debug, PartialEq)]
pub struct Grant {
    pub code: String,
    pub verifier: String,
    pub redirect: String,
}

/// What a request to the local address means.
#[derive(Clone, Debug, PartialEq)]
pub enum Callback {
    Accepted(Grant),
    /// The user said no on the page of Discord.
    Refused,
    /// Not the answer to this attempt.
    Other,
}

fn random() -> Result<String> {
    let mut bytes = [0u8; 32];
    getrandom::fill(&mut bytes).map_err(|_| "Il PC non genera numeri casuali")?;
    Ok(URL_SAFE_NO_PAD.encode(bytes))
}

impl Attempt {
    pub fn new(port: u16) -> Result<Attempt> {
        Ok(Attempt { port, state: random()?, verifier: random()? })
    }

    fn redirect(&self) -> String {
        format!("http://127.0.0.1:{}{PATH}", self.port)
    }

    /// The page of Discord to open in the browser.
    pub fn address(&self) -> String {
        let challenge = URL_SAFE_NO_PAD.encode(Sha256::digest(&self.verifier));
        let redirect = self.redirect().replace(':', "%3A").replace('/', "%2F");
        format!(
            "https://discord.com/oauth2/authorize?response_type=code&client_id={CLIENT}&scope={SCOPES}&state={}&redirect_uri={redirect}&code_challenge={challenge}&code_challenge_method=S256",
            self.state
        )
    }

    /// Reads the first line of a request made to the local address.
    pub fn callback(&self, line: &str) -> Callback {
        let target = line.strip_prefix("GET ").and_then(|rest| rest.split(' ').next());
        let Some((PATH, query)) = target.and_then(|target| target.split_once('?')) else { return Callback::Other };
        let value = |name: &str| query.split('&').filter_map(|pair| pair.split_once('=')).find(|(key, _)| *key == name).map(|(_, value)| value);
        if value("state") != Some(self.state.as_str()) {
            return Callback::Other;
        }
        let plain = |code: &&str| (1..=512).contains(&code.len()) && code.bytes().all(|b| b.is_ascii_alphanumeric() || b"._-~".contains(&b));
        match value("code").filter(plain) {
            Some(code) => Callback::Accepted(Grant { code: code.into(), verifier: self.verifier.clone(), redirect: self.redirect() }),
            None => Callback::Refused,
        }
    }
}

/// Kept in the Windows Credential Manager, as text.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Token {
    pub access: String,
    pub refresh: String,
    /// In Unix seconds.
    pub expires: u64,
}

pub fn read_token(body: &str, now: u64) -> Result<Token> {
    #[derive(Deserialize)]
    struct Reply {
        access_token: String,
        refresh_token: String,
        expires_in: u64,
    }
    let reply: Reply = serde_json::from_str(body).map_err(|_| "Risposta di Discord non leggibile")?;
    Ok(Token { access: reply.access_token, refresh: reply.refresh_token, expires: now + reply.expires_in })
}

/// Who the player is, kept between two starts of the app.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Account {
    /// When the name last changed, in Unix seconds.
    pub changed: u64,
    /// The name on the server of the guild; empty outside it or after leaving.
    pub name: String,
}

/// The names that the public list may show for this member, the likeliest first.
pub fn read_names(body: &str) -> Result<Vec<String>> {
    #[derive(Deserialize)]
    struct Member {
        nick: Option<String>,
        user: User,
    }
    #[derive(Deserialize)]
    struct User {
        username: String,
        global_name: Option<String>,
    }
    let member: Member = serde_json::from_str(body).map_err(|_| "Risposta di Discord non leggibile")?;
    let mut names: Vec<String> = Vec::new();
    for name in [member.nick, member.user.global_name, Some(member.user.username)].into_iter().flatten() {
        if let Some(name) = clean(&name).filter(|name| !names.contains(name)) {
            names.push(name);
        }
    }
    if names.is_empty() {
        return Err("Il tuo nome su Discord ha solo simboli che il gioco non mostra".into());
    }
    Ok(names)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_browser_must_answer_this_attempt() {
        let attempt = Attempt::new(PORTS[0]).unwrap();
        let address = attempt.address();
        assert!(address.contains("redirect_uri=http%3A%2F%2F127.0.0.1%3A47631%2Fdiscord&"), "{address}");
        assert!(!address.contains(&attempt.verifier));
        let line = |query: String| format!("GET /discord?{query} HTTP/1.1");
        let grant = Grant { code: "abC.1-2".into(), verifier: attempt.verifier.clone(), redirect: "http://127.0.0.1:47631/discord".into() };
        assert_eq!(attempt.callback(&line(format!("code=abC.1-2&state={}", attempt.state))), Callback::Accepted(grant));
        assert_eq!(attempt.callback(&line(format!("error=access_denied&state={}", attempt.state))), Callback::Refused);
        for other in [
            line("code=abc&state=altro".into()),
            line("code=abc".into()),
            "GET /favicon.ico HTTP/1.1".into(),
            format!("POST /discord?code=a&state={} HTTP/1.1", attempt.state),
            String::new(),
        ] {
            assert_eq!(attempt.callback(&other), Callback::Other, "{other}");
        }
        assert_ne!(Attempt::new(PORTS[0]).unwrap().state, attempt.state);
    }

    #[test]
    fn the_challenge_follows_rfc_7636() {
        let attempt = Attempt { port: 1, state: "s".into(), verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk".into() };
        assert!(attempt.address().contains("code_challenge=E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM&"));
    }

    #[test]
    fn the_name_on_the_server_comes_first() {
        let names = |nick: &str, global: &str| {
            read_names(&format!(r#"{{"nick":{nick},"roles":[],"user":{{"id":"1","username":"alba.x","global_name":{global}}}}}"#)).unwrap()
        };
        assert_eq!(names(r#""Alba 🐍""#, r#""Alba R""#), ["Alba", "Alba R", "alba.x"]);
        assert_eq!(names("null", "null"), ["alba.x"]);
        assert_eq!(names(r#""🐍""#, r#""alba.x""#), ["alba.x"]);
        assert!(read_names("{}").is_err());
    }
}
