//! What the features ask of the computer: network, secrets, running programs
//! and notices.

use crate::{banner, store};
use std::io::Read;
use std::path::PathBuf;
use std::time::{Duration, SystemTime, UNIX_EPOCH};
use tauri::AppHandle;
use tauri_plugin_notification::NotificationExt;
use viperium_desktop_core::engine::{Method, Reply, Secret, System};
#[cfg(windows)]
use viperium_desktop_core::links;
use viperium_desktop_core::Result;

const AGENT: &str = concat!("DiscordBot (viperium-desktop, ", env!("CARGO_PKG_VERSION"), ")");
const LARGEST: u64 = 128 * 1024 * 1024;
const PATIENCE: Duration = Duration::from_secs(120);
/// For the package of the addon, some tens of megabytes on a slow line.
const DOWNLOADING: Duration = Duration::from_secs(600);

pub struct Computer {
    app: AppHandle,
    agent: ureq::Agent,
}

impl Computer {
    pub fn new(app: AppHandle) -> Computer {
        let agent = ureq::Agent::config_builder()
            .timeout_connect(Some(Duration::from_secs(10)))
            .timeout_global(Some(PATIENCE))
            .http_status_as_error(false)
            .https_only(true)
            .user_agent(AGENT)
            .build()
            .into();
        Computer { app, agent }
    }

    fn send(&self, method: &Method, url: &str, token: Option<&str>) -> std::result::Result<ureq::http::Response<ureq::Body>, ureq::Error> {
        let token = token.unwrap_or_default();
        macro_rules! authorized {
            ($request:expr) => {
                if token.is_empty() { $request } else { $request.header("Authorization", token) }
            };
        }
        match method {
            Method::Get => {
                let time = if url.ends_with(".zip") { DOWNLOADING } else { PATIENCE };
                authorized!(self.agent.get(url)).config().timeout_global(Some(time)).build().call()
            }
            Method::Put => authorized!(self.agent.put(url)).send_empty(),
            Method::Post(body) => authorized!(self.agent.post(url)).send_json(body),
            Method::Form(fields) => authorized!(self.agent.post(url)).send_form(fields.iter().map(|(name, value)| (*name, value.as_str()))),
            Method::Patch(body) => authorized!(self.agent.patch(url)).send_json(body),
        }
    }
}

/// The errors never carry the address, which may hold the webhook secret.
fn offline(_: impl std::error::Error) -> String {
    "Rete non raggiungibile: riprovo tra qualche minuto".into()
}

impl System for Computer {
    fn now(&self) -> u64 {
        SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |time| time.as_secs())
    }

    fn request(&self, method: Method, url: &str, token: Option<&str>) -> Result<Reply> {
        for attempt in 0.. {
            let mut response = self.send(&method, url, token).map_err(offline)?;
            let status = response.status().as_u16();
            let wait = response.headers().get("retry-after").and_then(|value| value.to_str().ok()?.parse::<f32>().ok());
            // Discord asks for short pauses between reactions.
            if let (429, Some(wait @ 0.0..=5.0), 0..=3) = (status, wait, attempt) {
                std::thread::sleep(Duration::from_secs_f32(wait + 0.1));
                continue;
            }
            let mut body = Vec::new();
            let mut reader = response.body_mut().with_config().limit(LARGEST).reader();
            reader.read_to_end(&mut body).map_err(offline)?;
            return Ok(Reply { status, body });
        }
        unreachable!()
    }

    fn secret(&self, name: Secret) -> Option<String> {
        vault::get(name)
    }

    fn set_secret(&self, name: Secret, value: &str) -> Result<()> {
        vault::set(name, value)
    }

    fn hints(&self) -> Vec<PathBuf> {
        #[cfg(windows)]
        {
            use winreg::enums::{HKEY_LOCAL_MACHINE, KEY_READ, KEY_WOW64_32KEY};
            let key = winreg::RegKey::predef(HKEY_LOCAL_MACHINE)
                .open_subkey_with_flags(r"SOFTWARE\Blizzard Entertainment\World of Warcraft", KEY_READ | KEY_WOW64_32KEY);
            let path = key.and_then(|key| key.get_value::<String, _>("InstallPath"));
            path.into_iter().map(PathBuf::from).collect()
        }
        #[cfg(not(windows))]
        Vec::new()
    }

    fn programs(&self) -> Result<Vec<String>> {
        #[cfg(windows)]
        {
            use std::os::windows::process::CommandExt;
            const CREATE_NO_WINDOW: u32 = 0x0800_0000;
            let output = std::process::Command::new("tasklist")
                .args(["/fo", "csv", "/nh"])
                .creation_flags(CREATE_NO_WINDOW)
                .output()
                .map_err(|e| e.to_string())?;
            if !output.status.success() {
                return Err("Elenco dei programmi non leggibile".into());
            }
            Ok(viperium_desktop_core::wow::task_names(&String::from_utf8_lossy(&output.stdout)))
        }
        #[cfg(not(windows))]
        Ok(Vec::new())
    }

    fn notify(&self, title: &str, text: &str) {
        notify(&self.app, title, text);
    }

    fn front(&self) -> Option<String> {
        #[cfg(windows)]
        {
            use windows::core::PWSTR;
            use windows::Win32::Foundation::CloseHandle;
            use windows::Win32::System::Threading::{OpenProcess, QueryFullProcessImageNameW, PROCESS_NAME_WIN32, PROCESS_QUERY_LIMITED_INFORMATION};
            use windows::Win32::UI::WindowsAndMessaging::{GetForegroundWindow, GetWindowThreadProcessId};
            let (mut process, mut path) = (0, [0u16; 1024]);
            let mut length = path.len() as u32;
            // This right gives the name of the program and nothing inside it.
            unsafe {
                GetWindowThreadProcessId(GetForegroundWindow(), Some(&mut process));
                let handle = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, process).ok()?;
                let named = QueryFullProcessImageNameW(handle, PROCESS_NAME_WIN32, PWSTR(path.as_mut_ptr()), &mut length);
                let _ = CloseHandle(handle);
                named.ok()?;
            }
            let path = String::from_utf16_lossy(&path[..length as usize]);
            path.rsplit('\\').next().map(String::from)
        }
        #[cfg(not(windows))]
        None
    }

    fn tell_over_game(&self, version: &str, restart: bool) {
        banner::show(&self.app, version, restart);
    }
}

pub fn notify(app: &AppHandle, title: &str, text: &str) {
    if store::packaged() {
        let _ = store::notify(title, text);
    } else {
        let _ = app.notification().builder().title(title).body(text).show();
    }
}

/// The secrets stay in the Windows Credential Manager.
#[cfg(windows)]
mod vault {
    use super::*;

    fn entry(name: Secret) -> keyring::Result<keyring::Entry> {
        let name = match name {
            Secret::Webhook => "discord-webhook",
            Secret::Bot => "discord-bot",
            Secret::Account => "discord-account",
        };
        keyring::Entry::new("Viperium", name)
    }

    pub fn get(name: Secret) -> Option<String> {
        entry(name).and_then(|entry| entry.get_password()).ok()
    }

    pub fn set(name: Secret, value: &str) -> Result<()> {
        let saved = entry(name).and_then(|entry| match value {
            "" => entry.delete_credential(),
            _ => entry.set_password(value),
        });
        match saved {
            Ok(()) | Err(keyring::Error::NoEntry) => Ok(()),
            Err(_) => Err("Windows non salva la credenziale".into()),
        }
    }
}

/// Only for development: the app is distributed for Windows.
#[cfg(not(windows))]
mod vault {
    use super::*;

    pub fn get(_: Secret) -> Option<String> {
        None
    }

    pub fn set(_: Secret, _: &str) -> Result<()> {
        Err("Le credenziali si salvano solo su Windows".into())
    }
}

/// Whether Windows has the app among the programs that start with the PC, also
/// when the user turned it off there: that choice is left alone.
pub fn starts_with_windows(name: &str) -> bool {
    #[cfg(windows)]
    {
        use winreg::enums::{HKEY_CURRENT_USER, HKEY_LOCAL_MACHINE};
        // An app that runs as administrator is written for the whole PC.
        [HKEY_CURRENT_USER, HKEY_LOCAL_MACHINE].into_iter().any(|root| {
            winreg::RegKey::predef(root)
                .open_subkey(r"SOFTWARE\Microsoft\Windows\CurrentVersion\Run")
                .and_then(|key| key.get_value::<String, _>(name))
                .is_ok()
        })
    }
    #[cfg(not(windows))]
    {
        let _ = name;
        true
    }
}

/// Whether the Discord program is on the PC and opens its own addresses. The
/// entry of Windows can outlive it, so its file must be there too.
pub fn has_discord() -> bool {
    #[cfg(windows)]
    {
        winreg::RegKey::predef(winreg::enums::HKEY_CLASSES_ROOT)
            .open_subkey(r"discord\shell\open\command")
            .and_then(|key| key.get_value::<String, _>(""))
            .is_ok_and(|command| links::program(&command).is_some_and(|program| PathBuf::from(program).is_file()))
    }
    #[cfg(not(windows))]
    false
}

/// Opens an address with its own program, the browser for a site. `explorer.exe`, enough for a plain address,
/// may take one with parameters for a folder.
pub fn browse(address: &str) -> Result<()> {
    #[cfg(windows)]
    {
        use windows::core::{w, HSTRING};
        use windows::Win32::UI::{Shell::ShellExecuteW, WindowsAndMessaging::SW_SHOWNORMAL};
        let opened = unsafe { ShellExecuteW(None, w!("open"), &HSTRING::from(address), None, None, SW_SHOWNORMAL) };
        // Values up to 32 are errors.
        if opened.0 as usize <= 32 {
            return Err("Windows non apre la pagina".into());
        }
    }
    #[cfg(not(windows))]
    let _ = address;
    Ok(())
}
