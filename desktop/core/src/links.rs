//! The invites to the guild's Discord server and Telegram group. The addon
//! saves only the part after the site, so the app can never open another one.

use crate::lua::Value;
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Channel {
    Discord,
    Telegram,
}

const CHANNELS: [Channel; 2] = [Channel::Discord, Channel::Telegram];

/// What the administrator saved in the game: when, and the invite. An empty
/// invite removes the button.
pub type Saved = BTreeMap<Channel, (u64, String)>;

impl Channel {
    fn key(self) -> &'static str {
        match self {
            Channel::Discord => "D",
            Channel::Telegram => "T",
        }
    }

    /// The same invites are in `Viperium/GuildLinks.lua`.
    fn default(self) -> &'static str {
        match self {
            Channel::Discord => "VX5sS44C2j",
            Channel::Telegram => "+sgcT0CkV62EwMjNk",
        }
    }

    fn site(self) -> &'static str {
        match self {
            Channel::Discord => "https://discord.gg/",
            Channel::Telegram => "https://t.me/",
        }
    }

    /// The rules of the addon (`Links.valid`).
    fn accepts(self, code: &str) -> bool {
        let plain = |text: &str, others: &[u8]| text.bytes().all(|b| b.is_ascii_alphanumeric() || others.contains(&b));
        let first = code.as_bytes().first().copied().unwrap_or_default();
        match (self, code.strip_prefix('+')) {
            (Channel::Discord, _) => (2..=64).contains(&code.len()) && first.is_ascii_alphanumeric() && plain(code, b"-"),
            (Channel::Telegram, Some(invite)) => (11..=64).contains(&code.len()) && plain(invite, b"_-"),
            (Channel::Telegram, None) => (5..=32).contains(&code.len()) && first.is_ascii_alphabetic() && plain(code, b"_"),
        }
    }
}

/// Reads the invites that the addon saved. A damaged one counts as never saved.
pub fn read(value: &Value) -> Saved {
    let row = |channel: Channel| {
        let row = value.get(channel.key())?;
        let (at, code) = (row.get("at")?.integer()?, row.get("code")?.text()?);
        (code.is_empty() || channel.accepts(code)).then(|| (channel, (at, code.to_string())))
    };
    CHANNELS.into_iter().filter_map(row).collect()
}

/// Several game accounts may have saved an invite: the newest one wins.
pub fn merge(all: &mut Saved, other: Saved) {
    for (channel, row) in other {
        if all.get(&channel).is_none_or(|(at, _)| *at < row.0) {
            all.insert(channel, row);
        }
    }
}

/// The addresses to open. A removed invite is absent.
pub fn addresses(saved: &Saved) -> BTreeMap<Channel, String> {
    let address = |channel: Channel| {
        let code = saved.get(&channel).map_or(channel.default(), |(_, code)| code);
        (!code.is_empty()).then(|| (channel, format!("{}{code}", channel.site())))
    };
    CHANNELS.into_iter().filter_map(address).collect()
}

/// The same invite for the Discord program, which joins the server without the
/// browser. Telegram's site already offers its own program.
pub fn in_program(address: &str) -> Option<String> {
    let invite = address.strip_prefix("https://").filter(|_| address.starts_with(Channel::Discord.site()))?;
    Some(format!("discord://{invite}"))
}

/// The program in a command that Windows keeps for a kind of address, such as
/// `"C:\Discord.exe" --url -- "%1"`.
pub fn program(command: &str) -> Option<&str> {
    let command = command.trim();
    let program = match command.strip_prefix('"') {
        Some(rest) => rest.split('"').next(),
        None => command.split(' ').next(),
    };
    program.filter(|program| !program.is_empty())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::lua::global;

    fn saved(text: &str) -> Saved {
        read(&global(format!("Links = {text}").as_bytes(), "Links").unwrap().unwrap())
    }

    #[test]
    fn starts_from_the_invites_of_the_addon() {
        let addon = include_str!("../../../Viperium/GuildLinks.lua");
        for channel in CHANNELS {
            assert!(channel.accepts(channel.default()));
            assert!(addon.contains(&format!("{} = \"{}\"", channel.key(), channel.default())));
            assert!(addon.contains(channel.site()));
        }
        assert_eq!(addresses(&Saved::new())[&Channel::Discord], "https://discord.gg/VX5sS44C2j");
        assert_eq!(addresses(&Saved::new())[&Channel::Telegram], "https://t.me/+sgcT0CkV62EwMjNk");
    }

    #[test]
    fn follows_the_invites_changed_in_the_game() {
        let mut all = saved(r#"{ ["D"] = { ["at"] = 9, ["code"] = "nuovo" }, ["T"] = { ["at"] = 5, ["code"] = "gruppo" } }"#);
        merge(&mut all, saved(r#"{ ["D"] = { ["at"] = 7, ["code"] = "vecchio" }, ["T"] = { ["at"] = 6, ["code"] = "" } }"#));
        let links = addresses(&all);
        assert_eq!(links[&Channel::Discord], "https://discord.gg/nuovo");
        assert_eq!(links.get(&Channel::Telegram), None);
    }

    #[test]
    fn opens_the_invite_in_the_discord_program() {
        let links = addresses(&Saved::new());
        assert_eq!(in_program(&links[&Channel::Discord]).unwrap(), "discord://discord.gg/VX5sS44C2j");
        assert_eq!(in_program(&links[&Channel::Telegram]), None);
    }

    #[test]
    fn finds_the_program_in_the_command_of_windows() {
        let quoted = r#""C:\Users\Nome Cognome\Discord\app-1.0\Discord.exe" --url -- "%1""#;
        assert_eq!(program(quoted), Some(r"C:\Users\Nome Cognome\Discord\app-1.0\Discord.exe"));
        assert_eq!(program(r"C:\Discord.exe --url"), Some(r"C:\Discord.exe"));
        assert_eq!(program(" "), None);
    }

    #[test]
    fn never_leaves_the_two_sites() {
        for code in ["../x", "a/b", "a?b", "a b", "@evil.com", "-a", "a", "a%2F", "\u{e8}\u{e8}"] {
            assert!(!Channel::Discord.accepts(code), "{code}");
            let row = format!(r#"{{ ["D"] = {{ ["at"] = 9, ["code"] = "{code}" }} }}"#);
            assert_eq!(addresses(&saved(&row))[&Channel::Discord], "https://discord.gg/VX5sS44C2j");
        }
        for code in ["+abc", "nome/12", "1nome", "abcd", "+AbCdEf/123456"] {
            assert!(!Channel::Telegram.accepts(code), "{code}");
        }
        assert!(Channel::Telegram.accepts("nome_gruppo"));
        assert!(!Channel::Discord.accepts(&"a".repeat(65)));
    }
}
