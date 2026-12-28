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

/// The copies of the file that the game can read while it runs: small addons
/// loaded on demand, each once for each session. The game knows only those that
/// were there when it started.
const COPY: &str = "Live.lua";
const MOST_COPIES: usize = 99;

fn copy_name(index: usize) -> String {
    format!("ViperiumLive{index:02}")
}

impl Feed {
    /// The copies hold what the player sees change during the game. One that
    /// cannot be written keeps its older content, which the addon recognizes.
    fn save_copies(&self, addons: &Path, playing: bool) {
        let useful = self.presence.is_some() || self.me.is_some();
        let (count, interface) = if useful { wanted_copies(addons) } else { (0, String::new()) };
        let content = self.render();
        for index in 1..=count {
            let name = copy_name(index);
            let folder = addons.join(&name);
            let (toc, file) = (folder.join(format!("{name}.toc")), folder.join(COPY));
            let text = format!("## Interface: {interface}\n## Title: Viperium: lista di Discord {index:02}\n## Notes: Scritto dall'app Viperium per PC\n## Group: Viperium\n## LoadOnDemand: 1\n\n{COPY}\n");
            let _ = fs::create_dir(&folder);
            if fs::read(&toc).ok().as_deref() != Some(text.as_bytes()) {
                let _ = replace(&toc, text.as_bytes());
            }
            if playing || !file.exists() {
                let _ = replace(&file, content.as_bytes());
            }
        }
        remove_copies(addons, count);
    }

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

    /// `playing` says that the game may load the copies at any moment.
    pub fn save(&self, addons: &Path, playing: bool) -> Result<()> {
        self.save_copies(addons, playing);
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

/// How many copies the installed addon asks for, and the version of the game.
fn wanted_copies(addons: &Path) -> (usize, String) {
    let toc = fs::read_to_string(addons.join(release::FOLDER).join("Viperium.toc")).unwrap_or_default();
    let field = |name: &str| toc.lines().find_map(|line| Some(line.trim().strip_prefix(name)?.trim().to_string()));
    let count = field("## X-Viperium-Live:").and_then(|count| count.parse().ok()).unwrap_or(0);
    (usize::min(count, MOST_COPIES), field("## Interface:").unwrap_or_else(|| "16001".into()))
}

/// Removes the copies after the first `keep`.
fn remove_copies(addons: &Path, keep: usize) {
    for index in keep + 1..=MOST_COPIES {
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
    remove_copies(addons, 0);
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
        feed.save(addons.path(), false).unwrap();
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
        sample().save(path, false).unwrap();
        fs::create_dir(path.join("ViperiumDB")).unwrap();
        fs::write(path.join("ViperiumDB/ViperiumDB.toc"), "## Version: 3.21.0\n").unwrap();
        sample().save(path, false).unwrap();
        assert!(!path.join(OLD).exists());
        let file = path.join("ViperiumDB/App.lua");
        assert_eq!(fs::read_to_string(&file).unwrap(), sample().render());
        remove(path).unwrap();
        assert_eq!(fs::read_to_string(&file).unwrap(), NOTHING);
        assert!(path.join("ViperiumDB/ViperiumDB.toc").exists());
    }

    #[test]
    fn copies_follow_what_the_addon_asks_for() {
        let addons = tempfile::tempdir().unwrap();
        let path = addons.path();
        let live = |index: usize| path.join(copy_name(index)).join(COPY);
        let toc = |count: &str| {
            fs::create_dir_all(path.join("Viperium")).unwrap();
            fs::write(path.join("Viperium/Viperium.toc"), format!("## Interface: 16002\n## Version: 3.27.0\n{count}")).unwrap();
        };
        // An addon that cannot read them gets none.
        toc("");
        sample().save(path, true).unwrap();
        assert!(!live(1).exists());
        toc("## X-Viperium-Live: 3\n");
        sample().save(path, false).unwrap();
        assert_eq!(fs::read_to_string(live(3)).unwrap(), sample().render());
        let head = fs::read_to_string(path.join("ViperiumLive03/ViperiumLive03.toc")).unwrap();
        assert!(head.contains("## Interface: 16002\n") && head.contains("## LoadOnDemand: 1\n"));
        assert!(!live(4).exists());
        // They are written again only while the game may read them.
        let later = Feed { written: 2000, ..sample() };
        later.save(path, false).unwrap();
        assert_eq!(fs::read_to_string(live(1)).unwrap(), sample().render());
        later.save(path, true).unwrap();
        assert_eq!(fs::read_to_string(live(1)).unwrap(), later.render());
        toc("## X-Viperium-Live: 1\n");
        later.save(path, true).unwrap();
        assert!(live(1).exists() && !path.join("ViperiumLive02").exists());
        remove(path).unwrap();
        assert!(!path.join("ViperiumLive01").exists());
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
