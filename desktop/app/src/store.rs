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
    use tauri::{AppHandle, Manager};
    use windows::core::{AgileReference, Interface, HSTRING, PWSTR};
    use windows::Services::Store::{StoreContext, StorePackageUpdate, StorePackageUpdateState};
    use windows::Win32::Foundation::CloseHandle;
    use windows::Win32::System::Threading::{
        CreateProcessW, DeleteProcThreadAttributeList, InitializeProcThreadAttributeList, UpdateProcThreadAttribute, CREATE_NO_WINDOW,
        EXTENDED_STARTUPINFO_PRESENT, LPPROC_THREAD_ATTRIBUTE_LIST, PROCESS_INFORMATION, PROC_THREAD_ATTRIBUTE_DESKTOP_APP_POLICY, STARTUPINFOEXW,
    };
    use windows::Win32::UI::Shell::IInitializeWithWindow;
    use windows_collections::IVectorView;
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

    /// From winbase.h: the new process, not its children, leaves the package.
    const PROCESS_CREATION_DESKTOP_APP_BREAKAWAY_OVERRIDE: u32 = 4;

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

    /// Windows closes the app to put a new version in place and leaves it closed.
    /// A small script outside the package waits for the new version and opens it.
    /// When nothing changes it ends by itself.
    fn come_back() -> windows::core::Result<()> {
        let package = Package::Current()?.Id()?;
        let (name, family, full) = (package.Name()?, package.FamilyName()?, package.FullName()?);
        let script = format!(
            "foreach ($turn in 1..280) {{ Start-Sleep 1; $now = Get-AppxPackage '{name}'; \
             if ($now -and $now.PackageFullName -ne '{full}' -and $now.Status -eq 'Ok') \
             {{ Start-Sleep 2; Start-Process 'shell:AppsFolder\\{family}!Viperium'; break }} }}"
        );
        let line = format!("powershell.exe -NoProfile -NonInteractive -WindowStyle Hidden -Command \"{script}\"");
        let mut line: Vec<u16> = line.encode_utf16().chain([0]).collect();
        let mut size = 0;
        unsafe {
            // The first call only tells the size.
            let _ = InitializeProcThreadAttributeList(None, 1, None, &mut size);
            let mut room = vec![0usize; size.div_ceil(size_of::<usize>())];
            let list = LPPROC_THREAD_ATTRIBUTE_LIST(room.as_mut_ptr().cast());
            InitializeProcThreadAttributeList(Some(list), 1, None, &mut size)?;
            let policy = PROCESS_CREATION_DESKTOP_APP_BREAKAWAY_OVERRIDE;
            let policy_size = size_of_val(&policy);
            UpdateProcThreadAttribute(list, 0, PROC_THREAD_ATTRIBUTE_DESKTOP_APP_POLICY as usize, Some((&raw const policy).cast()), policy_size, None, None)?;
            let mut start = STARTUPINFOEXW { lpAttributeList: list, ..Default::default() };
            start.StartupInfo.cb = size_of::<STARTUPINFOEXW>() as u32;
            let mut process = PROCESS_INFORMATION::default();
            let flags = EXTENDED_STARTUPINFO_PRESENT | CREATE_NO_WINDOW;
            CreateProcessW(None, Some(PWSTR(line.as_mut_ptr())), None, None, false, flags, None, None, &start.StartupInfo, &mut process)?;
            DeleteProcThreadAttributeList(list);
            let _ = CloseHandle(process.hThread);
            let _ = CloseHandle(process.hProcess);
        }
        Ok(())
    }

    fn updates() -> windows::core::Result<(StoreContext, IVectorView<StorePackageUpdate>)> {
        let context = StoreContext::GetDefault()?;
        let found = context.GetAppAndOptionalStorePackageUpdatesAsync()?.join()?;
        Ok((context, found))
    }

    /// The new version that the Store has for this app, with the number of the app.
    pub fn look_for_update() -> Result<Option<String>> {
        // Without a limit a silent Store would stop the features forever.
        let (answer, found) = std::sync::mpsc::channel();
        std::thread::spawn(move || {
            let version = updates().and_then(|(_, found)| {
                let Some(update) = found.into_iter().next() else { return Ok(None) };
                let version = update.Package()?.Id()?.Version()?;
                // The Store wants a first number above zero: see Build-Store.ps1.
                Ok(Some(format!("{}.{}.{}", version.Major.saturating_sub(1), version.Minor, version.Build)))
            });
            let _ = answer.send(version);
        });
        let found = found.recv_timeout(crate::CHECKING).map_err(|_| "Il Microsoft Store non risponde")?;
        found.map_err(|e| format!("Microsoft Store: {}", e.message()))
    }

    /// Whether the user lets the Store update the apps without a question.
    pub fn updates_itself() -> bool {
        StoreContext::GetDefault().and_then(|context| context.CanSilentlyDownloadStorePackageUpdates()).unwrap_or(false)
    }

    /// Installs the new version. Windows closes the app before the end, so an
    /// answer means that something went wrong. Without the leave of the user the
    /// Store asks, over the window.
    pub fn update(app: &AppHandle) -> Result<()> {
        let failed = |_| "Il Microsoft Store non risponde: riprova tra qualche minuto".to_string();
        let (context, found) = updates().map_err(failed)?;
        if found.Size().map_err(failed)? == 0 {
            return Err("L'app è già aggiornata".into());
        }
        come_back().map_err(failed)?;
        let work = if updates_itself() {
            context.TrySilentDownloadAndInstallStorePackageUpdatesAsync(&found).map_err(failed)?
        } else {
            let window = app.get_webview_window("main").ok_or("Apri la finestra per aggiornare l'app")?;
            // The question of the Store starts from the thread of the window.
            let (answer, started) = std::sync::mpsc::channel();
            let found = AgileReference::new(&found).map_err(failed)?;
            let start = move || {
                let handle = window.hwnd().map_err(|_| windows::core::Error::empty());
                let asked = handle.and_then(|handle| {
                    unsafe { context.cast::<IInitializeWithWindow>()?.Initialize(windows::Win32::Foundation::HWND(handle.0 as _))? };
                    context.RequestDownloadAndInstallStorePackageUpdatesAsync(&found.resolve()?)
                });
                let _ = answer.send(asked);
            };
            app.run_on_main_thread(start).map_err(|e| e.to_string())?;
            started.recv().map_err(|e| e.to_string())?.map_err(failed)?
        };
        let state = work.join().and_then(|result| result.OverallState()).map_err(failed)?;
        Err(match state {
            StorePackageUpdateState::Completed => "Chiudi l'app dall'icona vicino all'orologio e riaprila",
            StorePackageUpdateState::Canceled => "Aggiornamento annullato",
            StorePackageUpdateState::ErrorLowBattery => "Batteria scarica: collega il PC alla corrente e riprova",
            StorePackageUpdateState::ErrorWiFiRecommended | StorePackageUpdateState::ErrorWiFiRequired => "Per aggiornare l'app serve una rete Wi-Fi",
            _ => "L'aggiornamento non si installa: prova con Aggiornamenti nello Store",
        }
        .into())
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
    pub fn look_for_update() -> Result<Option<String>> {
        Ok(None)
    }
    pub fn updates_itself() -> bool {
        false
    }
    pub fn update(_: &tauri::AppHandle) -> Result<()> {
        Err("Il Microsoft Store c'è solo su Windows".into())
    }
    impl Downloaded {
        pub fn remove(&self) -> Result<()> {
            Err(format!("{} si toglie solo su Windows", self.uninstaller.display()))
        }
    }
}

#[cfg(not(windows))]
pub use no_store::*;
