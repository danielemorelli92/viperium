//! The window, the icon near the clock and the thread that runs the features.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod system;

use serde::{Deserialize, Serialize};
use std::fs;
use std::path::PathBuf;
use std::sync::mpsc::{channel, RecvTimeoutError, Sender};
use std::sync::Mutex;
use std::time::{Duration, Instant};
use tauri::menu::{Menu, MenuItem};
use tauri::tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent};
use tauri::{AppHandle, Emitter, Manager, State, WebviewUrl, WebviewWindowBuilder, WindowEvent};
use tauri_plugin_autostart::ManagerExt;
use tauri_plugin_dialog::DialogExt;
use tauri_plugin_notification::NotificationExt;
use tauri_plugin_updater::UpdaterExt;
use viperium_desktop_core::engine::{Command, Engine, Secret, View};
use viperium_desktop_core::Result;

/// The public key of the packages, given by the release workflow.
const KEY: Option<&str> = option_env!("VIPERIUM_UPDATE_PUBKEY");
const HIDDEN: &str = "--background";
const TICK: Duration = Duration::from_secs(5);
const APP_CHECK: Duration = Duration::from_secs(6 * 3600);

struct Request {
    command: Command,
    answer: Sender<Result<()>>,
}

struct Shared {
    requests: Mutex<Sender<Request>>,
    view: Mutex<Option<View>>,
    folder: PathBuf,
}

/// What the window receives.
#[derive(Clone, Serialize)]
struct Page {
    app: &'static str,
    /// Empty while the game folder is being searched.
    view: Option<View>,
    autostart: bool,
}

#[derive(Deserialize)]
#[serde(tag = "do", rename_all = "snake_case")]
enum Action {
    Install { autostart: bool },
    Uninstall { data: bool, app: bool },
    Toggle { feature: String, on: bool },
    Options { server: String, lead: u64, only_mine: bool, trials: bool },
    Webhook { value: String },
    Bot { value: String },
    Restore { account: String, at: u64 },
    Autostart { on: bool },
    ChooseFolder,
}

fn page(app: &AppHandle) -> Page {
    Page {
        app: env!("CARGO_PKG_VERSION"),
        view: app.state::<Shared>().view.lock().unwrap().clone(),
        autostart: app.autolaunch().is_enabled().unwrap_or(false),
    }
}

fn autostart(app: &AppHandle, on: bool) -> Result<()> {
    let launch = app.autolaunch();
    if launch.is_enabled().unwrap_or(false) == on {
        return Ok(());
    }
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
            autostart(&app, on)?;
        }
        Action::Uninstall { data, app: whole } => {
            ask(&shared, Command::Uninstall { data })?;
            if whole {
                leave(&app, &shared)?;
            }
        }
        Action::Toggle { feature, on } => ask(&shared, Command::Toggle { feature, on })?,
        Action::Options { server, lead, only_mine, trials } => {
            ask(&shared, Command::Options { server, lead, only_mine, trials })?;
        }
        Action::Webhook { value } => ask(&shared, Command::SetSecret { name: Secret::Webhook, value })?,
        Action::Bot { value } => ask(&shared, Command::SetSecret { name: Secret::Bot, value })?,
        Action::Restore { account, at } => ask(&shared, Command::Restore { account, at })?,
        Action::Autostart { on } => autostart(&app, on)?,
        Action::ChooseFolder => {
            let folder = app.dialog().file().set_title("Scegli la cartella di World of Warcraft").blocking_pick_folder();
            if let Some(path) = folder.and_then(|folder| folder.into_path().ok()) {
                ask(&shared, Command::Folder(path))?;
            }
        }
    }
    Ok(page(&app))
}

/// Removes the traces of the app, then hands over to its uninstaller.
fn leave(app: &AppHandle, shared: &Shared) -> Result<()> {
    autostart(app, false)?;
    for name in [Secret::Webhook, Secret::Bot] {
        let _ = ask(shared, Command::SetSecret { name, value: String::new() });
    }
    let program = std::env::current_exe().map_err(|e| e.to_string())?.with_file_name("uninstall.exe");
    std::process::Command::new(program)
        .spawn()
        .map_err(|_| "Il programma di disinstallazione non si apre: toglila da Impostazioni di Windows › App")?;
    app.exit(0);
    Ok(())
}

fn show(app: &AppHandle) {
    if let Some(window) = app.get_webview_window("main") {
        let _ = window.unminimize();
        let _ = window.show();
        let _ = window.set_focus();
        return;
    }
    // The window is made only when it is wanted: hidden, the app stays light.
    let window = WebviewWindowBuilder::new(app, "main", WebviewUrl::default())
        .title("Viperium")
        .inner_size(560.0, 680.0)
        .min_inner_size(440.0, 480.0)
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
        let _ = app
            .notification()
            .builder()
            .title("Viperium è qui")
            .body("Resta vicino all'orologio e non disturba. Dall'icona la riapri o la chiudi del tutto.")
            .show();
    }
}

/// Runs the features and the requests of the window, one at a time.
fn work(app: AppHandle, requests: std::sync::mpsc::Receiver<Request>) -> Result<()> {
    let shared = app.state::<Shared>();
    let computer = Box::new(system::Computer::new(app.clone()));
    let key = KEY.unwrap_or_default();
    let mut engine = Engine::new(computer, shared.folder.clone(), key, env!("CARGO_PKG_VERSION"))?;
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
    engine.locate();
    publish(&engine);
    let mut checked: Option<Instant> = None;
    loop {
        match requests.recv_timeout(TICK) {
            Ok(Request { command, answer }) => {
                let result = engine.command(command);
                publish(&engine);
                let _ = answer.send(result);
            }
            Err(RecvTimeoutError::Timeout) => {
                engine.tick();
                publish(&engine);
                // The app replaces itself only while nobody is looking at it.
                let hidden = app.get_webview_window("main").is_none();
                let due = checked.is_none_or(|at| at.elapsed() > APP_CHECK);
                let on = engine.view().features.get("updates").is_some_and(|status| status.on);
                if let (true, true, true, Some(manifest)) = (hidden, due, on, engine.app_manifest()) {
                    checked = Some(Instant::now());
                    let _ = renew(&app, manifest, &shared.folder);
                }
            }
            Err(RecvTimeoutError::Disconnected) => return Ok(()),
        }
    }
}

/// Installs a newer version of the app and restarts it out of sight.
fn renew(app: &AppHandle, manifest: &str, folder: &std::path::Path) -> std::result::Result<(), Box<dyn std::error::Error>> {
    let updater = app.updater_builder().pubkey(KEY.unwrap_or_default()).endpoints(vec![manifest.parse()?])?.build()?;
    tauri::async_runtime::block_on(async {
        if let Some(update) = updater.check().await? {
            let package = update.download(|_, _| {}, || {}).await?;
            // On Windows the installer closes the app and opens it again.
            let mark = folder.join("riavvio-nascosto");
            fs::write(&mark, "")?;
            if let Err(error) = update.install(package) {
                let _ = fs::remove_file(&mark);
                return Err(error.into());
            }
            app.restart();
        }
        Ok(())
    })
}

fn main() {
    tauri::Builder::default()
        .plugin(tauri_plugin_single_instance::init(|app, _, _| show(app)))
        .plugin(tauri_plugin_autostart::init(tauri_plugin_autostart::MacosLauncher::LaunchAgent, Some(vec![HIDDEN])))
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_notification::init())
        .plugin(tauri_plugin_updater::Builder::new().build())
        .invoke_handler(tauri::generate_handler![state, act])
        .setup(|app| {
            let folder = app.path().app_local_data_dir()?;
            fs::create_dir_all(&folder)?;
            let (sender, requests) = channel();
            app.manage(Shared { requests: Mutex::new(sender), view: Mutex::new(None), folder: folder.clone() });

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

            let renewed = fs::remove_file(folder.join("riavvio-nascosto")).is_ok();
            if !renewed && !std::env::args().any(|argument| argument == HIDDEN) {
                show(app.handle());
            }
            let handle = app.handle().clone();
            std::thread::spawn(move || {
                if let Err(error) = work(handle.clone(), requests) {
                    let _ = handle.notification().builder().title("Viperium non riesce a partire").body(error).show();
                }
            });
            Ok(())
        })
        .on_window_event(|window, event| {
            if let WindowEvent::Destroyed = event {
                closed(window.app_handle());
            }
        })
        .build(tauri::generate_context!())
        .expect("the app could not start")
        .run(|_, event| {
            // Without windows the app stays near the clock.
            if let tauri::RunEvent::ExitRequested { api, code: None, .. } = event {
                api.prevent_exit();
            }
        });
}
