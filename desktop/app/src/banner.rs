//! The notice over the game: a small window above the others that takes neither
//! the focus nor the clicks and goes away alone. It is a window of the app, as
//! any other: nothing is drawn inside the game.

use std::sync::atomic::{AtomicBool, Ordering};
use std::time::Duration;
use tauri::{AppHandle, Manager, WebviewUrl, WebviewWindow, WebviewWindowBuilder};

const LABEL: &str = "banner";
/// Enough to read it twice, also while fighting.
const SHOWN: Duration = Duration::from_secs(12);
/// From the top of the game, in parts of its height.
const TOP: f64 = 0.03;
static SHOWING: AtomicBool = AtomicBool::new(false);

/// Whether the app must stay open: an update of the app would take the notice
/// away halfway, and it would not come back.
pub fn showing() -> bool {
    SHOWING.load(Ordering::Relaxed)
}

pub fn show(app: &AppHandle, version: &str, restart: bool) {
    // Taken now: in a moment the player may have gone to another window.
    let Some(game) = front() else { return };
    SHOWING.store(true, Ordering::Relaxed);
    let app = app.clone();
    // Digits and points only: nothing to escape.
    let page = format!("banner.html?{version}{}", if restart { "&restart" } else { "" });
    std::thread::spawn(move || {
        stay(&app, &page, &game);
        SHOWING.store(false, Ordering::Relaxed);
    });
}

fn stay(app: &AppHandle, page: &str, game: &Area) {
    if let Some(last) = app.get_webview_window(LABEL) {
        let _ = last.destroy();
    }
    let window = WebviewWindowBuilder::new(app, LABEL, WebviewUrl::App(page.into()))
        .title("Viperium: nuova versione")
        .inner_size(430.0, 84.0)
        .decorations(false)
        .resizable(false)
        .skip_taskbar(true)
        .always_on_top(true)
        .focused(false)
        .focusable(false)
        .visible(false)
        // The page draws the corners of the addon.
        .transparent(true)
        .shadow(false)
        .build();
    let Ok(window) = window else { return };
    let _ = window.set_ignore_cursor_events(true);
    if appear(&window, game).is_some() {
        std::thread::sleep(SHOWN);
    }
    let _ = window.destroy();
}

/// Left, top, right and bottom of the window of the game.
struct Area(i32, i32, i32, i32);

#[cfg(windows)]
fn front() -> Option<Area> {
    use windows::Win32::Foundation::RECT;
    use windows::Win32::UI::WindowsAndMessaging::{GetForegroundWindow, GetWindowRect};
    let mut area = RECT::default();
    unsafe { GetWindowRect(GetForegroundWindow(), &mut area) }.ok()?;
    Some(Area(area.left, area.top, area.right, area.bottom))
}

#[cfg(not(windows))]
fn front() -> Option<Area> {
    None
}

/// In the middle of the upper edge of the game. The `show`
/// of Tauri would give it the focus, whatever the window was made with.
#[cfg(windows)]
fn appear(window: &WebviewWindow, game: &Area) -> Option<()> {
    use windows::Win32::UI::WindowsAndMessaging::{SetWindowPos, HWND_TOPMOST, SWP_NOACTIVATE, SWP_NOSIZE, SWP_SHOWWINDOW};
    let handle = window.hwnd().ok()?;
    let Area(left, top, right, bottom) = *game;
    let top = top + (f64::from(bottom - top) * TOP) as i32;
    // Twice: on a screen with another scale the first move changes its size.
    for flags in [SWP_NOACTIVATE | SWP_NOSIZE, SWP_NOACTIVATE | SWP_NOSIZE | SWP_SHOWWINDOW] {
        let width = window.outer_size().ok()?.width as i32;
        let start = (left + right - width) / 2;
        unsafe { SetWindowPos(handle, Some(HWND_TOPMOST), start, top, 0, 0, flags) }.ok()?;
    }
    Some(())
}

#[cfg(not(windows))]
fn appear(_: &WebviewWindow, _: &Area) -> Option<()> {
    None
}
