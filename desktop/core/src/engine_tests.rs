use super::*;
use crate::release::tests::{addon, signed, split_addon};
use std::cell::RefCell;
use std::rc::Rc;

#[derive(Default)]
struct World {
    now: u64,
    replies: BTreeMap<String, (u16, Vec<u8>)>,
    requests: Vec<String>,
    secrets: BTreeMap<Secret, String>,
    programs: Vec<String>,
    notices: Vec<String>,
    front: Option<&'static str>,
    told: Vec<String>,
}

struct Fake(Rc<RefCell<World>>);

impl System for Fake {
    fn now(&self) -> u64 {
        self.0.borrow().now
    }
    fn request(&self, method: Method, url: &str, _: Option<&str>) -> Result<Reply> {
        let verb = match method {
            Method::Get => "GET",
            Method::Post(_) => "POST",
            Method::Patch(_) => "PATCH",
            Method::Put => "PUT",
            Method::Form(_) => "FORM",
        };
        let mut world = self.0.borrow_mut();
        let line = format!("{verb} {url}");
        let found = world.replies.iter().find(|(part, _)| line.contains(*part)).map(|(_, reply)| reply.clone());
        world.requests.push(line);
        let (status, body) = found.ok_or("senza rete")?;
        Ok(Reply { status, body })
    }
    fn secret(&self, name: Secret) -> Option<String> {
        self.0.borrow().secrets.get(&name).cloned()
    }
    fn set_secret(&self, name: Secret, value: &str) -> Result<()> {
        let mut world = self.0.borrow_mut();
        if value.is_empty() {
            world.secrets.remove(&name);
        } else {
            world.secrets.insert(name, value.into());
        }
        Ok(())
    }
    fn hints(&self) -> Vec<PathBuf> {
        Vec::new()
    }
    fn programs(&self) -> Result<Vec<String>> {
        Ok(self.0.borrow().programs.clone())
    }
    fn notify(&self, title: &str, text: &str) {
        self.0.borrow_mut().notices.push(format!("{title}|{text}"));
    }
    fn front(&self) -> Option<String> {
        self.0.borrow().front.map(String::from)
    }
    fn tell_over_game(&self, version: &str, restart: bool) {
        self.0.borrow_mut().told.push(format!("{version}{}", if restart { " restart" } else { "" }));
    }
}

struct Bench {
    root: tempfile::TempDir,
    world: Rc<RefCell<World>>,
    engine: Engine,
}

impl Bench {
    fn new() -> Bench {
        let root = tempfile::tempdir().unwrap();
        fs::create_dir_all(root.path().join("World of Warcraft/_forever_/Interface/AddOns")).unwrap();
        let world = Rc::new(RefCell::new(World { now: 1_000_000, ..World::default() }));
        let mut bench = Bench { engine: Bench::engine(&root, &world, ""), root, world };
        bench.engine.command(Command::Folder(bench.root.path().join("World of Warcraft"))).unwrap();
        bench
    }

    fn engine(root: &tempfile::TempDir, world: &Rc<RefCell<World>>, key: &str) -> Engine {
        Engine::new(Box::new(Fake(world.clone())), root.path().join("app"), key, "", "0.1.0").unwrap()
    }

    /// Publishes signed versions, with the title given to each release.
    fn publish(&mut self, versions: &[(&str, &str)]) {
        let mut rows = Vec::new();
        for (version, title) in versions {
            let archive = addon(version);
            let (signature, key) = signed(&archive);
            let name = format!("Viperium-{version}.zip");
            let asset = |name: &str| format!(r#"{{"name":"{name}","browser_download_url":"https://github.com/x/{name}"}}"#);
            rows.push(format!(
                r#"{{"name":"{title}","body":"- Novità","assets":[{},{},{}]}}"#,
                asset(&name),
                asset("latest.json"),
                asset(&format!("{name}.sig"))
            ));
            let mut world = self.world.borrow_mut();
            world.replies.insert(format!("{name}.sig"), (200, signature.into_bytes()));
            world.replies.insert(format!("x/{name}"), (200, archive));
            // The newest version comes last and gives the key.
            self.engine.key = key;
        }
        self.reply("/releases?", 200, &format!("[{}]", rows.join(",")));
    }

    fn reply(&mut self, part: &str, status: u16, body: &str) {
        self.world.borrow_mut().replies.insert(part.into(), (status, body.into()));
    }

    fn later(&mut self, seconds: u64) {
        self.world.borrow_mut().now += seconds;
        self.engine.tick();
    }

    fn file(&self, path: &str) -> PathBuf {
        self.root.path().join("World of Warcraft/_forever_").join(path)
    }

    fn save_calendar(&self, start: u64) {
        let folder = self.file("WTF/Account/ACC/SavedVariables");
        fs::create_dir_all(&folder).unwrap();
        let text = format!(
            r#"ViperiumDB = {{}} ViperiumExport = {{ ["format"] = 1, ["at"] = 5, ["events"] = {{
            {{ ["key"] = "Player-1-2:ab", ["title"] = "Prova", ["kind"] = "raid", ["start"] = {start},
            ["duration"] = 60, ["cutoff"] = {start}, ["mine"] = "C" }} }} }}"#
        );
        fs::write(folder.join("Viperium.lua"), text).unwrap();
    }

    fn data(&self) -> String {
        fs::read_to_string(self.file("Interface/AddOns/Viperium_Dati/Dati.lua")).unwrap_or_default()
    }

    fn toggle(&mut self, feature: &str, on: bool) {
        self.engine.command(Command::Toggle { feature: feature.into(), on }).unwrap();
    }

    fn requests(&self) -> Vec<String> {
        std::mem::take(&mut self.world.borrow_mut().requests)
    }
}

#[test]
fn nothing_runs_before_the_user_installs() {
    let mut bench = Bench::new();
    bench.publish(&[("3.5.0", "")]);
    bench.later(60);
    assert!(bench.requests().is_empty());
    assert_eq!(bench.engine.view().installed, None);
    bench.engine.command(Command::Install).unwrap();
    let view = bench.engine.view();
    assert_eq!(view.installed.as_deref(), Some("3.5.0"));
    assert!(view.settings.started);
    assert!(bench.world.borrow().notices.is_empty(), "the window is open: no notice");
    // The choice survives a restart.
    let key = bench.engine.key.clone();
    assert!(Bench::engine(&bench.root, &bench.world, &key).view().settings.started);
}

#[test]
fn updates_while_playing_and_tells_how_to_load_the_new_version() {
    let mut bench = Bench::new();
    bench.publish(&[("3.5.0", "")]);
    bench.engine.command(Command::Install).unwrap();
    bench.world.borrow_mut().programs = vec!["WowForever.exe".into()];
    bench.publish(&[("3.6.0", "")]);
    bench.later(6 * 3600);
    let view = bench.engine.view();
    assert!(view.playing);
    assert_eq!(view.installed.as_deref(), Some("3.6.0"));
    assert!(view.update.unwrap().reload);
    assert_eq!(
        bench.world.borrow().notices,
        ["Viperium 3.6.0 installato|Novità\nPer usarla subito scrivi /reload in gioco."]
    );
}

#[test]
fn a_new_version_is_told_once_over_the_game_when_it_is_in_front() {
    let mut bench = Bench::new();
    bench.publish(&[("3.5.0", "")]);
    bench.engine.command(Command::Install).unwrap();
    bench.world.borrow_mut().programs = vec!["WowForever.exe".into()];
    bench.world.borrow_mut().front = Some("firefox.exe");
    bench.publish(&[("3.6.0", "")]);
    bench.later(6 * 3600);
    bench.later(10);
    assert!(bench.world.borrow().told.is_empty(), "the game is behind another window");
    // The app starts again before the player is back in the game.
    bench.engine = Bench::engine(&bench.root, &bench.world, "");
    bench.world.borrow_mut().front = Some("WowForever.exe");
    let over = |over_game| Command::Options { server: String::new(), lead: 30, only_mine: true, trials: false, app_updates: false, over_game };
    bench.engine.command(over(false)).unwrap();
    bench.later(10);
    assert!(bench.world.borrow().told.is_empty(), "the player turned it off");
    bench.engine.command(over(true)).unwrap();
    bench.later(10);
    bench.later(10);
    assert_eq!(bench.world.borrow().told, ["3.6.0"]);
    bench.engine = Bench::engine(&bench.root, &bench.world, "");
    bench.later(10);
    assert_eq!(bench.world.borrow().told.len(), 1);
    // Another one, never seen in front before the game is closed.
    bench.world.borrow_mut().front = None;
    bench.publish(&[("3.7.0", "")]);
    bench.later(6 * 3600);
    bench.world.borrow_mut().programs.clear();
    bench.later(60);
    bench.world.borrow_mut().programs = vec!["WowForever.exe".into()];
    bench.world.borrow_mut().front = Some("WowForever.exe");
    bench.later(60);
    assert_eq!(bench.world.borrow().told.len(), 1, "the new start of the game read it");
}

#[test]
fn a_version_with_new_files_asks_to_open_the_game_again() {
    let mut bench = Bench::new();
    bench.publish(&[("3.5.0", "")]);
    bench.engine.command(Command::Install).unwrap();
    bench.world.borrow_mut().programs = vec!["WowForever.exe".into()];
    // The copy in place knows one file less than the next version.
    fs::write(bench.file("Interface/AddOns/Viperium/Viperium.toc"), "## Version: 3.5.0\n").unwrap();
    bench.publish(&[("3.6.0", "")]);
    bench.later(6 * 3600);
    assert!(bench.engine.view().update.unwrap().restart);
    assert_eq!(bench.world.borrow().notices, ["Viperium 3.6.0 installato|Novità\nPer usarla chiudi e riapri il gioco."]);
}

#[test]
fn the_pictures_of_the_running_version_stay_until_the_game_closes() {
    let mut bench = Bench::new();
    bench.publish(&[("3.5.0", "")]);
    bench.engine.command(Command::Install).unwrap();
    bench.world.borrow_mut().programs = vec!["WowForever.exe".into()];
    // The copy in place has a picture with the name of before.
    let (old, new) = (bench.file("Interface/AddOns/Viperium/GuildFire.tga"), bench.file("Interface/AddOns/Viperium/GuildFire.blp"));
    fs::rename(&new, &old).unwrap();
    bench.publish(&[("3.6.0", "")]);
    bench.later(6 * 3600);
    assert_eq!(bench.engine.view().installed.as_deref(), Some("3.6.0"));
    assert!(bench.engine.view().update.unwrap().restart, "the game sees a new picture only when it starts");
    // A second update without new files, in the same game.
    bench.publish(&[("3.7.0", "")]);
    bench.later(6 * 3600);
    let update = bench.engine.view().update.unwrap();
    assert!(update.version == "3.7.0" && update.restart);
    assert!(old.exists() && new.exists());
    bench.world.borrow_mut().programs.clear();
    bench.later(60);
    assert!(!old.exists() && new.exists());
    assert!(!bench.engine.view().update.unwrap().reload, "the next start reads everything");
    bench.world.borrow_mut().programs = vec!["WowForever.exe".into()];
    bench.publish(&[("3.8.0", "")]);
    bench.later(6 * 3600);
    assert!(!bench.engine.view().update.unwrap().restart);
}

#[test]
fn the_data_of_the_game_get_their_folder_when_the_game_is_closed() {
    let mut bench = Bench::new();
    bench.publish(&[("3.21.0", "SOSPESA: prova"), ("3.20.0", "")]);
    bench.engine.command(Command::Install).unwrap();
    assert!(bench.data().contains("prova"));
    bench.publish(&[("3.21.0", "SOSPESA: prova"), ("3.20.0", "")]);
    let archive = split_addon("3.20.0", "3.20.0");
    let (signature, key) = signed(&archive);
    let asset = |name: &str| format!(r#"{{"name":"{name}","browser_download_url":"https://github.com/x/{name}"}},"#);
    let name = "Viperium-3.20.0-split.zip";
    let mut releases = String::from_utf8(bench.world.borrow().replies["/releases?"].1.clone()).unwrap();
    let place = releases.rfind(r#""assets":["#).unwrap() + r#""assets":["#.len();
    releases.insert_str(place, &(asset(name) + &asset(&format!("{name}.sig"))));
    bench.reply("/releases?", 200, &releases);
    bench.world.borrow_mut().replies.insert(format!("x/{name}"), (200, archive));
    bench.world.borrow_mut().replies.insert(format!("{name}.sig"), (200, signature.into_bytes()));
    bench.engine.key = key;

    bench.world.borrow_mut().programs = vec!["WowForever.exe".into()];
    bench.later(3600);
    assert!(!bench.file("Interface/AddOns/ViperiumDB").exists(), "the running game would not read it");
    bench.world.borrow_mut().programs.clear();
    bench.later(3600);
    assert_eq!(release::data_installed(&bench.file("Interface/AddOns")), Some(release::Version(3, 20, 0)));
    let written = fs::read_to_string(bench.file("Interface/AddOns/ViperiumDB/App.lua")).unwrap();
    assert!(written.contains("prova"), "what the app wrote moves too");
    assert!(!bench.file("Interface/AddOns/Viperium_Dati").exists());
    assert!(bench.world.borrow().notices.is_empty(), "the version is the same: nothing to tell");
    assert!(!bench.engine.view().features["updates"].failed);
    bench.requests();
    bench.later(3600);
    assert!(!bench.requests().iter().any(|line| line.contains(".zip")), "done once");
}

#[test]
fn takes_over_an_addon_installed_by_hand_and_stops_when_asked() {
    let mut bench = Bench::new();
    release::install(&addon("3.5.0"), release::Version(3, 5, 0), &bench.file("Interface/AddOns"), false).unwrap();
    bench.publish(&[("3.5.0", "")]);
    bench.engine.command(Command::Install).unwrap();
    assert!(!bench.requests().iter().any(|line| line.contains(".zip")));
    assert!(bench.engine.view().settings.started);
    bench.toggle("updates", false);
    bench.publish(&[("3.6.0", "")]);
    bench.later(7 * 3600);
    assert_eq!(bench.engine.view().installed.as_deref(), Some("3.5.0"));
}

#[test]
fn a_suspended_version_reaches_the_addon_until_a_newer_one() {
    let mut bench = Bench::new();
    bench.publish(&[("3.5.0", "")]);
    bench.engine.command(Command::Install).unwrap();
    assert_eq!(bench.data(), "");
    bench.publish(&[("3.5.0", "SOSPESA: non parte")]);
    bench.later(6 * 3600);
    assert_eq!(bench.engine.view().suspended.as_deref(), Some("non parte"));
    assert!(bench.data().contains(r#"["3.5.0"] = "non parte""#));
    bench.publish(&[("3.5.0", "SOSPESA: non parte"), ("3.5.1", "")]);
    bench.later(6 * 3600);
    let view = bench.engine.view();
    assert_eq!((view.installed.as_deref(), view.suspended), (Some("3.5.1"), None));
}

#[test]
fn refuses_an_update_signed_by_others() {
    let mut bench = Bench::new();
    bench.publish(&[("3.5.0", "")]);
    bench.engine.key = signed(b"x").1;
    assert!(bench.engine.command(Command::Install).unwrap_err().contains("firma"));
    assert_eq!(bench.engine.view().installed, None);
    assert!(!bench.engine.view().settings.started);
}

fn started() -> Bench {
    let mut bench = Bench::new();
    bench.publish(&[("3.5.0", "")]);
    bench.engine.command(Command::Install).unwrap();
    bench.requests();
    bench
}

#[test]
fn discord_starts_off_and_leaves_nothing_behind() {
    let mut bench = started();
    bench.reply("widget.json", 200, r#"{"id":"1","name":"Gilda","presence_count":1,"channels":[],"members":[{"id":"0","username":"Alba","status":"online"}]}"#);
    bench.later(60);
    assert!(!bench.requests().iter().any(|line| line.contains("discord")));
    bench.toggle("discord", true);
    bench.later(1);
    assert!(bench.engine.view().features["discord"].failed);
    assert!(bench.engine.command(Command::Options { server: "abc".into(), lead: 30, only_mine: true, trials: false, app_updates: false, over_game: true }).is_err());
    let server = "123456789012345678".to_string();
    bench.engine.command(Command::Options { server, lead: 30, only_mine: true, trials: false, app_updates: false, over_game: true }).unwrap();
    bench.later(1);
    assert!(bench.data().contains("Alba"));
    assert_eq!(bench.engine.view().presence.unwrap().others, ["Alba"]);
    bench.toggle("discord", false);
    assert_eq!(bench.engine.view().presence, None);
    assert!(!bench.file("Interface/AddOns/Viperium_Dati").exists());
}

#[test]
fn a_build_that_knows_the_server_needs_no_setup() {
    let mut bench = started();
    let system = Box::new(Fake(bench.world.clone()));
    let server = "123456789012345678";
    bench.engine = Engine::new(system, bench.root.path().join("app"), &bench.engine.key, server, "0.1.0").unwrap();
    bench.later(1);
    let view = bench.engine.view();
    assert!(view.server_known && view.features["discord"].on);
    assert!(bench.requests().iter().any(|line| line.contains(&format!("/guilds/{server}/widget.json"))));
}

#[test]
fn publishes_an_event_once_and_collects_the_answers() {
    let mut bench = started();
    let start = bench.world.borrow().now + 40_000;
    bench.save_calendar(start);
    let id = "123456789012345678";
    let webhook = format!("https://discord.com/api/webhooks/{id}/{}", "a".repeat(68));
    bench.engine.command(Command::SetSecret { name: Secret::Webhook, value: webhook }).unwrap();
    bench.engine.command(Command::SetSecret { name: Secret::Bot, value: "b.".repeat(35) }).unwrap();
    bench.reply("POST ", 200, &format!(r#"{{"id":"{id}","channel_id":"{id}"}}"#));
    bench.reply("PATCH ", 200, "{}");
    bench.reply("PUT ", 204, "");
    bench.reply("GET https://discord.com/api/v10/channels", 200, "[]");
    bench.reply("reactions/%E2%9C%85?", 200, r#"[{"id":"7","username":"alba_x","global_name":"Alba"}]"#);
    // More specific than the line above: the fake answers in alphabetical order.
    bench.world.borrow_mut().replies.remove("GET https://discord.com/api/v10/channels");
    for emoji in ["%E2%9D%94", "%E2%9D%8C"] {
        bench.reply(&format!("reactions/{emoji}?"), 200, "[]");
    }
    bench.toggle("publish", true);
    bench.toggle("answers", true);
    bench.later(1);
    let lines = bench.requests();
    assert_eq!(lines.iter().filter(|line| line.starts_with("POST")).count(), 1);
    assert_eq!(lines.iter().filter(|line| line.starts_with("PUT")).count(), 3);
    assert!(bench.data().contains(r#"name = "Alba", account = "alba_x", state = "C""#), "{}", bench.data());
    bench.later(200);
    let lines = bench.requests();
    assert!(!lines.iter().any(|line| line.starts_with("P")), "{lines:?}");
    bench.save_calendar(start + 60);
    bench.later(200);
    assert_eq!(bench.requests().iter().filter(|line| line.starts_with("PATCH")).count(), 1);
    // Deleted from the guild: the message says so, once.
    let saved = bench.file("WTF/Account/ACC/SavedVariables/Viperium.lua");
    let deleted = r#"ViperiumExport = { ["format"] = 1, ["at"] = 9, ["events"] = {}, ["removed"] = { "Player-1-2:ab" } }"#;
    fs::write(saved, deleted).unwrap();
    for expected in [1, 0] {
        bench.later(200);
        assert_eq!(bench.requests().iter().filter(|line| line.starts_with("PATCH")).count(), expected);
    }
}

#[test]
fn a_file_that_cannot_be_written_is_told_and_written_later() {
    let mut bench = started();
    bench.reply("widget.json", 200, r#"{"id":"1","name":"Gilda","members":[]}"#);
    let (server, lead) = ("123456789012345678".into(), 30);
    bench.engine.command(Command::Options { server, lead, only_mine: true, trials: false, app_updates: false, over_game: true }).unwrap();
    // A folder in the place of the file: every write fails.
    let blocked = bench.file("Interface/AddOns/Viperium_Dati/Dati.lua");
    fs::create_dir_all(&blocked).unwrap();
    bench.toggle("discord", true);
    bench.later(1);
    assert!(bench.engine.view().features["discord"].failed);
    bench.requests();
    bench.later(5);
    assert!(!bench.requests().iter().any(|line| line.contains("widget.json")));
    fs::remove_dir(&blocked).unwrap();
    bench.later(400);
    assert!(!bench.engine.view().features["discord"].failed);
    assert!(bench.data().contains("Gilda"));
}

#[test]
fn reminds_of_an_event_once() {
    let mut bench = started();
    bench.save_calendar(bench.world.borrow().now + 1500);
    bench.later(30);
    assert!(bench.world.borrow().notices.is_empty());
    assert_eq!(bench.engine.view().next.unwrap().title, "Prova");
    bench.toggle("reminders", true);
    bench.later(30);
    bench.later(30);
    assert_eq!(bench.world.borrow().notices, ["Prova|Inizia tra 24 min"]);
    bench.later(1500);
    assert_eq!(bench.engine.view().next, None);
}

#[test]
fn uninstalls_and_deletes_the_data_only_on_request() {
    let mut bench = started();
    bench.save_calendar(5);
    let saved = bench.file("WTF/Account/ACC/SavedVariables/Viperium.lua");
    bench.engine.command(Command::Uninstall { data: false }).unwrap();
    assert!(saved.exists());
    bench.engine.command(Command::Install).unwrap();
    bench.world.borrow_mut().programs = vec!["WowForever.exe".into()];
    assert!(bench.engine.command(Command::Uninstall { data: true }).is_err());
    assert_eq!(bench.engine.view().installed.as_deref(), Some("3.5.0"));
    bench.world.borrow_mut().programs.clear();
    bench.engine.command(Command::Uninstall { data: true }).unwrap();
    let view = bench.engine.view();
    assert_eq!(view.installed, None);
    assert!(!view.settings.started && !saved.exists());
    bench.requests();
    bench.later(7 * 3600);
    assert!(bench.requests().is_empty(), "an uninstalled addon does not come back");
}

#[test]
fn looks_for_new_versions_often_and_when_the_window_opens() {
    let mut bench = started();
    bench.later(1);
    assert!(bench.engine.take_app_manifest().is_some(), "the app is looked for with the addon");
    assert!(bench.engine.take_app_manifest().is_none());
    bench.requests();
    bench.later(60);
    assert!(bench.requests().is_empty());
    bench.engine.command(Command::Refresh).unwrap();
    bench.later(1);
    assert!(!bench.requests().is_empty());
    assert!(bench.engine.take_app_manifest().is_some());
    bench.later(15 * 60);
    assert!(!bench.requests().is_empty());
}

#[test]
fn starting_with_the_pc_is_on_until_the_user_turns_it_off() {
    let mut bench = started();
    assert!(bench.engine.view().settings.autostart);
    bench.engine.command(Command::Autostart(false)).unwrap();
    bench.engine.command(Command::Install).unwrap();
    let saved = fs::read_to_string(bench.root.path().join("app/impostazioni.json")).unwrap();
    assert!(!serde_json::from_str::<Settings>(&saved).unwrap().autostart);
    assert!(serde_json::from_str::<Settings>(r#"{"started":true}"#).unwrap().autostart, "settings of older versions");
}

#[test]
fn goes_on_with_the_settings_of_another_copy() {
    let mut old = started();
    old.toggle("reminders", true);
    old.engine.command(Command::Options { server: String::new(), lead: 60, only_mine: false, trials: true, app_updates: true, over_game: true }).unwrap();
    old.engine.command(Command::Autostart(false)).unwrap();

    let place = tempfile::tempdir().unwrap();
    // Like the copy of the Store, which asks before it reads Discord.
    let new = |world: &Rc<RefCell<World>>| {
        let store = place.path().into();
        let mut engine = Engine::new(Box::new(Fake(world.clone())), store, "", "123456789012345678", "0.1.0").unwrap();
        engine.wait_for_user("discord").unwrap();
        engine
    };
    let mut engine = new(&old.world);
    engine.command(Command::Import(place.path().join("manca"))).unwrap();
    assert!(!engine.view().settings.started && !engine.view().features["discord"].on);
    engine.command(Command::Import(old.root.path().join("app"))).unwrap();
    let view = engine.view();
    let known = old.engine.view().settings;
    assert_eq!((&view.settings.folder, view.settings.lead, view.settings.trials), (&known.folder, 60, true));
    assert!(view.settings.app_updates);
    assert!(view.features["discord"].on, "it ran in the other copy");
    assert!(view.settings.started && !view.settings.autostart && view.features["reminders"].on);
    // Kept for the next start too.
    let again = new(&old.world).view();
    assert_eq!(again.settings, view.settings);
    assert!(again.features["discord"].on);
}

#[test]
fn a_feature_taken_out_leaves_nothing_behind() {
    let old = started();
    let place = old.root.path().join("app");
    let file = place.join("impostazioni.json");
    let mut settings: Settings = serde_json::from_str(&fs::read_to_string(&file).unwrap()).unwrap();
    settings.features.insert("tolta".into(), true);
    fs::write(&file, serde_json::to_string(&settings).unwrap()).unwrap();
    let data = old.file("Interface/AddOns/Viperium_Dati/Dati.lua");
    fs::create_dir_all(data.parent().unwrap()).unwrap();
    fs::write(&data, "ViperiumDesktop = { [\"format\"] = 1 }").unwrap();

    let mut engine = Engine::new(Box::new(Fake(old.world.clone())), place, "", "", "0.1.0").unwrap();
    engine.tick();
    assert!(!data.exists());
    assert!(!fs::read_to_string(&file).unwrap().contains("tolta"));
}

const SERVER: &str = "223456789012345678";
const TOKEN: &str = r#"{"access_token":"a1","refresh_token":"r1","expires_in":604800}"#;

fn grant() -> Command {
    Command::SignIn(Grant { code: "c".into(), verifier: "v".into(), redirect: "http://127.0.0.1:47631/discord".into() })
}

fn member(nick: &str) -> String {
    format!(r#"{{"nick":"{nick}","user":{{"username":"alba.x","global_name":"Alba R"}}}}"#)
}

/// An installed addon and a player who has just given the access.
fn signed_in() -> Bench {
    let mut bench = started();
    bench.engine.server = SERVER.into();
    bench.engine.settings.server = SERVER.into();
    bench.reply("/oauth2/token", 200, TOKEN);
    bench.reply("/member", 200, &member("Alba"));
    bench.engine.command(Command::Waiting(true)).unwrap();
    assert_eq!(bench.engine.view().discord_me.unwrap().state, Access::Waiting);
    bench.engine.command(grant()).unwrap();
    bench
}

#[test]
fn the_access_with_discord_gives_the_name_to_the_addon() {
    let mut bench = signed_in();
    assert_eq!(bench.engine.view().discord_me, Some(DiscordMe { state: Access::In, name: "Alba".into() }));
    assert!(bench.data().contains("me = { at = "), "{}", bench.data());
    let saved = fs::read_to_string(bench.root.path().join("app/memoria.json")).unwrap();
    assert!(!saved.contains("a1") && !saved.contains("r1"));

    // A name changed on Discord arrives alone; without network the old one stays.
    bench.reply("/member", 200, &member("Alba la rossa"));
    bench.later(1801);
    assert!(bench.data().contains("name = \"Alba la rossa\""));
    bench.reply("/member", 500, "");
    bench.later(1801);
    assert_eq!(bench.engine.view().discord_me.unwrap().state, Access::In);

    // Who leaves the server loses the name, and gets it back with the server.
    bench.reply("/member", 404, "{}");
    bench.later(1801);
    assert_eq!(bench.engine.view().discord_me.unwrap().state, Access::Stranger);
    assert!(bench.data().contains("name = \"\" }"));
    bench.reply("/member", 200, &member("Alba"));
    bench.later(1801);

    bench.requests();
    bench.engine.command(Command::SignOut).unwrap();
    assert!(bench.requests().iter().any(|line| line.ends_with("/oauth2/token/revoke")));
    assert_eq!(bench.engine.view().discord_me.unwrap().state, Access::Out);
    assert!(bench.world.borrow().secrets.is_empty());
    assert!(bench.data().contains("name = \"\" }"));
}

#[test]
fn an_access_that_ends_asks_for_a_new_one_and_keeps_the_name() {
    let mut bench = signed_in();
    // Near its end the token is renewed, and the new one is kept.
    bench.reply("/oauth2/token", 200, &TOKEN.replace("r1", "r2"));
    bench.later(7 * 86_400 - 3600);
    assert!(bench.world.borrow().secrets[&Secret::Account].contains("r2"));
    bench.reply("/member", 401, "");
    bench.reply("/oauth2/token", 400, "{}");
    bench.later(1801);
    assert_eq!(bench.engine.view().discord_me.unwrap().state, Access::Out);
    assert!(bench.data().contains("name = \"Alba\""));
    // The start of the app gives the name before any network.
    let engine = Engine::new(Box::new(Fake(bench.world.clone())), bench.root.path().join("app"), "", "", "0.1.0").unwrap();
    assert_eq!(engine.feed.me.unwrap().name, "Alba");
}

#[test]
fn a_refused_access_changes_nothing() {
    let mut bench = started();
    bench.engine.settings.server = SERVER.into();
    assert_eq!(bench.engine.view().discord_me.unwrap().state, Access::Out);
    bench.reply("/oauth2/token", 400, "{}");
    assert!(bench.engine.command(grant()).unwrap_err().contains("riprova"));
    assert_eq!(bench.engine.view().discord_me.unwrap().state, Access::Out);
    bench.engine.settings.server.clear();
    assert_eq!(bench.engine.view().discord_me, None);
}

#[test]
fn the_name_is_the_one_that_the_list_shows() {
    let mut bench = signed_in();
    let widget = r#"{"id":"1","name":"G","members":[{"id":"0","username":"Alba R"}]}"#;
    bench.reply("/widget.json", 200, widget);
    bench.toggle("discord", true);
    bench.later(5);
    bench.later(1801);
    assert_eq!(bench.engine.view().discord_me.unwrap().name, "Alba R");
}

#[test]
fn many_trial_versions_do_not_hide_the_stable_one() {
    let mut bench = started();
    let row = |version: &str, trial: bool| {
        let name = format!("Viperium-{version}.zip");
        let asset = |name: &str| format!(r#"{{"name":"{name}","browser_download_url":"https://github.com/x/{name}"}}"#);
        format!(r#"{{"prerelease":{trial},"assets":[{},{}]}}"#, asset(&name), asset(&format!("{name}.sig")))
    };
    let trials: Vec<String> = (0..100).map(|index| row(&format!("3.7.{index}"), true)).collect();
    bench.reply("/releases?", 200, &format!("[{}]", trials.join(",")));
    // The fake answers in alphabetical order, so this one comes first.
    bench.reply("&page=2", 200, &format!("[{}]", row("3.5.0", false)));
    bench.later(15 * 60);
    let status = &bench.engine.view().features["updates"];
    assert_eq!((status.failed, status.text.as_str()), (false, "Viperium 3.5.0 è aggiornato"));
}

#[test]
fn an_update_cut_by_the_pc_is_put_back() {
    let mut bench = started();
    bench.world.borrow_mut().replies.clear();
    let addons = bench.file("Interface/AddOns");
    fs::rename(addons.join("Viperium"), addons.join("Viperium.vecchio")).unwrap();
    bench.later(5);
    assert_eq!(bench.engine.view().installed.as_deref(), Some("3.5.0"), "also without network");
    // What is left of an uninstalled addon does not come back.
    fs::rename(addons.join("Viperium"), addons.join("Viperium.tolto")).unwrap();
    bench.later(5);
    assert!(!addons.join("Viperium").exists());
}

#[test]
fn a_package_that_cannot_be_put_in_place_is_downloaded_once() {
    let mut bench = started();
    bench.publish(&[("3.6.0", "")]);
    // A file in the place of a folder: it cannot be emptied.
    let blocked = bench.file("Interface/AddOns/Viperium.vecchio");
    fs::write(&blocked, "").unwrap();
    let mut downloads = Vec::new();
    for _ in 0..3 {
        bench.later(900);
        assert!(bench.engine.view().features["updates"].failed);
        downloads.push(bench.requests().iter().filter(|line| line.ends_with(".zip")).count());
    }
    assert_eq!(downloads, [1, 0, 0]);
    fs::remove_file(&blocked).unwrap();
    bench.later(900);
    assert_eq!(bench.engine.view().installed.as_deref(), Some("3.6.0"));
    // A copy of who develops the addon needs no package at all.
    bench.requests();
    bench.publish(&[("3.7.0", "")]);
    fs::create_dir(bench.file("Interface/AddOns/Viperium/.git")).unwrap();
    bench.later(900);
    assert!(bench.engine.view().features["updates"].text.contains("sviluppo"));
    assert!(!bench.requests().iter().any(|line| line.contains(".zip")));
}

#[test]
fn who_updates_the_addon_by_hand_hears_of_a_new_app() {
    let mut bench = started();
    bench.later(1);
    bench.engine.take_app_manifest();
    bench.toggle("updates", false);
    bench.publish(&[("3.6.0", "")]);
    for wait in [1, 15 * 60] {
        bench.later(wait);
        assert!(bench.engine.take_app_manifest().is_some(), "after {wait} s");
    }
    let view = bench.engine.view();
    assert_eq!(view.installed.as_deref(), Some("3.5.0"));
    assert_eq!(view.features["updates"], Status { on: false, failed: false, text: String::new() });
    bench.requests();
    bench.later(60);
    assert!(bench.requests().is_empty());
}

#[test]
fn the_disk_of_the_game_may_appear_after_the_app() {
    let mut bench = started();
    let (place, away) = (bench.root.path().join("World of Warcraft"), bench.root.path().join("via"));
    fs::rename(&place, &away).unwrap();
    let key = bench.engine.key.clone();
    bench.engine = Bench::engine(&bench.root, &bench.world, &key);
    assert!(!bench.engine.locate());
    bench.later(5);
    assert_eq!(bench.engine.view().installed, None);
    fs::rename(&away, &place).unwrap();
    bench.requests();
    bench.later(5);
    assert_eq!(bench.engine.view().installed.as_deref(), Some("3.5.0"));
    assert!(!bench.requests().is_empty());
}

#[test]
fn another_game_folder_gets_what_the_app_knows() {
    let mut bench = signed_in();
    bench.save_calendar(bench.world.borrow().now + 40_000);
    bench.later(30);
    assert!(bench.engine.view().next.is_some());
    let other = tempfile::tempdir().unwrap();
    let addons = other.path().join("_forever_/Interface/AddOns");
    release::install(&addon("3.5.0"), release::Version(3, 5, 0), &addons, false).unwrap();
    bench.engine.command(Command::Folder(other.path().into())).unwrap();
    bench.later(5);
    let written = fs::read_to_string(addons.join("Viperium_Dati/Dati.lua")).unwrap_or_default();
    assert!(written.contains("name = \"Alba\""), "{written}");
    assert_eq!(bench.engine.view().next, None, "the calendar was of the other folder");
}

#[test]
fn an_uninstalled_addon_leaves_nothing_in_the_game() {
    let mut bench = signed_in();
    let addons = bench.file("Interface/AddOns");
    bench.engine.command(Command::Uninstall { data: false }).unwrap();
    // "Togli anche questa app" ends the access after the addon is gone.
    bench.engine.command(Command::SignOut).unwrap();
    assert_eq!(fs::read_dir(&addons).unwrap().count(), 0);
    // The addon hears of it when it comes back.
    bench.engine.command(Command::Install).unwrap();
    assert!(bench.data().contains("name = \"\" }"), "{}", bench.data());
}

#[test]
fn goes_on_when_the_clock_of_the_pc_goes_back() {
    let mut bench = started();
    bench.later(5);
    bench.world.borrow_mut().now -= 86_400;
    bench.world.borrow_mut().programs = vec!["WowForever.exe".into()];
    bench.publish(&[("3.6.0", "")]);
    bench.later(5);
    let view = bench.engine.view();
    assert_eq!((view.installed.as_deref(), view.playing), (Some("3.6.0"), true));
}

#[test]
fn a_suspension_is_remembered_without_github() {
    let mut bench = started();
    bench.engine.settings.server = SERVER.into();
    bench.reply("/widget.json", 200, r#"{"id":"1","name":"Gilda","members":[]}"#);
    bench.toggle("discord", true);
    bench.publish(&[("3.5.0", "SOSPESA: non parte")]);
    bench.later(6 * 3600);
    assert!(bench.data().contains("non parte"));
    bench.reply("/releases?", 403, "");
    bench.engine = Bench::engine(&bench.root, &bench.world, "x");
    bench.later(60);
    assert!(bench.data().contains("Gilda") && bench.data().contains("non parte"), "{}", bench.data());
    assert_eq!(bench.engine.view().suspended.as_deref(), Some("non parte"));
}

#[test]
fn a_file_caught_while_the_game_writes_it_is_read_when_it_changes() {
    let mut bench = started();
    let now = bench.world.borrow().now;
    let file = bench.file("WTF/Account/ACC/SavedVariables/Viperium.lua");
    let saved = |start: u64| {
        bench.save_calendar(start);
        fs::read(&file).unwrap()
    };
    let (first, second, third) = (saved(now + 40_000), saved(now + 50_000), saved(now + 60_000));
    let cut = |text: &[u8]| [&text[..text.len() - 3], b"   "].concat();
    let time = SystemTime::now();
    for (text, second_of_clock, expected) in [
        (first.clone(), 0, 40_000),
        // Half written: what the file said before stays.
        (second[..second.len() - 3].to_vec(), 1, 40_000),
        // The clock of the files is coarse: the length tells that it is whole.
        (second.clone(), 1, 50_000),
        // A broken file is not read again every few seconds.
        (cut(&third), 2, 50_000),
        (third.clone(), 2, 50_000),
        (third, 3, 60_000),
    ] {
        fs::write(&file, text).unwrap();
        let stamp = time + std::time::Duration::from_secs(second_of_clock);
        fs::File::options().write(true).open(&file).unwrap().set_modified(stamp).unwrap();
        bench.later(5);
        assert_eq!(bench.engine.view().next.map(|event| event.start - now), Some(expected));
    }
}

#[test]
fn an_access_without_a_name_can_be_given_up() {
    let mut bench = started();
    bench.engine.settings.server = SERVER.into();
    bench.reply("/oauth2/token", 200, TOKEN);
    bench.reply("/member", 500, "");
    assert!(bench.engine.command(grant()).is_err());
    let state = |bench: &Bench| bench.engine.view().discord_me.unwrap().state;
    assert_eq!(state(&bench), Access::Waiting);
    // "Annulla" in the window.
    bench.engine.command(Command::Waiting(false)).unwrap();
    assert_eq!(state(&bench), Access::Out);
    assert!(bench.requests().iter().any(|line| line.ends_with("/oauth2/token/revoke")));
}
