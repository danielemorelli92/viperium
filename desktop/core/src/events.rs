//! The guild calendar as the addon saves it, its messages on Discord and the
//! answers given there.

use crate::links::{self, Saved};
use crate::lua::{self, Value};
use crate::names::clean;
use crate::Result;
use serde::{Deserialize, Serialize};
use std::collections::{BTreeMap, BTreeSet};

const FORMAT: u64 = 1;
/// Events further away are published when they get closer.
const HORIZON: u64 = 14 * 86_400;
const MOST_MESSAGES: usize = 10;

#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Event {
    pub key: String,
    pub title: String,
    pub kind: String,
    pub start: u64,
    /// Minutes.
    pub duration: u64,
    pub cutoff: u64,
    pub location: String,
    pub description: String,
    pub organizer: String,
    pub seated: u64,
    pub capacity: u64,
    pub cancelled: bool,
    /// The answer of the character that saved the file: C, U, R, N or none.
    pub mine: Option<String>,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize)]
pub struct Export {
    /// When the game saved the file, in Unix seconds.
    pub at: u64,
    pub events: Vec<Event>,
    /// Keys of the events deleted from the guild. Absent before addon 3.6.2.
    pub removed: BTreeSet<String>,
    /// The invites the administrator saved. Absent up to addon 3.10.0.
    pub links: Saved,
}

impl Export {
    /// The first event still to come.
    pub fn next(&self, now: u64) -> Option<&Event> {
        self.events.iter().find(|event| event.start > now && !event.cancelled)
    }
}

/// Reads the calendar from a SavedVariables file. `None` means that this
/// account never saved one.
pub fn read_export(source: &[u8]) -> Result<Option<Export>> {
    let Some(value) = lua::global(source, "ViperiumExport")? else {
        return Ok(None);
    };
    if value.get("format").and_then(Value::integer) != Some(FORMAT) {
        return Ok(None);
    }
    let Some(at) = value.get("at").and_then(Value::integer) else {
        return Ok(None);
    };
    let mut events: Vec<Event> = value
        .get("events")
        .into_iter()
        .flat_map(Value::values)
        .filter_map(read_event)
        .collect();
    events.sort_by(|a, b| (a.start, &a.key).cmp(&(b.start, &b.key)));
    let removed = value
        .get("removed")
        .into_iter()
        .flat_map(Value::values)
        .filter_map(Value::text)
        .map(str::to_string)
        .collect();
    let links = value.get("links").map(links::read).unwrap_or_default();
    Ok(Some(Export { at, events, removed, links }))
}

fn read_event(row: &Value) -> Option<Event> {
    let text = |key: &str| row.get(key).and_then(Value::text).unwrap_or_default().to_string();
    let number = |key: &str| row.get(key).and_then(Value::integer);
    let key = text("key");
    let safe = !key.is_empty()
        && key.len() <= 60
        && key.bytes().all(|b| b.is_ascii_alphanumeric() || matches!(b, b':' | b'-'));
    let title = text("title");
    if !safe || title.is_empty() {
        return None;
    }
    Some(Event {
        key,
        title,
        kind: text("kind"),
        start: number("start")?,
        duration: number("duration")?,
        cutoff: number("cutoff")?,
        location: text("location"),
        description: text("description"),
        organizer: text("organizer"),
        seated: number("seated").unwrap_or(0),
        capacity: number("capacity").unwrap_or(0),
        cancelled: row.get("cancelled") == Some(&Value::Bool(true)),
        mine: row.get("mine").and_then(Value::text).map(str::to_string),
    })
}

/// The calendars of several game accounts as one: the newest copy of each
/// event wins, and one deleted for an account is deleted for all.
pub fn merge(exports: Vec<Export>) -> Export {
    let at = exports.iter().map(|export| export.at).max().unwrap_or(0);
    let mut rows: BTreeMap<String, (u64, Event)> = BTreeMap::new();
    let mut removed = BTreeSet::new();
    let mut links = Saved::new();
    for export in exports {
        links::merge(&mut links, export.links);
        removed.extend(export.removed);
        for mut event in export.events {
            let answered = rows.get(&event.key).and_then(|(_, row)| row.mine.clone());
            match rows.get_mut(&event.key) {
                Some((seen, row)) if *seen >= export.at => {
                    // An answer from another account of the same player counts.
                    row.mine = row.mine.take().or(event.mine);
                }
                _ => {
                    event.mine = event.mine.or(answered);
                    rows.insert(event.key.clone(), (export.at, event));
                }
            }
        }
    }
    let mut events: Vec<Event> =
        rows.into_values().map(|(_, event)| event).filter(|event| !removed.contains(&event.key)).collect();
    events.sort_by(|a, b| (a.start, &a.key).cmp(&(b.start, &b.key)));
    Export { at, events, removed, links }
}

/// What was already sent to Discord, kept by the app between two runs.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct Published {
    pub messages: BTreeMap<String, Message>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Message {
    pub id: String,
    pub channel: String,
    pub text: String,
    /// When the event ends, to forget the message afterwards.
    pub until: u64,
    /// Whether the message already offers the answers.
    #[serde(default)]
    pub answers: bool,
}

#[derive(Clone, Debug, PartialEq)]
pub enum Step {
    Send { key: String, text: String, until: u64 },
    Edit { key: String, id: String, text: String },
}

/// The messages to send or correct now.
pub fn plan(calendar: &Export, published: &Published, now: u64, answers: bool) -> Vec<Step> {
    let mut steps = Vec::new();
    for key in &calendar.removed {
        let Some(sent) = published.messages.get(key) else { continue };
        if let Some(text) = withdrawn(&sent.text, now) {
            steps.push(Step::Edit { key: key.clone(), id: sent.id.clone(), text });
        }
    }
    for event in &calendar.events {
        let until = event.start + event.duration * 60;
        if event.start <= now {
            continue;
        }
        let text = message(event, answers);
        match published.messages.get(&event.key) {
            Some(sent) if sent.text != text => {
                steps.push(Step::Edit { key: event.key.clone(), id: sent.id.clone(), text });
            }
            Some(_) => {}
            None if !event.cancelled && event.start <= now + HORIZON => {
                steps.push(Step::Send { key: event.key.clone(), text, until });
            }
            None => {}
        }
    }
    steps.truncate(MOST_MESSAGES);
    steps
}

fn cancelled(title: &str, start: u64) -> String {
    format!("**Annullato:** ~~{title}~~ (<t:{start}:F>)")
}

/// The message of an event deleted before its start, from the text already
/// sent: the calendar no longer has the event. `None` when nothing changes.
fn withdrawn(sent: &str, now: u64) -> Option<String> {
    let mut lines = sent.lines();
    let title = lines.next()?.strip_prefix("**")?.strip_suffix("**")?;
    let start = lines.next()?.split_once("<t:")?.1.split_once(':')?.0.parse().ok()?;
    (start > now).then(|| cancelled(title, start))
}

impl Published {
    pub fn forget_past(&mut self, now: u64) {
        self.messages.retain(|_, message| message.until > now);
    }
}

fn plain(text: &str) -> String {
    let mut result = String::new();
    for c in text.chars().filter(|c| !c.is_control()) {
        if matches!(c, '\\' | '*' | '_' | '~' | '`' | '|' | '>' | '<' | '[' | ']' | '(' | ')' | '#' | '@' | ':') {
            result.push('\\');
        }
        result.push(c);
    }
    result
}

fn kind(id: &str) -> &'static str {
    match id {
        "dungeon" => "Spedizione",
        "pvp" => "PvP",
        "progression" => "Progressione",
        "raid" => "Raid",
        "competition" => "Competizione",
        "social" => "Ritrovo",
        _ => "Evento",
    }
}

/// The Discord message of an event. Discord shows the times in the reader's
/// own time zone.
pub fn message(event: &Event, answers: bool) -> String {
    let title = plain(&event.title);
    if event.cancelled {
        return cancelled(&title, event.start);
    }
    let mut lines = vec![
        format!("**{title}**"),
        format!("{} · <t:{}:F> (<t:{}:R>)", kind(&event.kind), event.start, event.start),
    ];
    if !event.location.is_empty() {
        lines.push(format!("Luogo: {}", plain(&event.location)));
    }
    if !event.organizer.is_empty() {
        lines.push(format!("Responsabile: {}", plain(&event.organizer)));
    }
    if event.capacity > 0 {
        lines.push(format!("Iscritti in gioco: {}/{}", event.seated, event.capacity));
    }
    if !event.description.is_empty() {
        lines.push(plain(&event.description));
    }
    if answers {
        lines.push("Rispondi qui sotto: ✅ partecipo · ❔ forse · ❌ non ci sono. Poi conferma nel calendario di Viperium.".into());
    } else {
        lines.push("Per iscriverti apri il calendario di Viperium in gioco.".into());
    }
    lines.join("\n")
}

/// The answers offered under a message, with the state each means in game.
pub const ANSWERS: [(&str, char); 3] = [("✅", 'C'), ("❔", 'U'), ("❌", 'N')];

#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Answer {
    pub name: String,
    /// The account name, when it differs from the name shown.
    pub account: Option<String>,
    pub state: char,
}

#[derive(Deserialize)]
struct User {
    id: String,
    username: String,
    global_name: Option<String>,
    #[serde(default)]
    bot: bool,
}

/// Turns the reactions of one message into answers. Who chose more than one
/// answer counts as undecided.
pub fn read_answers(reactions: &[(char, String)]) -> Result<Vec<Answer>> {
    let mut people: BTreeMap<String, Answer> = BTreeMap::new();
    for (state, body) in reactions {
        let users: Vec<User> =
            serde_json::from_str(body).map_err(|e| format!("Risposta di Discord non leggibile: {e}"))?;
        for user in users.into_iter().filter(|user| !user.bot) {
            let account = clean(&user.username);
            let shown = user.global_name.as_deref().and_then(clean);
            let Some(name) = shown.or_else(|| account.clone()) else {
                continue;
            };
            let account = account.filter(|account| *account != name);
            people
                .entry(user.id)
                .and_modify(|answer| answer.state = 'U')
                .or_insert(Answer { name, account, state: *state });
        }
    }
    let mut answers: Vec<Answer> = people.into_values().collect();
    answers.sort_by_key(|answer| answer.name.to_lowercase());
    answers.truncate(60);
    Ok(answers)
}

/// The identifier and the channel of a message just sent.
pub fn sent(body: &str) -> Result<(String, String)> {
    #[derive(Deserialize)]
    struct Sent {
        id: String,
        channel_id: String,
    }
    let sent: Sent =
        serde_json::from_str(body).map_err(|e| format!("Risposta di Discord non leggibile: {e}"))?;
    if crate::presence::valid_id(&sent.id) && crate::presence::valid_id(&sent.channel_id) {
        Ok((sent.id, sent.channel_id))
    } else {
        Err("Risposta di Discord senza identificativo del messaggio".into())
    }
}

/// The body that sends or corrects a message without notifying anyone.
pub fn body(text: &str) -> serde_json::Value {
    serde_json::json!({ "content": text, "allowed_mentions": { "parse": [] } })
}

/// Checks a webhook address copied from Discord, without its query.
pub fn webhook(url: &str) -> Result<String> {
    let url = url.trim();
    let path = ["https://discord.com/api/webhooks/", "https://discordapp.com/api/webhooks/"]
        .iter()
        .find_map(|prefix| url.strip_prefix(prefix));
    if let Some((id, token)) = path.and_then(|path| path.split_once('/')) {
        let safe = token.bytes().all(|b| b.is_ascii_alphanumeric() || matches!(b, b'-' | b'_'));
        if crate::presence::valid_id(id) && safe && (40..=100).contains(&token.len()) {
            return Ok(format!("https://discord.com/api/webhooks/{id}/{token}"));
        }
    }
    Err("L'indirizzo del webhook non è valido: copialo dalle impostazioni del canale Discord".into())
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;

    pub(crate) fn event(key: &str, start: u64) -> Event {
        Event {
            key: key.into(),
            title: "Maraudon *stasera*".into(),
            kind: "dungeon".into(),
            start,
            duration: 60,
            cutoff: start,
            location: "Desolace".into(),
            description: String::new(),
            organizer: "Muzio".into(),
            seated: 2,
            capacity: 5,
            cancelled: false,
            mine: None,
        }
    }

    #[test]
    fn reads_the_calendar_and_skips_damaged_rows() {
        let source = br#"ViperiumDB = {} ViperiumExport = { ["format"] = 1, ["at"] = 500, ["events"] = {
            { ["key"] = "Player-1-2:ab", ["title"] = "Due", ["start"] = 900, ["duration"] = 60, ["cutoff"] = 800, ["mine"] = "C" },
            { ["key"] = "Player-1-2:aa", ["title"] = "Uno", ["start"] = 700, ["duration"] = 60, ["cutoff"] = 700, ["cancelled"] = true },
            { ["key"] = "../../x", ["title"] = "No", ["start"] = 700, ["duration"] = 60, ["cutoff"] = 700 },
            { ["key"] = "Player-1-2:ac", ["title"] = "No", ["start"] = "x", ["duration"] = 60, ["cutoff"] = 700 },
            3, }, ["removed"] = { "Player-1-2:ff", 4 }, }"#;
        let export = read_export(source).unwrap().unwrap();
        assert_eq!(export.at, 500);
        let titles: Vec<_> = export.events.iter().map(|e| e.title.as_str()).collect();
        assert_eq!(titles, ["Uno", "Due"]);
        assert!(export.events[0].cancelled);
        assert_eq!(export.events[1].mine.as_deref(), Some("C"));
        assert_eq!(export.removed, BTreeSet::from(["Player-1-2:ff".to_string()]));
        // Another account of the PC may still hold what the guild deleted.
        let other = Export { at: 1, removed: BTreeSet::from(["Player-1-2:ab".into()]), ..Export::default() };
        assert_eq!(merge(vec![export, other]).events.len(), 1);
        assert_eq!(read_export(b"ViperiumDB = {}").unwrap(), None);
        assert_eq!(read_export(b"ViperiumExport = { [\"format\"] = 2, [\"at\"] = 1 }").unwrap(), None);
    }

    #[test]
    fn the_newest_copy_wins_and_keeps_the_players_answer() {
        let mut old = event("a", 1000);
        old.mine = Some("C".into());
        let mut new = event("a", 2000);
        new.title = "Spostato".into();
        for exports in [[(10, &old), (20, &new)], [(20, &new), (10, &old)]] {
            let merged = merge(
                exports
                    .into_iter()
                    .map(|(at, event)| Export { at, events: vec![event.clone()], ..Export::default() })
                    .collect(),
            );
            assert_eq!(merged.at, 20);
            assert_eq!(merged.events.len(), 1);
            assert_eq!(merged.events[0].start, 2000);
            assert_eq!(merged.events[0].mine.as_deref(), Some("C"));
        }
    }

    #[test]
    fn publishes_once_corrects_changes_and_ignores_past_events() {
        let now = 1_000_000;
        let near = event("near", now + 3600);
        let mut published = Published::default();
        let calendar = |events: &[Event]| Export { events: events.to_vec(), ..Export::default() };
        let all = calendar(&[near.clone(), event("far", now + HORIZON + 1), event("past", now - 5)]);
        let steps = plan(&all, &published, now, true);
        let [Step::Send { key, text, until }] = steps.as_slice() else { panic!("{steps:?}") };
        assert_eq!((key.as_str(), *until), ("near", now + 7200));
        assert!(text.contains("Maraudon \\*stasera\\*") && text.contains("✅"));
        published.messages.insert(
            key.clone(),
            Message { id: "9".into(), channel: "8".into(), text: text.clone(), until: *until, answers: false },
        );
        assert!(plan(&all, &published, now, true).is_empty());
        let mut cancelled = near.clone();
        cancelled.cancelled = true;
        let cancelled = calendar(&[cancelled]);
        let steps = plan(&cancelled, &published, now, true);
        assert!(matches!(&steps[..], [Step::Edit { id, text, .. }] if id == "9" && text.contains("Annullato")));
        assert!(plan(&cancelled, &Published::default(), now, true).is_empty());
        // An event deleted from the guild reads like a cancelled one, once.
        let deleted = Export { removed: BTreeSet::from(["near".into(), "other".into()]), ..Export::default() };
        let steps = plan(&deleted, &published, now, true);
        let [Step::Edit { text, .. }] = steps.as_slice() else { panic!("{steps:?}") };
        assert_eq!(*text, message(&cancelled.events[0], true));
        assert!(plan(&deleted, &published, now + 3600, true).is_empty());
        published.messages.get_mut("near").unwrap().text = text.clone();
        assert!(plan(&deleted, &published, now, true).is_empty());
        published.forget_past(now + 7200);
        assert!(published.messages.is_empty());
    }

    #[test]
    fn text_from_the_game_cannot_mention_or_format() {
        let mut row = event("a", 5);
        row.description = "@everyone <@123> [x](https://a.b)".into();
        let text = message(&row, false);
        assert!(!text.contains("@everyone <@123>") && !text.contains("](http"));
        assert_eq!(body(&text)["allowed_mentions"]["parse"], serde_json::json!([]));
    }

    #[test]
    fn reactions_become_answers() {
        let yes = r#"[{"id":"1","username":"bot","bot":true},{"id":"2","username":"muzio_v","global_name":"Muzio"},{"id":"3","username":"alba","global_name":null}]"#;
        let no = r#"[{"id":"3","username":"alba","global_name":null}]"#;
        let answers = read_answers(&[('C', yes.into()), ('N', no.into())]).unwrap();
        assert_eq!(
            answers,
            [
                Answer { name: "alba".into(), account: None, state: 'U' },
                Answer { name: "Muzio".into(), account: Some("muzio_v".into()), state: 'C' },
            ]
        );
    }

    #[test]
    fn only_real_webhook_addresses_are_accepted() {
        let token = "a".repeat(68);
        let good = format!("https://discord.com/api/webhooks/123456789012345678/{token}");
        assert_eq!(webhook(&format!(" {good} ")).unwrap(), good);
        for bad in [
            format!("https://example.com/api/webhooks/123456789012345678/{token}"),
            format!("https://discord.com.example.com/api/webhooks/123456789012345678/{token}"),
            format!("{good}?wait=true"),
            "https://discord.com/api/webhooks/123456789012345678/".into(),
        ] {
            assert!(webhook(&bad).is_err(), "{bad}");
        }
        let id = "123456789012345678";
        assert_eq!(sent(&format!(r#"{{"id":"{id}","channel_id":"{id}"}}"#)).unwrap(), (id.into(), id.into()));
        assert!(sent(&format!(r#"{{"id":"1/../2","channel_id":"{id}"}}"#)).is_err());
    }
}
