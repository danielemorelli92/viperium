//! The notice over the game: a small window above the others that takes neither
//! the focus nor the clicks and goes away alone. It is a window of the app, as
//! any other: nothing is drawn inside the game.

use std::time::Duration;
use tauri::window::Color;
use tauri::{AppHandle, Manager, PhysicalPosition, WebviewUrl, WebviewWindow, WebviewWindowBuilder};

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
        if place(&window).is_some() {
            let _ = window.show();
            std::thread::sleep(SHOWN);
        }
        let _ = window.destroy();
    });
}

/// In the middle of the upper edge of the window in front, the game.
fn place(window: &WebviewWindow) -> Option<()> {
    let (left, top, width, height) = front()?;
    // Twice: on a screen with another scale the first move changes its size.
    for _ in 0..2 {
        let own = window.outer_size().ok()?;
        let x = left + (width - own.width as i32) / 2;
        window.set_position(PhysicalPosition::new(x, top + (f64::from(height) * TOP) as i32)).ok()?;
    }
    Some(())
}

#[cfg(windows)]
fn front() -> Option<(i32, i32, i32, i32)> {
    use windows::Win32::Foundation::RECT;
    use windows::Win32::UI::WindowsAndMessaging::{GetForegroundWindow, GetWindowRect};
    let mut area = RECT::default();
    unsafe { GetWindowRect(GetForegroundWindow(), &mut area) }.ok()?;
    Some((area.left, area.top, area.right - area.left, area.bottom - area.top))
}

#[cfg(not(windows))]
fn front() -> Option<(i32, i32, i32, i32)> {
    None
}
