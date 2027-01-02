//! The window, the icon near the clock and the thread that runs the features.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod banner;
mod signin;
mod store;
mod system;

use serde::{Deserialize, Serialize};
use std::fs;
use std::future::Future;
use std::path::PathBuf;
use std::sync::mpsc::{channel, RecvTimeoutError, Sender};
use std::sync::atomic::AtomicU32;
use std::sync::Mutex;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};
use tauri::menu::{Menu, MenuItem};
use tauri::tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent};
use tauri::{AppHandle, Emitter, Manager, State, WebviewUrl, WebviewWindowBuilder, WindowEvent};
use tauri_plugin_autostart::ManagerExt;
use tauri_plugin_dialog::DialogExt;
use tauri_plugin_updater::{Update, UpdaterExt};
use viperium_desktop_core::engine::{Command, Engine, Secret, View};
use viperium_desktop_core::guides;
use viperium_desktop_core::links::{self, Channel};
use viperium_desktop_core::wow::Client;
use viperium_desktop_core::Result;

/// The public key of the packages, given by the release workflow.
const KEY: Option<&str> = option_env!("VIPERIUM_UPDATE_PUBKEY");
/// The Discord server of the guild, given by the release workflow.
const SERVER: Option<&str> = option_env!("VIPERIUM_DISCORD_SERVER");
const HIDDEN: &str = "--background";
/// Left before an update accepted in the window.
const RENEWED: &str = "app-aggiornata";
/// Left before an update without a click: the new version opens no window.
const QUIET: &str = "riavvio-nascosto";
/// Added to the identifier of the app from the Store, so that it can open beside
/// the one downloaded from GitHub and offer to replace it.
const APART: &str = ".store";
const TICK: Duration = Duration::from_secs(5);
/// How long the app waits for its own manifest and for its installer. Without a
/// limit a connection lost while the PC sleeps would stop the features forever.
const CHECKING: Duration = Duration::from_secs(60);
const DOWNLOADING: Duration = Duration::from_secs(600);

const ASKING_STORE: Duration = Duration::from_secs(3600);
/// After a search that failed.
const ASKING_AGAIN: Duration = Duration::from_secs(600);
/// How long an update of the Store takes to open the app again.
const COMING_BACK: Duration = Duration::from_secs(900);

struct Request {
    command: Command,
    answer: Sender<Result<()>>,
}

/// A newer version of the app, from where this copy came.
#[derive(Clone)]
enum Found {
    Release(Box<Update>),
    /// The Store gives no news of it.
    Store(String),
}

impl Found {
    fn version(&self) -> &str {
        match self {
            Found::Release(update) => &update.version,
            Found::Store(version) => version,
        }
    }

    fn notes(&self) -> Vec<String> {
        let body = match self {
            Found::Release(update) => update.body.as_deref(),
            Found::Store(_) => None,
        };
        body.unwrap_or_default().lines().map(|line| line.trim_start_matches("- ").into()).collect()
    }
}

struct Shared {
    requests: Mutex<Sender<Request>>,
    view: Mutex<Option<View>>,
    update: Mutex<Option<Found>>,
    /// Counts the accesses with Discord: an older one stops waiting.
    attempt: AtomicU32,
    since: u64,
    check: Mutex<Option<Check>>,
    /// The last accepted version was not installed.
    missed: Option<String>,
    folder: PathBuf,
    /// Where the app downloaded from GitHub keeps its settings.
    downloaded: PathBuf,
}

/// What the window receives.
#[derive(Clone, Serialize)]
struct Page {
    app: &'static str,
    /// Empty while the game folder is being searched.
    view: Option<View>,
    autostart: bool,
    /// A newer version of the app that waits for the user's consent.
    update: Option<NewVersion>,
    /// The last accepted version was not installed.
    missed: Option<String>,
    /// When the app started, in seconds.
    since: u64,
    check: Option<Check>,
    /// The Store updates this copy of the app.
    store: bool,
    /// The app downloaded from GitHub is still here, beside the one of the Store.
    downloaded: bool,
}

/// The last time the app looked for its own new version, always shown so that a
/// picture of the window tells what happened.
#[derive(Clone, Serialize)]
struct Check {
    at: u64,
    /// Why it failed.
    error: Option<String>,
}

fn now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |time| time.as_secs())
}

#[derive(Clone, Serialize)]
struct NewVersion {
    version: String,
    notes: Vec<String>,
}

#[derive(Deserialize)]
#[serde(tag = "do", rename_all = "snake_case")]
enum Action {
    Install { autostart: Option<bool> },
    Uninstall { data: bool, app: bool },
    Toggle { feature: String, on: bool },
    Options { server: String, lead: u64, only_mine: bool, trials: bool, app_updates: bool, over_game: bool },
    Webhook { value: String },
    Bot { value: String },
    Autostart { on: bool },
    ChooseFolder,
    UpdateApp,
    /// Removes the app downloaded from GitHub and goes on with its settings.
    Replace,
    /// The page of the Store with the updates.
    OpenStore,
    /// The guild's Discord, in its program where there is one, or Telegram.
    OpenLink { channel: Channel },
    SignIn,
    CancelSignIn,
    SignOut,
}

fn page(app: &AppHandle) -> Page {
    let shared = app.state::<Shared>();
    let update = shared.update.lock().unwrap().as_ref().map(|update| NewVersion { version: update.version().into(), notes: update.notes() });
    let view = shared.view.lock().unwrap().clone();
    let check = shared.check.lock().unwrap().clone();
    Page {
        app: env!("CARGO_PKG_VERSION"),
        view,
        update,
        missed: shared.missed.clone(),
        since: shared.since,
        check,
        autostart: starts_with_pc(app),
        store: store::packaged(),
        downloaded: store::downloaded().is_some(),
    }
}

fn starts_with_pc(app: &AppHandle) -> bool {
    if store::packaged() {
        store::starts_with_pc()
    } else {
        app.autolaunch().is_enabled().unwrap_or(false)
    }
}

fn autostart(app: &AppHandle, on: bool) -> Result<()> {
    if starts_with_pc(app) == on {
        return Ok(());
    }
    if store::packaged() {
        return store::start_with_pc(on);
    }
    let launch = app.autolaunch();
    let changed = if on { launch.enable() } else { launch.disable() };
    changed.map_err(|_| "Windows non permette di cambiare l'avvio automatico".into())
}

fn ask(shared: &Shared, command: Command) -> Result<()> {
    let (answer, result) = channel();
    let stopped = || "L'app si è fermata: chiudila e riaprila".to_string();
    shared.requests.lock().unwrap().send(Request { command, answer }).map_err(|_| stopped())?;
    result.recv().map_err(|_| stopped())?
}

#[tauri::command(async)]
fn state(app: AppHandle) -> Page {
    page(&app)
}

#[tauri::command(async)]
fn act(app: AppHandle, shared: State<Shared>, action: Action) -> Result<Page> {
    match action {
        Action::Install { autostart: on } => {
            ask(&shared, Command::Install)?;
            if let Some(on) = on {
                autostart(&app, on)?;
                ask(&shared, Command::Autostart(on))?;
            }
        }
        Action::Uninstall { data, app: whole } => {
            ask(&shared, Command::Uninstall { data })?;
            if whole {
                leave(&app, &shared)?;
            }
        }
        Action::Toggle { feature, on } => ask(&shared, Command::Toggle { feature, on })?,
        Action::Options { server, lead, only_mine, trials, app_updates, over_game } => {
            ask(&shared, Command::Options { server, lead, only_mine, trials, app_updates, over_game })?;
        }
        Action::Webhook { value } => ask(&shared, Command::SetSecret { name: Secret::Webhook, value })?,
        Action::Bot { value } => ask(&shared, Command::SetSecret { name: Secret::Bot, value })?,
        Action::Autostart { on } => {
            autostart(&app, on)?;
            ask(&shared, Command::Autostart(on))?;
        }
        Action::UpdateApp => renew(&app, &shared, RENEWED)?,
        Action::Replace => replace(&app, &shared)?,
        Action::SignIn => signin::start(&app, &shared)?,
        Action::CancelSignIn => signin::cancel(&shared)?,
        Action::SignOut => ask(&shared, Command::SignOut)?,
        Action::OpenStore => store::open("ms-windows-store://downloadsandupdates")?,
        // The window names the channel only: the address comes from the engine.
        Action::OpenLink { channel } => {
            let address = shared.view.lock().unwrap().as_ref().and_then(|view| view.links.get(&channel).cloned());
            let address = address.ok_or("Questo canale non c'è più")?;
            let program = links::in_program(&address).filter(|_| system::has_discord());
            // The browser when Discord is not there or does not open.
            if !program.is_some_and(|program| system::browse(&program).is_ok()) {
                store::open(&address)?;
            }
        }
        Action::ChooseFolder => {
            let folder = app.dialog().file().set_title("Scegli la cartella di World of Warcraft").blocking_pick_folder();
            if let Some(path) = folder.and_then(|folder| folder.into_path().ok()) {
                ask(&shared, Command::Folder(path))?;
            }
        }
    }
    Ok(page(&app))
}

/// The guides of the installed addon, or those that came with the app.
#[tauri::command(async)]
fn read_guides(app: AppHandle, shared: State<Shared>) -> Result<String> {
    let folder = shared.view.lock().unwrap().as_ref().and_then(|view| view.folder.clone());
    let installed = folder.and_then(|folder| Client::open(&folder)).and_then(|client| guides::installed(&client.addons()));
    let own = || String::from_utf8(app.asset_resolver().get("guides.json".into())?.bytes).ok();
    installed.or_else(own).ok_or_else(|| "Le guide non si aprono".into())
}

/// Removes the app downloaded from GitHub. What it knew passes here, unless this
/// app is already in use and has settings of its own.
fn replace(app: &AppHandle, shared: &Shared) -> Result<()> {
    if let Some(downloaded) = store::downloaded() {
        downloaded.remove()?;
    }
    let started = |view: &View| view.settings.started;
    if !shared.view.lock().unwrap().as_ref().is_some_and(started) {
        ask(shared, Command::Import(shared.downloaded.clone()))?;
        let settings = shared.view.lock().unwrap().as_ref().map(|view| view.settings.clone());
        if settings.is_some_and(|settings| settings.started && settings.autostart) {
            autostart(app, true)?;
        }
    }
    Ok(())
}

/// Removes the traces of the app, then hands over to its uninstaller.
fn leave(app: &AppHandle, shared: &Shared) -> Result<()> {
    autostart(app, false)?;
    for name in [Secret::Webhook, Secret::Bot] {
        let _ = ask(shared, Command::SetSecret { name, value: String::new() });
    }
    let _ = ask(shared, Command::SignOut);
    if store::packaged() {
        // Windows removes an app of the Store together with its files.
        store::open("ms-settings:appsfeatures")?;
        app.exit(0);
        return Ok(());
    }
    let program = std::env::current_exe().map_err(|e| e.to_string())?.with_file_name("uninstall.exe");
    std::process::Command::new(program)
        .spawn()
        .map_err(|_| "Il programma di disinstallazione non si apre: toglila da Impostazioni di Windows › App")?;
    app.exit(0);
    Ok(())
}

fn show(app: &AppHandle) {
    // Who opens the window sees at once whether something new is out.
    let (answer, _) = channel();
    let _ = app.state::<Shared>().requests.lock().unwrap().send(Request { command: Command::Refresh, answer });
    if let Some(window) = app.get_webview_window("main") {
        let _ = window.unminimize();
        let _ = window.show();
        let _ = window.set_focus();
        return;
    }
    // The window is made only when it is wanted: hidden, the app stays light.
    let window = WebviewWindowBuilder::new(app, "main", WebviewUrl::default())
        .title("Viperium")
        .inner_size(960.0, 560.0)
        .min_inner_size(760.0, 480.0)
        .center()
        .build();
    if let Ok(window) = window {
        let _ = window.set_focus();
    }
}

/// Tells once where the app goes when its window closes.
fn closed(app: &AppHandle) {
    let shared = app.state::<Shared>();
    let started = shared.view.lock().unwrap().as_ref().is_some_and(|view| view.settings.started);
    if !started {
        // Nothing to look after: the app really closes.
        app.exit(0);
        return;
    }
    let mark = shared.folder.join("chiusura-spiegata");
    if !mark.exists() && fs::write(&mark, "").is_ok() {
        let text = "Resta vicino all'orologio e non disturba. Dall'icona la riapri o la chiudi del tutto.";
        system::notify(app, "Viperium è qui", text);
    }
}

/// Runs the features and the requests of the window, one at a time.
/// `failed` is a version of the app that did not install at the last start.
fn work(app: AppHandle, requests: std::sync::mpsc::Receiver<Request>, failed: Option<String>) -> Result<()> {
    let shared = app.state::<Shared>();
    let computer = Box::new(system::Computer::new(app.clone()));
    let key = KEY.unwrap_or_default();
    let mut engine = Engine::new(computer, shared.folder.clone(), key, SERVER.unwrap_or_default(), env!("CARGO_PKG_VERSION"))?;
    let publish = |engine: &Engine| {
        let view = Some(engine.view());
        let changed = {
            let mut shown = shared.view.lock().unwrap();
            let changed = *shown != view;
            *shown = view;
            changed
        };
        if changed {
            let _ = app.emit("page", page(&app));
        }
    };
    if store::packaged() {
        // It shows the names of other people: the rules of the Store want a yes first.
        engine.wait_for_user("discord")?;
    }
    let settings = engine.view().settings;
    // The Store keeps the entry of Windows when it updates the app.
    if !store::packaged() && settings.started && settings.autostart && !system::starts_with_windows(&app.package_info().name) {
        let _ = app.autolaunch().enable();
    }
    engine.locate();
    publish(&engine);
    let mut try_app = false;
    let mut ask_store = Instant::now();
    loop {
        match requests.recv_timeout(TICK) {
            Ok(Request { command, answer }) => {
                if matches!(command, Command::Refresh) {
                    ask_store = Instant::now();
                }
                let result = engine.command(command);
                publish(&engine);
                let _ = answer.send(result);
            }
            Err(RecvTimeoutError::Timeout) => {
                engine.tick();
                publish(&engine);
                let manifest = if store::packaged() {
                    // The Store answers also when GitHub does not.
                    let due = Instant::now() >= ask_store && engine.view().settings.started;
                    due.then(|| {
                        ask_store = Instant::now() + ASKING_STORE;
                        String::new()
                    })
                } else {
                    engine.take_app_manifest()
                };
                if let Some(manifest) = manifest {
                    let error = look_for_update(&app, &manifest).err().map(|e| e.to_string().chars().take(160).collect());
                    if error.is_some() {
                        ask_store = Instant::now() + ASKING_AGAIN;
                    }
                    *shared.check.lock().unwrap() = Some(Check { at: now(), error });
                    try_app = true;
                    let _ = app.emit("page", page(&app));
                }
                // Once for each check, and never under the eyes of who is using the window.
                if try_app && !banner::showing() && app.get_webview_window("main").is_none() && updates_itself(&shared) {
                    try_app = false;
                    let found = shared.update.lock().unwrap().as_ref().map(|update| update.version().to_string());
                    // One that failed waits for a click, or it would start again forever.
                    if found.is_some() && found != failed {
                        let _ = renew(&app, &shared, QUIET);
                    }
                }
            }
            Err(RecvTimeoutError::Disconnected) => return Ok(()),
        }
    }
}

/// Whether the user lets the app install its new versions without a click. For
/// the copy of the Store the choice is in the Store.
fn updates_itself(shared: &Shared) -> bool {
    if store::packaged() {
        return store::updates_itself();
    }
    shared.view.lock().unwrap().as_ref().is_some_and(|view| view.settings.app_updates)
}

/// Finds a newer version of the app. The user installs it from the window,
/// unless the app may do it alone.
fn look_for_update(app: &AppHandle, manifest: &str) -> std::result::Result<(), Box<dyn std::error::Error>> {
    let found = if store::packaged() {
        store::look_for_update()?.map(Found::Store)
    } else {
        let updater = app
            .updater_builder()
            .pubkey(KEY.unwrap_or_default())
            .endpoints(vec![manifest.parse()?])?
            .timeout(CHECKING)
            .build()?;
        tauri::async_runtime::block_on(updater.check())?.map(|update| Found::Release(Box::new(update)))
    };
    let shared = app.state::<Shared>();
    let version = found.as_ref().map(|update| update.version().to_string());
    *shared.update.lock().unwrap() = found;
    let mark = shared.folder.join("app-annunciata");
    if let Some(version) = version.filter(|version| fs::read_to_string(&mark).ok().as_ref() != Some(version)) {
        // Who never opens the window hears of it once for each version.
        if app.get_webview_window("main").is_none() && !updates_itself(&shared) {
            let title = format!("App Viperium {version} disponibile");
            system::notify(app, &title, "Apri Viperium dall'icona vicino all'orologio per installarla.");
        }
        fs::write(&mark, version)?;
    }
    Ok(())
}

/// Waits from a command, which runs inside the runtime and cannot block on it.
fn wait<F: Future + Send>(work: F) -> F::Output
where
    F::Output: Send,
{
    std::thread::scope(|scope| scope.spawn(|| tauri::async_runtime::block_on(work)).join().expect("the wait never panics"))
}

/// Installs the version found. `mark` tells the next start whether to open the
/// window again.
fn renew(app: &AppHandle, shared: &Shared, mark: &str) -> Result<()> {
    let found = shared.update.lock().unwrap().clone().ok_or("L'app è già aggiornata")?;
    let mark = shared.folder.join(mark);
    let Found::Release(mut update) = found else {
        fs::write(&mark, found.version()).map_err(|e| e.to_string())?;
        // Without a limit a silent Store would stop the features forever.
        let (answer, ended) = channel();
        let app = app.clone();
        std::thread::spawn(move || answer.send(store::update(&app)));
        let result = ended.recv_timeout(DOWNLOADING + 2 * CHECKING).unwrap_or_else(|_| Err("Il Microsoft Store non risponde: riprova tra qualche minuto".into()));
        let _ = fs::remove_file(&mark);
        return result;
    };
    update.timeout = Some(DOWNLOADING);
    let package = wait(update.download(|_, _| {}, || {}))
        .map_err(|_| "L'aggiornamento non si scarica: riprova tra qualche minuto")?;
    // On Windows the installer closes the app and opens it again.
    fs::write(&mark, &update.version).map_err(|e| e.to_string())?;
    if update.install(package).is_err() {
        let _ = fs::remove_file(&mark);
        return Err("L'aggiornamento non si installa: riprova o scarica di nuovo l'app".into());
    }
    app.restart();
}

fn main() {
    let mut context = tauri::generate_context!();
    let downloaded = context.config().identifier.clone();
    if store::packaged() {
        context.config_mut().identifier.push_str(APART);
    }
    tauri::Builder::default()
        .plugin(tauri_plugin_single_instance::init(|app, _, _| show(app)))
        .plugin(tauri_plugin_autostart::init(tauri_plugin_autostart::MacosLauncher::LaunchAgent, Some(vec![HIDDEN])))
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_notification::init())
        .plugin(tauri_plugin_updater::Builder::new().build())
        .invoke_handler(tauri::generate_handler![state, act, read_guides])
        .setup(move |app| {
            let folder = app.path().app_local_data_dir()?;
            fs::create_dir_all(&folder)?;
            let (sender, requests) = channel();
            let left = |mark: &str| {
                let version = fs::read_to_string(folder.join(mark)).ok();
                let _ = fs::remove_file(folder.join(mark));
                version
            };
            // When the app of the Store does not come back alone, the next start is
            // of the user, who wants to see the window.
            let recent = |mark: &str| fs::metadata(folder.join(mark)).and_then(|file| file.modified()).is_ok_and(|at| at.elapsed().is_ok_and(|age| age < COMING_BACK));
            let alone = !store::packaged() || recent(QUIET);
            let (wanted, quiet) = (left(RENEWED), left(QUIET).filter(|_| alone));
            // Older versions left the files empty.
            let failed = [&wanted, &quiet]
                .into_iter()
                .flatten()
                .find(|version| !version.is_empty() && *version != env!("CARGO_PKG_VERSION"))
                .cloned();
            let missed = failed
                .as_ref()
                .map(|version| format!("La versione {version} dell'app non si è installata: riprova con Aggiorna ora"));
            app.manage(Shared { missed, requests: Mutex::new(sender), view: Mutex::new(None), update: Mutex::new(None), attempt: AtomicU32::new(0), since: now(), check: Mutex::new(None), folder: folder.clone(), downloaded: folder.with_file_name(downloaded) });

            let open = MenuItem::with_id(app, "open", "Apri Viperium", true, None::<&str>)?;
            let quit = MenuItem::with_id(app, "quit", "Esci", true, None::<&str>)?;
            let mut tray = TrayIconBuilder::new()
                .tooltip("Viperium")
                .menu(&Menu::with_items(app, &[&open, &quit])?)
                .show_menu_on_left_click(false)
                .on_menu_event(|app, event| match event.id.as_ref() {
                    "open" => show(app),
                    "quit" => app.exit(0),
                    _ => {}
                })
                .on_tray_icon_event(|tray, event| {
                    if let TrayIconEvent::Click { button: MouseButton::Left, button_state: MouseButtonState::Up, .. } = event {
                        show(tray.app_handle());
                    }
                });
            if let Some(icon) = app.default_window_icon() {
                tray = tray.icon(icon.clone());
            }
            tray.build(app)?;

            // The arguments of the start with the PC survive an update.
            let renewed = wanted.is_some();
            let hidden = store::started_by_windows() || std::env::args().any(|argument| argument == HIDDEN);
            if renewed || quiet.is_none() && !hidden {
                show(app.handle());
            }
            if quiet.as_deref() == Some(env!("CARGO_PKG_VERSION")) {
                system::notify(app.handle(), "App Viperium aggiornata", concat!("Ora hai la versione ", env!("CARGO_PKG_VERSION"), "."));
            }
            let handle = app.handle().clone();
            std::thread::spawn(move || {
                if let Err(error) = work(handle.clone(), requests, failed) {
                    system::notify(&handle, "Viperium non riesce a partire", &error);
                }
            });
            Ok(())
        })
        .on_window_event(|window, event| {
            if let (WindowEvent::Destroyed, "main") = (event, window.label()) {
                closed(window.app_handle());
            }
        })
        .build(context)
        .expect("the app could not start")
        .run(|_, event| {
            // Without windows the app stays near the clock.
            if let tauri::RunEvent::ExitRequested { api, code: None, .. } = event {
                api.prevent_exit();
            }
        });
}

#[cfg(test)]
mod tests {
    #[test]
    fn a_command_can_wait_for_a_download() {
        let command = tauri::async_runtime::spawn(async { super::wait(async { 7 }) });
        assert_eq!(tauri::async_runtime::block_on(command).unwrap(), 7);
    }
}
