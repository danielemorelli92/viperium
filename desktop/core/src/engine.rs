//! Runs the features and the commands of the window, one at a time. Each
//! feature is a file in `features` and a line in `features::all`; it can be
//! removed without touching the others.

use crate::account::{Account, Grant, CLIENT};
use crate::events::{self, Export, Published};
use crate::feed::{self, Feed, Me};
use crate::links::{self, Channel};
use crate::presence::{valid_id, Presence};
use crate::reminders::Announced;
use crate::wow::Client;
use crate::{features, io, release, Result};
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::time::SystemTime;

/// An answer from the network: the status code and the body.
pub struct Reply {
    pub status: u16,
    pub body: Vec<u8>,
}

impl Reply {
    pub fn text(&self) -> String {
        String::from_utf8_lossy(&self.body).into_owned()
    }
}

pub enum Method {
    Get,
    Post(serde_json::Value),
    Patch(serde_json::Value),
    Put,
    /// Fields of a form, for the tokens of Discord.
    Form(Vec<(&'static str, String)>),
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Secret {
    Webhook,
    Bot,
    /// The access of the player with Discord.
    Account,
}

/// What the computer offers to the features.
pub trait System {
    fn now(&self) -> u64;
    /// `token` goes in the authorization header, never in an error text.
    fn request(&self, method: Method, url: &str, token: Option<&str>) -> Result<Reply>;
    fn secret(&self, name: Secret) -> Option<String>;
    /// An empty text removes the secret.
    fn set_secret(&self, name: Secret, value: &str) -> Result<()>;
    /// Folders where the game may be, as the computer knows them.
    fn hints(&self) -> Vec<PathBuf>;
    /// Names of the running programs, or an error when they cannot be read.
    fn programs(&self) -> Result<Vec<String>>;
    fn notify(&self, title: &str, text: &str);
    /// Name of the program whose window is in front.
    fn front(&self) -> Option<String>;
    /// Tells of an installed version over the window of the game, for a few
    /// seconds: Windows holds back its own notices while a game fills the screen.
    fn tell_over_game(&self, version: &str, restart: bool);
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Settings {
    pub folder: Option<PathBuf>,
    /// Set by the first installation: nothing runs before the user asks.
    pub started: bool,
    /// Whether the versions for the testers are wanted too.
    pub trials: bool,
    /// Features the user turned on or off, by name.
    pub features: BTreeMap<String, bool>,
    /// The identifier of the Discord server.
    pub server: String,
    /// Minutes between the notice and the event.
    pub lead: u64,
    pub only_mine: bool,
    /// Whether the app starts with the PC. Kept here too because installing the
    /// app again removes what Windows knows of it.
    pub autostart: bool,
    /// Whether a new version of the app installs itself, without a click.
    pub app_updates: bool,
    /// Whether a new version is told over the game too.
    pub over_game: bool,
}

impl Default for Settings {
    fn default() -> Self {
        Settings {
            folder: None,
            started: false,
            trials: false,
            features: BTreeMap::new(),
            server: String::new(),
            lead: 30,
            only_mine: true,
            autostart: true,
            app_updates: false,
            over_game: true,
        }
    }
}

/// What the features remember between two runs.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Memory {
    pub published: Published,
    pub announced: Announced,
    pub update: Option<Update>,
    pub account: Option<Account>,
    /// Suspended versions of the addon, as last read.
    pub suspended: BTreeMap<String, String>,
}

/// The last version put in place, shown with its news.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Update {
    pub at: u64,
    pub version: String,
    pub notes: Vec<String>,
    /// The game was open, so the new version waits for a reload.
    pub reload: bool,
    /// It also added files or pictures: the game sees them only when it starts.
    #[serde(default)]
    pub restart: bool,
    /// Told over the game, or no longer to be told. One noted by an app before
    /// 0.3.16 may have been loaded long ago.
    #[serde(default = "yes")]
    pub told: bool,
}

fn yes() -> bool {
    true
}

/// What a feature reports: a line for the window and when to run again.
pub struct Outcome {
    pub text: String,
    pub again: u64,
}

pub trait Feature {
    fn name(&self) -> &'static str;
    /// Whether it is on before the user chooses.
    fn starts_on(&self) -> bool;
    fn run(&mut self, context: &mut Context) -> Result<Outcome>;
    /// Runs once when the user turns the feature off.
    fn stop(&mut self, _context: &mut Context) {}
}

/// Everything a feature may use.
pub struct Context<'a> {
    pub system: &'a dyn System,
    pub settings: &'a Settings,
    pub client: &'a Client,
    pub playing: bool,
    pub now: u64,
    pub calendar: &'a Export,
    pub store: &'a Path,
    pub memory: &'a mut Memory,
    pub feed: &'a mut Feed,
    /// Where the updater of the app finds its next version.
    pub app: &'a mut Option<String>,
    /// The key that signs the packages, empty in a build without one.
    pub key: &'a str,
}

impl Context<'_> {
    /// Whether the user turned on a feature that starts off.
    pub fn chosen(&self, feature: &str) -> bool {
        self.settings.features.get(feature) == Some(&true)
    }
}

#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Status {
    pub on: bool,
    pub failed: bool,
    pub text: String,
}

/// Whether the player gave the access with Discord.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Access {
    Out,
    /// The page of Discord is open in the browser, or the name is being read.
    Waiting,
    In,
    /// The access is there, but the player is not on the server of the guild.
    Stranger,
}

#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct DiscordMe {
    pub state: Access,
    pub name: String,
}

/// What the window shows.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct View {
    pub folder: Option<PathBuf>,
    pub installed: Option<String>,
    pub playing: bool,
    pub features: BTreeMap<&'static str, Status>,
    pub settings: Settings,
    /// The build knows the Discord server: the user need not write it.
    pub server_known: bool,
    pub webhook: bool,
    pub bot: bool,
    pub update: Option<Update>,
    /// Why the installed version is suspended.
    pub suspended: Option<String>,
    /// Who the player is on Discord; absent when the build cannot ask.
    pub discord_me: Option<DiscordMe>,
    /// The addresses of the guild's channels.
    pub links: BTreeMap<Channel, String>,
    /// Who is on Discord, as last read.
    pub presence: Option<Presence>,
    /// The first event of the calendar still to come.
    pub next: Option<Next>,
}

/// An event of the calendar, for the window.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Next {
    pub title: String,
    pub start: u64,
    pub location: String,
}

pub enum Command {
    Folder(PathBuf),
    /// The window was opened: new versions are looked for at the next tick.
    Refresh,
    Install,
    Uninstall { data: bool },
    Toggle { feature: String, on: bool },
    Options { server: String, lead: u64, only_mine: bool, trials: bool, app_updates: bool, over_game: bool },
    SetSecret { name: Secret, value: String },
    /// The browser opened on the page of Discord, or the user gave up.
    Waiting(bool),
    SignIn(Grant),
    SignOut,
    Autostart(bool),
    /// Goes on with the settings that another copy of the app left in a folder.
    Import(PathBuf),
}

struct Slot {
    feature: Box<dyn Feature>,
    due: u64,
    status: Status,
}

pub struct Engine {
    system: Box<dyn System>,
    store: PathBuf,
    key: String,
    server: String,
    /// The user is on the page of Discord.
    waiting: bool,
    settings: Settings,
    memory: Memory,
    client: Option<Client>,
    slots: Vec<Slot>,
    feed: Feed,
    app_manifest: Option<String>,
    playing: bool,
    played_at: u64,
    ticked_at: u64,
    /// What each saved file said, with its time and length when it was read.
    exports: BTreeMap<PathBuf, ((SystemTime, u64), Export)>,
    calendar: Export,
    /// The memory or the feed could not be written: the next run tries again.
    unsaved: bool,
}

/// How often the list of programs is read.
const GAME_CHECK: u64 = 20;
/// How long a feature waits after an error.
const RETRY: u64 = 300;
const PLAYING: &str =
    "Chiudi World of Warcraft e riprova: finché è aperto, il gioco riscrive i dati salvati";
const NO_FOLDER: &str = "Prima indica la cartella di World of Warcraft";

fn load<T: Default + for<'a> Deserialize<'a>>(file: &Path) -> T {
    fs::read(file).ok().and_then(|text| serde_json::from_slice(&text).ok()).unwrap_or_default()
}

fn store<T: Serialize>(file: &Path, value: &T) -> Result<()> {
    let text = serde_json::to_vec_pretty(value).map_err(|e| e.to_string())?;
    feed::replace(file, &text)
}

impl Engine {
    /// `store` is the folder of the app; `key` verifies the packages; `server`
    /// is the Discord server of the guild, or empty.
    pub fn new(system: Box<dyn System>, store: PathBuf, key: &str, server: &str, app: &str) -> Result<Engine> {
        fs::create_dir_all(&store).map_err(|e| io("Cartella dell'app", e))?;
        let settings: Settings = load(&store.join("impostazioni.json"));
        let client = settings.folder.as_deref().and_then(Client::open);
        let slots = features::all(server)
            .into_iter()
            .map(|feature| {
                let on = settings.features.get(feature.name()).copied().unwrap_or(feature.starts_on());
                Slot { feature, due: 0, status: Status { on, failed: false, text: String::new() } }
            })
            .collect();
        let memory: Memory = load(&store.join("memoria.json"));
        let me = memory.account.as_ref().map(|known| Me { at: known.changed, name: known.name.clone() });
        let suspended = memory.suspended.clone();
        let mut engine = Engine {
            memory,
            system,
            store,
            key: key.to_string(),
            server: server.to_string(),
            waiting: false,
            settings,
            client,
            slots,
            feed: Feed { app: app.to_string(), me, suspended, ..Feed::default() },
            app_manifest: None,
            playing: false,
            played_at: 0,
            ticked_at: 0,
            exports: BTreeMap::new(),
            calendar: Export::default(),
            unsaved: false,
        };
        // What it left for the game goes away at the first run.
        engine.unsaved = engine.forget_missing_features();
        if engine.unsaved {
            engine.save_settings()?;
        }
        Ok(engine)
    }

    /// The choices about features that this version does not have. They do not
    /// come back on by themselves with a later version.
    fn forget_missing_features(&mut self) -> bool {
        let before = self.settings.features.len();
        let slots = &self.slots;
        self.settings.features.retain(|name, _| slots.iter().any(|slot| slot.feature.name() == name));
        self.settings.features.len() != before
    }

    /// Looks for the game when no folder is known. Returns whether one is.
    pub fn locate(&mut self) -> bool {
        if self.client.is_none() {
            if let Some(client) = Client::find(&self.system.hints()) {
                let _ = self.choose(client);
            }
        }
        self.client.is_some()
    }

    fn choose(&mut self, client: Client) -> Result<()> {
        self.settings.folder = Some(client.root.clone());
        self.client = Some(client);
        self.exports.clear();
        self.calendar = Export::default();
        // The addon in the new folder knows nothing yet.
        self.unsaved = true;
        self.wake();
        self.save_settings()
    }

    fn save_settings(&self) -> Result<()> {
        store(&self.store.join("impostazioni.json"), &self.settings)
    }

    fn wake(&mut self) {
        for slot in &mut self.slots {
            slot.due = 0;
        }
    }

    /// Without a readable list of programs the game counts as running.
    fn look_for_game(&mut self, now: u64) {
        let Some(client) = &self.client else { return };
        self.playing = self.system.programs().map_or(true, |list| client.runs_in(&list));
        self.played_at = now;
    }

    fn read_calendar(&mut self) {
        let Some(client) = &self.client else { return };
        let files = client.saved_variables().unwrap_or_default();
        let mut changed = self.exports.len() != files.len();
        self.exports.retain(|path, _| files.iter().any(|(_, file)| file == path));
        for (_, file) in files {
            let Ok(stamp) = fs::metadata(&file).and_then(|m| Ok((m.modified()?, m.len()))) else { continue };
            let known = self.exports.get(&file);
            if known.is_some_and(|(seen, _)| *seen == stamp) {
                continue;
            }
            let Ok(text) = fs::read(&file) else { continue };
            let export = match events::read_export(&text) {
                Ok(export) => export.unwrap_or_default(),
                // Caught while the game writes it: whole, it has another length.
                Err(_) => known.map(|(_, export)| export.clone()).unwrap_or_default(),
            };
            self.exports.insert(file, (stamp, export));
            changed = true;
        }
        if changed {
            self.calendar = events::merge(self.exports.values().map(|(_, export)| export.clone()).collect());
        }
    }

    /// Runs the features that are due. The caller calls it every few seconds.
    pub fn tick(&mut self) {
        let now = self.system.now();
        if self.client.is_none() {
            // The disk of the game may be ready only after the app.
            self.client = self.settings.folder.as_deref().and_then(Client::open);
        }
        let Some(addons) = self.client.as_ref().map(Client::addons) else { return };
        if now < self.ticked_at {
            // The clock of the PC went back: nothing waits for the old time.
            self.played_at = 0;
            self.wake();
        }
        self.ticked_at = now;
        if now >= self.played_at + GAME_CHECK {
            self.look_for_game(now);
        }
        if !self.settings.started {
            return;
        }
        let _ = release::recover(&addons);
        if !self.playing {
            let _ = release::tidy(&addons);
            // The next start of the game reads everything.
            if let Some(update) = self.memory.update.as_mut().filter(|update| update.reload) {
                update.reload = false;
                self.unsaved = true;
            }
        }
        if self.installed().is_none() {
            return;
        }
        // Before the features: an app that renews itself right after this update
        // tells it at its next start.
        self.tell_in_game();
        self.read_calendar();
        for index in 0..self.slots.len() {
            if now < self.slots[index].due {
                continue;
            }
            if self.slots[index].status.on {
                let _ = self.run(index);
            } else if self.slots[index].feature.name() == features::updates::NAME {
                // The app has versions of its own, also for who updates the addon by hand.
                self.slots[index].due = now + features::updates::CHECK;
                let _ = self.with(index, |_, context| features::updates::look_for_app(context));
            }
        }
    }

    /// Once for each version, as soon as the window of the game is in front.
    fn tell_in_game(&mut self) {
        let Some(client) = self.client.as_ref().filter(|_| self.playing && self.settings.over_game) else { return };
        let Some(update) = self.memory.update.as_mut().filter(|update| update.reload && !update.told) else { return };
        if self.system.front().is_some_and(|name| client.runs_in(&[name])) {
            update.told = true;
            self.system.tell_over_game(&update.version, update.restart);
            self.unsaved |= store(&self.store.join("memoria.json"), &self.memory).is_err();
        }
    }

    pub fn installed(&self) -> Option<release::Version> {
        release::installed(&self.client.as_ref()?.addons())
    }

    fn run(&mut self, index: usize) -> Result<()> {
        // A file that cannot be written counts as a failure of the feature, so the
        // window tells it and the network is not asked again every few seconds.
        let outcome = self.with(index, |feature, context| feature.run(context)).and_then(|outcome| outcome);
        let slot = &mut self.slots[index];
        let (failed, text, again) = match outcome {
            Ok(outcome) => (false, outcome.text, outcome.again),
            Err(text) => (true, text, RETRY),
        };
        slot.status = Status { on: slot.status.on, failed, text: text.clone() };
        slot.due = self.system.now() + again;
        if failed {
            Err(text)
        } else {
            Ok(())
        }
    }

    /// Gives a feature its context, then saves what it changed.
    fn with<T>(&mut self, index: usize, run: impl FnOnce(&mut dyn Feature, &mut Context) -> T) -> Result<T> {
        let client = self.client.as_ref().ok_or(NO_FOLDER)?;
        let (memory, feed) = (self.memory.clone(), self.feed.clone());
        let unsaved = std::mem::replace(&mut self.unsaved, true);
        let now = self.system.now();
        let result = run(
            self.slots[index].feature.as_mut(),
            &mut Context {
                system: self.system.as_ref(),
                settings: &self.settings,
                client,
                playing: self.playing,
                now,
                calendar: &self.calendar,
                store: &self.store,
                memory: &mut self.memory,
                feed: &mut self.feed,
                app: &mut self.app_manifest,
                key: &self.key,
            },
        );
        if unsaved || self.memory != memory {
            store(&self.store.join("memoria.json"), &self.memory)?;
        }
        let mut waits = false;
        if unsaved || self.feed != feed {
            let addons = client.addons();
            // Without the addon nobody reads the feed: it waits for the installation.
            waits = !self.feed.is_empty() && release::installed(&addons).is_none();
            self.feed.written = now;
            if waits || self.feed.is_empty() {
                feed::remove(&addons)?;
            } else {
                self.feed.save(&addons)?;
            }
        }
        self.unsaved = waits;
        Ok(result)
    }

    fn slot(&self, name: &str) -> Result<usize> {
        self.slots
            .iter()
            .position(|slot| slot.feature.name() == name)
            .ok_or_else(|| format!("Funzione sconosciuta: {name}"))
    }

    /// Leaves a feature off until the user turns it on.
    pub fn wait_for_user(&mut self, feature: &str) -> Result<()> {
        let index = self.slot(feature)?;
        if !self.settings.features.contains_key(feature) {
            self.slots[index].status.on = false;
        }
        Ok(())
    }

    /// Carries out a request of the window.
    pub fn command(&mut self, command: Command) -> Result<()> {
        match command {
            Command::Folder(path) => {
                let client = Client::near(&path)
                    .ok_or("Qui non c'è World of Warcraft: Forever. Scegli la cartella «World of Warcraft», quella con dentro «_forever_»")?;
                self.choose(client)
            }
            Command::Install => {
                let index = self.slot(features::updates::NAME)?;
                self.look_for_game(self.system.now());
                // A new object forgets the last check, so this one is immediate.
                self.slots[index].feature = Box::new(features::updates::Updates::asked());
                self.run(index)?;
                self.settings.started = true;
                self.wake();
                self.save_settings()
            }
            Command::Refresh => {
                let index = self.slot(features::updates::NAME)?;
                self.slots[index].due = 0;
                Ok(())
            }
            Command::Autostart(on) => {
                self.settings.autostart = on;
                self.save_settings()
            }
            Command::Waiting(on) => {
                self.waiting = on;
                // The browser is done and only the name is missing: that access is given up.
                let nameless = self.memory.account.is_none() && self.system.secret(Secret::Account).is_some();
                if !on && nameless {
                    return self.command(Command::SignOut);
                }
                Ok(())
            }
            Command::SignIn(grant) => {
                self.waiting = false;
                let index = self.slot(features::account::NAME)?;
                let server = features::account::Account { server: self.server.clone(), grant: Some(grant) };
                self.slots[index].feature = Box::new(server);
                self.run(index)
            }
            Command::SignOut => {
                self.waiting = false;
                let index = self.slot(features::account::NAME)?;
                let told = self.with(index, |feature, context| feature.stop(context));
                self.system.set_secret(Secret::Account, "")?;
                // Gone also when the folder of the game could not be written.
                told
            }
            Command::Uninstall { data } => self.uninstall(data),
            Command::Import(folder) => self.import(&folder),
            Command::Toggle { feature, on } => {
                let index = self.slot(&feature)?;
                self.slots[index].status = Status { on, failed: false, text: String::new() };
                self.settings.features.insert(feature, on);
                self.save_settings()?;
                self.wake();
                if !on && self.client.is_some() {
                    self.with(index, |feature, context| feature.stop(context))?;
                }
                Ok(())
            }
            Command::Options { server, lead, only_mine, trials, app_updates, over_game } => {
                let server = server.trim().to_string();
                if !server.is_empty() && !valid_id(&server) {
                    return Err("L'ID del server Discord è un numero di 17-20 cifre".into());
                }
                self.settings.server = server;
                self.settings.lead = lead.clamp(5, 24 * 60);
                self.settings.only_mine = only_mine;
                self.settings.trials = trials;
                self.settings.app_updates = app_updates;
                self.settings.over_game = over_game;
                self.wake();
                self.save_settings()
            }
            Command::SetSecret { name, value } => {
                let value = match (name, value.trim()) {
                    (_, "") => String::new(),
                    (Secret::Account, _) => return Err("L'accesso si fa dal browser".into()),
                    (Secret::Webhook, url) => events::webhook(url)?,
                    (Secret::Bot, token) => {
                        let plain = token.bytes().all(|b| b.is_ascii_alphanumeric() || b"._-".contains(&b));
                        if !plain || !(50..=120).contains(&token.len()) {
                            return Err("Il token del bot non è valido: copialo di nuovo da Discord".into());
                        }
                        token.to_string()
                    }
                };
                self.system.set_secret(name, &value)?;
                self.wake();
                Ok(())
            }
        }
    }

    fn import(&mut self, folder: &Path) -> Result<()> {
        let settings = folder.join("impostazioni.json");
        if !settings.is_file() {
            return Ok(());
        }
        let known = std::mem::replace(&mut self.settings, load(&settings));
        self.unsaved |= self.forget_missing_features();
        self.memory = load(&folder.join("memoria.json"));
        store(&self.store.join("memoria.json"), &self.memory)?;
        for slot in &mut self.slots {
            // Written down, so that what ran there goes on here whatever this copy starts with.
            let name = slot.feature.name().to_string();
            let on = *self.settings.features.entry(name).or_insert(slot.feature.starts_on());
            slot.status = Status { on, failed: false, text: String::new() };
        }
        match self.settings.folder.as_deref().and_then(Client::open) {
            Some(client) => self.choose(client),
            None => {
                self.settings.folder = known.folder;
                self.wake();
                self.save_settings()
            }
        }
    }

    fn uninstall(&mut self, data: bool) -> Result<()> {
        let now = self.system.now();
        self.look_for_game(now);
        let client = self.client.as_ref().ok_or(NO_FOLDER)?;
        if data && self.playing {
            return Err(PLAYING.into());
        }
        release::uninstall(&client.addons())?;
        feed::remove(&client.addons())?;
        if data {
            client.delete_saved()?;
        }
        self.feed = Feed { app: self.feed.app.clone(), ..Feed::default() };
        for slot in &mut self.slots {
            slot.status.failed = false;
            slot.status.text.clear();
        }
        self.memory.update = None;
        self.memory.suspended.clear();
        store(&self.store.join("memoria.json"), &self.memory)?;
        self.settings.started = false;
        self.save_settings()
    }

    /// Where the updater of the app looks. Given once after each check of the
    /// addon, so the two are always looked for together.
    pub fn take_app_manifest(&mut self) -> Option<String> {
        self.app_manifest.take()
    }

    fn discord_me(&self) -> Option<DiscordMe> {
        let server = if self.server.is_empty() { &self.settings.server } else { &self.server };
        if CLIENT.is_empty() || !valid_id(server) {
            return None;
        }
        let name = self.memory.account.as_ref().map_or("", |known| known.name.as_str());
        let state = if self.waiting {
            Access::Waiting
        } else if self.system.secret(Secret::Account).is_none() {
            Access::Out
        } else if self.memory.account.is_none() {
            Access::Waiting
        } else if name.is_empty() {
            Access::Stranger
        } else {
            Access::In
        };
        let name = if state == Access::In { name.to_string() } else { String::new() };
        Some(DiscordMe { state, name })
    }

    pub fn view(&self) -> View {
        let installed = self.installed().map(|version| version.to_string());
        View {
            folder: self.settings.folder.clone(),
            playing: self.playing,
            features: self.slots.iter().map(|slot| (slot.feature.name(), slot.status.clone())).collect(),
            settings: self.settings.clone(),
            server_known: !self.server.is_empty(),
            webhook: self.system.secret(Secret::Webhook).is_some(),
            bot: self.system.secret(Secret::Bot).is_some(),
            update: self.memory.update.clone(),
            suspended: installed.as_ref().and_then(|version| self.feed.suspended.get(version).cloned()),
            discord_me: self.discord_me(),
            links: links::addresses(&self.calendar.links),
            presence: self.feed.presence.clone(),
            next: self.calendar.next(self.system.now()).map(|event| Next {
                title: event.title.clone(),
                start: event.start,
                location: event.location.clone(),
            }),
            installed,
        }
    }
}

#[cfg(test)]
#[path = "engine_tests.rs"]
mod tests;
