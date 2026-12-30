//! What the app leaves for the game to read, at login or on `/reload`: the file
//! `App.lua` of ViperiumDB. Until ViperiumDB is installed, it is an addon of its
//! own, `Viperium_Dati`: a folder that the running game does not know yet would
//! not be read before the next start.

use crate::events::Answer;
use crate::lua::quote;
use crate::presence::Presence;
use crate::release;
use crate::{io, Result};
use std::collections::BTreeMap;
use std::fmt::Write;
use std::fs;
use std::path::Path;

const OLD: &str = "Viperium_Dati";
const FILE: &str = "App.lua";
const NOTHING: &str = "-- Scritto dall'app Viperium per PC: ora non c'è nulla.\n";
const TOC: &str = "## Interface: 16001\n## Title: Viperium: dati dell'app\n## Notes: File scritto dall'app Viperium per PC\n## X-Viperium-Data: 1\n\nDati.lua\n";

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Feed {
    pub written: u64,
    pub app: String,
    pub presence: Option<Presence>,
    pub answers: Option<Answers>,
    pub me: Option<Me>,
    /// Suspended versions of the addon, with the reason.
    pub suspended: BTreeMap<String, String>,
}

/// The name of the player on Discord, empty after "Scollega".
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Me {
    /// When it last changed, in Unix seconds.
    pub at: u64,
    pub name: String,
}

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Answers {
    pub at: u64,
    /// Answers by event key.
    pub events: BTreeMap<String, Vec<Answer>>,
}

fn list(names: &[String]) -> String {
    let quoted: Vec<String> = names.iter().map(|name| quote(name)).collect();
    format!("{{ {} }}", quoted.join(", "))
}

/// Versions from 0.3.1 to 0.3.4 kept copies of the file in addons of their own,
/// one for each reading during the game. The list of addons showed them all.
const COPY: &str = "Live.lua";
const MOST_COPIES: usize = 99;

fn copy_name(index: usize) -> String {
    format!("ViperiumLive{index:02}")
}

impl Feed {
    /// Nothing to tell the addon.
    pub fn is_empty(&self) -> bool {
        self.presence.is_none() && self.answers.is_none() && self.me.is_none() && self.suspended.is_empty()
    }

    pub fn render(&self) -> String {
        let mut text = String::from("-- Scritto dall'app Viperium per PC. Le modifiche a mano vanno perse.\nViperiumDesktop = {\n");
        let _ = write!(text, "format = 1,\nwritten = {},\napp = {},\n", self.written, quote(&self.app));
        if let Some(presence) = &self.presence {
            let _ = write!(
                text,
                "discord = {{\nat = {},\nserver = {},\nonline = {},\nvoice = {{\n",
                presence.at,
                quote(&presence.server),
                presence.online
            );
            for channel in &presence.voice {
                let _ = writeln!(text, "{{ name = {}, members = {} }},", quote(&channel.name), list(&channel.members));
            }
            let _ = write!(text, "}},\nothers = {},\n}},\n", list(&presence.others));
        }
        if let Some(answers) = &self.answers {
            let _ = write!(text, "answers = {{\nat = {},\nevents = {{\n", answers.at);
            for (key, rows) in &answers.events {
                let _ = writeln!(text, "[{}] = {{", quote(key));
                for row in rows {
                    let account = row
                        .account
                        .as_ref()
                        .map(|account| format!(", account = {}", quote(account)))
                        .unwrap_or_default();
                    let _ = writeln!(text, "{{ name = {}{account}, state = \"{}\" }},", quote(&row.name), row.state);
                }
                text.push_str("},\n");
            }
            text.push_str("},\n},\n");
        }
        if let Some(me) = &self.me {
            let _ = writeln!(text, "me = {{ at = {}, name = {} }},", me.at, quote(&me.name));
        }
        if !self.suspended.is_empty() {
            text.push_str("suspended = {\n");
            for (version, reason) in &self.suspended {
                let _ = writeln!(text, "[{}] = {},", quote(version), quote(reason));
            }
            text.push_str("},\n");
        }
        text.push_str("}\n");
        text
    }

    pub fn save(&self, addons: &Path) -> Result<()> {
        remove_copies(addons);
        if release::data_installed(addons).is_some() {
            replace(&addons.join(release::DATA).join(FILE), self.render().as_bytes())?;
            return remove_old(addons);
        }
        let folder = addons.join(OLD);
        fs::create_dir_all(&folder).map_err(|e| io("Cartella dei dati", e))?;
        if fs::read(folder.join("Viperium_Dati.toc")).ok().as_deref() != Some(TOC.as_bytes()) {
            replace(&folder.join("Viperium_Dati.toc"), TOC.as_bytes())?;
        }
        replace(&folder.join("Dati.lua"), self.render().as_bytes())
    }
}

fn remove_copies(addons: &Path) {
    for index in 1..=MOST_COPIES {
        let name = copy_name(index);
        let folder = addons.join(&name);
        if folder.exists() {
            let _ = fs::remove_file(folder.join(COPY));
            let _ = fs::remove_file(folder.join(format!("{name}.toc")));
            let _ = fs::remove_dir(folder);
        }
    }
}

/// Leaves nothing to read, for who turns every Discord feature off.
pub fn remove(addons: &Path) -> Result<()> {
    remove_copies(addons);
    if release::data_installed(addons).is_some() {
        let file = addons.join(release::DATA).join(FILE);
        if fs::read(&file).is_ok_and(|text| text.windows(15).any(|part| part == b"ViperiumDesktop")) {
            replace(&file, NOTHING.as_bytes())?;
        }
    }
    remove_old(addons)
}

/// Copies what the app wrote into a new ViperiumDB, before it takes its place.
pub fn carry(addons: &Path, fresh: &Path) -> Result<()> {
    let current = addons.join(release::DATA).join(FILE);
    let known = [current, addons.join(OLD).join("Dati.lua")];
    match known.iter().find_map(|file| fs::read(file).ok()) {
        Some(text) => fs::write(fresh.join(FILE), text).map_err(|e| io("Dati dell'app", e)),
        None => Ok(()),
    }
}

/// Removes the addon that held these data before ViperiumDB.
pub fn remove_old(addons: &Path) -> Result<()> {
    let folder = addons.join(OLD);
    for name in ["Dati.lua", "Viperium_Dati.toc"] {
        match fs::remove_file(folder.join(name)) {
            Err(e) if e.kind() != std::io::ErrorKind::NotFound => return Err(io("Dati dell'app", e)),
            _ => {}
        }
    }
    let _ = fs::remove_dir(folder);
    Ok(())
}

/// Writes a file so that a reader sees the old or the new content, never half.
pub fn replace(path: &Path, content: &[u8]) -> Result<()> {
    let partial = path.with_extension("tmp");
    fs::write(&partial, content).map_err(|e| io("Scrittura del file", e))?;
    fs::rename(&partial, path).map_err(|e| {
        let _ = fs::remove_file(&partial);
        io("Scrittura del file", e)
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::lua;
    use crate::presence::Channel;

    pub fn sample() -> Feed {
        let answers = vec![Answer { name: "Alba".into(), account: Some("alba_x".into()), state: 'C' }];
        Feed {
            written: 1000,
            app: "0.1.0".into(),
            presence: Some(Presence {
                at: 990,
                server: "La \"gilda\"".into(),
                online: 3,
                voice: vec![Channel { name: "Generale".into(), members: vec!["Alba".into(), "Zoé".into()] }],
                others: vec!["Carla".into()],
            }),
            answers: Some(Answers { at: 980, events: BTreeMap::from([("Player-1-2:ab".into(), answers)]) }),
            me: Some(Me { at: 970, name: "Alba".into() }),
            suspended: BTreeMap::from([("3.4.9".into(), "Il calendario non si apre".into())]),
        }
    }

    #[test]
    fn the_file_reads_back_as_plain_data() {
        let addons = tempfile::tempdir().unwrap();
        let feed = sample();
        feed.save(addons.path()).unwrap();
        let folder = addons.path().join(OLD);
        let source = fs::read(folder.join("Dati.lua")).unwrap();
        let value = lua::global(&source, "ViperiumDesktop").unwrap().unwrap();
        let discord = value.get("discord").unwrap();
        assert_eq!(discord.get("server").unwrap().text(), Some("La \"gilda\""));
        assert_eq!(discord.get("voice").unwrap().values().count(), 1);
        assert!(value.get("answers").unwrap().get("events").unwrap().get("Player-1-2:ab").is_some());
        let mut files: Vec<_> = fs::read_dir(&folder).unwrap().map(|e| e.unwrap().file_name()).collect();
        files.sort();
        assert_eq!(files, ["Dati.lua", "Viperium_Dati.toc"]);
        remove(addons.path()).unwrap();
        remove(addons.path()).unwrap();
        assert!(!folder.exists());
    }

    #[test]
    fn writes_into_viperiumdb_once_it_is_there() {
        let addons = tempfile::tempdir().unwrap();
        let path = addons.path();
        sample().save(path).unwrap();
        fs::create_dir(path.join("ViperiumDB")).unwrap();
        fs::write(path.join("ViperiumDB/ViperiumDB.toc"), "## Version: 3.21.0\n").unwrap();
        sample().save(path).unwrap();
        assert!(!path.join(OLD).exists());
        let file = path.join("ViperiumDB/App.lua");
        assert_eq!(fs::read_to_string(&file).unwrap(), sample().render());
        remove(path).unwrap();
        assert_eq!(fs::read_to_string(&file).unwrap(), NOTHING);
        assert!(path.join("ViperiumDB/ViperiumDB.toc").exists());
    }

    #[test]
    fn the_copies_of_older_versions_go_away() {
        let addons = tempfile::tempdir().unwrap();
        let path = addons.path();
        let leave = || {
            for index in [1, 40] {
                let folder = path.join(copy_name(index));
                fs::create_dir(&folder).unwrap();
                fs::write(folder.join(COPY), "").unwrap();
                fs::write(folder.join(format!("{}.toc", copy_name(index))), "").unwrap();
            }
        };
        let left = || path.join("ViperiumLive01").exists() || path.join("ViperiumLive40").exists();
        leave();
        sample().save(path).unwrap();
        assert!(!left());
        leave();
        remove(path).unwrap();
        assert!(!left());
    }

    /// The addon tests read this same file, so both sides agree on the format.
    #[test]
    fn the_shared_sample_is_current() {
        let path = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../tests/fixtures/desktop_dati.txt");
        if std::env::var_os("UPDATE_FIXTURES").is_some() {
            fs::create_dir_all(path.parent().unwrap()).unwrap();
            fs::write(&path, sample().render()).unwrap();
        }
        let saved = fs::read_to_string(&path).unwrap().replace("\r\n", "\n");
        assert_eq!(saved, sample().render());
    }
}
