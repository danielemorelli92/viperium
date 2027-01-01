//! The notice over the game: a small window above the others that takes neither
//! the focus nor the clicks and goes away alone. It is a window of the app, as
//! any other: nothing is drawn inside the game.

use std::time::Duration;
use tauri::window::Color;
use tauri::{AppHandle, Manager, WebviewUrl, WebviewWindow, WebviewWindowBuilder};

const LABEL: &str = "banner";
/// Enough to read it twice, also while fighting.
const SHOWN: Duration = Duration::from_secs(12);
/// From the top of the game, in parts of its height.
const TOP: f64 = 0.03;

pub fn show(app: &AppHandle, version: &str, restart: bool) {
    let app = app.clone();
    // Digits and points only: nothing to escape.
    let page = format!("banner.html?{version}{}", if restart { "&restart" } else { "" });
    std::thread::spawn(move || {
        if let Some(last) = app.get_webview_window(LABEL) {
            let _ = last.destroy();
        }
        let window = WebviewWindowBuilder::new(&app, LABEL, WebviewUrl::App(page.into()))
            .title("Viperium: nuova versione")
            .inner_size(430.0, 84.0)
            .decorations(false)
            .resizable(false)
            .skip_taskbar(true)
            .always_on_top(true)
            .focused(false)
            .focusable(false)
            .visible(false)
            .background_color(Color(20, 27, 24, 255))
            .build();
        let Ok(window) = window else { return };
        let _ = window.set_ignore_cursor_events(true);
        if appear(&window).is_some() {
            std::thread::sleep(SHOWN);
        }
        let _ = window.destroy();
    });
}

/// In the middle of the upper edge of the window in front, the game. The `show`
/// of Tauri would give it the focus, whatever the window was made with.
#[cfg(windows)]
fn appear(window: &WebviewWindow) -> Option<()> {
    use windows::Win32::Foundation::RECT;
    use windows::Win32::UI::WindowsAndMessaging::{
        GetForegroundWindow, GetWindowRect, SetWindowPos, HWND_TOPMOST, SWP_NOACTIVATE, SWP_NOSIZE, SWP_SHOWWINDOW,
    };
    let handle = window.hwnd().ok()?;
    let mut game = RECT::default();
    unsafe { GetWindowRect(GetForegroundWindow(), &mut game) }.ok()?;
    let top = game.top + (f64::from(game.bottom - game.top) * TOP) as i32;
    // Twice: on a screen with another scale the first move changes its size.
    for flags in [SWP_NOACTIVATE | SWP_NOSIZE, SWP_NOACTIVATE | SWP_NOSIZE | SWP_SHOWWINDOW] {
        let width = window.outer_size().ok()?.width as i32;
        let left = (game.left + game.right - width) / 2;
        unsafe { SetWindowPos(handle, Some(HWND_TOPMOST), left, top, 0, 0, flags) }.ok()?;
    }
    Some(())
}

#[cfg(not(windows))]
fn appear(_: &WebviewWindow) -> Option<()> {
    None
}
