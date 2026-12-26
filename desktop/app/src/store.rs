//! What changes when the app comes from the Microsoft Store: Windows updates
//! and removes it, and keeps its files and its registry apart.

use std::path::PathBuf;
use viperium_desktop_core::Result;

/// The app downloaded from GitHub, when it is on the PC beside this one.
pub struct Downloaded {
    uninstaller: PathBuf,
}

#[cfg(windows)]
mod windows_store {
    use super::*;
    use std::sync::OnceLock;
    use std::time::{Duration, Instant};
    use windows::core::HSTRING;
    use windows::ApplicationModel::Activation::ActivationKind;
    use windows::ApplicationModel::{AppInstance, Package, StartupTask, StartupTaskState};
    use windows::UI::Notifications::{ToastNotification, ToastNotificationManager, ToastTemplateType};

    /// The same name is in `store/AppxManifest.xml`.
    const TASK: &str = "ViperiumAvvio";
    const UNINSTALL: &str = r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Viperium";

    pub fn packaged() -> bool {
        static PACKAGED: OnceLock<bool> = OnceLock::new();
        *PACKAGED.get_or_init(|| Package::Current().is_ok())
    }

    /// Whether Windows opened the app by itself, at the start of the PC.
    pub fn started_by_windows() -> bool {
        packaged()
            && AppInstance::GetActivatedEventArgs().and_then(|event| event.Kind()).is_ok_and(|kind| kind == ActivationKind::StartupTask)
    }

    fn task() -> windows::core::Result<StartupTask> {
        StartupTask::GetAsync(&HSTRING::from(TASK))?.join()
    }

    fn on(state: StartupTaskState) -> bool {
        state == StartupTaskState::Enabled || state == StartupTaskState::EnabledByPolicy
    }

    pub fn starts_with_pc() -> bool {
        task().and_then(|task| task.State()).is_ok_and(on)
    }

    pub fn start_with_pc(wanted: bool) -> Result<()> {
        let refused = |_| "Windows non permette di cambiare l'avvio automatico".to_string();
        let task = task().map_err(refused)?;
        if !wanted {
            return task.Disable().map_err(refused);
        }
        // Windows does not let an app undo what the user turned off there.
        let state = task.RequestEnableAsync().and_then(|answer| answer.join()).map_err(refused)?;
        if on(state) {
            Ok(())
        } else {
            Err("L'avvio con il PC è spento in Windows: riaccendilo da Impostazioni › App › Avvio".into())
        }
    }

    pub fn notify(title: &str, text: &str) -> windows::core::Result<()> {
        let page = ToastNotificationManager::GetTemplateContent(ToastTemplateType::ToastText02)?;
        let places = page.GetElementsByTagName(&HSTRING::from("text"))?;
        for (index, line) in [title, text].into_iter().enumerate() {
            places.Item(index as u32)?.SetInnerText(&HSTRING::from(line))?;
        }
        // Without a name the notice belongs to the package.
        ToastNotificationManager::CreateToastNotifier()?.Show(&ToastNotification::CreateToastNotification(&page)?)
    }

    /// Opens a page of Windows, such as its settings or the Store.
    pub fn open(address: &str) -> Result<()> {
        let opened = std::process::Command::new("explorer.exe").arg(address).spawn();
        opened.map(drop).map_err(|_| "Windows non apre la pagina".into())
    }

    pub fn downloaded() -> Option<Downloaded> {
        if !packaged() {
            return None;
        }
        let key = winreg::RegKey::predef(winreg::enums::HKEY_CURRENT_USER).open_subkey(UNINSTALL).ok()?;
        let command = key.get_value::<String, _>("UninstallString").ok()?;
        let uninstaller = PathBuf::from(command.trim_matches('"'));
        uninstaller.is_file().then_some(Downloaded { uninstaller })
    }

    impl Downloaded {
        /// Closes and removes it. Its settings stay on the PC.
        pub fn remove(&self) -> Result<()> {
            let failed = "La vecchia app non si toglie: toglila da Impostazioni di Windows › App, poi riprova";
            std::process::Command::new(&self.uninstaller).arg("/S").spawn().map_err(|_| failed)?;
            // The uninstaller works from a copy of itself, so its end tells nothing.
            let limit = Instant::now() + Duration::from_secs(45);
            while self.uninstaller.exists() {
                if Instant::now() > limit {
                    return Err(failed.into());
                }
                std::thread::sleep(Duration::from_millis(300));
            }
            Ok(())
        }
    }
}

#[cfg(windows)]
pub use windows_store::*;

/// Only for development: the Store is on Windows.
#[cfg(not(windows))]
mod no_store {
    use super::*;

    pub fn packaged() -> bool {
        false
    }
    pub fn started_by_windows() -> bool {
        false
    }
    pub fn starts_with_pc() -> bool {
        false
    }
    pub fn start_with_pc(_: bool) -> Result<()> {
        Ok(())
    }
    pub fn notify(_: &str, _: &str) -> std::result::Result<(), String> {
        Ok(())
    }
    pub fn open(_: &str) -> Result<()> {
        Ok(())
    }
    pub fn downloaded() -> Option<Downloaded> {
        None
    }
    impl Downloaded {
        pub fn remove(&self) -> Result<()> {
            Err(format!("{} si toglie solo su Windows", self.uninstaller.display()))
        }
    }
}

#[cfg(not(windows))]
pub use no_store::*;
