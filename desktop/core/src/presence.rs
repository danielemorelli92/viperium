//! Who is on Discord, from the public widget of the server.

use crate::names::clean;
use crate::Result;
use serde::{Deserialize, Serialize};

const MOST_CHANNELS: usize = 20;
const MOST_NAMES: usize = 60;

#[derive(Clone, Debug, Default, PartialEq, Serialize)]
pub struct Presence {
    /// When Discord answered, in Unix seconds.
    pub at: u64,
    pub server: String,
    pub online: u32,
    pub voice: Vec<Channel>,
    /// Online members outside the voice channels.
    pub others: Vec<String>,
}

#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Channel {
    pub name: String,
    pub members: Vec<String>,
}

#[derive(Deserialize)]
struct Widget {
    name: String,
    #[serde(default)]
    channels: Vec<WidgetChannel>,
    #[serde(default)]
    members: Vec<WidgetMember>,
    #[serde(default)]
    presence_count: u32,
}

#[derive(Deserialize)]
struct WidgetChannel {
    id: String,
    name: String,
    #[serde(default)]
    position: i64,
}

#[derive(Deserialize)]
struct WidgetMember {
    username: String,
    nick: Option<String>,
    channel_id: Option<String>,
}

/// A Discord identifier: only digits, so it is safe inside an address.
pub fn valid_id(id: &str) -> bool {
    (15..=21).contains(&id.len()) && id.bytes().all(|b| b.is_ascii_digit())
}

pub fn widget_url(server: &str) -> Result<String> {
    if !valid_id(server) {
        return Err("L'ID del server Discord è un numero di 17-20 cifre".into());
    }
    Ok(format!("https://discord.com/api/v10/guilds/{server}/widget.json"))
}

pub fn read_widget(body: &str, at: u64) -> Result<Presence> {
    let mut widget: Widget =
        serde_json::from_str(body).map_err(|e| format!("Risposta di Discord non leggibile: {e}"))?;
    widget.channels.sort_by_key(|channel| channel.position);
    let mut room = MOST_NAMES;
    let mut names = |members: Vec<&WidgetMember>| {
        let mut names: Vec<String> = members
            .into_iter()
            .filter_map(|m| clean(m.nick.as_deref().unwrap_or(&m.username)))
            .collect();
        names.sort_by_key(|name| name.to_lowercase());
        names.truncate(room);
        room -= names.len();
        names
    };
    let mut voice = Vec::new();
    for channel in &widget.channels {
        let inside: Vec<_> = widget
            .members
            .iter()
            .filter(|m| m.channel_id.as_deref() == Some(channel.id.as_str()))
            .collect();
        if inside.is_empty() || voice.len() == MOST_CHANNELS {
            continue;
        }
        let members = names(inside);
        if !members.is_empty() {
            let name = clean(&channel.name).unwrap_or_else(|| "Canale vocale".into());
            voice.push(Channel { name, members });
        }
    }
    let known: Vec<&str> = widget.channels.iter().map(|c| c.id.as_str()).collect();
    let others = names(
        widget
            .members
            .iter()
            .filter(|m| !m.channel_id.as_deref().is_some_and(|id| known.contains(&id)))
            .collect(),
    );
    Ok(Presence {
        at,
        server: clean(&widget.name).unwrap_or_default(),
        online: widget.presence_count.max(widget.members.len() as u32),
        voice,
        others,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn groups_members_by_voice_channel() {
        let body = r#"{"id":"1","name":"La gilda","instant_invite":null,"presence_count":9,
            "channels":[{"id":"20","name":"Incursione","position":2},{"id":"10","name":"🎤 Generale","position":1},{"id":"30","name":"Vuoto","position":0}],
            "members":[{"id":"0","username":"zoe","status":"online","channel_id":"10","game":{"name":"WoW"}},
              {"id":"1","username":"alba.x","nick":"Alba","status":"idle","channel_id":"10"},
              {"id":"2","username":"bruno","status":"dnd","channel_id":"20"},
              {"id":"3","username":"carla","status":"online"},
              {"id":"4","username":"🐍","status":"online"}]}"#;
        let presence = read_widget(body, 77).unwrap();
        assert_eq!((presence.at, presence.online, presence.server.as_str()), (77, 9, "La gilda"));
        assert_eq!(presence.voice[0], Channel { name: "Generale".into(), members: vec!["Alba".into(), "zoe".into()] });
        assert_eq!(presence.voice[1].members, ["bruno"]);
        assert_eq!(presence.voice.len(), 2);
        assert_eq!(presence.others, ["carla"]);
        assert!(read_widget("<html>", 1).is_err());
    }

    #[test]
    fn limits_names_and_refuses_odd_identifiers() {
        let members: Vec<_> = (0..100)
            .map(|i| format!(r#"{{"id":"{i}","username":"utente{i}"}}"#))
            .collect();
        let body = format!(r#"{{"id":"1","name":"G","members":[{}]}}"#, members.join(","));
        let presence = read_widget(&body, 1).unwrap();
        assert_eq!((presence.others.len(), presence.online), (MOST_NAMES, 100));
        assert!(widget_url("123456789012345678").is_ok());
        for id in ["", "123", "12345678901234567/", "../12345678901234"] {
            assert!(widget_url(id).is_err(), "{id}");
        }
    }
}
